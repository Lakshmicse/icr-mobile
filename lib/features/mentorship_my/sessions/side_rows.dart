import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show RenderAbstractViewport;
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../widgets/kit.dart';
import 'purchase_money.dart';
import 'session_item_tile.dart';
import 'sides.dart';

/// A person the member mentors (on the mentor side) or learns from (on the mentee side), with the plan behind it: one
/// design for both (the approved design, 03 and 07). Their face and name with the pill at the right, a line about
/// them, then the kind of mentoring, the plan's allowance as segments, the programme's next step, the next session (or
/// "No session booked yet" while the row offers Message), what was held, and [Message] [Open] with the row's ⋯.
class PairingPlanRow extends StatelessWidget {
  const PairingPlanRow({
    super.key,
    required this.person,
    required this.statusLabel,
    required this.statusTone,
    required this.kindLine,
    required this.onOpen,
    this.subline,
    this.allowanceUsed,
    this.allowance,
    this.allowanceText,
    this.nextStep,
    this.nextLine,
    this.heldLine,
    this.onMessage,
    this.onPerson,
    this.menu = const [],
    this.focused = false,
    this.kindIcon,
  });

  final Person person;
  final String statusLabel;
  final PillTone statusTone;

  /// "Free Mentorship · Every Two Weeks · Since 14 Sep", "… · Ongoing Plan · ₹2,500/month", "… · Programme · …".
  final String kindLine;
  final VoidCallback onOpen;

  /// The line under the name; the person's own when null.
  final String? subline;
  final int? allowanceUsed;
  final int? allowance;

  /// "1 of 2 sessions left · ends 31 Dec", over the segments.
  final String? allowanceText;

  /// "Next step: Step 4 of 6 · Condenser Water Treatment".
  final String? nextStep;

  /// "Next: Mon 7 Dec, 6:00 PM (today)", in mint; with none, a row that offers Message reads "No session booked yet".
  final String? nextLine;

  /// "5 sessions held · 5 hr".
  final String? heldLine;
  final VoidCallback? onMessage;

  /// The face and the name open the person's profile.
  final VoidCallback? onPerson;
  final List<SessionItemMenu> menu;
  final bool focused;

  /// The kind line's glyph: a handshake for a free mentorship, layers for a plan or programme when null (an ongoing
  /// plan may pass the repeat glyph the design draws for it).
  final IconData? kindIcon;

  @override
  Widget build(BuildContext context) {
    final line = subline ?? person.subline;
    final hasAllowance = (allowance ?? 0) > 0;
    final selfKey = key;
    return MentoringCard(
      onTap: onOpen,
      tint: focused ? MentoringColors.focus : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              GestureDetector(
                onTap: onPerson,
                child: PersonAvatar(person: person, size: 48),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    GestureDetector(
                      onTap: onPerson,
                      child: Text(person.name, style: MentoringText.name, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    if (line != null && line.isNotEmpty)
                      Text(line, style: MentoringText.meta, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(statusLabel, tone: statusTone),
            ],
          ),
          MetaLine(icon: kindIcon ?? (hasAllowance ? LucideIcons.layers : LucideIcons.handshake), text: kindLine),
          if (hasAllowance) ...[
            if (allowanceText != null)
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(allowanceText!, style: MentoringText.bodyStrong),
              ),
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: AllowanceSegments(used: allowanceUsed ?? 0, allowance: allowance!),
            ),
          ],
          if (nextStep != null) MetaLine(icon: LucideIcons.listChecks, text: nextStep!),
          if (nextLine != null)
            MetaLine(icon: LucideIcons.calendarClock, text: nextLine!, color: MentoringColors.mintInk)
          else if (onMessage != null)
            const MetaLine(icon: LucideIcons.calendarClock, text: 'No session booked yet'),
          if (heldLine != null) MetaLine(icon: LucideIcons.clock, text: heldLine!),
          RowActions(
            menuKey: selfKey is ValueKey<String>
                ? ValueKey('${selfKey.value}-more')
                : ValueKey('row-more-${person.id}'),
            buttons: [
              if (onMessage != null)
                QuietButton(label: 'Message', icon: LucideIcons.messageSquare, onPressed: onMessage),
              SolidButton(label: 'Open', onPressed: onOpen),
            ],
            menu: menu,
          ),
        ],
      ),
    );
  }
}

