/// The network's sentences, as the website words them (`frontend/messages/en/community.json`: `InvitationsPanel`,
/// `MutualConnections`, `ConnectButton`, `ProfileNetwork`; `common.json`: `FollowLists`, `ViewablePhoto`).
///
/// Connecting and the Invitation manager are My Network's, in LinkedIn's sentence case (NETWORK.md D6, L3: the app's
/// Title Case pass does not apply there): "Invite Asha to connect", "Send without a note", "Withdraw invitation?",
/// "Remove Asha from your connections?", "Remove connection", "No new invitations", "Try again". The titles of a
/// member's own lists (their connections, followers, mutual connections), drawn on member pages, keep the app's Title
/// Case. Toasts and body sentences keep the website's case.
library;

/// "1,500": a count grouped in threes, as the website's `formatNumber` prints it in English.
String groupedCount(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (g) => '${g[1]},');

String _plural(int n, String one, String other) => n == 1 ? one : other;

/// "128 connections" (`ProfileNetwork.connections`).
String connectionsCount(int n) => '${groupedCount(n)} ${_plural(n, 'connection', 'connections')}';

/// "41 followers" (`FollowLists.followers`).
String followersCount(int n) => '${groupedCount(n)} ${_plural(n, 'follower', 'followers')}';

/// "12 following" (`FollowLists.following`).
String followingCount(int n) => '${groupedCount(n)} following';

/// "3 mutual connections" (`InvitationsPanel.mutual`, `MutualConnections.count`).
String mutualCount(int n) => '${groupedCount(n)} ${_plural(n, 'mutual connection', 'mutual connections')}';

/// The line under a profile's name naming the connections the reader shares with the member
/// (`MutualConnections.tsx`): two names and the rest counted, two names, one name, or the count alone. [names] are
/// the members the API previews (up to three), in its order. Null when the two share nobody.
String? mutualLine(List<String> names, int count) {
  if (count <= 0) return null;
  final first = names.isNotEmpty ? names[0] : null;
  final second = names.length > 1 ? names[1] : null;
  if (first != null && second != null && count > 2) {
    final others = count - 2;
    return '$first, $second and ${groupedCount(others)} ${_plural(others, 'other mutual connection', 'other mutual connections')}';
  }
  if (first != null && second != null) return '$first and $second are mutual connections';
  if (first != null && count == 1) return '$first is a mutual connection';
  return mutualCount(count);
}

/// The mutual list's title: "3 Mutual Connections" (`MutualConnections.title`, in Title Case).
String mutualListTitle(int n) => '${groupedCount(n)} ${_plural(n, 'Mutual Connection', 'Mutual Connections')}';

/// A member's connections list's title: "128 Connections".
String connectionsListTitle(int n) => '${groupedCount(n)} ${_plural(n, 'Connection', 'Connections')}';

// --- Connect, Pending, Accept, Connected (ConnectButton) ----------------------------------------------------------

/// The invite sheet's title: "Invite Asha to connect" (`ConnectButton.inviteTitle`).
String inviteTitle(String first) => 'Invite $first to connect';

const inviteBody = 'You can add a note to say how you know each other. It is optional.';
const noteLabel = 'Add a note (optional)';
const notePlaceholder = 'For example: we met at the Bengaluru chapter meet.';

/// "12 of 300 characters" (`noteCount`).
String noteCountLine(int used, int max) => '$used of $max characters';

/// The sheet's send button while the note is blank (`sendWithoutNote`), and once it holds anything (`send`).
const sendWithoutNote = 'Send without a note';
const sendInvitation = 'Send';

/// The questions' and the sheet's way out (`cancel`).
const cancelWord = 'Cancel';

String invitationSentToast(String first) => 'Invitation sent to $first.';

/// "You and Asha are now connected." (`nowConnected`, `InvitationsPanel.accepted`).
String nowConnectedToast(String name) => 'You and $name are now connected.';

