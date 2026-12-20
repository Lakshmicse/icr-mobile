import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../workspaces/page_kit.dart' show WsIconDot, WsTone;
import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../sessions/side_rows.dart' show FoldLine;
import '../widgets/kit.dart';
import 'mentor_asks.dart';
import 'mentor_engagements_controller.dart';
import 'mentor_row_actions.dart';

/// Requests (the approved design, 02): what waits on the mentor, most urgent first (its count is the tab's badge), what
/// waits on the other person, and, folded, the last requests to be mentored that were answered. Every row reads in one
/// order: the tile, the name with the kind in grey (and a pill at the right where there is one), a short line, the
/// session line with its title in ink, the asker's own words in quotes, the facts with any deadline last, then the
/// buttons.
class MentorRequestsTab extends StatelessWidget {
  const MentorRequestsTab({super.key, required this.controller, required this.actions, required this.ring});

  final MentorEngagementsController controller;
  final MentorRowActions actions;
  final MentorRing ring;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final d = c.desk;
    final reads = [d.mentoring.received, d.sold, d.terms];
    final failed = reads.every((l) => !l.loaded) ? reads.map((l) => l.error).whereType<String>().firstOrNull : null;
    final model = c.requests;
    final now = c.now;
    final ringed = _ringed(model, ring.id);
    Widget ringIf(String key, Widget row) => key == ringed ? ring.wrap(row) : row;
    final answeredOpen = ring.fold == MentorFold.recentlyAnswered || (ringed?.startsWith('answered-') ?? false);
    final children = <Widget>[
      if (model.actionNeeded.isEmpty)
        EmptyNote(icon: LucideIcons.inbox, compact: true, title: 'Nothing Needs My Attention', body: _allClear(c))
      else ...[
        const SectionTitle(title: 'Action Needed', note: 'Most Urgent First', top: 0),
        for (final a in model.actionNeeded)
          ringIf(
            'ask-${a.key}',
            _AskRow(
              key: ValueKey('ask-${a.key}'),
              ask: a,
              now: now,
              buttons: actions.askButtons(context, a),
              onPerson: a.person == null ? null : () => actions.openMember(context, a.person!),
              focused: 'ask-${a.key}' == ringed,
            ),
          ),
      ],
      if (model.awaiting.isNotEmpty) ...[
        const SectionTitle(title: 'Awaiting Their Reply'),
        for (final w in model.awaiting)
          ringIf(
            'wait-${w.key}',
            _WaitRow(
              key: ValueKey('wait-${w.key}'),
              wait: w,
              now: now,
              buttons: actions.waitButtons(context, w),
              onPerson: w.person == null ? null : () => actions.openMember(context, w.person!),
              focused: 'wait-${w.key}' == ringed,
            ),
          ),
      ],
      if (model.recentlyAnswered.isNotEmpty)
        FoldLine(
          'Earlier',
          model.recentlyAnswered.length,
          initiallyOpen: answeredOpen,
          children: [
            for (final r in model.recentlyAnswered)
              ringIf(
                'answered-${r.id}',
                AnsweredRequestRow(
                  key: ValueKey('answered-${r.id}'),
                  request: r,
                  now: now,
                  onPerson: () => actions.openMember(context, r.mentee),
                  focused: 'answered-${r.id}' == ringed,
                ),
              ),
          ],
        ),
    ];
    return LoadedList(
      loading: false,
      error: failed,
      errorTitle: 'Unable to Load My Requests',
      onRefresh: c.refreshRequests,
      cacheExtent: 4000,
      children: failed != null ? const [] : children,
    );
  }

  /// "Your next session is Mon 7 Dec, 6:00 PM with Rahul Recruiter." (C16), or what will arrive here.
  static String _allClear(MentorEngagementsController c) {
    final next = c.feed.nextScheduled(c.sources);
    if (next == null) return 'Mentoring requests, session requests and programme requests will appear here.';
    final when = whenLabel(next.at, now: c.now);
    final who = next.person?.name;
    return who == null ? 'Your next session is $when: ${next.title}.' : 'Your next session is $when with $who.';
  }

  /// The one row the ring names: an ask by its key or its record, else a wait, else an answered request.
  static String? _ringed(MentorRequestsModel m, String? id) {
    if (id == null) return null;
    for (final a in m.actionNeeded) {
      if (a.key == id || a.recordId == id) return 'ask-${a.key}';
    }
    for (final w in m.awaiting) {
      if (w.key == id || w.recordId == id) return 'wait-${w.key}';
    }
    for (final r in m.recentlyAnswered) {
      if (r.id == id) return 'answered-${r.id}';
    }
    return null;
  }
}