/// A plan's sessions as segments, one 6 dp segment per session, 4 dp apart, the used ones green; past twelve sessions
/// a single bar.
class AllowanceSegments extends StatelessWidget {
  const AllowanceSegments({super.key, required this.used, required this.allowance});

  final int used;
  final int allowance;

  @override
  Widget build(BuildContext context) {
    final done = used.clamp(0, allowance);
    if (allowance > 12) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(3),
        child: LinearProgressIndicator(
          value: allowance == 0 ? 0 : done / allowance,
          minHeight: 6,
          backgroundColor: AppColors.surfaceContainer,
          color: MentoringColors.green,
        ),
      );
    }
    return Semantics(
      label: '$done of $allowance used',
      child: Row(
        children: [
          for (var i = 0; i < allowance; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: Container(
                key: ValueKey('segment-$i-${i < done ? 'used' : 'left'}'),
                height: 6,
                decoration: BoxDecoration(
                  color: i < done ? MentoringColors.green : AppColors.surfaceContainer,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A goal agreed in a pairing (the approved design, 06 and 11): the title with its pill, who it is with and its target
/// (or when it was achieved), and its progress as a bar and a percentage. Key `goal-<id>`.
class GoalProgressRow extends StatelessWidget {
  const GoalProgressRow({super.key, required this.goal, this.onTap, this.focused = false});

  final PairingGoal goal;
  final VoidCallback? onTap;
  final bool focused;

  @override
  Widget build(BuildContext context) {
    final g = goal;
    final rowKey = ValueKey('goal-${g.id}');
    final who = g.counterpartName == null || g.counterpartName!.isEmpty ? null : 'With ${g.counterpartName}';
    final when = g.status == GoalStatus.achieved
        ? (g.achievedAt == null ? null : 'Achieved ${dayLabel(g.achievedAt!)}')
        : (g.targetDate == null ? null : 'Target ${dayLabel(g.targetDate!)}');
    final line = [?who, ?when].join(' · ');
    return MentoringCard(
      key: key == rowKey ? null : rowKey,
      onTap: onTap,
      tint: focused ? MentoringColors.focus : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(child: Text(g.title, style: MentoringText.cardTitle)),
              const SizedBox(width: 10),
              StatusPill(
                g.status.label,
                tone: switch (g.status) {
                  GoalStatus.open => PillTone.blue,
                  GoalStatus.achieved => PillTone.mint,
                  GoalStatus.dropped => PillTone.grey,
                },
              ),
            ],
          ),
          if (line.isNotEmpty) MetaLine(icon: LucideIcons.users, text: line),
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Row(
              children: [
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(3),
                    child: LinearProgressIndicator(
                      value: g.progress.clamp(0, 100) / 100,
                      minHeight: 6,
                      backgroundColor: AppColors.surfaceContainer,
                      color: g.status == GoalStatus.achieved ? MentoringColors.green : AppColors.primary,
                    ),
                  ),
                ),
                SizedBox(
                  width: 40,
                  child: Text('${g.progress}%', textAlign: TextAlign.right, style: MentoringText.meta),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// "4 open · 1 achieved · 59% average progress": the goals worked towards and reached (a dropped one counts for
/// neither), the one line both sides' Goals tabs read (the approved design, 06 and 11); a count of nothing is left out,
/// and null when no goal counts.
String? goalsSummaryLine(Iterable<PairingGoal> goals) {
  final counted = [
    for (final g in goals)
      if (g.status != GoalStatus.dropped) g,
  ];
  if (counted.isEmpty) return null;
  final open = counted.where((g) => g.status == GoalStatus.open).length;
  final achieved = counted.length - open;
  final average = (counted.fold<int>(0, (n, g) => n + g.progress.clamp(0, 100)) / counted.length).round();
  return [if (open > 0) '$open open', if (achieved > 0) '$achieved achieved', '$average% average progress'].join(' · ');
}

/// "Finished (3) · Show": a folded group under a list. Shows [children] once opened; [initiallyOpen] opens it (a
/// focused row inside), or [open] with [onChanged] lets the screen hold it.
class FoldLine extends StatefulWidget {
  const FoldLine(
    this.label,
    this.count, {
    super.key,
    this.children = const [],
    this.initiallyOpen = false,
    this.open,
    this.onChanged,
  });

  final String label;
  final int count;
  final List<Widget> children;
  final bool initiallyOpen;

  /// Set by a screen that holds the fold itself.
  final bool? open;
  final ValueChanged<bool>? onChanged;

  @override
  State<FoldLine> createState() => _FoldLineState();
}

class _FoldLineState extends State<FoldLine> {
  late bool _open = widget.open ?? widget.initiallyOpen;

  bool get _shown => widget.open ?? _open;

  @override
  void didUpdateWidget(FoldLine old) {
    super.didUpdateWidget(old);
    if (widget.initiallyOpen && !old.initiallyOpen) _open = true;
  }

  void _toggle() {
    final next = !_shown;
    if (widget.open == null) setState(() => _open = next);
    widget.onChanged?.call(next);
  }

  @override
  Widget build(BuildContext context) {
    final shown = _shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          expanded: shown,
          child: InkWell(
            key: ValueKey('fold-${widget.label}'),
            onTap: _toggle,
            child: Padding(
              padding: const EdgeInsets.only(top: 18, bottom: 10),
              child: Row(
                children: [
                  Expanded(child: Text('${widget.label} (${widget.count})', style: MentoringText.section)),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                    child: Text(shown ? 'Hide' : 'Show', style: MentoringText.buttonQuiet),
                  ),
                ],
              ),
            ),
          ),
        ),
        if (shown) ...widget.children,
      ],
    );
  }
}

/// What a closed purchase, term or cohort place shows: its title, what kind it was and with whom, how it ended, and
/// what it cost.
class ClosedRowData {
  const ClosedRowData({
    required this.id,
    required this.title,
    required this.kindLine,
    required this.outcome,
    this.outcomeIcon = LucideIcons.info,
    this.amountPaisa,
    this.person,
  });

  final String id;
  final String title;
  final String kindLine;
  final String outcome;
  final IconData outcomeIcon;

  /// Drawn at the right ("Free" at 0); none when null.
  final int? amountPaisa;

  /// Whose face leads the row: the mentee's on the mentor's Past Plans, whose fold sits under the Mentees rows and
  /// draws them alike (R2-6; the website's `TermRow`). None elsewhere (the approved design, 05 and 09).
  final Person? person;
}

/// A sale or a purchase that has closed (the approved design, 05 and 09): its title with the amount at the right, the
/// kind line, how it ended, then its buttons with the row's ⋯; with a [ClosedRowData.person], their face at the left
/// of the title and the kind line, as a Mentees row draws it. Key `closed-<id>`.
class ClosedRow extends StatelessWidget {
  const ClosedRow({
    super.key,
    required this.data,
    this.onTap,
    this.buttons = const [],
    this.menu = const [],
    this.focused = false,
    this.onPerson,
  });

  final ClosedRowData data;
  final VoidCallback? onTap;
  final List<Widget> buttons;
  final List<SessionItemMenu> menu;
  final bool focused;

  /// The face opens the person's profile.
  final VoidCallback? onPerson;

  @override
  Widget build(BuildContext context) {
    final d = data;
    final rowKey = ValueKey('closed-${d.id}');
    final who = d.person;
    final head = <Widget>[
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(d.title, style: MentoringText.cardTitle)),
          if (d.amountPaisa != null) ...[
            const SizedBox(width: 12),
            Text(moneyLabel(d.amountPaisa!), style: MentoringText.bodyStrong),
          ],
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Text(d.kindLine, style: MentoringText.meta),
      ),
    ];
    return MentoringCard(
      key: key == rowKey ? null : rowKey,
      onTap: onTap,
      tint: focused ? MentoringColors.focus : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (who == null)
            ...head
          else
            Row(
              children: [
                GestureDetector(
                  onTap: onPerson,
                  child: PersonAvatar(person: who, size: 48),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: head),
                ),
              ],
            ),
          MetaLine(icon: d.outcomeIcon, text: d.outcome),
          RowActions(buttons: buttons, menu: menu, menuKey: ValueKey('closed-more-${d.id}')),
        ],
      ),
    );
  }
}

