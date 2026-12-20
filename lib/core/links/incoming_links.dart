import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../config.dart';

/// The sites whose `/.well-known/assetlinks.json` vouch for the app, so Android can verify a claim on them.
/// `www.icr.org.in` answers that file with a redirect, so it cannot be verified and is never claimed.
///
/// A build claims one of them, its own ([appLinkHostFor]): `android/app/build.gradle.kts` reads the same
/// `--dart-define` values `AppConfig` does and sets the App Links filter's host (`${appLinkHost}` in
/// AndroidManifest.xml). Keep the two lists the same; `test/incoming_links_test.dart` holds them together.
const appLinkHosts = {'icr.org.in', 'dev.icr.org.in'};

/// The host a build reaching [site] claims: the site's own when it can be verified ([appLinkHosts]), else
/// production's. As `build.gradle.kts` works it out.
String appLinkHostFor(String site) {
  final host = Uri.tryParse(site)?.host.toLowerCase() ?? '';
  return appLinkHosts.contains(host) ? host : Uri.parse(AppConfig.productionSite).host;
}

/// [uri] when it is an https page of the website this build reaches ([site], `AppConfig.siteUrl` by default); null for
/// anything else: the other ICR site, another site, `http`, `www.`, the sign-in return's `in.org.icr:` scheme.
///
/// A page of the other ICR site is never moved onto this build's site: production and dev hold different records
/// (production started afresh on 13 Nov 2026, dev keeps the archive), so a dev build would show another record, or
/// none, for a production link. The build claims only its own site, and [IncomingLinks] gives the other one's pages
/// back to the browser.
Uri? appLinkTarget(Uri uri, {String? site}) {
  final own = Uri.parse(site ?? AppConfig.siteUrl);
  if (uri.scheme != 'https' || uri.host.toLowerCase() != own.host.toLowerCase()) return null;
  if (uri.hasPort && uri.port != 443) return null;
  final page = StringBuffer(uri.path.isEmpty ? '/' : uri.path);
  if (uri.hasQuery) page.write('?${uri.query}');
  if (uri.hasFragment) page.write('#${uri.fragment}');
  return Uri.parse('${own.origin}$page');
}

/// Opens one page of the website in the signed-in app (`IncomingLinkHost`).
typedef IncomingLinkOpener = Future<void> Function(Uri uri);

/// Pages of the ICR website opened from outside the app: a link tapped in Chrome, WhatsApp or an email that Android
/// gave to the app (owner, 14 Dec 2026: a chapter's link opened the website signed out, offering Join Chapter to a
/// member of it).
///
/// The phone's side (`IncomingLinksChannel.kt`) hands each address over once on [channelName]: the one the app was
/// opened with when Dart first asks (`listen`), every later one as it comes (`link`). This keeps the pages of the
/// build's own site, as [appLinkTarget] reads them, and holds the latest until the signed-in app is there to open it
/// ([attach], by `IncomingLinkHost` around the shell): signed out, it waits for the sign-in and opens right after,
/// and the sign-in screen says so ([waiting], `IncomingLinkNotice`).
///
/// It never gives an address to url_launcher, which Android would hand straight back to the app. What the app does
/// not open (another site's page, or the visitor's choice on the sign-in screen) goes to the phone's browser by name
/// ([browse]), which Android does not send back.
class IncomingLinks {
  IncomingLinks({
    MethodChannel? channel,
    DateTime Function()? clock,
    this.repeatWindow = const Duration(milliseconds: 300),
    this.site,
  }) : _channel = channel ?? const MethodChannel(channelName),
       _clock = clock ?? DateTime.now;

  static const channelName = 'org.icr.icr_mobile/links';

  /// The app's own, started in `main()`.
  static final instance = IncomingLinks();

  final MethodChannel _channel;
  final DateTime Function() _clock;

  /// How soon the same address again is taken for one delivery handed over twice. The phone's side already hands each
  /// intent over once (the launch link once, then one per `onNewIntent`), so this is kept well under the second a
  /// person needs to open a page, go Back and tap the same link again, which must open it again.
  final Duration repeatWindow;

