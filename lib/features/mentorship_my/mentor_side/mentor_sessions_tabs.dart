import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../mentoring_models.dart';
import '../sessions/session_item_tile.dart';
import '../sessions/session_items.dart';
import '../sessions/sessions_list.dart';
import '../sessions/side_rows.dart';
import '../sessions/sides.dart';
import '../widgets/kit.dart';
import 'mentor_engagements_controller.dart';
import 'mentor_row_actions.dart';

/// The session a ring names among [items]: a paid call or a held time by its sale, a group date by its session (the
/// first day), a mentoring session by its own id.
String? _ringedItem(List<SessionItem> items, String? id) {
  if (id == null) return null;
  for (final i in items) {
    if (i.purchaseId == id || i.groupSessionId == id || i.session?.id == id) return i.id;
  }
  return null;
}

Widget _tile(
  BuildContext context,
  MentorEngagementsController c,
  MentorRowActions actions,
  MentorRing ring,
  SessionItem item, {
  required bool past,
  required bool focused,
}) {
  final tile = SessionItemTile(
    item: item,
    now: c.now,
    buttons: actions.sessionButtons(context, item, past: past),
    menu: past ? const [] : actions.sessionMenu(context, item),
    onTap: () => actions.openSessionRow(context, item, past: past),
    focused: focused,
  );
  return focused ? ring.wrap(tile) : tile;
}

/// Upcoming (the approved design, 04): every session from today to 60 days ahead where the member is the mentor, then
/// the paid calls booked beyond them (contract §3.4), by when (Today, Next 7 Days, Later): mentoring sessions, paid
/// calls, times held on a request, and hosted group dates.
class MentorUpcomingTab extends StatelessWidget {
  const MentorUpcomingTab({super.key, required this.controller, required this.actions, required this.ring});

  final MentorEngagementsController controller;
  final MentorRowActions actions;
  final MentorRing ring;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final sources = c.sources;
    final ringed = _ringedItem(c.feed.upcomingItems(sources), ring.id);
    return SessionsList(
      feed: c.feed,
      past: false,
      sources: sources,
      onRefresh: c.refreshSessions,
      itemBuilder: (context, item) => _tile(context, c, actions, ring, item, past: false, focused: item.id == ringed),
    );
  }
}

/// Past (the approved design, 05): the sessions of the last 60 days, or of any month, newest first; then Past
/// Engagements, the sales that closed, 20 more each time the list nears its end.
class MentorPastTab extends StatelessWidget {
  const MentorPastTab({super.key, required this.controller, required this.actions, required this.ring});

  final MentorEngagementsController controller;
  final MentorRowActions actions;
  final MentorRing ring;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final sources = c.sources;
    final sales = c.pastSales;
    // A closed sale the ring names is rung in Past Engagements, not as the session it held; until the first page of
    // sales is read, nothing is.
    final salesKnown = sales.loaded || sales.error != null;
    final saleRinged = ring.id != null && sales.items.any((p) => p.id == ring.id);
    final ringed = saleRinged || !salesKnown ? null : _ringedItem(c.feed.pastItems(sources), ring.id);
    Widget sale(ServicePurchase p) {
      final focused = saleRinged && p.id == ring.id;
      final row = ClosedRow(
        key: ValueKey('closed-${p.id}'),
        data: closedPurchase(p, MentoringSide.mentor),
        onTap: () => actions.openClosedSale(context, p),
        buttons: actions.closedSaleButtons(context, p),
        focused: focused,
      );
      return focused ? ring.wrap(row) : row;
    }

    return SessionsList(
      feed: c.feed,
      past: true,
      sources: sources,
      onRefresh: c.refreshPast,
      onNearEnd: sales.loadMore,
      itemBuilder: (context, item) => _tile(context, c, actions, ring, item, past: true, focused: item.id == ringed),
      after: [
        // "Newest First" sorts only a list with rows, as on the member's Past Purchases (R2-2).
        SectionTitle(title: 'Past Engagements', note: sales.items.isEmpty ? null : 'Newest First'),
        for (final p in sales.items) sale(p),
        if (sales.loading || sales.loadingMore || (!sales.loaded && sales.error == null))
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 14),
            child: Center(child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))),
          )
        else if (!sales.loaded && sales.error != null)
          EmptyNote(
            icon: LucideIcons.cloudOff,
            compact: true,
            title: 'Unable to Load My Past Engagements',
            body: sales.error!,
            action: 'Try Again',
            onAction: sales.load,
          )
        else if (sales.items.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 14),
            child: Text('Nothing has finished yet.', style: MentoringText.body),
          ),
      ],
    );
  }
}
