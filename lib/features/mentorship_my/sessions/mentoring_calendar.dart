import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/util/join_window.dart' show joinShown;
import '../../../core/widgets/chips.dart';
import '../group_sessions_screen.dart' show openGroupSession;
import '../loader.dart';
import '../mentoring_clock.dart';
import '../mentoring_format.dart';
import '../mentoring_links.dart';
import '../mentoring_models.dart';
import '../mentoring_repository.dart';
import '../pairing_screen.dart' show openPairing;
import '../widgets/kit.dart';
import '../widgets/month_grid.dart';
import 'hosted_session.dart';
import 'sides.dart';

/// Pushes the mentoring calendar, on [side] (the side it was opened from; All when null). [onOpenOwnCall] answers
/// "Open Booking" on a paid call of that same side (the side screen selects the tab that lists it); a call of the
/// other side opens through the website path its side's screen answers.
Future<void> openMentoringCalendar(
  BuildContext context, {
  MentoringSide? side,
  MentorshipLinks? links,
  MentoringRepository? repository,
  void Function(CalendarItem item)? onOpenOwnCall,
}) {
  final resolved = MentorshipLinks.resolve(context, links);
  final repo = repository ?? MentoringRepository(api: context.read<ApiClient>());
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) =>
          MentoringCalendarScreen(side: side, links: resolved, repository: repo, onOpenOwnCall: onOpenOwnCall),
    ),
  );
}

/// Both sides of mentoring: the calendar's sides when nothing says which the member holds.
const bothMentoringSides = <MentoringSide>{MentoringSide.mentor, MentoringSide.mentee};

/// The calendar's month on the member's sides: every pairing session, paid call and group session day, each with its
/// side, and which of them the chips keep (All, Mentor or Mentee).
class MentoringCalendarController extends ChangeNotifier {
  MentoringCalendarController(
    this.repository, {
    MentoringSide? side,
    Set<MentoringSide> sides = bothMentoringSides,
    DateTime Function()? now,
  }) : _sides = Set.unmodifiable(sides),
       _now = now {
    _side = choosesSide ? side : null;
    _month = _firstOfMonth(this.now);
    items = Loader(
      () => repository.calendarFor(
        _month,
        DateTime(_month.year, _month.month + 1),
        hostedGroups: _sides.contains(MentoringSide.mentor),
        registeredGroups: _sides.contains(MentoringSide.mentee),
      ),
      _notify,
    );
  }

  final MentoringRepository repository;
  final DateTime Function()? _now;
  Set<MentoringSide> _sides;
  MentoringSide? _side;
  late DateTime _month;
  bool _disposed = false;

  DateTime get now => _now?.call() ?? mentoringNow();

  /// The first day of the month shown.
  DateTime get month => _month;

  /// The sides the member holds (the website's `sides`).
  Set<MentoringSide> get sides => _sides;

  /// Only a member on both sides of mentoring has a side to choose (the website's `showRole`): the chips are theirs.
  bool get choosesSide => _sides.length > 1;

  /// The side the chips keep; null is All, which a member on one side never leaves.
  MentoringSide? get side => _side;

  void setSide(MentoringSide? side) {
    if (_side == side || (side != null && !choosesSide)) return;
    _side = side;
    _notify();
  }

  /// The member's sides as the page now knows them: the chips come with a second side and go with it, taking their
  /// choice back to All, and a side gained reads the month again (its group sessions), keeping what is shown meanwhile.
  Future<void> setSides(Set<MentoringSide> sides) {
    if (setEquals(sides, _sides)) return Future.value();
    final gained = sides.difference(_sides).isNotEmpty;
    _sides = Set.unmodifiable(sides);
    if (!choosesSide) _side = null;
    _notify();
    return gained ? items.load() : Future.value();
  }

  /// The month's entries: `calendarFor(month, next month)`.
  late final Loader<List<CalendarItem>> items;

  /// The entries on the chosen side (all of them on All).
  List<CalendarItem> get shown => [
    for (final i in items.data ?? const <CalendarItem>[])
      if (_side == null || i.side == _side) i,
  ];

  Future<void> previousMonth() => goToMonth(DateTime(_month.year, _month.month - 1));
  Future<void> nextMonth() => goToMonth(DateTime(_month.year, _month.month + 1));

