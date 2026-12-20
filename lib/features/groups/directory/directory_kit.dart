import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import 'directory_words.dart';

/// The Groups page's own small pieces (GROUPS.md §2.1): where its text goes, and the states every one of its tabs
/// shares (loading, failed, a page with nothing in it). Everything it draws is the kit's (§6.4).

/// Text placed by its baselines, as LinkedIn's views stack it. A text's line box is measured on this host (the test
/// host lays Roboto out on other metrics than a phone, HOME_TIMELINE.md §6), so a step between two baselines comes out
/// the same on both.
abstract final class DirectoryText {
  static final _cache = <(TextStyle, double), (double, double)>{};

  static (double, double) _of(TextStyle style, TextScaler scaler) {
    final size = scaler.scale(style.fontSize ?? 14);
    return _cache.putIfAbsent((style, size), () {
      final painter = TextPainter(
        text: TextSpan(text: 'Hg', style: style),
        textDirection: TextDirection.ltr,
        textScaler: scaler,
        maxLines: 1,
      )..layout();
      final ascent = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      final height = painter.height;
      painter.dispose();
      return (ascent, height);
    });
  }

  /// Where a line of [style] has its baseline under the line's top.
  static double ascent(TextStyle style, TextScaler scaler) => _of(style, scaler).$1;

  /// The part of a line of [style] under its baseline.
  static double descent(TextStyle style, TextScaler scaler) {
    final (ascent, height) = _of(style, scaler);
    return height - ascent;
  }

  /// The space between a line of [above] and a line of [below] that puts their baselines [step] apart.
  static double gap(TextStyle above, TextStyle below, double step, TextScaler scaler) =>
      math.max(0, step - descent(above, scaler) - ascent(below, scaler));

  /// The width [text] takes on one line in [style].
  static double widthOf(String text, TextStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// Android's font padding, which places LinkedIn's text views: a view's first baseline sits Roboto's top (2163 of
  /// 2048 units of the em) under the view's top, and the view ends Roboto's bottom (555) under its last baseline.
  static double androidTop(double size) => size * 2163 / 2048;
  static double androidBottom(double size) => size * 555 / 2048;
}

/// A tab's page while it has nothing to list yet (or could not read it): white, with [child] centred, the window's
/// #F4F2EE in the gesture area under it (LI-OUT §2.3, as under the empty state).
class DirectoryBlank extends StatelessWidget {
  const DirectoryBlank({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(
        child: ColoredBox(color: LiLook.white, child: child),
      ),
      SizedBox(height: MediaQuery.paddingOf(context).bottom),
    ],
  );
}

/// The first read on its way (`groups-loading`): the kit's 24 dp spinner.
class DirectoryLoading extends StatelessWidget {
  const DirectoryLoading({super.key});

  @override
  Widget build(BuildContext context) => const KeyedSubtree(key: ValueKey('groups-loading'), child: LiSpinner());
}

/// A read that failed (GROUPS.md §2.1.1): the API's sentence 14/400 #666666 centred (`groups-error`), 16 dp, then
/// "Try again", an outlined blue pill (`groups-retry`) that reads again.
class DirectoryFailure extends StatelessWidget {
  const DirectoryFailure({super.key, required this.message, required this.onRetry});

  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          message.trim().isEmpty ? GroupsPageWords.failed : message,
          key: const ValueKey('groups-error'),
          style: LiType.emptyBody,
          textAlign: TextAlign.center,
        ),
        // 16 dp to the drawn pill, whose 48 dp touch box starts 8 dp above it.
        const SizedBox(height: 16 - 8),
        LiGroupPill(
          key: const ValueKey('groups-retry'),
          label: GroupsPageWords.tryAgain,
          look: LiPillLook.primary,
          onTap: onRetry,
        ),
      ],
    ),
  );
}

/// The rest of a tab's page under what it lists (LinkedIn's empty state under the invitations, or alone): a white
/// area holding [child] centred, at least [minHeight] tall, then the window's #F4F2EE in the gesture area. A sliver,
/// so the lists above it scroll with it.
class DirectoryFill extends StatelessWidget {
  const DirectoryFill({super.key, required this.child, this.minHeight = 420});

  final Widget child;

  /// The least height of the white area: the empty state's own, with room around it.
  final double minHeight;

  @override
  Widget build(BuildContext context) {
    final foot = MediaQuery.paddingOf(context).bottom;
    return SliverLayoutBuilder(
      builder: (context, constraints) {
        final left = constraints.viewportMainAxisExtent - constraints.precedingScrollExtent - foot;
        return SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(
                height: math.max(left, minHeight),
                child: ColoredBox(color: LiLook.white, child: child),
              ),
              SizedBox(height: foot),
            ],
          ),
        );
      },
    );
  }
}

/// Keeps a tab's page (its scroll and what it drew) while another tab is shown, as LinkedIn's pager keeps its pages.
class KeepTabAlive extends StatefulWidget {
  const KeepTabAlive({super.key, required this.child});

  final Widget child;

  @override
  State<KeepTabAlive> createState() => _KeepTabAliveState();
}

class _KeepTabAliveState extends State<KeepTabAlive> with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
