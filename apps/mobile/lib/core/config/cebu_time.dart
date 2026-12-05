/// Pickup times are entered in Cebu (UTC+8), including on a visitor's phone.
const cebuOffset = Duration(hours: 8);

// The returned fields represent the Cebu wall clock, for display only.
DateTime cebuWallClock(DateTime instant) => instant.toUtc().add(cebuOffset);

DateTime cebuInstant(
  int year,
  int month,
  int day,
  int hour, [
  int minute = 0,
]) => DateTime.utc(year, month, day, hour, minute).subtract(cebuOffset);
