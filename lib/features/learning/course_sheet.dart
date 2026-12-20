import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_error.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../../core/widgets/detail_sheet.dart';
import '../../core/widgets/section_heading.dart';
import '../library/library_models.dart' show DocumentBytes, PreviewKind;
import '../library/pdf_engine.dart';
import '../library/preview_runner.dart';
import '../library/widgets/document_viewer_screen.dart';
import '../learning_hub/hub_models.dart' show Institute;
import '../learning_hub/learning_doors.dart' show pushLearningPage;
import '../learning_hub/partner_screen.dart';
import 'course_faq.dart';
import 'course_framework.dart';
import 'course_sheet_controller.dart';
import 'enrol/enrol_flow.dart';
import 'enrol/price_breakdown.dart';
import 'learning_controller.dart';
import 'learning_format.dart';
import 'learning_models.dart';
import 'learning_styles.dart';
import 'widgets/course_bottom_bar.dart';
import 'widgets/course_more_sections.dart';
import 'widgets/course_picture.dart';
import 'widgets/cover_pill.dart';
import 'widgets/brochure_sheet.dart';
import 'widgets/course_sections.dart';
import 'widgets/enquiry_sheet.dart';
import 'widgets/place_status.dart';
import 'widgets/run_tile.dart';

/// The website's page for [course] (`/learning/professional-development/<code>`), which the app opens as this sheet.
String courseSitePath(Course course) => '/learning/professional-development/${course.code}';

/// Opens a course over the list, as the Course page design. The list's courses go with it, for the cart's and the
/// foot's suggestions.
Future<void> showCourseSheet(BuildContext context, Course course) async {
  final learning = context.read<LearningController>();
  final controller = CourseSheetController(
    repository: learning.repository,
    seed: course,
    onChanged: learning.update,
    catalogue: learning.courses,
  )..load();
  await _presentCourseSheet(context, controller);
}

/// The sheet for [controller]'s course, over whatever is open (a list, or another course's sheet); the controller is
/// disposed once it closes.
Future<void> _presentCourseSheet(BuildContext context, CourseSheetController controller) async {
  await showDetailSheet<void>(
    context,
    place: courseSitePath(controller.course),
    // What the sheet says about a place is drawn on the sheet, not on the page under it (B5).
    ownMessages: true,
    body: (_) => ChangeNotifierProvider.value(value: controller, child: const CourseSheetBody()),
    bottomBar: (_) => ChangeNotifierProvider.value(value: controller, child: const CourseSheetBar()),
  );
  controller.dispose();
}

