// The post box (HOME_TIMELINE.md §1.12, spec §6.2, web_behaviour §3.2, api_contract §5.10–§5.11): its rules as pure
// functions and as the box's state, then every control of the screen over the real timeline source with only the
// API faked: the head, the words with "@" and "#", the count, Post settings, the "+" sheet, photos with ALT, one
// video, a document, a poll, the schedule and the Scheduled list, saving and its refusals, drafts, a repost with
// thoughts and an edit of the reader's own post.
import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart' show RequestOptions;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/theme/app_theme.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/forum/forum_models.dart' show ForumFile;
import 'package:icr_mobile/features/timeline/composer/composer_environment.dart' show ComposerPoll;
import 'package:icr_mobile/features/timeline/composer/composer_rules.dart';
import 'package:icr_mobile/features/timeline/composer/composer_text.dart';
import 'package:icr_mobile/features/timeline/composer/post_box.dart';
import 'package:icr_mobile/features/timeline/composer/post_composer.dart';
import 'package:icr_mobile/features/timeline/composer/post_markup.dart';
import 'package:icr_mobile/features/timeline/look/li_look.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';
import 'package:icr_mobile/features/timeline/timeline_nav.dart';
import 'package:icr_mobile/features/timeline/timeline_scope.dart';
import 'package:provider/provider.dart';

import 'helpers/feed_fixtures.dart';
import 'helpers/fonts.dart';
import 'helpers/li_phone.dart';
import 'helpers/picture_editor_steps.dart';

/// The day the tests are written on, on the phone's clock: schedules and polls count from it.
final _now = DateTime(2026, 12, 1, 9, 5);

const _me = FeedAuthor(id: timelineViewerId, name: 'Vivek Vendor');

(int, String) _refusal(int status, String message) => (status, jsonEncode({'statusCode': status, 'message': message}));

Finder _key(String key) => find.byKey(ValueKey(key));

/// A post written in the website's box: bold, a company and a person mentioned, and a link (the forum's sanitiser
/// gives every link its `target` and `rel`). The app's box holds none of it as such, only [_richWords].
const _richHtml =
    '<p><strong>Big news</strong> from '
    '<a href="/companies/c-acme" target="_blank" rel="noopener noreferrer nofollow">@Acme Facilities</a> and '
    '<a href="/members/u-priya" target="_blank" rel="noopener noreferrer nofollow">@Priya Nambiar</a>: read '
    '<a href="https://example.com/report" target="_blank" rel="noopener noreferrer nofollow">the report</a>.</p>'
    '<p>Second paragraph</p>';
const _richWords = 'Big news from @Acme Facilities and @Priya Nambiar: read the report.\n\nSecond paragraph';
const _priya = Mention(id: 'u-priya', name: 'Priya Nambiar');

/// What the forum stored for a post the box sent: the card's fields with the words it was sent.
Map<String, Object?> _stored(RequestOptions o, {String id = 'new', String moderation = 'APPROVED'}) {
  final body = (o.data as Map).cast<String, Object?>();
  final html = body['bodyHtml'] as String? ?? '';
  return {
    ...timelineCard(id, author: member(timelineViewerId, 'Vivek Vendor'), words: 'x')..remove('timeline'),
    'postHtml': html,
    'bodyHtml': html,
    'moderation': moderation,
    'audience': body['audience'] ?? 'ANYONE',
    if (body['commentScope'] != null) 'commentScope': body['commentScope'],
  };
}

/// The routes every box reads quietly, and the post's own write; a test adds or replaces any.
Map<String, Handler> _routes({bool linkedinPass = true}) => {
  ...timelineQuietRoutes(),
  if (!linkedinPass) 'GET /network/relations': (_) => _refusal(404, 'Not found'),
  'GET /timeline': (_) => timelinePage(const []),
  'GET /forum/me': (_) => {'reputation': 0, 'level': 'NEW', 'requiresApproval': false, 'canModerate': false},
  'POST /forum/threads': (o) => _stored(o),
  'GET /timeline/hashtags': (_) => {
    'following': ['facilitymanagement'],
    'trending': [
      {'tag': 'facilities', 'posts': 9, 'following': false},
      {'tag': 'esg', 'posts': 4, 'following': false},
    ],
  },
  'GET /forum/scheduled-posts': (_) => const <Object>[],
  'POST /uploads': (o) {
    final file = ((o.data as dynamic).files as List).single.value as dynamic;
    final name = file.filename as String;
    return {'url': '/uploads/stored-$name', 'name': name, 'size': file.length as int};
  },
};

/// The controller's 5 s and 60 s clocks never tick here.
class _IdleTimers extends TimelineTimers {
  @override
  Timer periodic(Duration every, void Function() tick) => _Idle();

  @override
  Timer once(Duration after, void Function() fire) => _Idle();
}

class _Idle implements Timer {
  @override
  void cancel() {}

  @override
  bool get isActive => false;

  @override
  int get tick => 0;
}

/// The phone's file choosers and pickers, answered by the test.
class _Phone {
  List<ForumFile> photos = const [];
  ForumFile? video;
  ForumFile? document;
  DateTime? day;
  TimeOfDay? time;
  int photoAsks = 0;
  int videoAsks = 0;
  int documentAsks = 0;

  ComposerEnvironment get environment => ComposerEnvironment(
    viewer: _me,
    now: () => _now,
    pickPhotos: () async {
      photoAsks++;
      return photos;
    },
    pickVideo: () async {
      videoAsks++;
      return video;
    },
    pickDocument: () async {
      documentAsks++;
      return document;
    },
    pickDate: (context, {required initial, required first, required last}) async => day,
    pickTime: (context, {required initial}) async => time,
  );
}

/// An opened box and what it answered.
class _Box {
  _Box(this.api, this.controller);

  final FakeForum api;
  final TimelineController controller;
  FeedPost? result;
  bool closed = false;

  Map<String, Object?> sent(String method, String path) => (api.to(method, path).last.data as Map).cast();
}

