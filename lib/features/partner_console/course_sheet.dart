import 'package:flutter/material.dart';

import '../../core/api/api_error.dart';
import '../../core/theme/app_colors.dart';
import '../account/widgets/account_kit.dart';
import '../site/site_kit.dart';
import 'course_categories.dart';
import 'partner_console_controllers.dart';
import 'partner_console_kit.dart';
import 'partner_console_models.dart';
import 'upload_picture.dart';

/// Opens the course sheet (the website's `CourseDialog` for a partner's taught course); true when saved.
Future<bool> showCourseSheet(
  BuildContext context, {
  required CoursesController controller,
  ConsoleCourse? course,
  ConsolePickers pickers = const ConsolePickers(),
}) async =>
    await showEditSheet<bool>(
      context,
      builder: (_) => CourseSheet(controller: controller, course: course, pickers: pickers),
    ) ??
    false;

/// Create or edit a course, in the website's order: the name (its code and URL follow), how it is delivered
/// (stated on an existing course), its delivery mode, the instructor, the short description, the category (one of
/// Master Data's course subjects), a cover and a brochure, the overview, the key takeaways, who should attend and
/// what learners need before starting, then Free or Paid and whether it awards a certificate. A partner's course
/// has no status field: Save keeps its state, and "Save and Publish" appears once it has a batch still going ahead
/// (the API's own rule), unless ICR reviews this institute's courses or the course is recorded.
class CourseSheet extends StatefulWidget {
  const CourseSheet({super.key, required this.controller, this.course, this.pickers = const ConsolePickers()});

  final CoursesController controller;
  final ConsoleCourse? course;
  final ConsolePickers pickers;

  @override
  State<CourseSheet> createState() => _CourseSheetState();
}

class _CourseSheetState extends State<CourseSheet> {
  late final CourseDraft _d = widget.course == null ? CourseDraft() : CourseDraft.fromCourse(widget.course!);
  late final _title = TextEditingController(text: _d.title);
  late final _instructor = TextEditingController(text: _d.instructor);
  late final _summary = TextEditingController(text: _d.summary);
  late final _overview = TextEditingController(text: _d.description);
  late final _certificateTitle = TextEditingController(text: _d.certificateTitle);

  /// The seeded subjects, standing in until Master Data's live list arrives, so the field is never empty or stuck.
  /// While they only stand in, Save does not judge the key (see [CourseCategoryOptions.live]).
  CourseCategoryOptions _categories = CourseCategoryOptions.standIn;
  bool _saving = false;
  bool _dirty = false;
  String? _error;
  bool _uploadingCover = false;
  bool _uploadingBrochure = false;
  String? _coverError;
  String? _brochureError;

  ConsoleCourse? get course => widget.course;
  bool get _live => course?.published ?? false;
  bool get _batchReady => course?.hasActiveBatch ?? false;
  bool get _underReview => widget.controller.underReview;

  /// A recorded video course: no batch, so no delivery mode, no batch caption and no "Save and Publish".
  bool get _recorded => _d.recorded;
  bool get _canSaveAndPublish =>
      widget.controller.can('publish') && !_underReview && course != null && !_live && _batchReady && !_recorded;

  @override
  void initState() {
    super.initState();
    widget.controller.repository.categories().then((options) {
      if (mounted && options.items.isNotEmpty) setState(() => _categories = options);
    }, onError: (_) {});
  }

  @override
  void dispose() {
    _title.dispose();
    _instructor.dispose();
    _summary.dispose();
    _overview.dispose();
    _certificateTitle.dispose();
    super.dispose();
  }

  void _touch(VoidCallback change) => setState(() {
    change();
    _dirty = true;
  });

  Future<void> _pickCategory() async {
    final picked = await showAccountPicker<CourseCategory>(
      context,
      title: 'Category',
      items: _categories.items,
      labelOf: (c) => c.name,
      searchable: _categories.items.length > 8,
      selected: courseCategoryOf(_d.category, _categories.items),
    );
    if (picked == null) return;
    _touch(() => _d.category = picked.key);
  }

  Future<void> _pickMode() async {
    final picked = await showAccountPicker<String>(
      context,
      title: 'Delivery Mode',
      items: courseModeOptions(_d.deliveryMode),
      labelOf: deliveryModeLabel,
      selected: _d.deliveryMode,
    );
    if (picked == null) return;
    _touch(() => _d.deliveryMode = picked);
  }

  Future<void> _pickAccess() async {
    final picked = await showAccountPicker<String>(
      context,
      title: 'Access',
      items: const ['FREE', 'PAID'],
      labelOf: (a) => a == 'PAID' ? 'Paid' : 'Free',
      selected: _d.access,
    );
    if (picked == null) return;
    _touch(() => _d.access = picked);
  }

