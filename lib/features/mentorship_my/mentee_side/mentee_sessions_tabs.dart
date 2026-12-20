import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../mentoring_models.dart';
import '../sessions/purchase_sheet.dart';
import '../sessions/session_item_tile.dart' show SessionItemMenu;
import '../sessions/sessions_list.dart';
import '../sessions/side_rows.dart';
import '../sessions/sides.dart';
import '../widgets/kit.dart';
import 'mentee_purchases.dart';
import 'mentee_row_actions.dart';

/// My Mentoring Sessions › Upcoming (contract §4.4; the approved design, 08): the member's sessions as a mentee from
/// today to 60 days ahead, then the 1:1 calls booked beyond them, under Today, Next 7 Days and Later, as the mentor's
/// Upcoming lists them. A time a mentor set on a 1:1 request is a row at that time; a group seat is not (it is under
/// Mentors and on the calendar).
class MenteeUpcomingTab extends StatelessWidget {
  const MenteeUpcomingTab({super.key, required this.actions});

  final MenteeActions actions;

  @override
  Widget build(BuildContext context) {
    final c = actions.controller;
    return SessionsList(
      feed: c.feed,
      past: false,
      sources: c.sources,
      emptyAction: 'Find a Mentor',
      onEmptyAction: () => actions.links.directory(context),
      onRefresh: () => c.refreshTab(MenteeTab.upcoming),
      itemBuilder: (context, item) => actions.sessionTile(context, item, past: false),
    );
  }
}

/// My Mentoring Sessions › Past (contract §4.5; the approved design, 09): the member's sessions of the last 60 days or
/// of a month, then Past Purchases: on the first page the plans and cohort places that ended, then what they bought
/// that closed, newest first, 20 more each time the list nears its end.
class MenteePastTab extends StatelessWidget {
  const MenteePastTab({super.key, required this.actions, this.focusId, this.focusKey});

  final MenteeActions actions;

  /// A closed purchase a notice or a link named, ringed when it is on a page read.
  final String? focusId;
  final GlobalKey? focusKey;

  @override
  Widget build(BuildContext context) {
    final c = actions.controller;
    return SessionsList(
      feed: c.feed,
      past: true,
      sources: c.sources,
      onRefresh: () => c.refreshTab(MenteeTab.past),
      onNearEnd: c.pastPurchases.loadMore,
      itemBuilder: (context, item) => actions.sessionTile(context, item, past: true),
      after: _pastPurchases(context),
    );
  }

