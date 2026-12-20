import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../feed/feed_models.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';

/// The one people row of the group screens (GROUPS.md §2.11, decision 48; LI-MEM §6.3, m07): the people page's five
/// lists and the invite page draw it, each with its own actions, so lists of one kind look alike.
///
/// From its top: 12.2 dp; a 40 dp photo box at x 12.2 holding a 36 dp circle (LinkedIn's ghost when there is no
/// photo); the text from x 60.2: the name 16/500 #000000 on one line (baseline 17.2 dp under the photo's top) with
/// the role chip 4.9 dp after it or the " • 1st" of a connection on its baseline, the line (headline, else company)
/// 14/400 #000000 on at most two lines 16.4 dp apart (its first baseline 37 dp under the photo's top), then the
/// list's date, the invite page's standing, a request's note in a #F4F2EE box and the request's buttons; [end] (the
/// ⋮ and Message, a pill, a check box) top-aligned with the photo, [endInset] from the right edge, the text ending
/// 8 dp before it; 12.2 dp; then a 1 dp #E8E8E8 line from x 52.2 to 4.2 dp short of the right edge. The whole row is
/// one tap target ([onTap]: the profile, or the invite page's tick).
class GroupPersonRow extends StatelessWidget {
  const GroupPersonRow({
    super.key,
    required this.name,
    this.photo,
    this.line,
    this.role,
    this.degree,
    this.meta,
    this.standing,
    this.note,
    this.end,
    this.endInset = LiLook.groupSide,
    this.below,
    this.onTap,
    this.semanticLabel,
    this.semanticChecked,
    this.dimmed = false,
  });

  final String name;
  final FeedPicture? photo;

  /// The headline, else the company (GROUPS.md §1.3: the website's rule on every people row).
  final String? line;

  /// An owner's or a manager's chip ("Owner" / "Manager"); none for a member.
  final GroupRole? role;

  /// "1st" after the name, for one of the reader's connections (the invite page).
  final String? degree;

  /// "Asked on 3 Dec 2026", "Invited on …", "Blocked on …": 12/400 #666666.
  final String? meta;

  /// "Invited", "Asked to join" on the invite page: 12/500 #666666.
  final String? standing;

  /// A request's note, its line breaks kept.
  final String? note;

  /// What sits at the row's right, top-aligned with the photo.
  final Widget? end;

  /// The space after [end] (or after the text when there is none) to the right edge.
  final double endInset;

  /// What sits under the text (a request's Decline and Approve).
  final Widget? below;

  final VoidCallback? onTap;

  /// What a screen reader says for the row ("Bina BranchAdmin, Owner, E2E Test Vendor Co").
  final String? semanticLabel;

  /// The invite page's rows are check boxes for a screen reader.
  final bool? semanticChecked;

  /// Drawn at 60 % and inert-looking (the invite page's "Invited", and "Asked to join" for a plain member), the row's
  /// white and its line kept whole.
  final bool dimmed;

  /// The name's baseline under the photo's top (LI-MEM m07: 17.1-17.2 dp).
  static const nameBaseline = 17.15;

  /// The name's line, as LinkedIn's view of it (16 sp with Android's font padding).
  static const nameView = 21.7;

  /// The line's first baseline under the name's view (37.0 dp under the photo's top), and how far its last line
  /// reaches under its last baseline (LinkedIn's 19.4 dp view of one line, 35.8 of two).
  static const lineBaseline = 15.25;
  static const lineTail = 4.15;

  /// A 12 sp line under it (the date, the standing): LinkedIn's 16.4 dp view, its baseline 12.7 dp down.
  static const smallBaseline = 12.7;
  static const smallTail = 3.7;

  /// The role chip's top under the name's view's top (LI-OUT §6.2: lockup + 1.2).
  static const chipTop = 1.2;

  /// A dimmed row's content (the website's 60 %).
  static const dimmedOpacity = 0.6;

