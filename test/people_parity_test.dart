/// Round 1's cross-packet review of the people screens (X1, X5, X9): one Save Mentor control that keeps one saved state
/// across the screens, one full-screen picture viewer over the whole app, and one set of words for the ways a mentor
/// meets. Then the review of that work: saves that race a read of the saved mentors, or each other.
library;

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/become_mentor/become_mentor_models.dart' show mentorModes;
import 'package:icr_mobile/features/mentor_profile/demo_mentor_profile_repository.dart';
import 'package:icr_mobile/features/mentor_profile/mentor_profile_controller.dart';
import 'package:icr_mobile/features/mentor_profile/mentor_profile_format.dart' as profile_words;
import 'package:icr_mobile/features/mentor_profile/mentor_profile_models.dart';
import 'package:icr_mobile/features/mentor_profile/widgets/hero_icon_buttons.dart';
import 'package:icr_mobile/features/mentor_profile/widgets/profile_hero.dart';
import 'package:icr_mobile/features/mentorship/demo_mentorship_repository.dart';
import 'package:icr_mobile/features/mentorship/mentor_filter_labels.dart' show mentorModeLabels;
import 'package:icr_mobile/features/mentorship/mentor_saves.dart';
import 'package:icr_mobile/features/mentorship/mentorship_controller.dart';
import 'package:icr_mobile/features/mentorship/mentorship_models.dart';
import 'package:icr_mobile/features/mentorship/widgets/mentor_save_button.dart';
import 'package:icr_mobile/features/mentorship_my/mentoring_format.dart' as mentoring_words;
import 'package:icr_mobile/features/mentorship_my/mentoring_models.dart' show meetingModes;

import 'helpers/fonts.dart';
import 'mentor_directory_fakes.dart';

/// The demo mentor, so the directory's card and the demo page are the same mentor.
final _demo = DemoMentorProfileRepository.mentor;

/// A directory whose one page holds the demo mentor; [saveError] refuses every save.
RecordingDirectory _directory({Object? saveError}) => RecordingDirectory(
  matchedAnswer: const MatchedMentors(),
  pageAnswer: (_, _) => MentorPage(
    mentors: [Mentor(id: _demo.id, name: _demo.name)],
    total: 1,
    hasMore: false,
  ),
  saveError: saveError,
);

/// A directory of one mentor, [id], whose saves wait for the test to answer them ([held], in the order they came).
class _HeldDirectory extends RecordingDirectory {
  _HeldDirectory(String id)
    : super(
        matchedAnswer: const MatchedMentors(),
        pageAnswer: (_, _) => MentorPage(
          mentors: [Mentor(id: id, name: 'Asha Rao')],
          total: 1,
          hasMore: false,
        ),
      );

  final held = <Completer<void>>[];

  @override
  Future<void> setSaved(Mentor mentor, bool saved) {
    saves.add((mentor.id, saved));
    final answer = Completer<void>();
    held.add(answer);
    return answer.future;
  }
}

/// The landing's demo shelves, whose saves wait for the test to answer them.
class _HeldShelves extends DemoMentorshipRepository {
  final saves = <bool>[];
  final held = <Completer<void>>[];

  @override
  Future<void> setSaved(Mentor mentor, bool saved) {
    saves.add(saved);
    final answer = Completer<void>();
    held.add(answer);
    return answer.future;
  }
}

/// The demo mentor's page, whose reads of the saved mentors ([reads]) and whose saves ([held], when [holdSaves]) wait
/// for the test to answer them. [server] is what the API holds once a save is answered.
class _HeldPage extends DemoMentorProfileRepository {
  _HeldPage({this.holdSaves = false});

  final bool holdSaves;
  final reads = <Completer<bool>>[];
  final held = <Completer<void>>[];
  final saves = <bool>[];
  bool server = false;

  @override
  Future<bool> isSaved(MentorProfile mentor) {
    final read = Completer<bool>();
    reads.add(read);
    return read.future;
  }

  @override
  Future<void> setSaved(MentorProfile mentor, bool saved) async {
    saves.add(saved);
    if (holdSaves) {
      final answer = Completer<void>();
      held.add(answer);
      await answer.future;
    }
    server = saved;
  }
}

/// Lets every answer already given be heard.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

