import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'module_look.dart';

/// Popular jobs, Popular in Learning, Popular on the Market Place and Popular mentors between the timeline's posts
/// (`GET /timeline/rails`, HOME_TIMELINE.md §1.7), each drawn as LinkedIn's module of suggestions (spec §4.1) with no
/// pill: the record's picture, its name, one line describing it, and why it is there. A row opens the record through
/// the app's site router (its own screen where the app has one); the title row and "Show all" open its tab.
class RailModule extends StatelessWidget {
  const RailModule({super.key, required this.kind, required this.row});

  /// Which row between posts this is (its keys: `module:<kind>`).
  final TimelineModuleKind kind;
  final RailRow row;

  /// LinkedIn's modules show three records; the tab holds the rest.
  static const shown = 3;

  @override
  Widget build(BuildContext context) {
    if (row.items.isEmpty) return const SizedBox.shrink();
    final nav = context.read<TimelineNav>();
    return ModuleCard(
      kind: kind.name,
      title: row.kind.title,
      onShowAll: () => nav.openRailTab(context, row.kind),
      rows: [for (final item in row.items.take(shown)) RailRowTile(item: item, kind: kind.name)],
    );
  }
}

/// One record of a rail, as LinkedIn's Recommended row (spec §4.1: the name 16 sp 600, the description 14 sp, the
/// reason row 12 sp grey with its glyph, no gap above it): a job's company and city, a course's institute and length,
/// a supplier's line of work and city, a mentor's headline and first competency; then why it is shown with its
/// figure ("Popular on ICR • Rated 4.7").
class RailRowTile extends StatelessWidget {
  const RailRowTile({super.key, required this.item, required this.kind});

  final RailItem item;
  final String kind;

  /// The description: the subtitle and the meta, LinkedIn's "Company • Chemical Manufacturing".
  static String? descriptionOf(RailItem item) {
    final parts = [
      for (final part in [item.subtitle, item.meta])
        if (part != null && part.trim().isNotEmpty) part.trim(),
    ];
    return parts.isEmpty ? null : parts.join(' • ');
  }

  /// The reason with the record's figure: "Popular on ICR • Rated 4.7", "Chosen by 2 members • Applied by 2 members".
  static String reasonOf(RailItem item) => [item.reason.text, ?item.stat?.text].join(' • ');

  /// LinkedIn's trend line beside "Popular on …" (its "Popular on LinkedIn"), and two people beside the reader's own
  /// network; a topic or "New on ICR" has none.
  static LiGlyph? reasonGlyph(RailSignal signal) => switch (signal) {
    RailSignal.popular || RailSignal.followers => LiGlyph.trending,
    RailSignal.network => LiGlyph.connections,
    RailSignal.interest || RailSignal.isNew => null,
  };

  @override
  Widget build(BuildContext context) {
    final description = descriptionOf(item);
    return ModuleRow(
      key: ValueKey('module-row:$kind:${item.id}'),
      semanticLabel: [item.title, ?description].join(', '),
      onTap: () => context.read<TimelineNav>().openPath(context, item.href),
      picture: ModulePicture(
        picture: item.picture,
        name: item.title,
        // A mentor is a person: a round photo, as everywhere on the timeline. A logo or a cover is square.
        round: item.kind == RailKind.mentors,
      ),
      lines: [
        LiTextBox(item.title, style: LiType.moduleName, firstLine: ModuleLook.nameLine),
        if (description != null)
          LiTextBox(description, style: LiType.moduleDescription, firstLine: ModuleLook.descriptionLine),
        LiReasonLine(reasonOf(item), glyph: reasonGlyph(item.reason.signal)),
      ],
    );
  }
}
