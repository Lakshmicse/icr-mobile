/// My Network's words that more than one of its screens (and its controller) use: LinkedIn's English in sentence case
/// where LinkedIn has words (the captures' text and content-desc), else the website's
/// (`frontend/messages/en/community.json`). The app-wide Title Case pass does not apply here (D6, L3). P08's
/// sentences in `connections/connection_words.dart` are reused, not repeated: toasts such as "You and Asha are now
/// connected." and "Invitation ignored." come from there.
library;

import '../connections/connection_models.dart';
import '../connections/connection_words.dart' show failedSentence, groupedCount;

/// What a refused call says when the API gives no sentence (`PeopleYouMayKnow.failed`).
const mnFailedSentence = failedSentence;

/// A list that could not be read (`ProfileNetwork.couldNotLoad`); the website says nothing for suggestions, the app
/// says this with Try again (web_behaviour.md §15.12).
const mnCouldNotLoad = 'We could not load the list. Try again.';

const mnTryAgain = 'Try again';

/// The tab's and the landing's name (LinkedIn's).
const mnTitle = 'My Network';

/// LinkedIn's row on the landing that opens the page of the reader's lists (L3, D9).
const mnManageMyNetwork = 'Manage my network';

/// LinkedIn's row over the invitations waiting (n11).
const mnInvitesReceived = 'Invites received';

/// LinkedIn's content-desc for the row's arrow (n11).
const mnManageAllInvitations = 'Manage all invitations';

/// The Invitation manager's title (LinkedIn's "Invitation Manager", n19, in sentence case: D6).
const mnInvitationManager = 'Invitation manager';

const mnPeopleYouMayKnow = 'People you may know';

/// The grid of everyone no section holds (LinkedIn's n12 and the website's `suggestionsForYou`).
const mnSuggestionsForYou = 'Suggestions for you';

/// A section's title, as the website names it in the reader's terms (`fromPlace`, `throughConnections`).
String mnSectionTitle(MnSuggestionCohort cohort) {
  final name = cohort.name;
  return name == null ? 'People you may know through your connections' : 'People you may know from $name';
}

/// While a next page of people loads (`loadingMore`).
const mnLoadingMore = 'Loading more people';

/// The suggestion card's Connect, for a screen reader (LinkedIn's content-desc, the website's `connectName`).
String mnConnectName(String name) => 'Invite $name to connect';

/// The card's X, for a screen reader (LinkedIn's content-desc).
String mnDismissName(String name) => 'Remove $name as a suggestion';

/// The card's Pending, for a screen reader (`pendingName`).
String mnPendingName(String name) => 'Pending, press to withdraw the invitation to $name';

/// A photo, for a screen reader (LinkedIn's content-desc).
String mnPhotoOf(String name) => '$name’s profile picture';

/// The Withdraw question in sentence case (`ConnectButton.withdrawTitle`); its body is P08's `withdrawBody`.
const mnWithdrawTitle = 'Withdraw invitation?';

const mnWithdraw = 'Withdraw';
const mnCancel = 'Cancel';

/// The kept row after an accept (`InvitationsPanel.nowConnected`, without the full stop the toast has).
String mnNowConnectedRow(String name) => 'You and $name are now connected';

/// "3 mutual connections" (`InvitationsPanel.mutual`).
String mnMutualCount(int n) => '${groupedCount(n)} ${n == 1 ? 'mutual connection' : 'mutual connections'}';
