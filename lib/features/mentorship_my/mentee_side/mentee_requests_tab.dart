import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../sessions/purchase_sheet.dart';
import '../sessions/sessions_list.dart' show SessionsList;
import '../sessions/side_rows.dart' show FoldLine, revealOnce;
import '../sessions/sides.dart';
import '../widgets/blocks.dart' show RequestCard;
import '../widgets/kit.dart';
import 'mentee_purchases.dart';
import 'mentee_row_actions.dart';

/// My Mentoring Sessions › Requests (contract §4.6; the approved design, 10): everything the member asked for that is
/// not booked yet. My Session Requests (the 1:1 sessions asked of a mentor: a time set to answer first, then those
/// waiting, then the rest folded under Earlier), then My Requests to Mentors (the requests to be mentored).
class MenteeRequestsTab extends StatelessWidget {
  const MenteeRequestsTab({super.key, required this.actions, this.focusId, this.focusKey});

  final MenteeActions actions;

  /// The session request a notice, a link or the Upcoming tab named.
  final String? focusId;
  final GlobalKey? focusKey;

  @override
  Widget build(BuildContext context) {
    final c = actions.controller;
    final my = c.my;
    final loading = (!c.sessionRequests.loaded && c.sessionRequests.loading) || (!my.sent.loaded && my.sent.loading);
    final failed = !c.sessionRequests.loaded && !my.sent.loaded ? (c.sessionRequests.error ?? my.sent.error) : null;
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Requests',
      onRefresh: () => c.refreshTab(MenteeTab.requests),
      cacheExtent: SessionsList.builtAhead,
      children: loading || failed != null ? const [] : _rows(context),
    );
  }

  List<Widget> _rows(BuildContext context) {
    final c = actions.controller;
    final my = c.my;
    final groups = groupSessionRequests(c.sessionRequests.data ?? const []);
    final sent = [...?my.sent.data]..sort(_pendingFirst);
    final quota = my.quota.data;
    final focusEarlier = groups.earlier.any((p) => p.id == focusId);
    final requestsFailed = c.sessionRequests.loaded ? null : c.sessionRequests.error;
    final sentFailed = my.sent.loaded ? null : my.sent.error;
    return [
      // One list failing alone says so where it would be, rather than read as empty.
      if (requestsFailed != null)
        EmptyNote(
          icon: LucideIcons.cloudOff,
          compact: true,
          title: 'Unable to Load My Requests',
          body: requestsFailed,
          action: 'Try Again',
          onAction: c.sessionRequests.load,
        ),
      if (!groups.isEmpty) ...[
        SectionTitle(title: 'My Session Requests', note: groups.note, top: 0),
        for (final (i, p) in [...groups.timeSet, ...groups.waiting].indexed)
          _ring(p.id, _row(context, p, first: i == 0)),
        if (groups.earlier.isNotEmpty)
          FoldLine(
            'Earlier',
            groups.earlier.length,
            initiallyOpen: focusEarlier,
            children: [for (final p in groups.earlier) _ring(p.id, _row(context, p))],
          ),
      ],
      SectionTitle(title: 'My Requests to Mentors', top: groups.isEmpty ? 0 : 18),
      if (quota != null && quota.pendingLimit != null)
        Callout(
          tone: quota.canRequest ? PillTone.blue : PillTone.amber,
          text: quota.canRequest
              ? 'You have ${quota.pending} of ${quota.pendingLimit} open requests on your plan.'
              : 'You have used all ${quota.pendingLimit} open requests on your plan. Withdraw one or wait for a reply.',
        ),
      if (sentFailed != null)
        EmptyNote(
          icon: LucideIcons.cloudOff,
          compact: true,
          title: 'Unable to Load My Requests',
          body: sentFailed,
          action: 'Try Again',
          onAction: my.sent.load,
        )
      else if (sent.isEmpty)
        EmptyNote(
          icon: LucideIcons.send,
          compact: true,
          title: 'No Requests Sent Yet',
          body: 'Find a mentor whose experience fits and send a request.',
          action: 'Find a Mentor',
          onAction: () => actions.links.directory(context),
        ),
      for (final r in sent)
        KeyedSubtree(
          key: ValueKey('request-${r.id}'),
          child: RequestCard(request: r, received: false, actions: _requestButtons(context, r)),
        ),
    ];
  }

  static int _pendingFirst(MentoringRequest a, MentoringRequest b) {
    final ap = a.status == RequestStatus.pending ? 0 : 1;
    final bp = b.status == RequestStatus.pending ? 0 : 1;
    return ap != bp ? ap - bp : b.createdAt.compareTo(a.createdAt);
  }

  List<Widget> _requestButtons(BuildContext context, MentoringRequest r) => [
    if (r.status == RequestStatus.pending) ...[
      QuietButton(
        label: 'View Profile',
        onPressed: r.mentorProfileId.isEmpty ? null : () => actions.links.mentor(context, r.mentorProfileId),
      ),
      QuietButton(label: 'Withdraw', danger: true, onPressed: () => actions.withdrawMentoringRequest(context, r)),
    ] else if (r.status != RequestStatus.accepted)
      QuietButton(label: 'Find Similar Mentors', onPressed: () => actions.findMentorsOn(context, r.focusAreas)),
  ];

  Widget _ring(String id, Widget row) {
    final key = focusKey;
    if (id != focusId || key == null) return row;
    revealOnce(key);
    return KeyedSubtree(key: key, child: row);
  }

  /// One 1:1 asked for (contract §4.6's state table; the approved design, 10): the mentor and what was asked, where it
  /// stands, its answers in the callout, when it was sent, then Withdraw or Send a New Request.
  Widget _row(BuildContext context, ServicePurchase p, {bool first = false}) {
    final now = actions.now;
    final r = p.request!;
    final focused = p.id == focusId;
    final timeSet = timeSetOnMe(p) && r.scheduledAt != null;
    final over = p.status != PurchaseStatus.requested && !timeSetOnMe(p);
    final note = r.timeDeclineNote?.trim();
    final preferred = r.preferredTimes?.trim();
    return MentoringCard(
      key: ValueKey('sreq-${p.id}'),
      tint: focused ? MentoringColors.focus : null,
      padding: EdgeInsets.fromLTRB(14, first && !focused ? 4 : 14, 14, 14),
      onTap: () => showPurchaseSheet(
        context,
        purchase: p,
        side: MentoringSide.mentee,
        actions: [..._answers(context, p, actions.inSheet(context)), ..._buttons(context, p, actions.inSheet(context))],
      ),
      // Stretched, so a callout spans the row as the design draws it.
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(child: Text(p.title, style: MentoringText.cardTitle)),
              const SizedBox(width: 8),
              StatusPill(
                sessionRequestPill(p),
                tone: switch (p.status) {
                  PurchaseStatus.accepted || PurchaseStatus.pendingPayment => PillTone.amber,
                  PurchaseStatus.declined => PillTone.red,
                  _ => PillTone.grey,
                },
              ),
            ],
          ),
          MetaLine(icon: LucideIcons.user, text: sessionRequestLine(p)),
          if (timeSet)
            Callout(
              key: ValueKey('time-set-${p.id}'),
              tone: PillTone.amber,
              text: timeSetLine(p, now: now),
              actions: _answers(context, p, (a) => a),
            ),
          if (p.status == PurchaseStatus.requested) Callout(tone: PillTone.grey, text: waitingLine(p)),
          if (p.status == PurchaseStatus.requested && r.timeDeclineCount > 0 && note != null && note.isNotEmpty)
            MetaLine(icon: LucideIcons.info, text: 'You asked for another time: $note'),
          if (p.status == PurchaseStatus.requested && preferred != null && preferred.isNotEmpty)
            MetaLine(icon: LucideIcons.calendarClock, text: 'Preferred times: $preferred'),
          if (p.status == PurchaseStatus.declined) Callout(tone: PillTone.red, text: declinedLine(p)),
          MetaLine(
            icon: LucideIcons.send,
            text: 'Sent ${dayLabel(p.createdAt, now: now)}',
          ),
          if (over || p.status == PurchaseStatus.requested || p.status == PurchaseStatus.accepted)
            ActionWrap(children: _buttons(context, p, (a) => a)),
        ],
      ),
    );
  }

  /// The answers to a time a mentor set: take it (or pay for it), or ask for another while fewer than two were sent
  /// back.
  List<Widget> _answers(BuildContext context, ServicePurchase p, ActionWrapper wrap) {
    if (!timeSetOnMe(p)) return const [];
    if (p.status == PurchaseStatus.pendingPayment) {
      return [
        SolidButton(
          label: 'Pay to Confirm',
          icon: LucideIcons.indianRupee,
          onPressed: wrap(() => actions.pay(context, p)),
        ),
      ];
    }
    return [
      SolidButton(
        label: 'Accept This Time',
        icon: LucideIcons.check,
        onPressed: wrap(() => actions.acceptTime(context, p)),
      ),
      if ((p.request?.timeDeclineCount ?? 0) < maxTimeDeclines)
        QuietButton(label: 'Ask for Another Time', onPressed: wrap(() => actions.askAnotherTime(context, p))),
    ];
  }

  List<Widget> _buttons(BuildContext context, ServicePurchase p, ActionWrapper wrap) {
    if (p.status == PurchaseStatus.requested || p.status == PurchaseStatus.accepted) {
      return [
        QuietButton(label: 'Withdraw', danger: true, onPressed: wrap(() => actions.withdrawSessionRequest(context, p))),
      ];
    }
    if (p.status == PurchaseStatus.pendingPayment) return const [];
    final mentor = p.mentorProfileId;
    return [
      QuietButton(
        label: 'Send a New Request',
        onPressed: mentor == null || mentor.isEmpty ? null : wrap(() => actions.links.mentor(context, mentor)),
      ),
    ];
  }
}

/// How many times a member may send a set time back (the website's `SERVICE_REQUEST_MAX_TIME_DECLINES`).
const maxTimeDeclines = 2;
