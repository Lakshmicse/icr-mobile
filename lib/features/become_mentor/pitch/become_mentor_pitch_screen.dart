import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../account/widgets/account_kit.dart' show AccountAvatar;
import '../../mentorship_my/mentoring_links.dart';
import '../../mentorship_my/widgets/kit.dart';
import '../become_mentor_screen.dart';
import '../become_mentor_sections.dart';
import 'pitch_content.dart';
import 'pitch_models.dart';
import 'pitch_repository.dart';

/// Pushes [BecomeMentorPitchScreen]. [links] are resolved here, where the shell's providers can still be found.
Future<void> openBecomeMentorPitch(BuildContext context, {MentorshipLinks? links, VoidCallback? onBack}) =>
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => BecomeMentorPitchScreen(links: MentorshipLinks.of(context, links), onBack: onBack),
      ),
    );

/// "Become a Mentor": why mentor on ICR (the website's `/become-a-mentor`, `BecomeMentorLanding`), one white page with
/// its sections split by hairlines.
///
/// From the top, as the website: the hero with "Become a Mentor" and "Browse Mentors"; Why This Matters Now (three
/// cited figures); the programme's live figures (only while someone is listed); Mentors on ICR (the six best-rated,
/// only when there are some); Why Mentor with ICR; How It Works; What ICR Mentors Say (only when there are quotes);
/// Questions, with "Contact ICR" and the eight answers; and Ready When You Are.
///
/// The three reads run side by side and each section hides itself when its read fails or comes back empty, so the page
/// never ends in an error. Pulling down reads them again. "Become a Mentor" opens the form ([openBecomeMentor]) unless
/// [onBecomeMentor] says otherwise; the app is for members only, so it is always the form, never the sign-up.
class BecomeMentorPitchScreen extends StatefulWidget {
  const BecomeMentorPitchScreen({super.key, this.repository, this.links, this.onBack, this.onBecomeMentor});

  /// A seam for tests; the API by default.
  final MentorPitchRepository? repository;
  final MentorshipLinks? links;
  final VoidCallback? onBack;
  final void Function(BuildContext context)? onBecomeMentor;

  @override
  State<BecomeMentorPitchScreen> createState() => _BecomeMentorPitchScreenState();
}

class _BecomeMentorPitchScreenState extends State<BecomeMentorPitchScreen> {
  late final MentorPitchRepository _repo = widget.repository ?? MentorPitchRepository(api: context.read<ApiClient>());
  late final MentorshipLinks _links = MentorshipLinks.of(context, widget.links);

  PitchStats? _stats;
  List<PitchMentor> _mentors = const [];
  List<PitchTestimonial> _quotes = const [];

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  /// A failed read is a section left out, never an error on the page.
  static Future<T?> _attempt<T>(Future<T> read) async {
    try {
      return await read;
    } catch (_) {
      return null;
    }
  }

  Future<void> _load() async {
    final stats = _attempt(_repo.stats());
    final mentors = _attempt(_repo.topMentors());
    final quotes = _attempt(_repo.testimonials());
    final s = await stats;
    final m = await mentors;
    final q = await quotes;
    if (!mounted) return;
    setState(() {
      _stats = s;
      _mentors = [
        for (final mentor in m ?? const <PitchMentor>[])
          if (mentor.id.isNotEmpty) mentor,
      ].take(6).toList();
      _quotes = [
        for (final quote in q ?? const <PitchTestimonial>[])
          if (quote.quote.isNotEmpty) quote,
      ];
    });
  }

  void _become() {
    final open = widget.onBecomeMentor;
    if (open != null) return open(context);
    unawaited(openBecomeMentor(context, links: _links));
  }

  void _browse() => _links.directory(context);

