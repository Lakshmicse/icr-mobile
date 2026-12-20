import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../mentoring_format.dart';
import '../mentoring_models.dart';
import '../widgets/kit.dart';
import 'purchase_money.dart';
import 'sides.dart';

/// A sale or a purchase in full, in a sheet: what it is and with whom, when and how it meets, what it cost (and, for
/// the mentor, what they earn), where it stands and what happened, the side's own [notes] (a decision or a report
/// waiting), then [actions] (the row's own buttons).
Future<void> showPurchaseSheet(
  BuildContext context, {
  required ServicePurchase purchase,
  required MentoringSide side,
  List<String> notes = const [],
  List<Widget> actions = const [],
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    // Taller than the screen, it stops under the status bar, as a form sheet does.
    useSafeArea: true,
    backgroundColor: Colors.white,
    builder: (_) => PurchaseSheet(purchase: purchase, side: side, notes: notes, actions: actions),
  );
}

class PurchaseSheet extends StatelessWidget {
  const PurchaseSheet({
    super.key,
    required this.purchase,
    required this.side,
    this.notes = const [],
    this.actions = const [],
  });

  final ServicePurchase purchase;
  final MentoringSide side;

  /// What the side adds after what happened: "Problem reported on 6 Dec. The ICR team is reviewing it."
  final List<String> notes;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final p = purchase;
    final mentor = side == MentoringSide.mentor;
    // One kind has one name on every screen and on both sides (R5, owner 7 Dec 2026).
    final kind = switch (p.type) {
      ServiceType.oneOnOne => '1:1 Call',
      ServiceType.resource => 'Resource',
      ServiceType.groupSession => 'Group Session',
      ServiceType.query => 'Written Consultation',
    };
    final other = mentor ? p.buyer : p.mentor;
    final b = p.booking;
    final r = p.request;
    final at = b?.scheduledAt ?? r?.scheduledAt ?? p.groupSessionAt;
    final minutes = b?.durationMin ?? r?.durationMin;
    final mode = b?.mode ?? r?.mode;
    // Paid at ₹0 is free, except to the mentor of a sale a session credit paid for, who earns from it; a credit that
    // paid part of the price is named beside what the buyer paid (contract §2.5).
    final amount = !purchasePaid(p)
        ? moneyLabel(p.duePaisa)
        : mentor && paidWithCredit(p)
        ? (p.pricePaisa == 0 ? 'Paid with a session credit' : 'Paid ${inr(p.pricePaisa)} and a session credit')
        : p.pricePaisa == 0
        ? 'Free'
        : 'Paid ${inr(p.pricePaisa)}';
    final earn = mentor && p.netPaisa != null ? ' · You earn ${inr(p.netPaisa!)}' : '';
    final happened = <String>[
      if (p.status == PurchaseStatus.cancelled && (p.cancelReason ?? '').isNotEmpty) 'Cancelled: ${p.cancelReason}',
      if (p.status == PurchaseStatus.refunded)
        (p.cancelReason ?? '').isEmpty ? 'Refunded.' : 'Refunded: ${p.cancelReason}',
      // A late answer waiting on the buyer is not being refunded yet: the API holds the refund until they decide.
      if (p.status == PurchaseStatus.refundDue && !p.lateAnswerPending) 'A refund is due. ICR is processing it.',
      if (p.status == PurchaseStatus.declined && (r?.declineReason ?? '').isNotEmpty) 'Declined: ${r!.declineReason}',
      if ((b?.noShowNote ?? '').isNotEmpty) 'Missed session reported: “${b!.noShowNote}”',
      ...notes,
    ];
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                kind.toUpperCase(),
                style: MentoringText.pill.copyWith(color: AppColors.outline, letterSpacing: 0.8),
              ),
              const SizedBox(height: 4),
              Text(p.title, style: MentoringText.hero),
              if (other != null) MetaLine(icon: LucideIcons.user, text: 'With ${other.name}'),
              if (at != null) MetaLine(icon: LucideIcons.calendarClock, text: '${whenLabel(at)} (${daysFromNow(at)})'),
              if (minutes != null)
                MetaLine(
                  icon: LucideIcons.clock,
                  text: '${minutesLabel(minutes)}${mode == null ? '' : ' · ${modeLabel(mode)}'}',
                ),
              MetaLine(icon: LucideIcons.indianRupee, text: '$amount$earn'),
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: StatusPill(p.status.label, tone: _tone(p.status)),
              ),
              for (final line in happened) MetaLine(icon: LucideIcons.info, text: line, color: AppColors.amber800),
              ActionWrap(top: 14, children: actions),
            ],
          ),
        ),
      ),
    );
  }

  static PillTone _tone(PurchaseStatus s) => switch (s) {
    PurchaseStatus.paid || PurchaseStatus.fulfilled => PillTone.mint,
    PurchaseStatus.accepted || PurchaseStatus.pendingPayment || PurchaseStatus.confirmed => PillTone.amber,
    PurchaseStatus.declined || PurchaseStatus.refundDue => PillTone.red,
    _ => PillTone.grey,
  };
}
