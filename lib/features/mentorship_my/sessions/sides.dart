/// The two sides of mentoring, as the website splits `/mentorship/my` (15 Nov 2026): **My Mentor Engagements**, the
/// people the member mentors, and **My Mentoring Sessions**, the mentors they learn from. Each screen has the same five
/// fixed tabs; these are their names, the screens' titles and captions, and the website paths that open them.
library;

export '../my_mentoring_controller.dart' show MentoringSide;

/// My Mentor Engagements' tabs, in order. [name] is the website's `?sub=` word.
enum MentorTab {
  mentees('Mentees'),
  upcoming('Upcoming'),
  past('Past'),
  requests('Requests'),
  goals('Goals');

  const MentorTab(this.label);
  final String label;

  /// The tab a `?sub=` word names; null for none or a word no tab has.
  static MentorTab? fromSub(String? sub) {
    for (final t in values) {
      if (t.name == sub) return t;
    }
    return null;
  }
}

/// My Mentoring Sessions' tabs, in order. [name] is the website's `?sub=` word.
enum MenteeTab {
  mentors('Mentors'),
  upcoming('Upcoming'),
  past('Past'),
  requests('Requests'),
  goals('Goals');

  const MenteeTab(this.label);
  final String label;

  /// The tab a `?sub=` word names; null for none or a word no tab has.
  static MenteeTab? fromSub(String? sub) {
    for (final t in values) {
      if (t.name == sub) return t;
    }
    return null;
  }
}

const mentorSideTitle = 'My Mentor Engagements';
const mentorSideCaption = 'Manage mentoring relationships where you provide guidance to other professionals.';
const menteeSideTitle = 'My Mentoring Sessions';

/// The website's caption without its "other", which read as if the member were a mentor (the approved design, 07).
const menteeSideCaption = 'Manage your learning and development engagements with mentors.';

/// `/mentorship/my?tab=work[&sub=<tab>][&focus=<id>]`: My Mentor Engagements, on [tab], with [focusId] ringed.
String mentorSidePath({MentorTab? tab, String? focusId}) => [
  '/mentorship/my?tab=work',
  if (tab != null) 'sub=${tab.name}',
  if (focusId != null && focusId.isNotEmpty) 'focus=${Uri.encodeQueryComponent(focusId)}',
].join('&');

/// `/mentorship/my?tab=purchases[&sub=<tab>][&purchase=<id>]`: My Mentoring Sessions, on [tab], with [purchaseId]'s
/// row ringed.
String menteeSidePath({MenteeTab? tab, String? purchaseId}) => [
  '/mentorship/my?tab=purchases',
  if (tab != null) 'sub=${tab.name}',
  if (purchaseId != null && purchaseId.isNotEmpty) 'purchase=${Uri.encodeQueryComponent(purchaseId)}',
].join('&');
