import '../../core/config.dart';
import 'company_page_models.dart';

/// A company's page on the website (`/companies/<id>[?tab=]`, `companyPath`). Overview is the page's own address, so it
/// carries no `?tab=`.
Uri companyPageUri(String companyId, {CompanyTab? tab}) {
  final path = '/companies/${Uri.encodeComponent(companyId)}';
  return AppConfig.sitePage(tab == null || tab == CompanyTab.overview ? path : '$path?tab=${tab.name}');
}
