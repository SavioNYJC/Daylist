import 'package:daylist/screens/playlist.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final event = <String, dynamic>{
    'id': 'event-1',
    'start_time': '2026-12-05T09:00:00.000',
    'end_time': '2026-12-05T10:00:00.000',
  };

  test('an event is overdue at or after its end time', () {
    expect(
      isEventOverdue(
        event,
        completedEventIds: const {},
        now: DateTime(2026, 12, 5, 9, 59),
      ),
      isFalse,
    );
    expect(
      isEventOverdue(
        event,
        completedEventIds: const {},
        now: DateTime(2026, 12, 5, 10),
      ),
      isTrue,
    );
  });

  test('a completed event is not overdue', () {
    expect(
      isEventOverdue(
        event,
        completedEventIds: const {'event-1'},
        now: DateTime(2026, 12, 5, 11),
      ),
      isFalse,
    );
  });
}
