import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../core/auth/auth_controller.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart' show showMessage;
import '../../core/util/screen_trail.dart';
import '../../core/util/share_link.dart';
import '../../core/widgets/chips.dart';
import '../../core/widgets/title_bar.dart';
import '../account/account_models.dart' show PickedPhoto;
import '../account/widgets/photo_picker.dart' show PictureFrame, pickAndEditPhoto;
import '../career/career_repository.dart';
import '../career/career_styles.dart';
import '../career/insight_forms.dart';
import '../jobs/job_links.dart';
import '../jobs/job_models.dart' show JobCompany;
import '../jobs/jobs_navigation.dart';
import '../jobs/jobs_repository.dart';
import '../marketplace/marketplace_controller.dart';
import '../marketplace/marketplace_links.dart';
import '../marketplace/marketplace_models.dart';
import '../marketplace/marketplace_navigation.dart';
import '../marketplace/marketplace_repository.dart';
import '../marketplace/quote_models.dart' show QuoteMode;
import '../marketplace/supplier_controller.dart';
import '../marketplace/widgets/rate_sheet.dart';
import '../messaging/messaging_launcher.dart';
import '../support/raise_ticket_sheet.dart';
import '../support/support_routes.dart';
import 'company_links.dart';
import 'company_page_controller.dart';
import 'company_page_entry.dart';
import 'company_page_models.dart';
import 'company_page_repository.dart';
import 'widgets/catalog_tabs.dart';
import 'widgets/company_bar.dart';
import 'widgets/company_hero.dart';
import 'widgets/contact_info_sheet.dart';
import 'widgets/jobs_tab.dart';
import 'widgets/message_company_sheet.dart';
import 'widgets/join_request.dart';
import 'widgets/overview_tab.dart';
import 'widgets/page_parts.dart';
import 'widgets/people_tab.dart';
import 'widgets/report_problem_link.dart';
import 'widgets/reviews_tab.dart';

/// A company's page, as the website's `/companies/<id>` and LinkedIn's company page: the employer hero for a company
/// that hires, the seller hero for one that sells, and the tabs Overview, Services, Products, Jobs, People and
/// Reviews (Services and Products only while it sells). Every door to a company lands here: the career screens' and
/// the Marketplace's openers, `/companies/<id>` and `/vendors/<id>`.
///
/// What is not passed is found above [context] (`company_page_entry.dart`); [company] or [supplier] draw the page
/// before it is read.
class CompanyPageScreen extends StatefulWidget {
  const CompanyPageScreen({
    super.key,
    required this.companyId,
    this.tab = CompanyTab.overview,
    this.company,
    this.supplier,
    this.career,
    this.jobs,
    this.repository,
    this.marketplace,
    this.market,
    this.jobLinks,
    this.jobsNavigation,
    this.links,
    this.navigation,
    this.viewerCompanyId,
    this.onBack,
    this.pickImage,
    this.thisYear,
  });

  final String companyId;
  final CompanyTab tab;
  final JobCompany? company;
  final Supplier? supplier;
  final CareerRepository? career;
  final JobsRepository? jobs;
  final CompanyPageRepository? repository;
  final MarketplaceRepository? marketplace;

  /// The Marketplace behind the page: a bookmark made here moves its list.
  final MarketplaceController? market;
  final JobLinks? jobLinks;
  final JobsNavigation? jobsNavigation;
  final MarketplaceLinks? links;
  final MarketplaceNavigation? navigation;

  /// The company the viewer acts for; the session's when null.
  final String? viewerCompanyId;

  /// The arrow at the top left; the route pops when null.
  final VoidCallback? onBack;

  /// Where a new logo or banner comes from (the phone's pictures).
  final Future<PickedPhoto?> Function()? pickImage;

  /// For the seller's "years of experience"; this year when null.
  final int? thisYear;

  @override
  State<CompanyPageScreen> createState() => _CompanyPageScreenState();
}

class _CompanyPageScreenState extends State<CompanyPageScreen> {
  CompanyPageController? _c;
  MarketplaceController? _market;
  MarketplaceController? _ownMarket;
  late MarketplaceLinks _links;
  late MarketplaceNavigation _nav;
  late JobLinks _jobLinks;
  late JobsNavigation _jobsNav;

