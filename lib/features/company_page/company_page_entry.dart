import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/config.dart';
import '../career/api_career_repository.dart';
import '../career/career_factory.dart';
import '../career/career_repository.dart';
import '../career/demo_career_repository.dart';
import '../jobs/job_links.dart';
import '../jobs/job_models.dart' show JobCompany;
import '../jobs/jobs_navigation.dart';
import '../jobs/jobs_repository.dart';
import '../marketplace/marketplace_controller.dart';
import '../marketplace/marketplace_entry.dart';
import '../marketplace/marketplace_links.dart';
import '../marketplace/marketplace_models.dart';
import '../marketplace/marketplace_navigation.dart';
import '../marketplace/marketplace_repository.dart';
import 'company_page_models.dart';
import 'company_page_repository.dart';
import 'company_page_screen.dart';
import 'demo_company_page_repository.dart';

final _apiRepositories = Expando<ApiCompanyPageRepository>('company page');
DemoCompanyPageRepository? _demo;

/// Where the company page reads its own parts: one provided above (`Provider<CompanyPageRepository?>`), the sample
/// content in a demo build, the signed-in API client's, the sample content beside a sample career source (the job
/// board's designs), else nothing ([EmptyCompanyPageRepository]: the page draws what it was handed).
CompanyPageRepository companyPageRepositoryOf(BuildContext context, {CareerRepository? career}) {
  final provided = _maybe<CompanyPageRepository>(context);
  if (provided != null) return provided;
  if (AppConfig.demo) return _demo ??= DemoCompanyPageRepository();
  final api = _maybe<ApiClient>(context);
  if (api != null) return _apiRepositories[api] ??= ApiCompanyPageRepository(api: api);
  if (career != null && career is! ApiCareerRepository) return DemoCompanyPageRepository(career: career);
  return EmptyCompanyPageRepository();
}

/// The career source: the one given, the one beside [jobs], the API client's, the sample content in a demo build,
/// else none (the Jobs, People and Reviews tabs then say they have nothing).
CareerRepository? careerSourceOf(BuildContext context, {CareerRepository? career, JobsRepository? jobs}) {
  if (career != null) return career;
  if (jobs != null) return careerRepositoryFor(jobs);
  final api = _maybe<ApiClient>(context);
  if (api != null) return ApiCareerRepository(api: api);
  if (AppConfig.demo) return DemoCareerRepository();
  return null;
}

/// The Marketplace source: the Mart's own, one provided above, the sample content, the API client's; none where
/// nothing can read it.
MarketplaceRepository? marketplaceSourceOf(BuildContext context) {
  try {
    return marketplaceRepositoryOf(context);
  } on ProviderNotFoundException {
    return null;
  }
}

T? _maybe<T>(BuildContext context) {
  try {
    return Provider.of<T?>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  }
}

/// Opens a company's page (`/companies/<id>`): the employer hero for a company that hires, the seller hero for one
/// that sells, its six tabs. [company] or [supplier] draw the page at once, before it is read.
Future<void> openCompanyPage(
  BuildContext context, {
  required String companyId,
  CompanyTab tab = CompanyTab.overview,
  JobCompany? company,
  Supplier? supplier,
  CareerRepository? career,
  JobsRepository? jobs,
  CompanyPageRepository? repository,
  MarketplaceRepository? marketplace,
  MarketplaceController? market,
  JobLinks? jobLinks,
  JobsNavigation? jobsNavigation,
  MarketplaceLinks? links,
  MarketplaceNavigation? navigation,
  String? viewerCompanyId,
}) => Navigator.of(context).push<void>(
  MaterialPageRoute(
    builder: (_) => CompanyPageScreen(
      companyId: companyId,
      tab: tab,
      company: company,
      supplier: supplier,
      career: career,
      jobs: jobs,
      repository: repository,
      marketplace: marketplace,
      market: market,
      jobLinks: jobLinks,
      jobsNavigation: jobsNavigation ?? JobsNavigationScope.of(context),
      links: links ?? MarketplaceScope.maybeOf(context)?.links,
      navigation: navigation ?? MarketplaceScope.maybeOf(context)?.navigation,
      viewerCompanyId: viewerCompanyId,
    ),
  ),
);
