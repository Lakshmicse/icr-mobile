/// How the learner's course page and class calendar write dates, times and counts: on the phone's clock, in the
/// app's style ("5:00 PM", "Mon 1 Dec"). Kept here rather than borrowed from another area, so this folder stands
/// on its own.
library;

const _monthsShort = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
const _monthsLong = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _weekdaysShort = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _weekdaysLong = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];

/// "10:00 AM".
String timeOf(DateTime at) {
  final l = at.toLocal();
  final h = l.hour % 12 == 0 ? 12 : l.hour % 12;
  return '$h:${l.minute.toString().padLeft(2, '0')} ${l.hour < 12 ? 'AM' : 'PM'}';
}

/// "10:00 AM – 1:00 PM".
String timeRange(DateTime from, DateTime to) => '${timeOf(from)} – ${timeOf(to)}';

/// "Mon 1 Dec".
String shortDay(DateTime at) {
  final l = at.toLocal();
  return '${_weekdaysShort[l.weekday - 1]} ${l.day} ${_monthsShort[l.month - 1]}';
}

/// "Monday 1 December".
String longDay(DateTime at) {
  final l = at.toLocal();
  return '${_weekdaysLong[l.weekday - 1]} ${l.day} ${_monthsLong[l.month - 1]}';
}

/// "1 Dec 2026, 5:00 PM".
String dateTimeOf(DateTime at) {
  final l = at.toLocal();
  return '${l.day} ${_monthsShort[l.month - 1]} ${l.year}, ${timeOf(l)}';
}

/// "December 2026".
String monthYear(DateTime month) => '${_monthsLong[month.month - 1]} ${month.year}';

/// "December".
String monthName(DateTime month) => _monthsLong[month.month - 1];

/// "1:05" or "1:02:05", a video's length (`videoClock`, the same in every language).
String videoClock(int? totalSec) {
  final s = (totalSec ?? 0) < 0 ? 0 : (totalSec ?? 0);
  final h = s ~/ 3600;
  final m = (s % 3600) ~/ 60;
  final sec = s % 60;
  String two(int n) => n.toString().padLeft(2, '0');
  return h > 0 ? '$h:${two(m)}:${two(sec)}' : '$m:${two(sec)}';
}

/// "3 of 8 done".
String doneOfTotal(int done, int total) => '$done of $total done';

/// "3 classes", "1 class".
String classCount(int n) => n == 1 ? '1 class' : '$n classes';

/// "All 8 classes held", "1 class, all held".
String allClassesHeld(int n) => n == 1 ? '1 class, all held' : 'All $n classes held';

/// "3 of 4 sessions held".
String attendedOfHeld(int attended, int held) => '$attended of $held sessions held';

/// A score as the API keeps it: "8", "7.5".
String scoreLabel(num? score) {
  if (score == null) return '0';
  return score == score.roundToDouble() ? '${score.round()}' : '$score';
}
