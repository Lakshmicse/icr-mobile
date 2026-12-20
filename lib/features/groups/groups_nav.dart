import 'package:flutter/widgets.dart';

import '../../core/util/app_actions.dart';
import '../feed/feed_models.dart';
import '../messaging/conversation_controller.dart' show DraftStore;
import '../messaging/messaging_launcher.dart';
import '../messaging/widgets/new_message_sheet.dart';
import '../search/search_screen.dart' show openGlobalSearch;
import '../timeline/composer/post_composer.dart' show openPostComposer;
import 'data/group_models.dart';
import 'directory/groups_screen.dart';
import 'form/group_form_screen.dart';
import 'manage/join_rules_screen.dart';
import 'manage/manage_screen.dart';
import 'manage/pending_posts_screen.dart';
import 'manage/welcome_note_editor.dart';
import 'page/about_screen.dart';
import 'page/group_page_screen.dart';
import 'page/group_search_screen.dart';
import 'page/welcome_note_screen.dart';
import 'people/invite_screen.dart';
import 'people/people_screen.dart';

/// Opens the Groups page.
typedef GroupsOpener =
    Future<void> Function(BuildContext context, {GroupsTab tab, String? search, bool showInvitations, bool replace});

/// Opens a group's page.
typedef GroupOpener =
    Future<void> Function(BuildContext context, String slug, {GroupSummary? seed, GroupLegacyTab? tab, bool replace});

/// Opens a page about one group, read already.
typedef GroupPageOpener = Future<void> Function(BuildContext context, GroupDetail group);

/// Opens a page that edits one group and answers it as saved (null when left).
typedef GroupEditorOpener = Future<GroupDetail?> Function(BuildContext context, GroupDetail group);

/// Opens the people page.
typedef GroupPeopleOpener = Future<void> Function(BuildContext context, String slug, {GroupPeopleList list});

/// Opens Manage group.
typedef GroupManageOpener = Future<void> Function(BuildContext context, String slug, {GroupManageSection? section});

/// Opens the welcome note screen.
typedef GroupWelcomeOpener =
    Future<void> Function(
      BuildContext context,
      GroupDetail group,
      GroupWelcome welcome, {
      bool justJoined,
      bool openGroupAfter,
    });

/// The groups feature's ways in and out (GROUPS.md §5.2), read with `context.read<GroupsNav>()` (provided by
/// `app.dart` and `GroupsScope`): each screen of the feature, and the three ways out it needs (the global search, a
/// new message, the post box). [GroupsNav.app] wires the entry points of §5.1; a test hands in a spy
/// (`GroupsNavSpy`, `test/helpers/groups_harness.dart`), as `TimelineNav` does for Home.
class GroupsNav {
  const GroupsNav({
    required this.openGroups,
    required this.openGroup,
    required this.openAbout,
    required this.openPeople,
    required this.openInvite,
    required this.openManage,
    required this.openPendingPosts,
    required this.openJoinRules,
    required this.openWelcomeEditor,
    required this.openCreate,
    required this.openEdit,
    required this.openSearch,
    required this.openWelcome,
    required this.searchAll,
    required this.sendInMessage,
    required this.shareInPost,
    required this.composeInGroup,
  });

