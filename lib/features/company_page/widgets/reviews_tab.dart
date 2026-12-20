import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../career/career_format.dart';
import '../../career/career_models.dart';
import '../../career/career_styles.dart' show CareerText, StarRow;
import '../../career/company_insights_controller.dart';
import '../../marketplace/marketplace_models.dart';
import '../../marketplace/widgets/supplier_proofs_tab.dart' show Stars;
import '../company_page_controller.dart';
import 'page_parts.dart';

/// The workplace rating (`RatingSummaryCard`): the average, the spread of stars and the five sub-ratings, unboxed.
class RatingSummaryBlock extends StatelessWidget {
  const RatingSummaryBlock({super.key, required this.summary});

  final RatingSummary summary;

  @override
  Widget build(BuildContext context) {
    final most = summary.distribution.values.fold<int>(1, (a, b) => b > a ? b : a);
    return Column(
      key: const ValueKey('rating-card'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 92,
              child: Column(
                children: [
                  Text(summary.average?.toStringAsFixed(1) ?? '–', style: CareerText.bigNumber),
                  StarRow(value: summary.average ?? 0, size: 14),
                  const SizedBox(height: 2),
                  Text(summary.count == 1 ? '1 review' : '${summary.count} reviews', style: PageText.meta),
                ],
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                children: [
                  for (final star in [5, 4, 3, 2, 1])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Row(
                        children: [
                          SizedBox(width: 10, child: Text('$star', style: PageText.meta)),
                          const SizedBox(width: 6),
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: (summary.distribution[star] ?? 0) / most,
                                minHeight: 6,
                                color: AppColors.amber500,
                                backgroundColor: AppColors.surfaceContainer,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          SizedBox(width: 22, child: Text('${summary.distribution[star] ?? 0}', style: PageText.meta)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        if (summary.subRatings.isNotEmpty) ...[
          const SizedBox(height: 10),
          for (final e in summary.subRatings.entries)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Row(
                children: [
                  Expanded(child: Text(e.key, style: PageText.body)),
                  Text(e.value.toStringAsFixed(1), style: PageText.bodyStrong),
                ],
              ),
            ),
        ],
      ],
    );
  }
}

/// The member's own review, while it is not published (`ReviewsTab`): a muted info row, no tint.
class MyReviewNote extends StatelessWidget {
  const MyReviewNote({super.key, required this.review, this.note});

  final EmployerReview review;

  /// The moderator's note on a refused review (`moderationNote`), said in the sentence when there is one.
  final String? note;

  @override
  Widget build(BuildContext context) {
    final why = note?.trim() ?? '';
    final words = switch (review.status) {
      'APPROVED' => null,
      'REJECTED' when why.isNotEmpty => 'Your review was not published: $why You can edit and resubmit.',
      'REJECTED' => 'Your review was not published. You can edit and resubmit.',
      _ => 'Your review is pending moderation — only you can see this notice.',
    };
    if (words == null) return const SizedBox.shrink();
    return Padding(
      key: const ValueKey('my-review'),
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(LucideIcons.info, size: 16, color: AppColors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(child: Text(words, style: PageText.body)),
        ],
      ),
    );
  }
}

/// One workplace review (`ReviewCard`): the stars, who wrote it and when, then what they liked, what could be
/// better and their advice. No headline and no badge, as on the website.
class ReviewEntry extends StatelessWidget {
  const ReviewEntry({super.key, required this.review});

  final EmployerReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    final who = [
      if ((r.jobTitle ?? '').isNotEmpty) r.jobTitle!,
      if (r.employmentStatus == 'CURRENT') 'Current Employee',
      if (r.employmentStatus == 'FORMER') 'Former Employee',
      formatDay(r.createdAt, year: true),
    ].join(' · ');
    Widget part(String heading, String? text) => (text ?? '').trim().isEmpty
        ? const SizedBox.shrink()
        : Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(heading, style: PageText.bodyStrong),
                const SizedBox(height: 2),
                Text(text!.trim(), style: PageText.body),
              ],
            ),
          );
    return Padding(
      key: ValueKey('review-${r.id}'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          StarRow(value: r.rating.toDouble(), size: 15),
          const SizedBox(height: 4),
          Text(who, style: PageText.meta),
          part('What Employees Liked', r.pros),
          part('Areas for Improvement', r.cons),
          part('Advice to Management', r.advice),
        ],
      ),
    );
  }
}

/// "Recommendations from the Customers" (`SupplierReviews`): the buyers' ratings of a seller.
class BuyerRecommendations extends StatelessWidget {
  const BuyerRecommendations({super.key, required this.supplier, this.footer});

  final Supplier supplier;

  /// Under the ratings: "Rate This Supplier" on the Reviews tab.
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final s = supplier;
    final n = s.ratingCount;
    final complete = s.reviews.length >= n;
    final recommend = s.reviews.isEmpty
        ? 0
        : (100 * s.reviews.where((r) => r.score >= 4).length / s.reviews.length).round();
    final line = complete && n >= 3
        ? '· ${n == 1 ? '1 rating' : '$n ratings'} · $recommend% recommend'
        : (n == 1 ? 'Based on 1 rating' : 'Based on $n ratings');
    return PageSection(
      key: const ValueKey('recommendations'),
      title: 'Recommendations from the Customers',
      subtitle: 'Ratings and recommendations from ICR members with experience working with this organisation.',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (n > 0)
            Row(
              children: [
                Text(s.ratingLabel, style: PageText.bodyStrong),
                const SizedBox(width: 6),
                StarRow(value: s.rating, size: 13),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(line, key: const ValueKey('recommend-line'), style: PageText.meta),
                ),
              ],
            ),
          if (s.reviews.isEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'No recommendations yet. Recommendations will appear when members share their feedback.',
                style: PageText.body,
              ),
            )
          else
            for (final (i, r) in s.reviews.indexed) ...[
              if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.blockRule),
              RecommendationRow(key: ValueKey('proof-${r.id}'), review: r),
            ],
          ?footer,
        ],
      ),
    );
  }
}