/// The frame of a Requests row: tile, "{name} · {kind}" on one line with an optional pill at the right, the short line,
/// then [body] and the buttons.
class _RequestFrame extends StatelessWidget {
  const _RequestFrame({
    required this.person,
    required this.name,
    required this.kind,
    required this.body,
    required this.buttons,
    this.subline,
    this.pill,
    this.onPerson,
    this.focused = false,
  });

  /// The person's tile; a group session's when null.
  final Person? person;
  final String name;
  final String kind;
  final String? subline;
  final Widget? pill;
  final VoidCallback? onPerson;
  final List<Widget> body;
  final List<Widget> buttons;
  final bool focused;

  static final _kindStyle = MentoringText.name.copyWith(fontWeight: FontWeight.w500, color: AppColors.outline);

  @override
  Widget build(BuildContext context) {
    final tile = person == null
        ? const WsIconDot(icon: LucideIcons.users, tone: WsTone.grey, size: 40)
        : PersonAvatar(person: person!);
    return MentoringCard(
      tint: focused ? MentoringColors.focus : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(onTap: onPerson, child: tile),
              const SizedBox(width: 10),
              Expanded(
                child: GestureDetector(
                  onTap: onPerson,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: name, style: MentoringText.name),
                            TextSpan(text: ' · $kind', style: _kindStyle),
                          ],
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      if (subline != null && subline!.isNotEmpty)
                        Text(subline!, style: MentoringText.meta, maxLines: 2, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ),
              if (pill != null) ...[const SizedBox(width: 8), pill!],
            ],
          ),
          ...body,
          ActionWrap(children: buttons),
        ],
      ),
    );
  }
}

/// "**24x7 Shift Roster Review** · 45 min · Video Call · ₹1,499 Paid": the title in ink, the facts after it.
Widget _sessionLine(String? title, List<String> facts) {
  final rest = facts.where((f) => f.isNotEmpty).join(' · ');
  return Padding(
    padding: const EdgeInsets.only(top: 8),
    child: Text.rich(
      TextSpan(
        children: [
          if (title != null) TextSpan(text: title, style: MentoringText.bodyStrong),
          if (rest.isNotEmpty) TextSpan(text: title == null ? rest : ' · $rest', style: MentoringText.body),
        ],
      ),
    ),
  );
}

/// The asker's own words, in quotes and italics.
Widget _quote(String text, {double top = 6}) => Padding(
  padding: EdgeInsets.only(top: top),
  child: Text('“${text.trim()}”', style: MentoringText.quote),
);

String _callFacts(int minutes, String? mode) => [minutesLabel(minutes), if (mode != null) modeLabel(mode)].join(' · ');

/// One row of Action Needed.
class _AskRow extends StatelessWidget {
  const _AskRow({
    super.key,
    required this.ask,
    required this.now,
    required this.buttons,
    this.onPerson,
    this.focused = false,
  });