  /// The app's own screens and ways out; any of them may be replaced.
  factory GroupsNav.app({
    GroupsOpener? openGroups,
    GroupOpener? openGroup,
    GroupPageOpener? openAbout,
    GroupPeopleOpener? openPeople,
    GroupPageOpener? openInvite,
    GroupManageOpener? openManage,
    Future<void> Function(BuildContext context, String slug)? openPendingPosts,
    GroupEditorOpener? openJoinRules,
    GroupEditorOpener? openWelcomeEditor,
    Future<GroupDetail?> Function(BuildContext context)? openCreate,
    GroupEditorOpener? openEdit,
    GroupPageOpener? openSearch,
    GroupWelcomeOpener? openWelcome,
    Future<void> Function(BuildContext context, String words)? searchAll,
    Future<void> Function(BuildContext context, Uri address)? sendInMessage,
    Future<void> Function(BuildContext context, String words)? shareInPost,
    Future<FeedPost?> Function(BuildContext context, GroupDetail group)? composeInGroup,
  }) => GroupsNav(
    openGroups: openGroups ?? openGroupsScreen,
    openGroup: openGroup ?? openGroupScreen,
    openAbout: openAbout ?? openGroupAbout,
    openPeople: openPeople ?? openGroupPeople,
    openInvite: openInvite ?? openGroupInvite,
    openManage: openManage ?? openGroupManage,
    openPendingPosts: openPendingPosts ?? openGroupPendingPosts,
    openJoinRules: openJoinRules ?? openGroupJoinRules,
    openWelcomeEditor: openWelcomeEditor ?? openGroupWelcomeEditor,
    openCreate: openCreate ?? (context) => openGroupForm(context),
    openEdit: openEdit ?? (context, group) => openGroupForm(context, editing: group),
    openSearch: openSearch ?? openGroupSearch,
    openWelcome: openWelcome ?? openGroupWelcome,
    // The app's search, which `app.dart` binds under the bell's host (`ShellInboxHost`): a group's page sits above the
    // tabs' controllers and the bell's counts its hits and places read. Without the app (a test), the global search
    // from [context].
    searchAll: searchAll ?? (context, words) => (AppActions.openSearch ?? openGlobalSearch)(context, query: words),
    sendInMessage: sendInMessage ?? _sendInMessage,
    shareInPost: shareInPost ?? (context, words) => openPostComposer(context, initialText: words),
    composeInGroup: composeInGroup ?? _composeInGroup,
  );

  /// The Groups page (`openGroupsScreen`).
  final GroupsOpener openGroups;

  /// A group's page (`openGroupScreen`).
  final GroupOpener openGroup;

  /// About this group (`openGroupAbout`).
  final GroupPageOpener openAbout;

  /// The people page (`openGroupPeople`).
  final GroupPeopleOpener openPeople;

  /// Invite people (`openGroupInvite`).
  final GroupPageOpener openInvite;

  /// Manage group (`openGroupManage`).
  final GroupManageOpener openManage;

  /// Pending posts (`openGroupPendingPosts`).
  final Future<void> Function(BuildContext context, String slug) openPendingPosts;

  /// Automatic approval (`openGroupJoinRules`).
  final GroupEditorOpener openJoinRules;

  /// The welcome note editor (`openGroupWelcomeEditor`).
  final GroupEditorOpener openWelcomeEditor;

  /// Create a new group (`openGroupForm()`).
  final Future<GroupDetail?> Function(BuildContext context) openCreate;

  /// Edit group (`openGroupForm(editing:)`).
  final GroupEditorOpener openEdit;

  /// Search in this group (`openGroupSearch`).
  final GroupPageOpener openSearch;

  /// The welcome note screen (`openGroupWelcome`).
  final GroupWelcomeOpener openWelcome;

  /// "Search all of ICR": the global search with [words] typed (`AppActions.openSearch`, the app's search bound under
  /// the bell's host, else `openGlobalSearch(context, query:)`).
  final Future<void> Function(BuildContext context, String words) searchAll;

  /// "Send in a private message": the New message sheet; the conversation it starts opens with [address] waiting in
  /// its box (decision 54).
  final Future<void> Function(BuildContext context, Uri address) sendInMessage;

  /// "Share in a post": the post box opening on [words] (`openPostComposer(initialText:)`), keeping no draft.
  final Future<void> Function(BuildContext context, String words) shareInPost;

  /// The compose button: the post box fixed to the group (`openPostComposer(place: group.asPlace, placeNotice:
  /// postsHeld ? heldHint : null)`): the post as written, or null.
  final Future<FeedPost?> Function(BuildContext context, GroupDetail group) composeInGroup;

  /// The line under the box's head in a group whose managers review posts (the website's `GroupFeed.heldHint`).
  static const heldHint = 'Posts in this group are reviewed by its managers before the group sees them.';

  static Future<void> _sendInMessage(BuildContext context, Uri address) async {
    final id = await showNewMessage(context, MessagingLauncher.repositoryOf(context));
    if (id == null || id.isEmpty || !context.mounted) return;
    DraftStore.save(id, address.toString());
    await MessagingLauncher.openConversation(context, id);
  }

  static Future<FeedPost?> _composeInGroup(BuildContext context, GroupDetail group) =>
      openPostComposer(context, place: group.asPlace, placeNotice: group.viewer.postsHeld ? heldHint : null);
}