/// A sale (the mentor's side) or a purchase (the mentee's) that has closed.
ClosedRowData closedPurchase(ServicePurchase p, MentoringSide side) {
  final mentor = side == MentoringSide.mentor;
  // One kind has one name on every screen and on both sides (R5, owner 7 Dec 2026).
  final kind = switch (p.type) {
    ServiceType.oneOnOne => '1:1 Call',
    ServiceType.resource => 'Resource',
    ServiceType.groupSession => 'Group Session',
    ServiceType.query => 'Written Consultation',
  };
  final who = (mentor ? p.buyer : p.mentor)?.name;
  final delivered = p.type == ServiceType.resource || p.type == ServiceType.query;
  final heldOn = p.fulfilledAt ?? p.booking?.scheduledAt ?? p.paidAt;
  final reason = _reason(p.cancelReason);
  final (outcome, icon) = switch (p.status) {
    PurchaseStatus.fulfilled => (
      heldOn == null ? (delivered ? 'Delivered' : 'Held') : '${delivered ? 'Delivered' : 'Held'} ${dayLabel(heldOn)}',
      delivered ? LucideIcons.fileText : LucideIcons.circleCheck,
    ),
    PurchaseStatus.refunded => (
      '${p.refundedAt == null ? 'Refunded' : 'Refunded ${dayLabel(p.refundedAt!)}'}$reason',
      LucideIcons.info,
    ),
    PurchaseStatus.cancelled => ('Cancelled$reason', LucideIcons.info),
    PurchaseStatus.declined => ('Declined${_reason(p.request?.declineReason ?? p.cancelReason)}', LucideIcons.info),
    PurchaseStatus.refundDue => ('Refund due', LucideIcons.info),
    PurchaseStatus.confirmed when p.booking?.status == 'COMPLETED' => ('Payment still due', LucideIcons.info),
    _ => (p.status.label, LucideIcons.info),
  };
  return ClosedRowData(
    id: p.id,
    title: p.title,
    kindLine: who == null ? kind : '$kind · $who',
    outcome: outcome,
    outcomeIcon: icon,
    // A sale a session credit paid for, in whole or in part, is worth its list price to the mentor, who earns a
    // full-price sale's share, never "Free" or the buyer's part; without the list price it shows no amount (contract
    // §2.5). The buyer's side shows what they paid.
    amountPaisa: mentor && paidWithCredit(p) ? creditedValuePaisa(p) : p.pricePaisa,
  );
}

