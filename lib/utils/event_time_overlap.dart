bool eventTimeRangesOverlap(
  DateTime startTime,
  DateTime endTime,
  DateTime otherStartTime,
  DateTime otherEndTime,
) => startTime.isBefore(otherEndTime) && endTime.isAfter(otherStartTime);

class EventTimeOverlapException implements Exception {
  const EventTimeOverlapException();
}
