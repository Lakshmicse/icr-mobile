import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../../network/connections/connection_models.dart';
import '../../network/connections/connection_words.dart';
import '../account_labels.dart' show monthYear;
import '../account_models.dart';
import '../widgets/account_kit.dart';
import 'member_preview.dart';

/// The top of another member's page, as the website's public profile draws it (`PublicMemberProfile`'s hero): the
/// cover and the photo, each opening full size when there is one; the name with how far the reader is from them
/// ("· 2nd"); the headline, where they work and studied, and where they are; when they joined; their followers and
/// whom they follow, each opening its list; their connections and the ones the reader shares with them; the chips;
/// and the buttons. Drawn in the app's profile card (the look of `ProfileHeader`: a 108 dp cover, an 84 dp photo).
///
/// Keys: `profile.avatar`, `member.photo`, `member.cover`, `member.degree`, `member.followLine` ("41 followers ·
/// 12 following · Member since Mar 2026", one run of text whose counts are links) and `member.networkLine` ("128
/// connections · Asha Verma, Ravi Rao and 1 other mutual connection").
///
/// [MemberHero.preview] draws the same top from what the opener holds ([MemberPreview]) while the page is read, line
/// for line, so nothing under it moves when the page arrives: the follow line, which only the page knows, is held by a
/// grey bar of its height (`member.followLine.pending`). Only the network line, read after the page, comes in later.
class MemberHero extends StatelessWidget {
  const MemberHero({
    super.key,
    required MemberProfile this.member,
    this.relation,
    this.affiliation,
    this.chips = const [],
    this.actions = const [],
    this.avatarBadge,
    this.onViewPhoto,
    this.onViewCover,
    this.onOpenFollowers,
    this.onOpenFollowing,
    this.onOpenConnections,
    this.onOpenMutual,
  }) : preview = null;

  /// The top of the page while it is read, from what its opener handed over: no counts, nothing to tap.
  const MemberHero.preview({
    super.key,
    required MemberPreview this.preview,
    this.affiliation,
    this.chips = const [],
    this.actions = const [],
  }) : member = null,
       relation = null,
       avatarBadge = null,
       onViewPhoto = null,
       onViewCover = null,
       onOpenFollowers = null,
       onOpenFollowing = null,
       onOpenConnections = null,
       onOpenMutual = null;

  /// The page as read; null in [MemberHero.preview].
  final MemberProfile? member;

  /// What the opener held of the member, while the page is read.
  final MemberPreview? preview;

  /// How the reader stands to them; null before it is read or where the network is not offered.
  final MemberRelation? relation;

  /// LinkedIn's line under the headline: their current company and their newest school.
  final String? affiliation;
  final List<Widget> chips;
  final List<Widget> actions;

  /// Drawn over the photo, its size: the MENTOR or NEXT ROLE band (`NextRoleRing`), as on My Profile's header. It lets
  /// a tap through to the photo.
  final Widget? avatarBadge;

  /// The photo full size; null when there is no photo to show (initials enlarged are not a photo).
  final VoidCallback? onViewPhoto;

  /// The cover full size; null when the member chose none.
  final VoidCallback? onViewCover;
  final VoidCallback? onOpenFollowers;
  final VoidCallback? onOpenFollowing;

  /// The member's connections; null leaves the count as words (only they and their connections may open it).
  final VoidCallback? onOpenConnections;
  final VoidCallback? onOpenMutual;

  static const coverHeight = 108.0;
  static const avatarSize = 84.0;

