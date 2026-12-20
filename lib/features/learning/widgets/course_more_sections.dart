/// The course page's further sections, as the website's course page has them (`CertificationDetail.tsx`,
/// `course/CourseSections.tsx`, `course/CourseIntro.tsx`, `course/CourseFooterBands.tsx`): who awards it, what it covers
/// when it has no modules, what to bring, how it is taught, what you get, related courses and the questions people
/// ask. Each in the course sheet's own section style; the sheet draws one only when it has something to say.
library;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../core/theme/app_colors.dart';
import '../course_framework.dart';
import '../learning_models.dart';
import '../learning_styles.dart';
import 'course_card.dart';
import 'course_picture.dart';

/// The padding every section of the sheet takes (`WhoShouldAttend`'s).
const _sectionPadding = EdgeInsets.fromLTRB(30.5, 13.4, 30, 0);

/// The awarding body, whether ICR has verified it, what ICR's part is, and the way to the institute (the website's
/// `AccreditedBy` band). As on the website it has no heading of its own: the overline "Awarded By" says what it is.
class AccreditedBy extends StatelessWidget {
  const AccreditedBy({super.key, required this.provider, this.logo, this.onVisit, this.onViewCourses});

  final CourseProvider provider;

  /// The institute's logo; the provider's own when not given. The sheet passes the one About the Certificate shows,
  /// so the two are always the same picture.
  final FeedPicture? logo;

  /// Opens the institute's own website; null without one.
  final VoidCallback? onVisit;

  /// Opens the institute's page in the app; null without a public slug.
  final VoidCallback? onViewCourses;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('accredited-by'),
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if ((logo ?? provider.logo) != null) ...[
            SizedBox(
              height: 48,
              width: 120,
              child: Align(
                alignment: Alignment.centerLeft,
                child: CoursePicture(picture: logo ?? provider.logo, fit: BoxFit.contain, plate: Colors.white),
              ),
            ),
            const SizedBox(height: 10),
          ],
          Text('Awarded By', style: LearningText.overline),
          const SizedBox(height: 3),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(provider.name, style: LearningText.section),
              if (provider.verified)
                Container(
                  key: const ValueKey('icr-verified'),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.emerald200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Symbols.verified, size: 13, fill: 1, color: AppColors.emerald700),
                      const SizedBox(width: 3),
                      Text('ICR Verified', style: LearningText.pricePill),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Delivered through ICR. The credential is awarded by ${provider.name}; ICR hosts the delivery and stands '
            'behind the verification.',
            style: LearningText.takeaway,
          ),
          if (onVisit != null || onViewCourses != null) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                if (onVisit != null)
                  Expanded(
                    child: _SmallButton(label: 'Visit Institute', onTap: onVisit!),
                  ),
                if (onVisit != null && onViewCourses != null) const SizedBox(width: 8),
                if (onViewCourses != null)
                  Expanded(
                    child: _SmallButton(label: 'View Courses', filled: true, onTap: onViewCourses!),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _SmallButton extends StatelessWidget {
  const _SmallButton({required this.label, required this.onTap, this.filled = false});

  final String label;
  final VoidCallback onTap;
  final bool filled;

  @override
  Widget build(BuildContext context) {
    final style = filled ? LearningText.primaryButton : LearningText.outlineButton;
    return Material(
      color: filled ? AppColors.primary : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: filled ? BorderSide.none : const BorderSide(color: AppColors.outlineVariant),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: 36,
          child: Center(
            child: Text(label, style: style, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
        ),
      ),
    );
  }
}

/// A heading's row that folds what is under it, with a hairline above and below (no card).
class _Fold extends StatefulWidget {
  const _Fold({super.key, required this.title, required this.child, this.open = false});

  final String title;
  final Widget child;
  final bool open;

  @override
  State<_Fold> createState() => _FoldState();
}

class _FoldState extends State<_Fold> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
        Semantics(
          button: true,
          expanded: _open,
          child: InkWell(
            onTap: () => setState(() => _open = !_open),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(widget.title, style: LearningText.question)),
                  const SizedBox(width: 8),
                  Icon(
                    _open ? LucideIcons.chevronUp : LucideIcons.chevronDown,
                    size: 16,
                    color: AppColors.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ),
        if (_open) Padding(padding: const EdgeInsets.only(bottom: 10), child: widget.child),
      ],
    );
  }
}

/// "What It Covers" ("Core Competencies" on a certification programme): for a course with no modules, its
/// competencies (open) and the competency domains it maps to (folded). Drawn only when there is either.
class WhatItCovers extends StatelessWidget {
  const WhatItCovers({super.key, required this.course});

  final Course course;

