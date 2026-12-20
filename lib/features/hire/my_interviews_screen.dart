import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/api/api_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart' show showMessage;
import '../career/career_widgets.dart';
import '../jobs/employer/hiring_repository.dart';
import '../jobs/employer/hiring_routes.dart';
import '../jobs/employer/resume_viewer.dart';
import '../jobs/job_links.dart';
import '../jobs/jobs_navigation.dart';
import 'hire_models.dart';
import 'hire_repository.dart';
import 'hire_words.dart';
import 'my_interviews_controller.dart';
import 'widgets/hire_kit.dart';
import 'widgets/hire_notices.dart';
import 'widgets/panel_interview_row.dart';

/// "My Interviews" (the website's `/manage/interviews`): every interview panel the person sits on, for each round
/// who, for which job, when and where, and the way to the interview's page and its scorecard. Open to the roles a
/// panel is drawn from (hiring manager, recruiter, office and company admins, Super Admin).
class MyInterviewsScreen extends StatefulWidget {
  const MyInterviewsScreen({
    super.key,
    required this.repository,
    required this.hiring,
    this.links = const SystemJobLinks(),
    this.navigation = JobsNavigation.none,
    this.onBack,
    this.clock,
    this.switchTo,
  });

  final HireRepository repository;

  /// The employer source: the bell, a résumé's bytes, an interview's page.
  final HiringRepository hiring;
  final JobLinks links;
  final JobsNavigation navigation;

  /// The arrow at the top left; the route pops when null.
  final VoidCallback? onBack;
  final DateTime Function()? clock;

  /// Switches the session to a company, the page staying (the website's `NoAccess` switch); My Companies when null.
  final Future<void> Function(String companyId)? switchTo;

  @override
  State<MyInterviewsScreen> createState() => _MyInterviewsScreenState();
}

class _MyInterviewsScreenState extends State<MyInterviewsScreen> {
  late final PanelInterviewsController _c = PanelInterviewsController(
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

  /// Says why when the rows on screen could not be read again (they stay).
  void _sayFailure(String? failed) {
    if (failed != null && mounted) showMessage(context, failed);
  }

  Future<void> _refresh() async => _sayFailure(await _c.refresh());

  /// [scorecard]: Give Feedback, which lands on the scorecard.
  Future<void> _openInterview(String id, {bool scorecard = false}) async {
    await _routes.interview(id, focusScorecard: scorecard);
    if (mounted) _sayFailure(await _c.reload());
  }

  /// My Companies, and the list read again on the way back (the person may act for another company now).
  Future<void> _myCompanies() async {
    await widget.navigation.switchCompany(context, widget.links);
    if (mounted) await _refresh();
  }

  /// From the refusal: the company switched where the page stays, which then opens as that company; with no switch of
  /// its own, My Companies.
  Future<void> _switchTo(HeldCompany company) async {
    final switchTo = widget.switchTo;
    if (switchTo == null) return _myCompanies();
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

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) => CareerScaffold(
        title: myInterviewsTitle,
        onBack: widget.onBack,
        unread: _c.unread,
        onBell: () => widget.navigation.openNotifications(context, widget.links),
        body: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: ListView(
            key: const ValueKey('my-interviews'),
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 32),
            children: _children(),
          ),
        ),
      ),
    );
  }

  Widget get _intro => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 10),
    child: Text(myInterviewsIntro, key: const ValueKey('my-interviews-intro'), style: HireText.body),
  );

  List<Widget> _children() {
    switch (_c.view) {
      case PanelsView.loading:
        return [_intro, const CareerLoading()];
      case PanelsView.noAccess:
        return [
          NoAccessNotice(
            key: const ValueKey('interviews-no-access'),
            elsewhere: _c.viewer?.elsewhere(interviewPageRoles) ?? const [],
            busy: _switching,
            onSwitch: _switchTo,
            onBack: widget.onBack ?? () => Navigator.of(context).maybePop(),
          ),
        ];
      case PanelsView.error:
        return [
          CareerNotice(
            key: const ValueKey('interviews-error'),
            icon: LucideIcons.cloudOff,
            title: loadInterviewsFailed,
            body: _c.error ?? '',
            action: tryAgain,
            onAction: _refresh,
          ),
        ];
      case PanelsView.noCompany:
        return [
          _intro,
          NoCompanyNotice(
            key: const ValueKey('interviews-no-company'),
            lead: interviewsNoCompanyLead,
            holdsCompanies: _c.viewer?.companies.isNotEmpty ?? false,
            onSwitch: _myCompanies,
            onCreate: () => widget.navigation.createCompany(context, widget.links),
            onSupport: () => widget.links.openSite(context, '/support'),
          ),
        ];
      case PanelsView.empty:
        return [
          _intro,
          const CareerNotice(
            key: ValueKey('interviews-empty'),
            icon: LucideIcons.calendarX,
            title: noInterviewsTitle,
            body: noInterviewsBody,
          ),
        ];
      case PanelsView.list:
        final now = _c.now;
        return [
          _intro,
          const HireRule(),
          for (final iv in _c.interviews) ...[
            PanelInterviewRow(
              interview: iv,
              now: now,
              onOpen: () => _openInterview(iv.id),
              onGiveFeedback: () => _openInterview(iv.id, scorecard: true),
              onLink: (uri) => widget.links.openUri(context, uri),
              onResume: (url) => openApplicantResume(context, repository: widget.hiring, url: url, links: widget.links),
            ),
            const HireRule(),
          ],
        ];
    }
  }
}
