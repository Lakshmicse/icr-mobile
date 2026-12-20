import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../../core/store_rules.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/util/links.dart';
import '../account_labels.dart';
import '../account_models.dart';
import '../account_repository.dart';
import '../account_rules.dart';
import '../api_account_repository.dart';
import '../demo_account_repository.dart';
import '../members/member_preview.dart';
import '../phone/phone_sheets.dart';
import '../settings/contact_sheet.dart';
import '../settings/settings_screen.dart';
import '../widgets/account_kit.dart';
import '../widgets/account_session.dart';
import '../widgets/photo_picker.dart';
import 'career_gap_row.dart';
import 'diversity_section.dart';
import 'intro_line.dart';
import 'next_role_ring.dart';
import 'preferences/job_preferences_section.dart';
import 'preferences/job_preferences_sheet.dart';
import 'profile_controller.dart';
import 'profile_kit.dart';
import 'resumes/resume_files.dart';
import 'resumes/resume_library_section.dart';
import 'sheets/basic_sheets.dart';
import 'sheets/career_sheets.dart';
import 'sheets/contact_info_sheet.dart';
import 'sheets/credential_sheet.dart';
import 'side_cards.dart';

/// Hands a profile link to the phone's share sheet.
typedef ShareText = Future<void> Function(String text, String subject);

Future<void> shareWithPhone(String text, String subject) =>
    SharePlus.instance.share(ShareParams(text: text, subject: subject)).then((_) {});

/// The person's own profile, laid out like LinkedIn's and in the order the website stacks it on a phone: one
/// page of read-only cards (the header with its cover and photo, the completion card, My Résumé, Analytics and
/// Performance, About, Experience, Education, Credentials, Skills, Job Preferences, Diversity and Inclusion,
/// Public Profile & URL, Recommended Mentors, Languages, AI Résumé Insights), each edited in a sheet from its
/// pencil or its plus. Nothing on the page itself is a form. The cards only a person has (the résumés, the
/// figures, the preferences, the declaration, the mentors, the insights: `actsAsAPerson`) are read once the
/// profile says who it is, so a staff account reads none of them.
///
/// Everything here belongs to the PERSON and follows them between companies.
/// Their company's identity and listing live on the company pages.
///
/// What the lead wires:
///
/// * [onOpenPublicProfile]: "View public profile", the member page (`MemberProfileScreen`), handed what this page
///   holds of the person (`MemberPreview.mine`) so it opens on them while it is read;
/// * [onOpenSettings]: the gear (this feature's `SettingsScreen` when left out), where Sign-In and Security lives —
///   the profile has no row of its own for it (owner, 12 Nov 2026);
/// * [onOpenCertificate]: a credential ICR issued opens its certificate (the
///   Learning Center's, or the mentoring one); the website page when left out;
/// * [onProfileChanged]: call `ProfileDrawerController.refresh()` here, so the menu shows the new
///   name, photo, headline and cover;
/// * [onOpenSitePage]: a mentor's page, all mentors and Career Pro's plans (`openSitePage` when left out, which
///   already reaches the app's own screens).
class MyProfileScreen extends StatefulWidget {
  const MyProfileScreen({
    super.key,
    this.repository,
    this.onBack,
    this.onOpenPublicProfile,
    this.onOpenSettings,
    this.onOpenCertificate,
    this.onProfileChanged,
    this.initialSection,
    this.pickPhoto = pickImageFromDevice,
    this.pickEvidence = pickEvidenceFromDevice,
    this.share = shareWithPhone,
    this.now,
    this.pickResume = pickResumeFromDevice,
    this.openResume,
    this.raiseTicket = raiseSupportTicket,
    this.onOpenSitePage,
  });

  /// Instead of the API (tests, and the sample member in demo mode).
  final AccountRepository? repository;

  /// The bar's Back; pops the route when left out.
  final VoidCallback? onBack;

  /// "View public profile": the member page for this person ([MemberPreview.id]), which draws the preview until it
  /// is read.
  final void Function(MemberPreview me)? onOpenPublicProfile;

