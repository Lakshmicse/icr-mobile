import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../timeline/look/li_group_kit.dart' show showGroupToast, showLiDialog;
import '../../timeline/modules/groups_module.dart' show askToJoinNote;
import '../data/group_models.dart';
import '../groups_controller.dart';
import '../groups_nav.dart';

/// The flows' words (GROUPS.md §2.10, decisions 8, 40, 41): LinkedIn's where it has words (the leave dialog, "Group
/// successfully joined.", "You have left the group."), the website's elsewhere.
abstract final class GroupFlowWords {
  /// The toast after a join that let the reader in (LI-MEM §1.5); over the welcome screen's foot when there is a note.
  static const joined = 'Group successfully joined.';

  /// The toast after a join that became a request (the website's `GroupJoinButton.requested`).
  static String requestSent(String name) => 'Your request to join $name has been sent to its managers.';

  /// The withdraw dialog (the website's `WithdrawRequestDialog`) and its toast.
  static const withdrawTitle = 'Withdraw your request?';
  static String withdrawMessage(String name) =>
      'Your request to join $name will be taken back. You can ask again later.';
  static const withdraw = 'Withdraw';
  static const withdrawn = 'Request withdrawn.';

  /// The toast after an invitation is ignored.
  static const ignored = 'Invitation ignored.';

  /// The leave dialog (LI-MEM §11.3) and its toast (§11.4).
  static String leaveTitle(String name) => 'Leave $name?';
  static const leaveMessage =
      'You will no longer receive updates from this group. Would you still like to leave this group?';
  static const leave = 'Leave';
  static const left = 'You have left the group.';
}

/// Where a group flow speaks once its call has answered (GROUPS.md §2.10.6: the toast shows on whatever page is on top
/// when the flow ends). Made before the call, from the context the flow was started on; that context may be gone by
/// the answer (a row that left its list once answered, a page closed meanwhile), and the toast then goes over the page
/// on top of the app's root navigator.
class GroupToastAnchor {
  GroupToastAnchor(BuildContext context) : _context = context, _root = Navigator.maybeOf(context, rootNavigator: true);

  final BuildContext _context;
  final NavigatorState? _root;

  /// A context the toast can be shown from now: the one the flow started on while it is still mounted, else the page
  /// on top of the root navigator; null once the app's navigator is gone.
  BuildContext? get context {
    if (_context.mounted) return _context;
    final root = _root;
    if (root == null || !root.mounted) return null;
    // `popUntil` hands its test the top route first; answering true at once pops nothing.
    ModalRoute<Object?>? top;
    root.popUntil((route) {
      if (route is ModalRoute<Object?>) top = route;
      return true;
    });
    final page = top?.subtreeContext;
    return page != null && page.mounted ? page : null;
  }

  /// Says [text] in LinkedIn's toast (`showGroupToast`), when there is anywhere left to say it.
  void toast(String text) {
    final at = context;
    if (at != null) showGroupToast(at, text);
  }
}

/// Join, ask to join or accept an invitation ([accept]) (GROUPS.md §2.10.1): the outcome, or null when nothing was
/// sent or it was refused. [fromList]: opened from a list, so the welcome screen's "Continue to group" opens the
/// group's page.
///
/// A group whose managers decide (ADMIN) asks for a note first (Home's "Ask to join" dialog; Cancel sends nothing);
/// accepting an invitation never does. Nothing is optimistic: the pressed pill waits, disabled with its words kept
/// ([GroupsController.busy]), until the answer. A join that lets the reader in opens the welcome screen when the group
/// has a note (the screen says "Group successfully joined." over its foot) and says it in a toast otherwise; a join
/// that became a request says it was sent; a refusal says the API's sentence (a `GROUP.NOT_FOUND` also turns the
/// group's page into its not-found state, which the controller keeps). Works from any context holding the groups'
/// controller and nav: a group page's, a list's, and Home's ("Groups you may like", settlement S2, with
/// `GroupSummary.fromSuggestion`).
Future<GroupJoinOutcome?> joinGroupFlow(
  BuildContext context,
  GroupSummary group, {
  bool accept = false,
  bool fromList = false,
}) async {
  final groups = context.read<GroupsController>();
  final nav = context.read<GroupsNav>();
  if (groups.busy(group.slug)) return null;
  final anchor = GroupToastAnchor(context);
  String? note;
  if (!accept && group.joinApproval == GroupJoinApproval.admin) {
    final written = await askToJoinNote(context, group.name);
    if (written == null) return null;
    note = written.trim();
    if (groups.busy(group.slug)) return null;
  }
  final answer = await groups.join(group, note: note == null || note.isEmpty ? null : note);
  final error = answer.error;
  if (error != null) {
    anchor.toast(error);
    return null;
  }
  final page = answer.group ?? groups.viewOf(group.slug).group;
  switch (answer.outcome) {
    case GroupJoinOutcome.joined:
      final welcome = answer.welcome;
      if (welcome != null && page != null && context.mounted) {
        unawaited(nav.openWelcome(context, page, welcome, justJoined: true, openGroupAfter: fromList));
      } else {
        anchor.toast(GroupFlowWords.joined);
      }
    case GroupJoinOutcome.requested:
      anchor.toast(GroupFlowWords.requestSent(page?.name ?? group.name));
    case null:
      break;
  }
  return answer.outcome;
}

