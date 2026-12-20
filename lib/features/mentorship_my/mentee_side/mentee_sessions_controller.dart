import 'package:flutter/foundation.dart';

import '../loader.dart';
import '../mentoring_clock.dart';
import '../mentoring_models.dart';
import '../mentoring_repository.dart';
import '../my_mentoring_controller.dart';
import '../sessions/session_items.dart';
import '../sessions/sessions_feed.dart';
import '../sessions/sides.dart';
import 'mentee_purchases.dart';

/// What My Mentoring Sessions reads (contract §4.1): the member's mentors, requests and goals through My Mentoring's
/// controller ([my], with its purchases book for every flow), their sessions as a mentee ([feed]), and the purchases
/// split as the API scopes them: still running ([openPurchases]), 1:1 sessions asked for ([sessionRequests]) and
/// closed ([pastPurchases], paged). It tells its listeners whenever any of them changes.
///
/// [shared], when given, is the [my] to read through, someone else's (My Mentoring gives the mentor side's, so the page
/// reads the member's mentoring once for both sides): this controller listens to it and leaves it to its owner to
/// dispose.
class MenteeSessionsController extends ChangeNotifier {
  MenteeSessionsController(this.repository, {DateTime Function()? now, MyMentoringController? shared})
    : _now = now,
      _ownsMy = shared == null,
      my = shared ?? MyMentoringController(repository),
      feed = SessionsFeed(repository, side: MentoringSide.mentee, now: now) {
    openPurchases = Loader(() => repository.purchasesWhere(seller: false, scope: 'open', requests: 'exclude'), _notify);
    sessionRequests = Loader(() => repository.purchasesWhere(seller: false, scope: 'all', requests: 'only'), _notify);
    pastPurchases = PagedLoader(
      (page, limit) =>
          repository.purchasesPage(seller: false, scope: 'closed', requests: 'exclude', page: page, limit: limit),
      _notify,
    );
    recommended = Loader(repository.recommendedMentors, _notify);
    matching = Loader(repository.matchingFacts, _notify);
    my.addListener(_notify);
    feed.addListener(_notify);
  }

  final MentoringRepository repository;
  final DateTime Function()? _now;

  /// [my] was made here, so it is disposed here.
  final bool _ownsMy;

  /// Pairings, requests sent, the quota, the intent, goals, focus areas, saved mentors, certificates, concerns, and
  /// the purchases book (terms, seats, cohort places and every flow on a purchase).
  final MyMentoringController my;

  /// The member's sessions as a mentee, by period.
  final SessionsFeed feed;

  /// What the member bought that still runs (`scope=open`), without the 1:1 sessions asked for.
  late final Loader<List<ServicePurchase>> openPurchases;

  /// The 1:1 sessions the member asked for and that are not booked yet, in every state (`requests=only`).
  late final Loader<List<ServicePurchase>> sessionRequests;

  /// What the member bought that has closed (`scope=closed`), a page at a time, newest first.
  late final PagedLoader<ServicePurchase> pastPurchases;
  late final Loader<List<RecommendedMentor>> recommended;
  late final Loader<MatchingFacts> matching;

  bool _started = false;
  bool _disposed = false;

  /// The clock: the one given, else the mentoring screens' own.
  DateTime get now => _now?.call() ?? mentoringNow();

  /// What the sessions lists add to the two feeds: the open purchases and the 1:1 requests (a time a mentor set is a
  /// row of Upcoming), the closed purchases read so far (they say how a past call was paid), and the terms bought
  /// (their sessions read "Plan").
  SessionSources get sources {
    final seen = <String>{};
    return SessionSources(
      purchases: [
        for (final p in [...?openPurchases.data, ...?sessionRequests.data, ...pastPurchases.items])
          if (seen.add(p.id)) p,
      ],
      terms: my.book.terms.data ?? const [],
    );
  }

  /// The Requests badge: the times mentors set that wait on the member.
  int get requestsBadge => menteeRequestsBadge(sessionRequests.data ?? const []);

  /// Live pairings where the member is the mentee: their mentors.
  List<Pairing> get mentors => [
    for (final p in my.pairings.data ?? const <Pairing>[])
      if (!p.viewerIsMentor && p.status.live) p,
  ];

  /// Pairings where the member was the mentee that have ended.
  List<Pairing> get finishedMentors => [
    for (final p in my.pairings.data ?? const <Pairing>[])
      if (!p.viewerIsMentor && !p.status.live) p,
  ];

  /// Held 1:1 sessions the member has not reviewed, from the newest page of closed purchases (C8): they wait under
  /// Mentors › Action Needed, and Past Purchases leaves them out until reviewed.
  List<ServicePurchase> get toReview => [
    for (final p in pastPurchases.items.take(pastPurchases.limit))
      if (awaitsReview(p)) p,
  ];

  /// Past Purchases' rows: every closed purchase read, less those waiting for a review.
  List<ServicePurchase> get pastPurchaseRows {
    final waiting = {for (final p in toReview) p.id};
    return [
      for (final p in pastPurchases.items)
        if (!waiting.contains(p.id)) p,
    ];
  }

