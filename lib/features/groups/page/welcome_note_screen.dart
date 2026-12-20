import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_art.dart';
import '../../timeline/look/li_group_kit.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_nav.dart';
import '../groups_scope.dart';
import '../join/join_flows.dart' show GroupFlowWords;
import 'page_text.dart';
import 'page_words.dart';

/// The welcome note screen (GROUPS.md §2.10.2): [justJoined] shows "Group successfully joined." over its foot;
/// [openGroupAfter] (opened from a list) makes "Continue to group" open the group's page in its place.
Future<void> openGroupWelcome(
  BuildContext context,
  GroupDetail group,
  GroupWelcome welcome, {
  bool justJoined = false,
  bool openGroupAfter = false,
}) => GroupsScope.push<void>(
  context,
  (_) => GroupWelcomeScreen(group: group, welcome: welcome, justJoined: justJoined, openGroupAfter: openGroupAfter),
  place: group.sitePath,
);

/// The note a group sends each new member, full screen (LI-MEM §1, decision 39): white; a bar with no title and a
/// close X; the members picture, "Welcome to `<group name>`", "Group admin sent you this note", and the note in a card
/// under the group's logo and name (ICR does not say who wrote it), whole, its line breaks kept; at the foot
/// "Continue to group". Continue, the X and Back close it; opened from a list ([openGroupAfter]) Continue opens the
/// group's page in its place. Right after a join ([justJoined]) the toast "Group successfully joined." covers the
/// foot until it goes.
class GroupWelcomeScreen extends StatefulWidget {
  const GroupWelcomeScreen({
    super.key,
    required this.group,
    required this.welcome,
    this.justJoined = false,
    this.openGroupAfter = false,
  });

  final GroupDetail group;
  final GroupWelcome welcome;
  final bool justJoined;
  final bool openGroupAfter;

  @override
  State<GroupWelcomeScreen> createState() => _GroupWelcomeScreenState();
}

class _GroupWelcomeScreenState extends State<GroupWelcomeScreen> {
  GroupDetail get _group => widget.group;

  /// Under the bar's line: 24 dp, the 128 dp picture; the headline's baseline 33.2 dp under the picture, the
  /// sub-heading's 21.7 dp under the headline's last one; the card 20.6 dp under the sub-heading's baseline.
  static const _artTop = 24.0;
  static const _art = LiLook.groupEmptyArt;
  static const _headlineBaseline = 33.2;
  static const _subBaseline = 21.7;
  static const _cardAfterSub = 20.6;
  static const _side = 16.0;

  /// In the card: the sender row 8 dp down, 48 dp tall (the logo 32 dp, 16 dp in; the name at 56 dp in, its baseline
  /// 29.7 dp into the row); the note's first baseline 79.2 dp down, 16 dp in from each side; the card ends 16 dp under
  /// the last line (4.2 dp under its baseline).
  static const _rowTop = 8.0;
  static const _row = 48.0;
  static const _nameBaseline = 29.7;
  static const _noteBaseline = 79.2;
  static const _foot = 4.2 + 16;

