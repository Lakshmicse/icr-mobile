import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../mentorship_my/mentoring_format.dart';
import '../mentorship_my/mentoring_models.dart';
import '../mentorship_my/widgets/blocks.dart';
import '../mentorship_my/widgets/kit.dart';
import 'mentor_desk_controller.dart';
import 'mentor_desk_models.dart';
import 'offerings/offerings_repository.dart' show OfferingsRepository, platformFeeBps;

/// ICR's fee on the mentor's sales, once read for a desk (the website's `useMentorFeeBps`). The tab is mounted again
/// each time it is opened; the desk lives as long as My Mentoring, so the fee is read once a visit to the page.
final _feeOf = Expando<int>('mentorFeeBps');

/// What the mentor earned, read only: ICR pays out, the app never moves money. Laid out as the website's Earnings tab
/// (`SalesPanel`) on a phone: what waits on the mentor, the statement, the two figures with their note, then how
/// settlement works.
class DeskEarningsTab extends StatefulWidget {
  const DeskEarningsTab({super.key, required this.controller, this.needsYou = 0, this.onOpenEngagements});

  final MentorDeskController controller;

  /// What waits on the mentor on Mentor Engagements (its tab's badge). The website's note above the statement says how
  /// many while there is something, and there is a way there ([onOpenEngagements]).
  final int needsYou;

  /// Opens Mentor Engagements: the note's Open Engagements.
  final VoidCallback? onOpenEngagements;

  @override
  State<DeskEarningsTab> createState() => _DeskEarningsTabState();
}

class _DeskEarningsTabState extends State<DeskEarningsTab> {
  @override
  void initState() {
    super.initState();
    if (_feeOf[widget.controller] == null) _readFee();
  }

  @override
  void didUpdateWidget(DeskEarningsTab old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller && _feeOf[widget.controller] == null) _readFee();
  }

  /// The mentor's own fee: their plan's `mentorship.feeReduction` off the standard one. Until it is read, or when it
  /// cannot be, the standard fee stands, as the website's hook answers before its data arrives.
  Future<void> _readFee() async {
    final desk = widget.controller;
    try {
      _feeOf[desk] = await OfferingsRepository(api: desk.repository.api).mentorFeeBps();
      if (mounted) setState(() {});
    } catch (_) {
      // The standard fee stays.
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.controller;
    final feeBps = _feeOf[c] ?? platformFeeBps;
    final fee = feeBps % 100 == 0 ? '${feeBps ~/ 100}' : '${feeBps / 100}';
    final waiting = widget.needsYou > 0 && widget.onOpenEngagements != null;
    final e = c.earnings.data;
    final loading = e == null && c.earnings.loading;
    final failed = e == null ? c.earnings.error : null;
    // What each ledger line was for, read from the sales and terms already loaded.
    final titles = <String, String>{
      for (final r in c.soldAll.data ?? const <SoldRow>[]) r.id: r.purchase.title,
      for (final t in c.terms.data ?? const <PlanTerm>[]) t.id: t.title,
    };
    final names = <String, String>{
      for (final r in c.soldAll.data ?? const <SoldRow>[])
        if (r.purchase.buyer != null) r.id: r.purchase.buyer!.name,
      for (final t in c.terms.data ?? const <PlanTerm>[])
        if (t.counterpart != null) t.id: t.counterpart!.name,
    };
    final children = <Widget>[
      if (e != null) ...[
        // The website's note while sold items wait on the mentor: answers, calls to close, seats to settle.
        if (waiting)
          Callout(
            key: const ValueKey('earnings-needs-you'),
            text:
                '${countLabel(widget.needsYou, 'sold item')} ${widget.needsYou == 1 ? 'needs' : 'need'} your '
                'attention: consultations to answer, sessions to close and seats to settle.',
            actions: [QuietButton(label: 'Open Engagements', onPressed: widget.onOpenEngagements)],
          ),
        // The statement first, as the website stacks it on a phone, under its name there: the open tab already says
        // Earnings (owner, 9 Nov 2026: a tab's name is never repeated under it).
        SectionTitle(title: 'Statement', top: waiting ? 18 : 0),
        if (e.entries.isEmpty)
          const EmptyNote(
            icon: LucideIcons.wallet,
            compact: true,
            title: 'No Earnings Yet',
            body:
                'Each paid sale appears here once it is fulfilled: a session held, a resource bought, or a programme '
                'or plan paid for. A refund appears as a reversal.',
          ),
        for (final entry in e.entries)
          MentoringCard(
            key: ValueKey('earning-${entry.id}'),
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: entry.settled ? AppColors.emerald50 : AppColors.amber50,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(
                    entry.settled ? LucideIcons.circleCheck : LucideIcons.hourglass,
                    size: 18,
                    color: entry.settled ? AppColors.emerald700 : AppColors.amber800,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        titles[entry.purchaseId ?? entry.subscriptionId] ??
                            (entry.subscriptionId != null ? 'A plan or programme' : 'A sale'),
                        style: MentoringText.cardTitle,
                      ),
                      Text(
                        [
                          // A refund is a second line, minus the sale's credit (the API's REFUND_REVERSAL): it says
                          // so, as the website's Entry column does.
                          if (entry.kind == 'REFUND_REVERSAL') 'Refund reversal',
                          if (names[entry.purchaseId ?? entry.subscriptionId] != null)
                            names[entry.purchaseId ?? entry.subscriptionId]!,
                          dayLabel(entry.createdAt),
                          entry.settled
                              ? 'settled ${dayLabel(entry.settledAt!)}${entry.settlementRef == null ? '' : ' (${entry.settlementRef})'}'
                              : 'awaiting settlement',
                        ].join(' · '),
                        style: MentoringText.meta,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                // "−₹1,199.20" in red for a reversal, as the website prints it.
                Text(
                  inr(entry.amountPaisa),
                  style: entry.amountPaisa < 0
                      ? MentoringText.cardTitle.copyWith(color: AppColors.error)
                      : MentoringText.cardTitle,
                ),
              ],
            ),
          ),
        // Under the statement, the website's two figures and their note (its EarningsCard), then how settlement works.
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: StatStrip(
            tiles: [(inr(e.unsettledPaisa), 'Awaiting Settlement'), (inr(e.settledPaisa), 'Settled to You')],
          ),
        ),
        const FactLine(
          'ICR collects payments and transfers your share monthly. Figures are shown after the platform fee.',
        ),
        const SectionTitle(title: 'How Settlement Works', top: 8),
        FactLine(
          'A sale is credited once it is fulfilled: a session held, a consultation delivered, a resource purchased, '
          'the final day of a seat recorded, or a term paid. The $fee% platform fee is deducted from your share. A '
          'refund reverses the credit. ICR settles outstanding earnings monthly by bank transfer and records the '
          'reference here.',
        ),
      ],
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Earnings',
      // A pull reads the fee again too: a plan bought meanwhile may have lowered it.
      onRefresh: () => Future.wait([c.refreshTab(DeskTab.earnings), _readFee()]),
      children: loading || failed != null ? const [] : children,
    );
  }
}

