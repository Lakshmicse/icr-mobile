import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/util/app_actions.dart';
import '../../core/util/links.dart';
import '../account/members/block_member.dart' as block;
import '../feed/feed_models.dart';
import '../forum/widgets/forum_sheets.dart' show showReportSheet;
import '../media/video_player_screen.dart' as media;
import '../messaging/messaging_launcher.dart';
import '../notifications/notifications_screen.dart' as notifications;
import '../shell/app_shell.dart';
import '../shell/icr_bottom_nav.dart' show AppTab;
import 'data/timeline_models.dart';
import 'timeline_controller.dart';

/// Opens a record by its id (a member, a company).
typedef TimelineIdOpener = Future<void> Function(BuildContext context, String id);

/// Opens a page by its address: a path of the website (`/groups/<slug>`) or a link in a post's words.
typedef TimelinePathOpener = Future<void> Function(BuildContext context, String path);

/// Opens a screen that needs nothing but where it is opened from.
typedef TimelineScreenOpener = Future<void> Function(BuildContext context);

/// Messages: the inbox, or a conversation with one person ([userId]).
typedef TimelineMessagesOpener = Future<void> Function(BuildContext context, {String? userId});

/// The report form for a post, or for one of its comments ([reply]); true once sent.
typedef TimelineReporter = Future<bool> Function(BuildContext context, FeedPost post, {FeedReply? reply});

/// `Block <name>?` then the block; true once blocked.
typedef TimelineBlocker = Future<bool> Function(BuildContext context, FeedAuthor member);

/// The phone's share sheet with words and a link ("Share via").
typedef TimelineSharer = Future<void> Function(BuildContext context, String text, Uri link);

/// Puts a link on the clipboard ("Copy link").
typedef TimelineCopier = Future<void> Function(BuildContext context, Uri link);

/// A row's "Show all": the tab its records live in.
typedef TimelineRailOpener = void Function(BuildContext context, RailKind kind);

/// The timeline's ways out to the rest of the app: a member's profile, a company, a page of the website, Messages,
/// the video player, the bell, search, the profile drawer, the report form, blocking, sharing. The cards, rows,
/// sheets and the post page call these (read with `context.read<TimelineNav>()`, provided by `TimelineScope`) and
/// never reach for an app-level helper themselves, so a test hands in its own and the app wires them once.
///
/// [TimelineNav.app] wires them to what the app already has; `app.dart` may pass its own screen openers instead.
class TimelineNav {
  const TimelineNav({
    required this.openProfile,
    required this.openCompany,
    required this.openPath,
    required this.openLink,
    required this.openMessages,
    required this.openVideo,
    required this.openNotifications,
    required this.openSearch,
    required this.openAccount,
    required this.openRailTab,
    required this.report,
    required this.confirmBlock,
    required this.share,
    required this.copyLink,
  });

  /// The app's own helpers. Any of them may be replaced: `app.dart` hands in its native screen openers where it
  /// prefers them to the website's paths (which reach the same screens through `SiteRoutes`).
  factory TimelineNav.app({
    TimelineIdOpener? openProfile,
    TimelineIdOpener? openCompany,
    TimelinePathOpener? openPath,
    TimelinePathOpener? openLink,
    TimelineMessagesOpener? openMessages,
    TimelinePathOpener? openVideo,
    TimelineScreenOpener? openNotifications,
    TimelineScreenOpener? openSearch,
    TimelineScreenOpener? openAccount,
    TimelineRailOpener? openRailTab,
    TimelineReporter? report,
    TimelineBlocker? confirmBlock,
    TimelineSharer? share,
    TimelineCopier? copyLink,
  }) => TimelineNav(
    openProfile: openProfile ?? _openProfile,
    openCompany: openCompany ?? _openCompany,
    openPath: openPath ?? openSitePage,
    openLink: openLink ?? _openLink,
    openMessages: openMessages ?? _openMessages,
    openVideo: openVideo ?? (context, url) => media.openVideo(context, url),
    openNotifications: openNotifications ?? (context) => notifications.openNotifications(context),
    openSearch: openSearch ?? _openSearch,
    openAccount: openAccount ?? _openAccount,
    openRailTab: openRailTab ?? _openRailTab,
    report: report ?? reportThroughController,
    confirmBlock: confirmBlock ?? _confirmBlock,
    share: share ?? _share,
    copyLink: copyLink ?? _copyLink,
  );