/// The scrolling part of the sheet.
class CourseSheetBody extends StatelessWidget {
  const CourseSheetBody({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CourseSheetController>();
    final course = controller.course;
    final overview = course.description ?? course.summary;
    final contact = course.contact;
    final about = course.aboutCertificate;
    final related = controller.related(RelatedCoursesRail.limit);

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        const SizedBox(height: 11.7),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10.5),
          child: Text(course.title, style: LearningText.title),
        ),
        if (course.summary != null) ...[
          const SizedBox(height: 5.7),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 10.5),
            child: Text(course.summary!, style: LearningText.subtitle),
          ),
        ],
        const SizedBox(height: 13.3),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 9.5),
          child: _Cover(course: course),
        ),
        if (controller.loading && !course.detailLoaded)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 40),
            child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.2))),
          )
        else if (controller.error != null && !course.detailLoaded)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(controller.error!, style: LearningText.body),
          )
        else ...[
          if (course.runs.isNotEmpty) ...[
            const SizedBox(height: 14.4),
            _ModeTabs(controller: controller),
            const SizedBox(height: 12.2),
            _SelectDateRow(controller: controller),
            const SizedBox(height: 11),
            _RunGrid(controller: controller),
            // "See More Dates" unfolds the rest of the grid; when every run is already on it there is nothing to
            // link to (the website's course page is this sheet).
            if (controller.hasMoreRuns || controller.allDates) ...[
              const SizedBox(height: 11.5),
              Padding(
                padding: const EdgeInsets.only(left: 16.5),
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: controller.toggleAllDates,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(controller.allDates ? 'Show Fewer Dates' : 'See More Dates', style: LearningText.seeMore),
                      const SizedBox(width: 4),
                      Icon(
                        controller.allDates ? LucideIcons.chevronUp : LucideIcons.arrowRight,
                        size: 15,
                        color: AppColors.primary,
                      ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 8.4),
          ] else ...[
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15.5),
              child: _NoRuns(course: course),
            ),
            const SizedBox(height: 12),
          ],
          // Over the button, as the website's panel: why nothing can be joined, or what a place costs.
          if (!course.enrolled && controller.closed) ...[
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 15.5),
              child: Callout(
                key: ValueKey('enrolment-closed'),
                text:
                    'Enrolment is closed and no batch is open. Register your interest and we will tell you when the '
                    'next one opens.',
              ),
            ),
            const SizedBox(height: 10),
          ] else if (!course.enrolled && (controller.covered || controller.shownPrice.listPaisa > 0)) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15.5),
              child: CoursePriceLine(controller: controller),
            ),
            const SizedBox(height: 9),
          ],
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 15.5),
            // A place the member holds replaces the button with what it is and "Withdraw", as the website's panel does.
            child: course.enrolled
                ? PlaceStatus(controller: controller)
                : _WideButton(
                    label: controller.ctaLabel,
                    icon: Symbols.shopping_bag,
                    iconWeight: 600,
                    filled: true,
                    enabled: controller.canAct,
                    onPressed: () => addToCart(context, controller),
                  ),
          ),
          if (!course.enrolled && !controller.closed && controller.full && controller.waitlistOn) ...[
            const SizedBox(height: 6),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15.5),
              child: Text(
                'This batch is full. Joining the waitlist holds your place in order.',
                key: const ValueKey('full-caption'),
                style: LearningText.caption,
              ),
            ),
          ],
          // Only a course with a brochure offers it, as the website's course page shows its prospectus link only
          // then (owner, 2 Nov 2026: a greyed button on the 35 courses without one read as a form that would not
          // open).
          if (course.brochureUrl != null) ...[
            const SizedBox(height: 9.5),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 15.5),
              child: _WideButton(
                label: 'DOWNLOAD BROCHURE',
                icon: Symbols.download,
                iconWeight: 700,
                height: 40,
                onPressed: () => openBrochure(context, controller),
              ),
            ),
          ],
          const SizedBox(height: 24.6),
          const Hairline(color: AppColors.outlineVariant),
          if (overview != null) ...[CourseOverview(text: overview), const SizedBox(height: 6.6), const SectionRule()],
          if (course.outcomes.isNotEmpty) ...[
            KeyTakeaways(outcomes: course.outcomes),
            const SizedBox(height: 24.3),
            const SectionRule(),
          ],
          if (course.provider != null) ...[
            _accreditedBy(context, course.provider!, course.certificateBadges),
            const SizedBox(height: _sectionGap),
            const SectionRule(),
          ],
          if (course.modules.isNotEmpty) ...[
            CourseOutline(modules: course.modules),
            const SizedBox(height: 9.3),
            const SectionRule(),
          ],
          if (WhatItCovers.shows(course)) ...[
            WhatItCovers(course: course),
            const SizedBox(height: _sectionGap),
            const SectionRule(),
          ],
          if (course.audience.isNotEmpty) ...[
            WhoShouldAttend(audience: course.audience),
            const SizedBox(height: 8.2),
            const SectionRule(),
          ],
          if (course.prerequisites.isNotEmpty) ...[
            CoursePrerequisites(items: course.prerequisites),
            const SizedBox(height: 4),
            const SectionRule(),
          ],
          if (formatsOf(course).isNotEmpty) ...[
            HowItIsTaught(formats: formatsOf(course)),
            const SizedBox(height: 6),
            const SectionRule(),
          ],
          if (contact != null) ...[
            ContactBlock(
              contact: contact,
              email: contact.email ?? icrEnquiryEmail,
              talkLabel: contact.whatsapp != null ? "Let's Talk on WhatsApp" : 'Ask the Institute',
              onTalk: () =>
                  contact.whatsapp != null ? openUrl(context, contact.whatsapp!) : askInstitute(context, controller),
              onEmail: () => openUrl(context, mailTo(contact.email ?? icrEnquiryEmail, course)),
              onInHouse: () => inHouse(context, controller),
            ),
            const SizedBox(height: 8.6),
            const SectionRule(indent: 10),
          ],
          if (about != null) ...[
            AboutCertificate(badges: course.certificateBadges, text: about),
            const SizedBox(height: _sectionGap),
            const SectionRule(),
          ],
          WhatYouGet(lines: whatYouGet(course)),
          const SizedBox(height: 5),
          const SectionRule(),
          if (related.isNotEmpty) ...[
            RelatedCoursesRail(courses: related, onOpen: (c) => openRelatedCourse(context, controller, c)),
            const SizedBox(height: _sectionGap),
            const SectionRule(),
          ],
          CourseFaqSection(faqs: courseFaqs(course)),
          const SizedBox(height: _sectionGap),
          if (controller.reviews.isNotEmpty) ...[
            const SectionRule(),
            Testimonials(
              reviews: controller.reviews,
              total: controller.reviewTotal,
              expanded: controller.allReviews,
              onToggle: controller.toggleAllReviews,
            ),
          ],
          const SizedBox(height: 24),
        ],
      ],
    );
  }

  /// What a place the member holds is, in a sentence. A requested place on a partner's course is confirmed by the
  /// institute, as the website says.
  static String placeMessage(Course course) => switch (course.enrolment?.status) {
    EnrolmentStatus.confirmed => 'Your place on ${course.title} is confirmed.',
    EnrolmentStatus.waitlisted => 'You are on the waitlist for ${course.title}.',
    EnrolmentStatus.completed => 'You have completed ${course.title}.',
    _ when course.provider != null => 'Place requested. ${course.provider!.name} will confirm it.',
    _ => 'Place requested. ICR will confirm it by email.',
  };

  /// The big button and the bar's, answered as the website's enrolment panel answers them (`startEnrolment`): the
  /// cart and then the enrol sheet, where a place is requested or bought; a full run's waitlist straight in the enrol
  /// sheet; a closed course's interest on the contact page. A place already held says so.
  static Future<void> addToCart(BuildContext context, CourseSheetController controller) =>
      startEnrolment(context, controller);

  /// A suggested course (the foot's Related Courses, the cart's Frequently Bought Together), opened over this one on
  /// the same source, telling the same list, with the same catalogue.
  static Future<void> openRelatedCourse(BuildContext context, CourseSheetController controller, Course course) {
    final next = CourseSheetController(
      repository: controller.repository,
      seed: course,
      onChanged: controller.onChanged,
      sales: controller.sales,
      catalogue: controller.catalogue,
    )..load();
    return _presentCourseSheet(context, next);
  }

  /// Opens the awarding body's page in the app (its courses); a test swaps it.
  static Future<void> Function(BuildContext context, Institute institute) openInstitute = _openInstitute;

  static Future<void> _openInstitute(BuildContext context, Institute institute) =>
      pushLearningPage<void>(context, (route, back) => PartnerScreen(institute: institute, onBack: back));

  /// The bottom gap of a section added on 11 Dec 2026, before its rule.
  static const _sectionGap = 12.0;

  static Widget _accreditedBy(BuildContext context, CourseProvider provider, List<FeedPicture> badges) {
    final website = provider.website?.trim();
    return AccreditedBy(
      provider: provider,
      // The institute's logo as About the Certificate shows it (`certificateBadges` is that logo).
      logo: badges.isEmpty ? null : badges.first,
      onVisit: website == null || website.isEmpty ? null : () => openExternal(context, websiteUri(website)),
      onViewCourses: provider.slug == null
          ? null
          : () => openInstitute(
              context,
              Institute(
                id: provider.id,
                name: provider.name,
                slug: provider.slug,
                logo: provider.logo,
                website: provider.website,
                verified: provider.verified,
              ),
            ),
    );
  }

  /// An institute's website as typed ("skystar.in") made an address the phone can open.
  static Uri websiteUri(String website) => Uri.parse(website.contains('://') ? website : 'https://$website');

  /// The phone's PDF renderer and the background runner the brochure viewer uses; a test swaps them.
  static PdfEngine Function() brochurePdf = PlatformPdfEngine.new;
  static PreviewRunner brochureRunner = runInBackground;

  /// The brochure, behind a lead (the owner's rule, 30 Oct 2026): the form asks who is reading, then **View
  /// brochure** opens the PDF in the app's own viewer (nothing saved; the website's link would have had the
  /// phone download it) and **Download** hands it to the phone's browser. Once a lead is sent, the form is not
  /// asked again while the sheet is open; with no brochure, a snackbar says so.
  static Future<void> openBrochure(BuildContext context, CourseSheetController controller) async {
    final course = controller.course;
    final url = course.brochureUrl;
    if (url == null) {
      showMessage(context, 'This course has no brochure yet.');
      return;
    }
    final intent = await showBrochureSheet(context, controller);
    if (intent == null || !context.mounted) return;
    if (intent == BrochureIntent.download) {
      await openExternal(context, Uri.parse(url));
      return;
    }
    List<int> bytes;
    try {
      bytes = await controller.repository.brochureBytes(course);
    } on UnsupportedError {
      // A source with no file of its own (the demo's brochure is a web page): the page, in the app.
      if (context.mounted) await openUrl(context, Uri.parse(url));
      return;
    } on Object catch (e) {
      if (context.mounted) showMessage(context, ApiError.from(e).message);
      return;
    }
    if (!context.mounted) return;
    final name = Uri.parse(url).pathSegments.lastOrNull ?? '${course.code}-brochure.pdf';
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DocumentViewerScreen(
          file: DocumentBytes(bytes: Uint8List.fromList(bytes), fileName: name, mimeType: 'application/pdf'),
          kind: PreviewKind.pdf,
          pdf: brochurePdf(),
          runner: brochureRunner,
        ),
      ),
    );
  }

  /// "mailto:" with the course in the subject.
  static Uri mailTo(String address, Course course) =>
      Uri.parse('mailto:$address?subject=${Uri.encodeComponent('${course.title} (${course.code})')}');

  /// The institute's enquiry form, or - for ICR's own course, which has no
  /// institute to write to - the website's contact page with the subject filled.
  static Future<void> _write(
    BuildContext context,
    CourseSheetController controller,
    EnquiryKind kind,
    String subject,
  ) async {
    final course = controller.course;
    if (!controller.canEnquire) {
      final full = Uri.encodeQueryComponent('$subject${course.title} (${course.code})');
      await openSitePage(context, '/contact?subject=$full');
      return;
    }
    await showEnquirySheet(context, controller, kind: kind);
  }

  static Future<void> askInstitute(BuildContext context, CourseSheetController controller) =>
      _write(context, controller, EnquiryKind.question, '');

  /// "Suggest A Date & Location": a date and location request to the institute.
  static Future<void> suggestDate(BuildContext context, CourseSheetController controller) =>
      _write(context, controller, EnquiryKind.dateRequest, 'Date and location request: ');

  /// "take this course as in-house": a corporate enquiry to the institute.
  static Future<void> inHouse(BuildContext context, CourseSheetController controller) =>
      _write(context, controller, EnquiryKind.inHouse, 'In-house delivery: ');
}