void main() {
  setUpAll(loadAppFonts);
  tearDown(ComposerDrafts.clearAll);

  late Uint8List jpeg;
  setUpAll(() async {
    jpeg = (await rootBundle.load('assets/images/demo/post_green_tower.jpg')).buffer.asUint8List();
  });

  ForumFile photo(String name, {int? size}) => ForumFile(bytes: size == null ? jpeg : Uint8List(size), name: name);

  /// The timeline's scope over [routes], an opener, and the box opened from it.
  Future<_Box> open(
    WidgetTester tester, {
    Map<String, Handler> routes = const {},
    bool linkedinPass = true,
    _Phone? phone,
    FeedPost? editing,
    FeedPost? repostOf,
    ComposerStart start = ComposerStart.text,
    List<Map<String, Object?>> feed = const [],
  }) async {
    useLinkedInPhone(tester);
    final api = FakeForum({
      ..._routes(linkedinPass: linkedinPass),
      'GET /timeline': (_) => timelinePage(feed),
      ...routes,
    });
    final controller = TimelineController(timelineRepositoryOn(api), timers: _IdleTimers(), clock: () => _now);
    addTearDown(controller.dispose);
    // The fake API answers through Dio, which needs real time; a widget test's clock is fake.
    await tester.runAsync(controller.start);
    final box = _Box(api, controller);
    await tester.pumpWidget(
      Provider<ComposerEnvironment>.value(
        value: (phone ?? _Phone()).environment,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildAppTheme(),
          home: TimelineScope(
            controller: controller,
            nav: TimelineNav.app(),
            observeLifecycle: false,
            child: Builder(
              builder: (context) => Scaffold(
                body: Center(
                  child: TextButton(
                    key: const ValueKey('open'),
                    onPressed: () async {
                      box.closed = false;
                      box.result = await openPostComposer(context, editing: editing, repostOf: repostOf, start: start);
                      box.closed = true;
                    },
                    child: const Text('open'),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(_key('open'));
    await tester.pumpAndSettle();
    return box;
  }

  Future<void> type(WidgetTester tester, String words) async {
    await tester.enterText(_key('composer-field'), words);
    await tester.pumpAndSettle();
  }

  /// Post, and what came of it.
  Future<void> post(WidgetTester tester) async {
    await tester.tap(_key('composer-post'));
    await tester.pumpAndSettle();
  }

  Color pillColour(WidgetTester tester) {
    final pill = find.descendant(of: _key('composer-post'), matching: find.byType(Container));
    return ((tester.widget<Container>(pill.first).decoration as BoxDecoration?)?.color)!;
  }

  // --- the rules ------------------------------------------------------------------------------------------------

  group('the rules', () {
    test('a #topic is 2 to 32 letters after a space, "(" or the start; tags are lower-case, once each', () {
      expect(hashtagsIn('Plant rooms #HVAC and #esg (#Retrofit) #a, #esg again, mail#tag'), [
        'hvac',
        'esg',
        'retrofit',
      ]);
      expect(hashtagQueryAt('Talk #fac', 9), const HashtagQuery(start: 5, text: 'fac'));
      expect(hashtagQueryAt('#', 1), const HashtagQuery(start: 0, text: ''));
      expect(hashtagQueryAt('mail#fac', 8), isNull, reason: 'a "#" inside a word starts nothing');
      expect(hashtagQueryAt('Talk #fac more', 14), isNull);
      final done = insertHashtag('Talk #fac', const HashtagQuery(start: 5, text: 'fac'), 9, 'facilities');
      expect(done.text, 'Talk #facilities ');
      expect(done.caret, done.text.length);
      expect(
        hashtagChoices(
          following: ['facilitymanagement', 'ESG'],
          trending: ['facilities', 'esg', 'fac'],
          partial: 'fac',
        ),
        ['facilitymanagement', 'facilities'],
        reason: 'followed first, once each, never the word already typed',
      );
    });

    test('the schedule window is 10 minutes to 3 months, and the moment is written as the website writes it', () {
      expect(ScheduleWindow.problem(null, _now), ScheduleProblem.invalid);
      expect(ScheduleWindow.problem(_now.add(const Duration(minutes: 9)), _now), ScheduleProblem.tooSoon);
      expect(ScheduleWindow.problem(_now.add(const Duration(minutes: 11)), _now), isNull);
      expect(ScheduleWindow.problem(_now.add(const Duration(days: 93)), _now), ScheduleProblem.tooFar);
      // JavaScript's month arithmetic: 30 Nov + 3 months is 2 Mar.
      expect(ScheduleWindow.latest(DateTime.utc(2026, 11, 30, 12)), DateTime.utc(2027, 3, 2, 12));
      expect(ScheduleWindow.suggested(DateTime(2026, 12, 1, 9, 5)), DateTime(2026, 12, 1, 10, 15));
      expect(ScheduleWindow.sentence(ScheduleProblem.tooSoon), 'Choose a time at least 10 minutes from now.');
      expect(ScheduleWindow.sentence(ScheduleProblem.tooFar), 'Choose a time within the next 3 months.');
      expect(ScheduleWindow.sentence(ScheduleProblem.invalid), 'Choose a date and a time.');
      expect(scheduleLabel(DateTime(2026, 12, 2, 15, 15), _now), 'Wed, 2 Dec, 3:15 pm');
      expect(scheduleLabel(DateTime(2027, 1, 4, 0, 5), _now), 'Mon, 4 Jan 2027, 12:05 am');
      expect(dayLabel(DateTime(2026, 12, 2)), 'Wed, 2 Dec 2026');
    });

    test('the count reads as the website words it', () {
      expect(ComposerWords.charsLeft(299), '299 characters left');
      expect(ComposerWords.charsLeft(1), '1 character left');
      expect(ComposerWords.charsLeft(-1), '-1 character left');
      expect(ComposerWords.charsLeft(-1204), '-1,204 characters left');
      expect(ComposerWords.comments(CommentScope.nobody), 'Comments: No one');
      expect(ComposerWords.pollRuns(7), 'Poll runs for 1 week');
    });

    test('the words draw each tagged person and each #topic as a link, the rest as typed', () {
      final words = ComposerTextController(
        text: 'Thanks @Priya Nambiar for #esg tips, @Someone',
        tagged: () => const [Mention(id: 'u-p', name: 'Priya Nambiar')],
      );
      addTearDown(words.dispose);
      expect(words.linkRanges(), [(7, 21), (26, 30)]);
    });
  });

  // --- an edit's words, written back into the post's markup -------------------------------------------------------

  group('an edit written back into its markup', () {
    final rich = PostMarkup.parse(_richHtml);

    /// [edited] written back over the rich post; what it reads as is the words that were typed.
    String rebuilt(String edited, {List<Mention> mentions = const [_priya], PostMarkup? markup}) {
      final html = (markup ?? rich).rebuild(edited, mentions);
      expect(ForumJson.htmlToText(html), edited, reason: html);
      return html;
    }

    test('the box opens on htmlToText\'s words, and words left as they were give the stored body back', () {
      for (final html in [
        _richHtml,
        '<p>One line<br>and the next</p><p>Another</p>',
        '<ul><li><p>one</p></li><li><p>two</p></li></ul><p>after</p>',
        '<ol><li>first</li><li>second</li></ol>',
        '<h3>Title</h3><p>Words</p><blockquote><p>A quote</p></blockquote>',
        '<p>Tom &amp; Jerry &lt;3 &quot;quoted&quot;</p>',
        '<p>a</p><p></p><p>b</p>',
        'Words with no paragraph',
        '<p><strong><em>Both</em> marks</strong> and <em>one</em></p>',
        '',
      ]) {
        final markup = PostMarkup.parse(html);
        expect(markup.text, ForumJson.htmlToText(html), reason: html);
        expect(markup.rebuild(markup.text, const []), html, reason: html);
      }
    });

    test('a word changed is written in the markup of the word it replaces; the rest stays as stored', () {
      expect(rebuilt(_richWords.replaceFirst('Big news', 'Big updates')), _richHtml.replaceFirst('news', 'updates'));
      expect(rebuilt(_richWords.replaceFirst('report', 'summary')), _richHtml.replaceFirst('report<', 'summary<'));
      expect(rebuilt(_richWords.replaceFirst('Second', 'Last')), _richHtml.replaceFirst('Second', 'Last'));
      // Two words far apart: everything between them kept as it was.
      expect(
        rebuilt(_richWords.replaceFirst('Big', 'Huge').replaceFirst('Second', 'Last')),
        _richHtml.replaceFirst('Big', 'Huge').replaceFirst('Second', 'Last'),
      );
    });

    test('words typed beside a link or a mention stay out of it; a mention whose name changes is plain words', () {
      expect(
        rebuilt(_richWords.replaceFirst('Facilities and', 'Facilities, and')),
        _richHtml.replaceFirst('@Acme Facilities</a> and', '@Acme Facilities</a>, and'),
      );
      expect(
        rebuilt(_richWords.replaceFirst('report.', 'report today.')),
        _richHtml.replaceFirst('the report</a>.', 'the report</a> today.'),
      );
      const acme =
          '<a href="/companies/c-acme" target="_blank" rel="noopener noreferrer nofollow">@Acme Facilities</a>';
      expect(
        rebuilt(_richWords.replaceFirst('Facilities', 'Facility')),
        _richHtml.replaceFirst(acme, '@Acme Facility'),
      );
      const priya = '<a href="/members/u-priya" target="_blank" rel="noopener noreferrer nofollow">@Priya Nambiar</a>';
      expect(rebuilt(_richWords.replaceFirst('@Priya Nambiar', '@Priya')), _richHtml.replaceFirst(priya, '@Priya'));
    });

    test('a paragraph typed is a <p>; one cut in two, or two joined, keep their runs\' markup', () {
      expect(rebuilt('$_richWords\n\nA third one'), '$_richHtml<p>A third one</p>');
      expect(
        rebuilt(_richWords.replaceFirst('Nambiar: read', 'Nambiar:\n\nread')),
        _richHtml.replaceFirst('</a>: read <a', '</a>:</p><p>read <a'),
      );
      expect(
        rebuilt(_richWords.replaceFirst('report.\n\nSecond', 'report. Second')),
        _richHtml.replaceFirst('.</p><p>', '. '),
      );
      expect(
        rebuilt(_richWords.replaceFirst('Second', 'Second\nline')),
        _richHtml.replaceFirst('Second', 'Second<br>line'),
      );
    });

    test('a person picked from the "@" list in the edit is linked where typed, as in a new post', () {
      const ravi = Mention(id: 'u-ravi', name: 'Ravi Kumar');
      expect(
        rebuilt('$_richWords cc @Ravi Kumar', mentions: const [_priya, ravi]),
        _richHtml.replaceFirst('paragraph</p>', 'paragraph cc <a href="/members/u-ravi">@Ravi Kumar</a></p>'),
      );
    });

    test('a list item keeps its bullet; one whose "• " is deleted is a paragraph; blanks and entities stay', () {
      final list = PostMarkup.parse('<ul><li><p>one</p></li><li><p>two</p></li></ul>');
      expect(list.text, '• one\n\n• two');
      expect(
        rebuilt('• one\n\n• two more', mentions: const [], markup: list),
        '<ul><li><p>one</p></li><li><p>two more</p></li></ul>',
      );
      expect(rebuilt('• one\n\ntwo', mentions: const [], markup: list), '<ul><li><p>one</p></li></ul><p>two</p>');
      final blank = PostMarkup.parse('<p>a</p><p></p><p>b</p>');
      expect(rebuilt('a\n\nb c', mentions: const [], markup: blank), '<p>a</p><p></p><p>b c</p>');
      final amp = PostMarkup.parse('<p>Tom &amp; Jerry</p>');
      expect(rebuilt('Tom & Jerry & co', mentions: const [], markup: amp), '<p>Tom &amp; Jerry &amp; co</p>');
    });

    test('a post written anew takes nothing from stray letters or spaces of the old one', () {
      final old = PostMarkup.parse('<p><strong>Big news</strong> today</p>');
      expect(rebuilt('Brand new words', mentions: const [], markup: old), '<p>Brand new words</p>');
    });
  });

  // --- the head --------------------------------------------------------------------------------------------------

  group('the head', () {
    testWidgets('opens as LinkedIn\'s: X, photo, "Anyone ▾", the comment line, the clock and a grey Post', (
      tester,
    ) async {
      await open(tester);
      expect(_key('composer-close'), findsOneWidget);
      expect(_key('composer-photo'), findsOneWidget);
      expect(find.text('Anyone'), findsOneWidget);
      expect(find.text('Comments: Anyone'), findsOneWidget);
      expect(_key('composer-schedule'), findsOneWidget);
      expect(find.text('Share your thoughts ...'), findsOneWidget);
      expect(find.text('Post'), findsOneWidget);
      expect(pillColour(tester), LiLook.divider);
      expect(_key('composer-media'), findsOneWidget);
      expect(_key('composer-more'), findsOneWidget);
      // The words have the keyboard as the box opens.
      expect(tester.testTextInput.isVisible, isTrue);
      // Geometry (spec §6.2): the 40 dp photo, the 32 dp discs, the 57.9 x 32 dp pill 16 dp from the edge.
      expect(tester.getSize(_key('composer-photo')), const Size(40, 40));
      final pill = find.descendant(of: _key('composer-post'), matching: find.byType(Container)).first;
      expect(tester.getSize(pill).width, closeTo(57.9, 0.05));
      expect(tester.getSize(pill).height, 32);
      expect(tester.getRect(pill).right, closeTo(liPhoneSize.width - 16, 0.05));
    }, timeout: _limit);

    testWidgets('on portal main there is no clock (a schedule would go up at once)', (tester) async {
      final box = await open(tester, linkedinPass: false);
      expect(box.controller.capabilities.linkedinPass, isFalse);
      expect(_key('composer-schedule'), findsNothing);
      await tester.tap(_key('composer-settings-open'));
      await tester.pumpAndSettle();
      expect(_key('composer-audience:connections'), findsNothing);
      expect(_key('composer-comments:connections'), findsNothing);
      expect(_key('composer-audience:followers'), findsOneWidget);
      expect(_key('composer-comments:nobody'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('Post settings: who can see it and who can comment, said on the head, sent with the post', (
      tester,
    ) async {
      final box = await open(tester);
      await tester.tap(_key('composer-settings-open'));
      await tester.pumpAndSettle();
      expect(find.text('Who can see your post?'), findsOneWidget);
      expect(find.text('Who can comment?'), findsOneWidget);
      expect(find.text('Anyone on or off ICR'), findsOneWidget);
      expect(find.text('Only the members who follow you'), findsOneWidget);
      expect(_key('composer-audience:connections'), findsOneWidget);
      await tester.tap(_key('composer-audience:followers'));
      await tester.tap(_key('composer-comments:nobody'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-settings-done'));
      await tester.pumpAndSettle();
      expect(find.text('Followers'), findsOneWidget);
      expect(find.text('Comments: No one'), findsOneWidget);
      await type(tester, 'Plant room walkthrough.');
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['audience'], 'FOLLOWERS');
      expect(sent['commentScope'], 'NOBODY');
      expect(sent['commentsOff'], isTrue);
    }, timeout: _limit);
  });

  // --- the words --------------------------------------------------------------------------------------------------

  group('the words', () {
    testWidgets('words make Post blue; Post sends a timeline post and leads the feed; the timeline says so', (
      tester,
    ) async {
      final box = await open(tester, feed: [timelineCard('a')]);
      await type(tester, 'First line\nsecond line\n\nA new paragraph about #HVAC & <tags>.');
      expect(pillColour(tester), LiLook.blue);
      await post(tester);
      expect(box.closed, isTrue);
      expect(box.result?.id, 'new');
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['kind'], 'POST');
      expect(
        sent['bodyHtml'],
        '<p>First line<br>second line</p><p>A new paragraph about #HVAC &amp; &lt;tags&gt;.</p>',
      );
      expect(sent['tags'], ['hvac']);
      expect(sent['audience'], 'ANYONE');
      expect(sent['commentScope'], 'ANYONE');
      expect(sent.containsKey('scheduledFor'), isFalse);
      expect(box.controller.posts.map((p) => p.id), ['new', 'a']);
      expect(find.text('Your post is on the timeline.'), findsOneWidget);
      expect(find.text('View post'), findsOneWidget);
    }, timeout: _limit);

    // Tester report B1 (11 Dec 2026): the line stayed over every screen until View post was pressed. The website's
    // toast (ShareUpdateCard) goes after 5 s; since Flutter 3.38 a bar with an action stays unless it says so.
    testWidgets('the line after posting goes by itself after 5 s, as on the website, View post with it', (
      tester,
    ) async {
      await open(tester);
      await type(tester, 'Plant room walkthrough.');
      await post(tester);
      expect(find.text('Your post is on the timeline.'), findsOneWidget);
      expect(find.text('View post'), findsOneWidget);
      final bar = tester.widget<SnackBar>(_key('composer-done'));
      expect(bar.duration, const Duration(seconds: 5), reason: "the website's 5 s (ShareUpdateCard)");
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.text('Your post is on the timeline.'), findsNothing);
      expect(find.text('View post'), findsNothing);
    }, timeout: _limit);

    testWidgets('a post a moderator holds says so when the box closes', (tester) async {
      final box = await open(tester, routes: {'POST /forum/threads': (o) => _stored(o, moderation: 'PENDING')});
      await type(tester, 'My first post.');
      await post(tester);
      expect(box.closed, isTrue);
      expect(find.text('Your post is with a moderator and goes live once approved.'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('a refusal shows the API\'s sentence above the words and keeps everything typed', (tester) async {
      final box = await open(
        tester,
        routes: {'POST /forum/threads': (_) => _refusal(403, 'You are not allowed to post right now.')},
      );
      await type(tester, 'Words worth keeping.');
      await post(tester);
      expect(box.closed, isFalse);
      expect(_key('composer-error'), findsOneWidget);
      expect(find.text('You are not allowed to post right now.'), findsOneWidget);
      expect(find.text('Words worth keeping.'), findsOneWidget);
      expect(find.text('Post'), findsOneWidget, reason: 'the pill is ready for another try');
    }, timeout: _limit);

    testWidgets('the count shows from 2,700 characters; over 3,000 it is red and Post is held back', (tester) async {
      await open(tester);
      await type(tester, 'a' * 2700);
      expect(_key('composer-count'), findsNothing);
      await type(tester, 'a' * 2701);
      expect(find.text('299 characters left'), findsOneWidget);
      expect(pillColour(tester), LiLook.blue);
      await type(tester, 'a' * 3001);
      expect(find.text('-1 character left'), findsOneWidget);
      expect(pillColour(tester), LiLook.divider);
      await tester.tap(_key('composer-post'));
      await tester.pumpAndSettle();
      expect(_key('composer'), findsOneWidget, reason: 'nothing was sent');
    }, timeout: _limit);

    testWidgets('"@" lists people as the name is typed; a pick writes "@Name " and goes out as a profile link', (
      tester,
    ) async {
      final box = await open(
        tester,
        routes: {
          'GET /members/mentionable': (o) => [
            {
              'id': 'u-priya',
              'firstName': 'Priya',
              'lastName': 'Nambiar',
              'avatarUrl': null,
              'headline': 'Facilities Lead',
              'profileSlug': 'priya-nambiar',
            },
          ],
        },
      );
      await type(tester, 'Thanks @Pr');
      await tester.pump(const Duration(milliseconds: 300));
      await tester.pumpAndSettle();
      expect(box.api.to('GET', '/members/mentionable').last.queryParameters['search'], 'Pr');
      expect(find.text('Priya Nambiar'), findsOneWidget);
      expect(find.text('Facilities Lead'), findsOneWidget);
      await tester.tap(_key('composer-mention:u-priya'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_key('composer-field')).controller!.text, 'Thanks @Priya Nambiar ');
      expect(_key('composer-mentions'), findsNothing);
      await post(tester);
      expect(
        box.sent('POST', '/forum/threads')['bodyHtml'],
        '<p>Thanks <a href="/members/u-priya">@Priya Nambiar</a></p>',
      );
    }, timeout: _limit);

    testWidgets('"#" offers the reader\'s followed and trending hashtags; a pick writes the tag', (tester) async {
      final box = await open(tester);
      await type(tester, 'Notes for #fac');
      expect(box.api.to('GET', '/timeline/hashtags'), hasLength(1));
      expect(_key('composer-hashtag:facilitymanagement'), findsOneWidget);
      expect(_key('composer-hashtag:facilities'), findsOneWidget);
      expect(_key('composer-hashtag:esg'), findsNothing);
      await tester.tap(_key('composer-hashtag:facilities'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_key('composer-field')).controller!.text, 'Notes for #facilities ');
      expect(_key('composer-hashtags'), findsNothing);
      await post(tester);
      expect(box.sent('POST', '/forum/threads')['tags'], ['facilities']);
    }, timeout: _limit);
  });

  // --- what a post carries -----------------------------------------------------------------------------------------

  group('photos, a video, a document', () {
    testWidgets('photos show at once, are stored, take ALT text, can be removed, and go out in order', (tester) async {
      final phone = _Phone()..photos = [photo('roof.jpg'), photo('plant.jpg'), photo('lobby.png')];
      final box = await open(tester, phone: phone);
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      expect(phone.photoAsks, 1);
      expect(box.api.to('POST', '/uploads'), hasLength(3));
      expect(_key('composer-photo:0'), findsOneWidget);
      expect(_key('composer-photo:2'), findsOneWidget);
      expect(pillColour(tester), LiLook.blue, reason: 'photos are a post without words');
      // ALT text for the second photo.
      await tester.tap(_key('composer-photo-alt:1'));
      await tester.pumpAndSettle();
      expect(find.text('Alternative text'), findsOneWidget);
      expect(
        find.text('Describe this photo for people who use a screen reader: what it shows, and any words in it.'),
        findsOneWidget,
      );
      await tester.enterText(_key('composer-alt-field'), 'The chiller plant on level 2');
      await tester.tap(_key('composer-alt-save'));
      await tester.pumpAndSettle();
      // The first goes.
      await tester.tap(_key('composer-photo-remove:0'));
      await tester.pumpAndSettle();
      expect(_key('composer-photo:2'), findsNothing);
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['imageIds'], ['stored-plant.jpg', 'stored-lobby.png']);
      expect(sent['imageAlts'], ['The chiller plant on level 2', '']);
      expect(sent['bodyHtml'], '');
    }, timeout: _limit);

    testWidgets("a photo's pencil opens the picture editor; Apply puts the edited photo in its place, ALT kept", (
      tester,
    ) async {
      final phone = _Phone()..photos = [photo('roof.jpg'), photo('plant.jpg')];
      final box = await open(tester, phone: phone);
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-photo-alt:1'));
      await tester.pumpAndSettle();
      await tester.enterText(_key('composer-alt-field'), 'The chiller plant on level 2');
      await tester.tap(_key('composer-alt-save'));
      await tester.pumpAndSettle();
      // Owner, 24 Dec 2026: every picture can be cropped, filtered and adjusted before it goes up.
      expect(_key('composer-photo-edit:0'), findsOneWidget);
      expect(_key('composer-photo-edit:1'), findsOneWidget);
      expect(find.bySemanticsLabel('Edit this photo'), findsNWidgets(2));

      await tester.tap(_key('composer-photo-edit:1'));
      await tester.pump();
      await settleReal(tester, pictureEditorReady);
      expect(find.text('Edit photo'), findsOneWidget);
      await answerPictureEditor(tester);
      await settleReal(tester, () => box.api.to('POST', '/uploads').length == 3);
      await tester.pumpAndSettle();
      expect(_key('composer-photo:1'), findsOneWidget, reason: 'the edited photo takes the same place');
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['imageIds'], ['stored-roof.jpg', 'stored-plant.png']);
      expect(sent['imageAlts'], ['', 'The chiller plant on level 2']);
    }, timeout: _limit);

    testWidgets('backing out of the editor leaves the photo as it was, and nothing more is uploaded', (tester) async {
      final phone = _Phone()..photos = [photo('roof.jpg')];
      final box = await open(tester, phone: phone);
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-photo-edit:0'));
      await tester.pump();
      await answerPictureEditor(tester, button: 'editor-back');
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('image-editor')), findsNothing);
      expect(box.api.to('POST', '/uploads'), hasLength(1));
      await post(tester);
      expect(box.sent('POST', '/forum/threads')['imageIds'], ['stored-roof.jpg']);
    }, timeout: _limit);

    testWidgets('ten photos at most, each 10 MB at most, each sentence said', (tester) async {
      final phone = _Phone()
        ..photos = [
          for (var i = 0; i < 11; i++) photo('p$i.jpg'),
          photo('huge.jpg', size: PostLimits.pictureBytes + 1),
        ];
      final box = await open(tester, phone: phone);
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      expect(box.api.to('POST', '/uploads'), hasLength(10));
      expect(find.text('A post takes up to 10 photos; the extra ones were left out.'), findsOneWidget);
      // With ten, the photo button says why instead of asking the phone.
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      expect(phone.photoAsks, 1);
    }, timeout: _limit);

    testWidgets('a photo the API refuses leaves with the API\'s sentence; one it never stored says to try again', (
      tester,
    ) async {
      final phone = _Phone()..photos = [photo('a.jpg')];
      final box = await open(
        tester,
        phone: phone,
        routes: {'POST /uploads': (_) => _refusal(400, 'A file may be up to 10 MB.')},
      );
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      expect(_key('composer-photo:0'), findsNothing);
      expect(find.text('A file may be up to 10 MB.'), findsOneWidget);
      expect(box.api.to('POST', '/uploads'), hasLength(1));
    }, timeout: _limit);

    testWidgets('a server failure on upload says "Could not upload … Try again."', (tester) async {
      final phone = _Phone()..photos = [photo('roof.jpg')];
      await open(tester, phone: phone, routes: {'POST /uploads': (_) => _refusal(500, 'Internal server error')});
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      expect(find.text('Could not upload roof.jpg. Try again.'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('the "+" sheet: Add a photo, Add a video, Add a document, Create a poll', (tester) async {
      await open(tester);
      await tester.tap(_key('composer-more'));
      await tester.pumpAndSettle();
      for (final row in ['Add a photo', 'Add a video', 'Add a document', 'Create a poll']) {
        expect(find.text(row), findsOneWidget, reason: row);
      }
      expect(_key('composer-add:photo'), findsOneWidget);
      expect(_key('composer-add:poll'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('one video: shown, stored, sent in the body; one kind at a time, in the API\'s words', (tester) async {
      final phone = _Phone()
        ..video = ForumFile(bytes: Uint8List(2048), name: 'walkthrough.mp4')
        ..photos = [photo('roof.jpg')];
      final box = await open(tester, phone: phone);
      await tester.tap(_key('composer-more'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-add:video'));
      await tester.pumpAndSettle();
      expect(phone.videoAsks, 1);
      expect(_key('composer-video'), findsOneWidget);
      expect(find.text('walkthrough.mp4'), findsOneWidget);
      // Photos beside a video: refused before the phone is asked.
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      expect(phone.photoAsks, 0);
      expect(find.text('A post takes photos, a single video or a document, one kind at a time.'), findsOneWidget);
      // A poll beside a video, likewise.
      await tester.tap(_key('composer-more'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-add:poll'));
      await tester.pumpAndSettle();
      expect(find.text('A poll stands on its own: it cannot carry photos, a video or a document.'), findsOneWidget);
      expect(_key('composer-poll-page'), findsNothing);
      await post(tester);
      expect(
        box.sent('POST', '/forum/threads')['bodyHtml'],
        '<video src="/uploads/stored-walkthrough.mp4" controls></video>',
      );
    }, timeout: _limit);

    testWidgets('a video over 50 MB is refused before it is sent', (tester) async {
      final phone = _Phone()..video = ForumFile(bytes: Uint8List(PostLimits.videoBytes + 1), name: 'long.mp4');
      final box = await open(tester, phone: phone, start: ComposerStart.video);
      expect(phone.videoAsks, 1, reason: 'opened on "Add a video", the box asks the phone at once');
      expect(find.text('A video can be up to 50 MB.'), findsOneWidget);
      expect(box.api.to('POST', '/uploads'), isEmpty);
      expect(_key('composer-video'), findsNothing);
    }, timeout: _limit);

    testWidgets('a document: the strip with its type and size, removable, sent as the post\'s file', (tester) async {
      final phone = _Phone()..document = ForumFile(bytes: Uint8List(1258291), name: 'Audit checklist.pdf');
      final box = await open(tester, phone: phone);
      await tester.tap(_key('composer-more'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-add:document'));
      await tester.pumpAndSettle();
      expect(_key('composer-file'), findsOneWidget);
      expect(find.text('Audit checklist.pdf'), findsOneWidget);
      expect(find.text('PDF · 1.2 MB'), findsOneWidget);
      await tester.tap(_key('composer-file-remove'));
      await tester.pumpAndSettle();
      expect(_key('composer-file'), findsNothing);
      await tester.tap(_key('composer-more'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-add:document'));
      await tester.pumpAndSettle();
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['uploadId'], 'stored-Audit checklist.pdf');
      expect(sent['fileName'], 'Audit checklist.pdf');
      expect(sent['fileSize'], 1258291);
    }, timeout: _limit);
  });

  group('a poll', () {
    testWidgets('Create a poll: question, 2 to 4 different options, a duration; the card, edited or removed', (
      tester,
    ) async {
      final box = await open(tester);
      await tester.tap(_key('composer-more'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-add:poll'));
      await tester.pumpAndSettle();
      expect(find.text('Create a poll'), findsOneWidget);
      expect(find.text('Your question*'), findsOneWidget);
      expect(find.text('Option 1*'), findsOneWidget);
      expect(find.text('Option 2*'), findsOneWidget);
      expect(find.text('Poll duration'), findsOneWidget);
      expect(
        find.text("We don't allow requests for political opinions, medical information or other sensitive data."),
        findsOneWidget,
      );
      bool doneEnabled() => tester.widget<GestureDetector>(_key('composer-poll-done')).onTap != null;
      expect(doneEnabled(), isFalse);
      await tester.enterText(_key('composer-poll-question'), 'Which CAFM do you run?');
      await tester.enterText(_key('composer-poll-option:0'), 'Planon');
      await tester.enterText(_key('composer-poll-option:1'), 'planon');
      await tester.pumpAndSettle();
      expect(find.text('Each option must be different.'), findsOneWidget);
      expect(doneEnabled(), isFalse);
      await tester.enterText(_key('composer-poll-option:1'), 'Archibus');
      await tester.tap(_key('composer-poll-add-option'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-poll-add-option'));
      await tester.pumpAndSettle();
      expect(_key('composer-poll-add-option'), findsNothing, reason: 'four at most');
      expect(doneEnabled(), isFalse, reason: 'every option needs words');
      await tester.tap(_key('composer-poll-remove:3'));
      await tester.pumpAndSettle();
      await tester.enterText(_key('composer-poll-option:2'), 'Something else entirely, longer than thirty');
      await tester.pumpAndSettle();
      expect(
        tester.widget<TextField>(_key('composer-poll-option:2')).controller!.text,
        'Something else entirely, longe',
        reason: 'thirty characters',
      );
      await tester.tap(_key('composer-poll-duration:14'));
      await tester.pumpAndSettle();
      expect(doneEnabled(), isTrue);
      await tester.tap(_key('composer-poll-done'));
      await tester.pumpAndSettle();
      expect(_key('composer-poll'), findsOneWidget);
      expect(find.text('Which CAFM do you run?'), findsOneWidget);
      expect(find.text('Poll runs for 2 weeks'), findsOneWidget);
      // Photos beside a poll are refused in the API's words.
      await tester.tap(_key('composer-media'));
      await tester.pumpAndSettle();
      expect(find.text('A poll stands on its own: it cannot carry photos, a video or a document.'), findsOneWidget);
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['pollQuestion'], 'Which CAFM do you run?');
      expect(sent['pollOptions'], ['Planon', 'Archibus', 'Something else entirely, longe']);
      expect(sent['pollClosesAt'], _now.add(const Duration(days: 14)).toUtc().toIso8601String());
      expect(sent['bodyHtml'], '');
    }, timeout: _limit);

    testWidgets('a poll card can be removed, and the box opened on "Create a poll" starts there', (tester) async {
      await open(tester, start: ComposerStart.poll);
      expect(_key('composer-poll-page'), findsOneWidget);
      await tester.enterText(_key('composer-poll-question'), 'Office days?');
      await tester.enterText(_key('composer-poll-option:0'), 'Two');
      await tester.enterText(_key('composer-poll-option:1'), 'Three');
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-poll-done'));
      await tester.pumpAndSettle();
      expect(find.text('Poll runs for 1 week'), findsOneWidget, reason: 'a week unless chosen');
      await tester.tap(_key('composer-poll-remove'));
      await tester.pumpAndSettle();
      expect(_key('composer-poll'), findsNothing);
      expect(pillColour(tester), LiLook.divider);
    }, timeout: _limit);

    testWidgets('on portal main the question opens the post\'s words: main keeps no poll question', (tester) async {
      final box = await open(tester, start: ComposerStart.poll, linkedinPass: false);
      await tester.enterText(_key('composer-poll-question'), 'Office days & hours?');
      await tester.enterText(_key('composer-poll-option:0'), 'Two');
      await tester.enterText(_key('composer-poll-option:1'), 'Three');
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-poll-done'));
      await tester.pumpAndSettle();
      expect(find.descendant(of: _key('composer-poll'), matching: find.text('Office days & hours?')), findsOneWidget);
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['bodyHtml'], '<p>Office days &amp; hours?</p>');
      expect(sent.containsKey('pollQuestion'), isFalse, reason: 'main would drop it without a word');
      expect(sent['pollOptions'], ['Two', 'Three']);
    }, timeout: _limit);
  });

  // --- the schedule ----------------------------------------------------------------------------------------------

  group('the schedule', () {
    testWidgets('the clock: a date and a time within the window, Confirm, then Schedule; sent and said', (
      tester,
    ) async {
      final phone = _Phone()
        ..day = DateTime(2026, 12, 3)
        ..time = const TimeOfDay(hour: 15, minute: 15);
      final box = await open(tester, phone: phone);
      await type(tester, 'Our audit results are out.');
      await tester.tap(_key('composer-schedule'));
      await tester.pumpAndSettle();
      expect(find.text('Schedule post'), findsOneWidget);
      expect(find.text('Scheduled (0)'), findsOneWidget);
      // The fields open on the next quarter hour an hour away.
      expect(find.text('Tue, 1 Dec 2026'), findsOneWidget);
      expect(find.text('10:15 am'), findsOneWidget);
      expect(find.text('Posting at Tue, 1 Dec, 10:15 am'), findsOneWidget);
      await tester.tap(_key('composer-schedule-date'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-schedule-time'));
      await tester.pumpAndSettle();
      expect(find.text('Posting at Thu, 3 Dec, 3:15 pm'), findsOneWidget);
      await tester.tap(_key('composer-schedule-confirm'));
      await tester.pumpAndSettle();
      expect(find.text('Schedule'), findsOneWidget);
      expect(find.text('Scheduled for Thu, 3 Dec, 3:15 pm'), findsOneWidget);
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['scheduledFor'], DateTime(2026, 12, 3, 15, 15).toUtc().toIso8601String());
      expect(box.controller.posts.map((p) => p.id), isEmpty, reason: 'a scheduled post is in no list until its time');
      expect(find.text('Your post is scheduled for Thu, 3 Dec, 3:15 pm.'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('a time too soon is said and cannot be confirmed; the time can be cleared from the foot', (
      tester,
    ) async {
      final phone = _Phone()
        ..day = DateTime(2026, 12, 1)
        ..time = const TimeOfDay(hour: 9, minute: 10);
      await open(tester, phone: phone);
      await tester.tap(_key('composer-schedule'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-schedule-time'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a time at least 10 minutes from now.'), findsOneWidget);
      expect(
        tester
            .widget<InkWell>(find.descendant(of: _key('composer-schedule-confirm'), matching: find.byType(InkWell)))
            .onTap,
        isNull,
      );
      phone.time = const TimeOfDay(hour: 11, minute: 0);
      await tester.tap(_key('composer-schedule-time'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-schedule-confirm'));
      await tester.pumpAndSettle();
      expect(_key('composer-scheduled-line'), findsOneWidget);
      await tester.tap(_key('composer-schedule-clear'));
      await tester.pumpAndSettle();
      expect(_key('composer-scheduled-line'), findsNothing);
      expect(find.text('Post'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('Scheduled (N): each post with its time; Reschedule, Post now and Delete', (tester) async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      Map<String, Object?> scheduled(String id, String words, DateTime at) => {
        ...timelineCard(id, author: mine, words: words)..remove('timeline'),
        'bodyHtml': '<p>$words</p>',
        'scheduledFor': at.toUtc().toIso8601String(),
      };
      final phone = _Phone()..time = const TimeOfDay(hour: 18, minute: 30);
      final box = await open(
        tester,
        phone: phone,
        routes: {
          'GET /forum/scheduled-posts': (_) => [
            scheduled('s1', 'Friday walkthrough notes.', DateTime(2026, 12, 4, 9)),
            scheduled('s2', 'Quarterly numbers.', DateTime(2026, 12, 9, 12)),
          ],
          'PATCH /forum/scheduled-posts/s1': (o) => scheduled('s1', 'Friday walkthrough notes.', DateTime(2026, 12, 4)),
          'PATCH /forum/scheduled-posts/s2': (o) => scheduled('s2', 'Quarterly numbers.', DateTime(2026, 12, 9)),
          'DELETE /forum/threads/s2': (_) => {'success': true},
        },
      );
      await tester.tap(_key('composer-schedule'));
      await tester.pumpAndSettle();
      expect(find.text('Scheduled (2)'), findsOneWidget);
      await tester.tap(_key('composer-scheduled-tab'));
      await tester.pumpAndSettle();
      expect(find.text('Will post on Fri, 4 Dec, 9:00 am'), findsOneWidget);
      expect(find.text('Friday walkthrough notes.'), findsOneWidget);
      // Reschedule the first to 18:30 the same day.
      await tester.tap(_key('composer-reschedule:s1'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-reschedule-s1-time'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-save-time:s1'));
      await tester.pumpAndSettle();
      expect(
        box.sent('PATCH', '/forum/scheduled-posts/s1')['scheduledFor'],
        DateTime(2026, 12, 4, 18, 30).toUtc().toIso8601String(),
      );
      expect(find.text('Your post is rescheduled for Fri, 4 Dec, 6:30 pm.'), findsOneWidget);
      // Put the second up now.
      await tester.tap(_key('composer-reschedule:s2'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-post-now:s2'));
      await tester.pumpAndSettle();
      expect(box.sent('PATCH', '/forum/scheduled-posts/s2')['scheduledFor'], isNull);
      expect(box.controller.posts.map((p) => p.id), ['s2'], reason: 'up now, it leads the feed');
      // Delete asks first.
      await tester.tap(_key('composer-scheduled-delete:s2'));
      await tester.pumpAndSettle();
      expect(find.text('Delete scheduled post?'), findsOneWidget);
      expect(find.text("It will not be posted, and this can't be undone."), findsOneWidget);
      await tester.tap(_key('composer-scheduled-delete-confirm'));
      await tester.pumpAndSettle();
      expect(box.api.to('DELETE', '/forum/threads/s2'), hasLength(1));
      expect(find.text('Your scheduled post was deleted.'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('no scheduled posts: the empty list says what the tab is for', (tester) async {
      await open(tester);
      await tester.tap(_key('composer-schedule'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-scheduled-tab'));
      await tester.pumpAndSettle();
      expect(find.text('No scheduled posts'), findsOneWidget);
      expect(
        find.text(
          'Posts you schedule wait here until their time. You can edit, reschedule or delete them before they go up.',
        ),
        findsOneWidget,
      );
    }, timeout: _limit);

    testWidgets('Edit post on the Scheduled list opens that post in the box, keeping the new one as a draft', (
      tester,
    ) async {
      final mine = member(timelineViewerId, 'Vivek Vendor');
      final at = DateTime(2026, 12, 4, 9);
      final box = await open(
        tester,
        routes: {
          'GET /forum/scheduled-posts': (_) => [
            {
              ...timelineCard('s1', author: mine, words: 'Friday walkthrough notes.')..remove('timeline'),
              'bodyHtml': '<p>Friday walkthrough notes.</p>',
              'scheduledFor': at.toUtc().toIso8601String(),
            },
          ],
          'PATCH /forum/threads/s1': (o) => {
            ...timelineCard('s1', author: mine, words: 'Edited.')..remove('timeline'),
            'bodyHtml': (o.data as Map)['bodyHtml'],
          },
        },
      );
      await type(tester, 'Half a thought');
      await tester.tap(_key('composer-schedule'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-scheduled-tab'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-scheduled-edit:s1'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_key('composer-field')).controller!.text, 'Friday walkthrough notes.');
      expect(find.text('Save'), findsOneWidget);
      expect(_key('composer-scheduled-line'), findsOneWidget, reason: 'it keeps its time');
      await type(tester, 'Friday walkthrough notes, revised.');
      await post(tester);
      expect(box.sent('PATCH', '/forum/threads/s1')['bodyHtml'], '<p>Friday walkthrough notes, revised.</p>');
      expect(find.text('Your scheduled post is saved.'), findsOneWidget);
      expect(ComposerDrafts.read(timelineViewerId)?.text, 'Half a thought');
    }, timeout: _limit);
  });

  // --- leaving -------------------------------------------------------------------------------------------------------

  group('leaving', () {
    testWidgets('an empty box closes at once', (tester) async {
      final box = await open(tester);
      await tester.tap(_key('composer-close'));
      await tester.pumpAndSettle();
      expect(box.closed, isTrue);
      expect(box.result, isNull);
      expect(find.text('Save this post as a draft?'), findsNothing);
    }, timeout: _limit);

    testWidgets('words ask "Save this post as a draft?"; a saved draft is back next time, a discarded one is not', (
      tester,
    ) async {
      final box = await open(tester);
      await type(tester, 'Thinking out loud');
      await tester.tap(_key('composer-close'));
      await tester.pumpAndSettle();
      expect(find.text('Save this post as a draft?'), findsOneWidget);
      expect(find.text('The post you started will be here when you return.'), findsOneWidget);
      await tester.tap(_key('composer-save-draft'));
      await tester.pumpAndSettle();
      expect(box.closed, isTrue);
      await tester.tap(_key('open'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_key('composer-field')).controller!.text, 'Thinking out loud');
      // The phone's back is the X.
      await type(tester, 'Thinking out loud, changed');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Save this post as a draft?'), findsOneWidget);
      await tester.tap(_key('composer-discard'));
      await tester.pumpAndSettle();
      await tester.tap(_key('open'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(_key('composer-field')).controller!.text, isEmpty);
    }, timeout: _limit);

    testWidgets('dismissing the question keeps the box open, as it was', (tester) async {
      final box = await open(tester);
      await type(tester, 'Still here');
      await tester.tap(_key('composer-close'));
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(200, 100));
      await tester.pumpAndSettle();
      expect(box.closed, isFalse);
      expect(find.text('Still here'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('a post sent clears the draft it was written from', (tester) async {
      await open(tester);
      await type(tester, 'A draft to send');
      await tester.tap(_key('composer-close'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-save-draft'));
      await tester.pumpAndSettle();
      await tester.tap(_key('open'));
      await tester.pumpAndSettle();
      await post(tester);
      expect(ComposerDrafts.read(timelineViewerId), isNull);
    }, timeout: _limit);
  });

  // --- repost and edit -------------------------------------------------------------------------------------------

  group('a repost with thoughts', () {
    FeedPost original() => FeedPost(
      id: 'orig',
      slug: 'orig',
      author: const FeedAuthor(id: 'u-asha', name: 'Asha Rao', headline: 'Head of Facilities'),
      createdAt: _now.subtract(const Duration(days: 1)),
      title: 'Chiller upgrade',
      body: 'We replaced two chillers and cut plant energy by a fifth.',
      kind: ThreadKind.post,
      categoryKey: 'SUSTAINABILITY_ESG',
      subcategoryKey: 'ENERGY',
      tags: const ['#energy'],
      images: const [FeedPicture.asset('assets/images/demo/post_rooftop_hvac.jpg')],
      audience: PostAudience.anyone,
    );

    testWidgets('carries the original under the words, may go with none, and says it was reposted', (tester) async {
      final box = await open(tester, repostOf: original());
      expect(_key('composer-repost-of'), findsOneWidget);
      expect(find.text('Asha Rao'), findsOneWidget);
      expect(find.text('Head of Facilities'), findsOneWidget);
      expect(find.text('We replaced two chillers and cut plant energy by a fifth.'), findsOneWidget);
      expect(_key('composer-media'), findsNothing, reason: 'a repost carries the original and words only');
      expect(_key('composer-more'), findsNothing);
      expect(_key('composer-schedule'), findsNothing, reason: 'a repost cannot be scheduled');
      expect(pillColour(tester), LiLook.blue, reason: 'it may go with no words');
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['repostOfId'], 'orig');
      expect(sent['topicCategory'], 'SUSTAINABILITY_ESG');
      expect(sent['topicSubcategory'], 'ENERGY');
      expect(sent['tags'], ['energy']);
      expect(sent['bodyHtml'], '');
      expect(find.text('Reposted. Your followers will see it on their timelines.'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('a wordless repost card reposts its original; leaving with words asks to discard, never a draft', (
      tester,
    ) async {
      final item = FeedPost(
        id: 'rp',
        slug: 'rp',
        author: const FeedAuthor(id: 'u-ravi', name: 'Ravi Kumar'),
        createdAt: _now,
        title: '',
        body: '',
        kind: ThreadKind.post,
        original: original(),
      );
      final box = await open(tester, repostOf: item);
      expect(find.text('Asha Rao'), findsOneWidget);
      await type(tester, 'Worth reading');
      await tester.tap(_key('composer-close'));
      await tester.pumpAndSettle();
      expect(find.text('Discard this post?'), findsOneWidget);
      expect(find.text('What you wrote will not be kept.'), findsOneWidget);
      await tester.tap(_key('composer-keep-editing'));
      await tester.pumpAndSettle();
      expect(box.closed, isFalse);
      await post(tester);
      expect(box.sent('POST', '/forum/threads')['repostOfId'], 'orig');
      expect(ComposerDrafts.read(timelineViewerId), isNull);
    }, timeout: _limit);

    /// Bob's repost of Asha's post, with words of his own, under a topic and a tag of its own.
    FeedPost repostWithWords() => FeedPost(
      id: 'bob-repost',
      slug: 'bob-repost',
      author: const FeedAuthor(id: 'u-bob', name: 'Bob Mehta', headline: 'Energy Manager'),
      createdAt: _now,
      title: 'Great read',
      body: 'Great read for anyone running a chiller plant.',
      kind: ThreadKind.post,
      categoryKey: 'OPERATIONS_MAINTENANCE',
      subcategoryKey: 'HVAC',
      tags: const ['#retrofit'],
      repostOf: RepostedPost(
        id: 'orig',
        slug: 'orig',
        title: 'Chiller upgrade',
        excerpt: 'We replaced two chillers and cut plant energy by a fifth.',
        kind: ThreadKind.post,
        author: const FeedAuthor(id: 'u-asha', name: 'Asha Rao', headline: 'Head of Facilities'),
        createdAt: _now.subtract(const Duration(days: 1)),
      ),
    );

    testWidgets('a repost with words carries the post it carried, filed under its own topic and tags', (tester) async {
      final box = await open(tester, repostOf: repostWithWords(), feed: [timelineCard('orig', repostCount: 2)]);
      expect(find.descendant(of: _key('composer-repost-of'), matching: find.text('Asha Rao')), findsOneWidget);
      expect(find.text('We replaced two chillers and cut plant energy by a fifth.'), findsOneWidget);
      expect(find.text('Bob Mehta'), findsNothing, reason: 'the website boxes the first post, not the repost of it');
      await type(tester, 'Agreed');
      await post(tester);
      final sent = box.sent('POST', '/forum/threads');
      expect(sent['repostOfId'], 'orig', reason: '"Repost instantly" and the website repost the same post');
      expect(sent['topicCategory'], 'OPERATIONS_MAINTENANCE', reason: "the card's own topic (`repostKeepsOf`)");
      expect(sent['topicSubcategory'], 'HVAC');
      expect(sent['tags'], ['retrofit']);
      expect(box.controller.postById('orig')?.shares, 3, reason: 'the share counts on the post reposted');
    }, timeout: _limit);

    testWidgets('a wordless repost of a repost with words carries the first post too', (tester) async {
      final item = FeedPost(
        id: 'rp',
        slug: 'rp',
        author: const FeedAuthor(id: 'u-ravi', name: 'Ravi Kumar'),
        createdAt: _now,
        title: '',
        body: '',
        kind: ThreadKind.post,
        original: repostWithWords(),
      );
      final box = await open(tester, repostOf: item);
      expect(find.text('Asha Rao'), findsOneWidget);
      expect(find.text('Bob Mehta'), findsNothing);
      await post(tester);
      expect(box.sent('POST', '/forum/threads')['repostOfId'], 'orig');
    }, timeout: _limit);
  });

  group('an edit of the reader\'s own post', () {
    Map<String, Object?> whole({List<String> images = const []}) => {
      ...timelineCard(
        'mine',
        author: member(timelineViewerId, 'Vivek Vendor'),
        words: 'Old words',
        images: images,
        audience: 'FOLLOWERS',
      )..remove('timeline'),
      'postHtml': '<p>Old words with <a href="/members/u-priya">@Priya Nambiar</a> on #esg</p><p>Second paragraph</p>',
      'bodyHtml': '<p>Old words with <a href="/members/u-priya">@Priya Nambiar</a> on #esg</p><p>Second paragraph</p>',
      'tags': ['esg', 'kept-tag'],
      'commentScope': 'CONNECTIONS',
      'file': {'uploadId': 'f1.pdf', 'fileName': 'Audit.pdf', 'fileSize': 2048},
      'canEdit': true,
    };

    testWidgets('reads the post whole, opens with its words and settings, and saves with PATCH', (tester) async {
      final card = FeedPost(
        id: 'mine',
        slug: 'slug-mine',
        author: _me,
        createdAt: _now,
        title: 'Old words',
        body: 'Old words',
        kind: ThreadKind.post,
      );
      final box = await open(
        tester,
        editing: card,
        routes: {
          'GET /forum/threads/slug-mine': (_) => whole(),
          'PATCH /forum/threads/mine': (o) => {
            ...whole(),
            'bodyHtml': (o.data as Map)['bodyHtml'] ?? whole()['bodyHtml'],
          },
        },
      );
      expect(box.api.to('GET', '/forum/threads/slug-mine'), hasLength(1));
      expect(
        tester.widget<TextField>(_key('composer-field')).controller!.text,
        'Old words with @Priya Nambiar on #esg\n\nSecond paragraph',
      );
      expect(find.text('Followers'), findsOneWidget);
      expect(find.text('Comments: Connections only'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(_key('composer-file'), findsOneWidget);
      expect(_key('composer-schedule'), findsNothing, reason: 'a post that is up cannot be scheduled');
      expect(pillColour(tester), LiLook.blue);
      // "+" offers no poll on an edit.
      await tester.tap(_key('composer-more'));
      await tester.pumpAndSettle();
      expect(_key('composer-add:poll'), findsNothing);
      await tester.tapAt(const Offset(200, 100));
      await tester.pumpAndSettle();
      // Take the document off and save.
      await tester.tap(_key('composer-file-remove'));
      await tester.pumpAndSettle();
      await post(tester);
      final sent = box.sent('PATCH', '/forum/threads/mine');
      expect(sent.containsKey('bodyHtml'), isFalse, reason: 'the words are as they were: the stored body stays');
      expect(sent['tags'], ['esg', 'kept-tag'], reason: 'a tag the words do not spell out is kept');
      expect(sent['audience'], 'FOLLOWERS');
      expect(sent['commentScope'], 'CONNECTIONS');
      expect(sent.containsKey('uploadId'), isTrue);
      expect(sent['uploadId'], isNull);
      expect(sent.containsKey('kind'), isFalse);
      expect(box.result?.id, 'mine');
      expect(box.closed, isTrue);
    }, timeout: _limit);

    const rich = _richHtml;
    const richWords = _richWords;

    FeedPost richPost() => FeedPost(
      id: 'mine',
      slug: 'slug-mine',
      author: _me,
      createdAt: _now,
      title: 'Big news from @Acme Facilities and @Priya Nambiar: read the report',
      body: richWords,
      bodyHtml: rich,
      kind: ThreadKind.post,
      detailLoaded: true,
    );

    /// The forum's answer to the edit: the post with the body it was sent, or the one it kept.
    Map<String, Object?> saved(RequestOptions o) {
      final html = (o.data as Map)['bodyHtml'] as String? ?? rich;
      return {
        ...timelineCard('mine', author: member(timelineViewerId, 'Vivek Vendor'))..remove('timeline'),
        'postHtml': html,
        'bodyHtml': html,
        'audience': (o.data as Map)['audience'] ?? 'ANYONE',
        'canEdit': true,
      };
    }

    testWidgets('who can see changed alone: the stored body is left as it is, bold, links and mentions', (
      tester,
    ) async {
      final box = await open(tester, editing: richPost(), routes: {'PATCH /forum/threads/mine': saved});
      expect(tester.widget<TextField>(_key('composer-field')).controller!.text, richWords);
      await tester.tap(_key('composer-settings-open'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-audience:followers'));
      await tester.pumpAndSettle();
      await tester.tap(_key('composer-settings-done'));
      await tester.pumpAndSettle();
      await post(tester);
      final sent = box.sent('PATCH', '/forum/threads/mine');
      expect(sent.containsKey('bodyHtml'), isFalse, reason: 'a body that is not sent is kept as stored');
      expect(sent['audience'], 'FOLLOWERS');
      expect(box.closed, isTrue);
    }, timeout: _limit);

    testWidgets('one word changed: only that word is written anew, the rest of the body as it was stored', (
      tester,
    ) async {
      final box = await open(tester, editing: richPost(), routes: {'PATCH /forum/threads/mine': saved});
      await type(tester, richWords.replaceFirst(': read ', ': see '));
      await post(tester);
      expect(box.sent('PATCH', '/forum/threads/mine')['bodyHtml'], rich.replaceFirst(': read <a', ': see <a'));
      expect(box.closed, isTrue);
    }, timeout: _limit);

    testWidgets('an older post with its photos in its words: a photo taken off, words untouched, stays off', (
      tester,
    ) async {
      // A post from an app build of mid-November: its photos sit in its body as <img>, which the card reads too.
      const stored =
          '<p>Site walk at the plant.</p><p><img src="/uploads/post_control_room.jpg">'
          '<img src="/uploads/post_green_tower.jpg"></p>';
      final card = FeedPost(
        id: 'mine',
        slug: 'slug-mine',
        author: _me,
        createdAt: _now,
        title: 'Site walk at the plant.',
        body: 'Site walk at the plant.',
        bodyHtml: stored,
        kind: ThreadKind.post,
        detailLoaded: true,
        images: const [
          FeedPicture.asset('assets/images/demo/post_control_room.jpg'),
          FeedPicture.asset('assets/images/demo/post_green_tower.jpg'),
        ],
      );
      final box = await open(tester, editing: card, routes: {'PATCH /forum/threads/mine': saved});
      await tester.tap(_key('composer-photo-remove:1'));
      await tester.pumpAndSettle();
      await post(tester);
      final sent = box.sent('PATCH', '/forum/threads/mine');
      // Verification REG-1 (2 Dec 2026): no body was sent, so the stored <img> brought the photo back.
      expect(sent['imageIds'], ['post_control_room.jpg']);
      expect(sent['bodyHtml'], '<p>Site walk at the plant.</p>');
      expect(box.closed, isTrue);
    }, timeout: _limit);

    testWidgets('a posted poll stays as it is; leaving with changes asks "Discard changes?"', (tester) async {
      final card = FeedPost(
        id: 'mine',
        slug: 'slug-mine',
        author: _me,
        createdAt: _now,
        title: 'Which CAFM?',
        body: '',
        bodyHtml: '',
        kind: ThreadKind.post,
        detailLoaded: true,
        images: const [FeedPicture.asset('assets/images/demo/post_control_room.jpg')],
        imageAlts: const ['Control room'],
        poll: const FeedPoll(
          id: 'poll',
          question: 'Which CAFM?',
          options: [
            FeedPollOption(id: 'o1', label: 'Planon', votes: 3),
            FeedPollOption(id: 'o2', label: 'Archibus', votes: 1),
          ],
          totalVotes: 4,
        ),
      );
      final box = await open(tester, editing: card);
      expect(box.api.to('GET', '/forum/threads/slug-mine'), isEmpty, reason: 'a post read whole is not read again');
      expect(_key('composer-poll-posted'), findsOneWidget);
      expect(find.text("A poll can't be changed once it's posted."), findsOneWidget);
      expect(_key('composer-photo:0'), findsOneWidget);
      await type(tester, 'Added words');
      await tester.tap(_key('composer-close'));
      await tester.pumpAndSettle();
      expect(find.text('Discard changes?'), findsOneWidget);
      expect(find.text('The changes you made to this post will be lost.'), findsOneWidget);
      await tester.tap(_key('composer-discard'));
      await tester.pumpAndSettle();
      expect(box.closed, isTrue);
      expect(box.result, isNull);
    }, timeout: _limit);

    /// An edit, on portal `main`, of a poll post (main keeps no question: the post's title is its opening line).
    Future<void> editMainPoll(WidgetTester tester, {required String title, required String html}) async {
      final card = FeedPost(
        id: 'mine',
        slug: 'slug-mine',
        author: _me,
        createdAt: _now,
        title: title,
        body: ForumJson.htmlToText(html),
        bodyHtml: html,
        kind: ThreadKind.post,
        detailLoaded: true,
        poll: const FeedPoll(
          id: 'poll',
          options: [
            FeedPollOption(id: 'o1', label: 'Planon', votes: 3),
            FeedPollOption(id: 'o2', label: 'Archibus', votes: 1),
          ],
          totalVotes: 4,
        ),
      );
      await open(tester, editing: card, linkedinPass: false);
      final posted = _key('composer-poll-posted');
      expect(find.descendant(of: posted, matching: find.text('Planon')), findsOneWidget);
      expect(
        find.descendant(of: posted, matching: find.text(title)),
        findsNothing,
        reason: 'a title is no question',
      );
      expect(tester.widget<TextField>(_key('composer-field')).controller!.text, ForumJson.htmlToText(html));
    }

    testWidgets('on portal main a poll\'s question is the opening line of its words: the edit shows it once', (
      tester,
    ) async {
      await editMainPoll(tester, title: 'Which CAFM do you run?', html: '<p>Which CAFM do you run?</p>');
    }, timeout: _limit);

    testWidgets('a poll posted with no question and no words never shows its title as one', (tester) async {
      await editMainPoll(tester, title: 'Shared a post', html: '');
    }, timeout: _limit);

    testWidgets('on portal main a post\'s document is its attachment: Edit shows it and can take it off', (
      tester,
    ) async {
      // Main's post read whole: no `postHtml` and no `file`, the document as the post's `attachment`.
      Map<String, Object?> mainWhole() => {
        ...timelineCard('mine', author: member(timelineViewerId, 'Vivek Vendor'), words: 'Audit attached')
          ..remove('timeline')
          ..remove('postHtml'),
        'bodyHtml': '<p>Audit attached</p>',
        'attachment': {'uploadId': 'f1.pdf', 'fileName': 'Audit.pdf', 'fileSize': 2048},
        'canEdit': true,
      };
      final card = FeedPost(
        id: 'mine',
        slug: 'slug-mine',
        author: _me,
        createdAt: _now,
        title: 'Audit attached',
        body: 'Audit attached',
        kind: ThreadKind.post,
      );
      final box = await open(
        tester,
        editing: card,
        linkedinPass: false,
        routes: {'GET /forum/threads/slug-mine': (_) => mainWhole(), 'PATCH /forum/threads/mine': (_) => mainWhole()},
      );
      expect(_key('composer-file'), findsOneWidget);
      await tester.tap(_key('composer-file-remove'));
      await tester.pumpAndSettle();
      await post(tester);
      final sent = box.sent('PATCH', '/forum/threads/mine');
      expect(sent.containsKey('uploadId'), isTrue);
      expect(sent['uploadId'], isNull, reason: 'null takes the document off');
      expect(sent.containsKey('bodyHtml'), isFalse);
    }, timeout: _limit);

    testWidgets('a post that cannot be read whole is not opened half: the box says so', (tester) async {
      final card = FeedPost(
        id: 'mine',
        slug: 'slug-mine',
        author: _me,
        createdAt: _now,
        title: 'Old words',
        body: 'Old words…',
        kind: ThreadKind.post,
      );
      await open(tester, editing: card, routes: {'GET /forum/threads/slug-mine': (_) => _refusal(500, 'Down')});
      expect(find.text('The post could not be opened. Try again.'), findsOneWidget);
      expect(_key('composer-field'), findsNothing);
    }, timeout: _limit);
  });

  group('the forum\'s word on the reader', () {
    testWidgets('a member whose first posts are read first is told before writing', (tester) async {
      await open(
        tester,
        routes: {
          'GET /forum/me': (_) => {'reputation': 0, 'level': 'NEW', 'requiresApproval': true, 'canModerate': false},
        },
      );
      expect(_key('composer-reviewed'), findsOneWidget);
      expect(find.textContaining('Your first few posts are read by a moderator'), findsOneWidget);
    }, timeout: _limit);
  });

  group('the ways in', () {
    testWidgets('opened on "Add a photo", the box asks the phone for photos at once', (tester) async {
      final phone = _Phone()..photos = [photo('roof.jpg')];
      await open(tester, phone: phone, start: ComposerStart.photo);
      expect(phone.photoAsks, 1);
      expect(_key('composer-photo:0'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('opened on "Add a document", it asks for a document; backing out leaves the box as it was', (
      tester,
    ) async {
      final phone = _Phone();
      final box = await open(tester, phone: phone, start: ComposerStart.document);
      expect(phone.documentAsks, 1);
      expect(_key('composer-file'), findsNothing);
      expect(box.api.to('POST', '/uploads'), isEmpty);
    }, timeout: _limit);

    testWidgets('with the keyboard up, the round buttons ride on top of it', (tester) async {
      await open(tester);
      // A 300 dp keyboard (787.5 px) under the box.
      tester.view.viewInsets = const FakeViewPadding(bottom: 300 * LiLook.refDpr);
      await tester.pumpAndSettle();
      final disc = tester.getRect(_key('composer-more'));
      // The 64 dp foot sits on the keyboard; its 48 dp touch box is centred in it.
      expect(disc.bottom, closeTo(liPhoneSize.height - 300 - 8, 0.5));
      expect(disc.right, closeTo(liPhoneSize.width - 32 / LiLook.refDpr, 0.05));
    }, timeout: _limit);

    testWidgets('Escape on a hardware keyboard closes the "#" list, not the box', (tester) async {
      final box = await open(tester);
      await type(tester, 'Notes #fac');
      expect(_key('composer-hashtags'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(_key('composer-hashtags'), findsNothing);
      expect(box.closed, isFalse);
      // Another "#" opens it again.
      await type(tester, 'Notes #fac #fa');
      expect(_key('composer-hashtags'), findsOneWidget);
    }, timeout: _limit);

    testWidgets('a post in a group keeps its place: the head names the group and only comments can be chosen', (
      tester,
    ) async {
      final card = FeedPost(
        id: 'mine',
        slug: 'slug-mine',
        author: _me,
        createdAt: _now,
        title: 'Group words',
        body: 'Group words',
        bodyHtml: '<p>Group words</p>',
        kind: ThreadKind.post,
        detailLoaded: true,
        group: const FeedGroupRef(id: 'g1', slug: 'cafm-users', name: 'CAFM Users India', kind: FeedGroupKind.group),
      );
      await open(tester, editing: card);
      expect(find.text('CAFM Users India'), findsOneWidget);
      await tester.tap(_key('composer-settings-open'));
      await tester.pumpAndSettle();
      expect(find.text('Who can see your post?'), findsNothing);
      expect(find.text('Who can comment?'), findsOneWidget);
      expect(_key('composer-comments:nobody'), findsOneWidget);
    }, timeout: _limit);
  });

  group('the box as state', () {
    testWidgets('builds the API\'s draft: words, tags, photos, alts, place in the feed', (tester) async {
      final box = await open(tester);
      final state = tester.state(find.byType(PostComposerScreen));
      expect(state, isNotNull);
      // The rules the screen reads, straight from a box made over the same controller.
      final made = PostBox(timeline: box.controller, memberId: timelineViewerId, now: () => _now);
      addTearDown(made.dispose);
      expect(made.canPost, isFalse);
      made.words.text = '#one #two #three #four #five #six words';
      expect(made.canPost, isTrue);
      expect(made.draft().tags, ['one', 'two', 'three', 'four', 'five'], reason: 'five tags at most');
      expect(made.photoRefusal, isNull);
      made.setPoll(const ComposerPoll(question: 'Q?', options: ['A', 'B']));
      expect(made.photoRefusal, ComposerWords.pollTakesNoMedia);
      expect(made.videoRefusal, ComposerWords.pollTakesNoMedia);
      expect(made.documentRefusal, ComposerWords.pollTakesNoMedia);
      made.removePoll();
      expect(made.pollRefusal, isNull);
      expect(made.dirty, isTrue);
      expect(made.keepsDraft, isTrue);
      expect(made.postLabel, 'Post');
      made.setSchedule(_now.add(const Duration(days: 1)));
      expect(made.postLabel, 'Schedule');
      expect(made.draft().scheduledFor, _now.add(const Duration(days: 1)));
    }, timeout: _limit);
  });
}

const _limit = Timeout(Duration(seconds: 60));
