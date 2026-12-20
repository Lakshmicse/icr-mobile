import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../become_mentor/become_mentor_repository.dart';
import '../mentorship_my/loader.dart';
import '../mentorship_my/mentor_side/mentor_asks.dart' show MentorGlance, loadMentorGlance;
import '../mentorship_my/mentoring_clock.dart';
import '../mentorship_my/mentoring_models.dart';
import '../mentorship_my/my_mentoring_controller.dart';
import 'mentor_desk_models.dart';
import 'mentor_desk_repository.dart';

/// The Mentor Dashboard's tabs, in the order the strip draws them (owner, 7 Dec 2026, decision 11: the people the
/// mentor works with moved to My Mentor Engagements; "Hours" reads "Availability", the website's name).
enum DeskTab {
  overview('Overview'),
  offerings('Offerings'),
  availability('Availability'),
  earnings('Earnings'),
  reviews('Reviews'),
  settings('Settings');

  const DeskTab(this.label);
  final String label;

  /// The tab a key names; `hours` (the tab's name until 7 Dec 2026) is Availability.
  static DeskTab? fromKey(String? key) {
    if (key == null) return null;
    if (key == 'hours') return availability;
    for (final t in values) {
      if (t.name == key) return t;
    }
    return null;
  }
}

/// What the desk shows before any tab: still reading, no mentor profile, a
/// profile that is not live yet, or the desk itself.
enum DeskGate { loading, failed, noProfile, notLive, ready }

/// The Mentor Dashboard: how the mentor stands, their listing, offerings, availability, settings, earnings and
/// reviews. It also holds what My Mentor Engagements reads through it (the requests to be mentored, the sales, the
/// sold terms, the mentees) and the actions on them. A load fills one tab the first time it opens ([ensureTab]) and
/// again on pull-to-refresh. An action answers the API's refusal as a sentence, or null when it went through, and
/// reloads what it changed.
class MentorDeskController extends ChangeNotifier {
  /// [viewerId] is the signed-in member: a missed session both people missed waits on them only when someone else
  /// reported it (the Overview's Requests count, as the Requests badge counts it).
  MentorDeskController(this.repository, {this.nowFn, this.viewerId}) {
    mentoring = MyMentoringController(repository.mentoring)..addListener(_notify);
    dashboard = Loader(repository.dashboard, _notify);
    settings = Loader(repository.settings, _notify);
    roster = Loader(repository.roster, _notify);
    sold = Loader(repository.sold, _notify);
    soldAll = Loader(() => repository.sold(open: false), _notify);
    terms = Loader(repository.soldTerms, _notify);
    earnings = Loader(repository.earnings, _notify);
    feedback = Loader(() => repository.menteeFeedback(dashboard.data?.profile?.id ?? ''), _notify);
    serviceReviews = Loader(_loadServiceReviews, _notify);
    glance = Loader(() => loadMentorGlance(repository.api, viewerId: viewerId, now: nowFn?.call()), _notify);
    listedUntil = Loader(_readListedUntil, _notify);
  }

  final MentorDeskRepository repository;

  /// A seam for tests; the module's clock by default.
  final DateTime Function()? nowFn;

  /// The signed-in member's id.
  final String? viewerId;

  /// The member-side controller the desk borrows for what it shares with "My mentoring": the free
  /// requests, the pairings, what is next and the calendar.
  late final MyMentoringController mentoring;

  late final Loader<DeskDashboard> dashboard;
  late final Loader<DeskSettings> settings;
  late final Loader<List<Pairing>> roster;
  late final Loader<List<SoldRow>> sold;
  late final Loader<List<SoldRow>> soldAll;
  late final Loader<List<PlanTerm>> terms;
  late final Loader<Earnings> earnings;
  late final Loader<List<MenteeFeedback>> feedback;
  late final Loader<List<ServiceReviewRow>> serviceReviews;

  /// The Overview's way into My Mentor Engagements: what waits on the mentor there (its Requests badge) and their next
  /// session as the mentor (contract C16: never one where they are the mentee).
  late final Loader<MentorGlance> glance;

  /// Until when the listing runs (`GET /mentorship/mentors/me/readiness`, `approvalExpiresAt`); null when the API
  /// keeps no end for it.
  late final Loader<DateTime?> listedUntil;

  bool _started = false;
  bool _disposed = false;

  DateTime get now => (nowFn ?? mentoringNow)();

