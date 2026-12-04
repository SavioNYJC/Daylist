import 'package:daylist/services/blend_service.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

class ArchiveServiceException implements Exception {
  const ArchiveServiceException(this.message);

  final String message;

  @override
  String toString() => message;
}

class ArchiveService {
  const ArchiveService(this._client);

  final SupabaseClient _client;

  String get _currentUserId {
    final userId = _client.auth.currentUser?.id;
    if (userId == null) {
      throw const ArchiveServiceException(
        'Please log in to view your archive.',
      );
    }
    return userId;
  }

  Future<List<Map<String, dynamic>>> loadArchivedPlaylists() async {
    final today = _dateKey(DateTime.now());
    final rows = await _client
        .from('playlists')
        .select('id, playlist_name, date')
        .eq('user_id', _currentUserId)
        .lt('date', today)
        .order('date', ascending: false);
    return rows.map((row) => Map<String, dynamic>.from(row)).toList();
  }

  Future<void> deletePlaylist(String playlistId) async {
    final deleted = await _client
        .from('playlists')
        .delete()
        .eq('id', playlistId)
        .eq('user_id', _currentUserId)
        .select('id');
    if (deleted.isEmpty) {
      throw const ArchiveServiceException(
        'This playlist could not be found or deleted.',
      );
    }
  }

  Future<List<BlendConnection>> loadArchivedBlends() async {
    final data = await BlendService(_client).loadHomeData();
    final blends = data.accepted.where(blendDatesHavePassed).toList();
    blends.sort((first, second) {
      final firstLatestDate = first.selectedDates.reduce(
        (a, b) => a.isAfter(b) ? a : b,
      );
      final secondLatestDate = second.selectedDates.reduce(
        (a, b) => a.isAfter(b) ? a : b,
      );
      return secondLatestDate.compareTo(firstLatestDate);
    });
    return blends;
  }

  Future<void> hideBlend(BlendConnection connection) =>
      BlendService(_client).hideArchivedBlend(connection);

  String _dateKey(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}
