import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../account/account_labels.dart' show industryLabel;
import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../join/group_join_pill.dart';
import 'page_text.dart';
import 'page_words.dart';

/// A section's title under the 8 dp gap (GROUPS.md §2.2.4): 20/700 #191919 at x 12.2, its baseline 33.9 dp down, the
/// section's content 51.4 dp down ([LiLook.groupHeaderBox]); the Activity card's sits 0.8 dp higher (LI-OUT §6.1).
class GroupSectionTitle extends StatelessWidget {
  const GroupSectionTitle(this.text, {super.key, this.baseline = LiLook.groupHeaderBaseline});

  final String text;
  final double baseline;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
    child: BaselineLine(
      height: LiLook.groupHeaderBox,
      baseline: baseline,
      child: Semantics(header: true, child: Text(text, style: LiType.cardHeader)),
    ),
  );
}

// --- the setup tips and the welcome card (§2.2.4 items 1 and 2; LI-MEM §2.7) -----------------------------------------

/// "Set your group up for success" (WEB §15 in LinkedIn's carousel, `groups_promotions_carousel`): the tips still
/// open, one card each, 387.4 dp wide alone or 359.4 dp with the next one's edge showing, 12 dp apart from x 12.2,
/// snapping a card at a time and all as tall as the tallest.
class GroupSetupSection extends StatelessWidget {
  const GroupSetupSection({super.key, required this.tips, required this.onAction, required this.onDismiss});

  final List<GroupSetupTip> tips;
  final void Function(GroupSetupTip tip) onAction;
  final void Function(GroupSetupTip tip) onDismiss;

  /// A card alone spans the page less 12.2 dp a side; with more than one, 28 dp less, so the next one's edge shows.
  static const _gap = 12.0;
  static const _peek = 28.0;

  @override
  Widget build(BuildContext context) => ColoredBox(
    key: const ValueKey('group-setup'),
    color: LiLook.white,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final scaler = MediaQuery.textScalerOf(context);
        final alone = constraints.maxWidth - 2 * LiLook.groupSide;
        final width = tips.length > 1 ? alone - _peek : alone;
        final height = tips.fold<double>(
          0,
          (tallest, tip) => math.max(tallest, GroupNoteCard.heightFor(tip.body, width, scaler)),
        );
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const GroupSectionTitle(GroupPageWords.setupTitle),
            SizedBox(
              height: height,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
                physics: tips.length > 1 ? _SnapPhysics(extent: width + _gap) : const NeverScrollableScrollPhysics(),
                itemCount: tips.length,
                separatorBuilder: (_, _) => const SizedBox(width: _gap),
                itemBuilder: (context, i) {
                  final tip = tips[i];
                  return GroupNoteCard(
                    key: ValueKey('group-tip:${tip.id}'),
                    width: width,
                    height: height,
                    leading: _TipDisc(glyph: _glyphOf(tip)),
                    title: tip.title,
                    titleWidth: width - LiLook.groupRowTextLeft - GroupNoteCard.closeBoxFromRight,
                    body: tip.body,
                    action: tip.action,
                    actionKey: ValueKey('group-tip-action:${tip.id}'),
                    onAction: () => onAction(tip),
                    closeKey: ValueKey('group-tip-close:${tip.id}'),
                    closeLabel: GroupPageWords.dismiss,
                    onClose: () => onDismiss(tip),
                  );
                },
              ),
            ),
            const SizedBox(height: _gap),
          ],
        );
      },
    ),
  );

  static LiGlyph _glyphOf(GroupSetupTip tip) => switch (tip) {
    GroupSetupTip.approval => LiGlyph.settings,
    GroupSetupTip.welcome => LiGlyph.messaging,
    GroupSetupTip.cover => LiGlyph.image,
    GroupSetupTip.location => LiGlyph.globe,
    GroupSetupTip.rules => LiGlyph.document,
    GroupSetupTip.industries => LiGlyph.trending,
    GroupSetupTip.invite => LiGlyph.personPlus,
    GroupSetupTip.post => LiGlyph.edit,
  };
}

/// "Welcome to the group" (LI-MEM §2.7, decision 39): the group's logo in the admin's place, "Group admin sent you a
/// welcome note", the note on two lines and "View note"; its X closes it for good.
class GroupWelcomeSection extends StatelessWidget {
  const GroupWelcomeSection({
    super.key,
    required this.group,
    required this.welcome,
    required this.onView,
    required this.onClose,
  });

