import { createClient, type SupabaseClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status: number): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function getDefaultKey(variable: string): string | undefined {
  const raw = Deno.env.get(variable);
  if (!raw) return undefined;

  try {
    const keys: unknown = JSON.parse(raw);
    if (
      typeof keys === "object" &&
      keys !== null &&
      "default" in keys &&
      typeof keys.default === "string"
    ) {
      return keys.default;
    }
  } catch (error) {
    console.error(`Could not read the default key from ${variable}:`, error);
  }

  return undefined;
}

Deno.serve(async (request: Request): Promise<Response> => {
  if (request.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (request.method !== "POST") {
    return jsonResponse({ error: "Method not allowed." }, 405);
  }

  const authorization = request.headers.get("Authorization");
  const token = authorization?.match(/^Bearer\s+(.+)$/i)?.[1];
  if (!token) {
    return jsonResponse({ error: "Sign in to delete your account." }, 401);
  }

  const supabaseUrl = Deno.env.get("SUPABASE_URL");
  const anonKey =
    Deno.env.get("SUPABASE_ANON_KEY") ??
    getDefaultKey("SUPABASE_PUBLISHABLE_KEYS");
  const serviceRoleKey =
    Deno.env.get("SUPABASE_SERVICE_ROLE_KEY") ??
    getDefaultKey("SUPABASE_SECRET_KEYS");
  if (!supabaseUrl || !anonKey || !serviceRoleKey) {
    console.error("Required Supabase function keys are missing.");
    return jsonResponse(
      {
        error: "Account deletion is not configured.",
        code: "function_not_configured",
      },
      500,
    );
  }

  const userClient = createClient(supabaseUrl, anonKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  const { data, error: userError } = await userClient.auth.getUser(token);
  if (userError || !data.user) {
    return jsonResponse(
      {
        error: "Your session is invalid or expired.",
        code: "invalid_session",
      },
      401,
    );
  }

  const adminClient = createClient(supabaseUrl, serviceRoleKey, {
    auth: { autoRefreshToken: false, persistSession: false },
  });
  // playlists, events, playlist_items and blends have no ON DELETE CASCADE
  // to auth.users (checked 2026-12-12), so deleting the user alone would
  // leave them behind. Delete them first; stop on any error so the user
  // still exists and can retry, rather than ending up half-deleted.
  const userId = data.user.id;
  const dataError = await deleteUserData(adminClient, userId);
  if (dataError) {
    console.error("Could not delete the user's data:", dataError);
    return jsonResponse(
      {
        error: "Account deletion failed.",
        code: "data_delete_failed",
      },
      500,
    );
  }

  // The profile photo lives in a public bucket and isn't removed by deleting
  // the user, so delete it first. A missing photo is not an error.
  const { error: photoError } = await adminClient.storage
    .from("avatars")
    .remove([`${data.user.id}/avatar`]);
  if (photoError) {
    console.error("Could not delete the profile photo:", photoError.message);
  }

  const { error: deleteError } = await adminClient.auth.admin.deleteUser(
    data.user.id,
  );
  if (deleteError) {
    console.error("Could not delete the authenticated user:", {
      code: deleteError.code,
      message: deleteError.message,
      status: deleteError.status,
    });
    return jsonResponse(
      {
        error: "Account deletion failed.",
        code: "delete_rejected",
      },
      500,
    );
  }

  return jsonResponse({ success: true }, 200);
});

/** Deletes the user's links, events, playlists and blends. Returns an error
 * message, or null when everything was deleted. */
async function deleteUserData(
  // deno-lint-ignore no-explicit-any
  admin: SupabaseClient<any, "public">,
  userId: string,
): Promise<string | null> {
  const ids = async (table: string) => {
    const { data, error } = await admin.from(table).select("id").eq(
      "user_id",
      userId,
    );
    if (error) throw new Error(`${table}: ${error.message}`);
    return (data ?? []).map((row: { id: string }) => row.id);
  };
  const check = (table: string, error: { message: string } | null) => {
    if (error) throw new Error(`${table}: ${error.message}`);
  };

  try {
    // shortcut: ids go in the URL; fine for one person's data, batch them
    // if a user could ever have many thousands of events.
    const playlistIds = await ids("playlists");
    const eventIds = await ids("events");
    if (playlistIds.length > 0) {
      const { error } = await admin.from("playlist_items").delete().in(
        "playlist_id",
        playlistIds,
      );
      check("playlist_items", error);
    }
    if (eventIds.length > 0) {
      const { error } = await admin.from("playlist_items").delete().in(
        "event_id",
        eventIds,
      );
      check("playlist_items", error);
    }
    check(
      "events",
      (await admin.from("events").delete().eq("user_id", userId)).error,
    );
    check(
      "playlists",
      (await admin.from("playlists").delete().eq("user_id", userId)).error,
    );
    check(
      "blends",
      (await admin.from("blends").delete().or(
        `user1_id.eq.${userId},user2_id.eq.${userId}`,
      )).error,
    );
    return null;
  } catch (error) {
    return error instanceof Error ? error.message : String(error);
  }
}
