import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart' show showMessage;
import '../../core/util/share_link.dart';
import '../messaging/send_in_message.dart';
import '../timeline/look/li_group_kit.dart' show GroupSheetRow, showGroupSheet;
import '../timeline/look/li_icons.dart' show LiGlyph;

/// Something on Mentorship a member shares with others: a mentor's page, one of the mentor's offerings (a 1:1 call, a
/// programme, a consultation, a resource, a group session) or a group session's page (owner, 28 Dec 2026: "Mentorship
/// Sessions or any offerings from them can be share to the others").
class MentorshipShare {
  const MentorshipShare({required this.title, required this.page, this.line});

  /// A mentor's page: the mentor's name, and the link alone in a message, which the thread draws as the mentor's card.
  factory MentorshipShare.mentor({required String name, required Uri page}) => MentorshipShare(title: name, page: page);

  /// One of a mentor's offerings, listed on the mentor's page: `<offering> by <mentor>` above the mentor's page,
  /// whose card names the mentor. A group session has a page of its own and is shared as [groupSession].
  factory MentorshipShare.offering({required String offering, required String mentor, required Uri mentorPage}) {
    final named = '$offering by $mentor';
    return MentorshipShare(title: named, page: mentorPage, line: named);
  }

  /// A group session: `<session> by <host>` above the session's own page (`/mentorship/groups/<id>`).
  factory MentorshipShare.groupSession({required String id, required String title, required String host}) {
    final named = host.trim().isEmpty ? title : '$title by $host';
    return MentorshipShare(title: named, page: groupSessionPage(id), line: named);
  }

  /// What the phone's share sheet names it (its subject, and the line above the link).
  final String title;

  /// The page it opens on, untagged: a message carries it as it is, so the thread can draw a mentor's card for it.
  final Uri page;

  /// The words above the link in a private message; null sends the link alone.
  final String? line;

  /// The words that wait in the message box: [line] on a line of its own above [page].
  String get message => line == null || line!.trim().isEmpty ? '$page' : '${line!.trim()}\n$page';

  /// [page] tagged as the website tags a share sent through [channel] (`utm_content` from the path: `mentor`,
  /// `group_session`).
  Uri tagged(ShareChannel channel) => shareLink(page, channel);
}

/// A group session's page on the website (`/mentorship/groups/<id>`), which the app opens as its own screen.
Uri groupSessionPage(String id) => AppConfig.sitePage('/mentorship/groups/${Uri.encodeComponent(id)}');

/// The phone's share sheet with [link] under [title].
Future<void> shareViaPhone(BuildContext context, String title, Uri link) =>
    SharePlus.instance.share(ShareParams(text: '$title\n$link', subject: title)).then((_) {});

/// The Share sheet of every mentorship page and offering, drawn as a group's (`showGroupShareSheet`), with the
/// three ways the owner chose (28 Dec 2026):
///
/// - "Send in a private message": the New message sheet, where the member picks anyone on ICR; the conversation
///   opens with [MentorshipShare.message] waiting in its box ([sendInPrivateMessage]), to add to and send;
/// - "Share via…": the phone's share sheet, the address tagged `utm_medium=native`;
/// - "Copy link": the address tagged `utm_medium=copy_link` on the clipboard, and "Link copied.".
///
/// The sheet closes before the chosen way opens, from [context] (the page, or the sheet the Share sat on, whose own
/// messenger then shows "Link copied."). [sendInMessage] and [shareVia] replace the two ways out (a page's
/// navigation, a test).
Future<void> showMentorshipShareSheet(
  BuildContext context,
  MentorshipShare share, {
  Future<void> Function(BuildContext context, String text)? sendInMessage,
  Future<void> Function(BuildContext context, String title, Uri link)? shareVia,
}) async {
  /// Closes the sheet, then opens [way] from [context] while it is still there.
  void open(BuildContext sheet, Future<void> Function() way) {
    Navigator.of(sheet).pop();
    if (context.mounted) unawaited(way());
  }

  Future<void> copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: share.tagged(ShareChannel.copyLink).toString()));
      if (context.mounted) showMessage(context, 'Link copied.');
    } catch (_) {
      if (context.mounted) showMessage(context, 'The link could not be copied.');
    }
  }

  await showGroupSheet<void>(
    context,
    builder: (sheet) => Column(
      key: const ValueKey('mentorship-share-sheet'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GroupSheetRow(
          key: const ValueKey('mentorship-share:message'),
          glyph: LiGlyph.send,
          // The groups sheet's paper plane, at the size LinkedIn inks it (LI-MEM §8).
          glyphSize: 22.6,
          label: 'Send in a private message',
          onTap: () => open(sheet, () => (sendInMessage ?? sendInPrivateMessage)(context, share.message)),
        ),
        GroupSheetRow(
          key: const ValueKey('mentorship-share:via'),
          glyph: LiGlyph.share,
          label: 'Share via…',
          onTap: () =>
              open(sheet, () => (shareVia ?? shareViaPhone)(context, share.title, share.tagged(ShareChannel.native))),
        ),
        GroupSheetRow(
          key: const ValueKey('mentorship-share:copy'),
          glyph: LiGlyph.link,
          label: 'Copy link',
          onTap: () => open(sheet, copy),
        ),
      ],
    ),
  );
}

/// Share in a mentoring page's title bar, left of the bell: the size and grey of the bar's other glyphs (the side
/// screens' calendar, the record's pencil).
class BarShareButton extends StatelessWidget {
  const BarShareButton({super.key, required this.onTap, this.label = 'Share'});

  final VoidCallback onTap;

  /// What a screen reader calls it.
  final String label;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        key: const ValueKey('bar-share'),
        onTap: onTap,
        radius: 24,
        child: const SizedBox(
          width: 40,
          height: 56,
          child: Icon(LucideIcons.share2, size: 19, color: AppColors.onSurfaceVariant),
        ),
      ),
    );
  }
}