  @override
  void initState() {
    super.initState();
    if (widget.justJoined) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) showGroupToast(context, GroupFlowWords.joined);
      });
    }
  }

  void _continue() {
    if (widget.openGroupAfter) {
      unawaited(context.read<GroupsNav>().openGroup(context, _group.slug, seed: _group.summary, replace: true));
      return;
    }
    Navigator.of(context).maybePop();
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final scaler = media.textScaler;
    final top = media.padding.top;
    final gesture = media.padding.bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.transparent),
      child: Scaffold(
        key: const ValueKey('group-welcome-page'),
        backgroundColor: LiLook.white,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: top),
            SizedBox(
              height: LiLook.groupToolbar,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Semantics(
                  container: true,
                  button: true,
                  label: GroupPageWords.close,
                  onTap: () => Navigator.of(context).maybePop(),
                  excludeSemantics: true,
                  child: InkResponse(
                    key: const ValueKey('group-welcome-close'),
                    onTap: () => Navigator.of(context).maybePop(),
                    radius: 24,
                    child: const SizedBox.square(
                      dimension: LiLook.groupToolbar,
                      child: Stack(
                        children: [
                          // The X's 15.6 dp of ink centred at (27.8, 27.8) in its 56 dp box (LI-MEM §1.1).
                          Positioned(
                            left: 27.8 - LiLook.groupCloseGlyph / 2,
                            top: 27.8 - LiLook.groupCloseGlyph / 2,
                            child: LiIcon(LiGlyph.close, size: LiLook.groupCloseGlyph, color: LiLook.secondary),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            const LiDivider(),
            Expanded(
              child: MediaQuery.removePadding(
                context: context,
                removeTop: true,
                removeBottom: true,
                child: SingleChildScrollView(
                  child: LayoutBuilder(builder: (context, constraints) => _content(constraints.maxWidth, scaler)),
                ),
              ),
            ),
            const LiDivider(),
            Padding(
              padding: const EdgeInsets.fromLTRB(_side, 4, _side, 4),
              child: LayoutBuilder(
                builder: (context, constraints) => LiGroupPill(
                  key: const ValueKey('group-welcome-continue'),
                  label: GroupPageWords.continueToGroup,
                  look: LiPillLook.filled,
                  shadow: false,
                  width: constraints.maxWidth,
                  onTap: _continue,
                ),
              ),
            ),
            SizedBox(height: gesture),
          ],
        ),
      ),
    );
  }

  Widget _content(double width, TextScaler scaler) {
    final textWidth = width - 2 * _side;
    final headline = LineFacts.of(
      TextSpan(text: GroupPageWords.welcomeTo(_group.name), style: LiType.welcomeTitle),
      textWidth,
      scaler,
      align: TextAlign.center,
    );
    final sub = LineFacts.of(
      TextSpan(text: GroupPageWords.adminSentNote, style: LiType.welcomeSub),
      textWidth,
      scaler,
      align: TextAlign.center,
    );
    final cardWidth = width - 2 * _side;
    final note = LineFacts.of(
      TextSpan(text: widget.welcome.note, style: LiType.noteText),
      cardWidth - 2 * _side,
      scaler,
    );
    final cardHeight = _noteBaseline + (note.last - note.first) + _foot;
    final headlineTop = _artTop + _art + _headlineBaseline - headline.first;
    final subTop = math.max(headlineTop + headline.height, headlineTop + headline.last + _subBaseline - sub.first);
    final subBaselineAt = subTop + sub.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: _artTop),
        const Center(child: GroupIllustration(GroupArtKind.members)),
        SizedBox(height: math.max(0, headlineTop - _artTop - _art)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Semantics(
            header: true,
            child: Text(GroupPageWords.welcomeTo(_group.name), style: LiType.welcomeTitle, textAlign: TextAlign.center),
          ),
        ),
        SizedBox(height: math.max(0, subTop - headlineTop - headline.height)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Text(GroupPageWords.adminSentNote, style: LiType.welcomeSub, textAlign: TextAlign.center),
        ),
        SizedBox(height: math.max(0, subBaselineAt + _cardAfterSub - subTop - sub.height)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: _side),
          child: Container(
            key: const ValueKey('group-welcome-note'),
            height: cardHeight,
            decoration: BoxDecoration(
              color: LiLook.white,
              border: Border.all(color: LiLook.divider, width: LiLook.hairline),
              borderRadius: const BorderRadius.all(Radius.circular(LiLook.groupToastRadius)),
            ),
            child: Stack(
              children: [
                Positioned(
                  left: _side - LiLook.hairline,
                  top: _rowTop + (_row - LiLook.groupFace) / 2 - LiLook.hairline,
                  child: GroupLogoArt(logo: _group.logo, size: LiLook.groupFace),
                ),
                Positioned(
                  left: 56 - LiLook.hairline,
                  right: 52.2,
                  top: _rowTop - LiLook.hairline,
                  child: Baseline(
                    baseline: _nameBaseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text(_group.name, style: LiType.noteSender, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
                Positioned(
                  left: _side - LiLook.hairline,
                  right: _side - LiLook.hairline,
                  top: 0,
                  child: Baseline(
                    baseline: _noteBaseline - LiLook.hairline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text(widget.welcome.note, style: LiType.noteText),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }
}