  Future<void> goToMonth(DateTime day) {
    _month = _firstOfMonth(day);
    items.reset();
    _notify();
    return items.load();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  static DateTime _firstOfMonth(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month);
  }
}

/// "Calendar": for a member on both sides the chips All · Mentor · Mentee (opened on the side it came from), the month
/// with a dot on each day that holds something on the chosen side, the key to the dots, and the chosen day's entries;
/// an entry opens in full.
class MentoringCalendarScreen extends StatefulWidget {
  const MentoringCalendarScreen({
    super.key,
    this.side,
    this.sides = bothMentoringSides,
    this.links,
    this.repository,
    this.onOpenOwnCall,
    this.now,
    this.embedded = false,
  });

  /// The side it was opened from; null opens on All, as does any side for a member on one side.
  final MentoringSide? side;

  /// The sides the member holds (My Mentoring's): the chips only for both (the website's `showRole`), and a change
  /// while open is followed. Both by default, as the calendar a side screen pushes has always been.
  final Set<MentoringSide> sides;
  final MentorshipLinks? links;

  /// A seam for tests; the API by default.
  final MentoringRepository? repository;
  final void Function(CalendarItem item)? onOpenOwnCall;

  /// A seam for tests; the mentoring clock by default.
  final DateTime Function()? now;

  /// The Calendar tab of My Mentoring (owner, 10 Dec 2026): the chips, the month and the day, with no title bar; Open
  /// Booking on a call of either side is [onOpenOwnCall]'s (the page opens the side's tab with the call's row rung).
  final bool embedded;

  @override
  State<MentoringCalendarScreen> createState() => _MentoringCalendarScreenState();
}

class _MentoringCalendarScreenState extends State<MentoringCalendarScreen> {
  late final MentoringRepository _repo = widget.repository ?? MentoringRepository(api: context.read<ApiClient>());
  late final MentorshipLinks _links = MentorshipLinks.resolve(context, widget.links);
  late final MentoringCalendarController _c = MentoringCalendarController(
    _repo,
    side: widget.side,
    sides: widget.sides,
    now: widget.now,
  );
  DateTime? _picked;

  DateTime get _now => _c.now;

  DateTime get _today {
    final n = _now.toLocal();
    return DateTime(n.year, n.month, n.day);
  }

  @override
  void initState() {
    super.initState();
    _c.items.load();
  }

  @override
  void didUpdateWidget(MentoringCalendarScreen old) {
    super.didUpdateWidget(old);
    if (!setEquals(old.sides, widget.sides)) _c.setSides(widget.sides);
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final body = ListenableBuilder(listenable: _c, builder: (context, _) => _body(context));
    if (widget.embedded) return body;
    return MentoringPage(title: 'Calendar', onBell: () => _links.notifications(context), body: body);
  }

