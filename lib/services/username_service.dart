import 'package:flutter/foundation.dart' show debugPrint;
import 'package:supabase_flutter/supabase_flutter.dart';

import '../utils/user_facing_error.dart';

/// Saves the signed-in user's username. Returns what went wrong, or null once
/// it is saved.
Future<String?> saveUsername({
  required SupabaseClient client,
  required String userId,
  required String username,
  String? currentUsername,
}) async {
  if (username.isEmpty) return 'Please enter a username.';
  try {
    // A case-only change is the user's own name, so it is always free.
    final isSameName =
        username.toLowerCase() == (currentUsername ?? '').trim().toLowerCase();
    if (!isSameName) {
      final isAvailable = await client.rpc(
        'is_username_available',
        params: {'candidate_username': username},
      );
      if (isAvailable != true) {
        return 'That username is already taken. Please choose another.';
      }
    }

    final updated = await client
        .from('profiles')
        .update({'username': username})
        .eq('user_id', userId)
        .select('user_id')
        .maybeSingle();
    return updated == null
        ? 'Could not save your username. Please try again.'
        : null;
  } catch (error) {
    debugPrint('Username update failed: $error');
    return userFacingError(error);
  }
}

/// The user's saved username, or null if they haven't chosen one.
Future<String?> loadUsername(SupabaseClient client, String userId) async {
  final row = await client
      .from('profiles')
      .select('username')
      .eq('user_id', userId)
      .maybeSingle();
  return row?['username'] as String?;
}
