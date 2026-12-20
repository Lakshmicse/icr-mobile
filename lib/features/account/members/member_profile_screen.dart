import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/config.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/util/links.dart';
import '../../../core/util/time_ago.dart';
import '../../../core/widgets/picture_viewer.dart';
import '../account_labels.dart';
import '../account_models.dart';
import '../account_repository.dart';
import '../account_rules.dart' show displayLink;
import '../api_account_repository.dart';
import '../demo_account_repository.dart';
import '../profile/intro_line.dart' show introLine;
import '../profile/next_role_ring.dart';
import '../profile/my_profile_screen.dart' show ShareText, shareWithPhone;
import '../profile/preferences/job_preferences_section.dart' show NextRoleChip;
import '../profile/profile_kit.dart';
import '../widgets/account_kit.dart';
import '../widgets/account_session.dart' show maybeAuth;
import '../../forum/widgets/forum_sheets.dart' show SheetAction, showActionSheet;
import '../../network/connections/connect_pills.dart';
import '../../network/connections/connection_models.dart';
import '../../network/connections/connection_words.dart';
import '../../network/connections/connections_repository.dart';
import '../../network/connections/people_list_screen.dart';
import 'block_member.dart';
import 'follow_lists_screen.dart';
import 'member_career.dart';
import 'member_extras_repository.dart';
import 'member_hero.dart';
import 'member_offerings_card.dart';
import 'member_preview.dart';
import 'member_profile_controller.dart';
import 'more_profiles_card.dart';
import '../../../core/util/screen_trail.dart';

/// Another member's public page (`/members/<id or slug>`): their cover and
/// photo, headline and place, who follows them, and what they chose to show:
/// About, Experience, Education, Credentials, Skills, Languages, links, the
/// chapters and councils they are in, and their community activity.
///
/// What the lead wires (each falls back to the website's page when left out):
///
/// * [onMessage]: opens the conversation by id (`POST /messaging/conversations`
///   reuses the plain thread, so it is the same one each time);
/// * [onOpenMentor]: the mentor profile (`mentorProfileId`), for a member who mentors;
/// * [onOpenCompany], [onOpenChapter], [onOpenCouncil], [onOpenThread]: a linked company
///   page, a chapter or council (by slug), a discussion (by slug);
/// * [onEditProfile]: on the person's own page, "Edit profile" (`MyProfileScreen`).
///
/// While the page is read it shows the top of it as the opener showed the member ([preview]: My Profile's own,
/// `MemberPreview.mine`), else the page's grey outline, then a spinner (B4, 11 Dec 2026). The page is drawn as soon as
/// the profile is read; the discussions are read after it and fill in under it.
///
/// The network's parts, as the website's member page has them (P08, `docs/screens/network.md`): how far the reader
/// is from the member (" · 2nd"), their connections and the ones the reader shares with them, each opening its list;
/// Connect, Pending, Accept and Ignore, or Connected beside Follow, with Message first for a connection only; the
/// follower and following counts opening their lists; the photo and a chosen cover full size; roles and career breaks
/// in one list with several roles at one company as one block; a mentor's offerings; and More Profiles for You. With
/// no [connections] repository and no `ApiClient` (a test) the network's parts stay off and the page is as it was.
class MemberProfileScreen extends StatefulWidget {
  const MemberProfileScreen({
    super.key,
    required this.userId,
    this.preview,
    this.repository,
    this.onBack,
    this.onMessage,
    this.onOpenMentor,
    this.onOpenCompany,
    this.onOpenChapter,
    this.onOpenCouncil,
    this.onOpenThread,
    this.onEditProfile,
    this.connections,
    this.extras,
    this.onOpenMember,
    this.onOpenMyConnections,
    this.readerId,
    this.opener = openUrl,
    this.share = shareWithPhone,
    this.now,
  });

  /// The member's id or profile slug.
  final String userId;

