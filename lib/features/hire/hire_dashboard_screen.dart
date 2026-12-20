import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/api/api_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart' show showMessage;
import '../career/career_widgets.dart';
import '../jobs/employer/hiring_repository.dart';
import '../jobs/employer/hiring_routes.dart';
import '../jobs/job_links.dart';
import '../jobs/jobs_navigation.dart';
import '../membership/membership_models.dart' show MembershipAudience;
import 'hire_dashboard_controller.dart';
import 'hire_models.dart';
import 'hire_repository.dart';
import 'hire_rules.dart';
import 'hire_words.dart';
import 'interviewer_dashboard.dart';
import 'my_interviews_screen.dart';
import 'widgets/dashboard_parts.dart';
import 'widgets/hire_kit.dart';
import 'widgets/hire_notices.dart';
import 'widgets/period_picker.dart';

/// The Hire workspace's dashboard (the website's `/dashboard/hire`, `HireDashboard.tsx`). The hiring team gets the
/// board: what is waiting, the four hiring figures, how far candidates got, the busiest jobs, quick actions and the
/// rounds they sit on next. A hiring manager gets the interviewer dashboard; any other role is told the page is not
/// theirs.
class HireDashboardScreen extends StatefulWidget {
  const HireDashboardScreen({
    super.key,
    required this.repository,
    required this.hiring,
    this.links = const SystemJobLinks(),
    this.navigation = JobsNavigation.none,
    this.onBack,
    this.clock,
    this.pickRange,
    this.switchTo,
  });

  final HireRepository repository;

  /// The employer source: the bell, the company's jobs and applicants, an interview's page.
  final HiringRepository hiring;
  final JobLinks links;
  final JobsNavigation navigation;

  /// The arrow at the top left; the route pops when null.
  final VoidCallback? onBack;
  final DateTime Function()? clock;

  /// Asks for a custom period on the interviewer dashboard; Flutter's date range picker when null.
  final RangePicker? pickRange;

  /// Switches the session to a company, the page staying (the website's `NoAccess` switch); My Companies when null.
  final Future<void> Function(String companyId)? switchTo;

  @override
  State<HireDashboardScreen> createState() => _HireDashboardScreenState();
}

class _HireDashboardScreenState extends State<HireDashboardScreen> {
  late final HireDashboardController _c = HireDashboardController(
    widget.repository,
    widget.hiring,
    clock: widget.clock,
  );
  bool _switching = false;

