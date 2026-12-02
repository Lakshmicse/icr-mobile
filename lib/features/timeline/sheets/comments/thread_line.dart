import 'package:flutter/rendering.dart';

import '../../look/li_look.dart';
import '../sheet_look.dart';

/// Where a row stands on its comment's thread line (spec §5.4): the comment the line drops from, an answer it passes
/// on its way down (a branch curls into it), the last one it ends in, or none (a comment without answers).
enum ThreadRole { none, parent, middle, last }

/// LinkedIn's thread line, each row drawing its own piece so no row needs to know where the others are (spec §5.4,
/// measured on `comments-open.png`): a 2 dp #E8E8E8 line with round ends, centred at x 27.97 dp, dropping from 48 dp
/// below the comment's top; at every answer it turns right on a 12.1 dp quarter circle into a stub at the answer's
/// anchor (24 dp below the answer's top: its photo's centre, or the notice's), ending at x 44 dp; past an answer that
/// is not the last it also runs on down the row.
///
/// The x positions are the sheet's (the rows are full width). [anchor] and [start] are from the row's top.
class ThreadLinePainter extends CustomPainter {
  const ThreadLinePainter({
    required this.role,
    this.anchor = SheetLook.threadAnchor,
    this.start = SheetLook.threadStart,
  });

  final ThreadRole role;

  /// How far below an answer's top the branch reaches it.
  final double anchor;

  /// How far below the comment's top the line begins.
  final double start;

  static const x = SheetLook.threadX;
  static const radius = SheetLook.threadRadius;
  static const end = SheetLook.threadEnd;

  /// The line's centre as a path, for [role] in a row [height] tall.
  Path pathFor(double height) {
    final path = Path();
    switch (role) {
      case ThreadRole.none:
        break;
      case ThreadRole.parent:
        if (height > start) {
          path
            ..moveTo(x, start)
            ..lineTo(x, height);
        }
      case ThreadRole.middle:
        path
          ..moveTo(x, 0)
          ..lineTo(x, height);
        _branch(path);
      case ThreadRole.last:
        path.moveTo(x, 0);
        _branch(path, fromTop: true);
    }
    return path;
  }

  /// The curl into the answer: down to a radius above its anchor, a quarter circle to the right, the stub.
  void _branch(Path path, {bool fromTop = false}) {
    final turn = anchor - radius;
    if (fromTop) {
      path.lineTo(x, turn);
    } else {
      path.moveTo(x, turn);
    }
    path
      ..arcToPoint(Offset(x + radius, anchor), radius: const Radius.circular(radius), clockwise: false)
      ..lineTo(end, anchor);
  }

  @override
  void paint(Canvas canvas, Size size) {
    if (role == ThreadRole.none) return;
    canvas.drawPath(
      pathFor(size.height),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = LiLook.divider
        ..strokeWidth = LiLook.threadLine
        ..strokeCap = StrokeCap.round
        ..isAntiAlias = true,
    );
  }

  @override
  bool shouldRepaint(ThreadLinePainter old) => old.role != role || old.anchor != anchor || old.start != start;
}
