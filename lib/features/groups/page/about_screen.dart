import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../account/account_labels.dart' show industryLabel;
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_scope.dart';
import 'group_admin_rows.dart';
import 'group_sections.dart';
import 'page_text.dart';
import 'page_words.dart';

/// About this group (GROUPS.md §2.7): the description, details, activity, rules, posts approval and admins.
Future<void> openGroupAbout(BuildContext context, GroupDetail group) =>
    GroupsScope.push<void>(context, (_) => GroupAboutScreen(group: group), place: '/groups/${group.slug}?tab=about');

/// "About this group" (LI-OUT §8, decision 18): white cards on #F4F2EE, 8 dp apart, the first right under the toolbar
/// (back at the group page's placement), nothing clamped. It draws the group it is given and reads only the glance
/// (Activity) and, when asked, the whole admins list. LinkedIn Learning's courses are left out.
///
/// 1. Description, or "This group has no description yet.";
/// 2. Details: Public / Private and their sentence, Listed / Unlisted (a private group), Industry, Location, Topics
///    and Created, each label 14/400 #1A1A1A over its value 14/400 #666666, each only when it applies;
/// 3. Activity, when someone joined in the last week;
/// 4. Rules, when set;
/// 5. Posts require approval, when the group reviews posts;
/// 6. Group admins.
class GroupAboutScreen extends StatefulWidget {
  const GroupAboutScreen({super.key, required this.group});

  final GroupDetail group;

  @override
  State<GroupAboutScreen> createState() => _GroupAboutScreenState();
}

class _GroupAboutScreenState extends State<GroupAboutScreen> {
  GroupDetail get _group => widget.group;

  /// A card's header has its baseline 33.9 dp under the card's top, its first words' 66.7 dp; a label's value follows
  /// 23.6 dp under it and the next label 31.6 dp under the value; the card ends 16.4 dp under its last baseline.
  static const _header = LiLook.groupHeaderBaseline;
  static const _firstWords = 66.7 - LiLook.groupHeaderBaseline;
  static const _labelToValue = 23.6;
  static const _valueToLabel = 31.6;
  static const _foot = 16.4;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(context.read<GroupsController>().loadGlance(_group.slug));
    });
  }

  @override
  Widget build(BuildContext context) {
    final glance = context.select<GroupsController, GroupGlance?>((g) => g.glanceOf(_group.slug));
    final gesture = MediaQuery.paddingOf(context).bottom;
    final group = _group;
    final description = group.description?.trim();
    final rules = group.rules?.trim();
    final cards = <Widget>[
      _card(const ValueKey('about-description'), GroupPageWords.description, [
        description == null || description.isEmpty
            ? _Block(GroupPageWords.noDescription, LiType.emptyBody, _firstWords)
            : _Block(description, LiType.aboutText, _firstWords),
      ]),
      _card(const ValueKey('about-details'), GroupPageWords.details, _details(group)),
      if (glance != null && glance.newMembers >= 1)
        GroupActivityCard(glance: glance, cardKey: const ValueKey('about-activity')),
      if (rules != null && rules.isNotEmpty)
        _card(const ValueKey('about-rules'), GroupPageWords.rules, [_Block(rules, LiType.aboutText, _firstWords)]),
      if (group.postApproval)
        _card(const ValueKey('about-approval'), GroupPageWords.approvalTitle, [
          _Block(GroupPageWords.approvalBody, LiType.aboutText, _firstWords),
        ]),
      if (group.admins.isNotEmpty) GroupAdminsCard(group: group, keyPrefix: 'about'),
    ];
    return Scaffold(
      key: const ValueKey('group-about-page'),
      backgroundColor: LiLook.window,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const LiToolbar(groupPlacement: true, title: GroupPageWords.aboutTitle),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: LiToolbarShadow.over(
                ListView(
                  padding: EdgeInsets.only(bottom: gesture),
                  children: [
                    for (final (i, card) in cards.indexed) ...[
                      if (i > 0) const SizedBox(height: LiLook.groupSectionGap),
                      card,
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// The Details card's pairs, each only when it applies.
  List<_Block> _details(GroupDetail group) {
    final pairs = <(String, String)>[
      if (group.isPrivate)
        (GroupPageWords.private, GroupPageWords.privateValue)
      else
        (GroupPageWords.public, GroupPageWords.publicValue),
      if (group.isPrivate)
        group.listed
            ? (GroupPageWords.listed, GroupPageWords.listedValue)
            : (GroupPageWords.unlisted, GroupPageWords.unlistedValue),
      if (group.industries.isNotEmpty)
        (GroupPageWords.industry, [for (final key in group.industries) industryLabel(key) ?? key].join(', ')),
      if ((group.location ?? '').trim().isNotEmpty) (GroupPageWords.location, group.location!.trim()),
      if (group.topics.isNotEmpty) (GroupPageWords.topics, GroupPageWords.topicsLine(group.topics)),
      if (group.createdAt != null) (GroupPageWords.created, GroupPageWords.monthYear(group.createdAt!)),
    ];
    return [
      for (final (i, (label, value)) in pairs.indexed) ...[
        _Block(label, LiType.detailLabel, i == 0 ? _firstWords : _valueToLabel),
        _Block(
          value,
          LiType.detailValue.copyWith(height: 16.38 / 14),
          _labelToValue,
          key: ValueKey('about-detail:$label'),
        ),
      ],
    ];
  }

  Widget _card(Key key, String title, List<_Block> blocks) => ColoredBox(
    key: key,
    color: LiLook.white,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: LiLook.groupSide),
      child: _Stacked(blocks: [_Block(title, LiType.cardHeader, _header, header: true), ...blocks], foot: _foot),
    ),
  );
}

/// A block of words placed by its baseline: its first baseline [step] dp under the block before's last one (under
/// the card's top for the first).
class _Block {
  const _Block(this.text, this.style, this.step, {this.key, this.header = false});

  final String text;
  final TextStyle style;
  final double step;
  final Key? key;
  final bool header;
}

/// Blocks of words one under another, each set where LinkedIn's baseline was measured, ending [foot] dp under the
/// last baseline.
class _Stacked extends StatelessWidget {
  const _Stacked({required this.blocks, required this.foot});

  final List<_Block> blocks;
  final double foot;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scaler = MediaQuery.textScalerOf(context);
      final children = <Widget>[];
      var bottom = 0.0;
      var lastBaseline = 0.0;
      for (final (i, block) in blocks.indexed) {
        final facts = LineFacts.of(TextSpan(text: block.text, style: block.style), constraints.maxWidth, scaler);
        final baseline = i == 0 ? block.step : lastBaseline + block.step;
        // Never over the block before (a block is never pulled up into it).
        final top = math.max(bottom, baseline - facts.first);
        if (top > bottom) children.add(SizedBox(height: top - bottom));
        final text = Text(block.text, key: block.key, style: block.style);
        children.add(block.header ? Semantics(header: true, child: text) : text);
        bottom = top + facts.height;
        lastBaseline = top + facts.last;
      }
      final end = lastBaseline + foot;
      if (end > bottom) children.add(SizedBox(height: end - bottom));
      return Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children);
    },
  );
}
