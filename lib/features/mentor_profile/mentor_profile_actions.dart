import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/store_rules.dart';
import '../../core/util/links.dart';
import 'mentor_profile_controller.dart';
import 'mentor_profile_format.dart';
import 'mentor_profile_links.dart';
import 'mentor_profile_models.dart';
import 'request_sheets.dart';
import 'widgets/profile_hero.dart';
import '../payments/checkout_start.dart';
import '../payments/payment_screen.dart' show PaymentOutcome;
import '../mentorship/mentorship_share.dart';

/// What an offering's button does: ask for a session, or buy/request/open it
/// on the website where the app does not take payment yet. Resolves true when
/// something was sent or completed, so a sheet can close behind it.
///
/// [onSheet] is a context inside an offering sheet's own messenger: a refusal (and anything said while the sheet stays
/// open) is drawn there, where the member is looking. What comes with a finished action (the sheet closes behind it)
/// is said through [context], whose messenger outlives the sheet. Without [onSheet] everything is said in [context].
Future<bool> runOfferingAction(
  BuildContext context,
  MentorProfileController c,
  MentorOffering o, {
  BuildContext? onSheet,
}) async {
  // Said while the sheet stays open: on the sheet when there is one.
  void refuse(String message) {
    final where = onSheet != null && onSheet.mounted ? onSheet : context;
    if (where.mounted) showMessage(where, message);
  }

  // A session or programme already asked for is followed up in My Mentoring Sessions (the mentor's answer, then the
  // payment), not asked for a second time: a 1:1 call or a consultation on its Requests, a programme or a plan on
  // Mentors.
  if (o.isRequested && o.myOpenRequestId != null) {
    await c.navigation.purchases(context, request: o.kind == OfferingKind.oneOnOne || o.kind == OfferingKind.query);
    return false;
  }
  if (o.notSoldInApp) {
    refuse(StoreRules.notSoldInApp);
    return false;
  }
  switch (o.kind) {
    case OfferingKind.oneOnOne:
    case OfferingKind.query:
      return showSessionRequestSheet(context, c, o);
    case OfferingKind.resource:
    case OfferingKind.plan:
    case OfferingKind.program:
    case OfferingKind.groupSession:
      String? phone;
      final sharesPhone = o.kind == OfferingKind.program || (o.kind == OfferingKind.plan && o.free);
      if (sharesPhone && await c.needsPhone()) {
        if (!context.mounted) return false;
        phone = await _askPhone(context);
        if (phone == null) return false;
      }
      var outcome = await c.buy(o, phone: phone);
      // The API can still find the number missing (cleared on the website since the
      // profile loaded): ask for it once and send the request again.
      if (outcome.state == CheckoutState.refused && phone == null && sharesPhone && isPhoneRefusal(outcome.message)) {
        if (!context.mounted) return false;
        phone = await _askPhone(context);
        if (phone == null) return false;
        outcome = await c.buy(o, phone: phone);
      }
      if (!context.mounted) return false;
      final done = outcome.state == CheckoutState.completed || outcome.state == CheckoutState.requested;
      if (outcome.message != null) {
        // A sent request's or a taken guide's note is said on the page, which outlives the closing sheet; a refusal
        // stays on the sheet.
        if (done) {
          showMessage(context, outcome.message!);
        } else {
          refuse(outcome.message!);
        }
      }
      if (outcome.state == CheckoutState.pay && outcome.payment != null) {
        // A real payment, in the app's own payment view (it was the website's until 4 Nov 2026).
        final paid = await runCheckout(context, outcome.payment!, title: 'Pay for ${o.title}');
        if (!context.mounted) return false;
        final note = paymentMessage(paid, what: o.title);
        if (paid == PaymentOutcome.success) {
          showMessage(context, note);
          return true;
        }
        refuse(note);
        return false;
      }
      if (outcome.state == CheckoutState.website && outcome.sitePath != null) {
        // Another page of ICR (a group session's), as the app's own screen.
        await openSitePage(context, outcome.sitePath!);
        return false;
      }
      return done;
  }
}

Future<String?> _askPhone(BuildContext context) => showPhoneSheet(
  context,
  title: 'Add My Mobile Number',
  help: 'A plan or programme puts you in touch with the mentor, who needs a way to reach you.',
);