  /// What the opener holds of the member, drawn until the page is read; ignored when it names someone else.
  final MemberPreview? preview;

  /// Instead of the API (tests, demo mode).
  final AccountRepository? repository;
  final VoidCallback? onBack;

  /// The conversation to open, by its id.
  final void Function(String conversationId, MemberProfile member)? onMessage;

  /// The mentor profile id.
  final void Function(String mentorProfileId)? onOpenMentor;
  final void Function(String companyId)? onOpenCompany;
  final void Function(String slug)? onOpenChapter;
  final void Function(String slug)? onOpenCouncil;
  final void Function(String slug)? onOpenThread;
  final VoidCallback? onEditProfile;

  /// The network's calls instead of the API's (tests, demo mode); found through the app's client when left out.
  final ConnectionsRepository? connections;

  /// The side cards' calls (Mentor Offerings, More Profiles for You) instead of the API's.
  final MemberExtrasRepository? extras;

  /// Opens another member's page by id or slug (a row of a list opened here); the app's own member page by its
  /// website address when left out.
  final ValueChanged<String>? onOpenMember;

  /// On one's own page, the connection count opens My Network's Connections; until that page is wired, the list of
  /// one's own connections opens here.
  final VoidCallback? onOpenMyConnections;

  /// The signed-in reader's account id, left out of More Profiles for You and given no Follow in the lists; read
  /// from the session when left out.
  final String? readerId;

  /// Hands a link (a member's own LinkedIn) to the phone.
  final Future<void> Function(BuildContext context, Uri uri) opener;
  final ShareText share;
  final DateTime? now;

  @override
  State<MemberProfileScreen> createState() => _MemberProfileScreenState();
}

class _MemberProfileScreenState extends State<MemberProfileScreen> {
  late final MemberProfileController _c;

  /// Message is offered to a connection only, as on the website (owner's choice Q1, P08).
  static const messageNeedsConnection = true;