  /// A purchase the lists already hold, by id.
  ServicePurchase? purchaseById(String id) {
    for (final p in [...?openPurchases.data, ...?sessionRequests.data, ...pastPurchases.items]) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// The three lists a named purchase is placed by have each answered, with rows or with a refusal.
  bool get purchasesSettled {
    bool answered(bool loaded, bool loading, String? error) => loaded || (!loading && error != null);
    return answered(openPurchases.loaded, openPurchases.loading, openPurchases.error) &&
        answered(sessionRequests.loaded, sessionRequests.loading, sessionRequests.error) &&
        answered(pastPurchases.loaded, pastPurchases.loading, pastPurchases.error);
  }

  /// The tab that lists purchase [id], by the list that holds it, as the website places a `?purchase=` (contract
  /// §4.2): a 1:1 asked for under Requests; what the API keeps open, and a held 1:1 waiting for its review (C8), under
  /// Mentors; a closed purchase on the page read under Past. One no list holds, or one a failed list would have held,
  /// is looked for under Mentors, where the website stays.
  MenteeTab tabListing(String id) {
    bool holds(Iterable<ServicePurchase> rows) => rows.any((p) => p.id == id);
    if (holds(sessionRequests.data ?? const [])) return MenteeTab.requests;
    if (holds(openPurchases.data ?? const []) || holds(toReview)) return MenteeTab.mentors;
    if (holds(pastPurchaseRows)) return MenteeTab.past;
    return MenteeTab.mentors;
  }

  /// The first screenful of every tab but Goals (the screen opens on any tab, and Mentors' Action Needed reads the
  /// closed page for C8). Safe to call once. A list My Mentoring already read for its header or its tab row is not
  /// read again.
  Future<void> start() {
    if (_started) return Future.value();
    _started = true;
    return Future.wait([
      my.pairings.ensure(),
      my.sent.ensure(),
      my.quota.ensure(),
      my.book.terms.ensure(),
      my.book.seats.ensure(),
      my.book.enrolments.ensure(),
      openPurchases.ensure(),
      sessionRequests.ensure(),
      pastPurchases.ensure(),
      feed.ensureUpcoming(),
      recommended.ensure(),
      my.saved.ensure(),
      my.certificates.ensure(),
      my.concerns.ensure(),
    ]);
  }

  /// Reads what [tab] shows beyond the first screenful, the first time it is opened.
  Future<void> ensureTab(MenteeTab tab) => switch (tab) {
    MenteeTab.mentors || MenteeTab.requests => Future.value(),
    MenteeTab.upcoming => feed.ensureUpcoming(),
    MenteeTab.past => Future.wait([feed.ensurePast(), pastPurchases.ensure()]),
    MenteeTab.goals => Future.wait([
      my.goals.ensure(),
      my.intent.ensure(),
      my.focusOptions.ensure(),
      matching.ensure(),
    ]),
  };

  /// Reads [tab] again (pull to refresh).
  Future<void> refreshTab(MenteeTab tab) => switch (tab) {
    MenteeTab.mentors => Future.wait([
      my.pairings.load(),
      openPurchases.load(),
      my.book.terms.load(),
      my.book.seats.load(),
      my.book.enrolments.load(),
      pastPurchases.load(),
      recommended.load(),
      feed.refresh(),
    ]),
    // The sessions lists read their own feed; these are what they draw beside it, the closed purchases included (a
    // call whose purchase the mentor closed since reads its payment word from there).
    MenteeTab.upcoming => Future.wait([
      openPurchases.load(),
      sessionRequests.load(),
      my.book.terms.load(),
      pastPurchases.load(),
    ]),
    MenteeTab.past => Future.wait([
      openPurchases.load(),
      sessionRequests.load(),
      my.book.terms.load(),
      my.book.enrolments.load(),
      pastPurchases.load(),
    ]),
    MenteeTab.requests => Future.wait([sessionRequests.load(), my.sent.load(), my.quota.load()]),
    MenteeTab.goals => Future.wait([my.pairings.load(), my.goals.load(), my.intent.load(), matching.load()]),
  };

  /// After a flow on a purchase or a term: everything a purchase may have moved between.
  Future<void> afterPurchase() => Future.wait([
    openPurchases.load(),
    sessionRequests.load(),
    pastPurchases.load(),
    my.book.terms.load(),
    feed.refresh(),
  ]);

  /// After the member was on a pairing's page: its sessions, plan and goals may have changed.
  Future<void> afterPairing() => Future.wait([
    my.pairings.load(),
    my.book.terms.load(),
    feed.refresh(),
    if (my.goals.loaded || my.goals.loading) my.goals.load(),
  ]);

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    my.removeListener(_notify);
    feed.removeListener(_notify);
    if (_ownsMy) my.dispose();
    feed.dispose();
    super.dispose();
  }
}
