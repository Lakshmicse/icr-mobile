/// The words of My Network's Following and followers page (NETWORK.md D8). LinkedIn's English where LinkedIn has words
/// for the thing (its "People I follow" page, capture `n01`), else the website's (`community.FollowingPanel`,
/// `frontend/messages/en/community.json`). Sentence case: the app-wide Title Case pass does not apply here (L3).
library;

import '../../connections/connection_words.dart' show groupedCount;

/// The page's title: the website's ("{name}'s Network", the reader's first name), which names neither tab, so the
/// tabs never repeat it (the owner's rule). With no first name known, "Network", the website's title for the same two
/// lists opened from a profile (and the app's `FollowListsScreen`).
String mnFollowTitle(String? firstName) {
  final name = firstName?.trim() ?? '';
  return name.isEmpty ? 'Network' : "$name's Network";
}

/// The tabs (`followingTab`, `followersTab`; LinkedIn's words too).
const mnFollowingTab = 'Following';
const mnFollowersTab = 'Followers';

/// The line over the Following list (`followingCount`, LinkedIn's desktop sentence): only once there are rows.
String mnFollowingCount(int n) =>
    'You are following ${groupedCount(n)} ${n == 1 ? 'person' : 'people'} out of your network';

/// The line over the Followers list (`followersCount`).
String mnFollowersCount(int n) => '${groupedCount(n)} ${n == 1 ? 'person follows' : 'people follow'} you';

/// An empty Following list. The tab lists only people followed outside one's connections (`outside=connections`, as
/// the website's), and connecting makes the two follow each other, so a member whose follows are all connections
/// does follow people: LinkedIn's sentence under its picture (`n01`, "Looks like you are not following anyone.",
/// over a list that holds connections too) would not be true here. Worded for this list, in the count line's terms.
const mnNoneFollowing = 'You are not following anyone outside your connections.';

/// An empty Following list for a reader with connections: the same sentence, then why their connections are not in
/// it, with [mnSeeConnections] under it to open them. Connecting makes the two follow each other, so each
/// connection's profile says "Following" while this tab, which leaves connections out as the website's does, is
/// empty: a tester read the two together as a fault (22 Dec 2026).
const mnNoneFollowingConnected =
    '$mnNoneFollowing When you connect with someone, you follow each other, and they are listed in Connections.';

/// The button under [mnNoneFollowingConnected]: opens the reader's Connections.
const mnSeeConnections = 'See connections';

/// An empty Followers list: not captured on LinkedIn, so the website's (`noneFollowers`).
const mnNoneFollowers = 'Nobody follows you yet.';

/// The Unfollow question (`unfollowTitle`: the full name; `unfollowBody`: the first name).
String mnUnfollowTitle(String fullName) => 'Unfollow $fullName?';

String mnUnfollowBody(String firstName) =>
    "You will stop seeing $firstName's posts on your timeline. $firstName will not be told.";

const mnUnfollow = 'Unfollow';
