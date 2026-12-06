import '../../core/config/cebu_time.dart';

class BookedDateRange {
  final DateTime start, end;

  const BookedDateRange(this.start, this.end);

  static DateTime dayInCebu(DateTime instant) {
    final date = cebuWallClock(instant);
    return DateTime.utc(date.year, date.month, date.day);
  }

  DateTime get firstDay => dayInCebu(start);
  DateTime get lastDay => dayInCebu(end);

  /// [day] is a Cebu calendar date, as supplied by the date picker.
  bool containsDay(DateTime day) {
    final date = DateTime.utc(day.year, day.month, day.day);
    return !date.isBefore(firstDay) && !date.isAfter(lastDay);
  }

  /// Both endpoints count as booked days, regardless of their time of day.
  bool overlapsRange(DateTime start, DateTime end) =>
      !dayInCebu(end).isBefore(firstDay) && !dayInCebu(start).isAfter(lastDay);
}
