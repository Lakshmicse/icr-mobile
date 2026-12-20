import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/mentorship/mentor_saves.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_card.dart';

import 'helpers/fonts.dart';
import 'mentor_directory_fakes.dart';

/// How Find Mentors reads its pages and its hearts: a budget page the API emptied after reading it is passed over to
/// the pages that match (the website's list carries on by `hasNext` under its empty state), and the saved mentors are
/// read again for every first page, so a save or unsave made elsewhere shows.
void main() {
  setUpAll(loadAppFonts);

  const budget = MentorFilters(maxPlanPaisa: 1000000);
  const asha = Mentor(id: 'asha', name: 'Asha Rao', role: 'Facilities Lead @ CBRE');
  const ravi = Mentor(id: 'ravi', name: 'Ravi Menon', role: 'Energy Manager @ JLL');

  MentorPage page(List<Mentor> mentors, {required bool more}) => MentorPage(mentors: mentors, total: 48, hasMore: more);

  group('pages a budget emptied', () {
    testWidgets('an empty first page is passed over to the page that matches', (tester) async {
      final repo = RecordingDirectory(
        pageAnswer: (_, p) => p == 1 ? page(const [], more: true) : page([asha], more: false),
      );
      await pumpDirectory(tester, repo, SiteCalls(), filters: budget);
      expect(repo.pages, [1, 2]);
      expect(find.text('Asha Rao'), findsOneWidget);
      expect(find.byType(MentorCard), findsOneWidget);
      expect(find.text('No Matching Mentors'), findsNothing);
      expect(repo.searches.every((f) => f.maxPlanPaisa == 1000000), isTrue);
    });

    testWidgets('No Matching Mentors only once the pages run out', (tester) async {
      final repo = RecordingDirectory(pageAnswer: (_, p) => page(const [], more: p < 3));
      await pumpDirectory(tester, repo, SiteCalls(), filters: budget);
      expect(repo.pages, [1, 2, 3]);
      expect(find.text('No Matching Mentors'), findsOneWidget);
    });

    test('Load more passes over an empty page too', () async {
      final repo = RecordingDirectory(
        pageAnswer: (_, p) => switch (p) {
          1 => page([asha], more: true),
          2 => page(const [], more: true),
          _ => page([ravi], more: false),
        },
      );
      final c = FindMentorsController(repo, initial: budget);
      await c.start();
      expect(c.mentors.map((m) => m.id), ['asha']);
      await c.loadMore();
      expect(repo.pages, [1, 2, 3]);
      expect(c.mentors.map((m) => m.id), ['asha', 'ravi']);
      expect(c.hasMore, isFalse);
    });

    test('one read passes over at most so many empty pages, and the list may ask on', () async {
      final repo = RecordingDirectory(pageAnswer: (_, p) => page(const [], more: true));
      final c = FindMentorsController(repo, initial: budget);
      await c.start();
      expect(repo.pages, [for (var p = 1; p <= 1 + FindMentorsController.emptyPagesPassed; p++) p]);
      expect(c.mentors, isEmpty);
      expect(c.hasMore, isTrue);
      expect(c.loading, isFalse);
      await c.loadMore();
      expect(repo.pages.length, 2 * (1 + FindMentorsController.emptyPagesPassed));
      expect(repo.pages.last, 2 * (1 + FindMentorsController.emptyPagesPassed));
    });

    test('a search started meanwhile stops the pages being passed over', () async {
      final repo = RecordingDirectory(
        pageAnswer: (f, p) => f.maxPlanPaisa != null ? page(const [], more: true) : page([ravi], more: false),
      );
      final c = FindMentorsController(repo, initial: budget);
      final first = c.start();
      // The budget is taken off before its second page is asked.
      final second = c.setFilters(const MentorFilters());
      await Future.wait([first, second]);
      expect(c.mentors.map((m) => m.id), ['ravi']);
      expect(
        [
          for (var i = 0; i < repo.pages.length; i++)
            if (repo.searches[i].maxPlanPaisa != null) repo.pages[i],
        ],
        [1],
      );
    });
  });

  group('the hearts', () {
    Map<String, Object Function(dynamic)> routes(List<String> Function() saved) => {
      'GET /mentorship/mentors/saved/ids': (_) => {'ids': saved()},
      'GET /mentorship/mentors': (_) => {
        'data': [mentorRow('m1', 'Asha', 'Rao'), mentorRow('m2', 'Ravi', 'Menon')],
        'meta': {'total': 2, 'hasNext': false},
      },
      'GET /mentorship/mentees/me/access': (_) => {
        'capabilities': {'mentorshipSmartMatch': true},
      },
      'GET /mentorship/mentors/recommended': (_) => [mentorRow('m1', 'Asha', 'Rao')],
      'POST /mentorship/mentors/m2/save': (_) => {'status': 'SAVED'},
    };

    test('a first page reads the saved mentors again; a later page keeps them', () async {
      var saved = ['m1'];
      final api = DirectoryApi(routes(() => saved));
      final repo = directoryRepo(api);

      final before = await repo.search(const MentorFilters());
      expect(before.mentors.map((m) => m.saved), [true, false]);

      // Unsaved on the mentor's profile, saved another in Saved Items: neither through this repository.
      saved = ['m2'];
      final again = await repo.search(const MentorFilters());
      expect(again.mentors.map((m) => m.saved), [false, true]);

      final reads = api.queriesOf('GET /mentorship/mentors/saved/ids').length;
      await repo.search(const MentorFilters(), page: 2);
      expect(api.queriesOf('GET /mentorship/mentors/saved/ids').length, reads);
    });

    test("a later page draws a save made on the mentor's page after the saved mentors were read (X1)", () async {
      final repo = directoryRepo(DirectoryApi(routes(() => const [])));
      final first = await repo.search(const MentorFilters());
      expect(first.mentors.map((m) => m.saved), [false, false]);

      // Saved on Asha's page, through the profile's own repository, which tells every screen.
      MentorSaves.instance.announce('m1', saved: true);
      final later = await repo.search(const MentorFilters(), page: 2);
      expect(later.mentors.map((m) => m.saved), [true, false]);

      // A first page reads the saved mentors again, and what the API answers then is newer than the choice.
      final fresh = await repo.search(const MentorFilters());
      expect(fresh.mentors.map((m) => m.saved), [false, false]);
    });

    test('Matched to My Goals reads them again too', () async {
      var saved = <String>[];
      final repo = directoryRepo(DirectoryApi(routes(() => saved)));
      expect((await repo.matched()).mentors.single.saved, isFalse);
      saved = ['m1'];
      expect((await repo.matched()).mentors.single.saved, isTrue);
    });

    test('a read that fails keeps the hearts known', () async {
      var failing = false;
      final api = DirectoryApi({
        ...routes(() => ['m1']),
        'GET /mentorship/mentors/saved/ids': (_) => failing
            ? (500, '{"message":"Down"}')
            : {
                'ids': ['m1'],
              },
      });
      final repo = directoryRepo(api);
      await repo.search(const MentorFilters());
      failing = true;
      final again = await repo.search(const MentorFilters());
      expect(again.mentors.map((m) => m.saved), [true, false]);
    });

    test('a save made while the saved mentors are being read is kept', () async {
      final held = Completer<Object>();
      final api = DirectoryApi({...routes(() => const []), 'GET /mentorship/mentors/saved/ids': (_) => held.future});
      final repo = directoryRepo(api);
      final listed = repo.search(const MentorFilters());
      for (var i = 0; i < 10; i++) {
        await Future<void>.delayed(Duration.zero);
      }
      await repo.setSaved(const Mentor(id: 'm2', name: 'Ravi Menon'), true);
      // The read answers with what the server held before the save.
      held.complete({'ids': <String>[]});
      final page = await listed;
      expect(page.mentors.map((m) => m.saved), [false, true]);
    });
  });
}