  /// The gear in the bar: Settings (`SettingsScreen` when left out).
  final VoidCallback? onOpenSettings;

  /// A credential ICR issued: its certificate page path (`/learning/certificates/…`).
  final void Function(Credential credential)? onOpenCertificate;

  /// The name, photo, headline or cover changed: the profile menu (which keeps its own copy) reads them again.
  final VoidCallback? onProfileChanged;

  /// A section to bring into view and open on arrival (`?tab=experience`).
  final ProfileSection? initialSection;

  final PhotoPicker pickPhoto;
  final PhotoPicker pickEvidence;
  final ShareText share;

  /// The clock the durations and career gaps read.
  final DateTime? now;

  /// My Résumé's Add and Replace: a PDF, Word document or picture from the phone.
  final ResumePicker pickResume;

  /// My Résumé's View (`openMyResume`, the app's own viewer, when left out).
  final ResumeOpener? openResume;

  /// Diversity's "Contact ICR Support" once the gender is locked (the support desk's new-ticket sheet).
  final RaiseTicket raiseTicket;

  /// A page of the website the cards link to (a mentor, all mentors, the Career Pro plans).
  final void Function(String path)? onOpenSitePage;

  @override
  State<MyProfileScreen> createState() => _MyProfileScreenState();
}

/// The sections `?tab=` can name ([profileSectionForTab]).
enum ProfileSection { about, experience, education, credentials, skills, languages, resumes, nextRole, diversity }

/// The section `/profile?tab=` names, as the website's `anchorForTab` reads it: its own names, and the older ones
/// links still carry (`history`, `credentials`, `preferences`). Null for the top of the page (`profile`, `contact`,
/// nothing, or a name it does not know).
ProfileSection? profileSectionForTab(String? tab) => switch (tab) {
  'about' => ProfileSection.about,
  'experience' || 'history' => ProfileSection.experience,
  'education' => ProfileSection.education,
  'licenses' || 'credentials' => ProfileSection.credentials,
  'skills' => ProfileSection.skills,
  'languages' => ProfileSection.languages,
  'next-role' || 'preferences' => ProfileSection.nextRole,
  'resumes' => ProfileSection.resumes,
  'diversity' => ProfileSection.diversity,
  _ => null,
};

class _MyProfileScreenState extends State<MyProfileScreen> {
  late final MyProfileController _c;
  late final AccountRepository _repository;
  final _keys = {for (final s in ProfileSection.values) s: GlobalKey()};
  final _scroll = ScrollController();

  /// The person's own cards, read once the profile says it is a person's (`actsAsAPerson`).
  Future<void>? _cards;

  /// The section `?tab=` named, until it has been brought into view once. It waits through a first read that
  /// fails: Try Again brings the profile, and the page still arrives on it.
  ProfileSection? _pending;

  /// While [_arrived] is on its way to [_pending].
  bool _arriving = false;