  final GroupSummary group;
  final GroupWelcome welcome;
  final VoidCallback onView;
  final VoidCallback onClose;

  /// The heading's measured width (LI-MEM §2.7).
  static const _headingWidth = 255.2;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: LiLook.white,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth - 2 * LiLook.groupSide;
        // The note's line breaks fold into spaces on the card (the full screen keeps them).
        final note = welcome.note.replaceAll(RegExp(r'\s*\n\s*'), ' ').trim();
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const GroupSectionTitle(GroupPageWords.welcomeTitle),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
              child: GroupNoteCard(
                key: const ValueKey('group-welcome-card'),
                width: width,
                height: GroupNoteCard.heightFor(note, width, MediaQuery.textScalerOf(context)),
                leading: GroupLogoArt(logo: group.logo, size: 48),
                title: GroupPageWords.welcomeHeading,
                titleWidth: _headingWidth,
                body: note,
                action: GroupPageWords.viewNote,
                actionKey: const ValueKey('group-welcome-view'),
                onAction: onView,
                closeKey: const ValueKey('group-welcome-close'),
                closeLabel: GroupPageWords.welcomeClose,
                onClose: onClose,
              ),
            ),
            const SizedBox(height: 12),
          ],
        );
      },
    ),
  );
}

/// A tip's or the welcome note's card (LI-MEM §2.7): white, a 1 dp #E8E8E8 edge, 8 dp corners; [leading] 48 dp at
/// (16, 16); [title] 16/700 #191919 at x 72 on two lines (first baseline 36.9 dp down); the X (11.4 dp of #404040 ink)
/// in a 40 dp box 52.2 dp from the right; [body] 16/400 #1A1A1A from x 16 to 24 dp short of the right, 72 dp down,
/// two lines cut with "…"; [action] an outlined blue pill 8 dp under it, at the card's foot when the card is taller.
class GroupNoteCard extends StatelessWidget {
  const GroupNoteCard({
    super.key,
    required this.width,
    required this.height,
    required this.leading,
    required this.title,
    required this.titleWidth,
    required this.body,
    required this.action,
    required this.actionKey,
    required this.onAction,
    required this.closeKey,
    required this.closeLabel,
    required this.onClose,
  });

  final double width;
  final double height;
  final Widget leading;
  final String title;
  final double titleWidth;
  final String body;
  final String action;
  final Key actionKey;
  final VoidCallback onAction;
  final Key closeKey;
  final String closeLabel;
  final VoidCallback onClose;

  static const _pad = 16.0;
  static const _leading = 48.0;
  static const _titleBaseline = 36.9;
  static const _bodyTop = _pad + _leading + 8;
  static const _bodyBaseline = _bodyTop + 17.1;
  static const _bodyRight = 24.0;

  /// The pill's 48 dp box starts 12.5 dp under the body's last baseline (its view 4.5 dp under it, then 8 dp); the
  /// card ends 8 dp under the box.
  static const _bodyToPill = 12.5;

  /// The X's 40 dp box starts this far from the card's right edge.
  static const closeBoxFromRight = 52.2;

  /// A card's height for [body] at [width].
  static double heightFor(String body, double width, TextScaler scaler) {
    final facts = LineFacts.of(
      TextSpan(text: body, style: LiType.welcomeCardText),
      width - _pad - _bodyRight,
      scaler,
      maxLines: 2,
    );
    return _bodyBaseline + (facts.last - facts.first) + _bodyToPill + 48 + 8;
  }

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    height: height,
    decoration: BoxDecoration(
      color: LiLook.white,
      border: Border.all(color: LiLook.divider, width: LiLook.hairline),
      borderRadius: const BorderRadius.all(Radius.circular(LiLook.groupToastRadius)),
    ),
    child: Stack(
      children: [
        Positioned(left: _pad - LiLook.hairline, top: _pad - LiLook.hairline, child: leading),
        Positioned(
          left: LiLook.groupRowTextLeft - LiLook.hairline,
          top: 0,
          width: titleWidth,
          child: Baseline(
            baseline: _titleBaseline - LiLook.hairline,
            baselineType: TextBaseline.alphabetic,
            child: Text(title, style: LiType.welcomeCardTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ),
        Positioned(
          right: closeBoxFromRight - 40 - LiLook.hairline,
          top: LiLook.groupGuide - LiLook.hairline,
          child: Semantics(
            container: true,
            button: true,
            label: closeLabel,
            onTap: onClose,
            excludeSemantics: true,
            child: InkResponse(
              key: closeKey,
              onTap: onClose,
              radius: 20,
              child: const SizedBox.square(dimension: 40, child: Center(child: LiIcon(LiGlyph.close, size: 16))),
            ),
          ),
        ),
        Positioned(
          left: _pad - LiLook.hairline,
          right: _bodyRight - LiLook.hairline,
          top: 0,
          child: Baseline(
            baseline: _bodyBaseline - LiLook.hairline,
            baselineType: TextBaseline.alphabetic,
            child: Text(body, style: LiType.welcomeCardText, maxLines: 2, overflow: TextOverflow.ellipsis),
          ),
        ),
        Positioned(
          left: _pad - LiLook.hairline,
          bottom: 8 - LiLook.hairline,
          child: LiGroupPill(key: actionKey, label: action, look: LiPillLook.primary, onTap: onAction),
        ),
      ],
    ),
  );
}

class _TipDisc extends StatelessWidget {
  const _TipDisc({required this.glyph});

