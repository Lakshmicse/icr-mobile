import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:icr_mobile/features/mentorship/widgets/filtered_by_row.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_filter_sheet.dart';

import 'helpers/fonts.dart';
import 'mentor_directory_fakes.dart';

/// Find Mentors' Filters sheet as the website's filter column (`FilterSidebar.tsx`): its eight sections in order, what
/// each sends, and the "Filtered By" chips they leave.
void main() {
  setUpAll(loadAppFonts);

  final sheet = find.byType(MentorFilterSheet);
  Finder inSheet(Finder f) => find.descendant(of: sheet, matching: f);

  Future<void> openSheet(WidgetTester tester) async {
    await tester.tap(find.byKey(const ValueKey('filters-chip')));
    await tester.pumpAndSettle();
    expect(sheet, findsOneWidget);
  }

  /// Taps something in the sheet, scrolling it into view first.
  Future<void> tapInSheet(WidgetTester tester, Finder target) async {
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  Future<void> showMentors(WidgetTester tester) async {
    await tester.tap(inSheet(find.text('Show Mentors')));
    await tester.pumpAndSettle();
  }

  /// Whether a choice chip of the sheet is on (the chip says so to a screen reader).
  bool isLit(WidgetTester tester, Finder chip) =>
      tester.widget<Semantics>(find.descendant(of: chip, matching: find.byType(Semantics)).first).properties.selected ==
      true;

  List<String> filteredBy(WidgetTester tester) => [
    for (final f in activeMentorFilters((tester.widget(find.byType(FilteredByRow)) as FilteredByRow).filters)) f.label,
  ];

  testWidgets('the sheet holds the website\'s sections, in its order and in Title Case, and no Free Slot', (
    tester,
  ) async {
    await pumpDirectory(tester, RecordingDirectory(), SiteCalls());
    await openSheet(tester);
    const headings = [
      'Top Mentors',
      'Mentorship Offered To',
      'Budget (Per Month)',
      'Experience',
      'Companies',
      'Certifications',
      'Mentoring Format',
      'Language',
    ];
    for (final h in headings) {
      expect(inSheet(find.text(h)), findsOneWidget, reason: h);
    }
    // The sheet's words in the order it lays them out, top to bottom: the headings come in the website's order.
    final words = [for (final t in tester.widgetList<Text>(inSheet(find.byType(Text)))) t.data];
    expect(words.where(headings.contains).toList(), headings);
    expect(find.textContaining('Free Slot'), findsNothing);
    // The website's words on the choices.
    for (final words in [
      'Anyone',
      'Early Career',
      'People Leader',
      'Free Programme',
      'Under ₹10,000',
      'Under ₹25,000',
      'Under ₹50,000',
      'Any',
      '5+ Years',
      '10+ Years',
      '15+ Years',
      'Any Format',
      'Video Call',
      'Phone',
      'In Person',
      'Chat',
      'English',
      'Hindi',
    ]) {
      expect(inSheet(find.text(words)), findsWidgets, reason: words);
    }
  });

  testWidgets('Mentorship Offered To and Language are left out when no mentor names one', (tester) async {
    await pumpDirectory(
      tester,
      RecordingDirectory(
        facetsAnswer: const MentorFacets(
          competencies: [MentorCategory(label: 'Facility Management', count: 3)],
          companies: [MentorCategory(label: 'CBRE', count: 2)],
          certifications: [MentorCategory(label: 'LEED AP', count: 1)],
        ),
      ),
      SiteCalls(),
    );
    await openSheet(tester);
    expect(inSheet(find.text('Mentorship Offered To')), findsNothing);
    expect(inSheet(find.text('Language')), findsNothing);
    expect(inSheet(find.text('Budget (Per Month)')), findsOneWidget);
    expect(inSheet(find.text('Mentoring Format')), findsOneWidget);
  });

  testWidgets('every pick reaches the search after Show Mentors, and Filtered By follows the website\'s order', (
    tester,
  ) async {
    final repo = RecordingDirectory();
    await pumpDirectory(tester, repo, SiteCalls());
    final before = repo.searches.length;
    await openSheet(tester);

    await tapInSheet(tester, find.byKey(const ValueKey('filter-top')));
    await tapInSheet(tester, find.byKey(const ValueKey('filter-audience-PEOPLE_LEADER')));
    await tapInSheet(tester, find.byKey(const ValueKey('filter-budget-under25k')));
    await tapInSheet(tester, find.byKey(const ValueKey('filter-experience-10')));
    await tapInSheet(tester, find.byKey(const ValueKey('filter-company-JLL')));
    await tapInSheet(tester, find.byKey(const ValueKey('filter-company-CBRE')));
    final cert = find.byKey(const ValueKey('filter-certification-field'));
    await tester.ensureVisible(cert);
    await tester.enterText(find.descendant(of: cert, matching: find.byType(TextField)), 'leed');
    await tester.pumpAndSettle();
    await tapInSheet(tester, find.byKey(const ValueKey('filter-certification-suggestion-LEED AP')));
    await tapInSheet(tester, find.byKey(const ValueKey('filter-mode-VIDEO')));
    await tapInSheet(tester, find.byKey(const ValueKey('filter-language-Hindi')));
    // Nothing is searched until Show Mentors.
    expect(repo.searches.length, before);
    await showMentors(tester);

    expect(repo.searches.length, before + 1);
    final f = repo.last;
    expect(f.topOnly, isTrue);
    expect(f.audience, 'PEOPLE_LEADER');
    expect(f.maxPlanPaisa, 2500000);
    expect(f.freeOnly, isFalse);
    expect(f.minExperience, 10);
    expect(f.companies, ['JLL', 'CBRE']);
    expect(f.certifications, ['LEED AP']);
    expect(f.mode, 'VIDEO');
    expect(f.language, 'Hindi');
    expect(f.availableOnly, isFalse);

    expect(filteredBy(tester), [
      'Top Mentors',
      'People Leader',
      'Under ₹25,000',
      'Exp: 10+ Yrs',
      'Company: JLL',
      'Company: CBRE',
      'LEED AP',
      'Video Call',
      'Hindi',
    ]);
    for (final label in ['Top Mentors', 'People Leader', 'Company: CBRE', 'LEED AP', 'Video Call']) {
      expect(find.text(label), findsWidgets, reason: label);
    }
    expect(find.text('Filters (9)'), findsOneWidget);
    expect(find.byKey(const ValueKey('filtered-by-company')), findsOneWidget);
    expect(find.byKey(const ValueKey('filtered-by-company-1')), findsOneWidget);
  });

  testWidgets('taking one company off keeps the other', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(tester, repo, SiteCalls(), filters: const MentorFilters(companies: ['CBRE', 'JLL']));
    expect(find.text('Filters (2)'), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('filtered-by-company')));
    await tester.pumpAndSettle();
    expect(repo.last.companies, ['JLL']);
    expect(find.text('Company: CBRE'), findsNothing);
    expect(find.text('Company: JLL'), findsOneWidget);
    expect(find.text('Filters (1)'), findsOneWidget);
  });

  testWidgets('one budget at a time, and the lit one, tapped again, lifts it', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(tester, repo, SiteCalls());
    await openSheet(tester);
    Finder band(String id) => find.byKey(ValueKey('filter-budget-$id'));
    bool lit(String id) => isLit(tester, band(id));

    await tapInSheet(tester, band('free'));
    expect(lit('free'), isTrue);
    await tapInSheet(tester, band('under10k'));
    expect(lit('under10k'), isTrue);
    expect(lit('free'), isFalse);
    await tapInSheet(tester, band('under10k'));
    expect(lit('under10k'), isFalse);
    await tapInSheet(tester, band('free'));
    await showMentors(tester);
    expect(repo.last.freeOnly, isTrue);
    expect(repo.last.maxPlanPaisa, isNull);
    expect(find.text('Free Programme'), findsOneWidget);
  });

  testWidgets('a link\'s odd budget lights no band but shows in Filtered By', (tester) async {
    await pumpDirectory(tester, RecordingDirectory(), SiteCalls(), filters: const MentorFilters(maxPlanPaisa: 1500000));
    expect(find.text('Under ₹15,000'), findsOneWidget);
    await openSheet(tester);
    for (final id in ['free', 'under10k', 'under25k', 'under50k']) {
      expect(isLit(tester, find.byKey(ValueKey('filter-budget-$id'))), isFalse, reason: id);
    }
  });

  testWidgets('Clear Filters takes every filter off and keeps the words and the sort', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(
      tester,
      repo,
      SiteCalls(),
      filters: const MentorFilters(
        search: 'chiller',
        sort: MentorSort.createdAt,
        topOnly: true,
        companies: ['CBRE'],
        certifications: ['PMP'],
        mode: 'PHONE',
        language: 'English',
        city: 'Pune',
      ),
    );
    expect(find.text('Filters (6)'), findsOneWidget);
    await openSheet(tester);
    await tester.tap(inSheet(find.text('Clear Filters')));
    await tester.pumpAndSettle();
    expect(repo.last.count, 0);
    expect(repo.last.search, 'chiller');
    expect(repo.last.sort, MentorSort.createdAt);
    expect(find.text('Filters'), findsOneWidget);
  });

  testWidgets('a company typed into Companies is added, once', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(tester, repo, SiteCalls());
    await openSheet(tester);
    final field = find.descendant(
      of: find.byKey(const ValueKey('filter-company-field')),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, '  Colliers  ');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    // Its tick row joins the facet's four, ticked.
    expect(find.byKey(const ValueKey('filter-company-Colliers')), findsOneWidget);
    await tester.enterText(field, 'colliers');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    // The facet's top four have tick rows; the fifth does not.
    for (final name in ['CBRE', 'JLL', 'Arup', 'Infosys']) {
      expect(find.byKey(ValueKey('filter-company-$name')), findsOneWidget, reason: name);
    }
    expect(find.byKey(const ValueKey('filter-company-Cushman & Wakefield')), findsNothing);
    await showMentors(tester);
    expect(repo.last.companies, ['Colliers']);
    expect(find.text('Company: Colliers'), findsOneWidget);
  });

  // The website's Companies field takes a typed name when the field is left (`autoSelect`), so a name typed and never
  // confirmed with Done is still searched.
  testWidgets('a company typed but not confirmed is still searched by Show Mentors', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(tester, repo, SiteCalls());
    await openSheet(tester);
    final field = find.descendant(
      of: find.byKey(const ValueKey('filter-company-field')),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Colliers');
    await tester.pump();
    await showMentors(tester);
    expect(repo.last.companies, ['Colliers']);
    expect(find.text('Company: Colliers'), findsOneWidget);
  });

  testWidgets('a typed company already chosen is not added twice by Show Mentors', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(tester, repo, SiteCalls(), filters: const MentorFilters(companies: ['CBRE']));
    await openSheet(tester);
    final field = find.descendant(
      of: find.byKey(const ValueKey('filter-company-field')),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, ' cbre ');
    await tester.pump();
    await showMentors(tester);
    expect(repo.last.companies, ['CBRE']);
  });

  testWidgets('a typed company is taken when the field is left', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(tester, repo, SiteCalls());
    await openSheet(tester);
    final field = find.descendant(
      of: find.byKey(const ValueKey('filter-company-field')),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, 'Colliers');
    await tester.pump();
    // Focus moves on (here: nowhere), as the website's blur.
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filter-company-Colliers')), findsOneWidget);
    final input = tester.widget<TextField>(field);
    expect(input.controller!.text, isEmpty);
  });

  testWidgets('Certifications suggests from the facets only', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(tester, repo, SiteCalls());
    await openSheet(tester);
    final field = find.descendant(
      of: find.byKey(const ValueKey('filter-certification-field')),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(field);
    await tester.enterText(field, 'p');
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filter-certification-suggestion-PMP')), findsOneWidget);
    expect(find.byKey(const ValueKey('filter-certification-suggestion-LEED AP')), findsOneWidget); // "AP"
    expect(find.byKey(const ValueKey('filter-certification-suggestion-BIM')), findsNothing);

    // Words no certification holds suggest nothing, and Done adds nothing.
    await tester.enterText(field, 'Six Sigma');
    await tester.pumpAndSettle();
    expect(
      find.byWidgetPredicate(
        (w) => w.key is ValueKey<String> && (w.key! as ValueKey<String>).value.startsWith('filter-certification-sugg'),
      ),
      findsNothing,
    );
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    // Done on words a certification holds takes the first suggestion; the chip then takes it off again.
    await tester.enterText(field, 'bim');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('filter-certification-BIM')), findsOneWidget);
    await tester.enterText(field, 'pmp');
    await tester.pumpAndSettle();
    await tapInSheet(tester, find.byKey(const ValueKey('filter-certification-suggestion-PMP')));
    await tapInSheet(tester, find.byKey(const ValueKey('filter-certification-BIM')));
    expect(find.byKey(const ValueKey('filter-certification-BIM')), findsNothing);
    await showMentors(tester);
    expect(repo.last.certifications, ['PMP']);
  });

  testWidgets('a link opens the screen on its filters, counted and shown', (tester) async {
    final repo = RecordingDirectory();
    await pumpDirectory(
      tester,
      repo,
      SiteCalls(),
      filters: MentorFilters.fromQuery({
        'top': '1',
        'for': 'EARLY_CAREER',
        'free': '1',
        'company': 'CBRE,JLL',
        'mode': 'CHAT',
        'sort': 'createdAt',
      }),
    );
    expect(repo.searches.first.companies, ['CBRE', 'JLL']);
    expect(repo.searches.first.sort, MentorSort.createdAt);
    expect(find.text('Filters (6)'), findsOneWidget);
    expect(filteredBy(tester), [
      'Top Mentors',
      'Early Career',
      'Free Programme',
      'Company: CBRE',
      'Company: JLL',
      'Chat',
    ]);
    expect(find.text('Newest'), findsOneWidget);
  });
}
