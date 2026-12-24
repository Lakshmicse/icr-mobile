import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/store_rules.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/util/links.dart' show showMessage;
import '../../core/widgets/buttons.dart';
import '../../core/widgets/chips.dart';
import '../account/widgets/photo_picker.dart' show editIfPicture;
import '../support/raise_ticket_sheet.dart' show showRaiseTicketSheet;
import 'apply_rules.dart';
import 'job_detail_controller.dart';
import 'job_links.dart';
import 'job_models.dart';
import 'jobs_styles.dart';
import 'resume_upload.dart';
import 'screening.dart';

/// The cover note's cap (`COVER_NOTE_MAX_CHARS`).
const coverNoteMax = 2000;

/// The most an expected salary may be (`ApplyDto.expectedSalary`).
const expectedSalaryMax = 1000000000;

/// Easy Apply, as the website's apply dialog: who may apply (the groups and
/// the gender a restricted role asks for, read from the profile first), a
/// mobile number if the member has none on file, the résumé to send (or a new
/// one uploaded here), the employer's screening questions, the expected salary
/// (from the profile), an optional note, then `POST /jobs/:id/apply`. A job
/// that takes applications on the employer's own site opens that site instead.
Future<void> startApplication(BuildContext context, JobDetailController controller) async {
  final job = controller.job;
  if (job.externalApply) {
    final site = Uri.tryParse(job.applyUrl!);
    if (site != null) await controller.links.openUri(context, site);
    return;
  }
  final setup = await controller.applyContext();
  if (!context.mounted) return;
  final sent = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.92),
    builder: (_) => ApplyForm(
      controller: controller,
      needsPhone: setup.needsPhone,
      resumes: setup.resumes,
      quota: setup.quota,
      facts: setup.facts,
    ),
  );
  if (sent == true && context.mounted) showMessage(context, 'Application sent to ${job.company.name}.');
}

class ApplyForm extends StatefulWidget {
  const ApplyForm({
    super.key,
    required this.controller,
    required this.needsPhone,
    this.resumes = const [],
    this.quota,
    this.facts,
    this.pickResume = pickResumeFile,
    this.onGenderHelp,
  });

  final JobDetailController controller;
  final bool needsPhone;
  final List<ResumeChoice> resumes;
  final SeekerQuota? quota;

  /// What the profile already holds (the groups declared, the gender, the expected salary). Null when it could not be
  /// read: the form then asks the groups and the gender as if nothing were on file.
  final ApplicantFacts? facts;

  /// The phone's file chooser for "Upload a New Résumé".
  final PickResumeFile pickResume;

  /// "Contact ICR Support" under a gender on file that the role does not take; a support ticket by default.
  final VoidCallback? onGenderHelp;

  @override
  State<ApplyForm> createState() => _ApplyFormState();
}

class _ApplyFormState extends State<ApplyForm> {
  final _phone = TextEditingController();
  final _note = TextEditingController();

  /// Starts from the expected salary on the profile (`resume.desiredSalaryMin`); whatever the member types wins.
  late final _salary = TextEditingController(text: _salaryOnFile(widget.facts?.desiredSalaryMin));
  final _linkedin = TextEditingController();

  /// The groups ticked here, the only ones sent.
  final Set<String> _declared = {};
  String? _gender;
  final Map<String, TextEditingController> _texts = {};
  final Map<String, String> _answers = {};
  final Set<String> _touched = {};
  String? _problem;
  bool _sending = false;

  /// Shows every question's problem once the member tried to send.
  bool _tried = false;

  /// Asks for the number: the profile has none, or the API said it needs one.
  late var _askPhone = widget.needsPhone;

  /// The member's résumés, with any uploaded here first.
  late final List<ResumeChoice> _resumes = [...widget.resumes];
  bool _uploading = false;
  String? _uploadProblem;

  /// The default résumé is chosen to begin with, as the website's.
  late String? _resumeId = widget.resumes.isEmpty
      ? null
      : widget.resumes.firstWhere((r) => r.isDefault, orElse: () => widget.resumes.first).id;

  List<ScreeningQuestion> get _questions => widget.controller.job.screening;

  static String _salaryOnFile(num? rupees) => rupees == null || rupees < 0 ? '' : '${rupees.round()}';

