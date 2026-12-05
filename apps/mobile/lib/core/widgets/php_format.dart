import 'package:intl/intl.dart';

import '../config/cebu_time.dart';

String php(num amount, {bool decimals = true}) => NumberFormat.currency(
  locale: 'en_PH',
  symbol: '₱',
  decimalDigits: decimals ? 2 : 0,
).format(amount);
String dateLabel(DateTime value) =>
    DateFormat('MMM d, y · h:mm a').format(cebuWallClock(value));
String pretty(String value) => value
    .replaceAll('_', ' ')
    .split(' ')
    .where((s) => s.isNotEmpty)
    .map((s) => s[0].toUpperCase() + s.substring(1))
    .join(' ');
