DateTime calendarDay(DateTime date) {
  final localDate = date.toLocal();
  return DateTime(localDate.year, localDate.month, localDate.day);
}

bool isCalendarDayBefore(DateTime date, {DateTime? today}) =>
    calendarDay(date).isBefore(calendarDay(today ?? DateTime.now()));

bool isSameCalendarDay(DateTime first, DateTime second) =>
    calendarDay(first) == calendarDay(second);