  final MentorAsk ask;
  final DateTime now;
  final List<Widget> buttons;
  final VoidCallback? onPerson;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final a = ask;
    final p = a.sold?.purchase;
    final deadline = a.deadlineLine(now);
    final (String? subline, List<Widget> body) = switch (a.kind) {
      MentorAskKind.mentoringRequest => _mentoringRequest(a.request!, deadline),
      MentorAskKind.sessionRequest => _sessionRequest(a, p!, deadline),
      MentorAskKind.programmeRequest => _programmeRequest(a.term!, deadline),
      MentorAskKind.moveRequested => _moveRequested(p!),
      MentorAskKind.problemReported => _problem(a),
      MentorAskKind.callToClose => _callToClose(p!, deadline),
      MentorAskKind.attendanceToRecord => _attendance(a.group!),
      MentorAskKind.missedSessionReported => _missedSession(p!, deadline),
    };
    return _RequestFrame(
      person: a.person,
      name: a.group?.title ?? a.person?.name ?? 'An ICR member',
      kind: a.kindLabel,
      subline: subline,
      onPerson: onPerson,
      focused: focused,
      buttons: buttons,
      body: body,
    );
  }

  (String?, List<Widget>) _mentoringRequest(MentoringRequest r, String? deadline) => (
    [
      'Mentee',
      if (r.careerStage != null) careerStages[r.careerStage] ?? r.careerStage!,
      'Asked you on ${dayLabel(r.createdAt, now: now)}',
    ].join(' · '),
    [
      if (r.message.trim().isNotEmpty) _quote(r.message, top: 8),
      if (r.focusAreas.isNotEmpty)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [for (final f in r.focusAreas.take(4)) StatusPill(keyWords(f), tone: PillTone.blue)],
          ),
        ),
      if (r.matchScore != null) MetaLine(icon: LucideIcons.sparkles, text: 'Match score ${r.matchScore}%'),
      if (deadline != null) MetaLine(icon: LucideIcons.hourglass, text: deadline),
    ],
  );

  (String?, List<Widget>) _sessionRequest(MentorAsk a, ServicePurchase p, String? deadline) {
    final req = p.request!;
    final declinedAt = a.sold!.timeDeclinedAt;
    return (
      'Requested a 1:1 call',
      [
        _sessionLine(p.title, [_callFacts(req.durationMin ?? 30, req.mode), moneyLabel(p.duePaisa)]),
        if (req.topic.trim().isNotEmpty) _quote(req.topic),
        if (declinedAt != null && req.timeDeclineNote != null)
          Callout(
            tone: PillTone.grey,
            text: 'Asked for another time (${dayLabel(declinedAt, now: now)}): ${req.timeDeclineNote}',
          ),
        if (req.preferredTimes != null)
          MetaLine(icon: LucideIcons.calendarClock, text: 'Preferred times: ${req.preferredTimes}'),
        if (deadline != null) MetaLine(icon: LucideIcons.hourglass, text: deadline),
      ],
    );
  }

  (String?, List<Widget>) _programmeRequest(PlanTerm t, String? deadline) => (
    t.programme ? 'Requested a programme' : 'Requested a plan',
    [
      _sessionLine(t.title, [countLabel(t.sessionsAllowance, 'session'), planPriceWords(t)]),
      const MetaLine(icon: LucideIcons.info, text: 'No payment is taken until you accept.'),
      if (deadline != null) MetaLine(icon: LucideIcons.hourglass, text: deadline),
    ],
  );

  (String?, List<Widget>) _moveRequested(ServicePurchase p) {
    final b = p.booking!;
    return (
      'Asked to move a booked 1:1 call',
      [
        _sessionLine(p.title, [_callFacts(b.durationMin, b.mode), soldPriceWords(p)]),
        if ((b.proposedNote ?? '').trim().isNotEmpty) _quote(b.proposedNote!),
        MetaLine(
          icon: LucideIcons.calendarCheck,
          text: 'Booked: ${whenLabel(b.scheduledAt, now: now)}',
        ),
        MetaLine(
          icon: LucideIcons.calendarClock,
          text: 'Requested: ${whenLabel(b.proposedAt!, now: now)}',
        ),
      ],
    );
  }

  (String?, List<Widget>) _problem(MentorAsk a) {
    final r = a.sold!;
    return (
      'Reported a problem',
      [
        _sessionLine(r.purchase.title, const []),
        if ((r.issueNote ?? '').trim().isNotEmpty) _quote(r.issueNote!),
        if (r.issueReportedAt != null)
          MetaLine(
            icon: LucideIcons.triangleAlert,
            text: 'Reported ${dayLabel(r.issueReportedAt!, now: now)}',
          ),
        if (r.issueRespondedAt != null)
          Callout(
            tone: PillTone.mint,
            text:
                'You replied ${dayLabel(r.issueRespondedAt!, now: now)}'
                '${r.issueResponseNote == null ? '' : ': ${r.issueResponseNote}'}',
          ),
      ],
    );
  }

  (String?, List<Widget>) _callToClose(ServicePurchase p, String? deadline) {
    final b = p.booking!;
    final end = b.scheduledAt.add(Duration(minutes: b.durationMin));
    return (
      'Ended ${daysFromNow(end, now: now)}',
      [
        _sessionLine(p.title, [_callFacts(b.durationMin, b.mode), soldPriceWords(p)]),
        MetaLine(
          icon: LucideIcons.calendarCheck,
          text: 'Booked: ${whenLabel(b.scheduledAt, now: now)}',
        ),
        if (deadline != null) MetaLine(icon: LucideIcons.hourglass, text: deadline),
      ],
    );
  }

  (String?, List<Widget>) _attendance(GroupSession g) {
    final days = groupDays(g);
    final ended = [
      for (final o in days)
        if (o.status == 'SCHEDULED' && !o.scheduledAt.add(Duration(minutes: o.durationMin)).isAfter(now)) o,
    ];
    final seats = g.capacity == null ? '${g.seatsTaken} registered' : '${g.seatsTaken} of ${g.capacity} registered';
    final day = ended.isEmpty || days.length < 2 ? null : 'Day ${ended.last.seq} of ${days.length}';
    return (
      'Attendance not recorded',
      [
        _sessionLine(null, [?day, seats]),
        const MetaLine(
          icon: LucideIcons.info,
          text:
              'Paid seats are settled to you once attendance for the final day is recorded, whether or not each '
              'attendee is marked present.',
        ),
      ],
    );
  }

  (String?, List<Widget>) _missedSession(ServicePurchase p, String? deadline) {
    final b = p.booking!;
    return (
      'Says you missed this session',
      [
        _sessionLine(p.title, [_callFacts(b.durationMin, b.mode)]),
        if ((b.noShowNote ?? '').trim().isNotEmpty) _quote(b.noShowNote!),
        MetaLine(
          icon: LucideIcons.calendarCheck,
          text: 'Booked: ${whenLabel(b.scheduledAt, now: now)}',
        ),
        if (deadline != null) MetaLine(icon: LucideIcons.hourglass, text: deadline),
      ],
    );
  }
}

