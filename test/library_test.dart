import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/config.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/core/widgets/chips.dart';
import 'package:icr_mobile/features/chapters/community_kit.dart' show CommunityButton, CommunitySearchField;
import 'package:icr_mobile/features/library/api_library_repository.dart';
import 'package:icr_mobile/features/library/demo_library_repository.dart';
import 'package:icr_mobile/features/library/document_screen.dart';
import 'package:icr_mobile/features/library/library_controller.dart';
import 'package:icr_mobile/features/library/library_format.dart';
import 'package:icr_mobile/features/library/library_models.dart';
import 'package:icr_mobile/features/library/library_screen.dart';
import 'package:icr_mobile/features/library/upload_document_screen.dart';
import 'package:icr_mobile/features/library/widgets/document_card.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import 'helpers/community_fakes.dart';
import 'helpers/fonts.dart';

// The API's rows, as `GET /documents` gives them (the documents module's CARD_SELECT).

const _fileRow = {
  'id': 'f1',
  'fileName': 'FM handover checklist.pdf',
  'mimeType': 'application/pdf',
  'fileType': 'PDF',
  'sizeBytes': 2457600,
  'sortOrder': 0,
  'downloadCount': 12,
};

const _sheetRow = {
  'id': 'f2',
  'fileName': 'Scorecard.xlsx',
  'mimeType': 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
  'fileType': 'SPREADSHEET',
  'sizeBytes': 90112,
  'sortOrder': 1,
  'downloadCount': 3,
};

const _docRow = {
  'id': 'd1',
  'title': 'FM handover checklist',
  'description': 'A 60-point list for taking over a building.',
  'category': 'Integrated Facility Management',
  'subcategory': 'Handover & Commissioning',
  'specialization': null,
  'fileCount': 1,
  'totalSizeBytes': 2457600,
  'files': [_fileRow],
  'downloadCount': 12,
  'viewCount': 40,
  'createdAt': '2026-10-12T04:30:00.000Z',
  'uploaderId': 'u1',
  'uploader': {
    'id': 'u1',
    'firstName': 'Priya',
    'lastName': 'Nambiar',
    'avatarUrl': '/uploads/priya.jpg',
    'title': 'Sustainability Lead',
  },
};

final _packRow = {
  ..._docRow,
  'id': 'd2',
  'title': 'Vendor SLA pack',
  'description': null,
  'category': null,
  'subcategory': null,
  'fileCount': 2,
  'totalSizeBytes': 2547712,
  'files': [_fileRow, _sheetRow],
  'uploaderId': 'u2',
  'uploader': {'id': 'u2', 'firstName': 'Arvind', 'lastName': 'Swamy', 'avatarUrl': null, 'title': null},
};

/// One of the member's own documents as `GET /documents?mine=true` gives it: a file of each format named.
Map<String, dynamic> _ownRow(String id, String? category, List<String> formats) => {
  ..._docRow,
  'id': id,
  'category': category,
  'fileCount': formats.length,
  'files': [
    for (final (i, format) in formats.indexed) {..._fileRow, 'id': '$id-f$i', 'fileType': format, 'sortOrder': i},
  ],
};

Map<String, dynamic> _page(List<Object> rows, {bool hasNext = false, int? total, int page = 1}) => {
  'data': rows,
  'meta': {
    'page': page,
    'limit': 24,
    'total': total ?? rows.length,
    'totalPages': hasNext ? page + 1 : page,
    'hasNext': hasNext,
    'hasPrev': page > 1,
  },
};

/// A phone 390 dp wide and [height] dp tall: tall enough that a lazy list builds the whole screen.
void _view(WidgetTester tester, {double height = 4200}) {
  tester.view.physicalSize = Size(780, height * 2);
  tester.view.devicePixelRatio = 2;
  addTearDown(tester.view.reset);
}

class _Lib {
  _Lib(this.repo, {LibraryQuery? initial})
    : controller = LibraryController(repo, initial: initial ?? const LibraryQuery());

  final FakeLibrary repo;
  final LibraryController controller;
  final device = FakeLibraryDevice();
  int backs = 0;
  int bells = 0;
  int plans = 0;
  final members = <String>[];
  final shared = <(String, Uri)>[];
}

