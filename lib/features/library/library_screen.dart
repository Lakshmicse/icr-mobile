import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/config.dart';
import '../../core/util/links.dart';
import '../../core/widgets/chips.dart';
import '../chapters/community_kit.dart';
import 'document_screen.dart';
import 'library_controller.dart';
import 'library_device.dart';
import 'library_format.dart';
import 'library_handoffs.dart';
import 'library_models.dart';
import 'upload_document_screen.dart';
import 'widgets/document_card.dart';

/// The Digital Library: every document members shared, searchable and filterable, with a page for each
/// and a form to share your own. A document is previewed in the app, and each file can be downloaded and shared.
///
/// Top to bottom: the search box with the Upload button beside it, as the website's toolbar has them (the
/// sliders glyph opens Sort and All Resources or My Contributions; the list opens newest first), "Browse by
/// kind" quick searches, the category chips, the format chips (in My Contributions the member's own, and no
/// row for an empty shelf), the result count with Clear filters, and a row per document (24 a page, "View
/// More"). Reads a [LibraryController] from Provider and starts it on first build. Everything that leaves goes
/// through [LibraryHandoffs].
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({
    super.key,
    required this.onBack,
    this.onBell,
    this.onOpenMember,
    this.onOpenPlans,
    this.device,
    this.share = shareLibraryLink,
    this.searchDelay = const Duration(milliseconds: 300),
  });

  /// The arrow at the top left.
  final VoidCallback onBack;

  /// The bell. The website's notifications page when null.
  final VoidCallback? onBell;

  /// Whoever shared a document: their profile, by user id. Not tappable without it.
  final ValueChanged<String>? onOpenMember;

  /// "See plans" on the card that says a plan does not open a document; no button without it.
  final VoidCallback? onOpenPlans;

  /// Choosing files, handing a download to the phone, opening a page. Tests give their own.
  final LibraryDevice? device;

  /// Opens the phone's share sheet. Tests give their own.
  final ShareLibraryLink share;

  /// How long the search box waits after the last key before it asks the API.
  final Duration searchDelay;

  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _search = TextEditingController();

  /// The list's heading, which the figures above scroll to.
  final _listKey = GlobalKey();
  Timer? _debounce;
  late final LibraryController _lc;
  String _seenQuery = '';

  LibraryHandoffs get _handoffs => LibraryHandoffs(
    onBell: widget.onBell,
    onOpenMember: widget.onOpenMember,
    onOpenPlans: widget.onOpenPlans,
    device: widget.device ?? const SystemLibraryDevice(),
    share: widget.share,
  );

  @override
  void initState() {
    super.initState();
    final c = _lc = context.read<LibraryController>();
    c.addListener(_onController);
    if (!c.started) c.start();
  }

  @override
  void dispose() {
    _lc.removeListener(_onController);
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _bell() {
    final go = widget.onBell;
    if (go != null) return go();
    _handoffs.device.openPage(context, AppConfig.sitePage('/notifications'));
  }

  void _typed(String text) {
    _debounce?.cancel();
    final c = context.read<LibraryController>();
    // Cleared at once; typing waits for a pause so a query runs per pause, not per key.
    if (text.trim().isEmpty) return c.setSearch('');
    _debounce = Timer(widget.searchDelay, () => c.setSearch(text));
  }

  /// A kind chip or Clear filters change the search from outside the box: the box follows. Only a change
  /// of the controller's search moves it, so a key typed while an answer is in flight is never overwritten.
  void _onController() {
    final s = _lc.query.search;
    if (s == _seenQuery) return;
    _seenQuery = s;
    if (_search.text.trim() != s) {
      _search.value = TextEditingValue(
        text: s,
        selection: TextSelection.collapsed(offset: s.length),
      );
    }
  }

  void _open(LibraryController c, LibraryDocument d) {
    openDocumentPage(
      context,
      repository: c.repository,
      documentId: d.id,
      initial: d,
      handoffs: _handoffs,
      onChanged: c.documentChanged,
      onRemoved: c.documentRemoved,
    );
  }

  Future<void> _upload(LibraryController c) async {
    final doc = await Navigator.of(context).push<LibraryDocument>(
      MaterialPageRoute(
        builder: (_) =>
            UploadDocumentScreen(repository: c.repository, handoffs: _handoffs, usedCategories: c.categories),
      ),
    );
    if (doc == null || !mounted) return;
    showMessage(context, '“${doc.title}” was added to the library.');
    await c.documentAdded();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.watch<LibraryController>();
    return CommunityPage(
      title: 'Digital Library',
      onBack: widget.onBack,
      onBell: _bell,
      unread: c.unread,
      onRefresh: c.refresh,
      children: _body(c),
    );
  }

  /// The search box and Upload, first under the title bar where the website's toolbar has them: a search
  /// must never sit below the tiles and chips, and must stay when a read fails so it can be tried again.
  Widget _searchRow(LibraryController c) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: CommunitySearchField(
              controller: _search,
              hint: 'Search documents',
              onChanged: _typed,
              onFilters: () => _filters(c),
              filtersLabel: 'Sort and filter documents',
              filtersActive: c.query.mine || c.query.sort != LibraryQuery.defaultSort,
            ),
          ),
          const SizedBox(width: 8),
          CommunityButton(
            key: const ValueKey('library-upload'),
            label: 'Upload Resource',
            icon: LucideIcons.upload,
            height: CommunitySearchField.height,
            onPressed: () => _upload(c),
          ),
        ],
      ),
    );
  }

  List<Widget> _body(LibraryController c) {
    if (c.documents.isEmpty && c.error != null && !c.loading) {
      return [
        const SizedBox(height: 10),
        _searchRow(c),
        CommunityNotice(
          icon: LucideIcons.cloudOff,
          title: 'Unable to Load the Library',
          body: c.error!,
          action: 'Try Again',
          onAction: c.refresh,
        ),
      ];
    }
    final q = c.query;
    final mineIds = c.viewer?.id;
    return [
      const SizedBox(height: 10),
      _searchRow(c),
      // No figures over the list (owner, 12 Nov 2026: "remove those metric points").
      const SizedBox(height: 12),
      const CommunitySectionHeading(title: 'Browse by Kind', caption: 'Quick Searches'),
      const SizedBox(height: 8),
      ChipRow(
        height: 31,
        gap: 6,
        padding: 16,
        children: [
          for (final k in libraryKinds)
            IcrChip(
              label: k.label,
              icon: k.icon,
              iconSize: 13,
              tone: c.activeKind == k ? ChipTone.primary : ChipTone.outlined,
              height: 31,
              textStyle: CommunityText.chip,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              onTap: () => c.toggleKind(k),
            ),
        ],
      ),
      // The chips describe what the list can show: in My Contributions the member's own documents, and no row
      // at all for an empty shelf unless one of its chips is selected (owner, 15 Dec 2026). Each view has its own
      // row (the key), so a switch starts it from its beginning, where a chip selected in the other view leads,
      // moved there when the row has it further along (18 Dec 2026): an offset scrolled in the other view's row,
      // or a chip further along, would leave the lit chip out of sight.
      if (c.showCategoryChips) ...[
        const SizedBox(height: 14),
        ChipRow(
          key: ValueKey('library-categories-${q.mine}'),
          height: 31,
          gap: 6,
          padding: 16,
          children: [
            IcrChip(
              label: 'All Categories (${c.categoryCount})',
              tone: q.category == null ? ChipTone.primary : ChipTone.outlined,
              height: 31,
              textStyle: CommunityText.chip,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              onTap: () => c.setCategory(null),
            ),
            for (final cat in c.chipCategories)
              IcrChip(
                label: cat,
                tone: q.category == cat ? ChipTone.primary : ChipTone.outlined,
                height: 31,
                textStyle: CommunityText.chip,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                onTap: () => c.setCategory(q.category == cat ? null : cat),
              ),
          ],
        ),
      ],
      if (c.showFileTypeChips) ...[
        SizedBox(height: c.showCategoryChips ? 6 : 14),
        ChipRow(
          key: ValueKey('library-formats-${q.mine}'),
          height: 31,
          gap: 6,
          padding: 16,
          children: [
            IcrChip(
              label: 'All Formats',
              tone: q.fileType == null ? ChipTone.primary : ChipTone.outlined,
              height: 31,
              textStyle: CommunityText.chip,
              padding: const EdgeInsets.symmetric(horizontal: 14),
              onTap: () => c.setFileType(null),
            ),
            for (final f in c.chipFileTypes)
              IcrChip(
                label: '${f.label} (${f.count})',
                tone: q.fileType == f.type ? ChipTone.primary : ChipTone.outlined,
                height: 31,
                textStyle: CommunityText.chip,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                onTap: () => c.setFileType(q.fileType == f.type ? null : f.type),
              ),
          ],
        ),
      ],
      const SizedBox(height: 12),
      CommunitySectionHeading(
        key: _listKey,
        title: q.mine ? 'My Contributions' : 'Documents',
        pill: c.loading && c.documents.isEmpty ? null : documentsLabel(c.total),
      ),
      if (q.filtered)
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                _search.clear();
                c.clearFilters();
              },
              child: Text('Clear Filters', style: CommunityText.sectionLink),
            ),
          ),
        ),
      const SizedBox(height: 8),
      if (c.loading && c.documents.isEmpty)
        const CommunityLoading(height: 220)
      else if (c.documents.isEmpty)
        _empty(c)
      else ...[
        for (final (i, d) in c.documents.indexed) ...[
          // No outline round a document: a hairline between one and the next.
          if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: CommunityColors.tileRule),
          DocumentCard(document: d, mine: mineIds != null && d.uploaderId == mineIds, onOpen: () => _open(c, d)),
        ],
        const SizedBox(height: 10),
        if (c.moreError != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(c.moreError!, style: CommunityText.fieldError),
          ),
        if (c.hasNext)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: CommunityButton(
              label: 'View More',
              outlined: true,
              expand: true,
              height: 38,
              busy: c.loadingMore,
              onPressed: c.loadMore,
            ),
          ),
      ],
      const SizedBox(height: 28),
    ];
  }

  /// The list with nothing in it. All Resources as before: a filter that matched nothing offers Clear Filters,
  /// an empty library the first upload. My Contributions (owner, 15 Dec 2026): a member who has shared nothing at
  /// all (their own documents' read said so, or the list is empty with no search, category or format on) is asked
  /// for their first upload under the website's member title; one whose documents the search or a chip leaves
  /// out is told nothing matches.
  Widget _empty(LibraryController c) {
    final q = c.query;
    final narrowed = q.search.trim().isNotEmpty || q.category != null || q.fileType != null;
    final firstUpload = q.mine ? c.sharedNothing || !narrowed : !q.filtered;
    return CommunityNotice(
      icon: LucideIcons.fileSearch,
      title: firstUpload ? 'Start Building Your Library' : 'No Documents Match',
      body: !firstUpload
          ? 'Try another word, or clear a filter.'
          : q.mine
          ? "You haven't shared a document yet. Share a checklist, a template or a case study."
          : 'No resources have been uploaded yet. Share documents, templates, standards, checklists and industry references with the ICR community.',
      action: firstUpload ? 'Upload Your First Resource' : 'Clear Filters',
      onAction: firstUpload
          ? () => _upload(c)
          : () {
              _search.clear();
              c.clearFilters();
            },
      padding: const EdgeInsets.fromLTRB(32, 24, 32, 24),
    );
  }

  Future<void> _filters(LibraryController c) async {
    await showCommunitySheet<void>(
      context,
      title: 'Sort and Filter',
      body: (sheet, setState) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CommunityChoiceWrap<LibrarySort>(
            title: 'Sort By',
            options: LibrarySort.values,
            selected: c.query.sort,
            label: (s) => s.label,
            onSelected: (s) => setState(() => c.setSort(s)),
          ),
          const SizedBox(height: 16),
          CommunityChoiceWrap<bool>(
            title: 'Show',
            options: const [false, true],
            selected: c.query.mine,
            label: (m) => m ? 'My Contributions' : 'All Resources',
            onSelected: (m) => setState(() => c.setMine(m)),
          ),
        ],
      ),
      footer: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
        child: Row(
          children: [
            Expanded(
              child: CommunityButton(
                label: 'Reset',
                outlined: true,
                height: 38,
                expand: true,
                onPressed: () {
                  c.setSort(LibraryQuery.defaultSort);
                  c.setMine(false);
                  Navigator.pop(sheet);
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: CommunityButton(
                label: 'Show Documents',
                height: 38,
                expand: true,
                onPressed: () => Navigator.pop(sheet),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