  /// The check box of the invite page: centred at x 387.4, so its right edge is this far from the screen's.
  static const checkInset = 411.43 - 387.4 - LiLook.groupCheckbox / 2;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final words = line?.trim();
    final small = <(String, TextStyle)>[
      if (meta != null) (meta!, LiType.personMeta),
      if (standing != null) (standing!, LiType.personStanding),
    ];
    final words2 = note?.trim();
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: nameView,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Flexible(
                child: Baseline(
                  baseline: nameBaseline,
                  baselineType: TextBaseline.alphabetic,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Flexible(
                        child: Text(name, style: LiType.personName, maxLines: 1, overflow: TextOverflow.ellipsis),
                      ),
                      if (degree != null) Text(' • $degree', style: LiType.personMeta, maxLines: 1),
                    ],
                  ),
                ),
              ),
              if (role == GroupRole.owner || role == GroupRole.manager) ...[
                const SizedBox(width: LiLook.groupChipGap),
                Padding(
                  padding: const EdgeInsets.only(top: chipTop),
                  child: RoleChip(role!.label),
                ),
              ],
            ],
          ),
        ),
        if (words != null && words.isNotEmpty)
          _Lines(
            text: words,
            style: LiType.personLine,
            firstBaseline: lineBaseline,
            tail: lineTail,
            maxLines: 2,
            scaler: scaler,
          ),
        for (final (words, style) in small)
          _Lines(text: words, style: style, firstBaseline: smallBaseline, tail: smallTail, maxLines: 1, scaler: scaler),
        if (words2 != null && words2.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: DecoratedBox(
              decoration: const BoxDecoration(color: LiLook.window, borderRadius: BorderRadius.all(Radius.circular(8))),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(words2, style: LiType.aboutText),
              ),
            ),
          ),
      ],
    );
    final under = below;
    final trailing = end;
    Widget body = Padding(
      padding: const EdgeInsets.only(
        left: LiLook.groupMemberPad,
        top: LiLook.groupMemberPad,
        bottom: LiLook.groupMemberPad,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ExcludeSemantics(
            child: PersonFace(photo: photo, initials: _initials(name)),
          ),
          const SizedBox(width: LiLook.groupMemberTextLeft - LiLook.groupMemberPad - LiLook.groupMemberPhotoBox),
          // The words are the row's label; a request's buttons under them keep their own.
          Expanded(
            child: under == null
                ? ExcludeSemantics(child: text)
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      ExcludeSemantics(child: text),
                      under,
                    ],
                  ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing],
          SizedBox(width: endInset),
        ],
      ),
    );
    if (dimmed) body = Opacity(opacity: dimmedOpacity, child: body);
    return Material(
      color: LiLook.white,
      child: Semantics(
        container: true,
        button: onTap != null && semanticChecked == null,
        checked: semanticChecked,
        label: semanticLabel ?? name,
        onTap: onTap,
        child: InkWell(
          onTap: onTap,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              body,
              const LiDivider(left: LiLook.groupMemberDividerLeft, right: LiLook.groupMemberDividerEnd),
            ],
          ),
        ),
      ),
    );
  }

  static String _initials(String name) => FeedAuthor(id: '', name: name).initials;
}

/// A person's photo on a people row: a 40 dp box holding a 36 dp circle (LI-MEM §6.3: 2 dp in from each side, photos
/// and ghosts alike), LinkedIn's ghost when there is no photo.
class PersonFace extends StatelessWidget {
  const PersonFace({super.key, required this.photo, required this.initials});

  final FeedPicture? photo;
  final String initials;

  @override
  Widget build(BuildContext context) {
    final picture = photo;
    return SizedBox.square(
      dimension: LiLook.groupMemberPhotoBox,
      child: Center(
        child: picture == null
            ? const LiGhostAvatar(size: LiLook.groupMemberPhoto)
            : FeedAvatar(photo: picture, initials: initials, size: LiLook.groupMemberPhoto),
      ),
    );
  }
}

/// A row's ⋮ (LI-MEM §6.3): a 48 dp button, `LiGlyph.more` drawn to LinkedIn's 4.2 x 17.1 dp ink (#404040).
class PersonMoreButton extends StatelessWidget {
  const PersonMoreButton({super.key, required this.onTap, this.semanticLabel = 'More options'});

  final VoidCallback? onTap;
  final String semanticLabel;

  /// `LiGlyph.more` is 12.95 dp of ink in its 16 dp box: this size makes it LinkedIn's 17.1 dp.
  static const glyph = 16 * 17.1 / 12.95;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    button: true,
    enabled: onTap != null,
    label: semanticLabel,
    onTap: onTap,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 24,
      child: const SizedBox.square(
        dimension: 48,
        child: Center(child: LiIcon(LiGlyph.more, size: glyph)),
      ),
    ),
  );
}

/// Text on a people row placed by its baselines, as LinkedIn's views stack: the first baseline [firstBaseline] under
/// the top, the box ending [tail] under the last baseline.
class _Lines extends StatelessWidget {
  const _Lines({
    required this.text,
    required this.style,
    required this.firstBaseline,
    required this.tail,
    required this.maxLines,
    required this.scaler,
  });

  final String text;
  final TextStyle style;
  final double firstBaseline;
  final double tail;
  final int maxLines;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    final (ascent, descent) = lineMetrics(style, scaler);
    return Padding(
      padding: EdgeInsets.only(top: math.max(0, firstBaseline - ascent), bottom: math.max(0, tail - descent)),
      child: Text(text, style: style, maxLines: maxLines, overflow: TextOverflow.ellipsis),
    );
  }
}

final _metrics = <(TextStyle, double), (double, double)>{};

/// Where a line of [style] puts its baseline under its top, and how far it reaches under it, as this host lays text
/// out (the test host measures Roboto on other metrics than a phone; text is placed by its baselines, as LinkedIn's
/// were measured).
(double, double) lineMetrics(TextStyle style, TextScaler scaler) {
  final size = scaler.scale(style.fontSize ?? 14);
  return _metrics.putIfAbsent((style, size), () {
    final painter = TextPainter(
      text: TextSpan(text: 'Hg', style: style),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    )..layout();
    final ascent = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
    final height = painter.height;
    painter.dispose();
    return (ascent, height - ascent);
  });
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// A day as the website writes it in English ("3 Dec 2026"), on the phone's calendar.
String groupDay(DateTime at) {
  final local = at.toLocal();
  return '${local.day} ${_months[local.month - 1]} ${local.year}';
}