  @override
  void initState() {
    super.initState();
    _c.start();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  HiringRoutes get _routes => HiringRoutes(
    context: context,
    repository: widget.hiring,
    links: widget.links,
    navigation: widget.navigation,
    clock: widget.clock,
  );

  /// Everything read again; a part that could not be read again keeps what it showed, and a snackbar says why.
  Future<void> _refresh() async {
    final failed = await _c.refresh();
    if (failed != null && mounted) showMessage(context, failed);
  }

  /// A page opened from the dashboard, and every count read again on the way back, as the website's dashboard reads
  /// them whenever it shows again (applications reviewed, a job published, a scorecard sent, the company verified).
  Future<void> _thenRefresh(Future<void> page) async {
    await page;
    if (mounted) await _refresh();
  }

  Future<void> _openInterview(String id) => _thenRefresh(_routes.interview(id));

  Future<void> _myInterviews() => _thenRefresh(
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => MyInterviewsScreen(
          repository: widget.repository,
          hiring: widget.hiring,
          links: widget.links,
          navigation: widget.navigation,
          clock: widget.clock,
          switchTo: widget.switchTo,
        ),
      ),
    ),
  );

  Future<void> _jobs() => _thenRefresh(_routes.jobs());

  Future<void> _postJob() => _thenRefresh(_routes.postJob());

  /// From the refusal: the company switched where the page stays, which then opens as that company; with no switch of
  /// its own, My Companies, and the page read again on the way back.
  Future<void> _switchTo(HeldCompany company) async {
    final switchTo = widget.switchTo;
    if (switchTo == null) return _thenRefresh(widget.navigation.switchCompany(context, widget.links));
    setState(() => _switching = true);
    String? refused;
    try {
      await switchTo(company.companyId);
    } catch (e) {
      refused = ApiError.from(e).message;
    }
    if (!mounted) return;
    setState(() => _switching = false);
    if (refused != null) {
      showMessage(context, refused);
      return;
    }
    await _refresh();
  }

  void _site(String path) => widget.links.openSite(context, path);

  void _need(HireNeed n) {
    switch (n.kind) {
      case HireNeedKind.newApplications:
        _jobs();
      case HireNeedKind.interviewsToday:
        _myInterviews();
      case HireNeedKind.feedbackDue:
        // Feedback due lands on the scorecard, as the website's "#scorecard".
        _thenRefresh(_routes.interview(n.interviewId!, focusScorecard: true));
      case HireNeedKind.verifyCompany:
        _thenRefresh(widget.navigation.verifyCompany(context, widget.links));
    }
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => CareerScaffold(
        title: hireDashboardTitle,
        onBack: widget.onBack,
        unread: _c.unread,
        onBell: () => widget.navigation.openNotifications(context, widget.links),
        actions: [
          if (_c.view == HireDashboardView.board)
            IconButton(
              key: const ValueKey('post-job'),
              tooltip: postJob,
              onPressed: _postJob,
              icon: const Icon(LucideIcons.circlePlus, size: 22, color: AppColors.primary),
            ),
        ],
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: ListView(
            key: const ValueKey('workspace-dashboard-hire'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 32),
            children: _children(),
          ),
        ),
      ),
    );
  }

  List<Widget> _children() {
    switch (_c.view) {
      case HireDashboardView.loading:
        return const [CareerLoading()];
      case HireDashboardView.error:
        return [
          CareerNotice(
            key: const ValueKey('hire-error'),
            icon: LucideIcons.cloudOff,
            title: loadDashboardFailed,
            body: _c.error ?? '',
            action: tryAgain,
            onAction: _refresh,
          ),
        ];
      case HireDashboardView.noAccess:
        return [
          NoAccessNotice(
            key: const ValueKey('hire-no-access'),
            elsewhere: _c.viewer?.elsewhere(interviewPageRoles) ?? const [],
            busy: _switching,
            onSwitch: _switchTo,
          ),
        ];
      case HireDashboardView.interviewer:
        return [
          InterviewerDashboard(
            controller: _c,
            onOpenInterview: _openInterview,
            onMyInterviews: _myInterviews,
            onMessages: () => _site('/messaging'),
            onJob: (id) => _site('/jobs/${Uri.encodeComponent(id)}'),
            onLink: (uri) => widget.links.openUri(context, uri),
            pickRange: widget.pickRange,
          ),
        ];
      case HireDashboardView.board:
        return _board();
    }
  }

  List<Widget> _board() {
    final v = _c.viewer!;
    final report = _c.report;
    final lock = report?.lock;
    final company = v.companyName;
    return [
      if (company != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
          child: Text(hireSubtitle(company), key: const ValueKey('hire-subtitle'), style: HireText.body),
        ),
      NeedsSection(needs: _c.needs, loading: _c.needsLoading, onAction: _need),
      FigureGrid(
        figures: [
          HireFigure(id: 'open-jobs', label: figureOpenJobs, value: _c.openJobs, onTap: _jobs),
          HireFigure(
            id: 'applications',
            label: figureApplications,
            value: report?.applications,
            note: lastDays,
            onTap: _jobs,
          ),
          HireFigure(id: 'in-interview', label: figureInInterview, value: _c.inInterview, onTap: _myInterviews),
          HireFigure(
            id: 'hires',
            label: figureHires,
            value: report?.hires,
            note: lastDays,
            onTap: () => _site('/manage/reports'),
          ),
        ],
      ),
      FunnelBars(
        steps: report?.funnel ?? const [],
        loading: _c.reportLoading,
        lock: lock == null
            ? null
            : PlanLockStrip(
                title: funnelTitle,
                message: lock.message,
                action: seePlans(MembershipAudience.fromSlug(lock.pricingSlug)?.label),
                onAction: () => _site('/pricing/${lock.pricingSlug}'),
              ),
      ),
      TopJobsList(
        jobs: report?.topJobs ?? const [],
        loading: _c.reportLoading,
        onAll: _jobs,
        onJob: (j) => _thenRefresh(_routes.applicants(j.jobId, title: j.title)),
      ),
      QuickActionRows(
        actions: [
          QuickAction(id: 'post-job', label: postJob, icon: LucideIcons.filePlus, onTap: _postJob),
          QuickAction(
            id: 'source',
            label: sourceCandidates,
            icon: LucideIcons.userRoundSearch,
            onTap: () => _site('/talent'),
          ),
          QuickAction(id: 'interviews', label: quickInterviews, icon: LucideIcons.calendarDays, onTap: _myInterviews),
          QuickAction(
            id: 'reports',
            label: hiringReports,
            icon: LucideIcons.chartColumn,
            onTap: () => _site('/manage/reports'),
          ),
        ],
      ),
      UpcomingList(
        interviews: _c.upcoming,
        loading: _c.interviewsLoading,
        onOpen: (iv) => _openInterview(iv.id),
        onAll: _myInterviews,
      ),
    ];
  }
}
