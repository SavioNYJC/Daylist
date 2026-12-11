import 'package:daylist/utils/calendar_date.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('calendar comparisons use the local day of zoned dates', () {
    final storedDate = DateTime.parse('2026-12-09T16:00:00.000Z');
    final localDate = storedDate.toLocal();

    expect(isSameCalendarDay(storedDate, localDate), isTrue);
    expect(isCalendarDayBefore(storedDate, today: localDate), isFalse);
  });
}
