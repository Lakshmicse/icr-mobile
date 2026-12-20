import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_client.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/core/auth/auth_controller.dart';
import 'package:icr_mobile/core/auth/session_user.dart';
import 'package:icr_mobile/core/auth/social_sign_in.dart';
import 'package:icr_mobile/core/auth/token_store.dart';

/// Tokens kept in memory instead of the platform keystore.
class _MemoryTokens extends TokenStore {
  String? access;
  String? refresh;

  @override
  Future<String?> accessToken() async => access;
  @override
  Future<String?> refreshToken() async => refresh;
  @override
  Future<void> save({required String accessToken, required String refreshToken}) async {
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<void> clear() async => access = refresh = null;
}

/// Records each request and answers from a table.
class _Api implements HttpClientAdapter {
  _Api(this.routes);

  final Map<String, Object Function(Map<String, dynamic>? body)> routes;
  final List<(String, Map<String, dynamic>?)> calls = [];

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    final body = options.data is Map ? (options.data as Map).cast<String, dynamic>() : null;
    final key = '${options.method} ${options.path}';
    calls.add((key, body));
    final handler = routes[key];
    if (handler == null) return ResponseBody.fromString('{"message":"Not found"}', 404, headers: _json);
    var result = handler(body);
    // A handler may hold its answer back (a Future), to show what happens while a read is under way.
    if (result is Future<Object>) result = await result;
    if (result is (int, String)) return ResponseBody.fromString(result.$2, result.$1, headers: _json);
    return ResponseBody.fromString(jsonEncode(result), 200, headers: _json);
  }

  static final _json = {
    Headers.contentTypeHeader: [Headers.jsonContentType],
  };

  @override
  void close({bool force = false}) {}
}

/// Plays back a provider round-trip without a browser.
class _FakeSocial extends SocialSignIn {
  _FakeSocial(this.result);
  final SocialResult result;

  @override
  Future<SocialResult> run(SocialProvider provider) async => result;
}

const _session = {
  'accessToken': 'a1',
  'refreshToken': 'r1',
  'user': {'id': 'u1', 'email': 'sam@acme.com', 'firstName': 'Sam', 'lastName': 'Rao', 'role': 'PROFESSIONAL'},
};

AuthController _auth(_Api api, _MemoryTokens tokens, SocialResult result) {
  final client = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return AuthController(api: client, tokens: tokens, social: _FakeSocial(result));
}

/// The person `GET /auth/me` describes.
const _me = {'id': 'u1', 'email': 'sam@acme.com', 'firstName': 'Sam', 'lastName': 'Rao', 'role': 'PROFESSIONAL'};

/// A member who signed in on an earlier visit, before the app resumes the session ([AuthController.restore]), on the
/// test's [clock] when one is given.
AuthController _resume(_Api api, {DateTime Function()? clock}) {
  final tokens = _MemoryTokens()
    ..access = 'a1'
    ..refresh = 'r1';
  final client = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1');
  client.dio.httpClientAdapter = api;
  return AuthController(api: client, tokens: tokens, retryDelay: Duration.zero, clock: clock);
}

/// How many times the person was read (`GET /auth/me`).
int _reads(_Api api) => api.calls.where((c) => c.$1 == 'GET /auth/me').length;

/// Waits (up to a second) until the person was read [times] times: a read is under way, its answer held back.
Future<void> _untilRead(_Api api, int times) async {
  for (var i = 0; i < 100 && _reads(api) < times; i++) {
    await Future<void>.delayed(const Duration(milliseconds: 10));
  }
}