  /// A member's public profile (a name, a photo, a mention).
  final TimelineIdOpener openProfile;

  /// A company's page (a company mention).
  final TimelineIdOpener openCompany;

  /// A page of the website by its path (`/groups/<slug>`, a rail record's `href`, `/blogs/<slug>`): the app's own
  /// screen when it has one, else its web view.
  final TimelinePathOpener openPath;

  /// A link in a post's words: a path or an ICR address in the app, any other site in the browser.
  final TimelinePathOpener openLink;

  /// Messages: the inbox, or the reader's conversation with [userId] (`Message <name>`).
  final TimelineMessagesOpener openMessages;

  /// The video player, full screen.
  final TimelinePathOpener openVideo;

  /// The notifications (the header's bell).
  final TimelineScreenOpener openNotifications;

  /// The global search (the header's search pill).
  final TimelineScreenOpener openSearch;

  /// ICR's profile drawer (the header's photo).
  final TimelineScreenOpener openAccount;

  /// A row's "Show all": Jobs, Learning, the Market Place or Mentorship.
  final TimelineRailOpener openRailTab;

  /// "Report post" / "Report comment": the app's report form, sent through the timeline's controller.
  final TimelineReporter report;

  /// `Block <name>`: the app's confirmation, then the block (the controller hears of it and drops their posts).
  final TimelineBlocker confirmBlock;

  /// "Share via": the phone's share sheet.
  final TimelineSharer share;

  /// "Copy link".
  final TimelineCopier copyLink;

  /// The report form for [post] (or [reply]), sent through the [TimelineController] above [context]: a post reported
  /// takes the reported panel's place on the timeline at once; a comment stays. True once sent.
  static Future<bool> reportThroughController(BuildContext context, FeedPost post, {FeedReply? reply}) {
    final controller = context.read<TimelineController>();
    final one = reply;
    return showReportSheet(
      context,
      reply: one != null,
      onSend: (reason, note) => one == null
          ? controller.reportPost(post, reason, note: note)
          : controller.reportReply(one, reason, note: note),
    );
  }

  static Future<void> _openProfile(BuildContext context, String userId) =>
      openSitePage(context, '/members/${Uri.encodeComponent(userId)}');

  static Future<void> _openCompany(BuildContext context, String companyId) =>
      openSitePage(context, '/companies/${Uri.encodeComponent(companyId)}');

  /// A path stays a page of ICR; a full address goes where `openUrl` sends it (ICR's own in the app).
  static Future<void> _openLink(BuildContext context, String href) {
    final link = href.trim();
    if (link.startsWith('/')) return openSitePage(context, link);
    final uri = Uri.tryParse(link.startsWith('www.') ? 'https://$link' : link);
    if (uri == null || !uri.hasScheme) return Future.value();
    return openUrl(context, uri);
  }

  static Future<void> _openMessages(BuildContext context, {String? userId}) async {
    if (userId != null) {
      await MessagingLauncher.withPerson(context, userId);
      return;
    }
    final inbox = AppActions.openMessages;
    if (inbox != null) return inbox(context);
    return MessagingLauncher.openInbox(context);
  }

  static Future<void> _openSearch(BuildContext context) => AppActions.openSearch?.call(context) ?? Future.value();

  static Future<void> _openAccount(BuildContext context) async => AppShell.openDrawer(context);

  static void _openRailTab(BuildContext context, RailKind kind) => AppShell.goToTab(context, switch (kind) {
    RailKind.jobs => AppTab.jobs,
    RailKind.learning => AppTab.learning,
    RailKind.marketplace => AppTab.marketplace,
    RailKind.mentors => AppTab.mentorship,
  });

  static Future<bool> _confirmBlock(BuildContext context, FeedAuthor member) =>
      block.confirmBlock(context, memberId: member.id, name: member.name);

  static Future<void> _share(BuildContext context, String text, Uri link) async {
    final words = text.trim();
    await SharePlus.instance.share(
      ShareParams(text: words.isEmpty ? link.toString() : '$words\n$link', subject: words.isEmpty ? null : words),
    );
  }

  static Future<void> _copyLink(BuildContext context, Uri link) =>
      Clipboard.setData(ClipboardData(text: link.toString()));
}