/// Reviews the mentor received, read only: anonymous ratings from mentees, and reviews of what they sell.
class DeskReviewsTab extends StatelessWidget {
  const DeskReviewsTab({super.key, required this.controller});

  final MentorDeskController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final loading =
        (!c.feedback.loaded && c.feedback.loading) || (!c.serviceReviews.loaded && c.serviceReviews.loading);
    final failed = !c.feedback.loaded && !c.serviceReviews.loaded ? (c.feedback.error ?? c.serviceReviews.error) : null;
    final profile = c.profile;
    final fb = c.feedback.data ?? const <MenteeFeedback>[];
    final sr = c.serviceReviews.data ?? const <ServiceReviewRow>[];
    final children = <Widget>[
      StatStrip(
        tiles: [
          // No ratings yet reads an em dash, as the Overview's Average Rating does (T3-15).
          (profile == null || profile.ratingCount == 0 ? '—' : profile.rating.toStringAsFixed(1), 'Rating'),
          ('${profile?.ratingCount ?? 0}', 'Reviews'),
          ('${profile?.menteesHelped ?? 0}', 'Mentees Helped'),
        ],
      ),
      const GroupLabel('From My Mentees', top: 0),
      if (fb.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            'No mentee has rated a mentorship with you yet. Ratings are anonymous.',
            style: MentoringText.body,
          ),
        ),
      for (final f in fb)
        MentoringCard(
          key: ValueKey('fb-${f.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Stars(f.rating),
                  const Spacer(),
                  Text(dayLabel(f.createdAt), style: MentoringText.meta),
                ],
              ),
              if (f.comment != null)
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(f.comment!, style: MentoringText.quote),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Anonymous mentee', style: MentoringText.meta),
              ),
            ],
          ),
        ),
      const GroupLabel('On My Offerings', top: 12),
      if (sr.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text('No reviews of your sessions or resources yet.', style: MentoringText.body),
        ),
      for (final r in sr)
        MentoringCard(
          key: ValueKey('sr-${r.id}'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  _Stars(r.rating),
                  const Spacer(),
                  Text(dayLabel(r.createdAt), style: MentoringText.meta),
                ],
              ),
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(r.serviceTitle, style: MentoringText.cardTitle),
              ),
              if (r.comment != null)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(r.comment!, style: MentoringText.quote),
                ),
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(r.authorName ?? 'A buyer', style: MentoringText.meta),
              ),
            ],
          ),
        ),
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Reviews',
      onRefresh: () => c.refreshTab(DeskTab.reviews),
      children: loading || failed != null ? const [] : children,
    );
  }
}

class _Stars extends StatelessWidget {
  const _Stars(this.rating);

  final int rating;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (var i = 1; i <= 5; i++)
        Icon(
          i <= rating ? Icons.star_rounded : Icons.star_outline_rounded,
          size: 18,
          color: i <= rating ? MentoringColors.star : AppColors.outline,
        ),
    ],
  );
}