  final LiGlyph glyph;

  @override
  Widget build(BuildContext context) => Container(
    width: 48,
    height: 48,
    decoration: const BoxDecoration(color: LiLook.window, shape: BoxShape.circle),
    alignment: Alignment.center,
    child: LiIcon(glyph),
  );
}

/// Snaps a carousel to one card at a time ([extent] = a card and its gap), as LinkedIn's does.
class _SnapPhysics extends ScrollPhysics {
  const _SnapPhysics({required this.extent, super.parent});

  final double extent;

  @override
  _SnapPhysics applyTo(ScrollPhysics? ancestor) => _SnapPhysics(extent: extent, parent: buildParent(ancestor));

  @override
  Simulation? createBallisticSimulation(ScrollMetrics position, double velocity) {
    if ((velocity <= 0 && position.pixels <= position.minScrollExtent) ||
        (velocity >= 0 && position.pixels >= position.maxScrollExtent)) {
      return super.createBallisticSimulation(position, velocity);
    }
    final tolerance = toleranceFor(position);
    var page = position.pixels / extent;
    if (velocity < -tolerance.velocity) {
      page -= 0.5;
    } else if (velocity > tolerance.velocity) {
      page += 0.5;
    }
    final target = (page.roundToDouble() * extent).clamp(position.minScrollExtent, position.maxScrollExtent);
    if (target == position.pixels) return null;
    return ScrollSpringSimulation(spring, position.pixels, target, velocity, tolerance: tolerance);
  }

  @override
  bool get allowImplicitScrolling => false;
}

// --- "About this group" (§2.2.4 item 3; LI-OUT §4.3) ------------------------------------------------------------------

/// "About this group" on the page of a reader with no ACTIVE standing: the description on three lines at most ("…"
/// after the last character shown) or "This group has no description yet.", then "Show all" opening About.
class GroupAboutCard extends StatelessWidget {
  const GroupAboutCard({super.key, required this.group, required this.onShowAll});

  final GroupSummary group;
  final VoidCallback onShowAll;

  /// The words' first baseline 15.25 dp into their box, which starts under the header (LI-OUT §4.3); the line under
  /// them 12.2 dp under their box, 4.19 dp past the last baseline.
  static const _firstBaseline = 15.25;
  static const _lineAfterBaseline = 4.19 + 12.2;

  @override
  Widget build(BuildContext context) {
    final words = group.description?.trim();
    final has = words != null && words.isNotEmpty;
    final style = has ? LiType.aboutText : LiType.emptyBody;
    final text = has ? words : GroupPageWords.noDescription;
    return LiCardSection(
      key: const ValueKey('group-about-card'),
      title: GroupPageWords.aboutTitle,
      footer: LiFooterLink(
        key: const ValueKey('group-about-all'),
        label: GroupPageWords.showAll,
        semanticLabel: GroupPageWords.showAllAbout,
        onTap: onShowAll,
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth - 2 * LiLook.groupSide;
          final facts = LineFacts.of(
            TextSpan(text: text, style: style),
            width,
            MediaQuery.textScalerOf(context),
            maxLines: LiLook.groupAboutLines,
          );
          return Padding(
            padding: EdgeInsets.fromLTRB(
              LiLook.groupSide,
              0,
              LiLook.groupSide,
              math.max(0, _lineAfterBaseline - facts.below),
            ),
            child: Baseline(
              baseline: _firstBaseline,
              baselineType: TextBaseline.alphabetic,
              child: Text(text, style: style, maxLines: LiLook.groupAboutLines, overflow: TextOverflow.ellipsis),
            ),
          );
        },
      ),
    );
  }
}

