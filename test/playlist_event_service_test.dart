import 'package:daylist/services/playlist_event_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('events are ordered by ascending start time, not playlist position', () {
    final events = eventsInChronologicalOrder([
      {
        'id': 'later',
        'start_time': '2026-12-05T11:00:00.000Z',
        'playlist_items': [
          {'position': 0},
        ],
      },
      {
        'id': 'earlier',
        'start_time': '2026-12-05T09:00:00.000Z',
        'playlist_items': [
          {'position': 1},
        ],
      },
    ]);

    expect(events.map((event) => event['id']), ['earlier', 'later']);
  });

  test('events with the same start time have a stable order', () {
    final events = eventsInChronologicalOrder([
      {'id': 'event-b', 'start_time': '2026-12-05T09:00:00.000Z'},
      {'id': 'event-a', 'start_time': '2026-12-05T09:00:00.000Z'},
    ]);

    expect(events.map((event) => event['id']), ['event-a', 'event-b']);
  });
}