/// A programme or ongoing plan that has ended, from either side. On the mentor's side a plan cancelled or declined
/// before it was paid for shows no amount, since nothing was sold (the API never charges one); the member's side
/// shows its price as before. On the mentor's side the row leads with the mentee's face (R2-6).
ClosedRowData closedTerm(PlanTerm t, MentoringSide side) {
  final kind = t.programme ? 'Programme' : 'Ongoing Plan';
  final who = t.counterpart?.name;
  final outcome = switch (t.status) {
    'COMPLETED' => 'Completed',
    'EXPIRED' => 'Expired',
    'DECLINED' => 'Declined${_reason(t.declineReason)}',
    'CANCELLED' => 'Cancelled${_reason(t.cancelReason)}',
    'REFUNDED' => 'Refunded${_reason(t.cancelReason)}',
    'REFUND_DUE' => 'Refund due',
    _ => t.statusLabel,
  };
  return ClosedRowData(
    id: t.id,
    title: t.title,
    kindLine: who == null ? kind : '$kind · $who',
    outcome: outcome,
    outcomeIcon: t.status == 'COMPLETED' ? LucideIcons.circleCheck : LucideIcons.info,
    amountPaisa: side == MentoringSide.mentor && (t.status == 'CANCELLED' || t.status == 'DECLINED')
        ? null
        : t.totalPaisa,
    person: side == MentoringSide.mentor ? t.counterpart : null,
  );
}

