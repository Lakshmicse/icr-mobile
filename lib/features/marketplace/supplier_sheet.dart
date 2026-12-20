import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_error.dart';
import '../company_page/company_page_entry.dart';
import '../company_page/company_page_models.dart';
import '../company_page/company_page_repository.dart';
import 'marketplace_controller.dart';
import 'marketplace_entry.dart';
import 'marketplace_links.dart';
import 'marketplace_models.dart';
import 'marketplace_navigation.dart';
import 'marketplace_repository.dart';
import 'supplier_controller.dart';

/// Opens a seller's company page from the Marketplace (`/companies/<id>`, the page every door to a company lands on):
/// the seller hero, its six tabs and "Request for Quote (RFQ)" pinned at the foot. The list behind follows what the
/// member does there (a bookmark, the rating the API reads back); the hand-overs are the screen's [MarketplaceScope].
///
/// Needs the Marketplace's [MarketplaceController] above [context]; from anywhere else in the app use
/// [showSupplierSheetById] or [showSupplierSheetForCompany].
Future<void> showSupplierSheet(BuildContext context, Supplier supplier, {SupplierTab tab = SupplierTab.overview}) =>
    _presentSupplier(
      context,
      context.read<MarketplaceController>(),
      supplier,
      tab: tab,
      navigation: MarketplaceScope.navigationOf(context),
      links: MarketplaceScope.linksOf(context),
    );

Future<void> _presentSupplier(
  BuildContext context,
  MarketplaceController market,
  Supplier supplier, {
  required SupplierTab tab,
  required MarketplaceNavigation navigation,
  required MarketplaceLinks links,
}) => openCompanyPage(
  context,
  companyId: supplier.companyId,
  tab: CompanyTab.fromSupplier(tab),
  supplier: supplier,
  marketplace: market.repository,
  market: market,
  links: links,
  navigation: navigation,
);

/// A seller's company page from anywhere in the app, by its listing id (the id `GET /vendors` and a requirement's
/// bids carry, and `/vendors/<id>`): reads the listing, then opens the page the Marketplace opens. A listing that
/// cannot be read is said so in a message, and nothing opens.
///
/// [navigation] and [links] are the hand-overs the page takes with it (inside the Marketplace they come from its
/// screen); [repository] defaults to the app's ([marketplaceRepositoryOf]).
Future<void> showSupplierSheetById(
  BuildContext context,
  String vendorId, {
  SupplierTab tab = SupplierTab.overview,
  MarketplaceNavigation navigation = MarketplaceNavigation.none,
  MarketplaceLinks? links,
  MarketplaceRepository? repository,
}) => _openFromOutside(
  context,
  tab: tab,
  navigation: navigation,
  links: links,
  repository: repository,
  read: (repo) => repo.supplier(vendorId),
  missing: 'This supplier is no longer listed.',
);

/// A company's page by its id (what a job, a team page or a notification names): the seller's page when it has a
/// supplier listing, else the employer's page (MART-1: one page for every company). Where nothing can read the company
/// page, a company that does not sell says so in a message.
Future<void> showSupplierSheetForCompany(
  BuildContext context,
  String companyId, {
  SupplierTab tab = SupplierTab.overview,
  MarketplaceNavigation navigation = MarketplaceNavigation.none,
  MarketplaceLinks? links,
  MarketplaceRepository? repository,
}) => _openFromOutside(
  context,
  tab: tab,
  navigation: navigation,
  links: links,
  repository: repository,
  read: (repo) => repo.supplierOfCompany(companyId),
  missing: 'This company has no supplier listing.',
  employerOf: companyId,
);

Future<void> _openFromOutside(
  BuildContext context, {
  required SupplierTab tab,
  required MarketplaceNavigation navigation,
  required MarketplaceLinks? links,
  required MarketplaceRepository? repository,
  required Future<Supplier?> Function(MarketplaceRepository repository) read,
  required String missing,
  String? employerOf,
}) async {
  final inside = Provider.of<MarketplaceController?>(context, listen: false);
  final repo = repository ?? marketplaceRepositoryOf(context);
  final market = inside != null && identical(inside.repository, repo) ? inside : MarketplaceController(repo);
  final scoped = MarketplaceScope.maybeOf(context);
  final nav = navigation.merge(scoped?.navigation ?? MarketplaceNavigation.none);
  final handOvers = links ?? scoped?.links ?? const SystemMarketplaceLinks();
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  void done() {
    if (!identical(market, inside)) market.dispose();
  }

  Supplier? supplier;
  try {
    // The bookmark's state is read beside the listing, so the page opens marked right.
    final results = await Future.wait<Object?>([read(repo), if (!identical(market, inside)) market.loadSavedIds()]);
    supplier = results.first as Supplier?;
  } catch (e) {
    say(ApiError.from(e).message);
    done();
    return;
  }
  if (!context.mounted) {
    done();
    return;
  }
  if (supplier == null) {
    // A company that does not sell still has a page, when something can read it.
    final employer = employerOf;
    // Found here, where the caller's sources are, and handed to the page (a route above the caller may not see them).
    final pages = companyPageRepositoryOf(context);
    if (employer != null && employer.isNotEmpty && pages is! EmptyCompanyPageRepository) {
      try {
        await openCompanyPage(
          context,
          companyId: employer,
          tab: CompanyTab.fromSupplier(tab),
          repository: pages,
          marketplace: repo,
          market: market,
          links: handOvers,
          navigation: nav,
        );
      } finally {
        done();
      }
      return;
    }
    say(missing);
    done();
    return;
  }
  try {
    await _presentSupplier(context, market, supplier, tab: tab, navigation: nav, links: handOvers);
  } finally {
    done();
  }
}
