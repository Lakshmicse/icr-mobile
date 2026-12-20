import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/widgets/title_bar.dart';
import 'api_mentor_profile_repository.dart';
import 'demo_mentor_profile_repository.dart';
import 'mentor_profile_actions.dart';
import 'mentor_profile_controller.dart';
import 'mentor_profile_models.dart';
import 'mentor_profile_repository.dart';
import 'offering_sheet.dart';
import 'request_sheets.dart';
import 'widgets/credentials_section.dart';
import 'widgets/offerings_tab.dart';
import 'widgets/overview_sections.dart';
import 'widgets/profile_foot.dart';
import 'widgets/profile_bottom_bar.dart';
import 'widgets/profile_hero.dart';
import 'widgets/profile_tabs.dart';
import '../../core/util/screen_trail.dart';

/// The Mentor Profile for one mentor, with its own controller: the API, or
/// the design's sample content under `--dart-define=FEED_SOURCE=demo`.
/// [mentorId] is the mentor profile's id (`MentorProfile.id`, what the
/// directory lists and a member's `mentorProfileId` carries).
///
/// The shell pushes it:
/// `Navigator.push(context, MaterialPageRoute(builder: (c) => mentorProfileRoute(c, id)))`.
///
/// [openRequest] is a link's `?request=1` (the directory's and the landing's cards): the mentoring request opens on
/// arrival when the viewer may ask, as on the website.
Widget mentorProfileRoute(BuildContext context, String mentorId, {bool openRequest = false}) {
  final MentorProfileRepository repository = AppConfig.demo
      ? DemoMentorProfileRepository()
      : ApiMentorProfileRepository(api: context.read<ApiClient>());
  return ChangeNotifierProvider<MentorProfileController>(
    create: (_) => MentorProfileController(repository: repository, mentorId: mentorId),
    child: Builder(
      builder: (inner) => MentorProfileScreen(
        mentorId: mentorId,
        openRequest: openRequest,
        onBack: () => Navigator.of(inner).maybePop(),
      ),
    ),
  );
}

/// The Mentor Profile: hero, tabs (Overview, Offerings, Recommendations),
/// Similar Mentors and the report link at the foot, and the pinned bar. Reads
/// its [MentorProfileController] from `Provider`.
class MentorProfileScreen extends StatefulWidget {
  const MentorProfileScreen({super.key, required this.mentorId, required this.onBack, this.openRequest = false});

  final String mentorId;

  /// The arrow at the top left.
  final VoidCallback onBack;

  /// Opens the mentoring request once the profile has loaded, when the viewer may ask (`?request=1`).
  final bool openRequest;

  @override
  State<MentorProfileScreen> createState() => _MentorProfileScreenState();
}

class _MentorProfileScreenState extends State<MentorProfileScreen> {
  /// The arrival's request has been considered; it is never offered twice.
  bool _arrivalChecked = false;

  /// Waits for the profile, for the arrival's request: a load in flight, or the Try Again (or pull to refresh) after a
  /// failed one.
  VoidCallback? _waiting;
  MentorProfileController? _waitingOn;

  @override
  void initState() {
    super.initState();
    final controller = context.read<MentorProfileController>();
    if (!controller.started) {
      // After this frame: load() notifies, which cannot happen while building.
      Future.microtask(() async {
        await controller.load();
        _openRequestOnArrival();
      });
    } else {
      // A host handed in a controller already loading or loaded: look once the frame is drawn, or once it loads.
      WidgetsBinding.instance.addPostFrameCallback((_) => _openRequestOnArrival());
    }
  }

  /// `?request=1`: the request sheet, once, when the profile has loaded and the viewer may ask. Nothing otherwise, as
  /// on the website, whose check runs again whenever the profile is read: a first load that fails (offline, a 5xx)
  /// keeps the link's ask until Try Again or a pull to refresh brings the profile.
  void _openRequestOnArrival() {
    if (!mounted || !widget.openRequest || _arrivalChecked) return;
    final controller = context.read<MentorProfileController>();
    if (controller.profile == null) {
      if (_waiting == null) {
        // Not loaded yet, or the load failed: look again once the profile is there.
        void wait() {
          if (controller.profile == null || controller.loading) return;
          _stopWaiting();
          _openRequestOnArrival();
        }

        _waiting = wait;
        _waitingOn = controller..addListener(wait);
      }
      return;
    }
    _arrivalChecked = true;
    if (controller.opensRequestOnArrival) showMentoringRequestSheet(context, controller);
  }

  void _stopWaiting() {
    final waiting = _waiting;
    if (waiting != null) _waitingOn?.removeListener(waiting);
    _waiting = null;
    _waitingOn = null;
  }

