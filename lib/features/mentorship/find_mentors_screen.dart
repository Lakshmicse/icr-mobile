import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../messaging/messaging_launcher.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../../core/widgets/chips.dart';
import '../../core/widgets/search_field.dart';
import '../../core/widgets/section_heading.dart';
import '../../core/widgets/title_bar.dart';
import '../shell/app_shell.dart';
import '../shell/icr_bottom_nav.dart';
import '../shell/shell_page.dart';
import '../workspaces/page_kit.dart' show WsColors;
import 'mentorship_controller.dart';
import 'mentorship_models.dart';
import 'mentorship_styles.dart';
import 'widgets/category_chips.dart';
import 'widgets/filtered_by_row.dart';
import 'widgets/matched_shelf.dart';
import 'widgets/mentor_card.dart';
import 'widgets/mentor_city_sheet.dart';
import 'widgets/mentor_filter_sheet.dart';
import 'widgets/mentor_suggestions.dart';
import 'widgets/notice.dart';

/// How a screen opens a page of the ICR website; the browser by default, a
/// recorder in tests.
typedef OpenSite = Future<void> Function(BuildContext context, String path);

/// Pushes Find Mentors over the tab, handing it the tab's controller (a pushed
/// route sits above the shell's providers, so it cannot read them itself). Its
/// design keeps the bottom bar, with Mentorship lit. [filters] opens it on what a
/// link carries (`MentorFilters.fromQuery`); [category], [search], [company] and
/// [city], when given, are laid over them. [company] opens it on an employer's
/// chip ("Company: SpaceX") with the search box empty; [city] on a city (the
/// website's `/mentorship/mentors?city=`).
Future<void> openFindMentors(
  BuildContext context, {
  MentorFilters? filters,
  String? category,
  String search = '',
  String? company,
  bool companyOnAccount = false,
  String? city,
  required void Function(BuildContext context, String mentorId) onOpenMentor,
  OpenSite openSite = openSitePage,
}) {
  final mentorship = context.read<MentorshipController>();
  return AppShell.push<void>(
    context,
    (route) => ShellPage(
      tab: AppTab.mentorship,
      child: ChangeNotifierProvider.value(
        value: mentorship,
        child: FindMentorsScreen(
          onBack: () => Navigator.of(route).pop(),
          onOpenMentor: onOpenMentor,
          filters: filters,
          category: category,
          search: search,
          company: company,
          companyOnAccount: companyOnAccount,
          city: city,
          openSite: openSite,
        ),
      ),
    ),
  );
}

/// Find Mentors: the directory with its category chips, its filter row (Filters, Sort, City), the "Filtered By"
/// chips of what narrows it, "Matched to My Goals" while nothing does, and the mentors a page at a time as the list
/// scrolls (designs 12–14), each card with its ribbon, standing line and save heart. While the search box is in use
/// with two letters or more, what it suggests covers the page under the title bar.
class FindMentorsScreen extends StatefulWidget {
  const FindMentorsScreen({
    super.key,
    required this.onBack,
    required this.onOpenMentor,
    this.filters,
    this.category,
    this.autoLoad = true,
    this.search = '',
    this.company,
    this.companyOnAccount = false,
    this.city,
    this.controller,
    this.openSite = openSitePage,
  });

  final VoidCallback onBack;

  /// Opens a mentor's profile.
  final void Function(BuildContext context, String mentorId) onOpenMentor;

  /// What the screen opens on, from a link to the website's directory; [category], [search], [company] and [city]
  /// are laid over it.
  final MentorFilters? filters;

  /// The domain the screen opens on.
  final String? category;

  /// Fetches the next page as the person nears the end of the list, and when the first page does not fill the
  /// screen (owner, 9 Nov 2026: "infinite scrolling: if he scrolls, the API should fetch the next view of the
  /// mentors"). A test that pins the first page turns it off.
  final bool autoLoad;

  /// The words the screen opens on (the Home-style search box of the tab).
  final String search;

  /// The employer the screen opens on, as a removable chip. The search box
  /// stays empty.
  final String? company;

  /// Accepted and ignored: every company is the directory's `companies` filter, which the API matches against a
  /// mentor's account company and career history alike.
  final bool companyOnAccount;

