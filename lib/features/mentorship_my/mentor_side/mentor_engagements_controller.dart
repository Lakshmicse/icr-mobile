import 'package:flutter/foundation.dart';

import '../../mentor_desk/mentor_desk_controller.dart';
import '../../mentor_desk/mentor_desk_models.dart';
import '../../mentor_desk/mentor_desk_repository.dart';
import '../loader.dart';
import '../mentoring_clock.dart';
import '../mentoring_models.dart';
import '../sessions/session_items.dart';
import '../sessions/sessions_feed.dart';
import '../sessions/sides.dart';
import 'mentor_asks.dart';

/// What My Mentor Engagements reads (contract §3.1): the Mentor Desk's controller for the requests to be mentored, the
/// sales, the sold terms, the mentees and what it already does with them, the mentor side's sessions by period, the
/// hosted group sessions and the closed sales a page at a time. Tells its listeners whenever any of them changes.
///
/// Of the Desk's controller it uses only `repository`, `mentoring`, `roster`, `sold`, `terms`, `now`, `refreshCore()`
/// and its actions, never its derived lists or the Dashboard's own reads.
class MentorEngagementsController extends ChangeNotifier {
  MentorEngagementsController(this.repository, {DateTime Function()? now, this.viewerId})
    : _now = now,
      desk = MentorDeskController(repository, nowFn: now, viewerId: viewerId),
      feed = SessionsFeed(repository.mentoring, side: MentoringSide.mentor, now: now) {
    desk.addListener(_notify);
    feed.addListener(_notify);
    hosted = Loader(repository.mentoring.hostedGroupSessions, _notify);
    pastSales = PagedLoader(
      (page, limit) => repository.mentoring.purchasesPage(seller: true, scope: 'closed', page: page, limit: limit),
      _notify,
    );
  }

  final MentorDeskRepository repository;

  /// Who is reading: a missed session both people missed is theirs to answer only when someone else reported it.
  final String? viewerId;
  final DateTime Function()? _now;

  /// The Desk's controller: the requests, sales, terms and mentees, and the actions on them.
  final MentorDeskController desk;

  /// The mentor side's sessions by period.
  final SessionsFeed feed;

  /// The group sessions the member hosts.
  late final Loader<List<GroupSession>> hosted;

  /// The sales that have closed, newest first, 20 at a time.
  late final PagedLoader<ServicePurchase> pastSales;

  bool _started = false;
  bool _disposed = false;

  DateTime get now => (_now ?? mentoringNow)();

  /// [start] has run: My Mentoring keeps this controller while the member looks at its other tabs, and the side reads
  /// everything again only on a pull.
  bool get started => _started;

  /// What the side adds to the two feeds: the open sales, then the closed ones read so far (they say how a call whose
  /// sale closed was paid, on Upcoming as on Past), the sold terms and the hosted group sessions.
  SessionSources get sources {
    final seen = <String>{};
    return SessionSources(
      purchases: [
        for (final p in [for (final r in desk.sold.data ?? const <SoldRow>[]) r.purchase, ...pastSales.items])
          if (seen.add(p.id)) p,
      ],
      terms: desk.terms.data ?? const [],
      groups: hosted.data ?? const [],
    );
  }

  /// Everything the screen holds, for deciding where a named record lives.
  MentorEngagementsSnapshot get snapshot => MentorEngagementsSnapshot(
    incoming: desk.mentoring.received.data ?? const [],
    sold: desk.sold.data ?? const [],
    terms: desk.terms.data ?? const [],
    hosted: hosted.data ?? const [],
    roster: desk.roster.data ?? const [],
    pairings: desk.mentoring.pairings.data ?? const [],
    now: now,
    viewerId: viewerId,
  );

  /// What the Requests tab lists; its count is the badge.
  MentorRequestsModel get requests => snapshot.requests;

