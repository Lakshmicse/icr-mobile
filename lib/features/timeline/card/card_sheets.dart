import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../feed/feed_models.dart';
import '../sheets/comments_sheet.dart';
import '../sheets/post_menu_sheet.dart';
import '../sheets/reactions_sheet.dart';
import '../sheets/repost_sheet.dart';
import '../sheets/send_sheet.dart';
import 'photos.dart';

/// Opens a sheet or a page for a post.
typedef CardOpener = Future<void> Function(BuildContext context, FeedPost item);

/// What a card opens, by the other builders' entry points (HOME_TIMELINE.md §3): the ⋮ menu, the comments, the
/// repost and Send sheets, who reacted, and the photos full screen. The card reads them with [CardSheets.of], which
/// gives these unless a `Provider<CardSheets>` above the card hands in others: a test records what a tap opens
/// without depending on how each sheet is drawn.
class CardSheets {
  const CardSheets({
    this.menu = showTimelinePostMenu,
    this.comments = showTimelineComments,
    this.repost = showRepostSheet,
    this.send = showSendSheet,
    this.reactions = showReactionsSheet,
    this.photos = openTimelinePhotos,
  });

  final CardOpener menu;
  final CardOpener comments;
  final CardOpener repost;
  final CardOpener send;
  final CardOpener reactions;

  /// The photos full screen at a photo.
  final Future<void> Function(BuildContext context, FeedPost item, int index) photos;

  /// The openers above [context], or the entry points themselves.
  static CardSheets of(BuildContext context) => context.read<CardSheets?>() ?? const CardSheets();
}