/// One row of Awaiting Their Reply.
class _WaitRow extends StatelessWidget {
  const _WaitRow({
    super.key,
    required this.wait,
    required this.now,
    required this.buttons,
    this.onPerson,
    this.focused = false,
  });

  final MentorWait wait;
  final DateTime now;
  final List<Widget> buttons;
  final VoidCallback? onPerson;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final w = wait;
    final p = w.sold?.purchase;
    final deadline = w.deadlineLine(now);
    final (String subline, List<Widget> body) = switch (w.kind) {
      MentorWaitKind.heldTime => (
        'Requested a 1:1 call',
        [
          _sessionLine(p!.title, [_callFacts(p.request!.durationMin ?? 30, p.request!.mode), moneyLabel(p.duePaisa)]),
          if (p.request!.scheduledAt != null)
            MetaLine(
              icon: LucideIcons.calendarClock,
              text: 'You set ${whenLabel(p.request!.scheduledAt!, now: now)}',
            ),
          if (deadline != null) MetaLine(icon: LucideIcons.hourglass, text: deadline),
        ],
      ),
      MentorWaitKind.movedByMe => (
        'You offered another time',
        [
          _sessionLine(p!.title, [_callFacts(p.booking!.durationMin, p.booking!.mode), soldPriceWords(p)]),
          MetaLine(
            icon: LucideIcons.calendarCheck,
            text: 'Booked: ${whenLabel(p.booking!.scheduledAt, now: now)}',
          ),
          MetaLine(
            icon: LucideIcons.calendarClock,
            text: 'You offered: ${whenLabel(p.booking!.proposedAt!, now: now)}',
          ),
        ],
      ),
      MentorWaitKind.paymentDue => (
        'Accepted your time',
        [
          _sessionLine(p!.title, [_callFacts(p.booking!.durationMin, p.booking!.mode), inr(p.duePaisa)]),
          MetaLine(
            icon: LucideIcons.circleCheck,
            text: 'Held ${dayLabel(p.booking!.scheduledAt, now: now)}. Payment is still due.',
          ),
        ],
      ),
      MentorWaitKind.unpaidTerm => (
        w.term!.programme ? 'Asked for a programme' : 'Asked for a plan',
        [
          _sessionLine(w.term!.title, [countLabel(w.term!.sessionsAllowance, 'session'), planPriceWords(w.term!)]),
          if (w.term!.decidedAt != null)
            MetaLine(
              icon: LucideIcons.circleCheck,
              text: 'You accepted on ${dayLabel(w.term!.decidedAt!, now: now)}',
            ),
          if (deadline != null) MetaLine(icon: LucideIcons.hourglass, text: deadline),
        ],
      ),
    };
    return _RequestFrame(
      person: w.person,
      name: w.person?.name ?? 'An ICR member',
      kind: w.kindLabel,
      subline: subline,
      pill: StatusPill(w.pillLabel, tone: w.pillTone),
      onPerson: onPerson,
      focused: focused,
      buttons: buttons,
      body: body,
    );
  }
}

