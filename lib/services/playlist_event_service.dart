import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef EventRow = Map<String, dynamic>;

DateTime eventStart(EventRow event) =>
    DateTime.parse(event['start_time'] as String).toLocal();

DateTime eventEnd(EventRow event) =>
    DateTime.parse(event['end_time'] as String).toLocal();

bool isEventOverdue(
  EventRow event, {
  required Set<String> completedEventIds,
  DateTime? now,
}) {
  if (completedEventIds.contains(event['id'] as String)) return false;
  return !(now ?? DateTime.now()).isBefore(eventEnd(event));
}

/// Supabase reads and writes for the events in one playlist.
class PlaylistEventService {
  PlaylistEventService(this.playlistId, {SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  final String playlistId;
  final SupabaseClient _client;

  Future<DateTime> loadPlaylistDate() async {
    final playlist = await _client
        .from('playlists')
        .select('date')
        .eq('id', playlistId)
        .single();
    final date = DateTime.parse(playlist['date'] as String);
    return DateTime(date.year, date.month, date.day);
  }

  /// Events in playlist order, plus the ids of the completed ones.
  Future<({List<EventRow> events, Set<String> completedIds})>
  loadEvents() async {
    final response = await _client
        .from('events')
        .select(
          'id, user_id, event_name, description, location, start_time, '
          'end_time, created_at, icon_codepoint, completed_at, '
          'playlist_items!inner(playlist_id, position, created_at)',
        )
        .eq('playlist_items.playlist_id', playlistId)
        .order('start_time', ascending: true);

    final events = [for (final row in response) EventRow.from(row)];
    _sortByPlaylistPosition(events);
    final completedIds = {
      for (final event in events)
        if (event['completed_at'] != null) event['id'] as String,
    };
    completedIds.addAll(await _uploadLegacyCompletions(events, completedIds));
    return (events: events, completedIds: completedIds);
  }

  Future<void> setEventCompleted(String eventId, bool completed) async {
    final rows = await _client
        .from('events')
        .update({
          'completed_at': completed
              ? DateTime.now().toUtc().toIso8601String()
              : null,
        })
        .eq('id', eventId)
        .select('id');
    if (rows.length != 1) {
      throw StateError('Event completion could not be saved.');
    }
  }

  Future<void> saveEventDetails(
    String eventId,
    String eventName,
    String? description,
  ) async {
    final rows = await _client
        .from('events')
        .update({'event_name': eventName, 'description': description})
        .eq('id', eventId)
        .select('id');
    if (rows.length != 1) {
      throw StateError('Event details could not be saved.');
    }
  }

  /// Saves new times and positions for [events], in list order.
  Future<void> saveOrder(List<EventRow> events) async {
    for (var index = 0; index < events.length; index++) {
      final event = events[index];
      final eventId = event['id'] as String;
      final updatedEvents = await _client
          .from('events')
          .update({
            'start_time': event['start_time'],
            'end_time': event['end_time'],
          })
          .eq('id', eventId)
          .select('id');
      if (updatedEvents.length != 1) {
        throw StateError('An event time could not be saved.');
      }

      final updatedItems = await _client
          .from('playlist_items')
          .update({'position': index})
          .eq('playlist_id', playlistId)
          .eq('event_id', eventId)
          .select('event_id');
      if (updatedItems.length != 1) {
        throw StateError('A playlist item could not be updated.');
      }
    }
  }

  Future<void> removeFromPlaylist(String eventId) => _client
      .from('playlist_items')
      .delete()
      .eq('playlist_id', playlistId)
      .eq('event_id', eventId);

  int? positionOf(EventRow event) {
    final items = event['playlist_items'];
    if (items is! List) return null;
    for (final item in items) {
      if (item is! Map || item['playlist_id'] != playlistId) continue;
      final position = item['position'];
      return position is num ? position.toInt() : null;
    }
    return null;
  }

  int nextPosition(Iterable<EventRow> events) {
    var next = 0;
    for (final event in events) {
      final position = positionOf(event);
      if (position != null && position >= next) next = position + 1;
    }
    return next;
  }

  void _sortByPlaylistPosition(List<EventRow> events) {
    events.sort((first, second) {
      final firstPosition = positionOf(first);
      final secondPosition = positionOf(second);
      if (firstPosition != null &&
          secondPosition != null &&
          firstPosition != secondPosition) {
        return firstPosition.compareTo(secondPosition);
      }
      final byStart = eventStart(first).compareTo(eventStart(second));
      if (byStart != 0) return byStart;
      return (first['id'] as String).compareTo(second['id'] as String);
    });
  }

  /// Completion used to be stored only on-device. Pushes any such marks to
  /// the database once, then clears them, so nobody loses their progress.
  Future<Set<String>> _uploadLegacyCompletions(
    List<EventRow> events,
    Set<String> alreadyCompleted,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final prefix = 'completed_event_${playlistId}_';
    final keys = preferences.getKeys().where((key) => key.startsWith(prefix));
    final uploaded = <String>{};
    for (final key in keys.toList()) {
      final eventId = key.substring(prefix.length);
      final inPlaylist = events.any((event) => event['id'] == eventId);
      if (preferences.getBool(key) == true &&
          inPlaylist &&
          !alreadyCompleted.contains(eventId)) {
        try {
          await setEventCompleted(eventId, true);
          uploaded.add(eventId);
        } catch (_) {
          continue; // Keep the local mark and retry on the next load.
        }
      }
      await preferences.remove(key);
    }
    return uploaded;
  }
}