// --- the outsider's cards (§2.2.4 item 4; LI-OUT §6) -------------------------------------------------------------------

/// Activity (LI-OUT §6.1): "+N members in the last week" beside the two people (#56687A); drawn by the page only when
/// someone joined.
class GroupActivityCard extends StatelessWidget {
  const GroupActivityCard({super.key, required this.glance, this.cardKey = const ValueKey('group-activity')});

  final GroupGlance glance;
  final Key cardKey;

  @override
  Widget build(BuildContext context) => ColoredBox(
    key: cardKey,
    color: LiLook.white,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GroupSectionTitle(GroupPageWords.activity, baseline: 33.1),
        GlanceLine(glyph: LiGlyph.connections, text: GroupPageWords.newMembers(glance.newMembers, glance.days)),
        const SizedBox(height: GlanceLine.foot),
      ],
    ),
  );
}

/// A line of the Activity and Member highlights cards (LI-OUT §6.1): the glyph in #56687A (the two people drawn to
/// 14.5 x 13.7 dp of ink from x 12.95, the three heads 16 dp from x 12.2), the words 14/400 #191919 at x 32 with their
/// baseline 14.5 dp under the line's top (65.9 dp into the card). Lines follow 24 dp apart; the card ends 16 dp under
/// the last baseline ([foot]).
class GlanceLine extends StatelessWidget {
  const GlanceLine({super.key, required this.glyph, required this.text});

  final LiGlyph glyph;
  final String text;

  static const baseline = 65.9 - LiLook.groupHeaderBox;
  static const pitch = 24.0;
  static const foot = 16.0;

  /// The two people drawn at 17 dp put 14.5 dp of ink from 1.22 dp into the box.
  static const _connectionsSize = 17.0;

  @override
  Widget build(BuildContext context) {
    final two = glyph == LiGlyph.connections;
    final size = two ? _connectionsSize : 16.0;
    final left = two ? 12.95 - 1.15 * _connectionsSize / 16 : LiLook.groupSide;
    // The glyph's middle level with the words' caps.
    final top = baseline - capHalfOf(LiType.activityText) - size / 2;
    return SizedBox(
      height: pitch,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: left,
            top: top,
            child: LiIcon(glyph, size: size, color: LiLook.slate),
          ),
          Positioned(
            left: 32,
            right: LiLook.groupSide,
            top: 0,
            child: Baseline(
              baseline: baseline,
              baselineType: TextBaseline.alphabetic,
              child: Text(text, style: LiType.activityText, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
        ],
      ),
    );
  }
}

/// "N connections in this group" (WEB §7.6 item 3): up to three faces, each opening that profile, and the website's
/// sentence naming them by first name.
class GroupConnectionsCard extends StatelessWidget {
  const GroupConnectionsCard({super.key, required this.connections, required this.onPerson});

  final GroupConnections connections;
  final void Function(GroupPerson person) onPerson;