/// The bar under the sheet: the brochure glyph and the short button, in Title Case ("Enrol Now").
class CourseSheetBar extends StatelessWidget {
  const CourseSheetBar({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<CourseSheetController>();
    final course = controller.course;
    return CourseBottomBar(
      label: titleCase(course.enrolled ? course.enrolment!.status.label : controller.ctaLabel),
      icon: course.enrolled ? LucideIcons.check : Symbols.shopping_bag,
      // A place already held is no button (bug sheet #15, 9 Nov 2026: "Place requested" answered a tap with
      // nothing it could do); Withdraw sits in the body.
      enabled: controller.canAct && !course.enrolled,
      held: course.enrolled,
      onAction: () => CourseSheetBody.addToCart(context, controller),
      // Only a course with a brochure has the glyph, as only it has the body's DOWNLOAD BROCHURE.
      onBrochure: course.brochureUrl == null ? null : () => CourseSheetBody.openBrochure(context, controller),
    );
  }
}

/// The cover with its badge; the demo's picture carries the design's own.
class _Cover extends StatelessWidget {
  const _Cover({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(10),
      child: SizedBox(
        height: 160,
        child: Stack(
          fit: StackFit.expand,
          children: [
            CoursePicture(
              picture: course.cover,
              child: Center(
                child: Icon(Symbols.school_rounded, fill: 1, size: 40, color: Colors.white.withValues(alpha: 0.5)),
              ),
            ),
            if (course.badge != null)
              Positioned(left: CoverPill.left, bottom: CoverPill.bottom, child: CoverPill(course.badge!)),
          ],
        ),
      ),
    );
  }
}

/// "Face to Face On site Training | Live Virtual Training".
class _ModeTabs extends StatelessWidget {
  const _ModeTabs({required this.controller});

