import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../mentoring_format.dart' show monthLabel;
import '../widgets/blocks.dart' show GroupLabel;
import '../widgets/kit.dart';
import 'session_items.dart';
import 'sessions_feed.dart';

/// The body of a side's Upcoming or Past tab: one side's sessions from its [feed], each drawn by [itemBuilder].
///
/// Upcoming groups them under Today, Next 7 Days and Later, oldest first. Past opens on the last 60 days with "Past 60
/// Days" and "By Month" above the rows (By Month adds the month and its arrows), newest first. [after] follows the
/// sessions (the sales or purchases that closed); [onNearEnd] says the list came within 400 dp of its end, so they can
/// page, and is also said once when the list is too short to scroll. A pull reads the feed again and runs [onRefresh].
class SessionsList extends StatefulWidget {
  const SessionsList({
    super.key,
    required this.feed,
    required this.past,
    required this.sources,
    required this.itemBuilder,
    this.after = const [],
    this.emptyAction,
    this.onEmptyAction,
    this.onNearEnd,
    this.onRefresh,
  });

  final SessionsFeed feed;
  final bool past;
  final SessionSources sources;
  final Widget Function(BuildContext context, SessionItem item) itemBuilder;

  /// Sections drawn after the sessions (Past Engagements, Past Purchases).
  final List<Widget> after;

  /// The mentee's "Find a Mentor" under an empty Upcoming.
  final String? emptyAction;
  final VoidCallback? onEmptyAction;

  /// The list came within 400 dp of its end (paging [after]).
  final VoidCallback? onNearEnd;

  /// Run with the feed's own refresh on a pull.
  final Future<void> Function()? onRefresh;

  /// How near the end, in dp, counts as near.
  static const nearEnd = 400.0;

  /// How far past the screen the rows are built, so a row a notice named can be brought into view (`revealOnce`)
  /// wherever it sits in the period.
  static const builtAhead = 4000.0;

  @override
  State<SessionsList> createState() => _SessionsListState();
}

class _SessionsListState extends State<SessionsList> {
  final _own = ScrollController();

  /// The page's scroll, on My Mentoring ([SharesPageScroll]); null elsewhere.
  ScrollController? _page;

  ScrollController get _scroll => _page ?? _own;

  /// How many rows the list held when it last said, being too short to scroll, that it was near its end.
  int? _shortSaidAt;

  @override
  void initState() {
    super.initState();
    _own.addListener(_onScroll);
    _ensure();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final page = SharesPageScroll.controllerOf(context);
    if (page == _page) return;
    _page?.removeListener(_onScroll);
    _page = page;
    _page?.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(SessionsList old) {
    super.didUpdateWidget(old);
    if (old.past != widget.past || old.feed != widget.feed) _ensure();
  }

  @override
  void dispose() {
    // The page's controller is the page's to dispose.
    _page?.removeListener(_onScroll);
    _own.dispose();
    super.dispose();
  }

  /// Reads the tab's period the first time it is shown (after the frame: a read tells the feed's listeners at once).
  void _ensure() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      widget.past ? widget.feed.ensurePast() : widget.feed.ensureUpcoming();
    });
  }

  void _onScroll() {
    final near = widget.onNearEnd;
    if (near == null || !_scroll.hasClients) return;
    if (_scroll.position.extentAfter < SessionsList.nearEnd) near();
  }

  /// A list too short to scroll is already at its end: say so once for what it holds.
  void _checkShort(int rows) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final near = widget.onNearEnd;
      if (!mounted || near == null || !_scroll.hasClients || _shortSaidAt == rows) return;
      if (_scroll.position.maxScrollExtent > 0) return;
      _shortSaidAt = rows;
      near();
    });
  }

  Future<void> _refresh() => Future.wait<void>([widget.feed.refresh(), ?widget.onRefresh?.call()]);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.feed,
      builder: (context, _) => widget.past ? _pastList(context) : _upcomingList(context),
    );
  }

  Widget _upcomingList(BuildContext context) {
    final feed = widget.feed;
    final loader = feed.upcoming;
    if (!loader.loaded) {
      return LoadedList(
        loading: loader.error == null,
        error: loader.error,
        errorTitle: 'Unable to Load Sessions',
        onRefresh: _refresh,
        controller: _scroll,
        children: const [],
      );
    }
    final items = feed.upcomingItems(widget.sources);
    final children = <Widget>[
      if (items.isEmpty)
        EmptyNote(
          icon: LucideIcons.calendarDays,
          title: 'No Upcoming Sessions',
          body: 'No sessions booked in the next 60 days.',
          action: widget.emptyAction,
          onAction: widget.onEmptyAction,
          compact: widget.after.isNotEmpty,
        )
      else
        for (final bucket in UpcomingBucket.values)
          ..._bucket(context, bucket, [
            for (final item in items)
              if (upcomingBucketOf(item.at, feed.now) == bucket) item,
          ], first: bucket == _firstBucket(items, feed.now)),
      ...widget.after,
    ];
    _checkShort(children.length);
    return LoadedList(
      loading: false,
      error: null,
      onRefresh: _refresh,
      controller: _scroll,
      cacheExtent: SessionsList.builtAhead,
      children: children,
    );
  }

  UpcomingBucket? _firstBucket(List<SessionItem> items, DateTime now) =>
      items.isEmpty ? null : upcomingBucketOf(items.first.at, now);

  List<Widget> _bucket(BuildContext context, UpcomingBucket bucket, List<SessionItem> items, {required bool first}) {
    if (items.isEmpty) return const [];
    final name = switch (bucket) {
      UpcomingBucket.today => 'Today',
      UpcomingBucket.nextSevenDays => 'Next 7 Days',
      UpcomingBucket.later => 'Later',
    };
    return [
      // Each group with its count, as the website's board heads its groups ("LATER 1") and Offerings heads its own
      // ("Programmes · 1"; T3-7).
      GroupLabel('$name · ${items.length}', top: first ? 0 : 14),
      for (final item in items) widget.itemBuilder(context, item),
    ];
  }

  Widget _pastList(BuildContext context) {
    final feed = widget.feed;
    final loader = feed.past;
    final byMonth = feed.pastView == PastView.byMonth;
    final items = loader.loaded ? feed.pastItems(widget.sources) : const <SessionItem>[];
    final children = <Widget>[
      _PeriodToggle(byMonth: byMonth, onLast60Days: feed.showLast60Days, onByMonth: feed.showByMonth),
      if (byMonth)
        _MonthStepper(
          label: monthLabel(feed.month),
          onPrevious: feed.previousMonth,
          onNext: feed.canGoToNextMonth ? feed.nextMonth : null,
        ),
      if (!loader.loaded && loader.error == null)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 32),
          child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
        )
      else if (!loader.loaded)
        EmptyNote(
          icon: LucideIcons.cloudOff,
          title: 'Unable to Load Sessions',
          body: loader.error!,
          action: 'Try Again',
          onAction: loader.load,
          compact: true,
        )
      else if (items.isEmpty)
        byMonth
            ? Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Text('No sessions in ${monthLabel(feed.month)}.', style: MentoringText.body),
              )
            : EmptyNote(
                icon: LucideIcons.calendarDays,
                title: 'No Past Sessions',
                body: 'No sessions in the last 60 days. Select a month to look further back.',
                compact: widget.after.isNotEmpty,
              )
      else
        for (final item in items) widget.itemBuilder(context, item),
      ...widget.after,
    ];
    // Paging what follows waits until the sessions are read: until then the list is short only for now.
    if (loader.loaded) _checkShort(children.length);
    return LoadedList(
      loading: false,
      error: null,
      onRefresh: _refresh,
      controller: _scroll,
      cacheExtent: SessionsList.builtAhead,
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
      children: children,
    );
  }
}