const ignoredToast = 'Invitation ignored.';

/// The profile's withdrawal (`ConnectButton.withdrawn`).
const profileWithdrawnToast = 'Invitation withdrawn.';

/// The Sent list's withdrawal (`InvitationsPanel.withdrawn`).
String withdrawnToast(String name, int days) =>
    'Invitation to $name withdrawn. You can invite them again in ${groupedCount(days)} ${_plural(days, 'day', 'days')}.';

/// The Withdraw question (`ConnectButton.withdrawTitle`) and its button (`withdraw`).
const withdrawTitle = 'Withdraw invitation?';
const withdrawWord = 'Withdraw';

/// "If you withdraw your invitation to Asha, you cannot invite them again for 21 days." (`withdrawBody`).
String withdrawBody(String first, int days) =>
    'If you withdraw your invitation to $first, you cannot invite them again for ${groupedCount(days)} ${_plural(days, 'day', 'days')}.';

/// "Remove Asha from your connections?" (`ConnectButton.removeTitle`).
String removeTitle(String first) => 'Remove $first from your connections?';

/// The profile's remove button in the question (`ConnectButton.remove`).
const removeConnectionWord = 'Remove connection';

String removeBody(String first) =>
    '$first will not be told. You will each stop following the other, and you can connect again later.';

String removedToast(String first) => '$first is no longer a connection.';

/// What a refused call says when the API gives no sentence (`failed`).
const failedSentence = 'That did not work. Try again.';

// --- The Invitation manager -----------------------------------------------------------------------------------------

const couldNotLoadInvitations = 'We could not load your invitations. Try again.';

/// The tabs (LinkedIn's n19, n20; `received`, `sent`).
const receivedTab = 'Received';
const sentTab = 'Sent';

/// The empty lists (LinkedIn's n19, n20; `noneReceived`, `noneSent`).
const noNewInvitations = 'No new invitations';
const noSentInvitations = 'No sent invitations';

/// A failed read's button (LinkedIn's sentence case).
const tryAgainWord = 'Try again';

/// "You and Asha are now connected", in an accepted row (`nowConnected`, without the toast's full stop).
String nowConnectedRow(String name) => 'You and $name are now connected';

/// The people lists' failure (`ProfileNetwork.couldNotLoad`, `MutualConnections.couldNotLoad`).
const couldNotLoadList = 'We could not load the list. Try again.';

/// "People 3" (`InvitationsPanel.people`): the website's chip. The app's Invitation manager draws LinkedIn's tabs
/// with no chip (D6); kept for any caller.
String peopleChip(int n) => 'People ${groupedCount(n)}';

/// "Sent 3d ago" (`sentAgo`), with the app's own relative time.
String sentAgo(String ago) => 'Sent $ago';

/// A received invitation's line when the two share nobody: when it came ("5d ago"), as LinkedIn's rows say it.
String receivedAgo(String ago) => ago;

/// What a screen reader says for the row's buttons.
String acceptName(String name) => "Accept $name's invitation";
String ignoreName(String name) => "Ignore $name's invitation";
String withdrawName(String name) => 'Withdraw invitation sent to $name';
String messageTo(String name) => 'Send a message to $name';

// --- Follow lists (common.FollowLists) -------------------------------------------------------------------------------

String followersTab(int n) => 'Followers (${groupedCount(n)})';
String followingTab(int n) => 'Following (${groupedCount(n)})';
const noFollowers = 'No followers yet.';
const noFollowing = 'Not following anyone yet.';
const couldNotLoadFollowList = 'Could not load this list. Try again.';

// --- The photo and the cover (common.ViewablePhoto) ------------------------------------------------------------------

String viewPhotoOf(String name) => 'View $name’s photo';
String photoOf(String name) => '$name’s photo';
String viewCoverOf(String name) => 'View $name’s cover image';
String coverOf(String name) => '$name’s cover image';
