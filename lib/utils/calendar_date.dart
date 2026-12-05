DateTime calendarDay(DateTime date) =>
    DateTime(date.year, date.month, date.day);

bool isCalendarDayBefore(DateTime date, {DateTime? today}) =>
    calendarDay(date).isBefore(calendarDay(today ?? DateTime.now()));

bool isSameCalendarDay(DateTime first, DateTime second) =>
    calendarDay(first) == calendarDay(second);
