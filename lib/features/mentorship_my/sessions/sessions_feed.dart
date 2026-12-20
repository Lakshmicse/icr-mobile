import 'package:flutter/foundation.dart';

import '../loader.dart';
import '../mentoring_clock.dart';
import '../mentoring_models.dart';
import '../mentoring_repository.dart';
import 'session_items.dart';
import 'sides.dart';

/// What one period's read of the two feeds holds.
class SessionFeedData {
  const SessionFeedData({this.sessions = const [], this.bookings = const []});

  final List<PairingSession> sessions;
  final List<RangeBooking> bookings;
}

/// Past's two views: the last 60 days, or one calendar month at a time.
enum PastView { last60Days, byMonth }

/// One side's sessions by period, as the website's sessions table reads them: Upcoming (today to 60 days ahead, then
/// the calls booked beyond) and Past (the last 60 days, or a month). Each load reads both feeds for its window
/// together; the rows are built on each call from the loaded feeds and the sources the side passes, so a source read
/// again after an action redraws them at once. Tells its listeners on every change.
class SessionsFeed extends ChangeNotifier {
  SessionsFeed(this.repository, {required this.side, DateTime Function()? now}) : _now = now {
    _month = _firstOfMonth(this.now);
    upcoming = Loader(() => _read(SessionPeriod.upcoming), _notify);
    past = Loader(
      () => _read(_pastView == PastView.byMonth ? SessionPeriod.month : SessionPeriod.past60, month: _month),
      _notify,
    );
  }

  final MentoringRepository repository;
  final MentoringSide side;
  final DateTime Function()? _now;

  /// The clock: the one given, else the mentoring screens' own.
  DateTime get now => _now?.call() ?? mentoringNow();

  late final Loader<SessionFeedData> upcoming;

  /// The window of [pastView] (and [month]).
  late final Loader<SessionFeedData> past;

  PastView _pastView = PastView.last60Days;
  late DateTime _month;
  bool _upcomingAsked = false;
  bool _pastAsked = false;
  bool _disposed = false;

  PastView get pastView => _pastView;

  /// The first day of the month By Month shows (this month at first).
  DateTime get month => _month;

  /// False on this month: By Month never steps into the future.
  bool get canGoToNextMonth => _month.isBefore(_firstOfMonth(now));

  Future<void> ensureUpcoming() {
    _upcomingAsked = true;
    return upcoming.ensure();
  }

  Future<void> ensurePast() {
    _pastAsked = true;
    return past.ensure();
  }

  /// Reads again whichever of the two was read.
  Future<void> refresh() =>
      Future.wait([if (_upcomingAsked || upcoming.loaded) upcoming.load(), if (_pastAsked || past.loaded) past.load()]);

  Future<void> showLast60Days() {
    if (_pastView == PastView.last60Days && (past.loaded || past.loading)) return Future.value();
    _pastView = PastView.last60Days;
    return _readPast();
  }

  /// By Month starts on this month.
  Future<void> showByMonth() {
    if (_pastView == PastView.byMonth && (past.loaded || past.loading)) return Future.value();
    _pastView = PastView.byMonth;
    _month = _firstOfMonth(now);
    return _readPast();
  }

  /// Back a month, as far as the member likes.
  Future<void> previousMonth() {
    _pastView = PastView.byMonth;
    _month = DateTime(_month.year, _month.month - 1);
    return _readPast();
  }

  /// Forward a month, up to this one.
  Future<void> nextMonth() {
    if (!canGoToNextMonth) return Future.value();
    _pastView = PastView.byMonth;
    _month = DateTime(_month.year, _month.month + 1);
    return _readPast();
  }

  /// Upcoming's rows, oldest first: the 60 days the feeds cover, then the calls booked beyond them on the side's open
  /// sales or purchases (the website's board lists every booked call), so on either side a call months ahead keeps its
  /// row under Later, its ⋯ and the ring an Open Booking puts on it (contract §3.4, §4.4).
  List<SessionItem> upcomingItems(SessionSources sources) {
    final rows = _upcomingWindow(sources);
    final at = now;
    final listed = {for (final i in rows) i.id};
    return [
      ...rows,
      for (final i in bookedCallsFrom(
        side: side,
        sources: sources,
        from: periodRange(SessionPeriod.upcoming, now: at).to,
        now: at,
      ))
        if (listed.add(i.id)) i,
    ];
  }

  /// The rows of the 60 days ahead, oldest first.
  List<SessionItem> _upcomingWindow(SessionSources sources) {
    final at = now;
    final range = periodRange(SessionPeriod.upcoming, now: at);
    return _items(upcoming.data, sources, range.from, range.to, range.newestFirst, at);
  }

  /// Past's rows for the view shown, newest first.
  List<SessionItem> pastItems(SessionSources sources) {
    final at = now;
    final range = periodRange(
      _pastView == PastView.byMonth ? SessionPeriod.month : SessionPeriod.past60,
      now: at,
      month: _month,
    );
    return _items(past.data, sources, range.from, range.to, range.newestFirst, at);
  }

  /// The earliest row of the 60 days ahead that is scheduled or in progress and not over, of one pairing when
  /// [mentorshipId] is given; a row on the other side never counts, nor a call booked beyond the 60 days (C16).
  SessionItem? nextScheduled(SessionSources sources, {String? mentorshipId}) {
    final at = now;
    for (final item in _upcomingWindow(sources)) {
      if (item.state != SessionState.scheduled && item.state != SessionState.inProgress) continue;
      if (item.ended(at)) continue;
      if (mentorshipId != null && item.mentorshipId != mentorshipId) continue;
      return item;
    }
    return null;
  }

  List<SessionItem> _items(
    SessionFeedData? data,
    SessionSources sources,
    DateTime from,
    DateTime to,
    bool newestFirst,
    DateTime at,
  ) => buildSessionItems(
    side: side,
    sessions: data?.sessions ?? const [],
    bookings: data?.bookings ?? const [],
    sources: sources,
    from: from,
    to: to,
    newestFirst: newestFirst,
    now: at,
  );

  Future<SessionFeedData> _read(SessionPeriod period, {DateTime? month}) async {
    final range = periodRange(period, now: now, month: month);
    final reads = await Future.wait<Object>([
      repository.sessionsBetween(range.from, range.to),
      repository.bookingsBetween(range.from, range.to),
    ]);
    return SessionFeedData(sessions: reads[0] as List<PairingSession>, bookings: reads[1] as List<RangeBooking>);
  }

  Future<void> _readPast() {
    _pastAsked = true;
    past.reset();
    _notify();
    return past.load();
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
