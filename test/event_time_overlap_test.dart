import 'package:daylist/utils/event_time_overlap.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('detects intervals that overlap', () {
    expect(
      eventTimeRangesOverlap(
        DateTime(2026, 12, 5, 9),
        DateTime(2026, 12, 5, 10),
        DateTime(2026, 12, 5, 9, 30),
        DateTime(2026, 12, 5, 10, 30),
      ),
      isTrue,
    );
  });

  test('allows events that start when the previous event ends', () {
    expect(
      eventTimeRangesOverlap(
        DateTime(2026, 12, 5, 10),
        DateTime(2026, 12, 5, 11),
        DateTime(2026, 12, 5, 9),
        DateTime(2026, 12, 5, 10),
      ),
      isFalse,
    );
  });
}