Future<_Lib> _pumpLibrary(
  WidgetTester tester, {
  FakeLibrary? repo,
  LibraryQuery? initial,
  double height = 4200,
  bool ownBell = false,
}) async {
  _view(tester, height: height);
  final lib = _Lib(repo ?? FakeLibrary(), initial: initial);
  // A fresh tree, so a second pump in one test starts its screen again.
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(
    MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: ChangeNotifierProvider.value(
        value: lib.controller,
        child: LibraryScreen(
          onBack: () => lib.backs++,
          onBell: ownBell ? () => lib.bells++ : null,
          onOpenMember: lib.members.add,
          onOpenPlans: () => lib.plans++,
          device: lib.device,
          share: (title, link) async => lib.shared.add((title, link)),
          searchDelay: const Duration(milliseconds: 50),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return lib;
}

/// A library with nothing shared yet.
class _EmptyLibrary extends FakeLibrary {
  @override
  Future<LibraryPage> documents(LibraryQuery q) async =>
      const LibraryPage(documents: [], total: 0, page: 1, hasNext: false);
}

/// A member who has shared nothing, in a library others filled (the owner's report of 15 Dec 2026).
class _NothingShared extends FakeLibrary {
  @override
  Future<LibraryPage> documents(LibraryQuery q) async {
    if (!q.mine) return super.documents(q);
    calls.add('documents:${q.page}');
    return LibraryPage(documents: const [], total: 0, page: q.page, hasNext: false);
  }

  @override
  Future<LibraryFacets> myFacets() async {
    calls.add('myFacets');
    return LibraryFacets.empty;
  }
}

/// A library whose reads of the member's own documents answer only when a test says so, in any order.
class _HeldShelf extends FakeLibrary {
  final held = <Completer<LibraryFacets>>[];

  @override
  Future<LibraryFacets> myFacets() {
    calls.add('myFacets');
    final answer = Completer<LibraryFacets>();
    held.add(answer);
    return answer.future;
  }
}

/// A shelf of [total] documents in one category named after the number, to tell answers apart.
LibraryFacets _shelf(int total) => LibraryFacets(categories: ['Shelf $total'], total: total);

/// A member who still has a document the library leaves out: one turned down while uploads were reviewed (the
/// review step went on 23 Nov 2026, and its `REJECTED` rows stayed). `GET /documents?mine=true` lists it with their
/// other documents, but the library's chips and All Resources cover only published documents, so its category
/// ("Archived Plans") and its format (Other: a drawing) are on no chip of the library's.
class _TurnedDown extends FakeLibrary {
  static const rejected = LibraryDocument(
    id: 'r1',
    title: 'Old Campus Plans',
    uploaderId: DemoLibraryRepository.meId,
    category: 'Archived Plans',
    totalSizeBytes: 4096,
    files: [
      LibraryFile(
        id: 'r1-f',
        fileName: 'campus-plans.dwg',
        mimeType: 'application/acad',
        sizeBytes: 4096,
        fileType: LibraryFileType.other,
      ),
    ],
  );

  /// Only the member's own list holds it, after their published documents (it is the oldest).
  @override
  Future<LibraryPage> documents(LibraryQuery q) async {
    final page = await super.documents(q);
    final listed =
        q.mine &&
        q.page == 1 &&
        q.search.trim().isEmpty &&
        (q.category == null || q.category == rejected.category) &&
        (q.fileType == null || q.fileType == LibraryFileType.other);
    if (!listed) return page;
    return LibraryPage(documents: [...page.documents, rejected], total: page.total + 1, page: 1, hasNext: page.hasNext);
  }

  @override
  Future<LibraryFacets> myFacets() async {
    calls.add('myFacets');
    final published = await inner.documents(const LibraryQuery(mine: true, limit: 100));
    return LibraryFacets.of([...published.documents, rejected]);
  }
}

/// A library whose rows hold the member's own category and format far along, each counted higher than the
/// member's own: the device report of 18 Dec 2026, where Text was the eighth format chip, off screen at 360 dp.
class _FarAlong extends FakeLibrary {
  static const libraryCategories = [
    'Integrated Facility Management',
    'Workplace Strategy',
    'Sustainability and ESG',
    'Health and Safety',
    'Security',
    'Corporate Real Estate',
  ];

  /// Every format in the catalogue's order, PDF (9) down to Other (2): Text (3) is the eighth chip.
  static final libraryFormats = [
    for (final (i, t) in LibraryFileType.values.indexed) FileTypeFacet(type: t, label: t.label, count: 9 - i),
  ];

  @override
  Future<List<String>> categories() async {
    calls.add('categories');
    return libraryCategories;
  }

  @override
  Future<List<FileTypeFacet>> fileTypes() async {
    calls.add('fileTypes');
    return libraryFormats;
  }

  @override
  Future<LibraryFacets> myFacets() async {
    calls.add('myFacets');
    return const LibraryFacets(
      categories: ['Integrated Facility Management', 'Corporate Real Estate'],
      fileTypes: [
        FileTypeFacet(type: LibraryFileType.spreadsheet, label: 'Spreadsheet', count: 1),
        FileTypeFacet(type: LibraryFileType.text, label: 'Text', count: 1),
      ],
      total: 2,
    );
  }
}

/// Every chip the [row]th sideways row offers (kinds, categories, formats), on screen or not.
List<String> _rowLabels(WidgetTester tester, int row) => [
  for (final chip in tester.widget<ChipRow>(find.byType(ChipRow).at(row)).children) (chip as IcrChip).label,
];

/// A format chip as the screen labels it, for comparing a row of facets.
String _facetLabel(FileTypeFacet f) => '${f.label} (${f.count})';

LibraryDocument _doc(String id, {int files = 1, String? category, String? sub, String? spec}) => LibraryDocument(
  id: id,
  title: 'Doc $id',
  uploaderId: 'u',
  category: category,
  subcategory: sub,
  specialization: spec,
  fileCount: files,
  totalSizeBytes: files * 2 * 1024 * 1024,
  files: [
    const LibraryFile(
      id: 'a',
      fileName: 'a.pdf',
      mimeType: 'application/pdf',
      sizeBytes: 2 * 1024 * 1024,
      fileType: LibraryFileType.pdf,
    ),
    if (files > 1)
      const LibraryFile(
        id: 'b',
        fileName: 'b.xlsx',
        mimeType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
        sizeBytes: 2 * 1024 * 1024,
        fileType: LibraryFileType.spreadsheet,
      ),
  ],
);

/// The chip [label] in the [row]th sideways row (kinds, categories, formats), scrolled into view: a
/// sideways list builds only what is on screen.
Future<Finder> _chip(WidgetTester tester, int row, String label) async {
  final chip = find.widgetWithText(IcrChip, label);
  if (chip.evaluate().isEmpty) {
    final scrollable = find.descendant(of: find.byType(ChipRow).at(row), matching: find.byType(Scrollable));
    // Rightwards for a chip further along the row, leftwards when the row was already scrolled past it.
    try {
      await tester.scrollUntilVisible(chip, 120, scrollable: scrollable, maxScrolls: 30);
    } on StateError {
      await tester.scrollUntilVisible(chip, -120, scrollable: scrollable, maxScrolls: 30);
    }
    await tester.pumpAndSettle();
  }
  return chip;
}

void main() {
  setUpAll(loadAppFonts);

  group('formats and words', () {
    test('a file’s format is its MIME type first, its extension second, and any image/* is an image', () {
      expect(LibraryFileType.classify('application/pdf', 'x.bin'), LibraryFileType.pdf);
      expect(LibraryFileType.classify('application/octet-stream', 'plan.XLSX'), LibraryFileType.spreadsheet);
      expect(LibraryFileType.classify('text/csv', 'a.csv'), LibraryFileType.spreadsheet);
      expect(LibraryFileType.classify('application/x-zip-compressed', 'a.zip'), LibraryFileType.archive);
      expect(LibraryFileType.classify('image/heic', 'photo'), LibraryFileType.image);
      expect(LibraryFileType.classify('application/octet-stream', 'noext'), LibraryFileType.other);
      expect(LibraryFileType.fromApi('PRESENTATION'), LibraryFileType.presentation);
      expect(LibraryFileType.fromApi('???'), LibraryFileType.other);
      expect(LibraryFileType.values.map((t) => t.label), [
        'PDF',
        'Word',
        'Spreadsheet',
        'Presentation',
        'Image',
        'Archive',
        'Text',
        'Other',
      ]);
    });

    test('the plate names the format: MIME first, a short extension next, FILE last', () {
      expect(FileGlyph.of('application/pdf', 'a.pdf').label, 'PDF');
      expect(
        FileGlyph.of('application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'a.docx').label,
        'DOCX',
      );
      expect(FileGlyph.of('application/octet-stream', 'notes.md').label, 'MD');
      expect(FileGlyph.of('application/octet-stream', 'x.thisisnotanextension').label, 'FILE');
      expect(FileGlyph.of('application/octet-stream', 'noext').label, 'FILE');
    });

    test('a card’s line names the format and size, or the pack’s files and formats', () {
      final demo = DemoLibraryRepository();
      expect(contentsLine(_doc('a', files: 1)), 'PDF · 2.0 MB');
      expect(contentsLine(_doc('b', files: 2)), '2 files · PDF, XLSX · 4.0 MB');
      expect(demo.now, DateTime.utc(2026, 10, 24, 9));
    });

    test('counts stay short and dates read on the Indian clock', () {
      expect(compactCount(980), '980');
      expect(compactCount(1290), '1,290');
      expect(compactCount(12400), '12.4k');
      expect(compactCount(10000), '10k');
      expect(compactCount(250000), '250k');
      expect(shortDate(DateTime.utc(2026, 10, 12, 20)), '13 Oct 2026');
      expect(filesLabel(1), '1 file');
      expect(documentsLabel(1), '1 document');
      expect(documentsLabel(1200), '1,200 documents');
      expect(percentLabel(0.636), '64%');
    });

    test('a document names where it is filed and the formats of its pack', () {
      final d = _doc('x', files: 2, category: 'A', sub: 'B', spec: 'C');
      expect(d.categoryPath, 'A › B › C');
      expect(_doc('y').categoryPath, isNull);
      expect(d.formats, ['PDF', 'XLSX']);
      expect(d.isPack, isTrue);
    });

    test('the query is filtered by a search, a category, a format or My uploads, not by the sort', () {
      expect(const LibraryQuery().filtered, isFalse);
      expect(const LibraryQuery().sort, LibrarySort.newest, reason: 'the list opens latest first');
      expect(LibraryQuery.defaultSort, LibrarySort.newest);
      expect(const LibraryQuery(sort: LibrarySort.az).filtered, isFalse);
      expect(const LibraryQuery(search: ' ').filtered, isFalse);
      expect(const LibraryQuery(search: 'sop').filtered, isTrue);
      expect(const LibraryQuery(category: 'x').filtered, isTrue);
      expect(const LibraryQuery(fileType: LibraryFileType.pdf).filtered, isTrue);
      expect(const LibraryQuery(mine: true).filtered, isTrue);
      expect(const LibraryQuery().copyWith(category: 'x').copyWith(clearCategory: true).category, isNull);
    });

    test('a shelf’s chips are counted as the API counts the library’s', () {
      const twoPdfs = LibraryDocument(
        id: 'p',
        title: 'Two PDFs',
        uploaderId: 'u',
        category: 'Security',
        fileCount: 2,
        files: [
          LibraryFile(
            id: 'p1',
            fileName: 'a.pdf',
            mimeType: 'application/pdf',
            sizeBytes: 1,
            fileType: LibraryFileType.pdf,
          ),
          LibraryFile(
            id: 'p2',
            fileName: 'b.pdf',
            mimeType: 'application/pdf',
            sizeBytes: 1,
            fileType: LibraryFileType.pdf,
          ),
        ],
      );
      final shelf = LibraryFacets.of([
        twoPdfs,
        _doc('n1', files: 2, category: 'Technology'),
        _doc('n2', category: 'Technology'),
        _doc('n3'),
        _doc('n2', category: 'Technology'),
      ]);
      // Most used first; a document met twice counts once; one with no category counts only in the total.
      expect(shelf.categories, ['Technology', 'Security']);
      // A document once per format it holds (two PDFs are one), in the catalogue's order.
      expect(shelf.fileTypes.map(_facetLabel), ['PDF (4)', 'Spreadsheet (1)']);
      expect(shelf.total, 4);
      // A tie keeps the order the documents came in: newest first.
      expect(LibraryFacets.of([_doc('x', category: 'B'), _doc('y', category: 'A')]).categories, ['B', 'A']);
      // The API's own count wins over the documents read.
      expect(LibraryFacets.of([_doc('x')], total: 1200).total, 1200);
      expect(LibraryFacets.empty.total, 0);
      expect(LibraryFacets.empty.fileTypes, isEmpty);
    });

    test('the kinds the website lists are the ten quick searches', () {
      expect(libraryKinds.map((k) => k.label), [
        'Insights',
        'Best Practices',
        'SOPs',
        'Checklists',
        'Policies',
        'Processes',
        'Templates',
        'Standards',
        'Research',
        'Case Studies',
      ]);
      expect(libraryKinds.firstWhere((k) => k.label == 'SOPs').term, 'SOP');
    });
  });

  group('the API mapping', () {
    TableApi api() => TableApi({
      'GET /documents': (o) => _page([_docRow, _packRow], total: 31, hasNext: true),
      'GET /documents/categories': (_) => ['Integrated Facility Management', 'Fire & Life Safety'],
      'GET /documents/file-types': (_) => [
        {'type': 'PDF', 'label': 'PDF', 'count': 5},
        {'type': 'SPREADSHEET', 'label': 'Spreadsheet', 'count': 2},
      ],
      'GET /categories/tree': (_) => [
        {
          'name': 'Corporate Real Estate',
          'level': 1,
          'children': [
            {'name': 'Real Estate Advisory', 'level': 2, 'children': <Object>[]},
          ],
        },
        {'name': 'Technology', 'level': 1, 'children': <Object>[]},
      ],
      'GET /auth/me': (_) => {'id': 'u1', 'firstName': 'Bharat', 'lastName': 'Buyer', 'email': 'b@x', 'role': 'BUYER'},
      'GET /notifications/unread-count': (_) => {'unread': 4},
    });

    test('the list is the API’s page, with each query part sent as the API names it', () async {
      final table = api();
      final repo = ApiLibraryRepository(api: table.client());
      final page = await repo.documents(
        const LibraryQuery(
          search: ' checklist ',
          category: 'Fire & Life Safety',
          fileType: LibraryFileType.spreadsheet,
          mine: true,
          sort: LibrarySort.largest,
          page: 2,
        ),
      );
      expect(table.queryOf('GET /documents'), {
        'page': 2,
        'limit': 24,
        'search': 'checklist',
        'category': 'Fire & Life Safety',
        'fileType': 'SPREADSHEET',
        'mine': 'true',
        'sortBy': 'sizeBytes',
        'sortDir': 'desc',
      });
      expect(page.total, 31);
      expect(page.hasNext, isTrue);
      await repo.documents(const LibraryQuery());
      // Latest first until the member picks another order (owner, 5 Nov 2026).
      expect(table.queryOf('GET /documents'), {'page': 1, 'limit': 24, 'sortBy': 'createdAt', 'sortDir': 'desc'});
    });

    test('a card carries the files, the counts, who shared it and where it is filed', () async {
      final repo = ApiLibraryRepository(api: api().client());
      final page = await repo.documents(const LibraryQuery());
      final d = page.documents.first;
      expect(d.title, 'FM handover checklist');
      expect(d.category, 'Integrated Facility Management');
      expect(d.subcategory, 'Handover & Commissioning');
      expect(d.specialization, isNull);
      expect(d.categoryPath, 'Integrated Facility Management › Handover & Commissioning');
      expect(d.viewCount, 40);
      expect(d.downloadCount, 12);
      expect(d.createdAt, DateTime.utc(2026, 10, 12, 4, 30));
      expect(d.uploaderId, 'u1');
      expect(d.uploader!.name, 'Priya Nambiar');
      expect(d.uploader!.title, 'Sustainability Lead');
      expect(d.uploader!.photo!.url, 'http://api.test/uploads/priya.jpg');
      final f = d.files.single;
      expect(f.fileType, LibraryFileType.pdf);
      expect(f.sizeBytes, 2457600);
      expect(f.downloadCount, 12);
      expect(f.isImage, isFalse);
      final pack = page.documents.last;
      expect(pack.isPack, isTrue);
      expect(pack.files.map((f) => f.glyph.label), ['PDF', 'XLSX']);
      expect(pack.description, isNull);
      expect(pack.category, isNull);
      expect(pack.uploader!.photo, isNull);
    });

    test('the chips are the categories in use, and the formats with how many documents each', () async {
      final repo = ApiLibraryRepository(api: api().client());
      expect(await repo.categories(), ['Integrated Facility Management', 'Fire & Life Safety']);
      final types = await repo.fileTypes();
      expect(types.map((t) => t.type), [LibraryFileType.pdf, LibraryFileType.spreadsheet]);
      expect(types.map((t) => t.count), [5, 2]);
      expect(types.last.label, 'Spreadsheet');
    });

    test('My uploads is a count read through ?mine=true, and zero signed out', () async {
      final table = api();
      table.routes['GET /documents'] = (o) =>
          o.queryParameters['mine'] == 'true' ? _page([_docRow], total: 7) : _page([]);
      expect(await ApiLibraryRepository(api: table.client()).myUploadCount(), 7);
      expect(table.queryOf('GET /documents'), {'mine': 'true', 'limit': 1});
      table.routes['GET /documents'] = (_) => (401, '{"message":"Unauthorized"}');
      expect(await ApiLibraryRepository(api: table.client()).myUploadCount(), 0);
    });

    test(
      'My Contributions’ chips are the member’s own documents, read 100 at a time, newest first, to the last page',
      () async {
        final table = api();
        table.routes['GET /documents'] = (o) => o.queryParameters['page'] == 1
            ? _page(
                [
                  _ownRow('a', 'Fire & Life Safety', ['PDF', 'SPREADSHEET']),
                  _ownRow('b', 'Security', ['PDF', 'PDF']),
                ],
                total: 4,
                hasNext: true,
              )
            : _page(
                [
                  _ownRow('c', 'Security', ['WORD']),
                  // A page moved by an upload repeats a document: it still counts once.
                  _ownRow('b', 'Security', ['PDF', 'PDF']),
                  _ownRow('d', null, ['IMAGE']),
                ],
                total: 4,
                page: 2,
              );
        final shelf = await ApiLibraryRepository(api: table.client()).myFacets();
        expect(
          [for (final r in table.requests) r.queryParameters],
          [
            {'mine': 'true', 'page': 1, 'limit': 100, 'sortBy': 'createdAt', 'sortDir': 'desc'},
            {'mine': 'true', 'page': 2, 'limit': 100, 'sortBy': 'createdAt', 'sortDir': 'desc'},
          ],
        );
        // Most used first: Security holds b and c, though Fire & Life Safety came first.
        expect(shelf.categories, ['Security', 'Fire & Life Safety']);
        // A document once per format it holds (b's two PDFs are one), in the catalogue's order.
        expect(
          [for (final f in shelf.fileTypes) (f.type, f.label, f.count)],
          [
            (LibraryFileType.pdf, 'PDF', 2),
            (LibraryFileType.word, 'Word', 1),
            (LibraryFileType.spreadsheet, 'Spreadsheet', 1),
            (LibraryFileType.image, 'Image', 1),
          ],
        );
        expect(shelf.total, 4);
      },
    );

    test('the member’s documents are read ten pages at most, and their count stays the API’s', () async {
      final table = api();
      table.routes['GET /documents'] = (o) {
        final page = o.queryParameters['page'] as int;
        return _page(
          [
            _ownRow('p$page', 'Security', ['PDF']),
          ],
          total: 5000,
          hasNext: true,
          page: page,
        );
      };
      final shelf = await ApiLibraryRepository(api: table.client()).myFacets();
      expect(table.count('GET /documents'), ApiLibraryRepository.myFacetsMaxPages);
      expect(ApiLibraryRepository.myFacetsMaxPages, 10);
      expect(table.queryOf('GET /documents')['page'], 10);
      expect(shelf.total, 5000);
      expect(shelf.categories, ['Security']);
      expect(shelf.fileTypes.map(_facetLabel), ['PDF (10)']);
    });

    test('signed out there is no shelf: a 401, or the empty page the API gives a visitor', () async {
      final table = api()..routes['GET /documents'] = (_) => (401, '{"message":"Unauthorized"}');
      final repo = ApiLibraryRepository(api: table.client());
      final ended = await repo.myFacets();
      expect(ended.total, 0);
      expect(ended.categories, isEmpty);
      expect(ended.fileTypes, isEmpty);
      table.routes['GET /documents'] = (_) => _page([]);
      final visitor = await repo.myFacets();
      expect(visitor.total, 0);
      expect(visitor.categories, isEmpty);
      expect(visitor.fileTypes, isEmpty);
      // Any other failure is the API's error, so the list keeps the chips it had.
      table.routes['GET /documents'] = (_) => (500, '{"message":"Server down"}');
      await expectLater(repo.myFacets(), throwsA(isA<ApiError>().having((e) => e.statusCode, 'status', 500)));
    });

    test('a document is found by id by reading the library (the API has no GET /documents/:id)', () async {
      final table = api();
      table.routes['GET /documents'] = (o) {
        final page = o.queryParameters['page'] as int;
        return page == 1 ? _page([_docRow], hasNext: true) : _page([_packRow], page: 2);
      };
      final repo = ApiLibraryRepository(api: table.client());
      expect((await repo.document('d2')).title, 'Vendor SLA pack');
      expect(table.count('GET /documents'), 2);
      expect(table.queryOf('GET /documents')['limit'], 100);
      await expectLater(
        repo.document('gone'),
        throwsA(
          isA<ApiError>()
              .having((e) => e.statusCode, 'status', 404)
              .having((e) => e.message, 'message', contains('no longer in the library')),
        ),
      );
    });

    test('the taxonomy is three levels of names; the viewer is who the API says is signed in', () async {
      final repo = ApiLibraryRepository(api: api().client());
      final tree = await repo.taxonomy();
      expect(tree.map((n) => n.label), ['Corporate Real Estate', 'Technology']);
      expect(tree.first.children.single.label, 'Real Estate Advisory');
      final v = await repo.viewer();
      expect(v!.id, 'u1');
      expect(v.isAdmin, isFalse);
      expect(await repo.unreadNotifications(), 4);
      final table = api()..routes['GET /auth/me'] = (_) => (401, '{"message":"Unauthorized"}');
      expect(await ApiLibraryRepository(api: table.client()).viewer(), isNull);
      expect(const LibraryViewer(id: 'a', isAdmin: true).mayChange(_doc('x')), isTrue);
    });

    test(
      'a file is read with the member’s session by id, always as the viewer’s read (preview=true), never a download',
      () async {
        final table = api();
        table.routes['GET /documents/d1/download'] = (_) => utf8.encode('%PDF bytes');
        final repo = ApiLibraryRepository(api: table.client());
        final doc = (await repo.documents(const LibraryQuery())).documents.first;
        final read = await repo.previewFile(doc, doc.files.first);
        expect(table.queryOf('GET /documents/d1/download'), {'fileId': 'f1', 'preview': 'true'});
        expect(read.bytes, utf8.encode('%PDF bytes'));
        expect(read.fileName, 'FM handover checklist.pdf');
        expect(read.mimeType, 'application/pdf');
      },
    );

    test('a refusal on a download is the API’s own sentence, decoded from the bytes it arrived as', () async {
      final table = api();
      table.routes['GET /documents/d1/download'] = (_) =>
          (403, '{"message":"Your plan does not include this document.","statusCode":403}');
      final repo = ApiLibraryRepository(api: table.client());
      final doc = (await repo.documents(const LibraryQuery())).documents.first;
      await expectLater(
        repo.previewFile(doc, doc.files.first),
        throwsA(
          isA<ApiError>()
              .having((e) => e.statusCode, 'status', 403)
              .having((e) => e.message, 'message', 'Your plan does not include this document.'),
        ),
      );
      table.routes['GET /documents/d1/download'] = (_) => (401, '{"message":"Unauthorized"}');
      await expectLater(
        repo.previewFile(doc, doc.files.first),
        throwsA(
          isA<ApiError>()
              .having((e) => e.statusCode, 'status', 401)
              .having((e) => e.message, 'message', 'Unauthorized'),
        ),
      );
      table.routes['GET /documents/d1/download'] = (_) => (500, 'not json');
      await expectLater(
        repo.previewFile(doc, doc.files.first),
        throwsA(
          isA<ApiError>()
              .having((e) => e.statusCode, 'status', 500)
              .having((e) => e.message, 'message', contains('Something went wrong')),
        ),
      );
    });

    test('the view counter is POST /documents/:id/view', () async {
      final table = api()..routes['POST /documents/d1/view'] = (_) => {'viewCount': 41};
      expect(await ApiLibraryRepository(api: table.client()).recordView('d1'), 41);
    });

    test('an upload is multipart to /uploads with the document-hub purpose, under the file’s name and type', () async {
      final table = api()
        ..routes['POST /uploads'] = (_) => {
          'url': '/uploads/abc.pdf',
          'name': 'Plan.pdf',
          'size': 3,
          'mimeType': 'application/pdf',
        };
      final repo = ApiLibraryRepository(api: table.client());
      final progress = <double>[];
      final stored = await repo.upload(
        PickedFile(name: 'Plan.pdf', bytes: Uint8List.fromList([1, 2, 3])),
        onProgress: progress.add,
      );
      expect(table.queryOf('POST /uploads'), {'purpose': 'document-hub'});
      final form = table.lastOf('POST /uploads').data as FormData;
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'Plan.pdf');
      expect(form.files.single.value.contentType.toString(), 'application/pdf');
      expect(stored.url, '/uploads/abc.pdf');
      expect(stored.toJson(), {
        'fileUrl': '/uploads/abc.pdf',
        'fileName': 'Plan.pdf',
        'mimeType': 'application/pdf',
        'sizeBytes': 3,
      });
      expect(ApiLibraryRepository.mimeForName('a.JPG'), 'image/jpeg');
      expect(ApiLibraryRepository.mimeForName('a.exe'), isNull);
    });

    test('filing a document sends the title, the three levels and the stored files, in order', () async {
      final table = api()..routes['POST /documents'] = (_) => _docRow;
      final repo = ApiLibraryRepository(api: table.client());
      final doc = await repo.create(
        const DocumentDraft(title: 'T', description: 'D', category: 'C', subcategory: 'S', specialization: 'P'),
        const [
          StoredFile(url: '/uploads/a.pdf', name: 'a.pdf', size: 10, mimeType: 'application/pdf'),
          StoredFile(url: '/uploads/b.xlsx', name: 'b.xlsx', size: 20, mimeType: 'application/vnd.ms-excel'),
        ],
      );
      expect(doc.id, 'd1');
      expect(table.lastOf('POST /documents').data, {
        'title': 'T',
        'description': 'D',
        'category': 'C',
        'subcategory': 'S',
        'specialization': 'P',
        'files': [
          {'fileUrl': '/uploads/a.pdf', 'fileName': 'a.pdf', 'mimeType': 'application/pdf', 'sizeBytes': 10},
          {'fileUrl': '/uploads/b.xlsx', 'fileName': 'b.xlsx', 'mimeType': 'application/vnd.ms-excel', 'sizeBytes': 20},
        ],
      });
      await repo.create(const DocumentDraft(title: 'Only'), const [
        StoredFile(url: '/uploads/a.pdf', name: 'a.pdf', size: 1, mimeType: 'application/pdf'),
      ]);
      expect((table.lastOf('POST /documents').data as Map).keys, containsAll(['title', 'files']));
      expect((table.lastOf('POST /documents').data as Map).containsKey('description'), isFalse);
    });

    test('adding files, dropping one, deleting and reporting are the API’s routes and bodies', () async {
      final table = api();
      table.routes['POST /documents/d1/files'] = (_) => _packRow;
      table.routes['DELETE /documents/d1/files/f2'] = (_) => {'success': true};
      table.routes['DELETE /documents/d1'] = (_) => {'success': true};
      table.routes['POST /documents/d1/report'] = (_) => {'id': 'r1', 'status': 'PENDING'};
      final repo = ApiLibraryRepository(api: table.client());
      expect(
        (await repo.addFiles('d1', const [
          StoredFile(url: '/uploads/z.pdf', name: 'z.pdf', size: 5, mimeType: 'application/pdf'),
        ])).fileCount,
        2,
      );
      expect((table.lastOf('POST /documents/d1/files').data as Map)['files'], hasLength(1));
      await repo.removeFile('d1', 'f2');
      await repo.delete('d1');
      await repo.report('d1', DocumentReportReason.brokenFile, note: '  page 3 is blank ');
      expect(table.lastOf('POST /documents/d1/report').data, {'reason': 'BROKEN_FILE', 'note': 'page 3 is blank'});
      await repo.report('d1', DocumentReportReason.spam);
      expect(table.lastOf('POST /documents/d1/report').data, {'reason': 'SPAM'});
      expect(table.calls, containsAll(['DELETE /documents/d1/files/f2', 'DELETE /documents/d1']));
    });

    test('the report reasons are the API’s six, worded as the website words them', () {
      expect(DocumentReportReason.values.map((r) => r.api), [
        'COPYRIGHT',
        'INAPPROPRIATE',
        'MISLEADING',
        'SPAM',
        'BROKEN_FILE',
        'OTHER',
      ]);
      expect(DocumentReportReason.copyright.label, 'Copyright or Confidential Material');
      expect(DocumentReportReason.other.label, 'Something Else');
    });
  });

  group('the list’s controller', () {
    Future<LibraryController> started([FakeLibrary? repo, LibraryQuery? initial]) async {
      final c = LibraryController(repo ?? FakeLibrary(), initial: initial ?? const LibraryQuery());
      await c.start();
      return c;
    }

    test('it reads the first page, the chips’ facets, the member’s own count and the bell', () async {
      final repo = FakeLibrary(unread: 2);
      final c = await started(repo);
      expect(c.documents, hasLength(12));
      expect(c.total, 12);
      expect(c.libraryTotal, 12);
      expect(c.categories, hasLength(5));
      expect(c.fileTypes.map((f) => f.type), [
        LibraryFileType.pdf,
        LibraryFileType.word,
        LibraryFileType.spreadsheet,
        LibraryFileType.presentation,
        LibraryFileType.image,
        LibraryFileType.archive,
        LibraryFileType.text,
      ]);
      expect(c.myUploads, 3);
      // The member's count comes with their own chips, in one read.
      expect(repo.count('myFacets'), 1);
      expect(repo.count('myUploadCount'), 0);
      expect(c.viewer!.id, DemoLibraryRepository.meId);
      expect(c.unread, 2);
      // Latest first (owner, 5 Nov 2026), where the website opens on most downloaded.
      expect(c.documents.first.id, 'd9');
      expect(c.documents.first.title, 'Chiller Plant Room Walk-down');
    });

    test('each filter is a query the API runs, and the first page is read again', () async {
      final repo = FakeLibrary();
      final c = await started(repo);
      c.setCategory('Technology');
      await Future<void>.delayed(Duration.zero);
      expect(c.documents.map((d) => d.id).toSet(), {'d6', 'd8'});
      expect(c.total, 2);
      c.setFileType(LibraryFileType.pdf);
      await Future<void>.delayed(Duration.zero);
      expect(c.documents.map((d) => d.id), ['d8']);
      c.setFileType(null);
      c.setCategory(null);
      c.setMine(true);
      await Future<void>.delayed(Duration.zero);
      expect(c.documents.map((d) => d.id).toSet(), {'d3', 'd5', 'd9'});
      c.setMine(false);
      c.setSort(LibrarySort.az);
      await Future<void>.delayed(Duration.zero);
      expect(c.documents.first.title, 'BRSR Core Reporting Guide for Facility Teams');
      c.setSort(LibrarySort.newest);
      await Future<void>.delayed(Duration.zero);
      expect(c.documents.first.id, 'd9');
      c.setSort(LibrarySort.views);
      await Future<void>.delayed(Duration.zero);
      expect(c.documents.first.id, 'd3');
      c.setSort(LibrarySort.largest);
      await Future<void>.delayed(Duration.zero);
      expect(c.documents.first.id, 'd5');
      c.setSearch('  lease ');
      await Future<void>.delayed(Duration.zero);
      expect(c.query.search, 'lease');
      expect(c.documents.map((d) => d.id), ['d5']);
      // The library's own size is the unfiltered total, kept while a filter is on.
      expect(c.libraryTotal, 12);
      expect(c.filtered, isTrue);
      c.clearFilters();
      await Future<void>.delayed(Duration.zero);
      expect(c.filtered, isFalse);
      expect(c.documents, hasLength(12));
      expect(c.query.sort, LibrarySort.largest, reason: 'the sort stays: it is not a filter');
    });

    test('a kind chip is a quick search; the same chip again takes it out', () async {
      final c = await started();
      final sops = libraryKinds.firstWhere((k) => k.label == 'SOPs');
      c.toggleKind(sops);
      await Future<void>.delayed(Duration.zero);
      expect(c.query.search, 'SOP');
      expect(c.activeKind, sops);
      expect(c.documents.map((d) => d.id), ['d2']);
      c.toggleKind(sops);
      await Future<void>.delayed(Duration.zero);
      expect(c.activeKind, isNull);
      expect(c.documents, hasLength(12));
      c.setSearch('something else');
      expect(c.activeKind, isNull);
    });

    test('Show more reads the next page and appends it, once each document', () async {
      final repo = FakeLibrary();
      final c = await started(repo, const LibraryQuery(limit: 5));
      expect(c.documents, hasLength(5));
      expect(c.hasNext, isTrue);
      await c.loadMore();
      expect(c.documents, hasLength(10));
      expect(c.query.page, 2);
      await c.loadMore();
      expect(c.documents, hasLength(12));
      expect(c.hasNext, isFalse);
      expect(c.documents.map((d) => d.id).toSet(), hasLength(12));
      await c.loadMore();
      expect(repo.count('documents'), 3);
    });

    test(
      'a failed read keeps the sentence until a refresh reads again; a failed Show more keeps what was read',
      () async {
        final repo = FakeLibrary()..failures['documents'] = ApiError('Library is down', statusCode: 500);
        final c = await started(repo);
        expect(c.documents, isEmpty);
        expect(c.error, 'Library is down');
        repo.failures.clear();
        await c.refresh();
        expect(c.error, isNull);
        expect(c.documents, hasLength(12));

        final more = await started(FakeLibrary(), const LibraryQuery(limit: 5));
        (more.repository as FakeLibrary).failures['documents:2'] = ApiError('Try later', statusCode: 500);
        await more.loadMore();
        expect(more.moreError, 'Try later');
        expect(more.documents, hasLength(5));
      },
    );

    test('a stale answer is dropped: the last query wins', () async {
      final repo = FakeLibrary();
      final c = await started(repo);
      c.setSearch('lease');
      c.setSearch('chiller');
      await Future<void>.delayed(const Duration(milliseconds: 10));
      expect(c.query.search, 'chiller');
      expect(c.documents.map((d) => d.id), ['d9']);
    });

    test('a change made on a document’s page reaches the list; a delete takes it out and counts down', () async {
      final repo = FakeLibrary();
      final c = await started(repo);
      final d = c.documents.firstWhere((d) => d.id == 'd1');
      c.documentChanged(d.copyWith(viewCount: 999));
      expect(c.documents.firstWhere((x) => x.id == 'd1').viewCount, 999);
      // Deleted on its page (the page deletes, then tells the list).
      await repo.inner.delete('d3');
      c.documentRemoved('d3');
      expect(c.documents.any((x) => x.id == 'd3'), isFalse);
      expect(c.total, 11);
      expect(c.libraryTotal, 11);
      expect(c.myUploads, 2);
      // Someone else's document (a SUPER_ADMIN may delete any) leaves the member's own count alone.
      await repo.inner.delete('d1');
      c.documentRemoved('d1');
      expect(c.total, 10);
      expect(c.myUploads, 2);
      await Future<void>.delayed(Duration.zero);
      expect(c.myUploads, 2, reason: 'the read that follows agrees');
    });

    test('a document shared reads the list and the facets again', () async {
      final repo = FakeLibrary();
      final c = await started(repo);
      await repo.inner.create(const DocumentDraft(title: 'New one', category: 'Brand new category'), const [
        StoredFile(url: '/uploads/n.pdf', name: 'n.pdf', size: 10, mimeType: 'application/pdf'),
      ]);
      await c.documentAdded();
      expect(c.documents, hasLength(13));
      expect(c.categories, contains('Brand new category'));
      expect(c.myUploads, 4);
      expect(c.libraryTotal, 13);
    });

    test('My Contributions turns the chips to the member’s own documents; All Resources keeps the library’s', () async {
      final repo = FakeLibrary();
      final c = await started(repo);
      // All Resources: the whole library's chips, exactly as before.
      expect(c.chipCategories, same(c.categories));
      expect(c.categoryCount, 5);
      expect(c.chipFileTypes, same(c.fileTypes));
      expect(c.showCategoryChips && c.showFileTypeChips, isTrue);
      // The member's own shelf was read with the rest: d9 and d3 in IFM, d5 in CRE; d5 holds a PDF and two
      // spreadsheets, d3 a spreadsheet, d9 a picture.
      expect(c.myFacets.categories, ['Integrated Facility Management', 'Corporate Real Estate']);
      expect(c.myFacets.fileTypes.map(_facetLabel), ['PDF (1)', 'Spreadsheet (2)', 'Image (1)']);

      c.setMine(true);
      expect(c.chipCategories, ['Integrated Facility Management', 'Corporate Real Estate']);
      expect(c.categoryCount, 2);
      expect(c.chipFileTypes.map(_facetLabel), ['PDF (1)', 'Spreadsheet (2)', 'Image (1)']);
      expect(c.showCategoryChips && c.showFileTypeChips, isTrue);
      await Future<void>.delayed(Duration.zero);
      expect(c.documents.map((d) => d.id).toSet(), {'d3', 'd5', 'd9'});

      // A selected format or category the member has none of leads its row, at 0, so it can be turned off.
      c.setFileType(LibraryFileType.presentation);
      expect(c.chipFileTypes.map(_facetLabel), ['Presentation (0)', 'PDF (1)', 'Spreadsheet (2)', 'Image (1)']);
      c.setCategory('Security');
      expect(c.chipCategories, ['Security', 'Integrated Facility Management', 'Corporate Real Estate']);
      expect(c.categoryCount, 2, reason: 'the member has two categories; Security is only selected');
      // One they hold stays where it is.
      c.setFileType(LibraryFileType.image);
      expect(c.chipFileTypes.map(_facetLabel), ['PDF (1)', 'Spreadsheet (2)', 'Image (1)']);

      // Back in All Resources both stay selected and lead the library's rows once, the format at the library's count
      // (carried over, 18 Dec 2026: further along they were out of sight).
      c.setMine(false);
      expect(c.chipCategories, ['Security', ...c.categories.where((x) => x != 'Security')]);
      expect(c.categoryCount, 5);
      final image = c.fileTypes.firstWhere((f) => f.type == LibraryFileType.image);
      expect(c.chipFileTypes, [image, ...c.fileTypes.where((f) => f != image)]);
      expect(repo.count('myFacets'), 1, reason: 'switching reads nothing more');
    });

    test('a member who has shared nothing gets no chips in My Contributions, unless one is selected', () async {
      final c = await started(_NothingShared(), const LibraryQuery(mine: true));
      expect(c.documents, isEmpty);
      expect(c.sharedNothing, isTrue);
      expect(c.myUploads, 0);
      expect(c.showCategoryChips, isFalse);
      expect(c.showFileTypeChips, isFalse);
      expect(c.categoryCount, 0);
      expect(c.categories, hasLength(5), reason: 'the library itself is full');
      c.setFileType(LibraryFileType.pdf);
      expect(c.showFileTypeChips, isTrue);
      expect(c.showCategoryChips, isFalse);
      expect(c.chipFileTypes.map(_facetLabel), ['PDF (0)']);
      c.setMine(false);
      expect(c.showCategoryChips && c.showFileTypeChips, isTrue);
      expect(c.categoryCount, 5);
      expect(c.chipFileTypes.firstWhere((f) => f.type == LibraryFileType.pdf).count, 5);
    });

    test(
      'a chip picked in My Contributions that the library’s chips lack leads its row back in All Resources',
      () async {
        final c = await started(_TurnedDown(), const LibraryQuery(mine: true));
        expect(c.chipCategories, ['Integrated Facility Management', 'Corporate Real Estate', 'Archived Plans']);
        expect(c.chipFileTypes.map(_facetLabel), ['PDF (1)', 'Spreadsheet (2)', 'Image (1)', 'Other (1)']);
        expect(c.categories, isNot(contains('Archived Plans')), reason: 'no published document is filed there');
        expect(c.fileTypes.map((f) => f.type), isNot(contains(LibraryFileType.other)));
        c.setCategory('Archived Plans');
        c.setFileType(LibraryFileType.other);
        await Future<void>.delayed(Duration.zero);
        expect(c.documents.map((d) => d.id), ['r1']);

        // Switching keeps both, as on the website; each leads its row, the format at 0, so neither is out of sight.
        c.setMine(false);
        expect(c.query.category, 'Archived Plans');
        expect(c.query.fileType, LibraryFileType.other);
        expect(c.chipCategories, ['Archived Plans', ...c.categories]);
        expect(c.categoryCount, 5, reason: 'the library has five categories; Archived Plans is only selected');
        expect(c.chipFileTypes.map(_facetLabel), ['Other (0)', ...c.fileTypes.map(_facetLabel)]);
        await Future<void>.delayed(Duration.zero);
        expect(c.documents, isEmpty, reason: 'All Resources lists no turned-down document');

        // Turned off, the rows are the library's own again.
        c.setCategory(null);
        c.setFileType(null);
        expect(c.chipCategories, same(c.categories));
        expect(c.chipFileTypes, same(c.fileTypes));
      },
    );

    test(
      'a chip picked in My Contributions that the library’s row holds further along leads it in All Resources',
      () async {
        final c = await started(_FarAlong(), const LibraryQuery(mine: true));
        expect(c.chipCategories, ['Integrated Facility Management', 'Corporate Real Estate']);
        expect(c.chipFileTypes.map(_facetLabel), ['Spreadsheet (1)', 'Text (1)']);
        expect(c.categories.indexOf('Corporate Real Estate'), greaterThan(0));
        expect(c.fileTypes.indexWhere((f) => f.type == LibraryFileType.text), greaterThan(0));
        // Tapped in the row on screen, each stays where it is.
        c.setCategory('Corporate Real Estate');
        c.setFileType(LibraryFileType.text);
        expect(c.chipCategories, ['Integrated Facility Management', 'Corporate Real Estate']);
        expect(c.chipFileTypes.map(_facetLabel), ['Spreadsheet (1)', 'Text (1)']);

        // Switched, each leads the library's row once, the format at the library's count.
        c.setMine(false);
        expect(c.query.category, 'Corporate Real Estate');
        expect(c.query.fileType, LibraryFileType.text);
        expect(c.chipCategories, [
          'Corporate Real Estate',
          'Integrated Facility Management',
          'Workplace Strategy',
          'Sustainability and ESG',
          'Health and Safety',
          'Security',
        ]);
        expect(c.categoryCount, 6);
        expect(c.chipFileTypes.map(_facetLabel), [
          'Text (3)',
          'PDF (9)',
          'Word (8)',
          'Spreadsheet (7)',
          'Presentation (6)',
          'Image (5)',
          'Archive (4)',
          'Other (2)',
        ]);

        // Another format picked: that row is the library's own again; the category row still leads with its chip.
        c.setFileType(LibraryFileType.pdf);
        expect(c.chipFileTypes, same(c.fileTypes));
        expect(c.chipCategories.first, 'Corporate Real Estate');
        c.setCategory('Security');
        expect(c.chipCategories, same(c.categories));

        // Carried the other way too, and cleared: both rows in their own order.
        c.setFileType(LibraryFileType.text);
        c.setMine(true);
        expect(c.chipFileTypes.map(_facetLabel), ['Text (1)', 'Spreadsheet (1)']);
        expect(c.chipCategories, ['Security', 'Integrated Facility Management', 'Corporate Real Estate']);
        c.clearFilters();
        expect(c.chipCategories, same(c.categories));
        expect(c.chipFileTypes, same(c.fileTypes));

        // A selection the list opens with leads its row as well: no chip of it was tapped there.
        final opened = await started(
          _FarAlong(),
          const LibraryQuery(category: 'Security', fileType: LibraryFileType.text),
        );
        expect(opened.chipCategories.first, 'Security');
        expect(opened.chipCategories, hasLength(6));
        expect(opened.chipFileTypes.map(_facetLabel).first, 'Text (3)');
        expect(opened.chipFileTypes, hasLength(8));
      },
    );

    test('the member’s chips are read again after an upload, a deletion and a file that changes a format', () async {
      final repo = FakeLibrary();
      final c = await started(repo, const LibraryQuery(mine: true));
      await repo.inner.create(const DocumentDraft(title: 'Night rounds', category: 'Security'), const [
        StoredFile(
          url: '/uploads/n.docx',
          name: 'n.docx',
          size: 10,
          mimeType: 'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        ),
      ]);
      await c.documentAdded();
      expect(repo.count('myFacets'), 2);
      expect(c.myUploads, 4);
      expect(c.documents, hasLength(4));
      expect(c.chipCategories, ['Integrated Facility Management', 'Security', 'Corporate Real Estate']);
      expect(c.chipFileTypes.map(_facetLabel), ['PDF (1)', 'Word (1)', 'Spreadsheet (2)', 'Image (1)']);

      // Deleted on its page: the count drops at once, the chips when the read answers.
      await repo.inner.delete('d9');
      c.documentRemoved('d9');
      expect(c.myUploads, 3);
      await Future<void>.delayed(Duration.zero);
      expect(repo.count('myFacets'), 3);
      expect(c.chipFileTypes.map(_facetLabel), ['PDF (1)', 'Word (1)', 'Spreadsheet (2)']);
      expect(c.chipCategories, ['Security', 'Integrated Facility Management', 'Corporate Real Estate']);

      // A view or a download changes no format, so nothing is read; a file that brings one in is.
      final d3 = c.documents.firstWhere((d) => d.id == 'd3');
      c.documentChanged(d3.copyWith(viewCount: d3.viewCount + 1));
      await Future<void>.delayed(Duration.zero);
      expect(repo.count('myFacets'), 3);
      final added = await repo.inner.addFiles('d3', const [
        StoredFile(
          url: '/uploads/p.pptx',
          name: 'p.pptx',
          size: 5,
          mimeType: 'application/vnd.openxmlformats-officedocument.presentationml.presentation',
        ),
      ]);
      c.documentChanged(added);
      await Future<void>.delayed(Duration.zero);
      expect(repo.count('myFacets'), 4);
      expect(c.chipFileTypes.map(_facetLabel), ['PDF (1)', 'Word (1)', 'Spreadsheet (2)', 'Presentation (1)']);
    });

    test(
      'an answer about the member’s documents never replaces a newer one, and a failed read keeps the last',
      () async {
        final repo = _HeldShelf();
        final c = LibraryController(repo, initial: const LibraryQuery(mine: true));
        final starting = c.start();
        await Future<void>.delayed(Duration.zero);
        final refreshing = c.refresh();
        await Future<void>.delayed(Duration.zero);
        expect(repo.held, hasLength(2));
        // The newer read answers first; the older one, landing after it, is dropped.
        repo.held[1].complete(_shelf(2));
        await refreshing;
        expect(c.myUploads, 2);
        repo.held[0].complete(_shelf(9));
        await starting;
        expect(c.myUploads, 2);
        expect(c.chipCategories, ['Shelf 2']);

        // A failed read keeps the last answer.
        final failing = c.refresh();
        await Future<void>.delayed(Duration.zero);
        repo.held[2].completeError(ApiError('Server down', statusCode: 500));
        await failing;
        expect(c.myUploads, 2);
        expect(c.chipCategories, ['Shelf 2']);

        // A read asked before a deletion made here describes the shelf before it: dropped too.
        final before = c.refresh();
        await Future<void>.delayed(Duration.zero);
        c.documentRemoved('d9');
        expect(c.myUploads, 1, reason: 'd9 was the member’s: their count drops at once');
        expect(repo.held, hasLength(5));
        repo.held[3].complete(_shelf(2));
        await before;
        expect(c.myUploads, 1);
        repo.held[4].complete(_shelf(1));
        await Future<void>.delayed(Duration.zero);
        expect(c.myUploads, 1);
        expect(c.chipCategories, ['Shelf 1']);

        // An answer that lands after the list has gone tells no one.
        final last = c.refresh();
        await Future<void>.delayed(Duration.zero);
        c.dispose();
        repo.held[5].complete(_shelf(7));
        await last;
      },
    );
  });

  group('the Digital Library screen', () {
    testWidgets('draws the kinds, the chips and a card per document, as the API gave them', (tester) async {
      await _pumpLibrary(tester);
      expect(find.text('Digital Library'), findsOneWidget);
      // No figures over the list (owner, 12 Nov 2026).
      expect(find.byKey(const ValueKey('stat-documents')), findsNothing);
      expect(find.text('Documents'), findsOneWidget); // the list's heading
      expect(find.text('Browse by Kind'), findsOneWidget);
      for (final k in libraryKinds.take(3)) {
        expect(find.text(k.label), findsOneWidget);
      }
      expect(find.text('All Categories (5)'), findsOneWidget);
      expect(find.text('All Formats'), findsOneWidget);
      expect(find.text('PDF (5)'), findsOneWidget);
      expect(find.text('12 documents'), findsOneWidget);
      expect(find.byType(DocumentCard), findsNWidgets(12));
      expect(find.text('FM Handover Checklist: New Building Takeover'), findsOneWidget);
      // The pack's card names its files and formats; the member's own cards say so.
      expect(find.text('3 files · XLSX, PDF · 541 KB'), findsOneWidget);
      expect(find.text('YOURS'), findsNothing, reason: 'no chip on own cards (owner, 12 Nov 2026)');
      // The website's toolbar: the search box with Upload beside it; no second Upload further down.
      expect(find.text('Upload Resource'), findsOneWidget);
      expect(find.text('Share what you know'), findsNothing);
    });

    testWidgets('the search box is the first thing under the title bar, above the chips', (tester) async {
      await _pumpLibrary(tester, height: 700);
      final search = tester.getTopLeft(find.byType(CommunitySearchField)).dy;
      expect(search, lessThan(100), reason: 'in the first screenful of a phone, not below the figures');
      expect(search, lessThan(tester.getTopLeft(find.text('Browse by Kind')).dy));
      // Upload sits on the same row, to its right.
      final upload = find.byKey(const ValueKey('library-upload'));
      expect(tester.getCenter(upload).dy, closeTo(tester.getCenter(find.byType(CommunitySearchField)).dy, 1));
      expect(tester.getTopLeft(upload).dx, greaterThan(tester.getTopRight(find.byType(CommunitySearchField)).dx));
      expect(find.text('Search documents'), findsOneWidget);
    });

    testWidgets('the list opens newest first, and the sliders glyph carries no dot until another order is chosen', (
      tester,
    ) async {
      final lib = await _pumpLibrary(tester);
      expect(lib.controller.query.sort, LibrarySort.newest);
      final dates = [for (final d in lib.controller.documents) d.createdAt ?? DateTime(1970)];
      expect([...dates]..sort((a, b) => b.compareTo(a)), dates, reason: 'latest first');
      bool dot() => tester.widget<CommunitySearchField>(find.byType(CommunitySearchField)).filtersActive;
      expect(dot(), isFalse, reason: 'the opening order is not a filter');
      // Another order lights the dot; going back to newest puts it out.
      lib.controller.setSort(LibrarySort.downloads);
      await tester.pumpAndSettle();
      expect(dot(), isTrue);
      lib.controller.setSort(LibraryQuery.defaultSort);
      await tester.pumpAndSettle();
      expect(dot(), isFalse);
    });

    testWidgets('a failed read leaves the search box in place, so the search can be tried again', (tester) async {
      final repo = FakeLibrary()..failures['documents'] = ApiError('Server down', statusCode: 500);
      await _pumpLibrary(tester, repo: repo);
      expect(find.text("Unable to Load the Library"), findsOneWidget);
      expect(find.byType(CommunitySearchField), findsOneWidget);
      expect(find.byKey(const ValueKey('library-upload')), findsOneWidget);
    });

    testWidgets('Back and the bell', (tester) async {
      final lib = await _pumpLibrary(tester);
      await tester.tap(find.byIcon(Symbols.arrow_back));
      expect(lib.backs, 1);
      await tester.tap(find.byIcon(LucideIcons.bell));
      expect(lib.device.opened.last, AppConfig.sitePage('/notifications'));

      final own = await _pumpLibrary(tester, ownBell: true);
      await tester.tap(find.byIcon(LucideIcons.bell));
      expect(own.bells, 1);
      expect(own.device.opened, isEmpty);
    });

    testWidgets('the bell wears its dot while something is unread', (tester) async {
      await _pumpLibrary(tester, repo: FakeLibrary(unread: 3));
      expect(find.bySemanticsLabel('Notifications, 3 unread'), findsOneWidget);
    });

    testWidgets(
      'the search runs on a pause, narrows the cards, says when nothing matches, and Clear filters brings them back',
      (tester) async {
        final lib = await _pumpLibrary(tester);
        await tester.enterText(find.byType(TextField), 'lease');
        await tester.pump(const Duration(milliseconds: 10));
        // Typing waits for a pause: nothing was asked yet.
        expect(lib.repo.calls.where((c) => c.startsWith('documents')).length, 1);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.pumpAndSettle();
        expect(find.byType(DocumentCard), findsOneWidget);
        expect(find.text('1 document'), findsOneWidget);
        expect(find.text('Clear Filters'), findsOneWidget);

        await tester.enterText(find.byType(TextField), 'zzzz');
        await tester.pump(const Duration(milliseconds: 100));
        await tester.pumpAndSettle();
        expect(find.text('No Documents Match'), findsOneWidget);
        await tester.tap(find.text('Clear Filters').last);
        await tester.pumpAndSettle();
        expect(find.byType(DocumentCard), findsNWidgets(12));
        expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
      },
    );

    testWidgets('the search asks the API for exactly what was typed, newest first, and its x clears it', (
      tester,
    ) async {
      final lib = await _pumpLibrary(tester);
      await tester.enterText(find.byType(TextField), '  checklist ');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      // The query the controller holds is the one the API is sent (trimmed; the order stays newest first).
      expect(lib.controller.query.search, 'checklist');
      expect(lib.controller.query.sort, LibrarySort.newest);
      expect(lib.repo.calls.where((c) => c.startsWith('documents')).length, 2);
      expect(find.byType(DocumentCard), findsNWidgets(2));
      await tester.tap(find.byTooltip('Clear Search'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
      expect(lib.controller.query.search, isEmpty);
      expect(find.byType(DocumentCard), findsNWidgets(12));
    });

    testWidgets('a kind chip types its word into the box and searches; the same chip takes it out', (tester) async {
      await _pumpLibrary(tester);
      await tester.tap(await _chip(tester, 0, 'Checklists'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, 'Checklist');
      expect(find.byType(DocumentCard), findsNWidgets(2));
      await tester.tap(await _chip(tester, 0, 'Checklists'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
      expect(find.byType(DocumentCard), findsNWidgets(12));
    });

    testWidgets('a category chip and a format chip narrow the cards; again, or All, widens', (tester) async {
      await _pumpLibrary(tester);
      await tester.tap(await _chip(tester, 1, 'Technology'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(2));
      await tester.tap(await _chip(tester, 2, 'PDF (5)'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsOneWidget);
      expect(find.text('Energy Intensity Case Study: A 12,000-seat Campus'), findsOneWidget);
      await tester.tap(await _chip(tester, 2, 'PDF (5)'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(2));
      await tester.tap(await _chip(tester, 1, 'All Categories (5)'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(12));
      await tester.tap(await _chip(tester, 2, 'Image (1)'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsOneWidget);
      await tester.tap(await _chip(tester, 2, 'All Formats'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(12));
    });

    testWidgets(
      'the sliders glyph opens the sorts and All Resources / My Contributions; each acts and Reset undoes them',
      (tester) async {
        final lib = await _pumpLibrary(tester);
        await tester.tap(find.bySemanticsLabel('Sort and filter documents'));
        await tester.pumpAndSettle();
        for (final label in ['Newest', 'Most Downloaded', 'Most Viewed', 'A to Z', 'Largest']) {
          expect(find.text(label), findsOneWidget);
        }
        await tester.tap(find.text('A to Z'));
        await tester.pumpAndSettle();
        expect(lib.controller.query.sort, LibrarySort.az);
        expect(find.text('All Resources'), findsOneWidget);
        // The sheet's choice, over the My Contributions tile behind it.
        await tester.tap(find.text('My Contributions').last);
        await tester.pumpAndSettle();
        expect(lib.controller.query.mine, isTrue);
        await tester.tap(find.text('Show Documents'));
        await tester.pumpAndSettle();
        expect(find.byType(DocumentCard), findsNWidgets(3));
        expect(find.text('My Contributions'), findsWidgets);
        expect(
          tester.widget<DocumentCard>(find.byType(DocumentCard).first).document.title,
          'Chiller Plant Room Walk-down',
        );

        await tester.tap(find.bySemanticsLabel('Sort and filter documents'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Reset'));
        await tester.pumpAndSettle();
        expect(lib.controller.query.sort, LibrarySort.newest, reason: 'Reset goes back to latest first');
        expect(lib.controller.query.mine, isFalse);
        expect(find.byType(DocumentCard), findsNWidgets(12));
      },
    );

    testWidgets('Show more documents appends the next page', (tester) async {
      final lib = await _pumpLibrary(tester, initial: const LibraryQuery(limit: 5));
      expect(find.byType(DocumentCard), findsNWidgets(5));
      await tester.tap(find.text('View More'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(10));
      await tester.tap(find.text('View More'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(12));
      expect(find.text('View More'), findsNothing);
      expect(lib.repo.count('documents'), greaterThanOrEqualTo(3));
    });

    testWidgets('a card opens the document’s page', (tester) async {
      await _pumpLibrary(tester);
      await tester.tap(find.text('Visitor Management Policy'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentScreen), findsOneWidget);
      expect(find.text('Document'), findsOneWidget);
      expect(find.text('visitor-management-policy.txt'), findsOneWidget);
    });

    testWidgets('Upload opens the form, and a document shared there is in the list when it closes', (tester) async {
      final lib = await _pumpLibrary(tester);
      lib.device.picks.add([pickedFile('Night rounds.pdf', size: 2048)]);
      await tester.tap(find.text('Upload Resource').first);
      await tester.pumpAndSettle();
      expect(find.byType(UploadDocumentScreen), findsOneWidget);
      await tester.tap(find.text('Select Files'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Type a category, sub-category or specialization'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Security').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CommunityButton, 'Upload'));
      await tester.pumpAndSettle();
      expect(find.byType(UploadDocumentScreen), findsNothing);
      expect(find.text('“Night rounds” was added to the library.'), findsOneWidget);
      expect(lib.repo.calls, containsAll(['upload:Night rounds.pdf', 'create:Night rounds']));
      expect(find.text('13 documents'), findsOneWidget);
      expect(find.text('Night rounds'), findsOneWidget);
    });

    testWidgets('the empty library offers the first upload, which opens the same form', (tester) async {
      final lib = await _pumpLibrary(tester, repo: _EmptyLibrary());
      expect(find.text('Start Building Your Library'), findsOneWidget);
      await tester.tap(find.text('Upload Your First Resource'));
      await tester.pumpAndSettle();
      expect(find.byType(UploadDocumentScreen), findsOneWidget);
      expect(lib.backs, 0);
    });

    testWidgets(
      'a search with no match says so and Clear filters brings the library back; in My Contributions a chip that '
      'leaves out all of the member’s documents says nothing matches and stays to be turned off',
      (tester) async {
        final lib = await _pumpLibrary(tester, initial: const LibraryQuery(search: 'no such thing'));
        expect(find.text('No Documents Match'), findsOneWidget);
        await tester.tap(find.text('Clear Filters').last);
        await tester.pumpAndSettle();
        expect(find.byType(DocumentCard), findsNWidgets(12));
        expect(lib.controller.filtered, isFalse);

        // The member shared three documents, none of them under Security.
        final mine = await _pumpLibrary(
          tester,
          repo: FakeLibrary(),
          initial: const LibraryQuery(mine: true, category: 'Security'),
        );
        expect(find.text('No Documents Match'), findsOneWidget);
        expect(find.text('Try another word, or clear a filter.'), findsOneWidget);
        expect(find.textContaining("You haven't shared a document yet"), findsNothing);
        expect(_rowLabels(tester, 1), [
          'All Categories (2)',
          'Security',
          'Integrated Facility Management',
          'Corporate Real Estate',
        ]);
        expect(tester.widget<IcrChip>(find.widgetWithText(IcrChip, 'Security')).tone, ChipTone.primary);
        expect(mine.controller.query.mine, isTrue);
        await tester.tap(find.widgetWithText(IcrChip, 'Security'));
        await tester.pumpAndSettle();
        expect(find.byType(DocumentCard), findsNWidgets(3));
        expect(_rowLabels(tester, 1), [
          'All Categories (2)',
          'Integrated Facility Management',
          'Corporate Real Estate',
        ]);
      },
    );

    testWidgets('My Contributions with nothing shared shows no one else’s numbers and asks for the first upload', (
      tester,
    ) async {
      // The owner's report (15 Dec 2026): no uploads, yet "All Categories (6)", "PDF (3)"… over the empty list.
      final lib = await _pumpLibrary(tester, repo: _NothingShared());
      // All Resources keeps the whole library's chips.
      expect(_rowLabels(tester, 1).first, 'All Categories (5)');
      expect(_rowLabels(tester, 2), contains('PDF (5)'));
      await tester.tap(find.bySemanticsLabel('Sort and filter documents'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('My Contributions').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Show Documents'));
      await tester.pumpAndSettle();
      expect(lib.controller.query.mine, isTrue);
      // Only the kinds' row is left: no category or format chip, so no number.
      expect(find.byType(ChipRow), findsOneWidget);
      expect(find.text('Browse by Kind'), findsOneWidget);
      expect(find.textContaining('All Categories'), findsNothing);
      expect(find.text('All Formats'), findsNothing);
      expect(find.byWidgetPredicate((w) => w is IcrChip && RegExp(r'\(\d+\)').hasMatch(w.label)), findsNothing);
      expect(find.text('Start Building Your Library'), findsOneWidget);
      expect(
        find.text("You haven't shared a document yet. Share a checklist, a template or a case study."),
        findsOneWidget,
      );
      expect(find.text('No Documents Match'), findsNothing);
      // A search finds nothing of theirs either: still the first upload, since they have shared nothing.
      await tester.enterText(find.byType(TextField), 'checklist');
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpAndSettle();
      expect(find.text('Start Building Your Library'), findsOneWidget);
      await tester.tap(find.text('Upload Your First Resource'));
      await tester.pumpAndSettle();
      expect(find.byType(UploadDocumentScreen), findsOneWidget);
    });

    testWidgets(
      'My Contributions draws none of the library’s chips while the member’s own read is on its way, nor when it fails',
      (tester) async {
        // Every other read has answered; the member's own documents have not.
        final held = _HeldShelf();
        final lib = await _pumpLibrary(tester, repo: held, initial: const LibraryQuery(mine: true));
        expect(held.held, hasLength(1));
        expect(lib.controller.categories, hasLength(5), reason: 'the library’s chips are in, and not drawn');
        expect(find.byType(DocumentCard), findsNWidgets(3));
        expect(find.byType(ChipRow), findsOneWidget, reason: 'only the kinds');
        expect(find.textContaining('All Categories'), findsNothing);
        expect(find.text('All Formats'), findsNothing);
        expect(find.byWidgetPredicate((w) => w is IcrChip && RegExp(r'\(\d+\)').hasMatch(w.label)), findsNothing);
        held.held.single.complete(await held.inner.myFacets());
        await tester.pumpAndSettle();
        expect(_rowLabels(tester, 1), [
          'All Categories (2)',
          'Integrated Facility Management',
          'Corporate Real Estate',
        ]);
        expect(_rowLabels(tester, 2), ['All Formats', 'PDF (1)', 'Spreadsheet (2)', 'Image (1)']);

        // Failed on start: no rows either, while the member's documents are listed; the next read draws them.
        final failing = FakeLibrary()..failures['myFacets'] = ApiError('Server down', statusCode: 500);
        final again = await _pumpLibrary(tester, repo: failing, initial: const LibraryQuery(mine: true));
        expect(failing.count('myFacets'), 1);
        expect(find.byType(DocumentCard), findsNWidgets(3));
        expect(find.byType(ChipRow), findsOneWidget, reason: 'only the kinds');
        expect(find.textContaining('All Categories'), findsNothing);
        expect(find.text('All Formats'), findsNothing);
        expect(find.byWidgetPredicate((w) => w is IcrChip && RegExp(r'\(\d+\)').hasMatch(w.label)), findsNothing);
        failing.failures.clear();
        await again.controller.refresh();
        await tester.pumpAndSettle();
        expect(_rowLabels(tester, 1), [
          'All Categories (2)',
          'Integrated Facility Management',
          'Corporate Real Estate',
        ]);
        expect(_rowLabels(tester, 2), ['All Formats', 'PDF (1)', 'Spreadsheet (2)', 'Image (1)']);
      },
    );

    testWidgets('My Contributions shows only the member’s own categories and formats, each with their count', (
      tester,
    ) async {
      await _pumpLibrary(tester, initial: const LibraryQuery(mine: true));
      expect(find.byType(DocumentCard), findsNWidgets(3));
      expect(_rowLabels(tester, 1), ['All Categories (2)', 'Integrated Facility Management', 'Corporate Real Estate']);
      expect(_rowLabels(tester, 2), ['All Formats', 'PDF (1)', 'Spreadsheet (2)', 'Image (1)']);
      await tester.tap(await _chip(tester, 2, 'Spreadsheet (2)'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(2));
      // Built but past the right edge of a phone: the row scrolls it into view first.
      final realEstate = await _chip(tester, 1, 'Corporate Real Estate');
      await tester.ensureVisible(realEstate);
      await tester.pumpAndSettle();
      await tester.tap(realEstate);
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsOneWidget);
      expect(find.text('Lease Audit Workbook: Template and Worked Example'), findsOneWidget);
    });

    testWidgets('a selected format the member has none of stays in sight at 0, and turning it off brings theirs back', (
      tester,
    ) async {
      await _pumpLibrary(tester, initial: const LibraryQuery(mine: true, fileType: LibraryFileType.presentation));
      expect(_rowLabels(tester, 2), ['All Formats', 'Presentation (0)', 'PDF (1)', 'Spreadsheet (2)', 'Image (1)']);
      final chip = find.widgetWithText(IcrChip, 'Presentation (0)');
      expect(tester.widget<IcrChip>(chip).tone, ChipTone.primary);
      expect(tester.getTopRight(chip).dx, lessThan(390), reason: 'in sight without scrolling the row');
      expect(find.text('No Documents Match'), findsOneWidget);
      expect(find.text('Try another word, or clear a filter.'), findsOneWidget);
      await tester.tap(chip);
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(3));
      expect(_rowLabels(tester, 2), ['All Formats', 'PDF (1)', 'Spreadsheet (2)', 'Image (1)']);
    });

    testWidgets(
      'a chip picked in My Contributions stays selected and in sight back in All Resources, where it can be turned off',
      (tester) async {
        final lib = await _pumpLibrary(tester, repo: _TurnedDown(), initial: const LibraryQuery(mine: true));
        expect(_rowLabels(tester, 1), [
          'All Categories (3)',
          'Integrated Facility Management',
          'Corporate Real Estate',
          'Archived Plans',
        ]);
        // Both sit past the right edge of a phone: each row is scrolled to its chip first.
        for (final (row, label) in [(1, 'Archived Plans'), (2, 'Other (1)')]) {
          final chip = await _chip(tester, row, label);
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }
        expect(find.byType(DocumentCard), findsOneWidget);
        expect(find.text('Old Campus Plans'), findsOneWidget);

        await tester.tap(find.bySemanticsLabel('Sort and filter documents'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All Resources'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show Documents'));
        await tester.pumpAndSettle();
        final c = lib.controller;
        expect(c.query.mine, isFalse);
        expect(_rowLabels(tester, 1), ['All Categories (5)', 'Archived Plans', ...c.categories]);
        expect(_rowLabels(tester, 2), ['All Formats', 'Other (0)', ...c.fileTypes.map(_facetLabel)]);
        for (final label in ['Archived Plans', 'Other (0)']) {
          final chip = find.widgetWithText(IcrChip, label);
          expect(tester.widget<IcrChip>(chip).tone, ChipTone.primary);
          // In sight without scrolling: each row starts again from its beginning in the other view.
          expect(tester.getTopLeft(chip).dx, greaterThanOrEqualTo(0), reason: '$label in sight');
          expect(tester.getTopRight(chip).dx, lessThanOrEqualTo(390), reason: '$label in sight');
        }
        expect(find.text('No Documents Match'), findsOneWidget);

        await tester.tap(find.widgetWithText(IcrChip, 'Archived Plans'));
        await tester.pumpAndSettle();
        await tester.tap(find.widgetWithText(IcrChip, 'Other (0)'));
        await tester.pumpAndSettle();
        expect(_rowLabels(tester, 1), ['All Categories (5)', ...c.categories]);
        expect(_rowLabels(tester, 2), ['All Formats', ...c.fileTypes.map(_facetLabel)]);
        expect(find.byType(DocumentCard), findsNWidgets(12));
      },
    );

    testWidgets(
      'a chip picked in My Contributions that the library’s row holds further along is lit and in sight in All Resources',
      (tester) async {
        final lib = await _pumpLibrary(tester, repo: _FarAlong(), initial: const LibraryQuery(mine: true));
        for (final (row, label) in [(1, 'Corporate Real Estate'), (2, 'Text (1)')]) {
          final chip = await _chip(tester, row, label);
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }
        expect(lib.controller.query.category, 'Corporate Real Estate');
        expect(lib.controller.query.fileType, LibraryFileType.text);

        await tester.tap(find.bySemanticsLabel('Sort and filter documents'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('All Resources'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Show Documents'));
        await tester.pumpAndSettle();
        expect(lib.controller.query.mine, isFalse);
        expect(_rowLabels(tester, 1), [
          'All Categories (6)',
          'Corporate Real Estate',
          ..._FarAlong.libraryCategories.where((c) => c != 'Corporate Real Estate'),
        ]);
        expect(_rowLabels(tester, 2), [
          'All Formats',
          'Text (3)',
          ..._FarAlong.libraryFormats.where((f) => f.type != LibraryFileType.text).map(_facetLabel),
        ]);
        expect(tester.widget<IcrChip>(find.widgetWithText(IcrChip, 'All Formats')).tone, ChipTone.outlined);
        for (final label in ['Corporate Real Estate', 'Text (3)']) {
          final chip = find.widgetWithText(IcrChip, label);
          expect(chip, findsOneWidget, reason: '$label built, so on screen');
          expect(tester.widget<IcrChip>(chip).tone, ChipTone.primary);
          expect(tester.getTopLeft(chip).dx, greaterThanOrEqualTo(0), reason: '$label in sight');
          expect(tester.getTopRight(chip).dx, lessThanOrEqualTo(390), reason: '$label in sight');
        }

        // Another format tapped: it stays where it is and the row is the library's own again.
        await tester.tap(find.widgetWithText(IcrChip, 'PDF (9)'));
        await tester.pumpAndSettle();
        expect(lib.controller.query.fileType, LibraryFileType.pdf);
        expect(_rowLabels(tester, 2), ['All Formats', ..._FarAlong.libraryFormats.map(_facetLabel)]);
        expect(_rowLabels(tester, 1)[1], 'Corporate Real Estate', reason: 'the category row keeps its lit chip first');
      },
    );

    testWidgets('in My Contributions the chips follow an upload and a deletion', (tester) async {
      final lib = await _pumpLibrary(tester, initial: const LibraryQuery(mine: true));
      expect(_rowLabels(tester, 2), ['All Formats', 'PDF (1)', 'Spreadsheet (2)', 'Image (1)']);
      lib.device.picks.add([pickedFile('Night rounds.docx', size: 2048)]);
      await tester.tap(find.text('Upload Resource').first);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Select Files'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Type a category, sub-category or specialization'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Security').last);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(CommunityButton, 'Upload'));
      await tester.pumpAndSettle();
      expect(find.byType(UploadDocumentScreen), findsNothing);
      expect(find.byType(DocumentCard), findsNWidgets(4));
      expect(_rowLabels(tester, 1), [
        'All Categories (3)',
        'Integrated Facility Management',
        'Security',
        'Corporate Real Estate',
      ]);
      expect(_rowLabels(tester, 2), ['All Formats', 'PDF (1)', 'Word (1)', 'Spreadsheet (2)', 'Image (1)']);

      // The member's picture (d9) deleted on its page: its format leaves the chips.
      await tester.tap(find.text('Chiller Plant Room Walk-down'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delete'));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentScreen), findsNothing);
      expect(find.byType(DocumentCard), findsNWidgets(3));
      expect(_rowLabels(tester, 2), ['All Formats', 'PDF (1)', 'Word (1)', 'Spreadsheet (2)']);
      expect(_rowLabels(tester, 1), [
        'All Categories (3)',
        'Security',
        'Integrated Facility Management',
        'Corporate Real Estate',
      ]);
      expect(lib.repo.count('myFacets'), 3, reason: 'on start, after the upload and after the deletion');
    });

    testWidgets('a failed read offers Try again, which reads again', (tester) async {
      final repo = FakeLibrary()..failures['documents'] = ApiError('Server down', statusCode: 500);
      await _pumpLibrary(tester, repo: repo);
      expect(find.text("Unable to Load the Library"), findsOneWidget);
      expect(find.text('Server down'), findsOneWidget);
      repo.failures.clear();
      await tester.tap(find.text('Try Again'));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(12));
    });

    testWidgets('while the first read is on its way there is a spinner and no cards', (tester) async {
      _view(tester);
      final repo = FakeLibrary();
      final gate = Completer<void>();
      repo.gate = gate.future;
      final controller = LibraryController(repo);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: ChangeNotifierProvider.value(
            value: controller,
            child: LibraryScreen(onBack: () {}),
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      expect(find.byType(DocumentCard), findsNothing);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.byType(DocumentCard), findsNWidgets(12));
    });

    testWidgets('pulling down reads the library, the chips and the bell again', (tester) async {
      final lib = await _pumpLibrary(tester, height: 800);
      expect(lib.repo.count('documents'), 1);
      lib.repo.unread = 2;
      await tester.fling(find.byType(ListView).first, const Offset(0, 300), 1000);
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(lib.repo.count('documents'), 2);
      expect(lib.repo.count('categories'), 2);
      expect(lib.repo.count('myFacets'), 2, reason: 'the member’s own chips too');
      expect(lib.controller.unread, 2);
    });

    testWidgets('a document deleted on its page leaves the list behind it', (tester) async {
      final lib = await _pumpLibrary(tester);
      await tester.tap(find.text('Chiller Plant Room Walk-down'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Delete'));
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Delete')));
      await tester.pumpAndSettle();
      expect(find.byType(DocumentScreen), findsNothing);
      expect(find.text('Chiller Plant Room Walk-down'), findsNothing);
      expect(find.text('11 documents'), findsOneWidget);
      expect(lib.repo.calls, contains('delete:d9'));
    });
  });
}