  @override
  Widget build(BuildContext context) {
    final stats = _stats;
    final sections = <Widget>[
      _hero(),
      _facts(),
      if (stats != null && stats.listedMentors > 0) _StatsBand(stats),
      if (_mentors.isNotEmpty) _mentorsSection(),
      _reasons(),
      _steps(),
      if (_quotes.isNotEmpty) _quotesSection(),
      _questions(),
      _closing(),
    ];
    return MentoringPage(
      title: PitchText.barTitle,
      onBack: widget.onBack,
      onBell: () => _links.notifications(context),
      body: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 28),
          children: [
            for (final (i, section) in sections.indexed) ...[if (i > 0) _rule, section],
          ],
        ),
      ),
    );
  }

  static const _rule = Divider(height: 1, thickness: 1, color: AppColors.cardRule);

  Widget _ctaRow({required Key becomeKey, bool withBrowse = false}) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      _PitchButton(key: becomeKey, label: PitchText.becomeAMentor, filled: true, onPressed: _become),
      if (withBrowse)
        _PitchButton(key: const ValueKey('pitch-browse'), label: PitchText.browseMentors, onPressed: _browse),
    ],
  );

  Widget _hero() => _Block(
    key: const ValueKey('pitch-hero'),
    children: [
      Text(PitchText.icrMentoring, style: _PitchText.overline),
      const SizedBox(height: 6),
      Semantics(header: true, child: Text(PitchText.someoneIsAboutToMake, style: _PitchText.headline)),
      const SizedBox(height: 10),
      Text(PitchText.anHourAMonthWith, style: MentorPageText.body),
      const SizedBox(height: 16),
      _ctaRow(becomeKey: const ValueKey('pitch-cta'), withBrowse: true),
      const SizedBox(height: 12),
      Text(PitchText.freeForIcrMembersYou, style: MentorPageText.meta),
    ],
  );

  Widget _facts() => _Block(
    key: const ValueKey('pitch-facts'),
    children: [
      const _Heading(PitchText.whyThisMattersNow),
      for (final f in pitchFacts) ...[
        const SizedBox(height: 14),
        Column(
          key: ValueKey('fact-${f.id}'),
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(f.figure, style: _PitchText.figure),
            const SizedBox(height: 2),
            Text(f.body, style: MentorPageText.body),
            const SizedBox(height: 2),
            Text(PitchText.source(f.source), style: MentorPageText.meta),
          ],
        ),
      ],
    ],
  );

  Widget _mentorsSection() => Column(
    key: const ValueKey('pitch-mentors'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Block(
        bottom: 8,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(child: _Heading(PitchText.mentorsOnIcr)),
              TextButton(
                key: const ValueKey('pitch-view-all'),
                onPressed: _browse,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
                child: Text(PitchText.viewAll, style: MentorPageText.link),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(PitchText.practitionersAlreadyGivingTheirTime, style: MentorPageText.body),
        ],
      ),
      for (final (i, m) in _mentors.indexed) ...[
        if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: AppColors.cardRule),
        _MentorRow(mentor: m, onTap: () => _links.mentor(context, m.id)),
      ],
      const SizedBox(height: 8),
    ],
  );

  Widget _reasons() => _Block(
    key: const ValueKey('pitch-reasons'),
    children: [
      const _Heading(PitchText.whyMentorWithIcr),
      const SizedBox(height: 4),
      Text(PitchText.youAreNotVolunteeringInto, style: MentorPageText.body),
      for (final r in pitchReasons) ...[
        const SizedBox(height: 16),
        _PointRow(
          key: ValueKey('reason-${r.id}'),
          point: r,
          lead: _Badge(child: Icon(_reasonIcons[r.id], size: 20, color: AppColors.primary)),
        ),
      ],
    ],
  );

  /// The website's icons for the reasons (Material's, as `content.ts` names them).
  static const _reasonIcons = {
    'cpd': Icons.workspace_premium_outlined,
    'thinking': Icons.insights_outlined,
    'standing': Icons.groups_outlined,
    'profession': Icons.diversity_3_outlined,
  };

  Widget _steps() => _Block(
    key: const ValueKey('pitch-steps'),
    children: [
      const _Heading(PitchText.howItWorks),
      const SizedBox(height: 4),
      Text(PitchText.fourStepsTheOnlyOne, style: MentorPageText.body),
      for (final (i, s) in pitchSteps.indexed) ...[
        const SizedBox(height: 16),
        _PointRow(
          key: ValueKey('step-${s.id}'),
          point: s,
          lead: _Badge(filled: true, child: Text('${i + 1}', style: _PitchText.stepNumber)),
        ),
      ],
      const SizedBox(height: 18),
      _ctaRow(becomeKey: const ValueKey('pitch-cta-2')),
    ],
  );

  Widget _quotesSection() => Column(
    key: const ValueKey('pitch-quotes'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Block(bottom: 4, children: [_Heading(PitchText.whatIcrMentorsSay)]),
      for (final (i, q) in _quotes.indexed) ...[
        if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: AppColors.cardRule),
        _QuoteRow(quote: q),
      ],
      const SizedBox(height: 8),
    ],
  );

  Widget _questions() => Column(
    key: const ValueKey('pitch-questions'),
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      _Block(
        bottom: 8,
        children: [
          const _Heading(PitchText.questions),
          const SizedBox(height: 4),
          Text(PitchText.stillUnsureAskUsBefore, style: MentorPageText.body),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: _PitchButton(
              key: const ValueKey('pitch-contact'),
              label: PitchText.contactIcr,
              onPressed: () => unawaited(_links.openSite(context, PitchText.contactPath)),
            ),
          ),
        ],
      ),
      for (final (i, f) in pitchFaqs.indexed) ...[
        if (i > 0) const Divider(height: 1, thickness: 1, indent: 16, endIndent: 16, color: AppColors.cardRule),
        _FaqTile(key: ValueKey('faq-${f.id}'), faq: f),
      ],
      const SizedBox(height: 8),
    ],
  );

  Widget _closing() => _Block(
    key: const ValueKey('pitch-closing'),
    children: [
      const _Heading(PitchText.readyWhenYouAre),
      const SizedBox(height: 4),
      Text(PitchText.tenMinutesToBuildA, style: MentorPageText.body),
      const SizedBox(height: 16),
      _ctaRow(becomeKey: const ValueKey('pitch-cta-3')),
    ],
  );
}

