import '../../timeline/data/timeline_models.dart' show groupedNumber;
import '../data/group_models.dart';

/// The words of a group's page, its About page, its search, the welcome note screen and the page's sheets
/// (GROUPS.md §2.2, §2.7-§2.10.2): LinkedIn's English where LinkedIn has words, the website's elsewhere (decision 2),
/// in one place so a screen and its test say the same sentence.
abstract final class GroupPageWords {
  // --- the toolbar (§2.2.2) --------------------------------------------------------------------------------------

  /// The search look-alike's words while the reader may read the posts.
  static String searchPostsIn(String name) => 'Search for posts in $name';

  // --- the top card (§2.2.3) --------------------------------------------------------------------------------------

  static String coverImage(String name) => '$name group cover image';
  static String logoImage(String name) => '$name group logo';
  static const viewInfo = 'View group info';
  static const notifications = 'Manage group notifications';
  static const activeGroup = 'Active Group';
  static const aboutBadge = 'About the Active Group badge';
  static const earnBadge = 'Earn an Active Group badge';
  static const join = 'Join';
  static const joinGroup = 'Join group';
  static const requested = 'Requested';
  static const accept = 'Accept';
  static const ignore = 'Ignore';
  static const invite = 'Invite';
  static const inviteMembers = 'Invite members to the group';
  static const share = 'Share';
  static const shareGroup = 'Share the group';
  static const manage = 'Manage';
  static const moreOptions = 'More options';
  static const lockedRequested = "Your request is with the group's managers. Its posts open once they approve it.";
  static const lockedInvited = 'You have been invited. Accept the invitation to read its posts.';
  static const acceptingAsks = "Accepting sends a request to the group's managers, who decide who joins.";
  static const requestsToJoin = 'Requests to join';
  static const pendingPosts = 'Pending posts';

  // --- the sections (§2.2.4) --------------------------------------------------------------------------------------

  static const setupTitle = 'Set your group up for success';
  static const dismiss = 'Dismiss';
  static const welcomeTitle = 'Welcome to the group';
  static const welcomeHeading = 'Group admin sent you a welcome note';
  static const welcomeClose = 'Close onboarding suggestion card';
  static const viewNote = 'View note';
  static const aboutTitle = 'About this group';
  static const noDescription = 'This group has no description yet.';
  static const showAll = 'Show all';
  static const showAllAbout = 'Show all information about this group';
  static const activity = 'Activity';
  static const highlights = 'Member highlights';
  static const groupAdmins = 'Group admins';
  static const suggestionsTitle = 'Groups you might be interested in';

  /// "+3 members in the last week" ("+1 member …"; another period "in the last 30 days").
  static String newMembers(int count, int days) {
    final who = count == 1 ? '+1 member' : '+${groupedNumber(count)} members';
    return days == 7 ? '$who in the last week' : '$who in the last $days days';
  }

  /// "3 connections in this group" / "1 connection in this group".
  static String connectionsTitle(int count) =>
      count == 1 ? '1 connection in this group' : '${groupedNumber(count)} connections in this group';

  /// The website's sentence under the faces (`knownOne`, `knownTwo`, `knownTwoMore`, `knownMore`), first names.
  static String knownSentence(int count, List<String> firstNames) {
    String others(int n) => n == 1 ? '1 other connection' : '${groupedNumber(n)} other connections';
    final first = firstNames.isEmpty ? '' : firstNames.first;
    if (count <= 1 || firstNames.isEmpty) return '$first is a member';
    if (firstNames.length >= 2) {
      final second = firstNames[1];
      if (count == 2) return '$first and $second are members';
      return '$first, $second and ${others(count - 2)} are members';
    }
    return '$first and ${others(count - 1)} are members';
  }

  /// One Member highlight (the website's rail sentences): "3 attended IIT Madras", "1 works at …", "4 work in …".
  static String highlight(GroupPeopleFilter filter, int count, String value) {
    final n = groupedNumber(count);
    final one = count == 1;
    return switch (filter) {
      GroupPeopleFilter.school => '$n attended $value',
      GroupPeopleFilter.company => one ? '$n works at $value' : '$n work at $value',
      GroupPeopleFilter.location || GroupPeopleFilter.industry => one ? '$n works in $value' : '$n work in $value',
    };
  }

  /// The admins card's footer: "Show 2 more admins", or "Show more admins" when the API sent its six.
  static String showMoreAdmins(int? more) => more == null ? 'Show more admins' : 'Show $more more admins';

  static String showMoreAdminsSemantics(int? more) =>
      more == null ? 'Show more admins that manage this group' : 'Show $more more admins that manage this group';

  // --- the posts (§2.2.5-§2.2.7, §2.4) ---------------------------------------------------------------------------

