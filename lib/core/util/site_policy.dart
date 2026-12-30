import '../config.dart';

/// What the app does with a link that points at the ICR website.
///
/// A page of the website opens in the app: as the app's own screen when it has
/// one (`SiteRoutes.resolver`), else in the app's web view. Only what a web
/// view cannot or should not do stays with the phone: a payment, a file the
/// system should open, `mailto:`/`tel:`, and other people's websites.
class SitePolicy {
  SitePolicy._();

  /// Paths under the website's own host that the phone handles itself: the
  /// API (a payment's return leg, a download), uploaded files, the `.well-known`
  /// files, and `/auth/callback`, where Google / LinkedIn sign-in comes back: the
  /// secure browser tab that started it returns it to the app through its own
  /// intent filter, so neither the app's routing nor the web view may take it.
  static const externalPrefixes = ['/api/', '/uploads/', '/payments/', '/.well-known/', '/auth/callback'];

  /// Files a web view would only offer to download: the system opens them.
  static const externalExtensions = {
    'pdf',
    'ics',
    'zip',
    'doc',
    'docx',
    'xls',
    'xlsx',
    'ppt',
    'pptx',
    'csv',
    'apk',
    'vcf',
  };

  /// The website's origin, as the app is configured to reach it.
  static Uri get site => Uri.parse(AppConfig.siteUrl);

  /// [uri] is a page of the ICR website (the same scheme, host and port).
  static bool isSite(Uri uri, {Uri? site}) {
    final s = site ?? SitePolicy.site;
    return uri.hasAuthority && uri.scheme == s.scheme && uri.host == s.host && _port(uri) == _port(s);
  }

  static int _port(Uri u) => u.hasPort ? u.port : (u.scheme == 'https' ? 443 : 80);

  /// ICR's own addresses, whichever site the app is set to reach: production, with and without "www", and the dev
  /// site. Posts carry links to all three (an older build's repost quotes `https://icr.org.in/community/…`, the dev
  /// site holds the posts made there before 13 Nov 2026), and a page of ICR opens in the app, never the browser
  /// (owner, 29 Dec 2026).
  static const icrHosts = {'icr.org.in', 'www.icr.org.in', 'dev.icr.org.in'};

  /// [uri] as a page of the site the app reaches: [uri] itself when it is one ([isSite]); for an address on another
  /// of ICR's sites ([icrHosts]), the same path, query and fragment on [site]; null for anyone else's address.
  static Uri? onSite(Uri uri, {Uri? site}) {
    final s = site ?? SitePolicy.site;
    if (isSite(uri, site: s)) return uri;
    if (!uri.hasAuthority || (uri.scheme != 'https' && uri.scheme != 'http')) return null;
    if (!icrHosts.contains(uri.host.toLowerCase())) return null;
    return Uri(
      scheme: s.scheme,
      host: s.host,
      port: s.hasPort ? s.port : null,
      path: uri.path,
      query: uri.hasQuery ? uri.query : null,
      fragment: uri.hasFragment ? uri.fragment : null,
    );
  }

  /// A page of the website the phone must handle (a payment, a download),
  /// because a web view in the app would be the wrong place for it.
  static bool staysExternal(Uri uri) {
    final path = uri.path;
    for (final prefix in externalPrefixes) {
      if (path.startsWith(prefix)) return true;
    }
    final dot = path.lastIndexOf('.');
    if (dot > path.lastIndexOf('/') && externalExtensions.contains(path.substring(dot + 1).toLowerCase())) {
      return true;
    }
    return false;
  }

  /// A link the web view may follow itself: a page of the website, a blank
  /// page, or an inline document. Everything else (another site, `mailto:`,
  /// `tel:`, an `intent:`) goes to the phone.
  static WebNavigation navigation(Uri uri, {Uri? site}) {
    if (uri.scheme == 'about' || uri.scheme == 'data' || uri.scheme == 'blob') return WebNavigation.inApp;
    if (uri.scheme != 'http' && uri.scheme != 'https') return WebNavigation.external;
    if (!isSite(uri, site: site)) return WebNavigation.external;
    return staysExternal(uri) ? WebNavigation.external : WebNavigation.inApp;
  }
}

/// Where the web view sends a navigation.
enum WebNavigation { inApp, external }
