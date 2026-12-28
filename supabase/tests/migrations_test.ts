// Runs the blend and playlist migrations on an in-memory Postgres:
//   npx deno test --allow-all --no-lock supabase/tests
import { PGlite } from "npm:@electric-sql/pglite@0.3";
import assert from "node:assert/strict";

const [victim, alice, bob] = ["a", "b", "c"].map((c) =>
  `${c.repeat(8)}-0000-4000-8000-000000000000`
);
const playlist = "d0000000-0000-4000-8000-000000000000";
const first = "e1000000-0000-4000-8000-000000000000";
const second = "e2000000-0000-4000-8000-000000000000";
const avatars =
  "https://owhfuqhpuoluyapbuhge.supabase.co/storage/v1/object/public/avatars";

// shortcut: a stand-in for the tables made in the dashboard, replace it with
// the real schema dump once that is in supabase/migrations.
const base = `
  create schema auth;
  create table auth.users (id uuid primary key);
  create function auth.uid() returns uuid language sql stable as
    $$ select nullif(current_setting('test.uid', true), '')::uuid $$;
  create role anon;
  create role authenticated;
  grant usage on schema auth to authenticated;
  create table public.profiles (user_id uuid primary key, avatar_url text);
  create table public.events (
    id uuid primary key, user_id uuid, event_name text,
    start_time timestamptz, end_time timestamptz, icon_codepoint integer,
    completed_at timestamptz, created_at timestamptz default now()
  );
  create table public.playlist_items (
    playlist_id uuid, event_id uuid, position integer
  );
  alter table public.events enable row level security;
  create policy own on public.events to authenticated
    using (user_id = auth.uid());
  grant all on public.events, public.playlist_items, public.profiles
    to authenticated;
  insert into auth.users values ('${victim}'), ('${alice}'), ('${bob}');
  insert into public.profiles values
    ('${victim}', 'https://evil.example/x'),
    ('${alice}', '${avatars}/${alice}/avatar?v=1');
  insert into public.events (id, user_id, event_name, start_time, end_time) values
    ('${first}', '${victim}', 'first', '2026-12-23T09:00Z', '2026-12-23T10:00Z'),
    ('${second}', '${victim}', 'second', '2026-12-23T10:00Z', '2026-12-23T11:00Z');
  insert into public.playlist_items values
    ('${playlist}', '${first}', 0), ('${playlist}', '${second}', 1);
`;

async function database() {
  const db = new PGlite();
  await db.exec(base);
  for (
    const name of [
      "20261205015700_archived_blend_deletions",
      "20261210121000_blends_schema",
      "20261212130000_blend_partner_events_scope",
      "20261223120000_multiple_blends_per_pair",
      "20261223130000_blend_update_scope_and_playlist_order",
    ]
  ) {
    await db.exec(
      await Deno.readTextFile(
        new URL(`../migrations/${name}.sql`, import.meta.url),
      ),
    );
  }
  await db.exec("set role authenticated");
  return db;
}

const signIn = (db: PGlite, user: string) =>
  db.exec(`set test.uid = '${user}'`);

Deno.test("an invitee can accept but not point the blend at someone else", async () => {
  const db = await database();
  await signIn(db, alice);
  await db.exec(`insert into blends (user1_id, user2_id, selected_dates)
    values ('${alice}', '${bob}', '{2026-12-23}')`);
  await signIn(db, bob);
  await assert.rejects(
    db.exec(`update blends set user1_id = '${victim}', status = 'accepted'`),
    /permission denied/,
  );
  const stolen = await db.query(`select * from blend_partner_events(
    '${victim}', '2026-12-23', '2026-12-23T00:00Z', '2026-12-24T00:00Z')`);
  assert.equal(stolen.rows.length, 0);
  const accepted = await db.query(
    "update blends set status = 'accepted' returning status",
  );
  assert.equal(accepted.rows.length, 1);
});

Deno.test("profile photos must be in the user's own folder", async () => {
  const db = await database();
  const { rows } = await db.query<{ avatar_url: string | null }>(
    "select avatar_url from profiles order by user_id",
  );
  assert.deepEqual(rows.map((row) => row.avatar_url), [
    null,
    `${avatars}/${alice}/avatar?v=1`,
  ]);
  await assert.rejects(
    db.exec(`update profiles set avatar_url = 'https://evil.example/x'
      where user_id = '${alice}'`),
    /profiles_avatar_url_own/,
  );
});

Deno.test("a failed reorder changes nothing; a good one saves all", async () => {
  const db = await database();
  await signIn(db, victim);
  const save = (ids: string[]) =>
    db.query("select reorder_playlist($1, $2::jsonb)", [
      playlist,
      JSON.stringify(ids.map((id, i) => ({
        id,
        start_time: `2026-12-23T${12 + i}:00:00Z`,
        end_time: `2026-12-23T${13 + i}:00:00Z`,
      }))),
    ]);
  const order = async () =>
    (await db.query<{ event_name: string; hour: number }>(
      `select e.event_name, extract(hour from e.start_time at time zone 'UTC')::int as hour
       from events e join playlist_items i on i.event_id = e.id
       order by i.position`,
    )).rows.map((row) => `${row.event_name}@${row.hour}`);

  await assert.rejects(save([second, victim]));
  assert.deepEqual(await order(), ["first@9", "second@10"]);
  await save([second, first]);
  assert.deepEqual(await order(), ["second@12", "first@13"]);

  await signIn(db, bob);
  await assert.rejects(save([first, second]));
});

Deno.test("the clean-up only removes old events outside playlists", async () => {
  const db = await database();
  await db.exec(`reset role;
    insert into events (id, event_name, created_at) values
      ('${alice}', 'leftover', now() - interval '2 days'),
      ('${bob}', 'being added', now());
    update events set created_at = now() - interval '2 days'
      where id = '${first}';`);
  await db.exec(
    await Deno.readTextFile(
      new URL(
        "../migrations/20261223140000_delete_leftover_events.sql",
        import.meta.url,
      ),
    ),
  );
  const { rows } = await db.query<{ event_name: string }>(
    "select event_name from events order by event_name",
  );
  assert.deepEqual(rows.map((row) => row.event_name), [
    "being added",
    "first",
    "second",
  ]);
});