  // Who may apply, as the website's dialog works it out: what the profile declares decides whether the groups are
  // asked again, and a gender on file that is open (none, or "Prefer not to say") is asked once here.

  /// The groups the profile already declares.
  List<String> get _onFile => widget.facts?.identities ?? const [];

  bool get _diversityGated =>
      widget.controller.job.diversityOnly && widget.controller.job.diversityCategories.isNotEmpty;

  /// The declaration on file already covers one of the role's groups.
  bool get _alreadyEligible => widget.controller.job.diversityCategories.any(_onFile.contains);

  bool get _needsDeclaration => _diversityGated && !_alreadyEligible;

  String? get _storedGender => widget.facts?.gender;

  bool get _genderGated => genderRequiredBy(widget.controller.job.genderPreference) != null;

  bool get _genderOpen => !genderIsLocked(_storedGender);

  bool get _needsGender => _genderGated && _genderOpen;

  /// A gender on file that locks and that the role does not take: nothing here can change it.
  bool get _genderMismatch =>
      _genderGated && !_genderOpen && !genderMeetsPreference(widget.controller.job.genderPreference, _storedGender);

  bool get _chosenMismatch =>
      _needsGender && _gender != null && !genderMeetsPreference(widget.controller.job.genderPreference, _gender);

  /// A women's group ticked here needs a gender that locks, so while the one on file is open it is asked here too.
  bool get _groupsNeedGender => _genderOpen && addsWomenGroup(_declared, _onFile);

  bool get _asksGender => _needsGender || _groupsNeedGender;

  String? get _groupProblem =>
      _groupsNeedGender && _gender != null ? womenGroupProblem(_gender, {..._onFile, ..._declared}, _onFile) : null;

  String? get _genderOnly => genderOnlySentence(widget.controller.job.genderPreference);