/// The page's own type, beside the become-a-mentor form's [MentorPageText].
class _PitchText {
  _PitchText._();

  static final overline = AppText.plexSans(12.5, FontWeight.w600, AppColors.primary, lineHeight: 18, spacing: 0.3);
  static final headline = AppText.workSans(22, FontWeight.w700, AppColors.slate900, lineHeight: 29);
  static final figure = AppText.workSans(26, FontWeight.w700, AppColors.primary, lineHeight: 32);
  static final statValue = AppText.workSans(24, FontWeight.w700, AppColors.primary, lineHeight: 30);
  static final stepNumber = AppText.workSans(13, FontWeight.w700, Colors.white, lineHeight: 16);
  static final quote = AppText.plexSans(14, FontWeight.w400, AppColors.slate900, lineHeight: 21);
  static final button = AppText.workSans(14, FontWeight.w600, Colors.white, lineHeight: 18);
}

/// A section's padding.
class _Block extends StatelessWidget {
  const _Block({super.key, required this.children, this.bottom = 20});

  final List<Widget> children;
  final double bottom;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 20, 16, bottom),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Semantics(header: true, child: Text(text, style: MentorPageText.group));
}

/// The page's pill buttons: filled blue for "Become a Mentor", outlined blue for the others.
class _PitchButton extends StatelessWidget {
  const _PitchButton({super.key, required this.label, required this.onPressed, this.filled = false});

  final String label;
  final VoidCallback onPressed;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final shape = StadiumBorder(side: filled ? BorderSide.none : const BorderSide(color: AppColors.primary));
    return Semantics(
      button: true,
      child: Material(
        color: filled ? AppColors.primary : Colors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 9),
            child: Text(label, style: _PitchText.button.copyWith(color: filled ? Colors.white : AppColors.primary)),
          ),
        ),
      ),
    );
  }
}

/// The programme's live figures, two by two, in the website's order.
class _StatsBand extends StatelessWidget {
  const _StatsBand(this.stats);

  final PitchStats stats;

  /// 1,234: digits grouped in threes.
  static String _grouped(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

  @override
  Widget build(BuildContext context) {
    final cells = [
      ('listedMentors', stats.listedMentors, 'Mentors Listed'),
      ('cities', stats.cities, 'Cities'),
      ('competencies', stats.competencies, 'Areas of Expertise Covered'),
      ('mentorshipsCompleted', stats.mentorshipsCompleted, 'Mentorships Completed'),
    ];
    Widget cell((String, int, String) c) => Expanded(
      child: Column(
        key: ValueKey('stat-${c.$1}'),
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(_grouped(c.$2), style: _PitchText.statValue),
          const SizedBox(height: 2),
          Text(c.$3, style: MentorPageText.meta),
        ],
      ),
    );
    return Padding(
      key: const ValueKey('pitch-stats'),
      padding: const EdgeInsets.fromLTRB(16, 20, 16, 20),
      child: Column(
        children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [cell(cells[0]), cell(cells[1])]),
          const SizedBox(height: 16),
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [cell(cells[2]), cell(cells[3])]),
        ],
      ),
    );
  }
}

