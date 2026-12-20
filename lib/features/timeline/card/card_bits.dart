import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_nav.dart';
import 'post_text.dart';

/// The API's sentence (or the controller's) for something the reader did that did not go through, as a snackbar;
/// nothing when [message] is null (the action worked).
void showCardMessage(BuildContext context, String? message) {
  if (message == null || message.isEmpty) return;
  ScaffoldMessenger.maybeOf(context)
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Opens what a link in a post's words points at, through the timeline's [TimelineNav] (HOME_TIMELINE.md §1.8: links,
/// hashtags and mentions keep their own taps): a member's profile, a company's page, the Community's posts with a tag
/// (`/community?tag=<topic>`, as the website links `#topic`), a page of ICR, or a web address.
Future<void> openPostLink(BuildContext context, PostLink link) {
  final nav = context.read<TimelineNav>();
  return switch (link.kind) {
    PostLinkKind.member => nav.openProfile(context, link.value),
    PostLinkKind.company => nav.openCompany(context, link.value),
    PostLinkKind.hashtag => nav.openPath(context, '/community?tag=${Uri.encodeQueryComponent(link.value)}'),
    PostLinkKind.path => nav.openPath(context, link.value),
    PostLinkKind.web => nav.openLink(context, link.value),
  };
}

/// One of the card's corner buttons: "View more options" (⋮) and "Hide Post" (X), a 32 dp box holding a 16 dp
/// #404040 glyph (spec §3.1), named as LinkedIn names them for a screen reader.
class CornerButton extends StatelessWidget {
  const CornerButton({super.key, required this.glyph, required this.label, required this.onTap});

  final LiGlyph glyph;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      container: true,
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: LiLook.cornerButton / 2 + 4,
        child: SizedBox.square(
          dimension: LiLook.cornerButton,
          child: Center(child: LiIcon(glyph, size: LiLook.cornerGlyph)),
        ),
      ),
    );
  }
}