  @override
  void dispose() {
    _phone.dispose();
    _note.dispose();
    _salary.dispose();
    _linkedin.dispose();
    for (final c in _texts.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _answer(ScreeningQuestion q, String value) => setState(() {
    _answers[q.id] = value;
    _touched.add(q.id);
  });

  String? _problemOf(ScreeningQuestion q) =>
      _tried || _touched.contains(q.id) ? screeningAnswerProblem(q, _answers[q.id]) : null;

  /// Why the eligibility above stops the application, or null.
  String? get _eligibilityProblem {
    if (_needsDeclaration && _declared.isEmpty) return 'Confirm your eligibility first.';
    if (_asksGender && _gender == null) return 'Choose your gender to apply.';
    if (_chosenMismatch) return _genderOnly;
    return _groupProblem;
  }

  Future<void> _upload() async {
    setState(() => _uploadProblem = null);
    ResumeFile? file;
    try {
      file = await widget.pickResume();
    } catch (_) {
      if (mounted) setState(() => _uploadProblem = resumeUploadFailed);
      return;
    }
    if (file == null || !mounted) return;
    // A picture of a résumé goes through the picture editor first (owner, 24 Dec 2026), at its own shape.
    final chosen = file;
    file = await editIfPicture(
      context,
      chosen,
      bytes: chosen.bytes,
      name: chosen.name,
      max: resumeMaxBytes,
      rebuild: (bytes, name) => ResumeFile(bytes: bytes, name: name),
    );
    if (file == null || !mounted) return;
    if (resumeFileProblem(file.name, file.size) != null) {
      setState(() => _uploadProblem = resumeUploadFailed);
      return;
    }
    setState(() => _uploading = true);
    final result = await widget.controller.uploadResume(file);
    if (!mounted) return;
    setState(() {
      _uploading = false;
      final made = result.resume;
      if (made == null) {
        _uploadProblem = result.error ?? resumeUploadFailed;
        return;
      }
      _resumes.insert(0, made);
      _resumeId = made.id;
    });
  }

  Future<void> _submit() async {
    setState(() => _tried = true);
    final eligibility = _eligibilityProblem;
    if (eligibility != null) {
      setState(() => _problem = eligibility);
      return;
    }
    if (_askPhone && _phone.text.trim().length < 8) {
      setState(() => _problem = 'Add the mobile number the employer can reach you on.');
      return;
    }
    final unanswered = _questions.where((q) => screeningAnswerProblem(q, _answers[q.id]) != null).length;
    if (unanswered > 0) {
      setState(
        () => _problem = unanswered == 1
            ? 'Answer the question above in the format it asks for.'
            : 'Answer the $unanswered questions above in the format they ask for.',
      );
      return;
    }
    final job = widget.controller.job;
    final linkedin = linkedinProblem(_linkedin.text);
    if (linkedin != null) {
      setState(() => _problem = linkedin);
      return;
    }
    final salaryText = _salary.text.trim();
    final salary = salaryText.isEmpty ? null : num.tryParse(salaryText);
    if (salaryText.isNotEmpty && (salary == null || salary < 0 || salary > expectedSalaryMax)) {
      setState(() => _problem = 'Enter your expected salary as a yearly amount in rupees.');
      return;
    }
    setState(() {
      _sending = true;
      _problem = null;
    });
    final gender = _asksGender ? _gender : null;
    final result = await widget.controller.apply(
      phone: _phone.text,
      coverNote: _note.text,
      resumeId: _resumeId,
      expectedSalary: salary,
      answers: _questions.isEmpty ? null : {for (final q in _questions) q.id: _answers[q.id] ?? ''},
      linkedinUrl: _linkedin.text,
      diversityIdentities: _declared.isEmpty ? null : _declared.toList(),
      gender: gender,
    );
    if (!mounted) return;
    if (!result.ok) {
      // What the member typed stays: only the sentence and, when the number is
      // what was missing, the field for it are new.
      setState(() {
        _sending = false;
        // The API judges a gender-only role on the gender on file, which locks once set. When the profile could not
        // be read beforehand, a refusal after the member chose one here means that stored gender differs.
        _problem = gender != null && result.message == genderOnlySentence(job.genderPreference)
            ? 'Your ICR profile already holds a different gender, and it locks once set. Ask ICR support to correct it, then apply again.'
            : result.message;
        if (result.needsPhone) _askPhone = true;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  void _genderHelp() {
    final help = widget.onGenderHelp;
    if (help != null) {
      help();
      return;
    }
    showRaiseTicketSheet(context, category: 'OTHER', subject: 'Correct the gender on my profile');
  }

  /// "Eligibility": the groups a diversity-only role is open to, and the gender a gender-only role asks for.
  List<Widget> _eligibility() {
    final job = widget.controller.job;
    final showsDiversity = _diversityGated;
    final showsGender = _genderMismatch || _asksGender;
    if (!showsDiversity && !showsGender) return const [];
    final audience = diversityAudienceSentence(job.diversityCategories);
    final genderProblem = _chosenMismatch ? _genderOnly : _groupProblem;
    return [
      Text('Eligibility', key: const ValueKey('apply-eligibility'), style: JobsText.formLabel),
      const SizedBox(height: 6),
      if (showsDiversity) ...[
        if (_alreadyEligible)
          Text(
            'This role is open only to $audience. Your profile declaration already covers it.',
            key: const ValueKey('apply-diversity-covered'),
            style: JobsText.formHelp.copyWith(fontSize: 13, height: 1.4),
          )
        else ...[
          _Notice(
            key: const ValueKey('apply-diversity-note'),
            text: 'This role is open only to $audience. Confirm below to apply.',
          ),
          for (final c in job.diversityCategories)
            CheckboxListTile(
              key: ValueKey('apply-diversity-$c'),
              dense: true,
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(
                'I identify as: ${diversityLabels[c] ?? c}',
                style: JobsText.formInput.copyWith(fontSize: 14),
              ),
              value: _declared.contains(c),
              onChanged: (on) => setState(() => on == true ? _declared.add(c) : _declared.remove(c)),
            ),
          Text(
            'Voluntary and private. Saved on your profile so you are not asked again, and never shown to employers or '
            'on your public profile. Edit it any time under Profile.',
            style: JobsText.formHelp,
          ),
        ],
        const SizedBox(height: 12),
      ],
      if (_genderMismatch) ...[
        _Notice(
          key: const ValueKey('apply-gender-locked'),
          warning: true,
          text: '${_genderOnly ?? ''} The gender on your profile does not match, so you cannot apply to this role.',
        ),
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: TextButton(
            key: const ValueKey('apply-gender-help'),
            style: TextButton.styleFrom(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              minimumSize: const Size(0, 36),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            onPressed: _genderHelp,
            child: Text('Contact ICR Support', style: AppText.link.copyWith(fontSize: 13)),
          ),
        ),
        const SizedBox(height: 10),
      ] else if (_asksGender) ...[
        _Notice(
          key: const ValueKey('apply-gender-note'),
          text: _needsGender ? '${_genderOnly ?? ''} Choose your gender to apply.' : womenGroupsAskGender,
        ),
        const SizedBox(height: 4),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final (value, label) in genderChoices)
              IcrChip(
                key: ValueKey('apply-gender-$value'),
                label: label,
                tone: _gender == value ? ChipTone.primary : ChipTone.outlined,
                height: 30,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                textStyle: JobsText.filterChip,
                onTap: () => setState(() => _gender = value),
              ),
          ],
        ),
        if (genderProblem != null) ...[
          const SizedBox(height: 6),
          Text(
            genderProblem,
            key: const ValueKey('apply-gender-problem'),
            style: JobsText.formHelp.copyWith(color: AppColors.error),
          ),
        ],
        const SizedBox(height: 6),
        Text(
          'Voluntary and private: saved on your profile, never shown to employers or on your public profile. Once '
          'saved, only ICR support can change it.',
          style: JobsText.formHelp,
        ),
        const SizedBox(height: 12),
      ],
      const SizedBox(height: 4),
    ];
  }

  List<Widget> _resumeBlock() {
    final job = widget.controller.job;
    return [
      Text('Résumé to Send', style: JobsText.formLabel),
      const SizedBox(height: 2),
      Text(
        job.requireResume
            ? 'This job requires a résumé. Choose which one the recruiter sees.'
            : 'Choose which résumé the recruiter sees.',
        style: JobsText.formHelp,
      ),
      const SizedBox(height: 2),
      for (final r in _resumes)
        ResumeOption(
          key: ValueKey('resume-${r.id}'),
          resume: r,
          selected: _resumeId == r.id,
          onTap: () => setState(() => _resumeId = r.id),
        ),
      ResumeUploadButton(
        count: _resumes.length,
        busy: _uploading,
        problem: _uploadProblem,
        onPressed: _sending ? null : _upload,
      ),
      const SizedBox(height: 14),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final job = widget.controller.job;
    final quota = widget.quota;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Apply to ${job.title}', style: JobsText.formTitle),
              const SizedBox(height: 4),
              Text('${job.company.name}${job.place == null ? '' : ' • ${job.place}'}', style: JobsText.formHelp),
              if (quota?.limit != null) ...[
                const SizedBox(height: 12),
                QuotaNotice(quota: quota!, onPlans: () => widget.controller.links.openSite(context, '/career/plans')),
              ],
              const SizedBox(height: 16),
              ..._eligibility(),
              if (_askPhone) ...[
                Text('Mobile Number', style: JobsText.formLabel),
                const SizedBox(height: 4),
                TextField(
                  key: const ValueKey('apply-phone'),
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  maxLength: 30,
                  style: JobsText.formInput,
                  decoration: const InputDecoration(
                    hintText: '+91 98765 43210',
                    isDense: true,
                    counterText: '',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 4),
                Text('The employer needs a way to reach you. It is saved to your profile.', style: JobsText.formHelp),
                const SizedBox(height: 14),
              ],
              ..._resumeBlock(),
              if (_questions.isNotEmpty) ...[
                Text('Employer Questions', style: JobsText.formLabel),
                const SizedBox(height: 8),
                for (final (i, q) in _questions.indexed) ...[
                  ScreeningAnswerField(
                    key: ValueKey('screening-${q.id}'),
                    question: q,
                    index: i,
                    value: _answers[q.id] ?? '',
                    problem: _problemOf(q),
                    textController: q.type == ScreeningType.text || q.type == ScreeningType.numeric
                        ? _texts.putIfAbsent(q.id, TextEditingController.new)
                        : null,
                    onChanged: (v) => _answer(q, v),
                  ),
                  const SizedBox(height: 14),
                ],
              ],
              Text('LinkedIn Profile (Optional)', style: JobsText.formLabel),
              const SizedBox(height: 4),
              TextField(
                key: const ValueKey('apply-linkedin'),
                controller: _linkedin,
                keyboardType: TextInputType.url,
                autocorrect: false,
                style: JobsText.formInput,
                decoration: const InputDecoration(
                  hintText: 'linkedin.com/in/your-name',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              Text('Expected Salary (Optional)', style: JobsText.formLabel),
              const SizedBox(height: 4),
              TextField(
                key: const ValueKey('apply-salary'),
                controller: _salary,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                style: JobsText.formInput,
                decoration: const InputDecoration(
                  hintText: 'Yearly, in rupees',
                  prefixText: '₹ ',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 14),
              Text('Note to the Hiring Team (Optional)', style: JobsText.formLabel),
              const SizedBox(height: 4),
              TextField(
                key: const ValueKey('apply-note'),
                controller: _note,
                minLines: 3,
                maxLines: 6,
                maxLength: coverNoteMax,
                style: JobsText.formInput,
                decoration: const InputDecoration(
                  hintText: 'Why this role suits you',
                  isDense: true,
                  border: OutlineInputBorder(),
                ),
              ),
              if (_problem != null) ...[
                const SizedBox(height: 8),
                Text(_problem!, style: JobsText.formHelp.copyWith(color: AppColors.error)),
              ],
              const SizedBox(height: 16),
              PrimaryButton(
                key: const ValueKey('apply-submit'),
                label: _sending ? 'Sending…' : 'Submit Application',
                icon: LucideIcons.zap,
                // A gender on file that the role does not take: only ICR support can change it, so nothing goes.
                onPressed: _sending || _genderMismatch ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A line the form needs read before applying: an icon and a sentence, no box (info, or a warning in amber).
class _Notice extends StatelessWidget {
  const _Notice({super.key, required this.text, this.warning = false});

  final String text;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(
              warning ? LucideIcons.triangleAlert : LucideIcons.info,
              size: 16,
              color: warning ? AppColors.amber800 : AppColors.primary,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: JobsText.formHelp.copyWith(fontSize: 13, height: 1.4, color: AppColors.onSurface)),
          ),
        ],
      ),
    );
  }
}

/// "7 of 10 applications left this month", with the way to more.
class QuotaNotice extends StatelessWidget {
  const QuotaNotice({super.key, required this.quota, required this.onPlans});

  final SeekerQuota quota;
  final VoidCallback onPlans;

  @override
  Widget build(BuildContext context) {
    final out = !quota.canApply || quota.left == 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      decoration: BoxDecoration(
        color: out ? AppColors.amber50 : AppColors.surfaceContainer,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          Icon(out ? LucideIcons.triangleAlert : LucideIcons.info, size: 16, color: AppColors.onSurfaceVariant),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              out
                  ? 'You have used all ${quota.limit} applications on your plan this month.'
                  : '${quota.left} of ${quota.limit} applications left this month.',
              style: JobsText.formHelp.copyWith(color: AppColors.onSurface),
            ),
          ),
          if (StoreRules.offersPlans)
            TextButton(
              onPressed: onPlans,
              child: Text('View Plans', style: AppText.link.copyWith(fontSize: 13)),
            )
          else
            const SizedBox(height: 40),
        ],
      ),
    );
  }
}

/// One résumé to choose: a radio, its title, "Default", and what the file is ("PDF", "DOCX") or "Profile Only" for the
/// ICR résumé built from the profile.
class ResumeOption extends StatelessWidget {
  const ResumeOption({super.key, required this.resume, required this.selected, required this.onTap});

  final ResumeChoice resume;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final format = resume.format;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 7),
          child: Row(
            children: [
              Icon(
                selected ? Icons.radio_button_checked : Icons.radio_button_unchecked,
                size: 20,
                color: selected ? AppColors.primary : AppColors.outline,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Text(
                  resume.title,
                  style: JobsText.formInput.copyWith(fontSize: 14),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (resume.isDefault) ...[
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(color: AppColors.surfaceContainer, borderRadius: BorderRadius.circular(6)),
                  child: Text('Default', style: AppText.badgeCount.copyWith(color: AppColors.onSurfaceVariant)),
                ),
              ],
              const SizedBox(width: 6),
              if (format != null)
                IcrChip(
                  key: ValueKey('resume-format-${resume.id}'),
                  label: format,
                  tone: ChipTone.outlined,
                  icon: format == 'PDF' ? LucideIcons.fileText : LucideIcons.file,
                  iconSize: 12,
                  height: 20,
                  gap: 4,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  textStyle: AppText.badgeCount.copyWith(color: AppColors.onSurfaceVariant),
                )
              else
                Text('Profile Only', style: JobsText.formHelp),
            ],
          ),
        ),
      ),
    );
  }
}

