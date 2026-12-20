import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import 'hub_model.dart';

/// My Mentoring's tab row (the website's `MentoringHeaderTabs`): every tab the member holds, in one scrollable line of
/// words, the open one in the brand colour over a 2 dp bar, and a count beside Mentor Engagements and Mentoring Sessions
/// while anything waits. LinkedIn's tabs, not pills: the pills are the sub-tabs inside a side. Each tab is
/// `hub-tab-<key>`; the open one is brought into view along the line, never by moving the page.
class HubTabRow extends StatefulWidget {
  const HubTabRow({super.key, required this.tabs, required this.selected, required this.onSelect, this.badgeOf});

  final List<HubTab> tabs;
  final HubTab selected;
  final ValueChanged<HubTab> onSelect;
  final int Function(HubTab tab)? badgeOf;

  /// The row's height, its two hairlines included.
  static const height = 44.0;

  @override
  State<HubTabRow> createState() => _HubTabRowState();
}

class _HubTabRowState extends State<HubTabRow> {
  final _keys = <HubTab, GlobalKey>{};

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(HubTabRow old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected || old.tabs.length != widget.tabs.length) _reveal();
  }

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[widget.selected]?.currentContext;
      final box = ctx?.findRenderObject();
      if (!mounted || ctx == null || box == null) return;
      Scrollable.maybeOf(ctx)?.position.ensureVisible(box, alignment: 0.5, duration: const Duration(milliseconds: 200));
    });
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: HubTabRow.height,
      // A hairline above (the website's divider between the header card and its tabs) and below.
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: AppColors.outlineVariant),
          bottom: BorderSide(color: AppColors.outlineVariant),
        ),
      ),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [for (final t in widget.tabs) _tab(t)]),
      ),
    );
  }

  Widget _tab(HubTab t) {
    final on = t == widget.selected;
    final badge = widget.badgeOf?.call(t) ?? 0;
    final ink = on ? AppColors.primary : AppColors.onSurfaceVariant;
    return Semantics(
      key: _keys.putIfAbsent(t, GlobalKey.new),
      button: true,
      selected: on,
      child: InkWell(
        key: ValueKey('hub-tab-${t.key}'),
        onTap: () => widget.onSelect(t),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: on ? AppColors.primary : Colors.transparent, width: 2)),
          ),
          alignment: Alignment.center,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(t.label, style: AppText.plexSans(13, on ? FontWeight.w600 : FontWeight.w500, ink, lineHeight: 18)),
              if (badge > 0) ...[
                const SizedBox(width: 5),
                Container(
                  key: ValueKey('hub-badge-${t.key}'),
                  constraints: const BoxConstraints(minWidth: 18),
                  height: 18,
                  padding: const EdgeInsets.symmetric(horizontal: 5),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(9)),
                  child: Text('$badge', style: AppText.plexSans(10, FontWeight.w700, Colors.white, lineHeight: 12)),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