  /// The first [MyProfileController.load] has finished, well or not: the page goes to [_pending] only once every
  /// section above it has had its read, so it does not move away again.
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _repository =
        widget.repository ??
        (AppConfig.demo ? DemoAccountRepository() : ApiAccountRepository(api: context.read<ApiClient>()));
    final auth = maybeAuth(context);
    _c = MyProfileController(
      _repository,
      onIdentityChanged: () async {
        await auth?.refreshUser();
        widget.onProfileChanged?.call();
      },
      clock: widget.now == null ? null : () => widget.now!,
      // Edit Intro's Organisation and Education are kept on the phone (the API has no field for them).
      introStore: widget.repository == null && !AppConfig.demo ? SecureIntroChoiceStore() : null,
    );
    _pending = widget.initialSection;
    _c.load().then((_) {
      _loaded = true;
      return _arrived();
    });
  }

  /// Once the profile is read (on arrival, or by Try Again after a first read that failed): a person's own cards,
  /// then the section `?tab=` named, once.
  Future<void> _arrived() async {
    if (!mounted) return;
    final me = _c.profile.value;
    if (me == null) return;
    if (actsAsAPerson(me.role)) _personCards();
    final section = _pending;
    if (section == null || _arriving) return;
    _arriving = true;
    try {
      // My Résumé has rows to show only once its list is read.
      if (section == ProfileSection.resumes) await _cards;
      if (!mounted) return;
      await WidgetsBinding.instance.endOfFrame;
      if (mounted) await _reveal(section);
      _pending = null;
    } finally {
      _arriving = false;
    }
  }

  Future<void> _personCards() => _cards ??= _c.loadPersonCards();

  /// Brings [section] into view. The list builds only what is near the screen, so a card far down (Job
  /// Preferences, Diversity, Languages) does not exist yet: step down a screen at a time until it does.
  Future<void> _reveal(ProfileSection section) async {
    for (var i = 0; i < 30 && mounted; i++) {
      final ctx = _keys[section]!.currentContext;
      if (ctx != null && ctx.mounted) {
        await Scrollable.ensureVisible(ctx, duration: const Duration(milliseconds: 250));
        return;
      }
      if (!_scroll.hasClients) return;
      final p = _scroll.position;
      if (p.pixels >= p.maxScrollExtent) return;
      _scroll.jumpTo((p.pixels + p.viewportDimension).clamp(p.minScrollExtent, p.maxScrollExtent));
      await WidgetsBinding.instance.endOfFrame;
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _c.dispose();
    super.dispose();
  }

  void _say(String message) => showMessage(context, message);

  // --- opening the sheets --------------------------------------------------------------------------------------

  Future<void> _afterSave(Future<bool> sheet, String saved) async {
    if (await sheet && mounted) _say(saved);
  }

  bool _needs(Section<Object?> section, String what) {
    if (section.ready) return true;
    _say('Your $what is still loading. Try again in a moment.');
    return false;
  }

  void _editIntro() {
    if (_c.profile.ready) _afterSave(showIntroSheet(context, _c), 'Intro saved.');
  }

  void _editAbout() {
    if (_c.profile.ready) _afterSave(showAboutSheet(context, _c), 'About saved.');
  }

  void _editSkills() {
    if (_c.profile.ready) _afterSave(showSkillsSheet(context, _c), 'Skills saved.');
  }

  void _editLanguages() {
    if (_c.profile.ready) _afterSave(showLanguagesSheet(context, _c), 'Languages saved.');
  }

  void _editPreferences() {
    if (_c.profile.ready) _afterSave(showJobPreferencesSheet(context, _c), 'Job preferences saved.');
  }

  void _editDiversity() {
    if (_c.profile.ready) {
      _afterSave(showDiversitySheet(context, _c, raiseTicket: widget.raiseTicket), 'Declaration saved.');
    }
  }

  void _openSite(String path) {
    final open = widget.onOpenSitePage;
    if (open != null) {
      open(path);
    } else {
      openSitePage(context, path);
    }
  }

  Future<void> _openResume(BuildContext context, String url, String title) {
    final open = widget.openResume;
    return open != null ? open(context, url, title) : openMyResume(context, _repository, url, title: title);
  }

  void _editRole([Experience? role]) {
    if (_needs(_c.experience, 'experience')) {
      _afterSave(showExperienceSheet(context, _c, role: role), 'Experience saved.');
    }
  }

  void _editDegree([Education? degree]) {
    if (_needs(_c.education, 'education')) {
      _afterSave(showEducationSheet(context, _c, degree: degree), 'Education saved.');
    }
  }

  void _editBreak({CareerBreak? pause, CareerGap? gap}) {
    if (_needs(_c.breaks, 'career breaks')) {
      _afterSave(showCareerBreakSheet(context, _c, pause: pause, prefill: gap), 'Career break saved.');
    }
  }

  void _editCredential([Credential? credential]) {
    _afterSave(
      showCredentialSheet(context, _c, credential: credential, pickEvidence: widget.pickEvidence),
      'Credential saved.',
    );
  }

  void _openCredential(Credential c) {
    final open = widget.onOpenCertificate;
    if (open != null) {
      open(c);
    } else if (c.href != null) {
      openSitePage(context, c.href!);
    }
  }

  Future<void> _editPhone() async {
    final me = _c.profile.value;
    if (me == null) return;
    final changed = await showPhoneSheet(context, repository: _repository, phone: me.phone, verified: me.phoneVerified);
    if (changed) await _c.refresh();
  }

  void _editContact() {
    if (_needs(_c.links, 'links')) _afterSave(showContactSheet(context, _c), 'Contact information saved.');
  }

  /// "Contact Information" in the header: the read-only sheet, then whatever was chosen in it.
  Future<void> _contactInfo() async {
    final me = _c.profile.value;
    if (me == null) return;
    final choice = await showContactInfoSheet(context, _c);
    if (choice == null || !mounted) return;
    switch (choice) {
      case ContactInfoChoice.edit:
        _editContact();
      case ContactInfoChoice.phone:
        await _editPhone();
      case ContactInfoChoice.publicProfile:
        _openPublic(me);
    }
  }

  // --- the completeness checklist ------------------------------------------------------------------------------

  /// Which sheet finishes a missing item (`resolvePersonalTask`).
  void _finish(String label) {
    final l = label.toLowerCase();
    if (l.contains('work history')) return _editRole();
    if (l.contains('education')) return _editDegree();
    if (l.contains('phone')) {
      _editPhone();
      return;
    }
    if (l.contains('photo')) {
      showPhotoSheet(context, _c, pick: widget.pickPhoto);
      return;
    }
    if (l.contains('summary')) return _editAbout();
    if (l.contains('skills')) return _editSkills();
    _editIntro();
  }

  // --- the page ------------------------------------------------------------------------------------------------

  Future<void> _share() async {
    final me = _c.profile.value;
    if (me == null) return;
    final url = AppConfig.sitePage(me.publicPath).toString();
    await widget.share('${me.fullName} on ICR\n$url', '${me.fullName} on ICR');
  }

  Future<void> _addSection() async {
    final me = _c.profile.value;
    if (me == null) return;
    final choice = await showAccountPicker<String>(
      context,
      title: 'Add Profile Section',
      items: [
        if (me.hasResume) 'about',
        'experience',
        'education',
        'break',
        'credential',
        if (me.hasResume) 'skills',
        'languages',
      ],
      labelOf: (k) => switch (k) {
        'about' => 'About',
        'experience' => 'Experience',
        'education' => 'Education',
        'break' => 'Career Break',
        'credential' => 'Credential',
        'skills' => 'Skills',
        _ => 'Languages',
      },
    );
    if (choice == null || !mounted) return;
    switch (choice) {
      case 'about':
        _editAbout();
      case 'experience':
        _editRole();
      case 'education':
        _editDegree();
      case 'break':
        _editBreak();
      case 'credential':
        _editCredential();
      case 'skills':
        _editSkills();
      default:
        _editLanguages();
    }
  }

  /// What the gear does when the lead wires nothing: this feature's own screen.
  void _openSettings() => Navigator.of(
    context,
  ).push(MaterialPageRoute<void>(builder: (_) => SettingsScreen(repository: widget.repository)));

  /// The three View Public Profile buttons (the header's pill, Contact Information's address, the card's View): the
  /// page opens on what this page is drawing of the person (B4).
  void _openPublic(MyProfile me) {
    final open = widget.onOpenPublicProfile;
    if (open != null) {
      // The intro line is worked out from the roles and schools already read, so the page does not move when the
      // full profile replaces the preview (P08-R4); both are null until read, which leaves the line unknown.
      open(
        MemberPreview.mine(
          me,
          roles: _c.experience.value,
          education: _c.education.value == null ? null : _c.educationOrdered,
        ),
      );
    } else {
      openSitePage(context, me.publicPath);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.slate50,
      appBar: AccountBar(
        title: 'Profile',
        onBack: widget.onBack,
        actions: [
          IconButton(
            key: const Key('profile.share'),
            tooltip: 'Share Profile',
            onPressed: _share,
            icon: const Icon(Symbols.ios_share, size: 22, color: AppColors.onSurfaceVariant),
          ),
          IconButton(
            key: const Key('profile.settings'),
            tooltip: 'Settings',
            onPressed: widget.onOpenSettings ?? _openSettings,
            icon: const Icon(Symbols.settings, size: 23, color: AppColors.onSurfaceVariant),
          ),
        ],
      ),
      body: ListenableBuilder(
        listenable: _c,
        builder: (context, _) {
          final me = _c.profile.value;
          if (me == null) {
            if (_c.profile.loading) return const AccountLoading();
            return AccountError(
              message: _c.profile.error ?? 'Try again in a moment.',
              onRetry: () => _c.retry(_c.profile),
            );
          }
          final person = actsAsAPerson(me.role);
          // The profile came in by Try Again: its cards are read now.
          if (person && _cards == null) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _personCards();
            });
          }
          // ...and the page still goes to the section `?tab=` named.
          if (_loaded && _pending != null && !_arriving) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _arrived();
            });
          }
          return RefreshIndicator(
            onRefresh: () => Future.wait([_c.refresh(), if (person) _c.refreshPersonCards()]),
            child: ListView(
              controller: _scroll,
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.only(bottom: 28),
              // The website's order on a phone: its side column (the public card, mentors, languages and
              // insights) stacks under the main one; the completion card stays under the header.
              children: [
                _header(me, person),
                if (me.completeness.score < 100) _completion(me),
                if (person) _resumes(),
                if (person) AnalyticsCard(stats: _c.stats),
                if (me.hasResume) _about(me),
                _experience(),
                _education(),
                _credentials(),
                if (me.hasResume) _skills(me),
                if (person) _nextRole(me),
                if (person) _diversity(me),
                _publicCard(me),
                if (person) RecommendedMentorsCard(mentors: _c.mentors, onOpen: _openSite),
                _languages(me),
                if (person)
                  ResumeInsightsCard(
                    allowed: _c.insightsAllowed,
                    insights: _c.insights,
                    sellsDigitalGoods: StoreRules.sellsDigitalGoods,
                    onOpenPlans: () => _openSite('/career/plans'),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  // --- sections ------------------------------------------------------------------------------------------------

  Widget _header(MyProfile me, bool person) {
    final place = me.hasResume ? me.location?.trim() ?? '' : '';
    final years = me.yearsExperience;
    final nextRole = person ? nextRoleChip(me.preferences, onTap: _editPreferences) : null;
    return ProfileHeader(
      name: me.fullName,
      initials: me.initials,
      avatarUrl: me.avatarUrl,
      coverImage: me.coverImage,
      verified: emailConfirmed(context),
      roleLabel: roleLabel(me.role),
      headline: me.headline,
      affiliation: _c.introAffiliation,
      place: place.isEmpty ? null : place,
      facts: [if (years != null) '$years ${years == 1 ? 'year' : 'years'} in the profession'],
      chips: [?nextRole],
      // The website's NEXT ROLE band round the photo, only while everyone may see that they are looking.
      avatarBadge: person && me.preferences.ringShown ? const NextRoleRing(size: 84) : null,
      onEditCover: () => showCoverSheet(context, _c, pick: widget.pickPhoto),
      onEditPhoto: () => showPhotoSheet(context, _c, pick: widget.pickPhoto),
      onEditIntro: _editIntro,
      onContactInfo: _contactInfo,
      actions: [
        if (person) openToAction(onPressed: _editPreferences),
        PillAction(
          key: const Key('profile.addSection'),
          label: 'Add Section',
          icon: Icons.add_rounded,
          onPressed: _addSection,
        ),
        PillAction(
          key: const Key('profile.viewPublic'),
          label: 'View Public Profile',
          icon: Symbols.visibility,
          onPressed: () => _openPublic(me),
        ),
      ],
    );
  }

  Widget _resumes() => KeyedSubtree(
    key: _keys[ProfileSection.resumes],
    child: ResumeLibrarySection(controller: _c, pickResume: widget.pickResume, openResume: _openResume),
  );

  Widget _nextRole(MyProfile me) => KeyedSubtree(
    key: _keys[ProfileSection.nextRole],
    child: JobPreferencesSection(preferences: me.preferences, masters: _c.masters.value, onEdit: _editPreferences),
  );

  Widget _diversity(MyProfile me) => KeyedSubtree(
    key: _keys[ProfileSection.diversity],
    child: DiversitySection(declaration: me.declaration, onEdit: _editDiversity),
  );

  Widget _completion(MyProfile me) {
    final c = me.completeness;
    return AccountCard(
      key: const Key('profile.completion'),
      title: 'Profile Strength ${c.score}%',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: c.score / 100,
              minHeight: 8,
              backgroundColor: AppColors.slate100,
              color: c.score >= 80 ? AppColors.success : AppColors.primary,
            ),
          ),
          if (c.missing.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Finish Your Profile', style: AccountText.meta.copyWith(fontWeight: FontWeight.w600)),
            for (final item in c.missing)
              InkWell(
                key: Key('missing.$item'),
                onTap: () => _finish(item),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      const Icon(Icons.radio_button_unchecked_rounded, size: 18, color: AppColors.slate400),
                      const SizedBox(width: 8),
                      Expanded(child: Text(completionTaskLabel(item), style: AccountText.body)),
                      const Icon(Icons.chevron_right_rounded, color: AppColors.slate400),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  Widget _about(MyProfile me) {
    final summary = me.summary;
    return KeyedSubtree(
      key: _keys[ProfileSection.about],
      child: SectionCard(
        title: 'About',
        onEdit: summary == null ? null : _editAbout,
        editLabel: 'Edit About',
        child: summary == null
            ? AccountEmpty(
                text:
                    'You can write about your years of professional experience, industry or skills, achievements etc.',
                action: 'Add a Summary',
                onAction: _editAbout,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [ClampedText(summary), const PublicNote('Shown on your public profile.')],
              ),
      ),
    );
  }

  Widget _experience() {
    final s = _c.experience;
    final entries = _c.timeline;
    final full = (s.value?.length ?? 0) >= maxExperienceRows;
    final breaksFull = (_c.breaks.value?.length ?? 0) >= maxCareerBreakRows;
    return KeyedSubtree(
      key: _keys[ProfileSection.experience],
      child: SectionCard(
        title: 'Experience',
        loading: s.loading && !s.ready,
        onAdd: s.error != null || full ? null : _editRole,
        addLabel: 'Add Experience',
        extraAction: s.error != null || breaksFull
            ? null
            : CardIconButton(icon: Symbols.more_time, tooltip: 'Add a Career Break', onPressed: _editBreak),
        child: s.error != null && !s.ready
            ? SectionLoadError(what: 'experience', message: s.error!, onRetry: () => _c.retry(s))
            : entries.isEmpty
            ? AccountEmpty(
                text: 'Add your work experience including career break if applicable.',
                action: 'Add Experience',
                onAction: _editRole,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, e) in entries.indexed)
                    if (e.gap != null)
                      CareerGapRow(
                        gap: e.gap!,
                        onBreak: () => _editBreak(gap: e.gap),
                        onRole: _editRole,
                        // The website's shortcut from a gap running up to today to the job preferences.
                        onNextRole: actsAsAPerson(_c.profile.value?.role) ? _editPreferences : null,
                      )
                    else if (e.pause != null)
                      ItemRow(
                        key: Key('break.${e.pause!.id}'),
                        divider: i > 0 && entries[i - 1].gap == null,
                        editLabel: 'Edit Career Break',
                        onEdit: () => _editBreak(pause: e.pause),
                        child: CareerBreakTile(pause: e.pause!, now: widget.now),
                      )
                    else
                      ItemRow(
                        key: Key('role.${e.role!.id}'),
                        divider: i > 0 && entries[i - 1].gap == null,
                        editLabel: 'Edit ${e.role!.title} at ${e.role!.organisation}',
                        onEdit: () => _editRole(e.role),
                        child: ExperienceTile(role: e.role!, now: widget.now),
                      ),
                  if (full) Text('You have added the maximum number of roles.', style: AccountText.meta),
                ],
              ),
      ),
    );
  }

  Widget _education() {
    final s = _c.education;
    final rows = _c.educationOrdered;
    return KeyedSubtree(
      key: _keys[ProfileSection.education],
      child: SectionCard(
        title: 'Education',
        loading: s.loading && !s.ready,
        onAdd: s.error != null || rows.length >= maxEducationRows ? null : _editDegree,
        addLabel: 'Add Education',
        child: s.error != null && !s.ready
            ? SectionLoadError(what: 'education', message: s.error!, onRetry: () => _c.retry(s))
            : rows.isEmpty
            ? AccountEmpty(
                text: 'Your Education, field of study and year of passing.',
                action: 'Add Education',
                onAction: _editDegree,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, e) in rows.indexed)
                    ItemRow(
                      key: Key('degree.${e.id}'),
                      divider: i > 0,
                      editLabel: 'Edit ${e.institution}',
                      onEdit: () => _editDegree(e),
                      child: EducationTile(education: e),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _credentials() {
    final s = _c.credentials;
    final rows = s.value ?? const <Credential>[];
    return KeyedSubtree(
      key: _keys[ProfileSection.credentials],
      child: SectionCard(
        title: 'Licenses and Certifications',
        loading: s.loading && !s.ready,
        onAdd: s.error != null && !s.ready ? null : _editCredential,
        addLabel: 'Add Credential',
        child: s.error != null && !s.ready
            ? SectionLoadError(what: 'credentials', message: s.error!, onRetry: () => _c.retry(s))
            : rows.isEmpty
            ? AccountEmpty(
                text: 'Add your professional certifications and licenses.',
                action: 'Add Credential',
                onAction: _editCredential,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, c) in rows.indexed)
                    ItemRow(
                      key: Key('credential.${c.id}'),
                      divider: i > 0,
                      editLabel: 'Edit ${c.name}',
                      onEdit: c.editable ? () => _editCredential(c) : null,
                      onTap: c.editable || (c.href == null && widget.onOpenCertificate == null)
                          ? null
                          : () => _openCredential(c),
                      child: CredentialTile(credential: c),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _skills(MyProfile me) {
    return KeyedSubtree(
      key: _keys[ProfileSection.skills],
      child: SectionCard(
        title: 'Skills',
        onEdit: me.skills.isEmpty ? null : _editSkills,
        editLabel: 'Edit Skills',
        child: me.skills.isEmpty
            ? AccountEmpty(
                text: 'Add the skills you want to be found for.',
                action: 'Add Skills',
                onAction: _editSkills,
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [ChipWrap(me.skills), const PublicNote('Shown on your public profile.')],
              ),
      ),
    );
  }

  Widget _languages(MyProfile me) {
    return KeyedSubtree(
      key: _keys[ProfileSection.languages],
      child: SectionCard(
        title: 'Languages',
        onEdit: me.languages.isEmpty ? null : _editLanguages,
        editLabel: 'Edit Languages',
        child: me.languages.isEmpty
            ? AccountEmpty(text: 'Add the languages you speak.', action: 'Add Languages', onAction: _editLanguages)
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [ChipWrap(me.languages), const PublicNote('Shown on your public profile.')],
              ),
      ),
    );
  }

  Widget _publicCard(MyProfile me) {
    final link = AppConfig.sitePage(me.publicPath).toString();
    return AccountCard(
      key: const Key('profile.publicCard'),
      title: 'Public Profile & URL',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            link.replaceFirst(RegExp(r'^https?://'), ''),
            style: AccountText.body.copyWith(color: AppColors.primary),
          ),
          const SizedBox(height: 4),
          Text('This is the address people can open without signing in.', style: AccountText.meta),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: AccountButton(
                  key: const Key('profile.copyLink'),
                  label: 'Copy Link',
                  icon: Icons.copy_rounded,
                  outlined: true,
                  onPressed: () => copyWithNotice(context, link, 'Link copied.'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: AccountButton(
                  key: const Key('profile.openPublic'),
                  label: 'View',
                  icon: Symbols.visibility,
                  onPressed: () => _openPublic(me),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