/// One screening question as the input its answer type asks for, so the
/// member can only answer in that format, with the shared rule's reason under it.
class ScreeningAnswerField extends StatelessWidget {
  const ScreeningAnswerField({
    super.key,
    required this.question,
    required this.index,
    required this.value,
    required this.onChanged,
    this.problem,
    this.textController,
  });

  final ScreeningQuestion question;
  final int index;
  final String value;
  final ValueChanged<String> onChanged;
  final String? problem;

  /// For the typed answers (text, a number).
  final TextEditingController? textController;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('${index + 1}. ${question.prompt}', style: JobsText.formInput.copyWith(fontSize: 14)),
        const SizedBox(height: 6),
        _input(context),
        if (problem != null) ...[
          const SizedBox(height: 4),
          Text(problem!, style: JobsText.formHelp.copyWith(color: AppColors.error)),
        ],
      ],
    );
  }

  Widget _choice(String label, bool selected, VoidCallback onTap) => IcrChip(
    label: label,
    tone: selected ? ChipTone.primary : ChipTone.outlined,
    height: 30,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    textStyle: JobsText.filterChip,
    onTap: onTap,
  );

  Widget _input(BuildContext context) {
    final q = question;
    switch (q.type) {
      case ScreeningType.yesNo:
        return Wrap(
          spacing: 8,
          children: [
            _choice('Yes', value == 'true', () => onChanged('true')),
            _choice('No', value == 'false', () => onChanged('false')),
          ],
        );
      case ScreeningType.singleSelect:
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [for (final o in q.options) _choice(o, value == o, () => onChanged(o))],
        );
      case ScreeningType.multiSelect:
        final picked = value.split(',').map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
        return Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final o in q.options)
              _choice(o, picked.contains(o), () {
                final next = picked.contains(o) ? (picked..remove(o)) : [...picked, o];
                onChanged(next.join(','));
              }),
          ],
        );
      case ScreeningType.rating:
        return Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (var n = 1; n <= q.ratingMax; n++) _choice('$n', value == '$n', () => onChanged('$n'))],
        );
      case ScreeningType.years:
        return DropdownButtonFormField<String>(
          initialValue: value.isEmpty ? null : value,
          isDense: true,
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: 'Select'),
          items: [
            for (var n = 0; n <= screeningYearsMax; n++)
              DropdownMenuItem(
                value: '$n',
                child: Text(
                  n == 0 ? 'Less than a year' : '${yearsChoiceLabel(n)} ${n == 1 ? 'year' : 'years'}',
                  style: JobsText.formInput.copyWith(fontSize: 14),
                ),
              ),
          ],
          onChanged: (v) {
            if (v != null) onChanged(v);
          },
        );
      case ScreeningType.date:
        return OutlinedButton.icon(
          icon: const Icon(LucideIcons.calendar, size: 16),
          label: Text(value.isEmpty ? 'Select a Date' : value, style: JobsText.formInput.copyWith(fontSize: 14)),
          onPressed: () async {
            final now = DateTime.now();
            final picked = await showDatePicker(
              context: context,
              initialDate: DateTime.tryParse(value) ?? now,
              firstDate: DateTime(now.year - 60),
              lastDate: DateTime(now.year + 10),
            );
            if (picked != null) onChanged(isoDay(picked));
          },
        );
      case ScreeningType.numeric:
        return TextField(
          controller: textController,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          style: JobsText.formInput,
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder(), hintText: '0'),
          onChanged: onChanged,
        );
      case ScreeningType.text:
        return TextField(
          controller: textController,
          minLines: 2,
          maxLines: 5,
          maxLength: screeningTextMax,
          style: JobsText.formInput,
          decoration: const InputDecoration(isDense: true, border: OutlineInputBorder()),
          onChanged: onChanged,
        );
    }
  }
}

/// yyyy-mm-dd, the day as the API reads a date answer.
String isoDay(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