  /// The website the build reaches; `AppConfig.siteUrl` when null (tests give their own).
  final String? site;

  bool _started = false;
  final ValueNotifier<Uri?> _waiting = ValueNotifier(null);
  IncomingLinkOpener? _opener;
  bool _shellUp = false;
  String? _lastOpened;
  DateTime? _lastOpenedAt;

  /// The page waiting for the signed-in app; null when none is.
  Uri? get pending => _waiting.value;

  /// [pending], to listen to (the sign-in screen's notice).
  ValueListenable<Uri?> get waiting => _waiting;

  /// Whether the signed-in app has been on screen since the last sign-in: a link may then open over whatever is open.
  /// Before that (a sign-up step still on screen over the app), `IncomingLinkHost` waits.
  bool get shellUp => _shellUp;

  /// Starts taking the phone's addresses, the one the app was opened with first. Off Android (a test, iOS) there is
  /// nothing to take.
  Future<void> start() async {
    if (_started) return;
    _started = true;
    _channel.setMethodCallHandler(_onCall);
    try {
      final waiting = await _channel.invokeListMethod<String>('listen');
      for (final url in waiting ?? const <String>[]) {
        receive(url);
      }
    } on MissingPluginException {
      // No phone side: nothing comes.
    } on PlatformException {
      // Nothing to take.
    }
  }

  Future<Object?> _onCall(MethodCall call) async {
    if (call.method == 'link' && call.arguments is String) receive(call.arguments as String);
    return null;
  }

  /// Takes one address from the phone: a page of the build's site is opened now if the signed-in app is there, else
  /// kept for it (the latest one only); an https page of any other site goes to the browser; anything else is dropped.
  void receive(String url) {
    final raw = Uri.tryParse(url.trim());
    if (raw == null) return;
    final target = appLinkTarget(raw, site: site);
    if (target == null) {
      if (raw.scheme == 'https' && raw.host.isNotEmpty) unawaited(_toBrowser(raw));
      return;
    }
    final key = target.toString();
    if (key == pending?.toString()) return;
    final at = _lastOpenedAt;
    if (key == _lastOpened && at != null && _clock().difference(at) < repeatWindow) return;
    _waiting.value = target;
    _flush();
  }

  /// Opens [uri] in the phone's browser (named, so Android does not hand it back to the app), and forgets it if it was
  /// waiting: the visitor chose the browser over signing in. False when no browser could open it.
  Future<bool> browse(Uri uri) {
    if (uri.toString() == pending?.toString()) _waiting.value = null;
    return _toBrowser(uri);
  }

  Future<bool> _toBrowser(Uri uri) async {
    try {
      return await _channel.invokeMethod<bool>('browse', uri.toString()) ?? false;
    } on MissingPluginException {
      return false;
    } on PlatformException {
      return false;
    }
  }

  /// The signed-in app is there: [opener] opens what is waiting, and every page that comes while it stays.
  void attach(IncomingLinkOpener opener) {
    _opener = opener;
    _shellUp = true;
    _flush();
  }

  /// [opener] is gone (signed out, or the app built again for another company); a page that comes now waits.
  void detach(IncomingLinkOpener opener) {
    if (identical(_opener, opener)) _opener = null;
  }

  /// Signed out (`_SessionGate`): the next sign-in's app waits until nothing of the sign-in or sign-up is left over it.
  void signedOut() => _shellUp = false;

  void _flush() {
    final open = _opener;
    final link = pending;
    if (open == null || link == null) return;
    _waiting.value = null;
    _lastOpened = link.toString();
    _lastOpenedAt = _clock();
    unawaited(open(link));
  }

  /// Forgets what it holds, for a test that shares [instance].
  @visibleForTesting
  void reset() {
    _channel.setMethodCallHandler(null);
    _started = false;
    _waiting.value = null;
    _opener = null;
    _shellUp = false;
    _lastOpened = null;
    _lastOpenedAt = null;
  }
}
