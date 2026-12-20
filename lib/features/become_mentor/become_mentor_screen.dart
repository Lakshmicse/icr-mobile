import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/auth/auth_controller.dart';
import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import '../account/account_models.dart';
import '../account/account_repository.dart';
import '../account/account_rules.dart' show CareerGap, actsAsAPerson;
import '../account/api_account_repository.dart';
import '../account/phone/phone_sheets.dart' show showPhoneSheet;
import '../account/profile/intro_line.dart' show SecureIntroChoiceStore;
import '../account/profile/preferences/job_preferences_sheet.dart' show showJobPreferencesSheet;
import '../account/profile/profile_controller.dart';
import '../account/profile/sheets/basic_sheets.dart'
    show showCoverSheet, showIntroSheet, showLanguagesSheet, showPhotoSheet;
import '../account/profile/sheets/career_sheets.dart'
    show showCareerBreakSheet, showEducationSheet, showExperienceSheet;
import '../account/profile/sheets/contact_info_sheet.dart' show ContactInfoChoice, showContactInfoSheet;
import '../account/settings/contact_sheet.dart' show showContactSheet;
import '../account/widgets/account_session.dart' show emailConfirmed;
import '../account/widgets/photo_picker.dart' show PhotoPicker, pickImageFromDevice;
import '../mentorship_my/mentoring_format.dart';
import '../mentorship_my/mentoring_links.dart';
import '../mentorship_my/widgets/forms.dart';
import '../mentorship_my/widgets/kit.dart';
import 'become_mentor_controller.dart';
import 'become_mentor_forms.dart';
import 'become_mentor_models.dart';
import 'become_mentor_person.dart';
import 'become_mentor_person_forms.dart';
import 'become_mentor_repository.dart';
import 'become_mentor_rules.dart';
import 'become_mentor_sections.dart';
import 'become_mentor_widgets.dart' show GateRow;

/// Pushes [BecomeMentorScreen].
Future<void> openBecomeMentor(
  BuildContext context, {
  MentorshipLinks? links,
  VoidCallback? onBack,
  OpenConversation? onOpenConversation,
  void Function(BuildContext context, String mentorProfileId)? onOpenMentor,
  void Function(BuildContext context)? onBell,
  OpenSitePath? onOpenWebsite,
  FixTarget? fix,
}) => Navigator.of(context).push(
  MaterialPageRoute<void>(
    builder: (_) => BecomeMentorScreen(
      fix: fix,
      onBack: onBack,
      links: MentorshipLinks.resolve(
        context,
        links,
        onOpenConversation: onOpenConversation,
        onOpenMentor: onOpenMentor,
        onBell: onBell,
        onOpenWebsite: onOpenWebsite,
      ),
    ),
  ),
);

/// 'Become a Mentor' and, once there is a profile, 'My Mentor Profile' (the website's `/mentorship/become-a-mentor`,
/// as redesigned on 7 Dec 2026).
///
/// From the top: where the profile stands (a word with a dot; tapping it says what it means), ICR's note when it
/// turned a profile down, "View Public Profile" once it is listed, and a renewal falling due. Then the two halves, each
/// a white group of sections split by hairlines, as the website says out loud:
///
/// * **Profile Information** is the PERSON's ICR profile: the profile's own head (cover, photo, name, headline, place,
///   Contact Information) and its Experience, Education, Languages and Contact sections, each edited in the profile's
///   own sheet, so a change here changes `/profile` too ([MyProfileController]);
/// * **Mentoring Preferences** is the mentor card: Mentoring Approach, Areas of Expertise, Featured Certifications,
///   Preferred Mentee Groups, Mentoring Availability, the app's own Weekly Hours, and Mentor Training. Each sheet saves
///   on its own (`PUT /mentorship/mentors/me` is a partial patch, and the first save creates the DRAFT).
///
/// An empty section shows only its "+ Add" on its title line (owner, 7 Dec 2026). The app's Supporting Documents and My
/// Listing follow, then the application: the steps, what is still needed (each line opens the sheet that fixes it),
/// the code of conduct and Submit, which lists the profile.
///
/// Callbacks (all optional; every one has a working default): [onOpenMentor] shows the public profile of a listed
/// mentor, [onBell] the notifications, [onOpenWebsite] a page of the website (the learning centre for a training
/// module, the credentials page, `/profile`), [onOpenConversation] is carried for the messaging links of the family.
class BecomeMentorScreen extends StatefulWidget {
  const BecomeMentorScreen({
    super.key,
    this.onBack,
    this.links,
    this.repository,
    this.accountRepository,
    this.onOpenConversation,
    this.onOpenMentor,
    this.onBell,
    this.onOpenWebsite,
    this.pickPhoto = pickImageFromDevice,
    this.pickDocument = pickEvidenceFromDevice,
    this.fix,
    this.now,
  });

  final VoidCallback? onBack;
  final MentorshipLinks? links;

  /// A seam for tests; the API by default.
  final BecomeMentorRepository? repository;

  /// The person's profile (the profile's own repository over the same API client by default).
  final AccountRepository? accountRepository;
  final OpenConversation? onOpenConversation;
  final void Function(BuildContext context, String mentorProfileId)? onOpenMentor;
  final void Function(BuildContext context)? onBell;
  final OpenSitePath? onOpenWebsite;