/// A place in a cohort programme that has closed.
ClosedRowData closedEnrolment(ProgrammeEnrolment e) => ClosedRowData(
  id: e.id,
  title: e.programme?.name ?? 'Cohort Programme',
  kindLine: 'Cohort Programme · Applied as ${e.role.label}',
  outcome: e.statusLabel,
  outcomeIcon: LucideIcons.info,
);

String _reason(String? r) => r == null || r.trim().isEmpty ? '' : ' · Reason: ${r.trim()}';

/// A row of blue words with a glyph ("Find Another Mentor"), closed by the rows' hairline.
class LinkLine extends StatelessWidget {
  const LinkLine({super.key, required this.label, required this.onTap, this.icon = LucideIcons.search});

  final String label;
  final VoidCallback onTap;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          button: true,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Row(
                children: [
                  Icon(icon, size: 16, color: AppColors.primary),
                  const SizedBox(width: 8),
                  Expanded(child: Text(label, style: MentoringText.buttonQuiet)),
                ],
              ),
            ),
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      ],
    );
  }
}

/// Brings the row [key] names into view once, after the frame it is first built in (a notice's or a link's record).
/// Calling it again for the same key does nothing; a key not built yet is tried again on the next call. Called from a
/// build or from anywhere else (a read that just answered): it asks for the frame it waits for.
void revealOnce(GlobalKey key) {
  if (_revealed[key] == true) return;
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (_revealed[key] == true) return;
    final row = key.currentContext;
    if (row == null) return;
    _revealed[key] = true;
    _reveal(row);
  });
  WidgetsBinding.instance.ensureVisualUpdate();
}

const _revealTime = Duration(milliseconds: 300);

/// Scrolls [row] to near the top of the screen. Inside a page's own scroll (My Mentoring's tab bodies, under the header
/// card: [SharesPageScroll]) only the tab's list is moved, and the page's scroll follows it (the header card goes); moving
/// every scroll above it in turn (`Scrollable.ensureVisible`) would move the page's last, which puts the list back at
/// its top. A row already whole on the screen stays where it is.
void _reveal(BuildContext row) {
  if (!SharesPageScroll.within(row)) {
    Scrollable.ensureVisible(row, alignment: 0.1, duration: _revealTime);
    return;
  }
  final object = row.findRenderObject();
  final scrollable = Scrollable.maybeOf(row);
  if (object is! RenderBox || !object.hasSize || scrollable == null) return;
  final top = object.localToGlobal(Offset.zero).dy;
  final screen = MediaQuery.sizeOf(row).height - MediaQuery.paddingOf(row).bottom;
  if (top >= 0 && top + object.size.height <= screen) return;
  final position = scrollable.position;
  final target = RenderAbstractViewport.of(object).getOffsetToReveal(object, 0.1).offset;
  position.animateTo(
    target.clamp(position.minScrollExtent, position.maxScrollExtent),
    duration: _revealTime,
    curve: Curves.ease,
  );
}

final _revealed = Expando<bool>('revealed');