/// What the other screens are told about [mentorId] from now on.
List<bool> _told(String mentorId) {
  final told = <bool>[];
  addTearDown(
    MentorSaves.instance.listen((id, saved) {
      if (id == mentorId) told.add(saved);
    }),
  );
  return told;
}

/// Waits until [repo] is asked for the saved mentors for the [n]th time: [c]'s hero, and so its heart, is drawn by
/// then, and the read is still out.
Future<void> _reading(_HeldPage repo, MentorProfileController c, {int n = 1}) async {
  while (repo.reads.length < n || c.profile == null) {
    await _settle();
  }
}

void main() {
  setUpAll(loadAppFonts);

  group('X9: the ways a mentor meets', () {
    test('every screen calls CHAT "Chat", read from one map', () {
      expect(profile_words.modeLabel('CHAT'), 'Chat');
      expect(mentoring_words.modeLabel('CHAT'), 'Chat');
      for (final MapEntry(:key, :value) in meetingModes.entries) {
        expect(profile_words.modeLabel(key), value, reason: key);
        expect(mentoring_words.modeLabel(key), value, reason: key);
      }
      expect(mentorModes, meetingModes, reason: 'the become-a-mentor form');
      expect(mentorModeLabels, meetingModes, reason: "Find Mentors' own copy says the same");
      expect(profile_words.modeLabel('HOLOGRAM'), 'HOLOGRAM', reason: 'a value the app does not know shows as it came');
    });
  });

  group('X1: one Save Mentor', () {
    test('the heart says the same words wherever it is drawn', () {
      expect(MentorSaveButton(saved: false, onTap: () {}).label, 'Save Mentor');
      expect(MentorSaveButton(saved: true, onTap: () {}).label, 'Remove Saved Mentor');
    });

    testWidgets("the mentor's page draws the cards' heart beside Share and Copy Link", (tester) async {
      var saves = 0;
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            body: Center(
              child: HeroIconButtons(saved: false, onShare: () {}, onCopyLink: () {}, onSave: () => saves++),
            ),
          ),
        ),
      );
      final heart = find.descendant(of: find.byType(HeroIconButtons), matching: find.byType(MentorSaveButton));
      expect(heart, findsOneWidget);
      expect(find.descendant(of: heart, matching: find.byIcon(Icons.favorite_border)), findsOneWidget);
      await tester.tap(heart);
      expect(saves, 1);
    });

    test("a save on the mentor's page shows on Find Mentors' card, and a card's save on the page", () async {
      final list = FindMentorsController(_directory());
      addTearDown(list.dispose);
      await list.start();
      final page = MentorProfileController(repository: DemoMentorProfileRepository(), mentorId: _demo.id);
      addTearDown(page.dispose);
      await page.load();
      expect(list.mentors.single.saved, isFalse);
      expect(page.saved, isFalse);

      expect(await page.toggleSave(), isNull);
      expect(page.saved, isTrue);
      expect(list.mentors.single.saved, isTrue, reason: 'the card under the page follows it');

      expect(await list.toggleSave(list.mentors.single), isNull);
      expect(list.mentors.single.saved, isFalse);
      expect(page.saved, isFalse, reason: 'and the page follows the card');
    });

    test('a refused save tells no other screen', () async {
      final list = FindMentorsController(_directory(saveError: StateError('Members only.')));
      addTearDown(list.dispose);
      await list.start();
      final page = MentorProfileController(repository: DemoMentorProfileRepository(), mentorId: _demo.id);
      addTearDown(page.dispose);
      await page.load();

      expect(await list.toggleSave(list.mentors.single), isNotNull);
      expect(list.mentors.single.saved, isFalse, reason: 'the heart turns back');
      expect(page.saved, isFalse);
    });
  });

  group("X1, after review: a mentor's page reads the saves while its heart is live", () {
    test("a heart turned before the saved mentors are read keeps the member's choice", () async {
      final repo = _HeldPage();
      final page = MentorProfileController(repository: repo, mentorId: _demo.id);
      addTearDown(page.dispose);
      final told = _told(_demo.id);
      final loading = page.load();
      await _reading(repo, page);

      expect(await page.toggleSave(), isNull);
      expect(repo.server, isTrue);
      expect(told, [true], reason: "Find Mentors' card is told");
      // The ids were read before the save reached the API, so they do not hold it.
      repo.reads.single.complete(false);
      await loading;
      expect(page.saved, isTrue, reason: 'the read is older than the tap');
    });

    test('pull to refresh: a heart turned while the saves are read again keeps the choice too', () async {
      final repo = _HeldPage();
      final page = MentorProfileController(repository: repo, mentorId: _demo.id);
      addTearDown(page.dispose);
      final first = page.load();
      await _reading(repo, page);
      repo.reads.single.complete(true);
      await first;
      expect(page.saved, isTrue, reason: 'a read with no tap since it began sets the heart');

      final again = page.load();
      await _reading(repo, page, n: 2);
      expect(await page.toggleSave(), isNull);
      expect(repo.server, isFalse);
      repo.reads.last.complete(true);
      await again;
      expect(page.saved, isFalse);
    });

    test("a save made on another screen while the page reads the saves wins over the read", () async {
      final repo = _HeldPage();
      final page = MentorProfileController(repository: repo, mentorId: _demo.id);
      addTearDown(page.dispose);
      final loading = page.load();
      await _reading(repo, page);
      MentorSaves.instance.announce(_demo.id, saved: true);
      expect(page.saved, isTrue);
      repo.reads.single.complete(false);
      await loading;
      expect(page.saved, isTrue);
    });

    test("a read that comes back while the heart's save is on its way leaves the heart alone", () async {
      final repo = _HeldPage(holdSaves: true);
      final page = MentorProfileController(repository: repo, mentorId: _demo.id);
      addTearDown(page.dispose);
      final drawn = <bool>[];
      final loading = page.load();
      await _reading(repo, page);
      page.addListener(() => drawn.add(page.saved));

      final saving = page.toggleSave();
      repo.reads.single.complete(false);
      await loading;
      expect(page.saved, isTrue, reason: 'the save is still on its way');
      await _settle();
      repo.held.single.complete();
      expect(await saving, isNull);
      expect(page.saved, isTrue);
      expect(drawn, everyElement(isTrue), reason: 'never empty for a moment');
    });

    test('a save refused after the read came back shows what the read found', () async {
      final repo = _HeldPage(holdSaves: true);
      final page = MentorProfileController(repository: repo, mentorId: _demo.id);
      addTearDown(page.dispose);
      final told = _told(_demo.id);
      final loading = page.load();
      await _reading(repo, page);

      // Drawn empty while the read is out, so the member taps Save on a mentor they had saved already.
      final saving = page.toggleSave();
      repo.reads.single.complete(true);
      await loading;
      await _settle();
      repo.held.single.completeError(ApiError('Offline.'));
      expect(await saving, 'Offline.');
      expect(page.saved, isTrue, reason: 'the API still holds the save the read found');
      expect(told, isEmpty);
    });
  });

  group('X1, after review: quick taps on one heart', () {
    test(
      'Find Mentors: a save then an unsave reach the API in that order, and the heart never turns back on',
      () async {
        const id = 'race-find';
        final repo = _HeldDirectory(id);
        final list = FindMentorsController(repo);
        addTearDown(list.dispose);
        await list.start();
        final drawn = <bool>[];
        list.addListener(() => drawn.add(list.mentors.single.saved));
        final told = _told(id);

        final save = list.toggleSave(list.mentors.single);
        final unsave = list.toggleSave(list.mentors.single);
        await _settle();
        expect(repo.saves, [(id, true)], reason: "the unsave waits for the save's answer");
        repo.held[0].complete();
        expect(await save, isNull);
        await _settle();
        expect(repo.saves, [(id, true), (id, false)]);
        expect(told, isEmpty, reason: 'an answer to an earlier tap tells nobody');
        repo.held[1].complete();
        expect(await unsave, isNull);

        expect(drawn, [true, false]);
        expect(list.mentors.single.saved, isFalse);
        expect(told, [false], reason: 'the other screens hear the last answer only');
        expect(MentorSaves.instance.chosenSince(id, 0), isFalse);
      },
    );

    test('the unsave refused after the save went through: the heart shows the save, and the screens hear it', () async {
      const id = 'race-refused-last';
      final repo = _HeldDirectory(id);
      final list = FindMentorsController(repo);
      addTearDown(list.dispose);
      await list.start();
      final told = _told(id);

      final save = list.toggleSave(list.mentors.single);
      final unsave = list.toggleSave(list.mentors.single);
      await _settle();
      repo.held[0].complete();
      expect(await save, isNull);
      await _settle();
      repo.held[1].completeError(ApiError('Members only.'));
      expect(await unsave, 'Members only.');
      expect(list.mentors.single.saved, isTrue, reason: 'what the API holds');
      expect(told, [true]);
    });

    test('both refused: the heart is as it was before the taps, and nobody is told', () async {
      const id = 'race-refused-both';
      final repo = _HeldDirectory(id);
      final list = FindMentorsController(repo);
      addTearDown(list.dispose);
      await list.start();
      final told = _told(id);

      final save = list.toggleSave(list.mentors.single);
      final unsave = list.toggleSave(list.mentors.single);
      await _settle();
      repo.held[0].completeError(ApiError('Offline.'));
      expect(await save, 'Offline.');
      expect(list.mentors.single.saved, isFalse, reason: 'the last tap still shows while it waits');
      await _settle();
      repo.held[1].completeError(ApiError('Offline.'));
      expect(await unsave, 'Offline.');
      expect(list.mentors.single.saved, isFalse);
      expect(told, isEmpty);
    });

    test("the mentor's page: a save then an unsave never turn the heart back on", () async {
      final repo = _HeldPage(holdSaves: true);
      final page = MentorProfileController(repository: repo, mentorId: _demo.id);
      addTearDown(page.dispose);
      final loading = page.load();
      await _reading(repo, page);
      repo.reads.single.complete(false);
      await loading;
      final drawn = <bool>[];
      page.addListener(() => drawn.add(page.saved));
      final told = _told(_demo.id);

      final save = page.toggleSave();
      final unsave = page.toggleSave();
      await _settle();
      expect(repo.saves, [true]);
      repo.held[0].complete();
      expect(await save, isNull);
      await _settle();
      repo.held[1].complete();
      expect(await unsave, isNull);
      expect(repo.saves, [true, false]);
      expect(drawn, [true, false]);
      expect(told, [false]);
    });

    test("the landing's shelves: the same", () async {
      final repo = _HeldShelves();
      final landing = MentorshipController(repo);
      addTearDown(landing.dispose);
      await landing.start();
      final mentor = landing.overview!.shelves.first.mentors.first;
      final drawn = <bool>[];
      landing.addListener(() => drawn.add(landing.find(mentor.id)!.saved));
      final told = _told(mentor.id);

      final save = landing.toggleSave(mentor);
      final unsave = landing.toggleSave(landing.find(mentor.id)!);
      await _settle();
      repo.held[0].complete();
      expect(await save, isNull);
      await _settle();
      repo.held[1].complete();
      expect(await unsave, isNull);
      expect(repo.saves, [true, false]);
      expect(drawn, [true, false]);
      expect(told, [false]);
    });
  });

  group('X5: one picture viewer', () {
    testWidgets("a mentor's photo opens over the whole app, its bars included, and the cross closes it", (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buildAppTheme(),
          home: Scaffold(
            // A tab's own navigator, under the app's bottom bar.
            body: Navigator(
              onGenerateRoute: (_) => MaterialPageRoute<void>(
                builder: (_) => SingleChildScrollView(
                  child: ProfileHero(
                    profile: _demo,
                    actions: const HeroActions(primaryLabel: 'Request Mentoring', barLabel: 'Request Mentoring'),
                  ),
                ),
              ),
            ),
            bottomNavigationBar: const SizedBox(height: 56, child: Text('Tab Bar')),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.bySemanticsLabel("View ${_demo.name}'s photo"));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel("${_demo.name}'s photo"), findsOneWidget);
      expect(find.text('Tab Bar'), findsNothing, reason: "the viewer is the app's own page, over its bars");
      // The cross the member's page shows (the website's `CloseIcon`).
      expect(find.descendant(of: find.byTooltip('Close'), matching: find.byIcon(Icons.close)), findsOneWidget);

      await tester.tap(find.byTooltip('Close'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Close'), findsNothing);
      expect(find.text('Tab Bar'), findsOneWidget);
    });
  });
}