  /// How a photo or cover (the profile's sheets) and a piece of evidence are chosen (the phone's pickers by default).
  final PhotoPicker pickPhoto;
  final FilePick pickDocument;

  /// The form to open once the page has loaded (`?fix=availability`): the mentor desk's "Say when you are free"
  /// lands on the sheet that says it, not on a page to search.
  final FixTarget? fix;

  /// The clock the career gaps and durations read.
  final DateTime? now;

  @override
  State<BecomeMentorScreen> createState() => _BecomeMentorScreenState();
}

/// ICR's own operator (`OPERATOR_ROLES`): it runs the mentorship programme and takes no part in it.
const _operatorRoles = ['SUPER_ADMIN'];

/// The app's session, or null where none is provided (a screen shown on its own, a test).
AuthController? _sessionOf(BuildContext context) {
  try {
    return Provider.of<AuthController>(context, listen: false);
  } on ProviderNotFoundException {
    return null;
  }
}

class _BecomeMentorScreenState extends State<BecomeMentorScreen> {
  late final BecomeMentorController _c;
  late final MyProfileController _p;
  late final AccountRepository _accounts;
  late final MentorshipLinks _links;
  late final AuthController? _auth = _sessionOf(context);

  /// The website's `RequireMember`: a platform operator is shown why this is not theirs, and nothing is read.
  late final bool _operator = _operatorRoles.contains(_auth?.user?.role);