  @override
  void dispose() {
    _stopWaiting();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SitePlace(path: '/mentorship/mentors/${widget.mentorId}', child: _buildPage(context));

  Widget _buildPage(BuildContext context) {
    final c = context.watch<MentorProfileController>();
    final profile = c.profile;
    final actions = profile == null ? null : heroActionsFor(context, c);
    final bar = actions != null && actions.barLabel != null;
    // With the bar, the page ends at its top; without, it keeps the room it always left at the foot.
    final bottom = bar ? 0.0 : ProfileBottomBar.height + MediaQuery.paddingOf(context).bottom;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.white),
      child: Scaffold(
        backgroundColor: Colors.white,
        // The pinned bar is the Scaffold's own foot, so a note (a floating snackbar) is drawn 10 dp above it and both
        // read (design 16). Laid over the page, the bar was hidden under every note.
        bottomNavigationBar: bar ? ProfileBottomBar(actions: actions) : null,
        body: SafeArea(
          bottom: false,
          child: Stack(
            children: [
              Positioned.fill(
                top: TitleBar.reserved(context),
                child: RefreshIndicator(
                  color: AppColors.primary,
                  onRefresh: c.load,
                  child: profile == null || actions == null
                      ? _Placeholder(controller: c)
                      : _Page(controller: c, profile: profile, actions: actions, bottomInset: bottom),
                ),
              ),
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: TitleBar(
                  title: 'Mentor Profile',
                  onBack: widget.onBack,
                  unread: c.unread,
                  onBell: () => c.navigation.notifications(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  const _Page({required this.controller, required this.profile, required this.actions, required this.bottomInset});

  final MentorProfileController controller;
  final MentorProfile profile;
  final HeroActions actions;

  /// Room left at the foot, under the last section's own 15.6 dp.
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final p = profile;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.only(bottom: 15.6 + bottomInset),
      children: [
        ProfileHero(
          profile: p,
          actions: actions,
          saved: c.saved,
          onShare: () => shareMentor(context, c),
          onCopyLink: () => copyMentorLink(context, c),
          onSave: () => toggleMentorSave(context, c),
        ),
        const SizedBox(height: 18.2),
        ProfileTabs(selected: c.tab, onSelect: c.selectTab),
        ...switch (c.tab) {
          ProfileTab.overview => [
            StatsCard(profile: p),
            AboutSection(firstName: p.firstName, bioHtml: p.bioHtml, expanded: c.bioExpanded, onExpand: c.expandBio),
            const SectionRule(inset: true),
            CareerSection(roles: p.experience, yearsLabel: p.yearsLabel),
            if (p.experience.isNotEmpty) const SectionRule(),
            EducationSection(education: p.education),
            if (p.education.isNotEmpty) const SectionRule(),
            // After Education and before the skills, as the website places it.
            CredentialsSection(profile: p),
            if (p.hasCredentials) const SectionRule(),
            SkillsSection(profile: p),
            RecommendationsSection(
              profile: p,
              reviews: c.reviews,
              onViewAll: () => c.selectTab(ProfileTab.recommendations),
            ),
          ],
          ProfileTab.offerings => [
            OfferingsTab(
              filters: c.filters,
              filter: c.filter,
              onFilter: c.selectFilter,
              rows: c.rows,
              onOpen: (o) => showOfferingSheet(context, o),
              onAction: (o) => runOfferingAction(context, c, o),
            ),
          ],
          ProfileTab.recommendations => [
            RecommendationsSection(
              profile: p,
              reviews: c.reviews,
              limit: c.reviews.length,
              onViewAll: () => c.selectTab(ProfileTab.recommendations),
            ),
            const SizedBox(height: 24),
          ],
        },
        // The website's side column, which a phone draws after the main one: under every tab here.
        if (c.similar.isNotEmpty) ...[
          const SectionRule(),
          SimilarMentorsSection(
            mentors: c.similar,
            onView: (m) => c.navigation.mentor(context, m.id),
            onExploreAll: () => c.navigation.directory(context),
          ),
        ],
        ReportProblemLink(onTap: () => c.navigation.reportProblem(context, p)),
      ],
    );
  }
}

class _Placeholder extends StatelessWidget {
  const _Placeholder({required this.controller});

  final MentorProfileController controller;

  @override
  Widget build(BuildContext context) {
    final error = controller.error;
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      children: [
        SizedBox(
          height: 420,
          child: error == null
              ? const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4)))
              : Padding(
                  padding: const EdgeInsets.fromLTRB(32, 48, 32, 48),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(LucideIcons.userRound, size: 36, color: AppColors.outline),
                      const SizedBox(height: 12),
                      Text(
                        'Unable to Load This Mentor',
                        textAlign: TextAlign.center,
                        style: AppText.postTitle.copyWith(fontSize: 16, height: 1.3),
                      ),
                      const SizedBox(height: 6),
                      Text(error, textAlign: TextAlign.center, style: AppText.small),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: controller.load,
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.primary,
                          side: const BorderSide(color: AppColors.outlineVariant),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                        ),
                        child: Text('Try Again', style: AppText.link),
                      ),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}
