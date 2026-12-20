import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../career/career_models.dart' show Job;
import '../../career/company_insights_controller.dart';
import '../../jobs/job_detail_sheet.dart';
import '../../jobs/job_links.dart';
import '../../jobs/jobs_navigation.dart';
import '../../jobs/widgets/job_row.dart';
import 'page_parts.dart';

/// The company's open jobs, paged, each with its bookmark; a tap opens the job.
class CompanyJobsTab extends StatelessWidget {
  const CompanyJobsTab({
    super.key,
    required this.insights,
    required this.links,
    required this.navigation,
    required this.onSave,
  });

  /// None on a page opened with no career source: nothing to list.
  final CompanyInsightsController? insights;
  final JobLinks links;
  final JobsNavigation navigation;
  final void Function(Job job) onSave;

  static const _empty = PageNotice(
    key: ValueKey('jobs-empty'),
    icon: LucideIcons.briefcaseBusiness,
    title: 'No Open Roles Right Now',
    body: 'Check back soon — new roles appear here.',
  );

  @override
  Widget build(BuildContext context) {
    final i = insights;
    if (i == null) return _empty;
    return PagedRows<Job>(
      list: i.jobs,
      onRetry: () => i.retry(InsightsTab.jobs),
      onMore: () => i.loadMore(InsightsTab.jobs),
      empty: _empty,
      builder: (job) => JobRow(
        key: ValueKey('job-${job.id}'),
        job: job,
        onSave: () => onSave(job),
        onTap: () => showJobDetail(
          context,
          job,
          repository: i.repository.jobs,
          links: links,
          navigation: navigation,
          onChanged: i.jobChanged,
          onApplied: i.jobChanged,
        ),
      ),
    );
  }
}
