import 'package:daylist/services/blend_service.dart';
import 'package:daylist/utils/calendar_date.dart';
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

  /// Playlists archive themselves once their day has passed.
  Future<List<Map<String, dynamic>>> loadArchivedPlaylists() async {
    final rows = await _client
        .from('playlists')
        .select('id, playlist_name, date')
        .eq('user_id', _currentUserId)
        .order('date', ascending: false);
    return rows
        .where(
          (row) => isCalendarDayBefore(DateTime.parse(row['date'] as String)),
        )
        .map((row) => Map<String, dynamic>.from(row))
        .toList();
  }

  Future<void> deletePlaylist(String playlistId) async {
    // The events aren't deleted along with the playlist by the database, so
    // collect them first and delete them after; otherwise they linger.
    final items = await _client
        .from('playlist_items')
        .select('event_id')
        .eq('playlist_id', playlistId);
    final eventIds = [for (final item in items) item['event_id'] as String];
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
    if (eventIds.isNotEmpty) {
      await _client
          .from('events')
          .delete()
          .inFilter('id', eventIds)
          .eq('user_id', _currentUserId);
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
}