  Widget _body(BuildContext context) {
    final month = _c.month;
    final loader = _c.items;
    final shown = _c.shown;
    // Every entry the month shows marks its day, as the website's grid does: a calendar that hides what was cancelled
    // reads as free time that never was. What was cancelled or missed is set aside as a grey dot (T3-1).
    final marks = <int, Set<CalendarKind>>{};
    final struckDays = <int>{};
    for (final i in shown) {
      final at = i.at.toLocal();
      if (at.year != month.year || at.month != month.month) continue;
      if (calendarStruck(i)) {
        struckDays.add(at.day);
      } else {
        marks.putIfAbsent(at.day, () => {}).add(i.kind);
      }
    }
    // The chosen day follows the month: today in this month, else the month's first.
    final picked = _picked;
    final selected = picked != null && picked.year == month.year && picked.month == month.month
        ? picked
        : (_today.year == month.year && _today.month == month.month ? _today : month);
    final dayItems = [
      for (final i in shown)
        if (_sameDay(i.at.toLocal(), selected)) i,
    ];
    return LoadedList(
      loading: false,
      error: null,
      onRefresh: loader.load,
      children: [
        if (_c.choosesSide) ...[_SideChips(side: _c.side, onSelect: _c.setSide), const SizedBox(height: 6)],
        MonthGrid(
          month: month,
          selected: selected,
          marks: marks,
          struckDays: struckDays,
          today: _now,
          onSelect: (d) => setState(() => _picked = d),
          onPrevious: () => _go(_c.previousMonth),
          onNext: () => _go(_c.nextMonth),
        ),
        const SizedBox(height: 10),
        const _Legend(),
        SectionTitle(title: dayHeading(selected, now: _now), top: 16),
        if (!loader.loaded && loader.error == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 24),
            child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
          )
        else if (!loader.loaded)
          EmptyNote(
            icon: LucideIcons.cloudOff,
            title: 'Unable to Load My Calendar',
            body: loader.error!,
            action: 'Try Again',
            onAction: loader.load,
            compact: true,
          )
        else if (dayItems.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text('No events on this day.', style: MentoringText.body),
          )
        else
          for (final i in dayItems) _EntryRow(item: i, onTap: () => _open(context, i)),
      ],
    );
  }

  Future<void> _go(Future<void> Function() move) async {
    setState(() => _picked = null);
    await move();
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  void _open(BuildContext context, CalendarItem item) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      isScrollControlled: true,
      // Taller than the screen, it stops under the status bar, as a form sheet does.
      useSafeArea: true,
      builder: (sheet) => CalendarEntrySheet(
        item: item,
        clock: widget.now,
        onOpenPairing: item.mentorshipId == null
            ? null
            : () {
                Navigator.pop(sheet);
                openPairing(context, item.mentorshipId!, links: _links);
              },
        onOpenBooking: item.kind != CalendarKind.booking || item.purchaseId == null
            ? null
            : () {
                Navigator.pop(sheet);
                _openBooking(context, item);
              },
        onOpenSession: item.kind != CalendarKind.group || item.groupSessionId == null
            ? null
            : () {
                Navigator.pop(sheet);
                _openSession(context, item);
              },
      ),
    );
  }

  /// A call on the side the calendar was opened from goes back to that side's screen; any other opens through the
  /// website path its own side answers.
  void _openBooking(BuildContext context, CalendarItem item) {
    final own = widget.onOpenOwnCall;
    if (own != null && widget.embedded) {
      own(item);
      return;
    }
    if (own != null && widget.side != null && item.side == widget.side) {
      Navigator.pop(context);
      own(item);
      return;
    }
    _links.openSite(
      context,
      item.side == MentoringSide.mentor
          ? mentorSidePath(focusId: item.purchaseId)
          : '/mentorship/my/sessions/${item.purchaseId}',
    );
  }

  /// A session the member hosts opens the host's sheet; one they hold a seat at, its page.
  void _openSession(BuildContext context, CalendarItem item) {
    final id = item.groupSessionId!;
    if (item.side == MentoringSide.mentor) {
      openHostedGroupSession(context, id, api: _repo.api);
    } else {
      openGroupSession(context, id, links: _links);
    }
  }
}

/// All · Mentor · Mentee: the chosen one solid.
class _SideChips extends StatelessWidget {
  const _SideChips({required this.side, required this.onSelect});

  final MentoringSide? side;
  final ValueChanged<MentoringSide?> onSelect;

  @override
  Widget build(BuildContext context) {
    Widget chip(String label, MentoringSide? value) => IcrChip(
      key: ValueKey('calendar-side-${value?.name ?? 'all'}'),
      label: label,
      tone: side == value ? ChipTone.primary : ChipTone.filled,
      onTap: () => onSelect(value),
    );
    return ChipRow(
      padding: 0,
      children: [chip('All', null), chip('Mentor', MentoringSide.mentor), chip('Mentee', MentoringSide.mentee)],
    );
  }
}

/// What each dot means.
class _Legend extends StatelessWidget {
  const _Legend();

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 14,
      runSpacing: 4,
      children: [
        // One kind has one name on every screen (R5): the session rows' words (`SessionItem.kindLabel`).
        for (final (kind, label) in const [
          (CalendarKind.session, 'Mentoring'),
          (CalendarKind.booking, '1:1 Call'),
          (CalendarKind.group, 'Group Session'),
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 7,
                height: 7,
                decoration: BoxDecoration(color: MonthGrid.kindColor(kind), shape: BoxShape.circle),
              ),
              const SizedBox(width: 5),
              Text(label, style: MentoringText.meta),
            ],
          ),
      ],
    );
  }
}