/// The two big buttons of the hero and the pinned bar, for this viewer. The order mirrors the website's
/// (`MentorProfile.tsx`, after the server's `viewerContext`): the owner, a live pairing, a request in play, then the
/// two things a viewer can fix in a minute, then the free request. Paid or trial time is never sold from the hero: the
/// mentor's free 1:1 session is a row on the Offerings tab, whose sheet reads "Book Trial (₹0)".
HeroActions heroActionsFor(BuildContext context, MentorProfileController c) {
  final p = c.profile!;
  final v = p.viewer;

  if (v?.isOwner == true) {
    return HeroActions(
      primaryLabel: 'Edit My Profile',
      // No pinned bar: the hero's button is the one Edit My Profile (owner, 7 Nov 2026).
      barLabel: null,
      primaryIcon: LucideIcons.pencil,
      onPrimary: () => c.navigation.editMentorProfile(context),
    );
  }

  // "Send Message": a live pairing opens its thread; anyone else lands in the mentoring request (its form is a
  // message to the mentor). With no pairing and no right to ask, it is greyed out, as on the website.
  Future<void> message() async {
    if (v?.mentorshipId != null) {
      final id = await c.openConversation();
      if (!context.mounted) return;
      await c.navigation.conversation(context, id);
    } else {
      await showMentoringRequestSheet(context, c);
    }
  }

  final reason = v?.blockedReason?.trim();
  // Only Request Mentoring carries the calendar, and only Request Pending is quiet, as on the website.
  HeroActions ask(String label, VoidCallback? onPrimary, {IconData? icon, bool quiet = false}) => HeroActions(
    primaryLabel: label,
    barLabel: label,
    primaryIcon: icon,
    quiet: quiet,
    onPrimary: onPrimary,
    onMessage: message,
    messageEnabled: v == null || v.mentorshipId != null || v.canRequest,
    // Why the viewer cannot ask, in the API's own words, under the buttons.
    note: reason == null || reason.isEmpty ? null : reason,
  );

  if (v?.mentorshipId != null) {
    return ask('Open Our Mentorship', () => c.navigation.pairing(context, v!.mentorshipId!));
  }
  if (v?.pendingRequestId != null) {
    // The request waits under My Requests; the button opens it rather than standing greyed (the website's link). It
    // is the quiet button, so "already asked" never reads as a fresh "ask".
    return ask('Request Pending', () => c.navigation.myRequests(context), quiet: true);
  }
  return switch (v?.blocker) {
    AskBlocker.noMenteeProfile => ask('Set My Goals First', () => c.navigation.goals(context)),
    // The App Store build offers no plan: the greyed ask, with the API's reason beneath it (see [StoreRules]).
    AskBlocker.planLimit =>
      StoreRules.offersPlans
          ? ask('View Plans', () => openSitePage(context, '/career/plans'))
          : ask('Request Mentoring', null, icon: LucideIcons.calendar),
    // Greyed while the API says the viewer may not ask (`AT_CAPACITY` is retired and never sent now; it lands here).
    _ => ask(
      'Request Mentoring',
      v != null && !v.canRequest ? null : () => showMentoringRequestSheet(context, c),
      icon: LucideIcons.calendar,
    ),
  };
}

/// The hero's Share: the mentorship Share sheet for the mentor's page ([showMentorshipShareSheet]): Send in a private
/// message (the link alone, which the thread draws as the mentor's card), Share via… (the phone's share sheet,
/// `utm_medium=native`) or Copy link.
Future<void> shareMentor(BuildContext context, MentorProfileController c) async {
  final p = c.profile;
  if (p == null) return;
  await _shareSheet(context, c, MentorshipShare.mentor(name: p.name, page: c.repository.link(p)));
}

/// An offering's Share (on its sheet's photo), the same sheet: a group session by its own page, any other offering by
/// the mentor's page, named `<offering> by <mentor>` (owner, 28 Dec 2026: "Mentorship Sessions or any offerings
/// from them can be share to the others").
Future<void> shareOffering(BuildContext context, MentorProfileController c, MentorOffering o) async {
  final p = c.profile;
  if (p == null) return;
  final session = o.groupSessionId;
  final share = o.kind == OfferingKind.groupSession && session != null && session.isNotEmpty
      ? MentorshipShare.groupSession(id: session, title: o.title, host: p.name)
      : MentorshipShare.offering(offering: o.title, mentor: p.name, mentorPage: c.repository.link(p));
  await _shareSheet(context, c, share);
}

/// The Share sheet with the page's own ways out ([MentorProfileNavigation.sendInMessage],
/// [MentorProfileNavigation.share]).
Future<void> _shareSheet(BuildContext context, MentorProfileController c, MentorshipShare share) =>
    showMentorshipShareSheet(context, share, sendInMessage: c.navigation.sendInMessage, shareVia: c.navigation.share);

/// The hero's Copy Link: the page's address (`utm_medium=copy_link`) on the clipboard, and a note saying so.
Future<void> copyMentorLink(BuildContext context, MentorProfileController c) async {
  final p = c.profile;
  if (p == null) return;
  await Clipboard.setData(ClipboardData(text: mentorShareLink(c.repository.link(p), 'copy_link').toString()));
  if (context.mounted) showMessage(context, 'Link copied.');
}

/// The hero's Save: the heart turns at once; a refusal turns it back and says why. Nothing is said on success,
/// as on the website.
Future<void> toggleMentorSave(BuildContext context, MentorProfileController c) async {
  final refusal = await c.toggleSave();
  if (refusal != null && context.mounted) showMessage(context, refusal);
}
