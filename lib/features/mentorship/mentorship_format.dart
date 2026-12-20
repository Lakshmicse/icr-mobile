/// How the Mentorship screens word a count they promise rather than state: the
/// design says "8+ Domains" and "Join 3,000+ senior leaders", so a live count is
/// rounded down to a figure that is always true, with a "+".
library;

/// [n] rounded down to the nearest 1, 5, 10, 50 or 500, whichever its size
/// calls for: 8 stays 8, 14 becomes 10, 58 becomes 50, 64 becomes 60, 123
/// becomes 100, 3,120 becomes 3,000. Never rounds up, so "N+" is never a lie.
int roundedDown(int n) {
  if (n <= 0) return 0;
  if (n < 10) return n;
  final step = n < 50
      ? 5
      : n < 100
      ? 10
      : n < 1000
      ? 50
      : 500;
  return n - n % step;
}

/// "8+", "50+", "3,000+": [roundedDown] with a thousands separator and a plus.
String plusCount(int n) => '${groupDigits(roundedDown(n))}+';

/// The pill beside "Explore by Companies": "8+ Domains". Empty when there are
/// none, so the pill is not drawn.
String domainsBadgeFor(int domains) => domains <= 0 ? '' : '${plusCount(domains)} Domains';

/// 1234567 as "1,234,567" (Western grouping, as the designs print numbers).
String groupDigits(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// A Budget (Per Month) band in words: "Free Programme" for mentors who sell no plan, else "Under ₹25,000" for a
/// ceiling on a mentor's cheapest plan (the website's `budgetFree` and `budgetUnder`). Paise show only when there are
/// any (a link may carry an odd amount). Empty when neither is set.
String budgetLabel({bool freeOnly = false, int? maxPlanPaisa}) {
  if (freeOnly) return 'Free Programme';
  if (maxPlanPaisa == null || maxPlanPaisa <= 0) return '';
  final rupees = groupDigits(maxPlanPaisa ~/ 100);
  final paise = maxPlanPaisa % 100;
  return 'Under ₹$rupees${paise == 0 ? '' : '.${paise.toString().padLeft(2, '0')}'}';
}

/// What a mentor card says under the role (the website's `MentorShelfCard`): with reviews, the rating to one place and
/// "(12 reviews)"; else "3 sessions delivered" (the website prints "1 sessions"; the app says "1 session"); else "New
/// to the directory". [rating] is null when there is no star to draw.
typedef MentorStanding = ({String? rating, String text});

MentorStanding mentorStanding({required double rating, required int ratingCount, required int sessionsCompleted}) {
  if (ratingCount > 0) {
    return (rating: rating.toStringAsFixed(1), text: '($ratingCount ${ratingCount == 1 ? 'review' : 'reviews'})');
  }
  if (sessionsCompleted > 0) {
    return (rating: null, text: '$sessionsCompleted ${sessionsCompleted == 1 ? 'session' : 'sessions'} delivered');
  }
  return (rating: null, text: 'New to the directory');
}

/// The pill over a Featured Sessions row (the website's `kickerFor`): a paid session is a "PAID MASTERCLASS"; else
/// its first focus area, else its first competency, else "{mode} CLINIC", always in capitals. [modeWords] is the
/// session's mode in words ("Video Call").
String sessionKicker({
  int? pricePaisa,
  List<String> focusAreas = const [],
  List<String> competencies = const [],
  required String modeWords,
}) {
  if ((pricePaisa ?? 0) > 0) return 'PAID MASTERCLASS';
  final focus = focusAreas.where((f) => f.trim().isNotEmpty).firstOrNull;
  if (focus != null) return focus.trim().toUpperCase();
  final competency = competencies.where((c) => c.trim().isNotEmpty).firstOrNull;
  if (competency != null) return competency.trim().toUpperCase();
  return '$modeWords CLINIC'.toUpperCase();
}

/// A Featured Sessions row's button (the website's `ctaFor`), in the app's Title Case.
enum SessionAction {
  viewSession('View Session'),
  joinWaitlist('Join Waitlist'),
  full('Full'),
  reserveSeat('Reserve a Seat'),
  registerFree('Register Free');

  const SessionAction(this.label);
  final String label;
}

/// Already registered → View Session; no seat left → Join Waitlist on a free session, Full on a paid one; priced →
/// Reserve a Seat; else Register Free. [seatsLeft] null is a session with no cap.
SessionAction sessionAction({String? myStatus, int? seatsLeft, int? pricePaisa}) {
  final paid = (pricePaisa ?? 0) > 0;
  if (myStatus != null && myStatus.isNotEmpty) return SessionAction.viewSession;
  if (seatsLeft == 0) return paid ? SessionAction.full : SessionAction.joinWaitlist;
  if (paid) return SessionAction.reserveSeat;
  return SessionAction.registerFree;
}

const _weekdays = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];
const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];

/// A Featured Sessions row's when line, as the website prints it in capitals: "WED, 17 DEC, 6:30 PM", then " · 4 SEATS
/// LEFT" (" · 1 SEAT LEFT") while seats are left. [at] is read as it is given: pass the local time.
String sessionWhen(DateTime at, {int? seatsLeft}) {
  final hour = at.hour % 12 == 0 ? 12 : at.hour % 12;
  final minute = at.minute.toString().padLeft(2, '0');
  final when =
      '${_weekdays[at.weekday - 1]}, ${at.day} ${_months[at.month - 1]}, $hour:$minute '
      '${at.hour < 12 ? 'AM' : 'PM'}';
  if (seatsLeft == null || seatsLeft <= 0) return when;
  return '$when · $seatsLeft ${seatsLeft == 1 ? 'SEAT' : 'SEATS'} LEFT';
}
