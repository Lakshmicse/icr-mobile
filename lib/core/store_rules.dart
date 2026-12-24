import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;

/// What the App Store build leaves out (owner, 15 Nov 2026, before the first App Store submission):
///
/// * **No Google or LinkedIn sign-in on iOS.** App Review guideline 4.8 asks an app that offers a third-party
///   sign-in to offer Sign in with Apple beside it; until the app has one, iOS signs in with email and password
///   only. Android keeps both providers.
/// * **No buying of digital things on iOS.** Guideline 3.1.1 wants In-App Purchase for digital content, so the
///   iOS app sells none of it — membership plans, course places, papers and their bundles, mock sets and group
///   sessions show no buy button. What Apple lets an app sell another way stays: 1:1 mentoring with a person
///   (3.1.3(d)) and tickets to events attended in person or hybrid (3.1.3(e)). A ticket to an online-only event is
///   a one-to-many live service, which 3.1.1 also keeps to In-App Purchase, so the iOS app sells none of those
///   either. The iOS app does not point to the website for what it hides.
/// * **No plan offers on iOS** (owner, 21 Dec 2026, before resubmitting v1.0): with no way to buy a plan, a price
///   list or a "See Plans" / "Upgrade" button reads as an invitation to pay somewhere else, which 3.1.1 and 3.1.3
///   rule out. The Membership screen shows only the plan a member holds and what it includes (no price), and every
///   plan upsell — See Plans, View Plans, Upgrade, Contact Us for a plan, the "Career Pro ranks…" line — is left
///   out. A lock that says a feature is not in the member's plan still says so, without a button.
///
/// `STORE_RULES=ios` or `STORE_RULES=none` overrides the platform, so either set of rules can be tried on any
/// device or simulator.
class StoreRules {
  StoreRules._();

  static const _override = String.fromEnvironment('STORE_RULES');

  static bool get _appStore => switch (_override) {
    'ios' => true,
    'none' => false,
    _ => !kIsWeb && Platform.isIOS,
  };

  /// Google and LinkedIn sign-in may be offered.
  static bool get socialSignIn => !_appStore;

  /// Digital goods (plans, course places, papers, bundles, mock sets, group sessions) may be bought in the app.
  static bool get sellsDigitalGoods => !_appStore;

  /// Plans may be offered: other plans and their prices, and every See Plans / View Plans / Upgrade button.
  static bool get offersPlans => !_appStore;

  /// Whether [path] (a site path, query allowed) is a plans page — `/pricing`, `/pricing/<audience>`, `/career/plans`
  /// — which an iOS menu, search result or assistant chip must not offer while [offersPlans] is false. The member's
  /// own `/membership` pages are not: they show the plan held.
  static bool isPlanOffer(String path) {
    final p = path.split('?').first.split('#').first;
    return p == '/pricing' || p.startsWith('/pricing/') || p == '/career/plans';
  }

  /// The line shown where a buy button would be, when [sellsDigitalGoods] is false.
  static const notSoldInApp = "Purchases aren't available in the iOS app.";
}