  @override
  Widget build(BuildContext context) {
    final people = connections.people.take(3).toList();
    final names = [
      for (final p in people)
        if (p.firstName.trim().isNotEmpty) p.firstName.trim() else p.name,
    ];
    final sentence = GroupPageWords.knownSentence(connections.count, names);
    final pile = LiFacePile.widthFor(people.length);
    return LiCardSection(
      key: const ValueKey('group-connections'),
      title: GroupPageWords.connectionsTitle(connections.count),
      child: Padding(
        padding: const EdgeInsets.only(bottom: LiLook.groupSide),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              const SizedBox(width: LiLook.groupSide),
              if (people.isNotEmpty) ...[
                SizedBox(
                  width: pile,
                  height: LiLook.groupFace,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      LiFacePile(
                        photos: [for (final p in people) p.avatar],
                        initials: [for (final p in people) p.initials],
                      ),
                      for (final (i, p) in people.indexed)
                        Positioned(
                          left: i * LiLook.groupFaceStep,
                          top: 0,
                          width: LiLook.groupFace,
                          height: LiLook.groupFace,
                          child: Semantics(
                            container: true,
                            button: true,
                            label: p.name,
                            onTap: () => onPerson(p),
                            excludeSemantics: true,
                            child: GestureDetector(
                              key: ValueKey('group-connection:${p.id}'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => onPerson(p),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(right: LiLook.groupSide),
                  child: Text(sentence, style: LiType.aboutText, maxLines: 2, overflow: TextOverflow.ellipsis),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "Member highlights" (WEB §7.6 item 4): up to three facts the most members share, each a line of the Activity card's
/// anatomy beside the three heads.
class GroupHighlightsCard extends StatelessWidget {
  const GroupHighlightsCard({super.key, required this.highlights});

  final List<GroupHighlight> highlights;

  @override
  Widget build(BuildContext context) => ColoredBox(
    key: const ValueKey('group-highlights'),
    color: LiLook.white,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const GroupSectionTitle(GroupPageWords.highlights),
        for (final h in highlights.take(3))
          GlanceLine(
            glyph: LiGlyph.groupPeople,
            text: GroupPageWords.highlight(
              h.filter,
              h.count,
              h.filter == GroupPeopleFilter.industry ? industryLabel(h.value) ?? h.value : h.value,
            ),
          ),
        const SizedBox(height: GlanceLine.foot),
      ],
    ),
  );
}

/// "Groups you might be interested in" (LI-OUT §6.3): the reader's suggestions without this group, five at most, each
/// a row with the logo, the name, "N members" and a grey "+ Join" pill; a row opens that group's page.
class GroupSuggestionsCard extends StatelessWidget {
  const GroupSuggestionsCard({super.key, required this.groups, required this.onOpen});

  final List<SuggestedGroup> groups;
  final void Function(SuggestedGroup group) onOpen;

  @override
  Widget build(BuildContext context) => LiCardSection(
    key: const ValueKey('group-suggestions'),
    title: GroupPageWords.suggestionsTitle,
    lastHeader: true,
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, g) in groups.indexed) ...[
          if (i > 0) const LiDivider(left: LiLook.groupRowDividerLeft),
          _SuggestionRow(group: g, onOpen: () => onOpen(g)),
        ],
      ],
    ),
  );
}

class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({required this.group, required this.onOpen});

  final SuggestedGroup group;
  final VoidCallback onOpen;

  static const _nameBaseline = 33.1;
  static const _namePitch = 18.67;
  static const _countBaseline = 52.9;

  /// The pill's 32 dp drawn 72 dp down, its 48 dp box 64 dp down; the row ends 12.2 dp under the box.
  static const _pillBoxTop = LiLook.groupRowJoinTop - 8;
  static const _rowAfterPill = LiLook.groupSuggestionRow - _pillBoxTop - 48;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final nameStyle = LiType.personName.copyWith(height: _namePitch / 16);
      final textWidth = constraints.maxWidth - LiLook.groupRowTextLeft - 16;
      final name = LineFacts.of(
        TextSpan(text: group.name, style: nameStyle),
        textWidth,
        MediaQuery.textScalerOf(context),
        maxLines: 2,
      );
      final extra = (name.lines - 1) * _namePitch;
      return Semantics(
        key: ValueKey('group-suggestion:${group.slug}'),
        container: true,
        button: true,
        label: '${group.name}, ${group.membersLine}',
        onTap: onOpen,
        child: InkWell(
          onTap: onOpen,
          child: SizedBox(
            height: _pillBoxTop + extra + 48 + _rowAfterPill,
            child: Stack(
              children: [
                Positioned(
                  left: 16,
                  top: 16,
                  child: ExcludeSemantics(child: GroupLogoArt(logo: group.logo, size: 48)),
                ),
                Positioned(
                  left: LiLook.groupRowTextLeft,
                  right: 16,
                  top: 0,
                  child: ExcludeSemantics(
                    child: Baseline(
                      baseline: _nameBaseline,
                      baselineType: TextBaseline.alphabetic,
                      child: Text(group.name, style: nameStyle, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ),
                Positioned(
                  left: LiLook.groupRowTextLeft,
                  right: 16,
                  top: 0,
                  child: ExcludeSemantics(
                    child: Baseline(
                      baseline: _countBaseline + extra,
                      baselineType: TextBaseline.alphabetic,
                      child: Text(group.membersLine, style: LiType.personLine, maxLines: 1),
                    ),
                  ),
                ),
                Positioned(
                  left: LiLook.groupRowTextLeft,
                  top: _pillBoxTop + extra,
                  child: GroupJoinPill(group: group, look: GroupPillLook.secondary, width: LiLook.groupRowJoinWidth),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}