  @override
  void initState() {
    super.initState();
    final repo = widget.repository ?? BecomeMentorRepository(api: context.read<ApiClient>());
    _accounts = widget.accountRepository ?? ApiAccountRepository(api: repo.api);
    _links = MentorshipLinks.resolve(
      context,
      widget.links,
      onOpenConversation: widget.onOpenConversation,
      onOpenMentor: widget.onOpenMentor,
      onBell: widget.onBell,
      onOpenWebsite: widget.onOpenWebsite,
    );
    final auth = _auth;
    _c = BecomeMentorController(repo, onSessionChanged: auth == null ? null : () => unawaited(auth.refreshUser()));
    _p = MyProfileController(
      _accounts,
      onIdentityChanged: auth?.refreshUser,
      clock: widget.now == null ? null : () => widget.now!,
      // Edit Intro's Organisation and Education are kept on the phone (the API has no field for them).
      introStore: widget.repository == null && !AppConfig.demo ? SecureIntroChoiceStore() : null,
    );
    if (_operator) return;
    unawaited(_p.load());
    _c.start().then((_) {
      if (!mounted) return;
      _syncSession();
      final fix = widget.fix;
      if (fix == null || _c.error != null) return;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _fix(context, fix);
      });
    });
  }

  /// Reconciles the session's `mentorStatus` with the profile just read (a reviewer moves it in another session, so
  /// the member's own `/auth/me` is stale until the next read): the website's `useSyncMentorStatus`, at most once.
  void _syncSession() {
    final auth = _auth;
    if (auth?.user == null || _c.error != null || !_c.profile.loaded) return;
    if (auth!.user!.mentorStatus != _c.mentor?.status.api) unawaited(auth.refreshUser());
  }

  @override
  void dispose() {
    _c.dispose();
    _p.dispose();
    super.dispose();
  }

  Future<void> _refresh() => Future.wait([_c.refresh(), _p.refresh()]);

  /// Opens a page of the website (My Profile, the credentials page) and, once the member is back, reads the page
  /// again: what they changed there is here on return, as the website's shared query cache has it (P01-R2).
  Future<void> _openAndReread(String path) async {
    await _links.openSite(context, path);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (_operator) {
      return MentoringPage(
        title: 'Become a Mentor',
        onBack: widget.onBack,
        onBell: () => _links.notifications(context),
        body: const EmptyNote(
          icon: LucideIcons.lock,
          title: 'Access Denied',
          body:
              'Platform administrators run the mentorship programme rather than take part in it. The mentor console is '
              'under Admin → Trust & review.',
        ),
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([_c, _p]),
      builder: (context, _) {
        return MentoringPage(
          title: _c.hasProfile ? 'My Mentor Profile' : 'Become a Mentor',
          onBack: widget.onBack,
          onBell: () => _links.notifications(context),
          body: LoadedList(
            loading: _c.loading,
            error: _c.error,
            errorTitle: 'Unable to Load My Mentor Profile',
            onRefresh: _refresh,
            // The groups run edge to edge; the rest keeps the page's margin.
            padding: const EdgeInsets.only(bottom: 28),
            children: _c.loading || _c.error != null ? const [] : _content(context),
          ),
        );
      },
    );
  }

  // --- the page ---------------------------------------------------------------------

  static Widget _margin(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: child);

  List<Widget> _content(BuildContext context) {
    final c = _c;
    final ready = c.readiness.data;
    final expires = ready?.approvalExpiresAt;
    return [
      _margin(_head(context)),
      // A renewal falling due is rare and time-bound, so it keeps its notice. Its first line is the website's alert
      // title, a heading: Title Case, and "My" for the member's own.
      if (ready?.renewalDue ?? false)
        _margin(
          Callout(
            key: const ValueKey('renewal'),
            tone: PillTone.amber,
            text:
                'My Listing Is Due for Renewal\n'
                'Your mentor listing remains active for two years. Please ensure you have reviewed and agreed to the '
                'Code of Conduct as part of your application.${expires == null ? '' : ' It expires on ${_dayYear(expires)}.'}',
          ),
        ),
      MentorPersonHero(
        controller: _p,
        verified: emailConfirmed(context),
        onEditCover: () => _afterPhoto(showCoverSheet(context, _p, pick: widget.pickPhoto)),
        onEditPhoto: _editPhoto,
        onEditIntro: _editIntro,
        onContactInfo: _contactInfo,
      ),
      MentorSectionGroup(
        key: const ValueKey('group-profile'),
        title: 'Profile Information',
        action: MentorPill(
          key: const ValueKey('open-my-profile'),
          label: 'Open My Profile',
          onPressed: () => _openAndReread('/profile'),
        ),
        children: [
          MentorExperienceSection(
            controller: _p,
            now: widget.now,
            onAddRole: _editRole,
            onEditRole: _editRole,
            onAddBreak: _editBreak,
            onEditBreak: (pause) => _editBreak(pause: pause),
            onGapBreak: (gap) => _editBreak(gap: gap),
            // The website's shortcut from a gap running up to today to the job preferences, as on My Profile.
            onNextRole: actsAsAPerson(_p.profile.value?.role) ? _editPreferences : null,
          ),
          MentorEducationSection(controller: _p, onAdd: _editDegree, onEdit: _editDegree),
          MentorLanguagesSection(controller: _p, onEdit: _editLanguages),
          MentorContactSection(controller: _p, onEdit: _editContact, onPhone: _editPhone),
        ],
      ),
      MentorSectionGroup(
        key: const ValueKey('group-mentoring'),
        title: 'Mentoring Preferences',
        children: [
          _bioSection(context),
          _expertiseSection(context),
          _certificationsSection(context),
          _audienceSection(context),
          _availabilitySection(context),
          _hoursSection(context),
          if (c.trainingRequired) _trainingSection(context),
        ],
      ),
      if (c.hasProfile) _documentsGroup(context),
      if (c.hasProfile) _listingGroup(context),
      _ApplicationCard(
        controller: c,
        onFix: (n) => _fix(context, n.target),
        onReadConduct: () => _conduct(context),
        onAgree: () async {
          final refusal = await c.agreeToConduct();
          if (context.mounted) showMessage(context, refusal ?? 'Agreed. Thank you.');
        },
        onSubmit: () async {
          final refusal = await c.submit();
          if (context.mounted) {
            // Submitting lists the profile; the API says which by the status it returns. A profile ICR is
            // holding gets no reason here: the person a concern is about is never told one exists.
            showMessage(
              context,
              refusal ??
                  (c.status == MentorStatus.approved
                      ? 'Your profile is live. Members can now find you in the mentor directory.'
                      : 'Thank you. Your profile is not listed yet. We will let you know as soon as it is.'),
            );
          }
        },
      ),
      _margin(_raiseConcern(context)),
    ];
  }

  /// Where the profile stands, "View Public Profile" once it is listed, and ICR's note when it turned it down.
  Widget _head(BuildContext context) {
    final m = _c.mentor;
    final status = _c.status;
    return Padding(
      padding: const EdgeInsets.only(top: 6, bottom: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: MentorStatusLine(
                    key: const ValueKey('status-line'),
                    status: status,
                    label: status.label,
                    help: mentorStatusHelp(status),
                  ),
                ),
              ),
              if (m != null && status == MentorStatus.approved)
                MentorPill(
                  key: const ValueKey('view-public'),
                  label: 'View Public Profile',
                  icon: LucideIcons.externalLink,
                  onPressed: () => _links.mentor(context, m.id),
                ),
            ],
          ),
          // The note ICR left when it turned the profile down: the mentor has to act on it.
          if (status == MentorStatus.rejected)
            Callout(
              key: const ValueKey('review-note'),
              tone: PillTone.amber,
              text: m?.reviewNote ?? 'ICR turned this profile down and asked for changes.',
            ),
        ],
      ),
    );
  }

  /// The website's `worriedRaiseIt`, under the application: "raise it with ICR" opens My Mentoring.
  Widget _raiseConcern(BuildContext context) {
    final style = MentorPageText.meta;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 0, 4, 0),
      child: Text.rich(
        key: const ValueKey('raise-line'),
        TextSpan(
          style: style,
          children: [
            const TextSpan(text: 'Worried about something in a mentoring relationship? You can '),
            WidgetSpan(
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              child: Semantics(
                link: true,
                child: InkWell(
                  key: const ValueKey('raise-concern'),
                  onTap: () => _links.openSite(context, '/mentorship/my'),
                  child: Text(
                    'raise it with ICR',
                    style: style.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
            const TextSpan(text: ' from any pairing, and the other person is never told.'),
          ],
        ),
      ),
    );
  }

  /// Opens a sheet of the mentoring half; says so when it saved.
  Future<void> _sheet(BuildContext context, WidgetBuilder builder, {String done = 'Saved.'}) async {
    final saved = await showFormSheet(context, builder);
    if (saved && context.mounted) showMessage(context, done);
  }

  void _fix(BuildContext context, FixTarget t) {
    switch (t) {
      case FixTarget.photo:
        _editPhoto();
      case FixTarget.intro:
        _editIntro();
      case FixTarget.languages:
        _editLanguages();
      case FixTarget.experience:
        _editRole();
      case FixTarget.bio:
        _bio(context);
      case FixTarget.expertise:
        _expertise(context);
      case FixTarget.audience:
        _audience(context);
      case FixTarget.availability:
        _availability(context);
      case FixTarget.certifications:
        _certifications(context);
      case FixTarget.training:
        _training(context);
      case FixTarget.conduct:
        _conduct(context);
    }
  }

  // --- the person: the profile's own sheets -------------------------------------------

  void _say(String message) {
    if (mounted) showMessage(context, message);
  }

  /// A profile sheet closed: says so when it saved, and reads the person again, so the checklist and the steps follow.
  Future<void> _afterSave(Future<bool> sheet, String saved) async {
    final ok = await sheet;
    if (!mounted) return;
    if (ok) _say(saved);
    await _c.reloadPerson();
  }

  /// The photo and cover sheets save as they go and answer nothing.
  Future<void> _afterPhoto(Future<void> sheet) async {
    await sheet;
    if (mounted) await _c.reloadPerson();
  }

  /// A sheet that edits [section] waits for it to be read (saving against nothing would wipe it). While it is out the
  /// member is told so ([loading]); when its read failed they are told that ([failed]) and it is read again (P01-R4).
  /// Both are whole sentences, so a plural reads right.
  bool _needs(Section<Object?> section, {required String loading, required String failed}) {
    if (section.ready) return true;
    if (section.error != null && !section.loading) {
      _say('$failed Try again in a moment.');
      unawaited(_p.retry(section));
    } else {
      _say('$loading Try again in a moment.');
    }
    return false;
  }

  bool _needsProfile() =>
      _needs(_p.profile, loading: 'Your profile is still loading.', failed: 'Your profile did not load.');

  void _editPhoto() {
    if (_needsProfile()) _afterPhoto(showPhotoSheet(context, _p, pick: widget.pickPhoto));
  }

  void _editIntro() {
    if (_needsProfile()) _afterSave(showIntroSheet(context, _p), 'Intro saved.');
  }

  void _editLanguages() {
    if (_needsProfile()) _afterSave(showLanguagesSheet(context, _p), 'Languages saved.');
  }

  void _editRole([Experience? role]) {
    if (_needs(_p.experience, loading: 'Your experience is still loading.', failed: 'Your experience did not load.')) {
      _afterSave(showExperienceSheet(context, _p, role: role), 'Experience saved.');
    }
  }

  void _editDegree([Education? degree]) {
    if (_needs(_p.education, loading: 'Your education is still loading.', failed: 'Your education did not load.')) {
      _afterSave(showEducationSheet(context, _p, degree: degree), 'Education saved.');
    }
  }

  void _editPreferences() {
    if (_needsProfile()) _afterSave(showJobPreferencesSheet(context, _p), 'Job preferences saved.');
  }

  void _editBreak({CareerBreak? pause, CareerGap? gap}) {
    if (_needs(
      _p.breaks,
      loading: 'Your career breaks are still loading.',
      failed: 'Your career breaks did not load.',
    )) {
      _afterSave(showCareerBreakSheet(context, _p, pause: pause, prefill: gap), 'Career break saved.');
    }
  }

  void _editContact() {
    if (_needs(_p.links, loading: 'Your links are still loading.', failed: 'Your links did not load.')) {
      _afterSave(showContactSheet(context, _p), 'Contact information saved.');
    }
  }

  Future<void> _editPhone() async {
    final me = _p.profile.value;
    if (me == null) return;
    final changed = await showPhoneSheet(context, repository: _accounts, phone: me.phone, verified: me.phoneVerified);
    if (changed && mounted) await Future.wait([_p.refresh(), _c.reloadPerson()]);
  }

  /// "Contact Information" in the head: the read-only sheet, then whatever was chosen in it.
  Future<void> _contactInfo() async {
    final me = _p.profile.value;
    if (me == null) return;
    final choice = await showContactInfoSheet(context, _p);
    if (choice == null || !mounted) return;
    switch (choice) {
      case ContactInfoChoice.edit:
        _editContact();
      case ContactInfoChoice.phone:
        await _editPhone();
      case ContactInfoChoice.publicProfile:
        await _links.openSite(context, me.publicPath);
    }
  }

  // --- Mentoring Preferences ----------------------------------------------------------

  Widget _bioSection(BuildContext context) {
    final text = bioToText(_c.mentor?.bioHtml);
    return MentorGroupedSection(
      id: 'bio',
      title: 'Mentoring Approach',
      empty: text.isEmpty,
      onAdd: () => _bio(context),
      addLabel: 'Add My Mentoring Approach',
      onEdit: () => _bio(context),
      editLabel: 'Edit Mentoring Approach',
      child: _Clamped(text, key: const ValueKey('bio-line')),
    );
  }

  Future<void> _bio(BuildContext context) =>
      _sheet(context, (_) => BioForm(initialHtml: _c.mentor?.bioHtml, onSave: _c.saveProfile));

  Widget _expertiseSection(BuildContext context) {
    final m = _c.mentor;
    final areas = m?.competencies ?? const <String>[];
    final topics = m?.topics ?? const <String>[];
    return MentorGroupedSection(
      id: 'expertise',
      title: 'Areas of Expertise',
      empty: areas.isEmpty && topics.isEmpty,
      onAdd: () => _expertise(context),
      addLabel: 'Add Areas of Expertise',
      onEdit: () => _expertise(context),
      editLabel: 'Edit Areas of Expertise',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (areas.isNotEmpty)
            MentorFact(
              label: 'Main Areas',
              child: MentorChips(areas, key: const ValueKey('areas')),
            ),
          if (topics.isNotEmpty) MentorFact(label: 'Happy to Talk About', child: MentorChips(topics)),
        ],
      ),
    );
  }

  Future<void> _expertise(BuildContext context) => _sheet(
    context,
    (_) => ExpertiseForm(
      competencies: _c.mentor?.competencies ?? const [],
      topics: _c.mentor?.topics ?? const [],
      onSave: _c.saveProfile,
    ),
  );

  Widget _certificationsSection(BuildContext context) {
    final certs = _c.mentor?.certifications ?? const <String>[];
    final stale = _c.staleCertifications;
    final held = _c.credentials.data;
    // Nothing to pick from (the website's `nothingToPick`): the way on is the credentials page, not a picker.
    final nothingToPick = certs.isEmpty && _c.credentials.loaded && (held?.held.isEmpty ?? true);
    // A chip reads "CODE · label" for a credential the member holds, and just the code otherwise.
    final heldBy = {for (final h in held?.held ?? const <HeldCredential>[]) h.code.toUpperCase(): h};
    final shown = {
      for (final c in certs) heldBy[c.toUpperCase()] == null ? c : '$c · ${heldBy[c.toUpperCase()]!.label}': c,
    };
    return MentorGroupedSection(
      id: 'certifications',
      title: 'Featured Certifications',
      empty: certs.isEmpty,
      onAdd: nothingToPick ? _manageCredentials : () => _certifications(context),
      addLabel: nothingToPick ? 'Manage My Credentials' : 'Choose Certifications',
      onEdit: () => _certifications(context),
      editLabel: 'Edit Featured Certifications',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MentorChips(
            [...shown.keys],
            key: const ValueKey('certs-chips'),
            toneOf: (label) {
              final code = shown[label]!;
              if (stale.contains(code)) return (AppColors.amber50, AppColors.amber800, null);
              if (heldBy[code.toUpperCase()]?.verified ?? false) {
                return (AppColors.emerald50, AppColors.emerald700, Icons.verified_outlined);
              }
              return null;
            },
          ),
          if (stale.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                '${stale.join(', ')} ${stale.length == 1 ? 'is' : 'are'} no longer on your profile. Remove '
                '${stale.length == 1 ? 'it' : 'them'} before you submit.',
                style: MentoringText.error,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _manageCredentials() => _openAndReread('/profile?tab=credentials&code=1');

  Future<void> _certifications(BuildContext context) async {
    await _c.credentials.ensure();
    if (!context.mounted) return;
    await _sheet(
      context,
      // The picker follows the page's reads, so a credential recorded through "Manage My Credentials" is in it on
      // return; what was already ticked stays ticked.
      (_) => ListenableBuilder(
        listenable: _c,
        builder: (_, _) => CertificationsForm(
          codes: _c.mentor?.certifications ?? const [],
          held: _c.credentials.data?.held ?? const [],
          onSave: _c.saveProfile,
          onManage: _manageCredentials,
        ),
      ),
    );
  }

  Widget _audienceSection(BuildContext context) {
    final m = _c.mentor;
    final audiences = [for (final a in m?.targetAudiences ?? const <String>[]) ?MentorAudience.fromApi(a)?.label];
    final roles = m?.targetRoles ?? const <String>[];
    return MentorGroupedSection(
      id: 'audience',
      title: 'Preferred Mentee Groups',
      empty: audiences.isEmpty && roles.isEmpty,
      onAdd: () => _audience(context),
      addLabel: 'Choose Mentee Groups',
      onEdit: () => _audience(context),
      editLabel: 'Edit Mentee Groups',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (audiences.isNotEmpty) MentorFact(label: 'Who You Want to Mentor', child: MentorChips(audiences)),
          if (roles.isNotEmpty) MentorFact(label: 'Roles You Can Help People Reach', child: MentorChips(roles)),
        ],
      ),
    );
  }

  Future<void> _audience(BuildContext context) async {
    await _c.jobTitles.ensure();
    if (!context.mounted) return;
    await _sheet(
      context,
      (_) => AudienceForm(
        audiences: _c.mentor?.targetAudiences ?? const [],
        roles: _c.mentor?.targetRoles ?? const [],
        jobTitles: _c.jobTitles.data ?? const [],
        onSave: _c.saveProfile,
      ),
    );
  }

  Widget _availabilitySection(BuildContext context) {
    final m = _c.mentor;
    // A profile not yet created shows what its first save starts from (video); one saved with no format says "Not set",
    // as the website does (P01-R3), and its sheet opens with nothing chosen.
    final modes = [
      for (final x in m == null ? const ['VIDEO'] : m.preferredModes) mentorModes[x] ?? x,
    ];
    final note = m?.availabilityNote?.trim() ?? '';
    return MentorGroupedSection(
      id: 'availability',
      title: 'Mentoring Availability',
      onEdit: () => _availability(context),
      editLabel: 'Edit Mentoring Availability',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MentorFact(
            label: 'Meeting Format',
            child: Text(
              modes.isEmpty ? 'Not set' : modes.join(' · '),
              key: const ValueKey('modes-line'),
              style: modes.isEmpty ? MentorPageText.meta : MentorPageText.body,
            ),
          ),
          MentorFact(
            label: 'Session Frequency',
            child: Text(
              m?.cadence == null ? 'No preference' : mentorCadences[m!.cadence] ?? m.cadence!,
              style: MentorPageText.body,
            ),
          ),
          MentorFact(
            label: 'Preferred Days & Times',
            child: Text(
              note.isEmpty ? 'Not set' : note,
              key: const ValueKey('note-line'),
              style: note.isEmpty ? MentorPageText.meta : MentorPageText.body,
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _availability(BuildContext context) =>
      _sheet(context, (_) => AvailabilityForm(profile: _c.mentor, onSave: _c.saveProfile));

  Widget _hoursSection(BuildContext context) {
    final m = _c.mentor;
    final blocks = [...?m?.availability]
      ..sort((a, b) => ((a.weekday + 6) % 7 * 1440 + a.startMin).compareTo((b.weekday + 6) % 7 * 1440 + b.startMin));
    const names = ['Sunday', 'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday'];
    return MentorGroupedSection(
      id: 'hours',
      title: 'Weekly Hours',
      // Hours belong to the mentor profile row, which the first save of any section creates.
      onEdit: m == null ? null : () => _hours(context),
      editLabel: blocks.isEmpty ? 'Set Hours' : 'Edit Hours',
      child: blocks.isEmpty
          ? Text(
              m == null
                  ? 'Save any section above first. Your hours belong to your mentor profile.'
                  : 'No weekly hours set. A mentee asks you for a time instead of selecting a free one.',
              key: const ValueKey('hours-line'),
              style: MentorPageText.meta,
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final b in blocks)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Text(
                      '${names[b.weekday]}  ${minutesOfDay(b.startMin)} – ${minutesOfDay(b.endMin)}',
                      style: MentorPageText.body,
                    ),
                  ),
                Text(m!.timezone.replaceAll('_', ' '), style: MentorPageText.meta),
              ],
            ),
    );
  }

  Future<void> _hours(BuildContext context) => _sheet(
    context,
    (_) => WeeklyHoursForm(
      blocks: _c.mentor?.availability ?? const [],
      timezone: _c.mentor?.timezone ?? 'Asia/Kolkata',
      onSave: _c.saveHours,
    ),
    done: 'Hours saved.',
  );

  // --- the gates --------------------------------------------------------------------

  Widget _trainingSection(BuildContext context) {
    final t = _c.training;
    return MentorGroupedSection(
      id: 'training',
      title: 'Mentor Training',
      trailing: Padding(
        padding: const EdgeInsets.only(right: 8),
        child: StatusPill(
          '${t.completedCount} of ${t.requiredCount} Complete',
          tone: t.allComplete ? PillTone.mint : PillTone.grey,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(3),
            child: LinearProgressIndicator(
              key: const ValueKey('training-bar'),
              value: t.completedCount / (t.requiredCount == 0 ? 1 : t.requiredCount),
              minHeight: 6,
              backgroundColor: AppColors.surfaceContainer,
              color: MentoringColors.green,
            ),
          ),
          const SizedBox(height: 10),
          for (final course in t.required)
            Padding(
              key: ValueKey('course-${course.code}'),
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(
                children: [
                  Expanded(
                    child: GateRow(
                      done: course.completed,
                      label: course.title,
                      caption:
                          '${course.durationLabel == null ? '' : '${course.durationLabel} · '}${course.statusLabel}',
                    ),
                  ),
                  if (!course.completed)
                    QuietButton(
                      label: course.notEnrolled ? 'Enrol' : 'Open',
                      onPressed: () => _openAndReread('/learning/professional-development/${course.code}'),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  void _training(BuildContext context) {
    final next = _c.training.required.where((c) => !c.completed).firstOrNull;
    if (next != null) _openAndReread('/learning/professional-development/${next.code}');
  }

  Future<void> _conduct(BuildContext context) async {
    await _c.conduct.ensure();
    final conduct = _c.conduct.data;
    if (!context.mounted) return;
    if (conduct == null) {
      showMessage(context, _c.conduct.error ?? 'The code of conduct has not loaded yet. Try again in a moment.');
      return;
    }
    // While the application can be sent, "I agree" ticks the one declaration beside Submit, which records it with the
    // submission; otherwise (a listed mentor behind on the current code) it records the agreement now.
    final declare = _c.status.canSubmit;
    final agreed = await showFormSheet(
      context,
      (_) => ConductSheet(
        conduct: conduct,
        accepted: _c.conductAccepted && !declare,
        onAgree: declare
            ? () async {
                _c.setDeclared(true);
                return null;
              }
            : _c.agreeToConduct,
      ),
    );
    if (agreed && !declare && context.mounted) showMessage(context, 'Agreed. Thank you.');
  }

  // --- the app's own blocks: Supporting Documents and My Listing ----------------------

  Widget _documentsGroup(BuildContext context) {
    final docs = _c.documents.data ?? const <MentorDocument>[];
    return MentorSectionGroup(
      key: const ValueKey('card-documents'),
      title: 'Supporting Documents',
      action: docs.length >= MentorLimits.documentsMax
          ? null
          : MentorPill(
              key: const ValueKey('add-documents'),
              label: 'Add',
              icon: Icons.add_rounded,
              semanticLabel: 'Add a Supporting Document',
              onPressed: () => _addDocument(context),
            ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Optional supporting documents, such as a certificate, proof of employment or a reference. ICR staff '
                'may check them.',
                style: MentorPageText.meta,
              ),
              const SizedBox(height: 8),
              if (docs.isEmpty)
                Text('Nothing attached yet.', key: const ValueKey('documents-line'), style: MentorPageText.body)
              else
                for (final d in docs) _documentRow(context, d),
            ],
          ),
        ),
      ],
    );
  }

  Widget _documentRow(BuildContext context, MentorDocument d) => Padding(
    key: ValueKey('doc-${d.id}'),
    padding: const EdgeInsets.only(bottom: 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(child: Text(d.label ?? d.fileName ?? d.kindLabel, style: MentorPageText.bodyStrong)),
            StatusPill(
              d.statusLabel,
              // Not checked yet is a plain state (grey, design 15): no ICR review is promised.
              tone: switch (d.status) {
                'VERIFIED' => PillTone.mint,
                'REJECTED' => PillTone.red,
                _ => PillTone.grey,
              },
            ),
          ],
        ),
        Text(
          '${d.kindLabel}${d.fileSize == null ? '' : ' · ${fileSizeLabel(d.fileSize!)}'} · ${dayLabel(d.createdAt)}',
          style: MentorPageText.meta,
        ),
        if (d.reviewNote != null) Text(d.reviewNote!, style: MentoringText.quote),
        if (d.removable)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: QuietButton(
              label: 'Remove',
              icon: LucideIcons.trash2,
              danger: true,
              onPressed: () async {
                final refusal = await _c.removeDocument(d);
                if (context.mounted) showMessage(context, refusal ?? 'Removed.');
              },
            ),
          ),
      ],
    ),
  );

  Future<void> _addDocument(BuildContext context) => _sheet(
    context,
    (_) => DocumentForm(
      pick: widget.pickDocument,
      onSave: (file, kind, label) => _c.addDocument(file, kind: kind, label: label),
    ),
    done: 'Attached. ICR staff may check it.',
  );

  Widget _listingGroup(BuildContext context) {
    final m = _c.mentor!;
    final ValueChanged<bool>? switched = _c.busy
        ? null
        : (on) async {
            final refusal = await _c.setVisibility(on);
            if (context.mounted) {
              showMessage(
                context,
                refusal ?? (on ? 'You are taking new requests.' : 'Hidden. You are not taking new requests.'),
              );
            }
          };
    return MentorSectionGroup(
      key: const ValueKey('card-listing'),
      title: 'My Listing',
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // The switch row on fixed insets (`SwitchRow`, as the Dashboard's): its words start at the same place
              // whether the sentence under them takes one line or two.
              SwitchRow(
                key: const ValueKey('visibility'),
                title: 'Accepting New Requests',
                // Before the profile is listed, the switch says when it takes effect (design 15).
                sentence: !m.discoverable
                    ? 'Your profile is hidden. Existing mentorships are unaffected.'
                    : m.status.listed
                    ? 'Mentees can find you and ask.'
                    : 'Mentees can find you and ask once your profile is listed.',
                value: m.discoverable,
                onChanged: switched,
              ),
              ActionWrap(
                top: 6,
                children: [
                  QuietButton(
                    label: 'Withdraw My Profile',
                    icon: LucideIcons.userMinus,
                    danger: true,
                    onPressed: () => _withdraw(context),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Future<void> _withdraw(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Withdraw My Mentor Profile?'),
        content: const Text(
          'It leaves the directory and stops taking requests. Your history is kept, and you can start again later. '
          'You cannot withdraw while a mentorship is in progress. Pause your profile instead.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Keep It')),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Withdraw')),
        ],
      ),
    );
    if (ok != true || !context.mounted) return;
    final refusal = await _c.withdraw();
    if (context.mounted) showMessage(context, refusal ?? 'Withdrawn. You can start again any time.');
  }
}

/// The mentoring approach, four lines and then "View More" (the website's `ClampedText`); tapping opens the rest.
class _Clamped extends StatefulWidget {
  const _Clamped(this.text, {super.key});

  final String text;

  @override
  State<_Clamped> createState() => _ClampedState();
}

class _ClampedState extends State<_Clamped> {
  bool _open = false;

  @override
  Widget build(BuildContext context) {
    final style = MentorPageText.body;
    return LayoutBuilder(
      builder: (context, box) {
        final painter = TextPainter(
          text: TextSpan(text: widget.text, style: style),
          maxLines: 4,
          textDirection: TextDirection.ltr,
          textScaler: MediaQuery.textScalerOf(context),
        )..layout(maxWidth: box.maxWidth);
        final overflows = painter.didExceedMaxLines;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: overflows ? () => setState(() => _open = !_open) : null,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                widget.text,
                style: style,
                maxLines: _open ? null : 4,
                overflow: _open ? TextOverflow.visible : TextOverflow.ellipsis,
              ),
              if (overflows)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    _open ? 'View Less' : 'View More',
                    key: const ValueKey('bio-more'),
                    style: MentorPageText.link,
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Pieces
// ---------------------------------------------------------------------------

/// "10 Nov 2026" (the website's `{ day: 'numeric', month: 'short', year: 'numeric' }`).
String _dayYear(DateTime at) {
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  final local = at.toLocal();
  return '${local.day} ${months[local.month - 1]} ${local.year}';
}

/// The application (the website's `MentorApplicationCard`): where it stands as a word with a dot, a bar with
/// "{done} of {total}", the steps, what is still needed (each line opens the sheet that fixes it), the code of conduct
/// agreement beside Submit (what the mentor is signing), and Submit.
class _ApplicationCard extends StatelessWidget {
  const _ApplicationCard({
    required this.controller,
    required this.onFix,
    required this.onReadConduct,
    required this.onAgree,
    required this.onSubmit,
  });

  final BecomeMentorController controller;
  final ValueChanged<Need> onFix;
  final VoidCallback onReadConduct;
  final VoidCallback onAgree;
  final VoidCallback onSubmit;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final steps = c.steps;
    final done = steps.where((s) => s.done).length;
    final needed = c.needed;
    final canSubmit = c.status.canSubmit;
    final listed = c.status.listed;
    final version = c.conduct.data?.version;
    return MentorSectionGroup(
      key: const ValueKey('application'),
      title: 'My Application',
      // The standing is a plain word here too (owner, 7 Dec 2026); with no profile it has not started.
      action: Padding(
        padding: const EdgeInsets.only(right: 4),
        child: MentorStatusLine(
          key: const ValueKey('application-status'),
          status: c.status,
          label: c.hasProfile ? c.status.label : 'Not Started',
        ),
      ),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(999),
                      child: LinearProgressIndicator(
                        key: const ValueKey('steps-bar'),
                        value: done / steps.length,
                        minHeight: 6,
                        semanticsLabel: '$done of ${steps.length} steps completed',
                        backgroundColor: AppColors.surfaceContainer,
                        color: listed ? MentoringColors.green : AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text('$done of ${steps.length}', key: const ValueKey('steps-done'), style: MentoringText.meta),
                ],
              ),
              const SizedBox(height: 14),
              for (final s in steps)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: GateRow(done: s.done, label: s.label),
                ),
              if (needed.isNotEmpty) ...[
                const Divider(height: 22, color: AppColors.cardRule),
                Text(
                  canSubmit ? 'Still Needed to List My Profile' : 'Still Missing from My Card',
                  style: MentoringText.bodyStrong,
                ),
                const SizedBox(height: 4),
                for (final (i, n) in needed.indexed)
                  InkWell(
                    key: ValueKey('need-$i'),
                    onTap: () => onFix(n),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 7),
                      child: Row(
                        children: [
                          const Icon(LucideIcons.circle, size: 16, color: AppColors.outline),
                          const SizedBox(width: 8),
                          Expanded(child: Text(n.message, style: MentoringText.body)),
                          const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.outline),
                        ],
                      ),
                    ),
                  ),
              ],
              const Divider(height: 22, color: AppColors.cardRule),
              if (canSubmit)
                // The one declaration: the details are true, and the code of conduct is accepted. It waits until
                // nothing is needed, and is sent with Submit (the acceptance and the submission are one write).
                CheckboxListTile(
                  key: const ValueKey('conduct-check'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  value: c.declared,
                  onChanged: c.busy || version == null || needed.isNotEmpty ? null : (on) => c.setDeclared(on == true),
                  title: Text(
                    version == null
                        ? 'I confirm these details are true, and I have read and accepted the ICR Mentor Code of Conduct and agree to comply with applicable ICR mentoring policies.'
                        : 'I confirm these details are true, and I have read and accepted the ICR Mentor Code of Conduct (version $version) and agree to comply with applicable ICR mentoring policies.',
                    style: MentoringText.body,
                  ),
                )
              else if (c.conductAccepted)
                Row(
                  children: [
                    Expanded(child: Text('Code of Conduct', style: MentoringText.bodyStrong)),
                    // Green words, not a chip (the website's `acceptedVersion`).
                    Text(
                      'Accepted · ${c.readiness.data?.conductVersion ?? ''}',
                      key: const ValueKey('conduct-accepted'),
                      style: MentoringText.bodyStrong.copyWith(color: MentoringColors.green),
                    ),
                  ],
                )
              else
                // A listed mentor behind on the current code accepts it here, as before.
                CheckboxListTile(
                  key: const ValueKey('conduct-check'),
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  value: false,
                  onChanged: c.busy || version == null ? null : (on) => on == true ? onAgree() : null,
                  title: Text(
                    version == null
                        ? 'I have read and accepted the ICR Mentor Code of Conduct and agree to comply with applicable ICR mentoring policies.'
                        : 'I have read and accepted the ICR Mentor Code of Conduct (version $version) and agree to comply with applicable ICR mentoring policies.',
                    style: MentoringText.body,
                  ),
                ),
              InkWell(
                key: const ValueKey('read-conduct'),
                onTap: onReadConduct,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Text('Read the Code of Conduct', style: MentoringText.buttonQuiet),
                ),
              ),
              if (canSubmit) ...[
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: SolidButton(
                    key: const ValueKey('submit'),
                    label: c.busy
                        ? 'Sending…'
                        : c.status == MentorStatus.rejected
                        ? 'Submit Again'
                        : 'List My Profile',
                    icon: LucideIcons.send,
                    onPressed: c.busy || !c.ready ? null : onSubmit,
                  ),
                ),
                // The website's one caption under the button (`icrLooksAgain`); the checklist and the disabled button
                // say the rest (owner question Q2).
                if (c.ready && c.status == MentorStatus.rejected)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      'ICR turned this profile down, so the team will look at it again before it is listed.',
                      key: const ValueKey('submit-hint'),
                      textAlign: TextAlign.center,
                      style: MentoringText.meta,
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
