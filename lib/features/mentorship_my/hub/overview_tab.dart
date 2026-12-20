import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../mentor_desk/desk_forms.dart' show CallLinkForm;
import '../../mentor_desk/desk_people_tabs.dart' show DeskReviewsTab;
import '../../mentor_desk/mentor_desk_models.dart';
import '../../mentor_desk/offerings/group_form.dart' show openGroupComposer;
import '../../mentor_desk/offerings/offerings_controller.dart';
import '../../mentor_desk/offerings/offerings_repository.dart';
import '../../messaging/messaging_launcher.dart';
import '../mentee_side/mentee_purchases.dart' show matchingCriteria;
import '../mentoring_links.dart';
import '../pairing_controller.dart';
import '../pairing_forms.dart' show MeetingLinkForm;
import '../widgets/forms.dart' show showFormSheet;
import '../widgets/kit.dart';
import 'overview_cards.dart';
import 'overview_controller.dart';
import 'overview_mentee_cards.dart';
import 'overview_model.dart';

/// My Mentoring's first tab, Overview (owner, 10 Dec 2026): the website's `MentoringOverview` for the sides the member
/// holds, in its order, in one column, its right-hand cards after the main ones.
///
/// A mentor with a profile, or a mentee with a mentor: the four figures; "Needs You" from both sides in one list; Up
/// Next from both diaries; the mentor's mentees; the mentee's mentors and goals; then the mentor's listing and
/// reputation (the reviews open from it), the mentee's plans or recommended mentors and matching profile, the mentor's
/// group sessions (a mentor who is not a mentee) and the featured placement. A mentee without either: their own rail
/// (matching, plans, recommended, saved). Someone with no mentor and no mentees: "Needs You" and the guide to a first
/// mentor. Each link opens another tab through [onOpenTab], or the page the website opens.
///
/// It scrolls itself (a pull-to-refresh list), so it is mounted in a bounded area; it opens pages through
/// [MentorshipLinks.of]. It reads through [controller], My Mentoring's, kept for the page's life, so coming back to the
/// tab draws it at once and reads again only once a minute has passed (OV-3); without one it makes its own on the
/// [ApiClient] provided above it.
class MentoringOverviewTab extends StatefulWidget {
  const MentoringOverviewTab({
    super.key,
    required this.actsAsMentor,
    required this.actsAsMentee,
    required this.onOpenTab,
    this.controller,
  });

  final bool actsAsMentor;
  final bool actsAsMentee;

  /// The page's controller, the same for the tab's life; its owner disposes it.
  final OverviewController? controller;

  /// Opens another tab of the page: the website's tab key ('work', 'purchases', 'services', 'cohorts', 'calendar',
  /// 'saved', 'sales', 'settings', 'reports'), and optionally a sub-tab ('mentees', 'mentors', 'upcoming', 'past',
  /// 'requests', 'goals'), a settings section, or a record to ring.
  final void Function(String tab, {String? sub, String? section, String? focus}) onOpenTab;

  @override
  State<MentoringOverviewTab> createState() => _MentoringOverviewTabState();
}

class _MentoringOverviewTabState extends State<MentoringOverviewTab> {
  late final OverviewController _c;

  /// The controller was made here (no page gave one), so it is read and disposed here.
  late final bool _owned;

  @override
  void initState() {
    super.initState();
    final given = widget.controller;
    _owned = given == null;
    if (given != null) {
      _c = given;
      // The page's controller reads through the page's own, which the page listens to: after this frame, so no read
      // tells the page while it is being built.
      _afterFrame(() {
        _c.setSides(mentor: widget.actsAsMentor, mentee: widget.actsAsMentee);
        _c.revisit();
      });
      return;
    }
    _c = OverviewController(
      api: context.read<ApiClient>(),
      mentor: widget.actsAsMentor,
      mentee: widget.actsAsMentee,
      viewerId: MessagingLauncher.viewerIdOf(context),
    );
    _c.start();
  }

