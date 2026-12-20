import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';

import '../api/api_client.dart';
import '../api/api_error.dart';
import '../store_rules.dart';
import 'session_user.dart';
import 'social_sign_in.dart';
import 'token_store.dart';

enum SessionStatus { unknown, signedOut, signedIn }

/// Who is signed in. Drives the app's first screen.
class AuthController extends ChangeNotifier with WidgetsBindingObserver {
  AuthController({
    required this.api,
    required this.tokens,
    SocialSignIn? social,
    this.retryDelay = const Duration(seconds: 1),
    DateTime Function()? clock,
  }) : social = social ?? SocialSignIn(),
       _now = clock ?? DateTime.now {
    api.onSessionExpired = _expire;
  }

  final ApiClient api;
  final TokenStore tokens;
  final SocialSignIn social;

  /// The pause before asking the API for the person again, after an answer that
  /// was not a refusal. It grows with each try.
  final Duration retryDelay;

  /// The least time [freshen] leaves between two reads of the person when the menu opens.
  static const freshenGap = Duration(seconds: 30);

  /// The least time it leaves when the app comes back to the front.
  static const resumeGap = Duration(minutes: 2);

  /// The time now; a test brings its own clock.
  final DateTime Function() _now;

  SessionStatus _status = SessionStatus.unknown;
  SessionUser? _user;
  bool _expired = false;
  bool _disposed = false;

  /// When the API last said who is signed in (a sign-in, `GET /auth/me`); null while nobody is known.
  DateTime? _readAt;

  /// How many times the session was set ([_set]): an answer [freshen] asked for before the latest is dropped.
  int _sets = 0;

  /// The [freshen] read under way: a second call waits for it rather than asking again.
  Future<void>? _freshening;

  /// The binding watched for the app coming back to the front, from [restore] on; null before there is one.
  WidgetsBinding? _lifecycle;

  SessionStatus get status => _status;
  SessionUser? get user => _user;

  /// True once, after a session ran out under the person's feet.
  bool takeExpiredNotice() {
    final was = _expired;
    _expired = false;
    return was;
  }

  /// Resumes a saved session, if there is one.
  ///
  /// The API not answering (a slow start, a busy server, a rate limit, a bad
  /// connection) is not a refusal: the person is asked for a few times before the
  /// app opens without their name and photo, and it keeps asking after that, so
  /// the header fills in without a restart.
  ///
  /// This is how the app starts the session (`lib/app.dart`), so from here on the
  /// person is also read again whenever the app comes back to the front
  /// ([freshen], at most every [resumeGap]).
  Future<void> restore() async {
    _watchForeground();
    if (await tokens.refreshToken() == null) {
      _set(SessionStatus.signedOut, null);
      return;
    }
    for (var attempt = 0; attempt < 3; attempt++) {
      if (attempt > 0) await Future<void>.delayed(retryDelay * attempt);
      switch (await _loadUser()) {
        case _UserLoad.loaded:
          return;
        case _UserLoad.refused:
          await tokens.clear();
          _set(SessionStatus.signedOut, null);
          return;
        case _UserLoad.failed:
          break;
      }
    }
    // Offline at launch: keep the session and let the screens retry.
    _set(SessionStatus.signedIn, null);
    unawaited(_loadUserLater());
  }

  Future<_UserLoad> _loadUser() async {
    try {
      final res = await api.dio.get<Map<String, dynamic>>('/auth/me');
      _set(SessionStatus.signedIn, SessionUser.fromJson(res.data!));
      return _UserLoad.loaded;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      return status == 401 || status == 403 ? _UserLoad.refused : _UserLoad.failed;
    }
  }

  /// After opening without the person: ask again, less often each time, until
  /// they are known, the API refuses, or they sign out.
  Future<void> _loadUserLater() async {
    for (var attempt = 1; attempt <= 6; attempt++) {
      await Future<void>.delayed(retryDelay * attempt * 4);
      if (_disposed || _status != SessionStatus.signedIn || _user != null) return;
      if (await _loadUser() != _UserLoad.failed) return;
    }
  }

  /// `POST /auth/login`. Throws [ApiError] with a sentence to show.
  Future<void> signIn({required String email, required String password, required bool rememberMe}) async {
    try {
      final res = await api.dio.post<Map<String, dynamic>>(
        '/auth/login',
        data: {'email': email.trim(), 'password': password, 'rememberMe': rememberMe},
      );
      await _adopt(res.data!);
    } catch (e) {
      final error = ApiError.from(e);
      // The API answers "Invalid credentials" for both an unknown email and a
      // wrong password; say it the way the website does.
      if (error.statusCode == 401 && error.message == 'Invalid credentials') {
        throw ApiError('Invalid email or password.', statusCode: 401);
      }
      throw error;
    }
  }

  // --- Google / LinkedIn -----------------------------------------------------