  static const all = 'All';
  static const recommended = 'Recommended';
  static const viewAll = 'View all group posts';
  static const viewRecommended = 'View recommended group posts';
  static const noPosts = 'No posts to show';
  static const beFirst = 'Be the first to post in this group.';
  static const nothingYet = 'Nothing has been posted in this group yet.';
  static const tryAgain = 'Try again';
  static const guestPublic = 'Join group to receive updates, add comments and create posts.';
  static const guestPrivate = 'Join group to see what members are talking about.';
  static const startPost = 'Start a post in this group';
  static const posted = 'Posted to the group.';
  static const postedHeld = "Your post is waiting for the group's managers. You will be told when it is visible.";
  static const pinned = 'Post pinned to the top of the group.';
  static const unpinned = 'Post unpinned.';
  static const reported = 'Thanks. A moderator will look at your report.';

  // --- not found (§2.2.8) -----------------------------------------------------------------------------------------

  static const notFoundTitle = 'This group is not available';
  static const notFoundBody = 'It may have been removed, or the link may be wrong.';
  static const seeAllGroups = 'See all groups';

  // --- the sheets (§2.9.1, §2.9.4) -------------------------------------------------------------------------------

  static const shareThisGroup = 'Share this group';
  static const manageGroup = 'Manage group';
  static const editGroup = 'Edit group';
  static const withdrawRequest = 'Withdraw request';
  static const leaveThisGroup = 'Leave this group';
  static const invitePeople = 'Invite people';
  static const badgePosts = 'Posts';
  static const badgePeople = 'People posting or commenting';
  static const badgeStartPost = 'Start a post';

  /// The badge sheet's sentence (the website's `ActiveBadge.body`).
  static String badgeBody(GroupActivityBadge badge) =>
      'A group earns the Active Group badge when at least ${badge.targetPosts} posts from '
      '${badge.targetContributors} different people go up in ${badge.days} days. Everyone who visits the group sees '
      'it.';

  /// "3 of 5", the value held to the target.
  static String ofTarget(int value, int target) =>
      '${groupedNumber(value > target ? target : value)} of '
      '${groupedNumber(target)}';

  // --- About (§2.7) -----------------------------------------------------------------------------------------------

  static const description = 'Description';
  static const details = 'Details';
  static const public = 'Public';
  static const publicValue = 'Anyone, on or off ICR, can see posts in the group.';
  static const private = 'Private';
  static const privateValue = 'Only members can see posts in the group.';
  static const listed = 'Listed';
  static const listedValue = 'It appears in search and suggestions.';
  static const unlisted = 'Unlisted';
  static const unlistedValue = 'Only people with the link or an invitation can find it.';
  static const industry = 'Industry';
  static const location = 'Location';
  static const topics = 'Topics';
  static const created = 'Created';
  static const rules = 'Rules';
  static const approvalTitle = 'Posts require approval';
  static const approvalBody = 'Members’ posts require admin approval before they become visible to others.';

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

  /// "Nov 2026": a short month and the year.
  static String monthYear(DateTime at) {
    final local = at.toLocal();
    return '${_months[local.month - 1]} ${local.year}';
  }

  /// The topics as About lists them: "#hvac · #audits".
  static String topicsLine(List<String> topics) => [for (final t in topics) '#$t'].join(' · ');

  // --- the group search (§2.8) -------------------------------------------------------------------------------------

  static const searchHint = 'Search';
  static const searchPosts = 'Search posts in this group';
  static String searchIn(String name) => 'Search in $name';
  static const searchAll = 'Search all of ICR';
  static String noMatches(String words) => 'No posts match “$words”';
  static const noMatchesBody = 'Try other words, or clear the search to see every post.';

  // --- the welcome note screen (§2.10.2) ---------------------------------------------------------------------------

  static String welcomeTo(String name) => 'Welcome to $name';
  static const adminSentNote = 'Group admin sent you this note';
  static const continueToGroup = 'Continue to group';
  static const close = 'Close';
}

/// One of the setup tips (GROUPS.md §2.2.4 item 1, the website's `GroupSetup.tips`): its id, its words and its
/// action's words.
enum GroupSetupTip {
  approval(
    'Save time with automatic member approval',
    'Eligible members can join this group without admin approval.',
    'Set up automatic approval',
  ),
  welcome('Welcome new members', 'Send new members an automated welcome note when they join.', 'Add welcome note'),
  cover('Add a cover image', 'A cover image helps people recognise your group at a glance.', 'Add a cover image'),
  location(
    'Is this group associated with a location?',
    'Adding a location helps people nearby find your group.',
    'Add location',
  ),
  rules('Set the tone with rules', 'Rules tell members what the group is for and how to take part.', 'Add rules'),
  industries('Add industries', 'Industries help the right people find your group.', 'Add industries'),
  invite('Invite people you know', 'Groups grow fastest when their first members invite people they know.', 'Invite'),
  post('Start the conversation', 'Write the first post so new members know what to share.', 'Start a post');

  const GroupSetupTip(this.title, this.body, this.action);

  final String title;
  final String body;
  final String action;

  /// The id the phone remembers a closed tip by (`GroupsController.dismissTip`).
  String get id => name;
}
