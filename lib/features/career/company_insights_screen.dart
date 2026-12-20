import 'package:flutter/material.dart';

import '../company_page/company_page_models.dart';
import '../company_page/company_page_screen.dart';
import '../jobs/job_links.dart';
import '../jobs/jobs_navigation.dart';
import '../jobs/jobs_repository.dart';
import 'career_models.dart';
import 'career_repository.dart';
import 'company_insights_controller.dart';

/// Opens a company's page (`/companies/<id>`) from a career screen: the job sheet's company line, a career screen's
/// company. [repository] reads the reviews and jobs; given only the [jobs] source of the screen that opened it, the
/// matching career source is made. The page finds its other sources itself (`company_page_entry.dart`).
Future<void> openCompanyInsights(
  BuildContext context, {
  required JobCompany company,
  JobLinks? links,
  JobsNavigation? navigation,
  CareerRepository? repository,
  JobsRepository? jobs,
  InsightsTab tab = InsightsTab.overview,
}) async {
  if (company.id.isEmpty) {
    // A company the API did not name: the website's list of companies.
    await (links ?? const SystemJobLinks()).openSite(context, '/companies');
    return;
  }
  await Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => CompanyInsightsScreen(
        repository: repository,
        jobs: jobs,
        company: company,
        links: links ?? const SystemJobLinks(),
        navigation: navigation ?? JobsNavigationScope.of(context),
        tab: tab,
      ),
    ),
  );
}

/// Opens a company's page knowing only its id (a notification, a link, a row that carries no company block).
Future<void> openCompanyInsightsById(
  BuildContext context, {
  required String companyId,
  JobLinks? links,
  JobsNavigation? navigation,
  CareerRepository? repository,
  JobsRepository? jobs,
  InsightsTab tab = InsightsTab.overview,
}) => openCompanyInsights(
  context,
  company: JobCompany(id: companyId, name: ''),
  links: links,
  navigation: navigation,
  repository: repository,
  jobs: jobs,
  tab: tab,
);

/// The company page as the career screens open it: [CompanyPageScreen] on the tab [tab] names (Salaries and
/// Interviews, gone from the website, open Overview).
class CompanyInsightsScreen extends StatelessWidget {
  const CompanyInsightsScreen({
    super.key,
    this.repository,
    required this.company,
    this.jobs,
    this.links = const SystemJobLinks(),
    this.navigation = JobsNavigation.none,
    this.tab = InsightsTab.overview,
    this.onBack,
    this.viewerCompanyId,
  });

  /// A company known only by its id: the page reads its name, logo and size from the API.
  CompanyInsightsScreen.forId({
    super.key,
    this.repository,
    required String companyId,
    this.jobs,
    this.links = const SystemJobLinks(),
    this.navigation = JobsNavigation.none,
    this.tab = InsightsTab.overview,
    this.onBack,
    this.viewerCompanyId,
  }) : company = JobCompany(id: companyId, name: '');

  /// Reviews and jobs; found above the page when null.
  final CareerRepository? repository;
  final JobsRepository? jobs;
  final JobCompany company;

  /// The company the viewer acts for; read from the session when null. Only the company's admins are not asked for
  /// a review (MART-13): its other members may write one, as on the website.
  final String? viewerCompanyId;
  final JobLinks links;

  /// Where a person, a job or the bell opens.
  final JobsNavigation navigation;
  final InsightsTab tab;

  /// The arrow at the top left; the route pops when null.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => CompanyPageScreen(
    companyId: company.id,
    tab: CompanyTab.fromInsights(tab),
    company: company,
    career: repository,
    jobs: jobs,
    jobLinks: links,
    jobsNavigation: navigation,
    viewerCompanyId: viewerCompanyId,
    onBack: onBack,
  );
}