  /// The four reads the opening tab waits for (the requests to be mentored, the sales, the terms, the hosted group
  /// sessions) have each answered, or failed.
  bool get settled => [
    desk.mentoring.received,
    desk.sold,
    desk.terms,
    hosted,
  ].every((l) => l.loaded || (!l.loading && l.error != null));

  /// The sale [purchaseId] among the open ones, if it is there.
  SoldRow? soldRow(String? purchaseId) {
    if (purchaseId == null) return null;
    for (final r in desk.sold.data ?? const <SoldRow>[]) {
      if (r.id == purchaseId) return r;
    }
    return null;
  }

  /// The live pairings where the member is the mentor.
  List<Pairing> get liveMentees => desk.roster.data ?? const [];

  /// Reads everything the first screenful needs: the Desk's core (the requests, the sales and the terms), the mentees,
  /// every pairing, the hosted group sessions, the sessions ahead, the first page of closed sales (a call held earlier
  /// today reads its payment word from its closed sale on Upcoming at once, as the mentee's side reads its closed
  /// purchases at start), and the certificates and concerns the ⋯ counts. It does not wait on the mentor profile's
  /// state (decision 12). The first time, what My Mentoring has read already through [desk]'s mentoring (every pairing,
  /// the certificates and the concerns) is not read again. Called again, it reads it all again, the tabs opened since
  /// included.
  Future<void> start() {
    final first = !_started;
    _started = true;
    final m = desk.mentoring;
    return Future.wait([
      desk.refreshCore(),
      desk.roster.load(),
      first ? m.pairings.ensure() : m.pairings.load(),
      hosted.load(),
      first ? feed.ensureUpcoming() : feed.refresh(),
      pastSales.load(),
      first ? m.certificates.ensure() : m.certificates.load(),
      first ? m.concerns.ensure() : m.concerns.load(),
      if (!first && desk.mentoring.goals.loaded) desk.mentoring.goals.load(),
    ]);
  }

  /// What a tab reads the first time it opens: Past its period (and the closed sales, should the first read have
  /// failed), Goals the goals.
  Future<void> ensureTab(MentorTab tab) => switch (tab) {
    MentorTab.past => Future.wait([feed.ensurePast(), pastSales.ensure()]),
    MentorTab.goals => desk.mentoring.goals.ensure(),
    _ => Future.value(),
  };

  /// After an action on a sale, a term or a session: the sales, the terms, the sessions and the first page of closed
  /// sales again (a call marked held or cancelled closes its sale, whose word its row then reads from there). A Desk
  /// action has already read again the list it changed, the sales ([soldRead]) or the terms ([termsRead]), so that one
  /// is not read twice.
  Future<void> afterAction({bool soldRead = false, bool termsRead = false}) => Future.wait([
    if (!soldRead) desk.sold.load(),
    if (!termsRead) desk.terms.load(),
    feed.refresh(),
    pastSales.load(),
  ]);

  /// A pull on Requests.
  Future<void> refreshRequests() =>
      Future.wait([desk.mentoring.received.load(), desk.sold.load(), desk.terms.load(), hosted.load(), feed.refresh()]);

  /// A pull on Mentees.
  Future<void> refreshMentees() =>
      Future.wait([desk.roster.load(), desk.mentoring.pairings.load(), desk.terms.load(), feed.refresh()]);

  /// A pull on Upcoming (the list reads its own period again), with the first page of closed sales: a call whose sale
  /// the other side closed since reads its payment word from there.
  Future<void> refreshSessions() => Future.wait([desk.sold.load(), desk.terms.load(), hosted.load(), pastSales.load()]);

  /// A pull on Past (the list reads its own period again).
  Future<void> refreshPast() => Future.wait([pastSales.load(), desk.terms.load(), hosted.load()]);

  /// A pull on Goals.
  Future<void> refreshGoals() =>
      Future.wait([desk.mentoring.goals.load(), desk.mentoring.pairings.load(), desk.roster.load()]);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    desk.removeListener(_notify);
    feed.removeListener(_notify);
    desk.dispose();
    feed.dispose();
    super.dispose();
  }
}
