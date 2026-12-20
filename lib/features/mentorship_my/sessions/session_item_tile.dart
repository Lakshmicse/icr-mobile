import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/util/join_window.dart' show joinShown;
import '../../workspaces/page_kit.dart' show WsDateTile;
import '../mentoring_format.dart' show meetingUri;
import '../widgets/kit.dart';
import 'session_items.dart';

/// One entry of a row's ⋯ menu ("Cancel Session"); a [danger] entry reads red.
class SessionItemMenu {
  const SessionItemMenu(this.label, this.onSelected, {this.danger = false});

  final String label;
  final VoidCallback onSelected;
  final bool danger;
}

/// A row's ⋯: the app's 18 dp glyph in a 40 dp slot, opening a white menu of [items] in the title bar's menu type
/// ([MentoringText.menuEntry]), a danger entry in red.
class SessionMenuButton extends StatelessWidget {
  const SessionMenuButton({super.key, required this.items, this.tooltip = 'More'});

  final List<SessionItemMenu> items;
  final String tooltip;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<int>(
      tooltip: tooltip,
      color: Colors.white,
      padding: EdgeInsets.zero,
      iconSize: 18,
      icon: const Icon(LucideIcons.ellipsisVertical, size: 18, color: AppColors.onSurfaceVariant),
      style: IconButton.styleFrom(
        minimumSize: const Size(40, 36),
        fixedSize: const Size(40, 36),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
      onSelected: (i) => items[i].onSelected(),
      itemBuilder: (_) => [
        for (final (i, m) in items.indexed)
          PopupMenuItem<int>(
            value: i,
            child: Text(
              m.label,
              style: m.danger ? MentoringText.menuEntry.copyWith(color: AppColors.error) : MentoringText.menuEntry,
            ),
          ),
      ],
    );
  }
}

/// A row of both sides' Upcoming and Past (the approved design, 04 and 05): the date tile (grey once the hour is
/// over), the title, who it is with or the group's day and seats, the facts, the kind and the status, then the row's
/// buttons on a line of their own with its ⋯ at the end. Drawn on the blue tint when a notice or a link named it.
class SessionItemTile extends StatelessWidget {
  const SessionItemTile({
    super.key,
    required this.item,
    required this.now,
    this.buttons = const [],
    this.menu = const [],
    this.onTap,
    this.focused = false,
  });

  final SessionItem item;
  final DateTime now;
  final List<Widget> buttons;
  final List<SessionItemMenu> menu;
  final VoidCallback? onTap;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final rowKey = ValueKey('session-item-${item.id}');
    final line = item.personLine;
    return MentoringCard(
      // The row's own key, unless the caller already gave it that one.
      key: key == rowKey ? null : rowKey,
      onTap: onTap,
      tint: focused ? MentoringColors.focus : null,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WsDateTile(at: item.at, weekday: false, past: item.ended(now)),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.title, style: MentoringText.cardTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
                if (line != null && line.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(line, style: sessionPersonStyle, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ),
                Padding(
                  padding: const EdgeInsets.only(top: 2),
                  child: Text(item.metaLine(now), style: MentoringText.meta),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      SessionKindLabel(label: item.kindLabel, icon: item.kindIcon),
                      StatusPill(item.statusWord, tone: item.statusTone),
                    ],
                  ),
                ),
                if (buttons.isNotEmpty || menu.isNotEmpty)
                  RowActions(buttons: buttons, menu: menu, menuKey: ValueKey('session-more-${item.id}')),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The line under a row's title naming who it is with: the facts' size in the body's dark grey.
TextStyle get sessionPersonStyle => MentoringText.meta.copyWith(color: AppColors.onSurfaceVariant);

/// "1:1 Call", "Mentoring", "Group Session": plain grey words with a 12 dp glyph, never a pill, so a kind never reads
/// as a status.
class SessionKindLabel extends StatelessWidget {
  const SessionKindLabel({super.key, required this.label, required this.icon});

  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 12, color: AppColors.outline),
        const SizedBox(width: 4),
        Text(label, style: MentoringText.meta),
      ],
    );
  }
}

/// A row's buttons on a line of their own, wrapping when they need to, with the row's ⋯ at the line's end.
class RowActions extends StatelessWidget {
  const RowActions({super.key, required this.buttons, this.menu = const [], this.menuKey, this.top = 10});

  final List<Widget> buttons;
  final List<SessionItemMenu> menu;
  final Key? menuKey;
  final double top;

  @override
  Widget build(BuildContext context) {
    if (buttons.isEmpty && menu.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(child: Wrap(spacing: 8, runSpacing: 8, children: buttons)),
          if (menu.isNotEmpty) SessionMenuButton(key: menuKey, items: menu),
        ],
      ),
    );
  }
}

/// The Join for a row: a [JoinButton] for a booked session or call that is not over, has a meeting link and is on its
/// own local day, while its window has not closed (before it opens, the greyed "Join from 5:45 PM"); null otherwise.
/// A booking still to be paid for has no Join.
Widget? sessionJoinButton(SessionItem item, DateTime now, {DateTime Function()? clock}) {
  if (item.state != SessionState.scheduled && item.state != SessionState.inProgress) return null;
  if (item.payment == SessionPayment.due) return null;
  final link = meetingUri(item.meetingLink);
  if (link == null) return null;
  final at = item.at.toLocal();
  final today = now.toLocal();
  if (at.year != today.year || at.month != today.month || at.day != today.day) return null;
  if (!joinShown(item.at, item.durationMin, now)) return null;
  return JoinButton(link: link, startsAt: item.at, durationMin: item.durationMin, clock: clock);
}