/// A day's entry: its colour, title, hours and who with, and where it stands.
class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.item, required this.onTap});

  final CalendarItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final i = item;
    // Cancelled or missed: struck through and grey, its bar too, as the website's `EventRow` draws one (T3-1).
    final struck = calendarStruck(i);
    return MentoringCard(
      key: ValueKey('calendar-item-${i.id}'),
      onTap: onTap,
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Container(
            width: 4,
            height: 38,
            decoration: BoxDecoration(
              color: struck ? AppColors.outline : MonthGrid.kindColor(i.kind),
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  i.title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: struck
                      ? MentoringText.cardTitle.copyWith(
                          decoration: TextDecoration.lineThrough,
                          color: AppColors.outline,
                        )
                      : MentoringText.cardTitle,
                ),
                const SizedBox(height: 2),
                Text(
                  '${spanLabel(i.at, i.durationMin)}${i.counterpartName == null ? '' : ' · ${i.counterpartName}'}',
                  style: MentoringText.meta,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(calendarStatusWord(i), tone: calendarStatusTone(i)),
        ],
      ),
    );
  }
}

/// Drawn struck through and grey: it is not going to happen, or did not (cancelled or missed; the website's
/// `isStruck`). Its day keeps a grey dot.
bool calendarStruck(CalendarItem i) => i.status == 'CANCELLED' || i.status == 'NO_SHOW';

/// An entry's state in a word, as the calendar has always said it.
String calendarStatusWord(CalendarItem i) => switch (i.status) {
  'REQUESTED' => 'Awaiting',
  'COMPLETED' => 'Completed',
  'CANCELLED' => 'Cancelled',
  'NO_SHOW' => 'No-Show',
  _ =>
    i.kind != CalendarKind.group
        ? 'Booked'
        : i.side == MentoringSide.mentor
        ? 'Scheduled'
        : 'Going',
};

PillTone calendarStatusTone(CalendarItem i) => switch (i.status) {
  'CANCELLED' || 'NO_SHOW' => PillTone.grey,
  'REQUESTED' => PillTone.amber,
  'COMPLETED' => PillTone.blue,
  _ => PillTone.mint,
};

/// One calendar entry in full: what it is, when, how long and how it meets, with whom (or who hosts it), where it
/// stands, then Join in its window and the ways to open it.
class CalendarEntrySheet extends StatelessWidget {
  const CalendarEntrySheet({
    super.key,
    required this.item,
    this.onOpenPairing,
    this.onOpenBooking,
    this.onOpenSession,
    this.clock,
  });

  final CalendarItem item;
  final VoidCallback? onOpenPairing;
  final VoidCallback? onOpenBooking;
  final VoidCallback? onOpenSession;

  /// "Now"; the mentoring clock when null.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    final i = item;
    final now = clock?.call() ?? mentoringNow();
    final link = meetingUri(i.meetingLink);
    // The legend's words (R5); a booking is not always paid, so never "Paid Call".
    final kind = switch (i.kind) {
      CalendarKind.session => 'Mentoring',
      CalendarKind.booking => '1:1 Call',
      CalendarKind.group => 'Group Session',
    };
    final hostedByOther = i.kind == CalendarKind.group && i.side != MentoringSide.mentor;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(kind.toUpperCase(), style: MentoringText.pill.copyWith(color: AppColors.outline, letterSpacing: 0.8)),
            const SizedBox(height: 4),
            Text(i.title, style: MentoringText.hero),
            MetaLine(
              icon: LucideIcons.calendarClock,
              text: '${whenLabel(i.at)} (${daysFromNow(i.at, now: now)})',
            ),
            MetaLine(
              icon: LucideIcons.clock,
              text: '${minutesLabel(i.durationMin)}${i.mode == null ? '' : ' · ${modeLabel(i.mode!)}'}',
            ),
            if (i.counterpartName != null)
              MetaLine(
                icon: LucideIcons.user,
                text: hostedByOther ? 'Hosted by ${i.counterpartName}' : 'With ${i.counterpartName}',
              ),
            MetaLine(icon: LucideIcons.info, text: calendarStatusWord(i)),
            ActionWrap(
              top: 14,
              children: [
                if (link != null && i.open && joinShown(i.at, i.durationMin, now))
                  JoinButton(link: link, startsAt: i.at, durationMin: i.durationMin, clock: clock),
                if (onOpenPairing != null) QuietButton(label: 'Open Mentorship', onPressed: onOpenPairing),
                if (onOpenBooking != null) QuietButton(label: 'Open Booking', onPressed: onOpenBooking),
                if (onOpenSession != null) QuietButton(label: 'Open Session', onPressed: onOpenSession),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