/// A round tint behind a reason's icon or a step's number.
class _Badge extends StatelessWidget {
  const _Badge({required this.child, this.filled = false});

  final Widget child;
  final bool filled;

  @override
  Widget build(BuildContext context) => Container(
    width: 36,
    height: 36,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      shape: BoxShape.circle,
      color: filled ? AppColors.primary : AppColors.primary.withValues(alpha: 0.08),
    ),
    child: child,
  );
}

/// A reason or a step: its badge, then its title and paragraph.
class _PointRow extends StatelessWidget {
  const _PointRow({super.key, required this.point, required this.lead});

  final PitchPoint point;
  final Widget lead;

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      lead,
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(point.title, style: MentorPageText.section),
            const SizedBox(height: 2),
            Text(point.body, style: MentorPageText.body),
          ],
        ),
      ),
    ],
  );
}

String _initials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  return '${parts.first[0]}${parts.length > 1 ? parts.last[0] : ''}'.toUpperCase();
}

/// One of the six best-rated mentors: photo, name, rating (or city), headline, and two certifications and two areas
/// of expertise as chips. Tapping it opens their profile.
class _MentorRow extends StatelessWidget {
  const _MentorRow({required this.mentor, required this.onTap});

  final PitchMentor mentor;
  final VoidCallback onTap;

  static const _star = Color(0xFFF5A623);

  @override
  Widget build(BuildContext context) {
    final m = mentor;
    final certifications = m.certifications.take(2).toList();
    final competencies = m.competencies.take(2).toList();
    final city = m.city;
    final headline = m.headline;
    return InkWell(
      key: ValueKey('pitch-mentor-${m.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AccountAvatar(url: m.avatarUrl, initials: _initials(m.name), size: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(m.name, style: MentorPageText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if (m.ratingCount > 0)
                    Row(
                      key: ValueKey('pitch-rating-${m.id}'),
                      children: [
                        const Icon(Icons.star_rounded, size: 15, color: _star),
                        const SizedBox(width: 3),
                        Text(
                          '${m.rating.toStringAsFixed(1)} (${m.ratingCount})',
                          style: MentorPageText.meta.copyWith(color: AppColors.slate700),
                        ),
                      ],
                    )
                  else if (city != null)
                    Text(city, style: MentorPageText.meta),
                  if (headline != null) ...[
                    const SizedBox(height: 4),
                    Text(headline, style: MentorPageText.body, maxLines: 2, overflow: TextOverflow.ellipsis),
                  ],
                  if (certifications.isNotEmpty || competencies.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    MentorChips(
                      [...certifications, ...competencies],
                      toneOf: (s) =>
                          certifications.contains(s) ? (const Color(0xFFEFF8F2), const Color(0xFF128A52), null) : null,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A mentor's quote: the quote mark, the words, and who said them.
class _QuoteRow extends StatelessWidget {
  const _QuoteRow({required this.quote});

  final PitchTestimonial quote;

  @override
  Widget build(BuildContext context) {
    final q = quote;
    final title = q.authorTitle;
    return Padding(
      key: ValueKey('quote-${q.id}'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.format_quote_rounded, size: 28, color: AppColors.primary.withValues(alpha: 0.5)),
          const SizedBox(height: 2),
          Text(q.quote, style: _PitchText.quote),
          const SizedBox(height: 12),
          Row(
            children: [
              AccountAvatar(url: q.avatarUrl, initials: _initials(q.authorName), size: 40),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(q.authorName, style: MentorPageText.bodyStrong),
                    if (title != null) Text(title, style: MentorPageText.meta),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// One question, opened in place to show its answer. No borders: the hairlines between questions are the page's.
class _FaqTile extends StatelessWidget {
  const _FaqTile({super.key, required this.faq});

  final PitchFaq faq;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    shape: const Border(),
    collapsedShape: const Border(),
    tilePadding: const EdgeInsets.symmetric(horizontal: 16),
    childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
    expandedCrossAxisAlignment: CrossAxisAlignment.start,
    iconColor: AppColors.slate700,
    collapsedIconColor: AppColors.slate700,
    title: Text(faq.question, style: MentorPageText.bodyStrong),
    children: [Text(faq.answer, style: MentorPageText.body)],
  );
}
