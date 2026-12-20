import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/config.dart';
import '../../search/search_styles.dart';
import '../mentorship_models.dart';

/// What the search box suggests while the member types (design 12; the website's `DirectorySearchBar`): a white
/// layer over Find Mentors under its title bar, one row per suggestion, drawn as the app search's `HitRow`: a 48 dp
/// picture, the name, a mentor's headline under it, and what it is at the right ("Domain", "Company", "Mentor"), with
/// hairlines between. The domains and companies come first and the mentors, which arrive a moment later, below
/// them, so the row under the finger never moves. There is no "no results" row: with nothing to suggest, the screen
/// does not show the panel at all.
class MentorSuggestionsPanel extends StatelessWidget {
  const MentorSuggestionsPanel({
    super.key,
    required this.suggestions,
    required this.onDomain,
    required this.onCompany,
    required this.onMentor,
  });

  final MentorSuggestions suggestions;
  final ValueChanged<String> onDomain;
  final ValueChanged<String> onCompany;
  final ValueChanged<Mentor> onMentor;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[
      for (final d in suggestions.domains)
        SuggestionRow(
          key: ValueKey('suggest-domain-${d.label}'),
          lead: const SuggestionGlyph(icon: LucideIcons.tag, round: true),
          title: d.label,
          kind: 'Domain',
          onTap: () => onDomain(d.label),
        ),
      for (final c in suggestions.companies)
        SuggestionRow(
          key: ValueKey('suggest-company-${c.label}'),
          lead: const SuggestionGlyph(icon: LucideIcons.building2, round: false),
          title: c.label,
          kind: 'Company',
          onTap: () => onCompany(c.label),
        ),
      for (final m in suggestions.mentors)
        SuggestionRow(
          key: ValueKey('suggest-mentor-${m.id}'),
          lead: SuggestionPhoto(mentor: m),
          title: m.name,
          sub: headlineOf(m),
          kind: 'Mentor',
          onTap: () => onMentor(m),
        ),
    ];
    return Material(
      key: const ValueKey('mentor-suggestions'),
      color: Colors.white,
      child: ListView.separated(
        padding: EdgeInsets.zero,
        itemCount: rows.length,
        separatorBuilder: (_, _) => const Divider(
          height: 1,
          thickness: 1,
          indent: SearchLook.pad,
          endIndent: SearchLook.pad,
          color: SearchLook.hairline,
        ),
        itemBuilder: (_, i) => rows[i],
      ),
    );
  }

  /// The line under a mentor: their own headline, else their current role.
  static String? headlineOf(Mentor m) {
    for (final line in [m.headline, m.role]) {
      final t = line?.trim();
      if (t != null && t.isNotEmpty) return t;
    }
    return null;
  }
}

/// One suggestion, laid out as the app search's `HitRow`: 64 dp at least, 16 dp in, the picture, 12 dp, the words
/// (the name up to two lines, the line under it up to two), 8 dp, the kind.
class SuggestionRow extends StatelessWidget {
  const SuggestionRow({
    super.key,
    required this.lead,
    required this.title,
    required this.kind,
    required this.onTap,
    this.sub,
  });

  final Widget lead;
  final String title;
  final String? sub;
  final String kind;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 64),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: SearchLook.pad, vertical: 8),
            child: Row(
              children: [
                lead,
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(title, maxLines: 2, overflow: TextOverflow.ellipsis, style: SearchStyles.title),
                      if (sub != null) ...[
                        const SizedBox(height: 2),
                        Text(sub!, maxLines: 2, overflow: TextOverflow.ellipsis, style: SearchStyles.sub),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(kind, style: SearchStyles.kind),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A domain's or a company's picture: its glyph in blue on the search's tint, in a circle (a domain) or a square
/// with 4 dp corners (a company), as `HitImage` draws what has no picture of its own.
class SuggestionGlyph extends StatelessWidget {
  const SuggestionGlyph({super.key, required this.icon, required this.round});

  final IconData icon;
  final bool round;

  @override
  Widget build(BuildContext context) {
    const size = SearchLook.avatar;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: SearchLook.tint,
        shape: round ? BoxShape.circle : BoxShape.rectangle,
        borderRadius: round ? null : BorderRadius.circular(4),
      ),
      child: Icon(icon, size: size * 0.5, color: SearchLook.blue),
    );
  }
}

/// A mentor's photo in a circle, or their initials in blue on the search's tint (as `HitImage` draws a person).
class SuggestionPhoto extends StatelessWidget {
  const SuggestionPhoto({super.key, required this.mentor});

  final Mentor mentor;

  @override
  Widget build(BuildContext context) {
    const size = SearchLook.avatar;
    final initials = ColoredBox(
      color: SearchLook.tint,
      child: Center(child: Text(mentor.initials, style: searchText(size * 0.34, FontWeight.w600, SearchLook.blue))),
    );
    final photo = mentor.avatar;
    Widget child = initials;
    if (photo?.asset != null) {
      child = Image.asset(photo!.asset!, fit: BoxFit.cover, errorBuilder: (_, _, _) => initials);
    } else if (photo?.url != null) {
      // Read and decoded at the size it is drawn, as `FeedAvatar` reads a photo.
      final pixels = (size * (MediaQuery.maybeDevicePixelRatioOf(context) ?? 3)).ceil();
      child = CachedNetworkImage(
        imageUrl: AppConfig.sizedUpload(photo!.url!, pixels),
        memCacheWidth: pixels,
        fit: BoxFit.cover,
        placeholder: (_, _) => initials,
        errorWidget: (_, _, _) => initials,
      );
    }
    return ClipOval(
      child: SizedBox(width: size, height: size, child: child),
    );
  }
}