  final CourseSheetController controller;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.5),
      child: Column(
        children: [
          // As tall as its tallest piece (the 20 dp glyph, or the label at the app's 12 sp floor): the design's
          // 14 dp box cut both. The gap under it gives back the 6 dp it grew by (7.1 -> 1.1).
          Row(
            children: [
              for (final mode in DeliveryMode.values)
                Expanded(
                  child: _ModeTab(
                    mode: mode,
                    active: controller.mode == mode,
                    alignment: mode == DeliveryMode.inPerson ? Alignment.centerLeft : Alignment.center,
                    onTap: () => controller.selectMode(mode),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 1.1),
          SizedBox(
            height: 3,
            child: Stack(
              children: [
                const Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ColoredBox(color: LearningColors.tabRule, child: SizedBox(height: 1)),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: Row(
                    children: [
                      for (final mode in DeliveryMode.values)
                        Expanded(
                          child: ColoredBox(
                            color: controller.mode == mode ? AppColors.primary : Colors.transparent,
                            child: const SizedBox(height: 2.5),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ModeTab extends StatelessWidget {
  const _ModeTab({required this.mode, required this.active, required this.alignment, required this.onTap});

  final DeliveryMode mode;
  final bool active;
  final Alignment alignment;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final color = active ? AppColors.primary : LearningColors.tabInactive;
    return Semantics(
      button: true,
      selected: active,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Align(
          alignment: alignment,
          child: Padding(
            padding: EdgeInsets.only(left: mode == DeliveryMode.inPerson ? 4 : 0),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  mode == DeliveryMode.inPerson ? Symbols.groups : Symbols.devices,
                  size: mode == DeliveryMode.inPerson ? 20 : 16,
                  color: color,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    mode.label,
                    style: active ? LearningText.tab : LearningText.tabInactive,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// "Select Date ............ 2024 Schedule".
class _SelectDateRow extends StatelessWidget {
  const _SelectDateRow({required this.controller});

  final CourseSheetController controller;

  @override
  Widget build(BuildContext context) {
    final schedule = scheduleLabel(controller.runsInMode);
    return Padding(
      padding: const EdgeInsets.only(left: 16.5, right: 16.5),
      // No fixed height: the row is as tall as its text (17 dp at 12 sp, not the design's 16).
      child: Row(
        children: [
          Text('Select Batch', style: LearningText.selectDate),
          const Spacer(),
          if (schedule != null)
            Row(
              key: const ValueKey('schedule-link'),
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Symbols.calendar_month, size: 13, weight: 700, color: AppColors.primary),
                const SizedBox(width: 1.5),
                Text(schedule, style: LearningText.schedule),
              ],
            ),
        ],
      ),
    );
  }
}

/// The 2 × n grid of runs, the "Suggest A Date" tile last.
class _RunGrid extends StatelessWidget {
  const _RunGrid({required this.controller});

  final CourseSheetController controller;

  @override
  Widget build(BuildContext context) {
    final runs = controller.shownRuns;
    final course = controller.course;
    final held = course.enrolment;
    final tiles = <Widget>[
      for (final run in runs)
        RunTile(
          run: run,
          selected: controller.selectedRun?.id == run.id,
          mine: held != null && held.status.active && held.runId == run.id ? held.status : null,
          onTap: () => controller.selectRun(run),
        ),
      SuggestDateTile(onTap: () => CourseSheetBody.suggestDate(context, controller)),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15.5),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (runs.isEmpty) ...[
            Text('No ${controller.mode.label.toLowerCase()} dates are scheduled yet.', style: LearningText.tileEmpty),
            const SizedBox(height: 8),
          ],
          Wrap(spacing: 10.3, runSpacing: 8.5, children: tiles),
        ],
      ),
    );
  }
}

/// A course that schedules no runs: its own cohort date, or "on enquiry".
class _NoRuns extends StatelessWidget {
  const _NoRuns({required this.course});

  final Course course;

  @override
  Widget build(BuildContext context) {
    final starts = course.batchStartsAt;
    final parts = [
      if (starts != null) 'Next cohort starts ${runDates(starts, null)}' else 'Dates on enquiry',
      ?course.durationLabel,
      ?deliveryModeText(course.deliveryMode),
    ];
    return Row(
      children: [
        const Icon(LucideIcons.calendar, size: 13, color: AppColors.primary),
        const SizedBox(width: 6),
        Expanded(child: Text(parts.join(' • '), style: LearningText.tileDateQuiet)),
      ],
    );
  }
}

/// The wide buttons under the grid: filled blue, or white with a hairline.
class _WideButton extends StatelessWidget {
  const _WideButton({
    required this.label,
    required this.icon,
    required this.onPressed,
    this.iconWeight,
    this.filled = false,
    this.enabled = true,
    this.height = 39,
  });

  final String label;
  final IconData icon;

  /// The weight of a Material Symbol (the design's glyphs are bold).
  final double? iconWeight;
  final VoidCallback onPressed;
  final bool filled;
  final bool enabled;
  final double height;

  @override
  Widget build(BuildContext context) {
    final style = filled ? LearningText.primaryButton : LearningText.outlineButton;
    final ink = enabled ? style.color! : style.color!.withValues(alpha: 0.6);
    return Material(
      color: filled ? (enabled ? AppColors.primary : AppColors.primary.withValues(alpha: 0.5)) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: filled ? BorderSide.none : const BorderSide(color: AppColors.outlineVariant),
      ),
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          height: height,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 18, weight: iconWeight, color: ink),
              const SizedBox(width: 5.5),
              Text(label, style: style.copyWith(color: ink)),
            ],
          ),
        ),
      ),
    );
  }
}