void main() {
  test('a returning member swaps the code, with the app secret, for a session', () async {
    final api = _Api({'POST /auth/social/exchange': (_) => _session});
    final tokens = _MemoryTokens();
    final auth = _auth(api, tokens, const SocialCode('code-1', 'secret-1'));

    final signup = await auth.signInWith(SocialProvider.google);

    expect(signup, isNull);
    expect(api.calls.single.$2, {'code': 'code-1', 'verifier': 'secret-1'});
    expect(auth.status, SessionStatus.signedIn);
    expect(auth.user?.fullName, 'Sam Rao');
    expect(tokens.refresh, 'r1');
  });

  test('the website flow (the server as deployed) swaps the code alone, with no app secret', () async {
    final api = _Api({'POST /auth/social/exchange': (_) => _session});
    final tokens = _MemoryTokens();
    final auth = _auth(api, tokens, const SocialCode('code-2', ''));

    expect(await auth.signInWith(SocialProvider.google), isNull);

    expect(api.calls.single.$2, {'code': 'code-2'}, reason: 'the deployed exchange takes only the one-time code');
    expect(auth.status, SessionStatus.signedIn);
  });

  test('someone new gets the sign-up, which sends the token and the app secret', () async {
    final api = _Api({'POST /auth/register': (_) => _session});
    final tokens = _MemoryTokens();
    final auth = _auth(api, tokens, const SocialSignup('pending-1', 'secret-2'));

    final signup = await auth.signInWith(SocialProvider.linkedin);
    expect(signup, isA<SocialSignup>());
    expect(auth.status, isNot(SessionStatus.signedIn));

    await auth.completeSocialSignup(signup: signup!, firstName: ' Sam ', lastName: 'Rao', phone: '+919876543210');

    final sent = api.calls.single.$2!;
    expect(sent['socialToken'], 'pending-1');
    expect(sent['socialVerifier'], 'secret-2');
    expect(sent['firstName'], 'Sam');
    expect(sent['phone'], '+919876543210', reason: 'the API requires the number on a social sign-up too');
    expect(sent['acceptTerms'], isTrue);
    expect(auth.status, SessionStatus.signedIn);
  });

  test('closing the browser tab changes nothing', () async {
    final api = _Api({});
    final auth = _auth(api, _MemoryTokens(), const SocialCancelled());
    expect(await auth.signInWith(SocialProvider.google), isNull);
    expect(api.calls, isEmpty);
    expect(auth.status, SessionStatus.unknown);
  });

  test("an expired code shows the API's sentence", () async {
    final api = _Api({
      'POST /auth/social/exchange': (_) => (401, '{"statusCode":401,"message":"This sign-in link has expired."}'),
    });
    final auth = _auth(api, _MemoryTokens(), const SocialCode('old', 'secret'));
    await expectLater(
      auth.signInWith(SocialProvider.google),
      throwsA(isA<ApiError>().having((e) => e.message, 'message', 'This sign-in link has expired.')),
    );
  });

  test('only the providers this server has keys for are offered', () async {
    final api = _Api({
      'GET /auth/social/providers': (_) => {
        'providers': ['GOOGLE'],
      },
    });
    final auth = _auth(api, _MemoryTokens(), const SocialCancelled());
    expect(await auth.configuredProviders(), {SocialProvider.google});
  });

  group('resuming a saved session', () {
    const me = {'id': 'u1', 'email': 'sam@acme.com', 'firstName': 'Sam', 'lastName': 'Rao', 'role': 'PROFESSIONAL'};

    AuthController resume(_Api api) {
      final tokens = _MemoryTokens()
        ..access = 'a1'
        ..refresh = 'r1';
      final client = ApiClient(tokens: tokens, baseUrl: 'http://api.test/api/v1');
      client.dio.httpClientAdapter = api;
      return AuthController(api: client, tokens: tokens, retryDelay: Duration.zero);
    }

    test('an API that cannot answer yet is asked again, and then the person is known', () async {
      var asked = 0;
      final api = _Api({'GET /auth/me': (_) => ++asked < 3 ? (503, '{"message":"Busy"}') : me});
      final auth = resume(api);

      await auth.restore();

      expect(asked, 3);
      expect(auth.status, SessionStatus.signedIn);
      expect(auth.user?.id, 'u1');
    });

    test('a launch that keeps failing opens signed in, and the details arrive when the API answers', () async {
      var asked = 0;
      final api = _Api({'GET /auth/me': (_) => ++asked <= 3 ? (429, '{"message":"Too Many Requests"}') : me});
      final auth = resume(api);

      await auth.restore();
      expect(auth.status, SessionStatus.signedIn);
      expect(auth.user, isNull);

      // The background ask, with no delay in the test.
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(auth.user?.id, 'u1');
      expect(asked, 4);
    });

    test('a refused token signs the person out', () async {
      final api = _Api({'GET /auth/me': (_) => (401, '{"message":"Unauthorized"}')});
      final auth = resume(api);

      await auth.restore();

      expect(auth.status, SessionStatus.signedOut);
      expect(auth.user, isNull);
    });
  });

  // The owner, 15 Dec 2026: "even though the few profiles are mentor ... not showing the Mentor Engagements". The app
  // read the person at the start and after a few actions only, so a mentor profile listed, paused or withdrawn while
  // the app stayed open kept the menu's old rows until a restart. `freshen` reads them again: the menu asks each time
  // it opens, and the app each time it comes back to the front.
  group('reading the person again (freshen)', () {
    late DateTime now;
    setUp(() => now = DateTime(2026, 12, 15, 14, 19));

    /// The member resumed and read once, at [now].
    Future<AuthController> resumed(_Api api) async {
      final auth = _resume(api, clock: () => now);
      addTearDown(auth.dispose);
      await auth.restore();
      expect(_reads(api), 1);
      return auth;
    }

    test('the gaps are the decision\'s: 30 seconds when the menu opens, 2 minutes when the app comes back', () {
      expect(AuthController.freshenGap, const Duration(seconds: 30));
      expect(AuthController.resumeGap, const Duration(minutes: 2));
    });

    test('the same person read again tells nobody; a profile listed since then tells the app once', () async {
      var me = <String, Object?>{..._me};
      final api = _Api({'GET /auth/me': (_) => me});
      final auth = await resumed(api);
      final before = auth.user;
      var told = 0;
      auth.addListener(() => told++);

      now = now.add(const Duration(seconds: 31));
      await auth.freshen();
      expect(_reads(api), 2);
      expect(told, 0, reason: 'nothing the session holds changed');
      expect(auth.user, same(before), reason: 'the person the app already has is kept');

      me = {..._me, 'mentorStatus': 'APPROVED'};
      now = now.add(const Duration(seconds: 31));
      await auth.freshen();
      expect(_reads(api), 3);
      expect(told, 1);
      expect(auth.status, SessionStatus.signedIn);
      expect(auth.user?.mentorStatus, 'APPROVED');
      expect(auth.user?.fullName, 'Sam Rao');
    });

    test('not within the gap of the last read, whatever that read found', () async {
      final api = _Api({'GET /auth/me': (_) => _me});
      final auth = await resumed(api);

      await auth.freshen();
      now = now.add(const Duration(seconds: 29));
      await auth.freshen();
      expect(_reads(api), 1, reason: 'the person was read 29 seconds ago, at the start');

      now = now.add(const Duration(seconds: 2));
      await auth.freshen();
      expect(_reads(api), 2);
      await auth.freshen();
      expect(_reads(api), 2, reason: 'a read that found no change is still the last read');

      // Coming back to the front asks for a longer gap.
      now = now.add(const Duration(seconds: 90));
      await auth.freshen(minGap: AuthController.resumeGap);
      expect(_reads(api), 2);
      now = now.add(const Duration(seconds: 31));
      await auth.freshen(minGap: AuthController.resumeGap);
      expect(_reads(api), 3);
    });

    test('one read at a time: a second call while one is under way waits for it and asks nothing more', () async {
      final answer = Completer<Object>();
      var asked = 0;
      final api = _Api({'GET /auth/me': (_) => ++asked == 1 ? _me : answer.future});
      final auth = await resumed(api);
      var told = 0;
      auth.addListener(() => told++);

      now = now.add(const Duration(seconds: 31));
      final first = auth.freshen();
      await _untilRead(api, 2);
      var secondDone = false;
      final second = auth.freshen().then((_) => secondDone = true);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(secondDone, isFalse, reason: 'it waits for the read under way');

      answer.complete({..._me, 'mentorStatus': 'PAUSED'});
      await Future.wait([first, second]);
      expect(_reads(api), 2);
      expect(told, 1);
      expect(auth.user?.mentorStatus, 'PAUSED');
    });

    test('a read that fails keeps the session and tells nobody, and the next call asks again', () async {
      var down = false;
      final api = _Api({'GET /auth/me': (_) => down ? (503, '{"message":"Busy"}') : _me});
      final auth = await resumed(api);
      final before = auth.user;
      var told = 0;
      auth.addListener(() => told++);

      down = true;
      now = now.add(const Duration(seconds: 31));
      await auth.freshen();
      expect(_reads(api), 2);
      expect(auth.status, SessionStatus.signedIn);
      expect(auth.user, same(before));
      expect(told, 0);

      // Nothing was learnt, so the gap still runs from the last good read.
      down = false;
      await auth.freshen();
      expect(_reads(api), 3);
      expect(told, 0, reason: 'the person read at last is the same');
    });

    test('nothing is read while nobody is signed in', () async {
      final api = _Api({'GET /auth/me': (_) => _me});
      final auth = _auth(api, _MemoryTokens(), const SocialCancelled());
      addTearDown(auth.dispose);
      await auth.freshen();
      expect(auth.status, SessionStatus.unknown);

      await auth.restore();
      expect(auth.status, SessionStatus.signedOut);
      await auth.freshen();
      expect(api.calls, isEmpty);
    });

    test('an answer that comes after a sign-out is dropped', () async {
      final answer = Completer<Object>();
      var asked = 0;
      final api = _Api({
        'GET /auth/me': (_) => ++asked == 1 ? _me : answer.future,
        'POST /auth/logout': (_) => const <String, Object>{},
      });
      final auth = await resumed(api);

      now = now.add(const Duration(seconds: 31));
      final reading = auth.freshen();
      await _untilRead(api, 2);
      await auth.signOut();
      answer.complete({..._me, 'mentorStatus': 'APPROVED'});
      await reading;

      expect(auth.status, SessionStatus.signedOut);
      expect(auth.user, isNull);
    });

    test('an answer asked before the session was read another way does not overwrite the newer one', () async {
      final older = Completer<Object>();
      var asked = 0;
      final api = _Api({
        'GET /auth/me': (_) => switch (++asked) {
          2 => older.future,
          3 => {..._me, 'mentorStatus': 'APPROVED'},
          _ => _me,
        },
      });
      final auth = await resumed(api);

      now = now.add(const Duration(seconds: 31));
      final reading = auth.freshen();
      await _untilRead(api, 2);
      // Become a Mentor reads the session again once a profile is submitted (`refreshUser`): listed at once.
      await auth.refreshUser();
      expect(auth.user?.mentorStatus, 'APPROVED');
      older.complete({..._me, 'mentorStatus': 'DRAFT'});
      await reading;

      expect(auth.user?.mentorStatus, 'APPROVED');
    });

    test('nothing happens once the session is disposed, not even when an answer arrives', () async {
      final answer = Completer<Object>();
      var asked = 0;
      final api = _Api({'GET /auth/me': (_) => ++asked == 1 ? _me : answer.future});
      final auth = _resume(api, clock: () => now);
      await auth.restore();

      now = now.add(const Duration(seconds: 31));
      final reading = auth.freshen();
      await _untilRead(api, 2);
      auth.dispose();
      answer.complete({..._me, 'mentorStatus': 'APPROVED'});
      // A disposed notifier that told anyone would throw here.
      await reading;
      now = now.add(const Duration(minutes: 5));
      await auth.freshen();
      expect(_reads(api), 2);
    });

    test('refreshUser is unchanged: it tells the app each time it reads, changed or not', () async {
      final api = _Api({'GET /auth/me': (_) => _me});
      final auth = await resumed(api);
      var told = 0;
      auth.addListener(() => told++);

      await auth.refreshUser();
      await auth.refreshUser();
      // The profile page relies on it to have the menu read its headline again after a save (D4).
      expect(told, 2);
      expect(_reads(api), 3);
    });
  });

  // `freshen` tells the app only of a change, so two reads of one person must compare equal.
  group('two reads of the person', () {
    final full = <String, Object?>{
      ..._me,
      'avatarUrl': '/uploads/sam.jpg',
      'emailVerified': true,
      'companyId': 'c-greenleaf',
      'mentorStatus': 'DRAFT',
      'mentorsSomeone': false,
      'learningRoles': ['TRAINER', 'COURSE_ADMIN'],
      'learningPartner': true,
      'permissions': ['events:manage', 'chapters:manage'],
      'scopedPermissions': ['chapters:manage'],
    };

    test('are the same when every value is, whatever order the API lists the keys in', () {
      final a = SessionUser.fromJson(full);
      final b = SessionUser.fromJson({
        ...full,
        'learningRoles': ['COURSE_ADMIN', 'TRAINER'],
        'permissions': ['chapters:manage', 'events:manage'],
      });
      expect(b, a);
      expect(b.hashCode, a.hashCode);
    });

    test('differ when any value the app keeps differs', () {
      final a = SessionUser.fromJson(full);
      final changes = <String, Object?>{
        'id': 'u2',
        'email': 'sam@other.test',
        'firstName': 'Samuel',
        'lastName': 'R',
        'role': 'COMPANY_ADMIN',
        'avatarUrl': '/uploads/new.jpg',
        'emailVerified': false,
        'companyId': 'c-other',
        'mentorStatus': 'APPROVED',
        'mentorsSomeone': true,
        'learningRoles': ['TRAINER'],
        'learningPartner': false,
        'permissions': ['events:manage'],
        'scopedPermissions': <String>[],
      };
      // One change for every value the person is read with.
      expect(changes.keys.toSet(), full.keys.toSet());
      for (final MapEntry(:key, :value) in changes.entries) {
        expect(SessionUser.fromJson({...full, key: value}), isNot(a), reason: key);
      }
    });
  });

  // The owner's decision D3: the person is read again when the app comes back to the front, at most every 2 minutes.
  group('coming back to the front', () {
    late DateTime now;
    setUp(() => now = DateTime(2026, 12, 15, 14, 19));

    test('reads the person again, at most every 2 minutes, and only on coming back', () async {
      final api = _Api({'GET /auth/me': (_) => _me});
      final auth = _resume(api, clock: () => now);
      addTearDown(auth.dispose);
      await auth.restore();
      // The app's first screen listens to the session for as long as the app runs.
      auth.addListener(() {});

      now = now.add(const Duration(seconds: 90));
      auth.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(_reads(api), 1, reason: 'read 90 seconds ago');

      now = now.add(const Duration(seconds: 31));
      for (final away in [AppLifecycleState.inactive, AppLifecycleState.hidden, AppLifecycleState.paused]) {
        auth.didChangeAppLifecycleState(away);
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(_reads(api), 1, reason: 'going to the background reads nothing');

      auth.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await _untilRead(api, 2);
      expect(_reads(api), 2);
    });

    test('a session nothing shows reads nothing', () async {
      final api = _Api({'GET /auth/me': (_) => _me});
      final auth = _resume(api, clock: () => now);
      addTearDown(auth.dispose);
      await auth.restore();

      now = now.add(const Duration(minutes: 3));
      auth.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(const Duration(milliseconds: 50));
      expect(_reads(api), 1);
    });

    testWidgets('the app\'s session watches the app from restore() on, and stops once disposed', (tester) async {
      final api = _Api({'GET /auth/me': (_) => _me});
      final auth = _resume(api, clock: () => now);
      await tester.runAsync(auth.restore);
      auth.addListener(() {});
      addTearDown(() => tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed));

      /// The app goes to the background and comes back, as the platform tells it, then waits (up to a second) for
      /// [reads] reads of the person.
      Future<void> backInFront(int reads) => tester.runAsync(() async {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
        await _untilRead(api, reads);
      });

      now = now.add(const Duration(minutes: 3));
      await backInFront(2);
      expect(_reads(api), 2, reason: 'the app came back after three minutes');

      auth.dispose();
      now = now.add(const Duration(minutes: 3));
      await backInFront(3);
      expect(_reads(api), 2, reason: 'a disposed session watches nothing');
    });
  });
}
