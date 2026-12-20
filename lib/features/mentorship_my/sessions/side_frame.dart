import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../widgets/blocks.dart' show captionStyle;
import '../widgets/kit.dart';

/// One entry of a side's ⋯ menu: its name, a count at the right (none when null) and what it opens. [key] makes the
/// entry's widget key, `side-more-<key>`.
class SideMoreEntry {
  const SideMoreEntry(this.label, {this.count, required this.onTap, required this.key});

  final String label;
  final int? count;
  final VoidCallback onTap;
  final String key;
}

/// The frame of both side screens (the approved design, 02 and 07): the title bar with the calendar and, when there is
/// anything in it, ⋯ before the bell; the side's caption; its five tabs, the Requests one with its badge; a hairline;
/// then the open tab's [body]. [embedded], it is a tab of My Mentoring (owner, 10 Dec 2026): the caption, the five tabs,
/// the hairline and the body, with no title bar (the page has its own, and the calendar is a tab of it).
class MentoringSideFrame extends StatelessWidget {
  const MentoringSideFrame({
    super.key,
    required this.title,
    required this.caption,
    required this.tabs,
    required this.selected,
    required this.onSelect,
    this.badges,
    required this.onCalendar,
    this.more = const [],
    required this.onBell,
    this.onBack,
    required this.body,
    this.embedded = false,
  });

  final String title, caption;
  final List<String> tabs;
  final int selected;
  final ValueChanged<int> onSelect;
  final List<int>? badges;
  final VoidCallback onCalendar;
  final List<SideMoreEntry> more;
  final VoidCallback onBell;
  final VoidCallback? onBack;
  final Widget body;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
          child: Text(
            caption,
            style: captionStyle.copyWith(color: AppColors.onSurfaceVariant),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: SegmentTabs(labels: tabs, selected: selected, onSelect: onSelect, badges: badges, pillPadding: 12),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
        Expanded(child: body),
      ],
    );
    if (embedded) return content;
    return MentoringPage(
      title: title,
      onBell: onBell,
      onBack: onBack,
      actions: [
        _BarIcon(
          key: const ValueKey('side-calendar'),
          icon: LucideIcons.calendarDays,
          label: 'Calendar',
          onTap: onCalendar,
        ),
        if (more.isNotEmpty) SideMoreButton(entries: more),
      ],
      body: content,
    );
  }
}

/// ⋯ in a mentoring title bar (`side-more`), opening its [entries] (`side-more-<key>`).
class SideMoreButton extends StatelessWidget {
  const SideMoreButton({super.key, required this.entries});

  final List<SideMoreEntry> entries;

  @override
  Widget build(BuildContext context) {
    return Builder(
      builder: (button) => _BarIcon(
        key: const ValueKey('side-more'),
        icon: LucideIcons.ellipsisVertical,
        label: 'More',
        onTap: () => _openMore(button, entries),
      ),
    );
  }

  /// The ⋯ menu, under the button: white, the app's popup elevation, about 170 dp wide, each entry's name at the left
  /// in the menu type every session row's ⋯ shares ([MentoringText.menuEntry]) and its count in grey at the right.
  static Future<void> _openMore(BuildContext button, List<SideMoreEntry> more) async {
    final box = button.findRenderObject() as RenderBox?;
    final overlay = Navigator.of(button).overlay?.context.findRenderObject() as RenderBox?;
    if (box == null || overlay == null) return;
    final topLeft = box.localToGlobal(Offset.zero, ancestor: overlay);
    final bottomRight = box.localToGlobal(box.size.bottomRight(Offset.zero), ancestor: overlay);
    final under = Rect.fromLTRB(topLeft.dx, bottomRight.dy + 4, bottomRight.dx, bottomRight.dy + 4);
    final picked = await showMenu<int>(
      context: button,
      position: RelativeRect.fromRect(under, Offset.zero & overlay.size),
      color: Colors.white,
      elevation: 3,
      constraints: const BoxConstraints(minWidth: 170, maxWidth: 280),
      items: [
        for (final (i, e) in more.indexed)
          PopupMenuItem<int>(
            key: ValueKey('side-more-${e.key}'),
            value: i,
            child: Row(
              children: [
                Expanded(child: Text(e.label, style: MentoringText.menuEntry)),
                if (e.count != null) ...[const SizedBox(width: 12), Text('${e.count}', style: MentoringText.meta)],
              ],
            ),
          ),
      ],
    );
    if (picked != null && picked < more.length) more[picked].onTap();
  }
}

/// A glyph in the title bar left of the bell, in the 40 x 56 tap area the bar's pencil takes.
class _BarIcon extends StatelessWidget {
  const _BarIcon({super.key, required this.icon, required this.label, required this.onTap});

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      child: InkResponse(
        onTap: onTap,
        radius: 24,
        child: SizedBox(width: 40, height: 56, child: Icon(icon, size: 20, color: AppColors.onSurfaceVariant)),
      ),
    );
  }
}