  CompanyPageController get c => _c!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_c != null) return;
    final w = widget;
    final career = careerSourceOf(context, career: w.career, jobs: w.jobs);
    final repository = w.repository ?? companyPageRepositoryOf(context, career: career);
    final above = _maybe<MarketplaceController>(context);
    final marketplace = w.marketplace ?? w.market?.repository ?? marketplaceSourceOf(context);
    _market =
        w.market ??
        (above != null && identical(above.repository, marketplace) ? above : null) ??
        (marketplace == null ? null : _ownMarket = MarketplaceController(marketplace));
    final scope = MarketplaceScope.maybeOf(context);
    _links =
        w.links ??
        (w.jobLinks != null ? _JobsAsMarketLinks(w.jobLinks!) : scope?.links) ??
        const SystemMarketplaceLinks();
    _nav = w.navigation ?? scope?.navigation ?? MarketplaceNavigation.none;
    _jobLinks = w.jobLinks ?? _MarketAsJobLinks(_links);
    _jobsNav = w.jobsNavigation ?? JobsNavigationScope.of(context);
    final user = _maybe<AuthController>(context)?.user;
    final company = w.company;
    _c = CompanyPageController(
      companyId: w.companyId,
      repository: repository,
      career: career,
      marketplace: marketplace,
      market: _market,
      ownMarket: _ownMarket != null,
      seed: w.supplier == null && company != null && company.name.isNotEmpty
          ? CompanyProfile.named(
              id: w.companyId,
              name: company.name,
              description: company.description,
              logoUrl: company.logo?.url,
              city: company.city,
              size: company.size,
            )
          : null,
      supplier: w.supplier,
      tab: w.tab,
      actingCompanyId: w.viewerCompanyId ?? user?.companyId,
      actingRole: user?.role,
    )..addListener(_changed);
    c.start();
  }

  static T? _maybe<T>(BuildContext context) {
    try {
      return Provider.of<T?>(context, listen: false);
    } on ProviderNotFoundException {
      return null;
    }
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _c?.removeListener(_changed);
    _c?.dispose();
    _ownMarket?.dispose();
    super.dispose();
  }

  // ---- What the buttons do ----------------------------------------------------------------------

  Future<void> _run(BuildContext context, Future<String?> action) async {
    final message = await action;
    if (message != null && context.mounted) showMessage(context, message);
  }

  Future<void> _message(BuildContext context, MessageTopic topic) async {
    final sent = await showMessageCompanySheet(context, company: c.name, sells: c.sells, topic: topic);
    if (sent == null || !context.mounted) return;
    await MessagingLauncher.withCompany(context, widget.companyId, topic: sent.topic.api, message: sent.body);
  }

  Future<void> _join(BuildContext context) async {
    await showJoinSheet(
      context,
      company: c.name,
      send: (note) => c.requestToJoin(note: note.isEmpty ? null : note),
    );
  }

  Future<void> _review(BuildContext context) async {
    final i = c.insights;
    if (i == null) return;
    await showReviewForm(context, i);
  }

  Future<void> _contact(BuildContext context) async {
    final p = c.profile;
    if (p == null) return;
    await showContactInfoSheet(
      context,
      rows: contactRowsFor(p, c.extras),
      onOpen: (uri) => _links.openUri(context, uri),
    );
  }

  /// Edit Banner / Edit Logo (`CompanyImageEdit`): with a picture, a menu of Upload a New … and Remove …; with none,
  /// straight to the phone's pictures, as there is nothing to remove.
  Future<void> _editImage(BuildContext context, {required bool banner}) async {
    if (c.savingImage) return;
    final what = banner ? 'Banner' : 'Logo';
    final p = c.profile;
    final current = banner ? p?.banner : (p?.logoUrl ?? c.seller?.supplier.logoUrl);
    final choice = current == null ? true : await _imageMenu(context, what);
    if (choice == null || !context.mounted) return;
    PickedPhoto? file;
    if (choice) {
      // Through the picture editor first (owner, 24 Dec 2026): the 4:1 banner the page draws, or the square logo.
      file = await pickAndEditPhoto(
        context,
        banner ? PictureFrame.banner : PictureFrame.companyLogo,
        pick: widget.pickImage,
      );
      if (file == null) return;
      if (!file.contentType.startsWith('image/')) {
        if (context.mounted) showMessage(context, 'Please choose an image file.');
        return;
      }
    }
    if (!context.mounted) return;
    await _run(context, c.setImage(banner: banner, file: file));
  }

  /// True for Upload a New …, false for Remove …, null when the sheet is closed.
  Future<bool?> _imageMenu(BuildContext context, String what) => showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 6),
            child: Text('Edit $what', style: PageText.sectionTitle),
          ),
          ListTile(
            key: const ValueKey('image-upload'),
            leading: const Icon(LucideIcons.upload),
            title: Text('Upload a New $what', style: PageText.bodyStrong),
            onTap: () => Navigator.of(sheet).pop(true),
          ),
          ListTile(
            key: const ValueKey('image-remove'),
            leading: const Icon(LucideIcons.trash2),
            title: Text('Remove $what', style: PageText.bodyStrong),
            onTap: () => Navigator.of(sheet).pop(false),
          ),
        ],
      ),
    ),
  );

  Future<void> _report(BuildContext context) async {
    final s = c.seller;
    final raised = await showRaiseTicketSheet(
      context,
      category: s != null ? 'MARKETPLACE_RFQ' : 'OTHER',
      contextType: s != null ? 'SUPPLIER' : 'COMPANY',
      contextId: s != null ? s.supplier.id : widget.companyId,
      contextLabel: c.name,
    );
    if (raised != null && context.mounted) await openSupportTicket(context, raised.id);
  }

  Future<void> _share() async {
    // The phone's share sheet is the website's `native` channel.
    final link = shareLink(companyPageUri(widget.companyId), ShareChannel.native);
    final text = c.sells ? '${c.name} — supplier on ICR\n$link' : '${c.name} on ICR\n$link';
    await _links.share(text: text, subject: c.name);
  }

  void _openSupplier(BuildContext context, Supplier s) {
    if (s.companyId.isEmpty) return;
    openCompanyPage(
      context,
      companyId: s.companyId,
      supplier: s,
      market: _market,
      jobLinks: _jobLinks,
      jobsNavigation: _jobsNav,
      links: _links,
      navigation: _nav,
    );
  }

  CompanyActions _actions(BuildContext context) => CompanyActions(
    message: (topic) => _message(context, topic),
    inbox: () => MessagingLauncher.openInbox(context, inbox: widget.companyId),
    join: () => _join(context),
    acceptInvite: () => _links.openSite(context, '/account/companies?focus=invitations'),
    review: () => _review(context),
    contact: () => _contact(context),
    people: () => c.select(CompanyTab.people),
    editImage: ({required banner}) => _editImage(context, banner: banner),
    // The head's Enquiry: the form on its enquiry tab (the website's `askForQuote('enquiry')`).
    enquiry: () {
      final s = c.seller;
      if (s != null) _nav.requestQuote(context, _links, s.supplier, mode: QuoteMode.enquiry);
    },
    website: (w) {
      final uri = websiteUri(w);
      if (uri != null) _links.openUri(context, uri);
    },
    phone: (p) => _links.call(context, p),
    email: (e) => _links.openUri(context, Uri(scheme: 'mailto', path: e)),
    editListing: () => _links.openSite(context, '/company?tab=identity'),
  );

  // ---- The page ---------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    Widget page = Builder(builder: _page);
    final s = c.seller;
    if (s != null) page = ChangeNotifierProvider<SupplierController>.value(value: s, child: page);
    final m = _market;
    if (m != null) page = ChangeNotifierProvider<MarketplaceController>.value(value: m, child: page);
    return SitePlace(
      path: '/companies/${widget.companyId}',
      child: MarketplaceScope(navigation: _nav, links: _links, child: page),
    );
  }

  Widget _page(BuildContext context) {
    final s = c.seller;
    final p = c.profile;
    final v = c.viewer;
    final actions = _actions(context);
    final bar = s != null;
    final own = v.isOwner || (s?.ownListing ?? false);
    final tab = c.tabs.contains(c.tab) ? c.tab : CompanyTab.overview;
    final bottom = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Stack(
          children: [
            Positioned.fill(
              top: TitleBar.reserved(context),
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: c.refresh,
                child: ListView(
                  key: const ValueKey('company-page'),
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: EdgeInsets.only(bottom: 24 + (bar ? CompanyBar.height + bottom : bottom)),
                  children: [
                    if (p == null && s == null)
                      c.profileError != null
                          ? PageNotice(
                              key: const ValueKey('company-not-found'),
                              icon: LucideIcons.building2,
                              title: 'Company Not Found',
                              body: c.profileError!,
                              action: 'Try Again',
                              onAction: c.refresh,
                            )
                          : const PageLoading()
                    else ...[
                      if (c.sells && s != null) ...[
                        SellerTrustRow(level: s.supplier.level, since: c.extras.createdAt),
                        SellerHero(
                          c: c,
                          actions: actions,
                          thisYear: widget.thisYear,
                          categoryName: (key) => _market?.categoryName(key) ?? key,
                        ),
                      ] else
                        EmployerHero(c: c, actions: actions),
                      const PageRule(),
                      const SizedBox(height: 10),
                      _TabStrip(tabs: c.tabs, selected: tab, labelOf: c.labelOf, onSelect: c.select),
                      const SizedBox(height: 10),
                      const PageRule(),
                      _body(context, tab, own: own, actions: actions),
                      const PageRule(),
                      ReportProblemLink(sells: s != null, onTap: () => _report(context)),
                    ],
                  ],
                ),
              ),
            ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: TitleBar(
                title: 'Company',
                onBack: widget.onBack,
                unread: c.insights?.unread ?? 0,
                onBell: () => _nav.onNotifications != null
                    ? _nav.notifications(context, _links)
                    : _jobsNav.openNotifications(context, _jobLinks),
                actions: [
                  if (s != null)
                    _TopIcon(
                      key: const ValueKey('supplier-save'),
                      label: s.saved ? 'Remove bookmark' : 'Save supplier',
                      icon: s.saved ? Icons.bookmark : Icons.bookmark_border,
                      color: s.saved ? AppColors.primary : AppColors.onSurfaceVariant,
                      onTap: () => _run(context, s.toggleSave()),
                    ),
                  _TopIcon(
                    key: ValueKey(s != null ? 'supplier-share' : 'company-share'),
                    label: s != null ? 'Share supplier' : 'Share company',
                    icon: Symbols.share,
                    color: AppColors.onSurfaceVariant,
                    onTap: _share,
                  ),
                ],
              ),
            ),
            if (bar)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: CompanyBar(
                  name: c.name,
                  own: own,
                  canMessage: v.canMessage(p) && !s.onTeam,
                  onQuote: () => _nav.requestQuote(context, _links, s.supplier),
                  onMessage: () => _message(context, MessageTopic.sales),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _body(BuildContext context, CompanyTab tab, {required bool own, required CompanyActions actions}) {
    final s = c.seller;
    switch (tab) {
      case CompanyTab.overview:
        return s != null && c.sells
            ? SellerOverview(c: c, actions: actions, onOpenSupplier: (other) => _openSupplier(context, other))
            : EmployerOverview(c: c);
      case CompanyTab.services:
        if (s == null) return const PageLoading();
        return ServicesTab(
          seller: s,
          own: own,
          onOpen: (service) => _nav.openService(context, _links, service.id, seed: service),
          onEnquire: (service) => _nav.requestQuote(context, _links, s.supplier, service: service),
        );
      case CompanyTab.products:
        if (s == null) return const PageLoading();
        return ProductsTab(
          seller: s,
          own: own,
          onOpen: (product) => _nav.openProduct(context, _links, product.id, seed: product),
          // A product's Enquiry: the enquiry tab, naming the product (the website's `onProductEnquiry`). The product
          // goes along for a wired quote hook; the card takes only its name.
          onEnquire: (product) => _nav.requestQuote(
            context,
            _links,
            s.supplier,
            product: product,
            mode: QuoteMode.enquiry,
            enquiryAbout: product.name,
          ),
        );
      case CompanyTab.jobs:
        final i = c.insights;
        return CompanyJobsTab(
          insights: i,
          links: _jobLinks,
          navigation: _jobsNav,
          onSave: (job) {
            if (i != null) _run(context, i.toggleSave(job));
          },
        );
      case CompanyTab.people:
        return CompanyPeopleTab(
          c: c,
          onJoin: () => _join(context),
          onAccept: actions.acceptInvite,
          onProfile: (id) => _jobsNav.openProfile(context, _jobLinks, id),
        );
      case CompanyTab.reviews:
        return CompanyReviewsTab(c: c, onWrite: () => _review(context), onRate: () => showRateSheet(context));
    }
  }
}

/// The tabs, one row that scrolls sideways (every chip built, so the open one can be brought into view when the page
/// opens on a tab past the screen's edge, as Reviews on a phone).
class _TabStrip extends StatefulWidget {
  const _TabStrip({required this.tabs, required this.selected, required this.labelOf, required this.onSelect});

  final List<CompanyTab> tabs;
  final CompanyTab selected;
  final String Function(CompanyTab tab) labelOf;
  final ValueChanged<CompanyTab> onSelect;

  @override
  State<_TabStrip> createState() => _TabStripState();
}

class _TabStripState extends State<_TabStrip> {
  static const _edge = 16.0;
  final _scroll = ScrollController();
  final _keys = <CompanyTab, GlobalKey>{};
  CompanyTab? _selected;

  /// The open tab is kept in view (its count can widen the chips before it once read) until the person drags the row.
  bool _pinned = true;

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _reveal() {
    final chip = _keys[widget.selected]?.currentContext?.findRenderObject();
    final strip = context.findRenderObject();
    if (chip is! RenderBox || strip is! RenderBox || !chip.attached || !_scroll.hasClients) return;
    final left = chip.localToGlobal(Offset.zero, ancestor: strip).dx;
    final right = left + chip.size.width;
    final p = _scroll.position;
    final to = left < _edge
        ? p.pixels + left - _edge
        : right > strip.size.width - _edge
        ? p.pixels + right - strip.size.width + _edge
        : null;
    if (to != null) _scroll.jumpTo(to.clamp(p.minScrollExtent, p.maxScrollExtent));
  }

  @override
  Widget build(BuildContext context) {
    if (_selected != widget.selected) {
      _selected = widget.selected;
      _pinned = true;
    }
    if (_pinned) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _reveal();
      });
    }
    return SizedBox(
      height: 32,
      child: NotificationListener<ScrollStartNotification>(
        onNotification: (n) {
          if (n.dragDetails != null) _pinned = false;
          return false;
        },
        child: SingleChildScrollView(
          controller: _scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: _edge),
          child: Row(
            children: [
              for (final (i, t) in widget.tabs.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                KeyedSubtree(
                  key: ValueKey(t == CompanyTab.services ? 'tab-catalog' : 'tab-slot-${t.name}'),
                  child: KeyedSubtree(
                    key: _keys.putIfAbsent(t, GlobalKey.new),
                    child: IcrChip(
                      key: ValueKey('tab-${t.name}'),
                      label: widget.labelOf(t),
                      height: 32,
                      tone: widget.selected == t ? ChipTone.primary : ChipTone.outlined,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      textStyle: CareerText.tabLabel.copyWith(
                        fontSize: 12,
                        color: widget.selected == t ? Colors.white : AppColors.onSurface,
                      ),
                      onTap: () => widget.onSelect(t),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TopIcon extends StatelessWidget {
  const _TopIcon({super.key, required this.label, required this.icon, required this.color, required this.onTap});

  final String label;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    child: InkResponse(
      onTap: onTap,
      radius: 22,
      child: SizedBox(width: 40, height: 40, child: Icon(icon, size: 22, color: color)),
    ),
  );
}

/// The career screens' hand-overs, for the parts of the page that open pages and share.
class _JobsAsMarketLinks extends MarketplaceLinks {
  const _JobsAsMarketLinks(this.inner);

  final JobLinks inner;

  @override
  Future<bool> open(Uri uri) => inner.open(uri);

  @override
  Future<void> share({required String text, String? subject}) => inner.share(text: text, subject: subject);
}

/// The Marketplace's hand-overs, for the job sheet the Jobs tab opens.
class _MarketAsJobLinks extends JobLinks {
  const _MarketAsJobLinks(this.inner);

  final MarketplaceLinks inner;

  @override
  Future<bool> open(Uri uri) => inner.open(uri);

  @override
  Future<void> share({required String text, String? subject}) => inner.share(text: text, subject: subject);
}