  @override
  void initState() {
    super.initState();
    final repo =
        widget.repository ??
        (AppConfig.demo ? DemoAccountRepository() : ApiAccountRepository(api: context.read<ApiClient>()));
    _c = MemberProfileController(
      repo,
      widget.userId,
      preview: widget.preview,
      connections: widget.connections ?? connectionsRepositoryOf(context),
      extras: widget.extras ?? memberExtrasRepositoryOf(context),
    )..load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _site(String path) => openSitePage(context, path);

  String? get _readerId => widget.readerId ?? maybeAuth(context)?.user?.id;

  void _openMember(String idOrSlug) {
    final open = widget.onOpenMember;
    if (open != null) {
      open(idOrSlug);
    } else {
      _site('/members/$idOrSlug');
    }
  }

  void _openMentor(String mentorProfileId) {
    final open = widget.onOpenMentor;
    if (open != null) {
      open(mentorProfileId);
    } else {
      _site('/mentorship/mentors/$mentorProfileId');
    }
  }

  void _openCompany(String companyId) {
    final open = widget.onOpenCompany;
    if (open != null) {
      open(companyId);
    } else {
      _site('/companies/$companyId');
    }
  }

  /// A follower or following list; the page's counts are read again once it closes, since a follow there may move
  /// them.
  Future<void> _openFollowList(MemberProfile m, FollowListKind kind) async {
    await _push(
      FollowListsScreen(
        memberId: m.id,
        followers: m.follow.followers,
        following: m.follow.following,
        initial: kind,
        repository: _c.connections,
        signedIn: m.signedIn,
        viewerId: m.isOwner ? m.id : _readerId,
        onOpenMember: _openMember,
      ),
    );
    if (mounted) await _c.rereadMember();
  }

  /// A list opened from the page, over it, as the account's other pages open theirs.
  Future<void> _push(Widget screen) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => screen));

  void _openPeople(Widget Function() screen) => _push(screen());

  /// What the connection count opens: one's own connections, a connection's, or nothing (`ConnectionCount`).
  VoidCallback? _connectionsOpener(MemberProfile m, MemberRelation r) {
    if (r.connections == 0) return null;
    final title = connectionsListTitle(r.connections);
    if (m.isOwner || r.state == LinkState.self) {
      return widget.onOpenMyConnections ??
          () => _openPeople(
            () => ConnectionPeopleScreen.memberConnections(
              userId: m.id,
              title: title,
              repository: _c.connections,
              onOpenMember: _openMember,
            ),
          );
    }
    if (r.state != LinkState.connected) return null;
    return () => _openPeople(
      () => ConnectionPeopleScreen.memberConnections(
        userId: m.id,
        title: title,
        repository: _c.connections,
        onOpenMember: _openMember,
      ),
    );
  }

  VoidCallback? _mutualOpener(MemberProfile m, MemberRelation r) {
    if (r.mutualCount == 0 || m.isOwner) return null;
    return () => _openPeople(
      () => ConnectionPeopleScreen.mutual(
        userId: m.id,
        title: mutualListTitle(r.mutualCount),
        repository: _c.connections,
        onOpenMember: _openMember,
      ),
    );
  }

  Future<void> _message(MemberProfile m) async {
    final id = await _c.openConversation();
    if (id == null || !mounted) return;
    final open = widget.onMessage;
    if (open != null) {
      open(id, m);
    } else {
      _site('/messaging');
    }
  }

  /// Block or unblock from the bar's More menu (App Store guideline 1.2).
  void _more(MemberProfile m) => showActionSheet(
    context,
    title: m.fullName,
    actions: [
      if (m.blocked)
        SheetAction(
          key: const ValueKey('member.unblock-menu'),
          label: 'Unblock ${m.fullName}',
          icon: Symbols.block,
          onTap: () => _unblock(m),
        )
      else
        SheetAction(
          key: const ValueKey('member.block'),
          label: 'Block ${m.fullName}',
          icon: Symbols.block,
          destructive: true,
          onTap: () => _block(m),
        ),
    ],
  );

  Future<void> _block(MemberProfile m) async {
    if (await confirmBlock(context, memberId: m.id, name: m.fullName, repository: _c.repository)) _c.markBlocked(true);
  }

  Future<void> _unblock(MemberProfile m) async {
    if (await confirmUnblock(context, memberId: m.id, name: m.fullName, repository: _c.repository)) {
      _c.markBlocked(false);
      if (mounted) showMessage(context, '${m.fullName} is unblocked.');
    }
  }

  Future<void> _share(MemberProfile m) =>
      widget.share('${m.fullName} on ICR\n${AppConfig.sitePage(m.sitePath)}', '${m.fullName} on ICR');

  @override
  Widget build(BuildContext context) => SitePlace(path: '/members/${widget.userId}', child: _buildPage(context));

  Widget _buildPage(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final m = _c.member;
        return Scaffold(
          backgroundColor: AppColors.slate50,
          appBar: AccountBar(
            // While the page is read: the name the opener handed over, else nothing. "Member" only names a page that
            // could not be read, as the website's title does.
            title: m?.fullName ?? _c.preview?.name ?? (_c.loading ? '' : 'Member'),
            onBack: widget.onBack,
            actions: [
              if (m != null)
                IconButton(
                  key: const Key('member.share'),
                  tooltip: 'Share Profile',
                  onPressed: () => _share(m),
                  icon: const Icon(Symbols.ios_share, size: 22, color: AppColors.onSurfaceVariant),
                ),
              if (m != null && !m.isOwner && m.signedIn)
                IconButton(
                  key: const Key('member.more'),
                  tooltip: 'More',
                  onPressed: () => _more(m),
                  icon: const Icon(Symbols.more_vert, size: 22, color: AppColors.onSurfaceVariant),
                ),
            ],
          ),
          body: _body(m),
        );
      },
    );
  }

  Widget _body(MemberProfile? m) {
    if (m == null) {
      if (_c.loading) return _loading(_c.preview);
      final gone = _c.loadStatus == 404;
      return AccountError(
        title: gone ? 'This Profile Is Not Available' : 'Something Went Wrong',
        message: gone
            ? 'It may be private, or the member may have left ICR.'
            : (_c.loadError ?? 'Try again in a moment.'),
        onRetry: _c.load,
      );
    }
    return RefreshIndicator(
      onRefresh: () => _c.load(refresh: true),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 28),
        children: [
          if (_c.actionError != null) _ErrorBanner(message: _c.actionError!, onClose: _c.dismissError),
          _header(m),
          if (m.isOwner) _ownerNote(),
          if (m.about != null) AccountCard(title: 'About', child: ClampedText(m.about!)),
          if (m.experience.isNotEmpty || m.careerBreaks.isNotEmpty) _experience(m),
          if (m.education.isNotEmpty) _education(m),
          if (m.credentials.isNotEmpty) _credentials(m),
          if (m.skills.isNotEmpty) AccountCard(title: 'Skills', child: ChipWrap(m.skills)),
          if (m.languages.isNotEmpty) AccountCard(title: 'Languages', child: ChipWrap(m.languages)),
          if (m.links.present.isNotEmpty) _links(m),
          if (m.chapters.isNotEmpty || m.councils.isNotEmpty) _groups(m),
          if (m.mentorProfileId != null && _c.offerings.count > 0)
            MemberOfferingsCard(offerings: _c.offerings, onOpenMentor: () => _openMentor(m.mentorProfileId!)),
          _activity(m),
          ?_moreProfiles(m),
        ],
      ),
    );
  }

  /// While the page is read (B4): its top as the opener showed the member, with Edit Profile and the note on one's
  /// own page, else the page's outline; then the spinner for the rest. The page replaces all of it once it is read.
  /// The top is the page's own hero ([MemberHero.preview]), line for line, so what is under it stays where it is.
  Widget _loading(MemberPreview? p) => ListView(
    key: const Key('member.loading'),
    padding: const EdgeInsets.only(bottom: 28),
    children: [
      if (p == null)
        const ProfileHeaderOutline(key: Key('member.outline'))
      else
        MemberHero.preview(
          key: const Key('member.preview'),
          preview: p,
          affiliation: p.affiliation,
          chips: [if (p.yearsExperience != null) _yearsChip(p.yearsExperience!)],
          actions: [if (p.isOwner && widget.onEditProfile != null) _editPill()],
        ),
      if (p != null && p.isOwner) _ownerNote(),
      const AccountLoading(),
    ],
  );

  /// "Edit Profile" on the person's own page, read or still being read.
  Widget _editPill() => PillAction(
    key: const Key('member.edit'),
    label: 'Edit Profile',
    icon: Symbols.edit,
    filled: true,
    onPressed: widget.onEditProfile,
  );

  static Widget _yearsChip(int years) => AccountChip(label: '$years yrs experience');

  Widget _header(MemberProfile m) {
    final connect = _c.connect;
    final relation = connect?.relation;
    final avatar = m.avatarUrl;
    return MemberHero(
      member: m,
      relation: relation,
      // LinkedIn's line: their current company and their newest school. A choice
      // made in their own Edit Intro stays on their phone, so others see the default.
      affiliation: introLine(roles: m.experience, education: m.education, actingFor: m.companyName),
      onViewPhoto: avatar == null || avatar.isEmpty
          ? null
          : () => showPictureViewer(
              context,
              label: photoOf(m.fullName),
              picture: AccountImage(
                source: avatar,
                fallback: const ColoredBox(color: AppColors.slate700),
              ),
            ),
      onViewCover: !isProfileCover(m.coverImage)
          ? null
          : () => showPictureViewer(
              context,
              label: coverOf(m.fullName),
              round: false,
              picture: CoverBand(cover: m.coverImage),
            ),
      onOpenFollowers: _c.connections == null ? null : () => _openFollowList(m, FollowListKind.followers),
      onOpenFollowing: _c.connections == null ? null : () => _openFollowList(m, FollowListKind.following),
      onOpenConnections: relation == null ? null : _connectionsOpener(m, relation),
      onOpenMutual: relation == null ? null : _mutualOpener(m, relation),
      // The website's `PublicMemberProfile`: a listed mentor's photo wears the MENTOR band; anyone else ready for their
      // next role, and showing it, the NEXT ROLE band My Profile draws.
      avatarBadge: m.mentorProfileId != null
          ? const NextRoleRing.mentor(size: MemberHero.avatarSize)
          : m.readyForNextRole
          ? const NextRoleRing(size: MemberHero.avatarSize)
          : null,
      chips: [
        if (m.mentorProfileId != null)
          const AccountChip(label: 'Mentor', color: Color(0xFFE7EEFF), ink: AppColors.primary, icon: Symbols.school),
        // The website's chip, in My Profile's words and look. The roles, places and ways of working it also lists are
        // not read for another member yet (`MemberProfile.readyForNextRole` is all the app keeps of `nextRole`).
        if (m.readyForNextRole) const NextRoleChip(label: 'Ready for My Next Role'),
        if (m.yearsExperience != null) _yearsChip(m.yearsExperience!),
        if (m.blocked)
          const AccountChip(
            label: 'Blocked by you',
            color: Color(0xFFFFE4E6),
            ink: AppColors.rose600,
            icon: Symbols.block,
          ),
      ],
      actions: m.isOwner
          ? [if (widget.onEditProfile != null) _editPill()]
          : m.blocked
          // A blocked member can be neither followed nor messaged: the one thing to do here is unblock.
          ? [
              PillAction(
                key: const Key('member.unblock'),
                label: 'Unblock',
                icon: Symbols.block,
                filled: true,
                onPressed: () => _unblock(m),
              ),
            ]
          : _actions(m),
    );
  }

  /// The buttons for someone else's page, in the website's order (`PublicMemberProfile`): Message for a connection,
  /// the network's button, Follow, Mentor Profile. While the relation is read the network's parts wait (Follow and
  /// Mentor Profile show); with none to read (signed out, no repository, a failed read) the page keeps Follow,
  /// Message and Mentor Profile as before.
  List<Widget> _actions(MemberProfile m) {
    final connect = _c.connect;
    final relation = connect?.relation;
    final offered = m.signedIn && connect != null && !connect.failed && (relation != null || connect.loading);
    final waiting = offered && relation == null;
    final connected = relation?.state == LinkState.connected;
    final message = PillAction(
      key: const Key('member.message'),
      label: 'Message',
      icon: offered ? Symbols.send : Symbols.chat_bubble,
      busy: _c.messaging,
      onPressed: () => _message(m),
    );
    final follow = PillAction(
      key: const Key('member.follow'),
      label: m.follow.viewerFollows ? 'Following' : 'Follow',
      icon: m.follow.viewerFollows ? Icons.check_rounded : Icons.add_rounded,
      filled: !m.follow.viewerFollows && !offered,
      busy: _c.following,
      onPressed: _c.toggleFollow,
    );
    final mentor = m.mentorProfileId == null
        ? null
        : PillAction(
            key: const Key('member.mentor'),
            label: 'Mentor Profile',
            icon: Symbols.school,
            onPressed: () => _openMentor(m.mentorProfileId!),
          );
    if (!offered) return [follow, message, ?mentor];
    if (waiting) return [follow, ?mentor];
    return [
      if (connected || !messageNeedsConnection) message,
      ConnectPills(controller: connect, firstName: _firstName(m)),
      follow,
      ?mentor,
    ];
  }

  static String _firstName(MemberProfile m) {
    final first = m.firstName.trim();
    return first.isEmpty ? m.fullName : first;
  }

  Widget _ownerNote() => Container(
    key: const Key('member.ownerNote'),
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(color: const Color(0xFFE7EEFF), borderRadius: BorderRadius.circular(10)),
    child: Row(
      children: [
        const Icon(Symbols.visibility, size: 18, color: AppColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            'This is how other members see your profile.',
            style: AccountText.body.copyWith(color: AppColors.primary),
          ),
        ),
      ],
    ),
  );

  /// Roles and career breaks in one list, newest first, several roles in a row at one company as one block
  /// (`PublicMemberProfile`'s Experience with `CareerRows`).
  Widget _experience(MemberProfile m) {
    final blocks = groupCompanyRoles(memberCareer(m));
    return AccountCard(
      title: 'Experience',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, b) in blocks.indexed)
            switch (b) {
              CompanyRoles(:final roles) when roles.length == 1 => ItemRow(
                key: Key('exp.${roles.single.id}'),
                divider: i > 0,
                onTap: roles.single.company == null ? null : () => _openCompany(roles.single.company!.id),
                child: ExperienceTile(role: roles.single, now: widget.now),
              ),
              CompanyRoles(:final roles) => ItemRow(
                key: Key('expGroup.${roles.first.id}'),
                divider: i > 0,
                child: CompanyRolesTile(roles: roles, onOpenCompany: _openCompany, now: widget.now),
              ),
              PauseBlock(:final pause) => ItemRow(
                key: Key('break.${pause.id}'),
                divider: i > 0,
                child: CareerBreakTile(pause: pause, now: widget.now),
              ),
            },
        ],
      ),
    );
  }

  /// More Profiles for You, last on the page for a signed-in reader (the website's `WhoToFollow` with five): never
  /// the member being read nor the reader; nothing when there is no one.
  Widget? _moreProfiles(MemberProfile m) {
    final extras = _c.extras;
    if (extras == null || !m.signedIn) return null;
    final reader = m.isOwner ? m.id : _readerId;
    final people = [
      for (final p in _c.suggestions)
        if (p.id != m.id && p.id != reader) p,
    ].take(5).toList();
    if (people.isEmpty) return null;
    return MoreProfilesCard(people: people, onFollow: extras.follow, onOpen: _openMember);
  }

  Widget _education(MemberProfile m) => AccountCard(
    title: 'Education',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, e) in m.education.indexed)
          ItemRow(
            divider: i > 0,
            child: EducationTile(education: e),
          ),
      ],
    ),
  );

  Widget _credentials(MemberProfile m) => AccountCard(
    title: 'Licenses and Certifications',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in m.credentials.indexed)
          ItemRow(
            key: Key('cred.$i'),
            divider: i > 0,
            onTap: c.url == null ? null : () => widget.opener(context, Uri.parse(c.url!)),
            child: _PublicCredential(credential: c),
          ),
      ],
    ),
  );

  Widget _links(MemberProfile m) => AccountCard(
    title: 'Links',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, e) in m.links.present.entries.indexed)
          InkWell(
            key: Key('link.${e.key}'),
            onTap: () {
              final uri = Uri.tryParse(e.value);
              if (uri != null) widget.opener(context, uri);
            },
            child: Padding(
              padding: EdgeInsets.only(top: i == 0 ? 0 : 12, bottom: 2),
              child: Row(
                children: [
                  const Icon(Symbols.link, size: 18, color: AppColors.slate500),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(ProfileLinks.labels[e.key] ?? 'Link', style: AccountText.label),
                        Text(displayLink(e.value), style: AccountText.body.copyWith(color: AppColors.primary)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    ),
  );

  Widget _groups(MemberProfile m) {
    void openGroup(MemberGroup g, {required bool chapter}) {
      final open = chapter ? widget.onOpenChapter : widget.onOpenCouncil;
      if (open != null) {
        open(g.slug);
      } else {
        _site(chapter ? '/chapters/${g.slug}' : '/councils/${g.slug}');
      }
    }

    return AccountCard(
      title: 'Chapters & Councils',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, g) in m.chapters.indexed)
            ItemRow(
              key: Key('chapter.${g.slug}'),
              divider: i > 0,
              onTap: () => openGroup(g, chapter: true),
              leading: const Icon(Symbols.location_city, color: AppColors.slate500),
              child: Text(g.name, style: AccountText.itemTitle),
            ),
          for (final (i, g) in m.councils.indexed)
            ItemRow(
              key: Key('council.${g.slug}'),
              divider: i > 0 || m.chapters.isNotEmpty,
              onTap: () => openGroup(g, chapter: false),
              leading: const Icon(Symbols.groups, color: AppColors.slate500),
              child: Text(g.name, style: AccountText.itemTitle),
            ),
        ],
      ),
    );
  }

  Widget _activity(MemberProfile m) {
    if (m.threads == 0 && m.replies == 0 && _c.posts.isEmpty) return const SizedBox.shrink();
    return AccountCard(
      title: 'Community Activity',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              _stat('${m.reputation}', 'Reputation'),
              _stat('${m.threads}', 'Discussions'),
              _stat('${m.replies}', 'Replies'),
              _stat('${m.acceptedAnswers}', 'Answers'),
            ],
          ),
          if (_c.posts.isNotEmpty) ...[
            const SizedBox(height: 6),
            for (final p in _c.posts)
              ItemRow(
                key: Key('post.${p.id}'),
                divider: true,
                onTap: () {
                  final open = widget.onOpenThread;
                  if (open != null) {
                    open(p.slug);
                  } else {
                    _site('/community/${p.slug}');
                  }
                },
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(p.title, style: AccountText.itemTitle),
                    const SizedBox(height: 2),
                    Text(
                      [
                        ?p.category,
                        '${p.replyCount} ${p.replyCount == 1 ? 'reply' : 'replies'}',
                        if (p.createdAt != null && DateTime.tryParse(p.createdAt!) != null)
                          timeAgo(DateTime.parse(p.createdAt!), now: widget.now),
                      ].join(' · '),
                      style: AccountText.meta,
                    ),
                  ],
                ),
              ),
          ] else if (_c.postsFailed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text('Unable to load their discussions.', style: AccountText.meta),
            ),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Expanded(
    child: Column(
      children: [
        Text(value, style: AccountText.cardTitle),
        Text(label, style: AccountText.meta.copyWith(fontSize: 13)),
      ],
    ),
  );
}

/// A credential on a public profile: the name and code, the issuer and date. No
/// "Verified" chip: ICR does not validate them, it displays them (owner, 12 Nov 2026).
class _PublicCredential extends StatelessWidget {
  const _PublicCredential({required this.credential});

  final PublicCredential credential;

  @override
  Widget build(BuildContext context) {
    final c = credential;
    final issued = monthYear(c.issuedAt);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: AppColors.slate50, borderRadius: BorderRadius.circular(10)),
          child: const Icon(Symbols.workspace_premium, size: 23, color: AppColors.slate500),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(c.code == null ? c.name : '${c.name} (${c.code})', style: AccountText.itemTitle),
              if (c.issuer != null) Text(c.issuer!, style: AccountText.body.copyWith(fontWeight: FontWeight.w500)),
              if (issued.isNotEmpty) Text('Issued $issued', style: AccountText.meta),
            ],
          ),
        ),
      ],
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('member.error'),
      margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
      padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
      decoration: BoxDecoration(color: const Color(0xFFFFF1F2), borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Expanded(child: Text(message, style: AccountText.error.copyWith(fontSize: 14))),
          IconButton(
            tooltip: 'Dismiss',
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.slate500),
          ),
        ],
      ),
    );
  }
}