  /// Whether the section has anything to show: no modules, and competencies or a known domain.
  static bool shows(Course course) =>
      course.modules.isEmpty && (course.competencies.isNotEmpty || domainsOf(course).isNotEmpty);

  @override
  Widget build(BuildContext context) {
    final assessment = course.kind == CourseKind.assessment;
    final domains = domainsOf(course);
    final competencies = course.competencies;
    return Padding(
      key: const ValueKey('what-it-covers'),
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(assessment ? 'Core Competencies' : 'What It Covers', style: LearningText.section),
          const SizedBox(height: 8),
          if (competencies.isNotEmpty)
            _Fold(
              title: assessment
                  ? 'Curriculum Competencies (${competencies.length})'
                  : 'Modules (${competencies.length})',
              open: true,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (final item in competencies)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 6),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Padding(
                            padding: EdgeInsets.only(top: 1),
                            child: Icon(Symbols.check_circle, size: 15, color: AppColors.emerald700),
                          ),
                          const SizedBox(width: 8),
                          Expanded(child: Text(item, style: LearningText.takeaway)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          if (domains.isNotEmpty)
            _Fold(
              title: 'Mapped Competency Domains (${domains.length})',
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final d in domains)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: AppColors.outlineVariant),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(d.icon, size: 14, color: AppColors.primary),
                          const SizedBox(width: 4),
                          Flexible(child: Text(d.label, style: LearningText.sheetChip)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
        ],
      ),
    );
  }
}

/// "Prerequisites": what to bring, each after a blue tick.
class CoursePrerequisites extends StatelessWidget {
  const CoursePrerequisites({super.key, required this.items});

  final List<String> items;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('prerequisites'),
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Prerequisites', style: LearningText.section),
          const SizedBox(height: 11.9),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(top: 1),
                    child: Icon(Symbols.check_circle, size: 15, color: AppColors.primary),
                  ),
                  const SizedBox(width: 8),
                  Expanded(child: Text(item, style: LearningText.takeaway)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "How It Is Taught": each known format with its glyph, title and a line on it; hairlines between, no cards.
class HowItIsTaught extends StatelessWidget {
  const HowItIsTaught({super.key, required this.formats});

  final List<LearningFormat> formats;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('how-it-is-taught'),
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('How It Is Taught', style: LearningText.section),
          const SizedBox(height: 6),
          for (final (i, f) in formats.indexed) ...[
            if (i > 0) const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(f.icon, size: 20, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(f.title, style: LearningText.formatTitle),
                        const SizedBox(height: 2),
                        Text(f.description, style: LearningText.caption),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// "What You Get": what the enrolment includes, each after a small blue dot.
class WhatYouGet extends StatelessWidget {
  const WhatYouGet({super.key, required this.lines});

  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('what-you-get'),
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('What You Get', style: LearningText.section),
          const SizedBox(height: 11.9),
          for (final line in lines)
            Padding(
              padding: const EdgeInsets.only(bottom: 7),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 6.5),
                    width: 6,
                    height: 6,
                    decoration: const BoxDecoration(color: AppColors.primary, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 9),
                  Expanded(child: Text(line, style: LearningText.takeaway)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// "Related Courses": a row of the catalogue's own cards, all as tall as the tallest, each opening its course.
class RelatedCoursesRail extends StatelessWidget {
  const RelatedCoursesRail({super.key, required this.courses, required this.onOpen});

  final List<Course> courses;
  final ValueChanged<Course> onOpen;

  /// The website shows nine.
  static const limit = 9;

  /// A card's width, as in the catalogue's two-column grid.
  static const cardWidth = 184.5;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('related-courses'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: _sectionPadding,
          child: Text('Related Courses', style: LearningText.section),
        ),
        const SizedBox(height: 11.9),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: CourseGridRow.padding,
          child: IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, c) in courses.indexed) ...[
                  if (i > 0) const SizedBox(width: CourseGridRow.gap),
                  SizedBox(
                    width: cardWidth,
                    child: CourseCard(key: ValueKey('related-${c.id}'), course: c, onTap: () => onOpen(c)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// "Frequently Asked": the questions the course's own record answers, each folding its answer.
class CourseFaqSection extends StatelessWidget {
  const CourseFaqSection({super.key, required this.faqs});

  final List<(String, String)> faqs;

  @override
  Widget build(BuildContext context) {
    return Padding(
      key: const ValueKey('course-faq'),
      padding: _sectionPadding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Frequently Asked', style: LearningText.section),
          const SizedBox(height: 8),
          for (final (q, a) in faqs)
            _Fold(
              key: ValueKey('faq-$q'),
              title: q,
              child: Text(a, style: LearningText.takeaway),
            ),
          const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
        ],
      ),
    );
  }
}