  /// `GET /auth/social/providers`: the ones with keys on this server. The
  /// buttons for the others are drawn disabled, as on the website.
  Future<Set<SocialProvider>> configuredProviders() async {
    // The App Store build offers none (guideline 4.8, until Sign in with Apple is built): see [StoreRules].
    if (!StoreRules.socialSignIn) return const {};
    try {
      final res = await api.dio.get<Map<String, dynamic>>('/auth/social/providers');
      final names = (res.data?['providers'] as List? ?? const []).cast<String>().toSet();
      return {
        for (final p in SocialProvider.values)
          if (names.contains(p.apiName)) p,
      };
    } catch (_) {
      return const {};
    }
  }

  /// Runs the provider round-trip. Someone with an ICR account comes back
  /// signed in (returns null); someone new comes back with a [SocialSignup]
  /// for the short sign-up. Closing the tab changes nothing. Throws [ApiError].
  Future<SocialSignup?> signInWith(SocialProvider provider) async {
    final result = await social.run(provider);
    switch (result) {
      case SocialCancelled():
        return null;
      case SocialSignup():
        return result;
      case SocialCode(:final code, :final verifier):
        try {
          final res = await api.dio.post<Map<String, dynamic>>(
            '/auth/social/exchange',
            data: {'code': code, if (verifier.isNotEmpty) 'verifier': verifier},
          );
          await _adopt(res.data!);
          return null;
        } catch (e) {
          throw ApiError.from(e);
        }
    }
  }