/// "Past 60 Days" | "By Month": the chosen one on the blue tint with its tick, so the pair never reads as a second
/// tab strip under the tabs. Each is the design's 32 dp Material 3 chip (PNG 05).
class _PeriodToggle extends StatelessWidget {
  const _PeriodToggle({required this.byMonth, required this.onLast60Days, required this.onByMonth});

  final bool byMonth;
  final VoidCallback onLast60Days;
  final VoidCallback onByMonth;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 8, bottom: 2),
      child: Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [_chip('Past 60 Days', !byMonth, onLast60Days), _chip('By Month', byMonth, onByMonth)],
      ),
    );
  }

  Widget _chip(String label, bool selected, VoidCallback onTap) => ChoiceChip(
    label: Text(label),
    selected: selected,
    onSelected: (_) => onTap(),
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
    // At a phone's density Material's chip is 36 dp inside its 1 dp outline, 38 in all; three steps of density take
    // the 6 dp off, with the words and the tick still centred.
    visualDensity: const VisualDensity(vertical: -3),
    showCheckmark: true,
    selectedColor: _tint,
    checkmarkColor: AppColors.primary,
    backgroundColor: Colors.white,
    labelStyle: TextStyle(color: selected ? AppColors.primary : AppColors.onSurfaceVariant),
  );

  static const _tint = Color(0xFFE7EEFF);
}

/// "‹ December 2026 ›", as the calendar heads a month; › is off on this month.
class _MonthStepper extends StatelessWidget {
  const _MonthStepper({required this.label, required this.onPrevious, required this.onNext});

  final String label;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;

  @override
  Widget build(BuildContext context) {
    // The arrows sit 12 dp out into the page margin, as the month grid's do.
    return LayoutBuilder(
      builder: (context, box) => SizedBox(
        height: 48,
        child: OverflowBox(
          minWidth: box.maxWidth + 24,
          maxWidth: box.maxWidth + 24,
          child: Row(
            children: [
              IconButton(
                key: const ValueKey('month-previous'),
                tooltip: 'Previous Month',
                onPressed: onPrevious,
                icon: const Icon(LucideIcons.chevronLeft, size: 18, color: AppColors.onSurfaceVariant),
              ),
              Expanded(
                child: Text(label, textAlign: TextAlign.center, style: MentoringText.section),
              ),
              IconButton(
                key: const ValueKey('month-next'),
                tooltip: 'Next Month',
                onPressed: onNext,
                icon: Icon(
                  LucideIcons.chevronRight,
                  size: 18,
                  color: onNext == null ? AppColors.outlineVariant : AppColors.onSurfaceVariant,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