/// A request to be mentored that was answered, read in the tab's one order (the approved design, 02): the tile,
/// "{mentee} · Mentoring Request" with the outcome's pill, "Mentee · {stage} · Asked you on {day}", their words as a
/// quote, the focus areas, the match, then the mentor's reply; on the blue tint when a notice named it. No buttons: it
/// is settled.
class AnsweredRequestRow extends StatelessWidget {
  const AnsweredRequestRow({super.key, required this.request, required this.now, this.onPerson, this.focused = false});

  final MentoringRequest request;
  final DateTime now;
  final VoidCallback? onPerson;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final reply = r.responseNote?.trim() ?? '';
    final repliedOn = r.respondedAt == null ? '' : ' ${dayLabel(r.respondedAt!, now: now)}';
    return _RequestFrame(
      person: r.mentee,
      name: r.mentee.name,
      kind: MentorAskKind.mentoringRequest.label,
      subline: [
        'Mentee',
        if (r.careerStage != null) careerStages[r.careerStage] ?? r.careerStage!,
        'Asked you on ${dayLabel(r.createdAt, now: now)}',
      ].join(' · '),
      pill: StatusPill(
        r.status.label,
        tone: switch (r.status) {
          RequestStatus.pending => PillTone.amber,
          RequestStatus.accepted => PillTone.mint,
          RequestStatus.declined => PillTone.red,
          _ => PillTone.grey,
        },
      ),
      onPerson: onPerson,
      focused: focused,
      buttons: const [],
      body: [
        if (r.message.trim().isNotEmpty) _quote(r.message, top: 8),
        if (r.focusAreas.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final f in r.focusAreas.take(4)) StatusPill(keyWords(f), tone: PillTone.blue)],
            ),
          ),
        if (r.matchScore != null) MetaLine(icon: LucideIcons.sparkles, text: 'Match score ${r.matchScore}%'),
        // The mentor's own reply, as a reply to a problem reads on the same tab.
        if (reply.isNotEmpty) Callout(tone: PillTone.mint, text: 'You replied$repliedOn: $reply'),
      ],
    );
  }
}
