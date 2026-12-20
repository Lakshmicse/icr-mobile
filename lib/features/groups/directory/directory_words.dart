import '../../timeline/data/timeline_models.dart' show groupedNumber;

/// The Groups page's words (GROUPS.md §2.1, decision 2): LinkedIn's where it has words, sentence case, with "My
/// groups" for LinkedIn's "Your groups" (the owner's rule); the website's (`frontend/messages/en/groups.json`,
/// `GroupsPage.*`) everywhere LinkedIn has none.
abstract final class GroupsPageWords {
  /// The toolbar's title and its text button ("Create a new group" for screen readers, LinkedIn's description).
  static const title = 'Groups';
  static const create = 'Create';
  static const createLabel = 'Create a new group';

  /// The three tabs, in order (`GroupsTab`).
  static const tabs = ['My groups', 'Requested', 'Discover'];

  // --- My groups ------------------------------------------------------------------------------------------------------

  /// The invitations section's title: "Invitations (2)" (`GroupsPage.invitationsTitle`).
  static String invitations(int count) => count == 0 ? 'Invitations' : 'Invitations (${groupedNumber(count)})';

  /// An invitation's sentence, in three runs (the names drawn heavier): "`<inviter> invited you to join <group>`"
  /// (`invitedBy`), or "`You were invited to join <group>`" when the inviter's account is gone (`invitedPlain`).
  static const invitedYou = ' invited you to join ';
  static const youWereInvited = 'You were invited to join ';

  /// Under an invitation an ordinary member sent to a group that would not let the reader in at once
  /// (`invitationNeedsApproval`).
  static const needsApproval = "Accepting sends a request to the group's managers, who decide who joins.";

  /// The invitation's two buttons, and what a screen reader says of them (`ignoreNamed`, `acceptNamed`).
  static const ignore = 'Ignore';
  static const accept = 'Accept';
  static String ignoreNamed(String group) => 'Ignore the invitation to join $group';
  static String acceptNamed(String group) => 'Accept the invitation to join $group';

  /// A row of My groups or Requested, for a screen reader ("`<name>, <N> members`"), and its ⋮ (LinkedIn's).
  static String rowLabel(String name, String members) => '$name, $members';
  static String rowMore(String name) => '$name group more action';

  /// The footer under My groups (LI-MEM §11.1): the link, then the rest of the sentence.
  static const footerLink = 'Search';
  static const footerRest = ' other trusted communities that share and support your goals.';

  /// My groups with no group (LinkedIn's, LI-OUT §3.3).
  static const emptyTitle = 'Discover groups';
  static const emptyBody = 'Discover trusted groups that share and support your goals.';
  static const discover = 'Discover';

  /// A My groups row's ⋮ sheet (decision 73).
  static const shareGroup = 'Share this group';
  static const manageNotifications = 'Manage group notifications';
  static const leaveGroup = 'Leave this group';

  // --- Requested ------------------------------------------------------------------------------------------------------

  /// A Requested row's button (`GroupsPage.withdraw`).
  static const withdraw = 'Withdraw';

  /// Requested with no request (decision 44: LinkedIn's layout, the website's words).
  static const noRequestsTitle = 'You have no pending requests';
  static const noRequestsBody =
      'When you request to join a group, your request will appear here until it is reviewed by the group admins.';

  // --- Discover -------------------------------------------------------------------------------------------------------

  /// The search field's hint (`searchPlaceholder`).
  static const searchHint = 'Search groups';

  /// The count line (`found`): "No groups found", "1 group found", "12 groups found".
  static String found(int count) => switch (count) {
    0 => 'No groups found',
    1 => '1 group found',
    _ => '${groupedNumber(count)} groups found',
  };

  /// Nothing found: for [words] (`noneFound`), or in a directory with no group at all (`noneYet`).
  static String noneFound(String words) => 'No group matches "$words".';
  static const noneYet = 'There are no groups yet. Start the first one.';

  // --- every list -----------------------------------------------------------------------------------------------------

  /// Under a failed read's sentence (the API's own words).
  static const tryAgain = 'Try again';

  /// When a failure brought no sentence of the API's.
  static const failed = 'That did not work. Try again.';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// How long ago [at] was, as the website's `timeAgo` writes it in English (WEB §0): "just now" (under a minute),
/// "4m ago", "3h ago", "6d ago", then the day ("3 Dec 2026", on the phone's calendar).
String groupsTimeAgo(DateTime at, DateTime now) {
  final seconds = now.difference(at).inSeconds;
  final minutes = seconds ~/ 60;
  final hours = minutes ~/ 60;
  final days = hours ~/ 24;
  if (seconds < 60) return 'just now';
  if (minutes < 60) return '${minutes}m ago';
  if (hours < 24) return '${hours}h ago';
  if (days < 7) return '${days}d ago';
  final day = at.toLocal();
  return '${day.day} ${_months[day.month - 1]} ${day.year}';
}
