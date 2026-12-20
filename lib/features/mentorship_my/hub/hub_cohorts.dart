import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/theme/app_colors.dart';
import '../cohorts/cohort_models.dart' show cohortManagePath, newCohortPath;
import '../mentoring_clock.dart';
import '../mentoring_links.dart';
import '../mentoring_models.dart';
import '../widgets/kit.dart';

/// How many cohorts a mentor may have in flight at once (the website's `MENTOR_MAX_ACTIVE_PROGRAMS`).
const mentorMaxLiveCohorts = 3;

/// A cohort the member runs (`GET /mentorship/programmes/organising`, the website's `MentorshipProgramCardDto`): its
/// name, state, and how many applied and were paired.
class OrganisedCohort {
  const OrganisedCohort({
    required this.id,
    required this.slug,
    required this.name,
    required this.status,
    this.enrolled = 0,
    this.paired = 0,
    this.applicationsCloseAt,
  });

  final String id;
  final String slug;
  final String name;

  /// DRAFT, OPEN, RUNNING, COMPLETED or CANCELLED.
  final String status;
  final int enrolled;
  final int paired;

  /// The day applications close, if set (the API refuses an application after it).
  final DateTime? applicationsCloseAt;

  /// Taking applications: open and not past its closing day, the rule the cohort's own page reads (`Programme.open`).
  bool get takingApplications =>
      status == 'OPEN' && (applicationsCloseAt == null || applicationsCloseAt!.isAfter(mentoringNow()));

  /// Still in flight: a draft, open or running (the website's count against [mentorMaxLiveCohorts]).
  bool get live => status == 'DRAFT' || status == 'OPEN' || status == 'RUNNING';

  /// The app's words for a cohort's state (RL-6, 10 Dec 2026): "Applications Open", or "Applications Closed" once its
  /// closing day has passed, as the cohort's own page says (`Programme.statusLabel`), never a bare "Open" beside the
  /// "Open" button of a place on another cohort.
  String get statusLabel => switch (status) {
    'OPEN' => takingApplications ? 'Applications Open' : 'Applications Closed',
    'RUNNING' => 'In Progress',
    'COMPLETED' => 'Completed',
    'CANCELLED' => 'Cancelled',
    _ => 'Draft',
  };

  PillTone get tone => switch (status) {
    'OPEN' => takingApplications ? PillTone.mint : PillTone.grey,
    'RUNNING' => PillTone.blue,
    'CANCELLED' => PillTone.amber,
    _ => PillTone.grey,
  };

  static OrganisedCohort fromJson(Map<String, dynamic> j) => OrganisedCohort(
    id: j['id'] as String? ?? '',
    slug: j['slug'] as String? ?? j['id'] as String? ?? '',
    name: j['name'] as String? ?? '',
    status: j['status'] as String? ?? 'DRAFT',
    enrolled: (j['enrolmentCount'] as num?)?.toInt() ?? 0,
    paired: (j['mentorshipCount'] as num?)?.toInt() ?? 0,
    applicationsCloseAt: parseDate(j['applicationsCloseAt']),
  );
}

/// The cohorts the member runs, newest first as the API lists them.
Future<List<OrganisedCohort>> readOrganisedCohorts(ApiClient api) async {
  try {
    final res = await api.dio.get<dynamic>('/mentorship/programmes/organising');
    final data = res.data;
    final rows = data is List ? data : (data is Map && data['data'] is List ? data['data'] as List : const []);
    return [for (final r in rows.whereType<Map<String, dynamic>>()) OrganisedCohort.fromJson(r)];
  } catch (e) {
    throw ApiError.from(e);
  }
}

/// The Cohorts tab (the website's `MyCohortsPanel`): Cohorts I Run, with "Open a Cohort" while fewer than three are in
/// flight and Manage on each; then Cohorts I Am On, the places the member holds on cohorts they do not run. Open a
/// Cohort and Manage open the app's organiser screens (`cohorts/`, the website's `/mentorship/mentor/programmes/new`
/// and `/<slug>`, through the links), and the tab reads its list again once the member is back (LB-6).
class CohortsBody extends StatelessWidget {
  const CohortsBody({
    super.key,
    required this.organising,
    required this.places,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.links,
  });

  final List<OrganisedCohort> organising;
  final List<ProgrammeEnrolment> places;
  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final MentorshipLinks links;

  /// One of the organiser's screens, then the list read again once the member is back: a cohort opened, published or
  /// edited there shows here as it now is.
  Future<void> _openThenRead(BuildContext context, String path) async {
    await links.openSite(context, path);
    if (context.mounted) await onRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final live = organising.where((c) => c.live).length;
    final runIds = {for (final c in organising) c.id};
    final onCohorts = [
      for (final e in places)
        if (!runIds.contains(e.programId)) e,
    ];
    return LoadedList(
      loading: loading,
      error: error,
      errorTitle: 'Unable to Load My Cohorts',
      onRefresh: onRefresh,
      children: loading || error != null
          ? const []
          : [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Cohorts I Run', style: MentoringText.section),
                        const SizedBox(height: 2),
                        Text(
                          'An intake with a start and an end. You review the applications and pair everyone up. '
                          '$live of $mentorMaxLiveCohorts in flight.',
                          key: const ValueKey('cohorts-caption'),
                          style: MentoringText.meta,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  QuietButton(
                    key: const ValueKey('cohorts-open'),
                    label: 'Open a Cohort',
                    icon: LucideIcons.plus,
                    onPressed: live >= mentorMaxLiveCohorts ? null : () => _openThenRead(context, newCohortPath),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              if (organising.isEmpty)
                const EmptyNote(
                  icon: LucideIcons.graduationCap,
                  title: 'No Cohorts Yet',
                  body:
                      'A cohort suits a group with the same starting point, such as a graduate intake or a new '
                      'manager\'s first year. One-to-one requests keep arriving either way.',
                  compact: true,
                )
              else
                for (final c in organising)
                  _CohortRow(
                    key: ValueKey('cohort-${c.id}'),
                    title: c.name,
                    line: '${c.enrolled} enrolled · ${c.paired} paired',
                    pill: StatusPill(c.statusLabel, tone: c.tone),
                    action: 'Manage',
                    onTap: () => _openThenRead(context, cohortManagePath(c.slug)),
                  ),
              if (onCohorts.isNotEmpty) ...[
                const SectionTitle(title: 'Cohorts I Am On'),
                for (final e in onCohorts)
                  _CohortRow(
                    key: ValueKey('cohort-place-${e.id}'),
                    title: e.programme?.name ?? 'Cohort',
                    line: '${e.role.label} · ${e.statusLabel}',
                    action: 'Open',
                    onTap: () => links.openSite(context, '/mentorship/programmes/${e.programme?.slug ?? e.programId}'),
                  ),
              ],
            ],
    );
  }
}

/// One cohort: its name over a line, its state, and the button that opens it; a hairline under it.
class _CohortRow extends StatelessWidget {
  const _CohortRow({
    super.key,
    required this.title,
    required this.line,
    this.pill,
    required this.action,
    required this.onTap,
  });

  final String title;
  final String line;
  final Widget? pill;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.outlineVariant)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: MentoringText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                Text(line, style: MentoringText.meta),
              ],
            ),
          ),
          if (pill != null) ...[const SizedBox(width: 8), pill!],
          const SizedBox(width: 4),
          QuietButton(label: action, onPressed: onTap),
        ],
      ),
    );
  }
}
