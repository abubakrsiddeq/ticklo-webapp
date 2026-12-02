import 'package:intl/intl.dart';

// Same rules as web/lib/format.ts: money is stored in paisa (integer),
// times in UTC and always shown in Pakistan time (PKT, UTC+5, no DST).

const _pktOffset = Duration(hours: 5);

DateTime toPkt(DateTime utc) => utc.toUtc().add(_pktOffset);

final _rupees = NumberFormat.decimalPattern('en_US');
final _rupeesFraction = NumberFormat('#,##0.00', 'en_US');

/// 150000 -> "Rs 1,500"; 0 -> "Free" when [freeLabel] is given.
String formatPkr(int paisa, {String? freeLabel}) {
  if (paisa == 0 && freeLabel != null) return freeLabel;
  final hasFraction = paisa % 100 != 0;
  final value = paisa / 100;
  return 'Rs ${hasFraction ? _rupeesFraction.format(value) : _rupees.format(value.round())}';
}

/// "Sat, 14 Dec 2026"
String formatDate(DateTime utc) => DateFormat('EEE, d MMM y', 'en_US').format(toPkt(utc));

/// "6:00 PM"
String formatTime(DateTime utc) => DateFormat('h:mm a', 'en_US').format(toPkt(utc));

/// "Sat, 14 Dec 2026 · 6:00 PM to 11:00 PM PKT"
String formatEventRange(DateTime start, DateTime end) {
  if (formatDate(start) == formatDate(end)) {
    return '${formatDate(start)} · ${formatTime(start)} to ${formatTime(end)} PKT';
  }
  return '${formatDate(start)}, ${formatTime(start)} to ${formatDate(end)}, ${formatTime(end)} PKT';
}

/// Day and month for the date badge on event cards: ("14", "DEC").
(String, String) dateBadge(DateTime utc) {
  final d = toPkt(utc);
  return (d.day.toString(), DateFormat('MMM', 'en_US').format(d).toUpperCase());
}

/// Price label on event cards, like the web: "Free", "Free+" or "From Rs 500".
String priceFrom(List<int> prices) {
  if (prices.isEmpty) return '';
  final min = prices.reduce((a, b) => a < b ? a : b);
  final max = prices.reduce((a, b) => a > b ? a : b);
  if (max == 0) return 'Free';
  return min == 0 ? 'Free+' : 'From ${formatPkr(min)}';
}

/// "14 Dec, 6:00 PM" (compact, like the web's formatShortDateTime)
String formatShortDateTime(DateTime utc) => '${DateFormat('d MMM', 'en_US').format(toPkt(utc))}, ${formatTime(utc)}';

/// "Sat, 19 Dec" (cards, no year)
String formatDay(DateTime utc) => DateFormat('EEE, d MMM', 'en_US').format(toPkt(utc));

/// Card line: "Sat, 19 Dec · 6:00 PM", or "9 to 11 Jan" for an event over several days.
String formatWhen(DateTime start, DateTime end) {
  final s = toPkt(start);
  final e = toPkt(end);
  final sameDay = s.year == e.year && s.month == e.month && s.day == e.day;
  if (sameDay || e.difference(s).inHours < 20) return '${formatDay(start)} · ${formatTime(start)}';
  if (s.month == e.month) return '${s.day} to ${e.day} ${DateFormat('MMM', 'en_US').format(e)}';
  return '${DateFormat('d MMM', 'en_US').format(s)} to ${DateFormat('d MMM', 'en_US').format(e)}';
}

/// "Today · 6:00 PM", "Tomorrow · 6:00 PM" or the day, for things happening soon.
String formatRelativeDay(DateTime utc, DateTime now) {
  final d = toPkt(utc);
  final n = toPkt(now);
  final days = DateTime(d.year, d.month, d.day).difference(DateTime(n.year, n.month, n.day)).inDays;
  if (days == 0) return 'Today · ${formatTime(utc)}';
  if (days == 1) return 'Tomorrow · ${formatTime(utc)}';
  return '${formatDay(utc)} · ${formatTime(utc)}';
}