  /// `POST /auth/social/pending`: what the provider told us, to prefill sign-up.
  Future<PendingSocialProfile> readPending(String token) async {
    try {
      final res = await api.dio.post<Map<String, dynamic>>('/auth/social/pending', data: {'token': token});
      return PendingSocialProfile.fromJson(res.data!);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// Sends the 6-digit sign-up code. Off production the API hands the code
  /// back instead of mailing it; that comes back here to show on screen.
  Future<String?> sendEmailCode(String email) async {
    try {
      final res = await api.dio.post<Map<String, dynamic>>('/auth/email/send-code', data: {'email': email});
      return res.data?['code'] as String?;
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<void> verifyEmailCode(String email, String code) async {
    try {
      await api.dio.post<void>('/auth/email/verify-code', data: {'email': email, 'code': code});
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// `POST /auth/phone/send-otp`: texts the sign-up OTP to an Indian number (the gateway reaches no other). Off
  /// production the API hands the code back instead of texting it; that comes back here to show on screen.
  Future<String?> sendPhoneOtp(String phone) async {
    try {
      final res = await api.dio.post<Map<String, dynamic>>('/auth/phone/send-otp', data: {'phone': phone});
      return res.data?['code'] as String?;
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<void> verifyPhoneOtp(String phone, String code) async {
    try {
      await api.dio.post<void>('/auth/phone/verify-otp', data: {'phone': phone, 'code': code});
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// `POST /auth/register` with the provider's token (and the app's secret
  /// that unlocks it): the account is made and signed in.
  Future<void> completeSocialSignup({
    required SocialSignup signup,
    required String firstName,
    required String lastName,
    required String phone,
  }) async {
    try {
      final res = await api.dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'socialToken': signup.token,
          if (signup.verifier.isNotEmpty) 'socialVerifier': signup.verifier,
          'firstName': firstName.trim(),
          'lastName': lastName.trim(),
          'phone': phone,
          'acceptTerms': true,
          'termsVersion': termsVersion,
        },
      );
      await _adopt(res.data!);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// The terms "Agree & join" accepts; the website's `TERMS_VERSION`.
  static const termsVersion = '2026-07-01';

  /// `POST /auth/register` with an email and password, after the 6-digit code
  /// has been checked (`verifyEmailCode`) and, for an Indian number, the OTP
  /// (`verifyPhoneOtp`): the account is made and signed in, as the website's
  /// "About you" screen does. The API has required [phone] since 29 Oct 2026
  /// (the sign-ups the app sent without one were refused: "Enter your mobile
  /// number"). A taken address is a 409.
  Future<void> register({
    required String email,
    required String password,
    required String firstName,
    required String lastName,
    required String phone,
  }) async {
    try {
      final res = await api.dio.post<Map<String, dynamic>>(
        '/auth/register',
        data: {
          'firstName': firstName.trim(),
          'lastName': lastName.trim(),
          'email': email.trim().toLowerCase(),
          'password': password,
          'phone': phone,
          'acceptTerms': true,
          'termsVersion': termsVersion,
        },
      );
      await _adopt(res.data!);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// `POST /auth/forgot-password`: the API emails a reset link (which opens the
  /// website) when the address has an account, and answers the same either way.
  Future<void> requestPasswordReset(String email) async {
    try {
      await api.dio.post<void>('/auth/forgot-password', data: {'email': email.trim()});
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  /// Takes a fresh token pair the API handed back (switching company, founding
  /// one): every later call uses it. The person is read again, since their role
  /// rides in the token; [user] spares that read when the response carried it.
  Future<void> adoptSession({
    required String accessToken,
    required String refreshToken,
    Map<String, dynamic>? user,
  }) async {
    await tokens.save(accessToken: accessToken, refreshToken: refreshToken);
    if (user != null) {
      _set(SessionStatus.signedIn, SessionUser.fromJson(user));
    } else {
      await refreshUser();
    }
  }

  /// Signs out on this phone without telling the API, for an account that is
  /// already gone (deleted) and whose tokens the API no longer knows.
  Future<void> forgetSession() async {
    await tokens.clear();
    _set(SessionStatus.signedOut, null);
  }

  Future<void> _adopt(Map<String, dynamic> data) async {
    await tokens.save(accessToken: data['accessToken'] as String, refreshToken: data['refreshToken'] as String);
    _set(SessionStatus.signedIn, SessionUser.fromJson(data['user'] as Map<String, dynamic>));
  }

  Future<void> signOut() async {
    final refreshToken = await tokens.refreshToken();
    await tokens.clear();
    _set(SessionStatus.signedOut, null);
    if (refreshToken != null) {
      try {
        await api.dio.post<void>('/auth/logout', data: {'refreshToken': refreshToken});
      } catch (_) {
        // Signing out locally is what matters; the token expires on its own.
      }
    }
  }

  Future<void> refreshUser() async {
    try {
      final res = await api.dio.get<Map<String, dynamic>>('/auth/me');
      _set(SessionStatus.signedIn, SessionUser.fromJson(res.data!));
    } catch (_) {}
  }

  /// Reads the person again (`GET /auth/me`) and tells the app only when something the session holds changed: a
  /// mentor profile listed, paused or withdrawn, a first mentee, another name, photo or role. The website reads the
  /// session on every page; the app read it at the start and after a few actions ([refreshUser]), so the menu's
  /// Mentorship rows showed what the member was until the app was restarted (owner, 15 Dec 2026). Now the menu asks
  /// each time it opens, and the app each time it comes back to the front ([resumeGap]).
  ///
  /// Only while signed in, and not within [minGap] of the last read; one read at a time (a second call waits for the
  /// first). A read that fails keeps the session as it is and tells nobody, and the next call asks again. An answer is
  /// dropped when the session was set another way while it was asked (a sign-out, another account, [refreshUser]).
  Future<void> freshen({Duration minGap = freshenGap}) {
    if (_disposed || _status != SessionStatus.signedIn) return Future<void>.value();
    final running = _freshening;
    if (running != null) return running;
    final last = _readAt;
    if (last != null && _now().difference(last) < minGap) return Future<void>.value();
    return _freshening = _freshen().whenComplete(() => _freshening = null);
  }

  Future<void> _freshen() async {
    final asked = _sets;
    final SessionUser user;
    try {
      final res = await api.dio.get<Map<String, dynamic>>('/auth/me');
      user = SessionUser.fromJson(res.data!);
    } catch (_) {
      // Offline, busy or refused: the session stays (a token the API refuses is the API client's to end).
      return;
    }
    if (_disposed || _status != SessionStatus.signedIn || _sets != asked) return;
    if (user == _user) {
      _readAt = _now();
      return;
    }
    _set(SessionStatus.signedIn, user);
  }

  /// Watches for the app coming back to the front, once Flutter's binding exists. The app has one by the time it calls
  /// [restore]; a plain unit test has none, and its controller watches nothing.
  void _watchForeground() {
    if (_lifecycle != null || _disposed) return;
    try {
      _lifecycle = WidgetsBinding.instance..addObserver(this);
    } catch (_) {
      // No binding yet.
    }
  }

  /// Back in front: the person is read again, at most every [resumeGap]. Only while something shows the session, as
  /// the app's first screen does for as long as the app runs.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && hasListeners) unawaited(freshen(minGap: resumeGap));
  }

  void _expire() {
    if (_status != SessionStatus.signedIn) return;
    _expired = true;
    tokens.clear();
    _set(SessionStatus.signedOut, null);
  }

  void _set(SessionStatus status, SessionUser? user) {
    if (_disposed) return;
    _status = status;
    _user = user;
    _sets++;
    // The person as the API has just described them (a sign-in, a read); with nobody known, nothing was read.
    _readAt = user == null ? null : _now();
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _lifecycle?.removeObserver(this);
    _lifecycle = null;
    super.dispose();
  }
}

/// A first-time social user, as the provider described them.
class PendingSocialProfile {
  const PendingSocialProfile({
    required this.provider,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.emailVerified,
    this.avatarUrl,
  });

  final String provider;
  final String email;
  final String firstName;
  final String lastName;
  final String? avatarUrl;

  /// False when the provider would not vouch for the address: sign-up then
  /// asks for the emailed 6-digit code, as on the website.
  final bool emailVerified;

  factory PendingSocialProfile.fromJson(Map<String, dynamic> json) => PendingSocialProfile(
    provider: json['provider'] as String? ?? '',
    email: json['email'] as String? ?? '',
    firstName: json['firstName'] as String? ?? '',
    lastName: json['lastName'] as String? ?? '',
    avatarUrl: json['avatarUrl'] as String?,
    emailVerified: json['emailVerified'] != false,
  );
}

enum _UserLoad { loaded, refused, failed }