  void _afterFrame(VoidCallback then) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted) then();
  });

  @override
  void didUpdateWidget(MentoringOverviewTab old) {
    super.didUpdateWidget(old);
    if (old.actsAsMentor == widget.actsAsMentor && old.actsAsMentee == widget.actsAsMentee) return;
    void sides() => _c.setSides(mentor: widget.actsAsMentor, mentee: widget.actsAsMentee);
    if (_owned) {
      sides();
    } else {
      _afterFrame(sides);
    }
  }

  @override
  void dispose() {
    if (_owned) _c.dispose();
    super.dispose();
  }

  MentorshipLinks get _links => MentorshipLinks.of(context);

  void _go(OverviewTarget target) {
    switch (target) {
      case TabTarget(:final tab, :final sub, :final section, :final focus):
        widget.onOpenTab(tab, sub: sub, section: section, focus: focus);
      // The mentor directory is the links' own way in (Find Mentors, a workspace's tab where it has one), as every
      // other Find a Mentor in the app opens it (OV-7).
      case SiteTarget(:final path) when path == '/mentorship/mentors':
        _links.directory(context);
      case SiteTarget(:final path):
        _links.openSite(context, path);
    }
  }

  void _openMentor(String mentorProfileId) => _links.mentor(context, mentorProfileId);

  void _message(String mentorshipId) => _links.messagePairing(context, _c.repository, mentorshipId);

  /// "Add Meeting Link" (or its pencil) on the mentor's own row: a pairing session's form, or a paid call's from the
  /// sale it belongs to; a call whose sale is not to hand opens in My Mentor Engagements.
  Future<void> _link(UpNextEntry e) async {
    final session = e.session;
    final mentorshipId = e.mentorshipId;
    if (session != null && mentorshipId != null) {
      final pairing = PairingController(_c.repository, mentorshipId);
      final saved = await showFormSheet(context, (_) => MeetingLinkForm(controller: pairing, session: session));
      pairing.dispose();
      if (saved) await _c.reloadDiary();
      return;
    }
    final desk = _c.desk;
    final row = desk?.sold.data?.where((s) => s.id == e.purchaseId).firstOrNull;
    if (desk == null || row == null) {
      _go(TabTarget('work', focus: e.purchaseId));
      return;
    }
    final saved = await showFormSheet(context, (_) => CallLinkForm(controller: desk, row: row));
    if (saved) await _c.reloadDiary();
  }

  /// "Create a Group Session": the composer the Offerings tab opens, then the hosted list again.
  Future<void> _createGroup() async {
    final offerings = OfferingsController(OfferingsRepository(api: _c.api));
    await offerings.storefront.load();
    if (!mounted) {
      offerings.dispose();
      return;
    }
    final saved = await openGroupComposer(context, controller: offerings);
    offerings.dispose();
    if (saved) await _c.reloadHosted();
  }

  /// "See My Reviews": the Mentor Dashboard's Reviews (From My Mentees, On My Offerings) on a page of its own.
  void _openReviews() {
    final desk = _c.desk;
    if (desk == null) return;
    final links = _links;
    _c.ensureReviews();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (route) => MentoringPage(
          title: 'My Reviews',
          onBack: () => Navigator.of(route).pop(),
          onBell: () => links.notifications(route),
          body: ListenableBuilder(
            listenable: desk,
            builder: (_, _) => DeskReviewsTab(controller: desk),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final ready = !_c.loading && _c.error == null;
        return LoadedList(
          loading: _c.loading,
          error: _c.error,
          errorTitle: 'Unable to Load My Mentoring',
          onRefresh: _c.refresh,
          children: ready ? _cards(context) : const [],
        );
      },
    );
  }

  List<Widget> _cards(BuildContext context) {
    final c = _c;
    final mentor = c.mentor;
    final mentee = c.mentee;
    final now = c.now;
    final desk = c.desk;
    final dashboard = c.dashboard;
    final profile = c.profile;
    final hasMentors = c.hasMentors;
    final upNext = c.upNext;
    final mentorNeeds = c.mentorNeedsList;
    final menteeNeeds = c.menteeNeedsList;
    final criteria = matchingCriteria(c.my.intent.data, c.facts.data);

    final needs = OverviewNeedsCard(
      items: c.needs,
      waiting: menteeNeeds.waiting,
      clear: [...mentorNeeds.clear, ...menteeNeeds.clear],
      dual: c.dual,
      keepWhenClear: mentor,
      loading: mentor && mentorNeeds.loading,
      go: _go,
    );

    // Nothing yet on either side: the guide to a first mentor is the better page.
    if (!mentor && !hasMentors) {
      return [
        needs,
        OverviewFirstVisit(
          criteria: criteria,
          pendingOutgoing: c.pendingOutgoing,
          quota: c.my.quota.data,
          recommended: c.recommended.data ?? const [],
          saved: c.my.saved.data ?? const [],
          showMatching: c.matchingKnown,
          go: _go,
          onMentor: _openMentor,
        ),
      ];
    }

    final terms = c.terms.data ?? const [];
    final quote = c.featured.data;
    return [
      if (c.dashboardError != null) _DashboardNote(onRetry: c.retryDashboard),
      if (c.mentorSide || hasMentors) OverviewFigures(kpis: c.kpis),
      needs,
      OverviewUpNextCard(
        rows: upNext,
        loading: c.upNextLoading,
        dual: c.dual,
        menteeOnly: !mentor,
        go: _go,
        onLink: _link,
        now: now,
      ),
      if (mentor && desk != null)
        OverviewRosterCard(
          active: dashboard?.menteesActive ?? 0,
          roster: desk.roster.data ?? const [],
          loading: desk.roster.data == null && desk.roster.error == null,
          upNext: upNext,
          terms: desk.terms.data ?? const [],
          go: _go,
        ),
      if (hasMentors) ...[
        OverviewMyMentorsCard(
          pairings: c.pairings,
          terms: terms,
          upNext: upNext,
          go: _go,
          onMentor: _openMentor,
          onMessage: _message,
        ),
        OverviewGoalsCard(
          goals: c.menteeGoals,
          go: _go,
          addTarget: SiteTarget('/mentorship/my/${c.pairings.first.id}'),
        ),
      ],
      if (mentor) ...[
        if (c.mentorSide && desk != null && dashboard != null) ...[
          OverviewListingCard(
            controller: desk,
            dashboard: dashboard,
            links: _links,
            go: _go,
            listedUntil: desk.listedUntil.data,
          ),
          OverviewReputationCard(dashboard: dashboard, links: _links, onReviews: _openReviews),
        ],
        // Someone on both sides: their plans (or mentors to start from) and their matching profile.
        if (mentee)
          hasMentors
              ? OverviewPlansCard(terms: terms, go: _go)
              : OverviewRecommendedCard(mentors: c.recommendedRows, go: _go, onMentor: _openMentor),
        // The matching card once the reads behind it have answered, so a complete member never sees it come and go.
        if (mentee && c.matchingKnown) OverviewMatchingCard(criteria: criteria, go: _go),
        if (!mentee)
          OverviewGroupSessionsCard(
            sessions: c.hosted.data ?? const [],
            loading: c.hosted.data == null && c.hosted.error == null,
            now: now,
            go: _go,
            onCreate: _createGroup,
          ),
        if (profile?.status == DeskStatus.approved && quote != null)
          OverviewFeaturedCard(quote: quote, onGet: () => _links.openPayment(context, '/mentorship/my')),
      ] else ...[
        if (c.matchingKnown) OverviewMatchingCard(criteria: criteria, go: _go),
        OverviewPlansCard(terms: terms, go: _go),
        OverviewRecommendedCard(mentors: c.recommendedRows, go: _go, onMentor: _openMentor),
        OverviewSavedCard(saved: c.my.saved.data ?? const [], go: _go, onMentor: _openMentor),
      ],
    ];
  }
}

/// One line where the figures, the listing and the reputation would be, when the mentor's dashboard could not be read,
/// with Try Again: the rest of the Overview stands (OV-5).
class _DashboardNote extends StatelessWidget {
  const _DashboardNote({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('overview-dashboard-note'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 6),
          child: Row(
            children: [
              const Icon(LucideIcons.cloudOff, size: 16, color: AppColors.outline),
              const SizedBox(width: 8),
              Expanded(child: Text('Unable to load your figures and listing.', style: MentoringText.body)),
              Semantics(
                button: true,
                child: InkWell(
                  key: const ValueKey('overview-dashboard-retry'),
                  onTap: onRetry,
                  borderRadius: BorderRadius.circular(6),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
                    child: Text('Try Again', style: MentoringText.buttonQuiet),
                  ),
                ),
              ),
            ],
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      ],
    );
  }
}