  Future<void> _pickCover() async {
    setState(() => _coverError = null);
    final chosen = await widget.pickers.pickImage();
    if (chosen == null || !mounted) return;
    // Through the picture editor first (owner, 24 Dec 2026), as the 16:9 cover the course cards show.
    final file = await editUploadPicture(
      context,
      chosen,
      PictureFrame.cover(16 / 9, maxWidth: 1600),
      maxBytes: maxCoverBytes,
    );
    if (file == null || !mounted) return;
    if (file.size > maxCoverBytes) {
      setState(() => _coverError = 'This file is over 2MB. Select a smaller image and try again.');
      return;
    }
    setState(() => _uploadingCover = true);
    try {
      final url = await widget.controller.repository.upload(file);
      _touch(() => _d.imageUrl = url);
    } catch (e) {
      setState(() => _coverError = ApiError.from(e).message);
    } finally {
      if (mounted) setState(() => _uploadingCover = false);
    }
  }

  Future<void> _pickBrochure() async {
    setState(() => _brochureError = null);
    final file = await widget.pickers.pickPdf();
    if (file == null || !mounted) return;
    if (file.mimeType != 'application/pdf') {
      setState(() => _brochureError = 'The brochure must be a PDF.');
      return;
    }
    if (file.size > maxBrochureBytes) {
      setState(() => _brochureError = 'This file is over 10MB. Compress the PDF and try again.');
      return;
    }
    setState(() => _uploadingBrochure = true);
    try {
      final url = await widget.controller.repository.upload(file);
      _touch(() => _d.brochureUrl = url);
    } catch (e) {
      setState(() => _brochureError = ApiError.from(e).message);
    } finally {
      if (mounted) setState(() => _uploadingBrochure = false);
    }
  }

  Future<void> _save({bool publish = false}) async {
    _d.title = _title.text;
    _d.instructor = _instructor.text;
    _d.summary = _summary.text;
    _d.description = _overview.text;
    _d.certificateTitle = _certificateTitle.text;
    setState(() {
      _saving = true;
      _error = null;
    });
    final refusal = await widget.controller.save(course, _d, publish: publish);
    if (!mounted) return;
    if (refusal == null) {
      Navigator.of(context).pop(true);
      return;
    }
    setState(() {
      _saving = false;
      _error = refusal;
    });
  }

  /// The website's hint beside Save: what happens next for a new course, or what an unpublished one lacks.
  String? get _caption {
    if (_recorded) return course == null ? 'Saves as a draft. Add lessons next.' : null;
    if (course == null) return 'Saves as a draft. Add a batch next.';
    return !_live && !_batchReady ? 'Needs a batch to publish.' : null;
  }