  List<Widget> _pastPurchases(BuildContext context) {
    final c = actions.controller;
    final paged = c.pastPurchases;
    final terms = [
      for (final t in c.my.book.terms.data ?? const <PlanTerm>[])
        if (termHomeOf(t) == MenteeHome.past) t,
    ];
    final places = [
      for (final e in c.my.book.enrolments.data ?? const <ProgrammeEnrolment>[])
        if (!e.live) e,
    ];
    final rows = c.pastPurchaseRows;
    final nothing = terms.isEmpty && places.isEmpty && rows.isEmpty;
    // Held calls not reviewed yet wait under Mentors › Action Needed (C8), so this list leaves them out: while any do,
    // it says where they are, above its rows or in place of "nothing has finished" (R2-2, the second device check of
    // 10 Dec 2026). "Newest First" sorts only a list with rows.
    final waiting = waitingForReviewLine(c.toReview.length);
    return [
      SectionTitle(title: 'Past Purchases', note: paged.loaded && !nothing ? 'Newest First' : null),
      if (!paged.loaded && paged.error == null)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
        )
      else if (!paged.loaded)
        EmptyNote(
          icon: LucideIcons.cloudOff,
          title: 'Unable to Load My Past Purchases',
          body: paged.error!,
          action: 'Try Again',
          onAction: paged.load,
          compact: true,
        )
      else ...[
        if (waiting != null || nothing)
          Padding(
            padding: EdgeInsets.only(bottom: nothing ? 14 : 4),
            child: Text(waiting ?? 'Nothing you bought has finished yet.', style: MentoringText.body),
          ),
        for (final t in terms)
          ClosedRow(
            key: ValueKey('closed-${t.id}'),
            data: closedTerm(t, MentoringSide.mentee),
            onTap: t.mentorshipId == null ? null : () => actions.openPairing(context, t.mentorshipId!),
          ),
        for (final e in places)
          ClosedRow(
            key: ValueKey('closed-${e.id}'),
            data: closedEnrolment(e),
            onTap: e.programme == null ? null : () => actions.openCohort(context, e.programme!.slug),
          ),
        for (final p in rows) _ring(p.id, _closedPurchase(context, p)),
        if (paged.loadingMore)
          const Padding(
            key: ValueKey('past-purchases-more'),
            padding: EdgeInsets.symmetric(vertical: 16),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))),
          ),
        if (paged.error != null && paged.items.isNotEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Text('Unable to load more: ${paged.error}', style: MentoringText.meta),
          ),
      ],
    ];
  }

  Widget _ring(String id, Widget row) {
    final key = focusKey;
    if (id != focusId || key == null) return row;
    revealOnce(key);
    return KeyedSubtree(key: key, child: row);
  }

  /// A purchase that closed (the approved design, 09): kind and mentor, how it ended, the amount; Download, Leave a
  /// Review and Message where they apply, and ⋯ Report a Problem.
  Widget _closedPurchase(BuildContext context, ServicePurchase p) {
    List<Widget> buttons(ActionWrapper wrap) => [
      if (p.type == ServiceType.resource && p.downloadUrl != null)
        SolidButton(label: 'Download', icon: LucideIcons.download, onPressed: wrap(() => actions.download(context, p))),
      if (p.status == PurchaseStatus.fulfilled && !p.hasReview)
        QuietButton(label: 'Leave a Review', icon: LucideIcons.star, onPressed: wrap(() => actions.review(context, p))),
      // A call is talked over with its mentor; a file or a seat has its own way in.
      if (p.type == ServiceType.oneOnOne && p.mentor != null)
        QuietButton(
          label: 'Message',
          icon: LucideIcons.messageSquare,
          onPressed: wrap(() => actions.messagePurchase(context, p.id)),
        ),
    ];
    final reportable = canReportProblem(p);
    return ClosedRow(
      key: ValueKey('closed-${p.id}'),
      data: menteeClosedPurchase(p),
      focused: p.id == focusId,
      onTap: () => showPurchaseSheet(
        context,
        purchase: p,
        side: MentoringSide.mentee,
        actions: [
          ...buttons(actions.inSheet(context)),
          if (reportable)
            QuietButton(
              label: 'Report a Problem',
              icon: LucideIcons.flag,
              onPressed: actions.inSheet(context)(() => actions.reportProblem(context, p)),
            ),
        ],
      ),
      buttons: buttons((a) => a),
      menu: [if (reportable) SessionItemMenu('Report a Problem', () => actions.reportProblem(context, p))],
    );
  }
}

/// A closed purchase in the side's words: "1:1 Call · Vivek Vendor", "Resource · Chetan CompanyAdmin", "Group
/// Session · Aarav Khanna" (one kind, one name on every screen: R5 as adopted). A held 1:1 reads the day of the call,
/// as it does under Action Needed.
ClosedRowData menteeClosedPurchase(ServicePurchase p) {
  final d = closedPurchase(p, MentoringSide.mentee);
  final who = p.mentor?.name;
  final heldCall = p.status == PurchaseStatus.fulfilled && p.type == ServiceType.oneOnOne;
  return ClosedRowData(
    id: d.id,
    title: d.title,
    kindLine: who == null ? purchaseKind(p.type) : '${purchaseKind(p.type)} · $who',
    outcome: heldCall ? heldOnLine(p) : d.outcome,
    outcomeIcon: d.outcomeIcon,
    amountPaisa: d.amountPaisa,
  );
}