/// One buyer's rating as the website draws it (`SupplierReviews`): "VB" in a green circle, who and when, five stars at
/// the end, then what they said in italics, or "Rated without a comment.".
class RecommendationRow extends StatelessWidget {
  const RecommendationRow({super.key, required this.review});

  final SupplierReview review;

  @override
  Widget build(BuildContext context) {
    final r = review;
    final said = (r.comment ?? '').trim();
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                width: 32,
                height: 32,
                alignment: Alignment.center,
                decoration: const BoxDecoration(color: AppColors.successTint, shape: BoxShape.circle),
                child: Text(
                  'VB',
                  style: PageText.meta.copyWith(fontWeight: FontWeight.w700, color: AppColors.successInk),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.byline ?? 'Verified Buyer', style: PageText.bodyStrong),
                    Text(r.role ?? memberLine(r), style: PageText.meta),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Stars(score: r.score, size: 16),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            said.isEmpty ? 'Rated without a comment.' : '\u201c$said\u201d',
            key: ValueKey('proof-said-${r.id}'),
            style: said.isEmpty ? PageText.meta : PageText.body.copyWith(fontStyle: FontStyle.italic),
          ),
        ],
      ),
    );
  }

  /// With no reviewer line from the API: "ICR member · Oct 2026", from when it was left.
  static String memberLine(SupplierReview r) {
    final at = r.createdAt?.toLocal();
    if (at == null) return 'ICR member';
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return 'ICR member · ${months[at.month - 1]} ${at.year}';
  }
}

/// The Reviews tab: a seller's buyer ratings first, then the workplace reviews. Everyone but the company's own admins
/// may write one (MART-13: its employees included); the API's refusal is shown by the form.
class CompanyReviewsTab extends StatelessWidget {
  const CompanyReviewsTab({super.key, required this.c, required this.onWrite, required this.onRate});

  final CompanyPageController c;
  final VoidCallback onWrite;
  final VoidCallback onRate;

  @override
  Widget build(BuildContext context) {
    final s = c.seller;
    final insights = c.insights;
    final admin = c.viewer.isCompanyAdmin;
    final mine = insights?.mine;
    final write = admin || insights == null
        ? null
        : TextButton.icon(
            key: const ValueKey('write-review'),
            onPressed: onWrite,
            icon: const Icon(LucideIcons.pencilLine, size: 15, color: AppColors.primary),
            label: Text(mine == null ? 'Write a Review' : 'Update My Review', style: PageText.link),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (s != null) ...[
          BuyerRecommendations(
            supplier: s.supplier,
            footer: s.onTeam
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: OutlinedButton.icon(
                      key: const ValueKey('rate-supplier'),
                      onPressed: onRate,
                      icon: const Icon(LucideIcons.star, size: 15),
                      label: Text('Rate This Supplier', style: PageText.link),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        minimumSize: const Size.fromHeight(38),
                        side: const BorderSide(color: AppColors.primary),
                        shape: const StadiumBorder(),
                      ),
                    ),
                  ),
          ),
          const PageRule(),
          PageSection(
            title: 'Workplace Reviews',
            subtitle: 'Explore feedback from current and former employees.',
            trailing: write,
            padding: const EdgeInsets.fromLTRB(16, 16, 8, 4),
            child: const SizedBox.shrink(),
          ),
        ] else if (write != null)
          Align(
            alignment: Alignment.centerRight,
            child: Padding(padding: const EdgeInsets.fromLTRB(16, 6, 8, 0), child: write),
          ),
        if (insights == null)
          const PageNotice(
            icon: LucideIcons.messageSquareText,
            title: 'No Reviews Yet',
            body: 'Be the first to review working at this company.',
          )
        else
          _WorkplaceReviews(insights: insights, withSummary: s != null),
      ],
    );
  }
}

class _WorkplaceReviews extends StatelessWidget {
  const _WorkplaceReviews({required this.insights, required this.withSummary});

  final CompanyInsightsController insights;

  /// The workplace rating heads the reviews only for a seller: a company that only hires shows it on Overview, and
  /// the website draws it once.
  final bool withSummary;

  @override
  Widget build(BuildContext context) {
    final i = insights;
    final summary = i.summary;
    final mine = i.mine;
    return PagedRows<EmployerReview>(
      list: i.reviews,
      onRetry: () => i.retry(InsightsTab.reviews),
      onMore: () => i.loadMore(InsightsTab.reviews),
      empty: const PageNotice(
        key: ValueKey('reviews-empty'),
        icon: LucideIcons.messageSquareText,
        title: 'No Reviews Yet',
        body: 'Be the first to review working at this company.',
      ),
      lead: [
        if (withSummary && summary != null && summary.count > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: RatingSummaryBlock(summary: summary),
          ),
        if (mine != null)
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: MyReviewNote(review: mine, note: mine.moderationNote),
          ),
        const PageRule(),
      ],
      builder: (r) => ReviewEntry(review: r),
    );
  }
}