  @override
  Widget build(BuildContext context) {
    final complete = _d.completeWith(_categories.items, live: _categories.live);
    final caption = _caption;
    return EditSheet(
      // A recorded course's form is headed plainly, with no sub-heading, whether it is new or being edited.
      title: _recorded ? 'Course Details' : (course == null ? 'New Scheduled Course' : 'Edit Scheduled Course'),
      subtitle: _recorded
          ? null
          : 'What learners see on the course page. Its dates, duration and seats are set on each batch.',
      saving: _saving,
      error: _error,
      dirty: _dirty,
      onSave: complete && !_saving ? () => _save() : null,
      children: [
        if (_underReview && _live)
          const ConsoleNote(
            'ICR reviews this institute’s courses. Changing the title, summary, description, '
            'price, duration, outcomes or audience sends this course back for review. It leaves the '
            'catalogue until ICR approves it.',
          ),
        AccountField(
          key: const Key('course.title'),
          label: 'Course Name',
          required: true,
          controller: _title,
          hint: 'Facility Management Fundamentals',
          textCapitalization: TextCapitalization.words,
          onChanged: (v) => _touch(() => _d.title = v),
        ),
        // How the course is delivered: chosen once, before the course was made, and stated here, never asked again.
        if (course != null)
          Padding(
            key: const Key('course.delivery'),
            padding: const EdgeInsets.only(bottom: 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Delivery', style: SiteText.meta),
                const SizedBox(height: 2),
                // The website's icon before the words: a video for a recorded course, an event note for batches.
                Row(
                  children: [
                    Icon(
                      _recorded ? Icons.smart_display_outlined : Icons.event_note_outlined,
                      size: 18,
                      color: AppColors.slate500,
                    ),
                    const SizedBox(width: 6),
                    Flexible(child: Text(_recorded ? 'Recorded video' : 'Live batches', style: SiteText.strong)),
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _recorded
                      ? 'Learners enrol on the course itself and watch its lessons in their own time.'
                      : 'Learners enrol on a scheduled batch, which carries its own dates, seats and price.',
                  style: SiteText.meta,
                ),
              ],
            ),
          ),
        if (!_recorded)
          AccountSelectField(
            key: const Key('course.deliveryMode'),
            label: 'Delivery Mode',
            hint: 'Not stated',
            value: _d.deliveryMode == null ? null : deliveryModeLabel(_d.deliveryMode!),
            helper: 'How the course is taught. Each run says its own on the batch.',
            onTap: _pickMode,
            onClear: _d.deliveryMode == null ? null : () => _touch(() => _d.deliveryMode = null),
          ),
        AccountField(
          key: const Key('course.instructor'),
          label: 'Instructor',
          controller: _instructor,
          helper: 'Printed on the course page and on the completion certificate.',
          textCapitalization: TextCapitalization.words,
          onChanged: (_) => _touch(() {}),
        ),
        AccountField(
          key: const Key('course.summary'),
          label: 'Short Description',
          required: true,
          controller: _summary,
          maxLines: 2,
          onChanged: (_) => _touch(() {}),
        ),
        AccountSelectField(
          key: const Key('course.category'),
          label: 'Category',
          required: true,
          hint: 'Select a category',
          // A course still on an old key reads as unset until a subject is picked, as the website shows it.
          value: courseCategoryName(_d.category, _categories.items),
          onTap: _pickCategory,
        ),
        UploadField(
          label: 'Cover Image',
          helper: 'PNG, JPG or WEBP, up to 2MB. Shown on the course card and its page.',
          value: _d.imageUrl,
          uploading: _uploadingCover,
          error: _coverError,
          onPick: _pickCover,
          onRemove: () => _touch(() => _d.imageUrl = null),
        ),
        UploadField(
          label: 'Brochure',
          pdf: true,
          helper: 'PDF, up to 10MB. Offered on the course page to everyone, signed in or not.',
          value: _d.brochureUrl,
          uploading: _uploadingBrochure,
          error: _brochureError,
          onPick: _pickBrochure,
          onRemove: () => _touch(() => _d.brochureUrl = null),
        ),
        AccountField(
          key: const Key('course.overview'),
          label: 'Course Overview',
          controller: _overview,
          maxLines: 6,
          minLines: 3,
          helper: 'The opening section of the course page. What the programme is and why it is worth taking.',
          onChanged: (_) => _touch(() {}),
        ),
        const SectionLabel('Course Content'),
        ListEditor(
          label: 'Key Takeaways',
          value: _d.learningOutcomes,
          hint: 'Apply FM best practices across operations and maintenance',
          addLabel: 'Add Another Takeaway',
          onChanged: (v) => _touch(() => _d.learningOutcomes = v),
        ),
        ListEditor(
          label: 'Who Should Attend',
          value: _d.audience,
          numbered: false,
          hint: 'Facility managers moving into a strategic role',
          addLabel: 'Add Another Audience',
          helper: 'One line per audience. Order is not shown to candidates.',
          onChanged: (v) => _touch(() => _d.audience = v),
        ),
        ListEditor(
          label: 'What Learners Need Before Starting',
          value: _d.prerequisites,
          numbered: false,
          hint: 'Two years in facilities, or an equivalent role',
          addLabel: 'Add Another Requirement',
          helper: 'Experience, tools or earlier courses. Leave empty if anyone can start.',
          onChanged: (v) => _touch(() => _d.prerequisites = v),
        ),
        const SectionLabel('Publication'),
        AccountSelectField(
          key: const Key('course.access'),
          label: 'Access',
          hint: 'Free',
          value: _d.access == 'PAID' ? 'Paid' : 'Free',
          onTap: _pickAccess,
        ),
        ConsoleSwitch(
          key: const Key('course.certificate'),
          label: 'Award a Certificate',
          caption:
              'Issued when a learner finishes every section, with a number anyone can check. Switching it on also '
              'issues one to everyone who has already finished this course.',
          value: _d.certificateEnabled,
          onChanged: (on) => _touch(() => _d.certificateEnabled = on),
        ),
        // Switched off, the title typed so far is kept (the website's form keeps it too).
        if (_d.certificateEnabled)
          AccountField(
            key: const Key('course.certificateTitle'),
            label: 'Certificate Title',
            controller: _certificateTitle,
            helper: "What the certificate calls the achievement. Blank: the course's own title.",
            onChanged: (_) => _touch(() {}),
          ),
        if (caption != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(caption, key: const Key('course.caption'), style: SiteText.meta),
          ),
        if (_canSaveAndPublish)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: SiteButton(
              key: const Key('course.saveAndPublish'),
              label: 'Save and Publish',
              busy: _saving,
              onPressed: complete ? () => _save(publish: true) : null,
            ),
          ),
      ],
    );
  }
}
