import 'package:flutter/material.dart';

import '../../../feed/feed_models.dart';
import '../../look/li_look.dart';
import '../../look/reaction_art.dart';

/// The reactions a picker offers: LinkedIn's six in its order, without Love and Funny on a server that refuses them
/// (portal `main`, HOME_TIMELINE.md §1.14).
List<ReactionKind> offeredReactions({required bool linkedinPass}) => [
  for (final kind in ReactionKind.values)
    if (linkedinPass || !linkedinOnlyReactions.contains(kind)) kind,
];

/// A comment's like held down (the website's long press, `web_behaviour.md` §7.2): LinkedIn's reactions as a row of
/// badges on a white pill just above [anchor], start-aligned with it. Picking one answers it; picking the reader's
/// own reaction ([current]) answers it too, which the caller reads as taking it back. Null when the reader tapped
/// away.
Future<ReactionKind?> showCommentReactionPicker(
  BuildContext context, {
  required Rect anchor,
  required List<ReactionKind> kinds,
  ReactionKind? current,
}) {
  return showGeneralDialog<ReactionKind>(
    context: context,
    useRootNavigator: true,
    barrierDismissible: true,
    barrierLabel: 'Close reactions',
    barrierColor: Colors.transparent,
    transitionDuration: const Duration(milliseconds: 150),
    transitionBuilder: (context, animation, _, child) => FadeTransition(opacity: animation, child: child),
    pageBuilder: (dialog, _, _) {
      final media = MediaQuery.of(dialog);
      final width = kinds.length * _disc + (kinds.length - 1) * _gap + 2 * _pad;
      final left = anchor.left.clamp(8.0, media.size.width - width - 8);
      final top = (anchor.top - _disc - 2 * _pad - 6).clamp(media.padding.top + 8, media.size.height - 80);
      return Stack(
        children: [
          Positioned(
            left: left,
            top: top,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: LiLook.white,
                borderRadius: BorderRadius.circular(_disc),
                boxShadow: const [
                  BoxShadow(color: Color(0x14000000), spreadRadius: 1),
                  BoxShadow(color: Color(0x2E000000), blurRadius: 16, offset: Offset(0, 4)),
                ],
              ),
              child: Padding(
                padding: const EdgeInsets.all(_pad),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    for (final (i, kind) in kinds.indexed) ...[
                      if (i > 0) const SizedBox(width: _gap),
                      Semantics(
                        button: true,
                        selected: kind == current,
                        label: reactionLabels[kind],
                        excludeSemantics: true,
                        child: GestureDetector(
                          key: ValueKey('li-reaction:${reactionKindToApi(kind)}'),
                          onTap: () => Navigator.of(dialog).pop(kind),
                          child: ReactionArt.badge(kind, _disc),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    },
  );
}

/// The picker's discs, the space between them and around them (the website's 44 px discs, 4 px gaps, 6 px padding,
/// a little smaller on a phone's row).
const _disc = 40.0;
const _gap = 4.0;
const _pad = 6.0;