  @override
  Widget build(BuildContext context) {
    final m = member;
    final p = preview;
    final name = m?.fullName ?? p!.name;
    final initials = m?.initials ?? p!.initials;
    final avatarUrl = m == null ? p!.avatarUrl : m.avatarUrl;
    final coverImage = m == null ? p!.coverImage : m.coverImage;
    final headline = m == null ? p!.headline : m.headline;
    final place = (m == null ? p!.place : m.city)?.trim() ?? '';
    final since = m == null ? '' : monthYear(m.memberSince);
    final r = relation;
    final degree = m == null || m.isOwner ? null : r?.degreeShort;
    final mutual = r == null ? null : mutualLine([for (final p in r.mutuals) p.fullName], r.mutualCount);
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: coverHeight + avatarSize / 2,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  height: coverHeight,
                  child: ClipRRect(
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(11)),
                    child: _Tappable(
                      key: const Key('member.cover'),
                      label: viewCoverOf(name),
                      onTap: onViewCover,
                      child: CoverBand(cover: coverImage),
                    ),
                  ),
                ),
                Positioned(
                  left: 16,
                  top: coverHeight - avatarSize / 2,
                  child: KeyedSubtree(
                    key: const Key('profile.avatar'),
                    child: Stack(
                      children: [
                        _Tappable(
                          key: const Key('member.photo'),
                          label: onViewPhoto == null ? 'Profile photo' : viewPhotoOf(name),
                          onTap: onViewPhoto,
                          child: AccountAvatar(url: avatarUrl, initials: initials, size: avatarSize, ring: true),
                        ),
                        // Beside the photo's button, not inside it, so the button keeps its own words.
                        if (avatarBadge != null) Positioned.fill(child: avatarBadge!),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  crossAxisAlignment: WrapCrossAlignment.center,
                  spacing: 6,
                  children: [
                    Text(name, style: AccountText.name),
                    if (degree != null)
                      Semantics(
                        container: true,
                        label: r?.degreeMeaning,
                        excludeSemantics: true,
                        child: Text(
                          '· $degree',
                          key: const Key('member.degree'),
                          style: AccountText.meta.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
                if (headline != null) ...[const SizedBox(height: 4), Text(headline, style: AccountText.headline)],
                if (affiliation != null) ...[
                  const SizedBox(height: 4),
                  Text(
                    affiliation!,
                    key: const Key('profile.affiliation'),
                    style: AccountText.body.copyWith(color: AppColors.onSurface),
                  ),
                ],
                if (place.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Padding(
                        padding: EdgeInsets.only(top: 2, right: 3),
                        child: Icon(Symbols.location_on, fill: 1, size: 14, color: AppColors.slate400),
                      ),
                      Expanded(child: Text(place, style: AccountText.meta)),
                    ],
                  ),
                ],
                const SizedBox(height: 4),
                if (m == null)
                  const _PendingLine(key: Key('member.followLine.pending'))
                else
                  _LinkLine(
                    key: const Key('member.followLine'),
                    parts: [
                      _Part(followersCount(m.follow.followers), onTap: onOpenFollowers),
                      _Part(followingCount(m.follow.following), onTap: onOpenFollowing),
                      if (since.isNotEmpty) _Part('Member since $since', plain: true),
                    ],
                  ),
                if (r != null && (r.connections > 0 || mutual != null)) ...[
                  const SizedBox(height: 4),
                  _LinkLine(
                    key: const Key('member.networkLine'),
                    lead: mutual == null || r.mutuals.isEmpty ? null : _MutualFaces(people: r.mutuals),
                    parts: [
                      if (r.connections > 0) _Part(connectionsCount(r.connections), onTap: onOpenConnections),
                      if (mutual != null) _Part(mutual, onTap: onOpenMutual, bold: false),
                    ],
                  ),
                ],
                if (chips.isNotEmpty) ...[const SizedBox(height: 10), Wrap(spacing: 6, runSpacing: 6, children: chips)],
                if (actions.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  Wrap(spacing: 8, runSpacing: 8, children: actions),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A hero line not read yet: a grey bar in the height of a line of the hero's small text (the page's outline draws
/// the same bars), holding the line's place so the page does not move when the words arrive.
class _PendingLine extends StatelessWidget {
  const _PendingLine({super.key});

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: SizedBox(
      width: double.infinity,
      child: Stack(
        children: [
          // An empty run of the line's own text gives the exact height of the words it stands for.
          Text('\u200B', style: AccountText.meta),
          Positioned.fill(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: FractionallySizedBox(
                widthFactor: 0.55,
                child: Container(
                  height: 10,
                  decoration: BoxDecoration(color: AppColors.slate200, borderRadius: BorderRadius.circular(5)),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Up to three of the shared connections' photos overlapping before the mutual line, as LinkedIn draws them.
class _MutualFaces extends StatelessWidget {
  const _MutualFaces({required this.people});

  final List<ConnectionPerson> people;

  static const size = 24.0;
  static const step = 16.0;

  @override
  Widget build(BuildContext context) {
    final shown = people.take(NetworkLimits.mutualPreview).toList();
    return ExcludeSemantics(
      child: SizedBox(
        width: size + step * (shown.length - 1),
        height: size,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = shown.length - 1; i >= 0; i--)
              Positioned(
                left: i * step,
                top: 0,
                child: AccountAvatar(url: shown[i].avatarUrl, initials: shown[i].initials, size: size, ring: true),
              ),
          ],
        ),
      ),
    );
  }
}

/// One part of a hero line: a count that opens its list ([onTap]), a count that is only words, or [plain] words
/// ("Member since Mar 2026").
class _Part {
  const _Part(this.text, {this.onTap, this.bold = true, this.plain = false});

  final String text;
  final VoidCallback? onTap;
  final bool bold;
  final bool plain;
}

/// A line of the hero, its parts joined by " · " as one run of text that wraps as the website's does; a part with
/// somewhere to go is a link in it. [lead] goes before the line (the shared connections' faces).
class _LinkLine extends StatefulWidget {
  const _LinkLine({super.key, required this.parts, this.lead});

  final List<_Part> parts;
  final Widget? lead;

  @override
  State<_LinkLine> createState() => _LinkLineState();
}

class _LinkLineState extends State<_LinkLine> {
  final List<TapGestureRecognizer?> _taps = [];

  @override
  void initState() {
    super.initState();
    _sync();
  }

  @override
  void didUpdateWidget(_LinkLine old) {
    super.didUpdateWidget(old);
    _sync();
  }

  void _sync() {
    _release();
    for (final p in widget.parts) {
      final open = p.onTap;
      _taps.add(open == null ? null : (TapGestureRecognizer()..onTap = open));
    }
  }

  void _release() {
    for (final t in _taps) {
      t?.dispose();
    }
    _taps.clear();
  }

  @override
  void dispose() {
    _release();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final parts = widget.parts;
    final text = Text.rich(
      TextSpan(
        style: AccountText.meta,
        children: [
          for (var i = 0; i < parts.length; i++) ...[
            if (i > 0) const TextSpan(text: ' · '),
            TextSpan(
              text: parts[i].text,
              recognizer: _taps[i],
              style: parts[i].plain
                  ? null
                  : TextStyle(fontWeight: parts[i].bold ? FontWeight.w700 : FontWeight.w400, color: AppColors.slate600),
            ),
          ],
        ],
      ),
    );
    final lead = widget.lead;
    if (lead == null) return text;
    return Row(
      children: [
        lead,
        const SizedBox(width: 6),
        Expanded(child: text),
      ],
    );
  }
}

/// A picture that opens full size when [onTap] is given, and is only a picture otherwise.
class _Tappable extends StatelessWidget {
  const _Tappable({super.key, required this.label, required this.child, this.onTap});

  final String label;
  final Widget child;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final open = onTap;
    if (open == null) return child;
    return Semantics(
      button: true,
      label: label,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: open, child: child),
    );
  }
}