  /// Reads the dashboard (which says whether there is a profile at all), then what the Overview needs.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    await dashboard.load();
    if (gate == DeskGate.ready) await _overview();
  }

  /// What My Mentor Engagements reads through the Desk: the requests to be mentored, the sales and the sold terms (its
  /// sessions come from its own feed, and it shows nothing of the dashboard).
  Future<void> refreshCore() => Future.wait([mentoring.received.load(), sold.load(), terms.load()]);

  /// The Overview's reads beside the dashboard: the way into My Mentor Engagements and the listing's end.
  Future<void> _overview() => Future.wait([glance.load(), listedUntil.load()]);

  Future<void> refresh() async {
    await dashboard.load();
    if (gate == DeskGate.ready) await _overview();
  }

  Future<DateTime?> _readListedUntil() async =>
      (await BecomeMentorRepository(api: repository.api).readiness()).approvalExpiresAt;

  DeskGate get gate {
    if (!dashboard.loaded) return dashboard.error != null ? DeskGate.failed : DeskGate.loading;
    final d = dashboard.data!;
    if (!d.hasProfile) return DeskGate.noProfile;
    return d.usable ? DeskGate.ready : DeskGate.notLive;
  }

  DeskProfile? get profile => dashboard.data?.profile;

  Future<void> ensureTab(DeskTab tab) => switch (tab) {
    DeskTab.overview => Future.wait([glance.ensure(), listedUntil.ensure()]),
    DeskTab.offerings => Future.value(),
    DeskTab.availability || DeskTab.settings => settings.ensure(),
    DeskTab.earnings => Future.wait([earnings.ensure(), soldAll.ensure(), terms.ensure()]),
    DeskTab.reviews => Future.wait([feedback.ensure(), serviceReviews.ensure()]),
  };

  Future<void> refreshTab(DeskTab tab) => switch (tab) {
    DeskTab.overview => refresh(),
    DeskTab.offerings => dashboard.load(),
    DeskTab.availability || DeskTab.settings => settings.load(),
    DeskTab.earnings => Future.wait([earnings.load(), soldAll.load(), terms.load()]),
    DeskTab.reviews => Future.wait([feedback.load(), serviceReviews.load()]),
  };

  Future<List<ServiceReviewRow>> _loadServiceReviews() async {
    final services = await repository.serviceTitles();
    final lists = await Future.wait([for (final s in services) repository.serviceReviews(s.id, s.title)]);
    return [for (final l in lists) ...l]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  }

  // --- actions -------------------------------------------------------------------------------

  Future<String?> _act(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// Accepts a session request and sets the time.
  Future<String?> acceptSession(SoldRow r, DateTime at) => _act(() async {
    await repository.acceptSessionRequest(r.id, at);
    await Future.wait([sold.load(), mentoring.calendar.loaded ? mentoring.calendar.load() : Future.value()]);
  });

  Future<String?> declineSession(SoldRow r, String reason) => _act(() async {
    await repository.declineSessionRequest(r.id, reason);
    await sold.load();
  });

  Future<String?> withdrawHeld(SoldRow r) => _act(() async {
    await repository.withdrawHeldTime(r.id);
    await sold.load();
  });

  Future<String?> decideTerm(PlanTerm t, {required bool accept, String? reason}) => _act(() async {
    await repository.decidePlanRequest(t.id, accept: accept, reason: reason);
    await terms.load();
  });

  Future<String?> completeCall(SoldRow r) => _act(() async {
    await repository.completeCall(r.id);
    await Future.wait([sold.load(), earnings.loaded ? earnings.load() : Future.value()]);
  });

  Future<String?> cancelCall(SoldRow r, String reason) => _act(() async {
    await repository.cancelCall(r.id, reason);
    await sold.load();
  });

  Future<String?> setCallLink(SoldRow r, String? link) => _act(() async {
    await repository.setCallLink(r.id, link);
    await sold.load();
  });

  Future<String?> proposeMove(SoldRow r, DateTime at, {String? note}) => _act(() async {
    await repository.proposeMove(r.id, at, note: note);
    await sold.load();
  });

  Future<String?> answerMove(SoldRow r, {required bool accept, String? reason}) => _act(() async {
    await repository.answerMove(r.id, accept: accept, reason: reason);
    await sold.load();
  });

  Future<String?> respondIssue(SoldRow r, String note) => _act(() async {
    await repository.respondIssue(r.id, note);
    await sold.load();
  });

  /// Lists or hides the profile in the directory. Optimistic: the switch moves at once and goes back on a refusal.
  Future<String?> setVisibility(bool discoverable) async {
    final before = dashboard.data;
    final profile = before?.profile;
    if (before != null && profile != null) {
      dashboard.data = DeskDashboard(
        hasProfile: before.hasProfile,
        profile: DeskProfile(
          id: profile.id,
          status: profile.status,
          headline: profile.headline,
          discoverable: discoverable,
          reviewNote: profile.reviewNote,
          rating: profile.rating,
          ratingCount: profile.ratingCount,
          menteesHelped: profile.menteesHelped,
        ),
        completenessScore: before.completenessScore,
        missing: before.missing,
        capacityTotal: before.capacityTotal,
        capacityActive: before.capacityActive,
        capacityOpen: before.capacityOpen,
        requestsPending: before.requestsPending,
        answeredThisMonth: before.answeredThisMonth,
        acceptedThisMonth: before.acceptedThisMonth,
        acceptRatePct: before.acceptRatePct,
        menteesActive: before.menteesActive,
        menteesCompleted: before.menteesCompleted,
        isListed: before.isListed,
        recentActivity: before.recentActivity,
      );
      _notify();
    }
    try {
      await repository.setVisibility(discoverable);
      await Future.wait([dashboard.load(), settings.loaded ? settings.load() : Future.value()]);
      return null;
    } catch (e) {
      dashboard.data = before;
      _notify();
      return ApiError.from(e).message;
    }
  }

  Future<String?> saveSettings(Map<String, dynamic> changes) => _act(() async {
    await repository.saveSettings(changes);
    await Future.wait([settings.load(), dashboard.load()]);
  });

  Future<String?> saveHours(List<WeeklyBlock> blocks) => _act(() async {
    await repository.saveHours(blocks);
    await settings.load();
  });

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    mentoring.removeListener(_notify);
    mentoring.dispose();
    super.dispose();
  }
}