  /// The city the screen opens on, as the City pill's choice.
  final String? city;

  /// A controller the caller owns (and has started); by default the screen
  /// makes its own from the [MentorshipController] in Provider.
  final FindMentorsController? controller;

  /// Opens a page of the website (the bell opens the notifications).
  final OpenSite openSite;

  @override
  State<FindMentorsScreen> createState() => _FindMentorsScreenState();
}

class _FindMentorsScreenState extends State<FindMentorsScreen> {
  late final FindMentorsController _c;
  late final bool _owns;
  late final TextEditingController _search;
  final _focus = FocusNode();
  final _scroll = ScrollController();

  /// Within this many dp of the end, the next page is asked for.
  static const prefetchExtent = 400.0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_fetchMoreIfNear);
    _focus.addListener(_focusChanged);
    final given = widget.controller;
    _owns = given == null;
    _c =
        given ??
        FindMentorsController(
          context.read<MentorshipController>().repository,
          initial: widget.filters,
          category: widget.category,
          search: widget.search,
          company: widget.company,
          companyOnAccount: widget.companyOnAccount,
          city: widget.city,
        );
    _search = TextEditingController(text: _c.filters.search);
    if (_owns) _c.start();
  }

  @override
  void dispose() {
    _focus.removeListener(_focusChanged);
    _focus.dispose();
    _scroll.dispose();
    _search.dispose();
    if (_owns) _c.dispose();
    super.dispose();
  }

  /// Back in the box with words in it, its suggestions are asked for again; out of it, they are hidden.
  void _focusChanged() {
    if (_focus.hasFocus && _search.text.trim().length >= 2) _c.typed(_search.text);
    setState(() {});
  }

  // --- what the search box and the chips do ---------------------------------------------------------------------

  /// The box shows the searched words again (after a pick, a chip taken off, Clear All).
  void _showSearched() {
    if (_search.text != _c.filters.search) _search.text = _c.filters.search;
  }

  void _pickDomain(String label) {
    _focus.unfocus();
    _c.pickDomain(label);
    _showSearched();
  }

  void _pickCompany(String name) {
    _focus.unfocus();
    _c.pickCompany(name);
    _showSearched();
  }

  void _pickMentor(Mentor mentor) {
    _focus.unfocus();
    widget.onOpenMentor(context, mentor.id);
  }

  /// A mentor's card opened, or messaged, while the box has the keyboard: the box lets go first, so coming back does
  /// not open the keyboard again over the page.
  void _openCard(Mentor mentor) {
    _focus.unfocus();
    widget.onOpenMentor(context, mentor.id);
  }

  void _messageCard(Mentor mentor) {
    _focus.unfocus();
    MessagingLauncher.withPerson(context, mentor.userId!);
  }

  /// The heart on a card: saved at once; a refusal takes the heart back and says why.
  Future<void> _save(Mentor mentor) async {
    final refused = await _c.toggleSave(mentor);
    if (refused != null && mounted) showMessage(context, refused);
  }

  /// The cross on a Filtered By chip: that filter alone goes (the words leave the box too).
  Future<void> _remove(ActiveMentorFilter filter) async {
    final done = _c.removeFilter(filter);
    if (filter.kind == MentorFilterKind.words) _showSearched();
    await done;
  }

  Future<void> _showFilters() async {
    _focus.unfocus();
    final result = await showMentorFilterSheet(context, initial: _c.filters, facets: _c.facets);
    if (result != null) await _c.setFilters(result);
  }

  void _clearAll() {
    _c.clearAll();
    _showSearched();
  }

  Future<void> _showCity() async {
    _focus.unfocus();
    final picked = await showMentorCitySheet(
      context,
      cities: _c.facets.cities,
      places: _c.repository.places,
      current: _c.filters.city,
    );
    if (picked != null) await _c.setCity(picked.city);
  }

  /// The next page, when the list is near its end (or too short to scroll, or still empty because a budget emptied
  /// the pages read so far). The controller refuses while a page is loading or none is left, so calling it on every
  /// scroll tick and after every frame is safe.
  void _fetchMoreIfNear() {
    if (!widget.autoLoad || !mounted || !_scroll.hasClients) return;
    if (_c.loading || _c.loadingMore || !_c.hasMore) return;
    if (_scroll.position.extentAfter < prefetchExtent) _c.loadMore();
  }

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.white),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: false,
          child: ListenableBuilder(
            listenable: _c,
            builder: (context, _) {
              // A page that leaves the list shorter than the screen asks for the next one once it is laid out.
              if (widget.autoLoad && _c.hasMore && !_c.loadingMore && !_c.loading) {
                WidgetsBinding.instance.addPostFrameCallback((_) => _fetchMoreIfNear());
              }
              final suggestions = _c.suggestions;
              final suggesting = _focus.hasFocus && suggestions.isNotEmpty;
              // Each layer has a key, so the panel coming or going never rebuilds the title bar in another layer's
              // place: rebuilt, the search box lost the keyboard and the next letter typed.
              return Stack(
                children: [
                  Positioned.fill(
                    key: const ValueKey('find-mentors-page'),
                    top: TitleBar.reserved(context, middle: true),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Toolbar(
                          controller: _c,
                          onFilters: _showFilters,
                          onCity: _showCity,
                          onRemove: _remove,
                          onClearAll: _clearAll,
                        ),
                        Expanded(
                          child: RefreshIndicator(
                            color: AppColors.primary,
                            onRefresh: _c.refresh,
                            child: CustomScrollView(
                              controller: _scroll,
                              physics: const AlwaysScrollableScrollPhysics(),
                              slivers: _body(context),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // What the box suggests: a white layer over the page, under the title bar (design 12).
                  if (suggesting)
                    Positioned.fill(
                      key: const ValueKey('find-mentors-panel'),
                      top: TitleBar.reserved(context, middle: true),
                      child: MentorSuggestionsPanel(
                        suggestions: suggestions,
                        onDomain: _pickDomain,
                        onCompany: _pickCompany,
                        onMentor: _pickMentor,
                      ),
                    ),
                  Positioned(
                    key: const ValueKey('find-mentors-title-bar'),
                    top: 0,
                    left: 0,
                    right: 0,
                    child: TitleBar(
                      leading: _BackLeading(onBack: widget.onBack),
                      // The design leaves 12 dp between the box and the bell.
                      middle: Padding(
                        padding: const EdgeInsets.only(right: 12),
                        // What it searches, in the website's words (design 12 and 13): short enough to fit the
                        // 40 dp box whole, which a longer hint did not. The keyboard's Search searches the words;
                        // typing suggests; the cross empties the box and lifts the search.
                        child: IcrSearchField(
                          key: const ValueKey('find-mentors-search'),
                          controller: _search,
                          focusNode: _focus,
                          height: 40,
                          hint: 'Name, company, domain or topic',
                          onChanged: _c.typed,
                          onSubmitted: _c.setSearch,
                        ),
                      ),
                      unread: _c.unread,
                      onBell: () => widget.openSite(context, '/notifications'),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  static const List<Widget> _spinner = [
    SliverFillRemaining(
      hasScrollBody: false,
      child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
    ),
  ];

  List<Widget> _body(BuildContext context) {
    final mentors = _c.mentors;
    if (_c.loading && mentors.isEmpty) return _spinner;
    if (_c.error != null && mentors.isEmpty) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: MentorshipNotice(
            title: 'Unable to Load Mentors',
            body: _c.error!,
            action: 'Try Again',
            onAction: _c.refresh,
          ),
        ),
      ];
    }
    // Nobody yet, with pages still to read (a budget the API applies after reading a page can empty one): the list
    // asks on, as the website's carries on under its empty state, and "No Matching Mentors" waits until none is left.
    if (mentors.isEmpty && _c.hasMore) return _spinner;
    if (mentors.isEmpty) {
      final narrowed = _c.filters.count > 0 || _c.filters.search.isNotEmpty;
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: MentorshipNotice(
            title: narrowed ? 'No Matching Mentors' : 'No Mentors Listed Yet',
            body: narrowed
                ? 'Try other words, or clear the filters.'
                : 'Mentors will appear here as soon as they list themselves.',
            action: narrowed ? 'Clear Filters' : null,
            // As Clear All: every filter and the words go, the sort stays.
            onAction: narrowed ? _clearAll : null,
          ),
        ),
      ];
    }
    final rows = (mentors.length + 1) ~/ 2;
    final viewerId = MessagingLauncher.viewerIdOf(context);
    return [
      // "Matched to My Goals", while nothing narrows the list (the website's `hasAnyFilter`; the sort is no filter).
      if (!_c.narrowed && MatchedShelf.shows(mentors: _c.matched, locked: _c.matchedLocked))
        SliverToBoxAdapter(
          child: MatchedShelf(
            mentors: _c.matched,
            locked: _c.matchedLocked,
            onOpen: _openCard,
            onMessage: _messageCard,
            onSave: _save,
            viewerId: viewerId,
            onSeePlans: () => widget.openSite(context, matchedPlansPath),
          ),
        ),
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(17, 5.6, 17, 0),
        sliver: SliverList(
          delegate: SliverChildBuilderDelegate(
            childCount: rows,
            (context, i) => Padding(
              padding: const EdgeInsets.only(bottom: 5),
              child: MentorRow(
                left: mentors[i * 2],
                right: i * 2 + 1 < mentors.length ? mentors[i * 2 + 1] : null,
                onOpen: _openCard,
                onMessage: _messageCard,
                viewerId: viewerId,
                showStanding: true,
                onSave: _save,
              ),
            ),
          ),
        ),
      ),
      SliverToBoxAdapter(
        child: _Footer(
          shown: mentors.length,
          total: _c.total,
          loadingMore: _c.loadingMore,
          inCategory: _c.filters.category != null,
        ),
      ),
    ];
  }
}

/// The back arrow, placed so the search box starts where the design's does.
class _BackLeading extends StatelessWidget {
  const _BackLeading({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 48.25,
      child: Row(
        children: [
          const SizedBox(width: 17.75),
          Semantics(
            button: true,
            label: 'Back',
            child: InkResponse(
              onTap: onBack,
              radius: 24,
              child: const SizedBox(
                width: 24,
                height: 56,
                child: Icon(Symbols.arrow_back, size: 24, color: AppColors.onSurfaceVariant),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Under the title bar: the heading with its count, the category chips, the
/// filter row (Filters, Sort, City), the "Filtered By" chips while anything
/// narrows the list, then the rule the grid hangs from.
class _Toolbar extends StatelessWidget {
  const _Toolbar({
    required this.controller,
    required this.onFilters,
    required this.onCity,
    required this.onRemove,
    required this.onClearAll,
  });

  final FindMentorsController controller;
  final VoidCallback onFilters;
  final VoidCallback onCity;
  final ValueChanged<ActiveMentorFilter> onRemove;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    final filters = controller.filters;
    final total = controller.total;
    final city = filters.city;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 7.5),
        SizedBox(
          height: 20,
          child: Padding(
            padding: const EdgeInsets.only(left: 10.5, right: 20.5),
            child: Row(
              children: [
                Expanded(child: Text('Find Mentors', style: MentorshipText.heading)),
                if (!controller.loading || controller.mentors.isNotEmpty)
                  Text(total == 1 ? '1 match' : '$total matches', style: MentorshipText.matches),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8.2),
        CategoryChipRow(
          categories: controller.categories,
          selected: filters.category,
          onSelect: controller.setCategory,
          allLabel: 'All',
          onAll: () => controller.setCategory(null),
        ),
        const SizedBox(height: 11.5),
        ChipRow(
          height: 25,
          gap: 5.5,
          padding: 10,
          children: [
            IcrChip(
              key: const ValueKey('filters-chip'),
              label: filters.count > 0 ? 'Filters (${filters.count})' : 'Filters',
              icon: LucideIcons.slidersHorizontal,
              iconSize: 14,
              padding: const EdgeInsets.only(left: 10.9, right: 12.5),
              gap: 6.5,
              textStyle: MentorshipText.filterChip,
              onTap: onFilters,
            ),
            IcrChip(
              key: const ValueKey('sort-chip'),
              label: filters.sort.label,
              tone: ChipTone.tinted,
              fill: Colors.white,
              border: MentorshipColors.chipBorder,
              leading: Text('Sort:', style: MentorshipText.filterPrefix),
              gap: 5.5,
              trailing: const Icon(LucideIcons.chevronDown, size: 15, color: AppColors.onSurface),
              trailingGap: 1.3,
              padding: const EdgeInsets.only(left: 13, right: 8.5),
              textStyle: MentorshipText.filterChip,
              onTap: () => _showSort(context, controller),
            ),
            // The City pill (design 13): white as Sort while no city is set; "City: Pune" on the brand's tint once
            // one is. It opens the City sheet.
            IcrChip(
              key: const ValueKey('city-chip'),
              label: city ?? 'City',
              tone: ChipTone.tinted,
              fill: city == null ? Colors.white : WsColors.tint,
              border: city == null ? MentorshipColors.chipBorder : WsColors.tint,
              leading: city == null
                  ? null
                  : Text('City:', style: MentorshipText.filterPrefix.copyWith(color: AppColors.primary)),
              gap: 5.5,
              trailing: Icon(
                LucideIcons.chevronDown,
                size: 15,
                color: city == null ? AppColors.onSurface : AppColors.primary,
              ),
              trailingGap: 1.3,
              padding: const EdgeInsets.only(left: 13, right: 8.5),
              textStyle: city == null
                  ? MentorshipText.filterChip
                  : MentorshipText.filterChip.copyWith(color: AppColors.primary),
              onTap: onCity,
            ),
          ],
        ),
        // The filters in force, each taken off by its chip, and Clear All (design 14).
        FilteredByRow(filters: filters, onRemove: onRemove, onClearAll: onClearAll),
        const SizedBox(height: 10),
        const Hairline(color: AppColors.blockRule),
      ],
    );
  }
}

/// "Showing 8 of 48 mentors in this category" and the bar; a small spinner while the next page is on its way
/// (the pages come by scrolling since 9 Nov 2026, so there is no "Load more mentors" button).
class _Footer extends StatelessWidget {
  const _Footer({required this.shown, required this.total, required this.loadingMore, required this.inCategory});

  static const _barWidth = 193.0;

  final int shown;
  final int total;
  final bool loadingMore;
  final bool inCategory;

  @override
  Widget build(BuildContext context) {
    final fraction = total <= 0 ? 0.0 : (shown / total).clamp(0.0, 1.0);
    return Column(
      children: [
        const SizedBox(height: 21.7),
        Text('Showing $shown of $total mentors${inCategory ? ' in this category' : ''}', style: MentorshipText.showing),
        const SizedBox(height: 4.5),
        ClipRRect(
          borderRadius: BorderRadius.circular(3.2),
          child: SizedBox(
            width: _barWidth,
            height: 6.4,
            child: Stack(
              children: [
                const Positioned.fill(child: ColoredBox(color: MentorshipColors.track)),
                Positioned(
                  left: 0,
                  top: 0,
                  bottom: 0,
                  width: _barWidth * fraction,
                  child: const ColoredBox(color: AppColors.primary),
                ),
              ],
            ),
          ),
        ),
        if (loadingMore) ...[
          const SizedBox(height: 10),
          const SizedBox(
            key: ValueKey('mentors-loading-more'),
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 1.8),
          ),
        ],
        const SizedBox(height: 24),
      ],
    );
  }
}

/// The Sort sheet; the search box lets go of the keyboard first, as for Filters.
Future<void> _showSort(BuildContext context, FindMentorsController controller) async {
  FocusManager.instance.primaryFocus?.unfocus();
  final choice = await showModalBottomSheet<MentorSort>(
    context: context,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (sheet) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final sort in MentorSort.values)
            ListTile(
              title: Text(sort.label, style: MentorshipText.option),
              trailing: controller.filters.sort == sort
                  ? const Icon(LucideIcons.check, size: 18, color: AppColors.primary)
                  : null,
              onTap: () => Navigator.pop(sheet, sort),
            ),
        ],
      ),
    ),
  );
  if (choice != null) controller.setSort(choice);
}