/// Withdraw a request (GROUPS.md §2.10.3): true once withdrawn.
///
/// LinkedIn's dialog asks first ("Withdraw your request?"); then `POST /groups/:slug/leave` and the toast "Request
/// withdrawn."; the page or row redraws from the answer (the controller keeps it). A refusal says the API's sentence.
/// When a read that answered since [group] was drawn says the request is settled (the managers let the reader in:
/// withdrawing would be leaving), nothing is asked or sent ([_movedOn]).
Future<bool> withdrawRequestFlow(BuildContext context, GroupSummary group) async {
  final groups = context.read<GroupsController>();
  if (groups.busy(group.slug)) return false;
  final anchor = GroupToastAnchor(context);
  final drawn = _drawnFrom(groups, group);
  if (_movedOn(groups, group, drawn)) return false;
  final sure = await showLiDialog(
    context,
    title: GroupFlowWords.withdrawTitle,
    message: GroupFlowWords.withdrawMessage(group.name),
    action: GroupFlowWords.withdraw,
  );
  if (!sure || _movedOn(groups, group, drawn)) return false;
  return _leave(groups, group, anchor, done: GroupFlowWords.withdrawn);
}

/// Ignore an invitation (GROUPS.md §2.10.4): true once ignored.
///
/// No dialog (the website's one press): `POST /groups/:slug/leave`, the toast "Invitation ignored."; the invitation
/// leaves the list. A refusal says the API's sentence.
Future<bool> ignoreInvitationFlow(BuildContext context, GroupSummary group) async {
  final groups = context.read<GroupsController>();
  return _leave(groups, group, GroupToastAnchor(context), done: GroupFlowWords.ignored);
}

/// Leave a group (GROUPS.md §2.10.5): true once left.
///
/// LinkedIn's dialog asks first (`Leave <group name>?`, grey "Cancel" and "Leave"); then `POST /groups/:slug/leave`
/// and the toast "You have left the group."; the group's page redraws from the answer (a private group's posts close)
/// and its My groups row leaves. A refusal says the API's sentence (`GROUP.LAST_OWNER`: "This group would be left with
/// no owner. Make another member an owner first, or delete the group."). As with a withdrawal, nothing is asked or
/// sent when a read that answered since [group] was drawn says the reader is no longer a member ([_movedOn]).
Future<bool> leaveGroupFlow(BuildContext context, GroupSummary group) async {
  final groups = context.read<GroupsController>();
  if (groups.busy(group.slug)) return false;
  final anchor = GroupToastAnchor(context);
  final drawn = _drawnFrom(groups, group);
  if (_movedOn(groups, group, drawn)) return false;
  final sure = await showLiDialog(
    context,
    title: GroupFlowWords.leaveTitle(group.name),
    message: GroupFlowWords.leaveMessage,
    action: GroupFlowWords.leave,
  );
  if (!sure || _movedOn(groups, group, drawn)) return false;
  return _leave(groups, group, anchor, done: GroupFlowWords.left);
}

/// The page [group]'s control was drawn from: [group] itself when it is a page (the more sheet's, the top card's, a
/// pill drawn from the page held), which a read since may have replaced; else (a list's row, Home's) the page held now.
GroupDetail? _drawnFrom(GroupsController groups, GroupSummary group) =>
    group is GroupDetail ? group : groups.viewOf(group.slug).group;

/// A read of the group answered since its control was drawn ([before], the page it was drawn from) and gives the
/// reader another standing than the one [asked] about: someone else settled it meanwhile (the managers let the reader
/// in, turned the request down, removed them; a list's fresher card had the page read again,
/// `GroupsController.settle`). The flow would ask about something that is no longer so, and its call would do
/// something else (withdrawing an approved request leaves the group), so nothing is asked or sent; the pill or the
/// page already draws the new standing. Checked before the dialog (a sheet drawn before the read landed) and after it
/// (a read that landed while it was open).
bool _movedOn(GroupsController groups, GroupSummary asked, GroupDetail? before) {
  final now = groups.viewOf(asked.slug).group;
  return now != null && !identical(now, before) && now.viewerStatus != asked.viewerStatus;
}

/// The one call behind leave, withdraw and ignore (`POST /groups/:slug/leave`), then [done] or the API's sentence.
/// Nothing is sent while another membership call for the group is on its way.
Future<bool> _leave(
  GroupsController groups,
  GroupSummary group,
  GroupToastAnchor anchor, {
  required String done,
}) async {
  if (groups.busy(group.slug)) return false;
  final answer = await groups.leave(group);
  final error = answer.error;
  anchor.toast(error ?? done);
  return error == null;
}
