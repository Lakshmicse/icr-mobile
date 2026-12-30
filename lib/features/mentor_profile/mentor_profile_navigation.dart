import 'package:flutter/material.dart';

import '../../core/util/links.dart';
import '../become_mentor/become_mentor_screen.dart';
import '../mentorship_my/hub/my_mentoring_page.dart' show openMenteeSessions;
import '../mentorship_my/pairing_screen.dart';
import '../mentorship_my/sessions/sides.dart' show MenteeTab;
import '../messaging/messaging_launcher.dart';
import '../messaging/send_in_message.dart';
import '../notifications/notifications_screen.dart' show openNotifications;
import '../support/raise_ticket_sheet.dart' show showRaiseTicketSheet;
import '../support/support_routes.dart' show openSupportTicket;
import 'mentor_profile_links.dart';
import 'mentor_profile_models.dart';
import 'mentor_profile_screen.dart' show mentorProfileRoute;

/// Where a mentor's profile hands over to the rest of the app: the person's goals, their purchases and requests, a
/// pairing, a conversation, the bell, the mentor application, another mentor, the directory, a report to ICR, the
/// phone's share sheet and a private message with the page in it. Each opens the app's own screen unless a callback
/// replaces it (a test records them; the lead can wire others), so nothing here sends the person to the website.
class MentorProfileNavigation {
  const MentorProfileNavigation({
    this.onGoals,
    this.onPurchases,
    this.onPairing,
    this.onConversation,
    this.onNotifications,
    this.onEditMentorProfile,
    this.onMyRequests,
    this.onMentor,
    this.onDirectory,
    this.onReportProblem,
    this.onShare,
    this.onSendInMessage,
  });

  /// "Set My Goals First": My Mentoring Sessions on its Goals tab, where a mentee profile is made.
  final void Function(BuildContext context)? onGoals;

  /// A session or programme already asked for: My Mentoring Sessions, where it is followed up.
  final void Function(BuildContext context)? onPurchases;

  /// "Open Our Mentorship": the pairing's page, by its id.
  final void Function(BuildContext context, String mentorshipId)? onPairing;

  /// "Send message" on a live pairing: the thread, by its id (null: the API gave none).
  final void Function(BuildContext context, String? conversationId)? onConversation;

  /// The bell.
  final void Function(BuildContext context)? onNotifications;

  /// "Edit My Profile" on the mentor's own page.
  final void Function(BuildContext context)? onEditMentorProfile;

  /// "Request Pending": My Mentoring Sessions on Requests, where the request waits for the mentor (the website's
  /// `/mentorship/my?tab=purchases&sub=requests`).
  final void Function(BuildContext context)? onMyRequests;

  /// A Similar Mentor's "View": that mentor's profile, by its mentor profile id.
  final void Function(BuildContext context, String mentorProfileId)? onMentor;

  /// Similar Mentors' "Explore All": Find Mentors.
  final void Function(BuildContext context)? onDirectory;

  /// "Report a Problem with This Mentor": a request to ICR about this profile.
  final void Function(BuildContext context, MentorProfile profile)? onReportProblem;

  /// The Share sheet's "Share via…": the phone's share sheet with the page's tagged address.
  final void Function(BuildContext context, String title, Uri link)? onShare;

  /// The Share sheet's "Send in a private message": the New message sheet, the conversation opening with [text]
  /// waiting in its box.
  final void Function(BuildContext context, String text)? onSendInMessage;

  Future<void> goals(BuildContext context) async {
    final open = onGoals;
    if (open != null) return open(context);
    await openMenteeSessions(context, tab: MenteeTab.goals);
  }

  /// What the member already asked for or bought from this mentor: My Mentoring Sessions on Requests for a 1:1 call
  /// or a written consultation asked for and not booked yet ([request]), else on Mentors, where a programme or a plan
  /// waits for the mentor's answer and then for its payment.
  Future<void> purchases(BuildContext context, {bool request = false}) async {
    final open = onPurchases;
    if (open != null) return open(context);
    await openMenteeSessions(context, tab: request ? MenteeTab.requests : MenteeTab.mentors);
  }

  /// The free mentoring request in play with this mentor: My Mentoring Sessions on Requests.
  Future<void> myRequests(BuildContext context) async {
    final open = onMyRequests;
    if (open != null) return open(context);
    await openMenteeSessions(context, tab: MenteeTab.requests);
  }

  Future<void> pairing(BuildContext context, String mentorshipId) async {
    final open = onPairing;
    if (open != null) return open(context, mentorshipId);
    await openPairing(context, mentorshipId);
  }

  Future<void> conversation(BuildContext context, String? conversationId) async {
    final open = onConversation;
    if (open != null) return open(context, conversationId);
    if (conversationId == null || conversationId.isEmpty) {
      await MessagingLauncher.openInbox(context);
    } else {
      await MessagingLauncher.openConversation(context, conversationId);
    }
  }

  Future<void> notifications(BuildContext context) async {
    final open = onNotifications;
    if (open != null) return open(context);
    await openNotifications(context);
  }

  Future<void> editMentorProfile(BuildContext context) async {
    final open = onEditMentorProfile;
    if (open != null) return open(context);
    await openBecomeMentor(context);
  }

  /// Another mentor's profile, pushed over this one.
  Future<void> mentor(BuildContext context, String mentorProfileId) async {
    final open = onMentor;
    if (open != null) return open(context, mentorProfileId);
    await Navigator.of(
      context,
    ).push(MaterialPageRoute<void>(builder: (route) => mentorProfileRoute(route, mentorProfileId)));
  }

  /// Find Mentors (`/mentorship/mentors`, the app's own directory).
  Future<void> directory(BuildContext context) async {
    final open = onDirectory;
    if (open != null) return open(context);
    await openSitePage(context, '/mentorship/mentors');
  }

  /// "Get help from ICR" about this mentor, as the website's `GetHelpButton` raises it (category Mentoring, about the
  /// mentor's profile, labelled with their name); once sent, the new request opens, as the website opens it.
  Future<void> reportProblem(BuildContext context, MentorProfile profile) async {
    final open = onReportProblem;
    if (open != null) return open(context, profile);
    final raised = await showRaiseTicketSheet(
      context,
      category: 'MENTORSHIP',
      contextType: 'MENTOR',
      contextId: profile.id,
      contextLabel: profile.name,
    );
    if (raised == null || !context.mounted) return;
    await openSupportTicket(context, raised.id);
  }

  /// The phone's share sheet, standing in for the website's share menu.
  Future<void> share(BuildContext context, String title, Uri link) async {
    final open = onShare;
    if (open != null) return open(context, title, link);
    await shareMentorLink(title, link);
  }

  /// "Send in a private message" ([sendInPrivateMessage]): anyone on ICR, the conversation opening with [text]
  /// waiting in its box.
  Future<void> sendInMessage(BuildContext context, String text) async {
    final open = onSendInMessage;
    if (open != null) return open(context, text);
    await sendInPrivateMessage(context, text);
  }
}
