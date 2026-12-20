// GROUPS.md §3 and §9: the groups API's JSON as the app's models (a page per reader state from the live samples and the
// hand-written ones, the lists, the feed's group fields, the glance, people, facets, held posts, analytics, places),
// the repository's routes, queries and bodies, the create form's bodies, the join rules' body, and settlement S5's
// check of every hand-written sample against the captured sample of the same DTO.
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart' show FormData;
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/groups/data/demo_groups_repository.dart';
import 'package:icr_mobile/features/groups/data/group_json.dart';
import 'package:icr_mobile/features/groups/data/group_models.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart' show GroupJoinState, GroupSuggestion;

import 'helpers/account_harness.dart';
import 'helpers/groups_harness.dart';

const _base = 'http://api.test/api/v1';
const _json = GroupJson(apiBase: _base);

GroupDetail _detail(String file) => _json.detail(groupsMap(file));

GroupDetail _writtenDetail(String file) => _json.detail(groupsWritten(file) as Map<String, dynamic>);

/// One reader's flags, as API §2.3's live matrix lists them.
typedef _Flags = ({
  GroupRole? role,
  GroupStanding? status,
  bool read,
  bool post,
  bool see,
  bool invite,
  bool manage,
  bool administer,
  bool held,
  bool notices,
  bool waiting,
  bool rules,
});

_Flags _flags(
  GroupRole? role,
  GroupStanding? status, {
  bool read = false,
  bool post = false,
  bool see = false,
  bool invite = false,
  bool manage = false,
  bool administer = false,
  bool held = false,
  bool notices = false,
}) => (
  role: role,
  status: status,
  read: read,
  post: post,
  see: see,
  invite: invite,
  manage: manage,
  administer: administer,
  held: held,
  notices: notices,
  waiting: manage,
  rules: manage,
);

void main() {
  group('a page per reader state (GroupDto, API §2.3)', () {
    const active = GroupStanding.active;
    final cases = <String, _Flags>{
      'group-owner-private.json': _flags(
        GroupRole.owner,
        active,
        read: true,
        post: true,
        see: true,
        invite: true,
        manage: true,
        administer: true,
        notices: true,
      ),
      'group-manager-private.json': _flags(
        GroupRole.manager,
        active,
        read: true,
        post: true,
        see: true,
        invite: true,
        manage: true,
        notices: true,
      ),
      'group-member-private-postsheld.json': _flags(
        GroupRole.member,
        active,
        read: true,
        post: true,
        see: true,
        invite: true,
        held: true,
        notices: true,
      ),
      'group-member-public.json': _flags(
        GroupRole.member,
        active,
        read: true,
        post: true,
        see: true,
        invite: true,
        notices: true,
      ),
      'group-owner-public.json': _flags(
        GroupRole.owner,
        active,
        read: true,
        post: true,
        see: true,
        invite: true,
        manage: true,
        administer: true,
        notices: true,
      ),
      'group-requested-private.json': _flags(null, GroupStanding.requested),
      'group-requested-public.json': _flags(null, GroupStanding.requested, read: true),
      'group-outsider-private.json': _flags(null, null),
      'group-outsider-public.json': _flags(null, null, read: true),
      'group-signedout-private.json': _flags(null, null),
      'group-signedout-public.json': _flags(null, null, read: true),
      'group-staff-private.json': _flags(null, null, read: true, see: true, manage: true, administer: true),
    };
    for (final MapEntry(key: file, value: want) in cases.entries) {
      test(file, () {
        final g = _detail(file);
        final v = g.viewer;
        expect(v.role, want.role);
        expect(v.status, want.status);
        expect(
          [v.canReadPosts, v.canPost, v.canSeeMembers, v.canInvite, v.canManage, v.canAdminister, v.postsHeld],
          [want.read, want.post, want.see, want.invite, want.manage, want.administer, want.held],
        );
        expect(v.postNotices, want.notices);
        expect(g.waiting != null, want.waiting);
        expect(g.joinRules != null, want.rules);
        // The card's standing is the viewer's (never BLOCKED).
        expect(g.viewerStatus, want.status);
        expect(g.viewerRole, want.role);
      });
    }

    test('the owner of the private group, field by field', () {
      final g = _detail('group-owner-private.json');
      expect(g.id, 'cmwswohec0001myt0j0l1o8nn');
      expect(g.slug, facilityHeadsSlug);
      expect(g.name, 'Facility Heads Bengaluru');
      expect(g.description, startsWith('For people who run facilities across Bengaluru'));
      expect(g.logo, isNull);
      expect(g.cover, isNull);
      expect(g.logoPath, isNull);
      expect(g.visibility, GroupVisibility.private);
      expect(g.isPrivate, isTrue);
      expect(g.listed, isTrue);
      expect(g.topics, ['hvac', 'audits']);
      expect(g.industries, ['FM_SERVICES']);
      expect(g.location, 'Bengaluru, India');
      expect(g.memberCount, 5);
      expect(g.joinApproval, GroupJoinApproval.admin);
      expect(g.rules, 'Be kind. No selling in posts. Share what worked and what did not.');
      expect(g.postApproval, isTrue);
      expect(g.memberInvites, isTrue);
      expect(g.createdAt, DateTime.utc(2026, 11, 3, 6, 49, 47, 794));
      expect(g.owner?.name, 'Bina BranchAdmin');
      // No designation: the line is the company she acts for.
      expect(g.owner?.headline, isNull);
      expect(g.owner?.line, 'E2E Test Vendor Co');
      expect(
        [for (final a in g.admins) (a.name, a.role, a.status)],
        [
          ('Bina BranchAdmin', GroupRole.owner, GroupStanding.active),
          ('Vivek Vendor', GroupRole.manager, GroupStanding.active),
        ],
      );
      expect(g.admins[1].line, 'Hard services and vendor management across mixed-use portfolios');
      expect(g.admins[1].since, DateTime.utc(2026, 11, 13, 6, 49, 47, 794));
      expect(g.waiting?.requests, 1);
      expect(g.waiting?.heldPosts, 0);
      expect(g.connections.count, 0);
      expect(g.connections.people, isEmpty);
      expect(g.joinRules?.approval, GroupJoinApproval.admin);
      expect(g.joinRules?.minConnections, isNull);
      expect(g.welcomeNote, isNull);
      expect(g.activity?.earned, isFalse);
      expect([g.activity?.posts, g.activity?.contributors, g.activity?.days], [3, 3, 30]);
      expect([g.activity?.targetPosts, g.activity?.targetContributors], [5, 3]);
      expect(g.typeLine, 'Private Listed');
      expect(g.kindLine, 'Private group');
      expect(g.membersLine, '5 members');
      expect(g.sitePath, '/groups/$facilityHeadsSlug');
      expect(g.address.path, '/groups/$facilityHeadsSlug');
      expect(g.copyLink.queryParameters, {
        'utm_source': 'share_via',
        'utm_medium': 'copy_link',
        'utm_content': 'group',
      });
      expect(g.isMember, isTrue);
      final place = g.asPlace;
      expect(
        [place.id, place.slug, place.name, place.kind, place.isPrivate],
        [g.id, g.slug, g.name, FeedGroupKind.group, true],
      );
      // The card's part alone keeps the card's fields.
      final card = g.summary;
      expect(card, isNot(isA<GroupDetail>()));
      expect(
        [card.slug, card.memberCount, card.viewerRole, card.viewerStatus],
        [facilityHeadsSlug, 5, GroupRole.owner, GroupStanding.active],
      );
    });

    test("the member's connections and a public group's type line and avatar", () {
      final member = _detail('group-member-private-postsheld.json');
      expect(member.connections.count, 1);
      expect(member.connections.people.single.name, 'Vivek Vendor');
      final outsider = _detail('group-outsider-public.json');
      expect(outsider.typeLine, 'Public group');
      expect(outsider.kindLine, 'Public group');
      expect(outsider.location, isNull);
      // An empty designation is no headline.
      expect(outsider.owner?.headline, isNull);
      expect(outsider.owner?.avatar?.url, 'http://api.test/uploads/design-persona-me.jpg');
    });

    test('the hand-written states: invited, an unlisted group, a manager with a welcome note', () {
      final invited = _writtenDetail('group-invited-private.json');
      expect(invited.viewerStatus, GroupStanding.invited);
      expect(invited.viewer.status, GroupStanding.invited);
      expect(invited.viewer.canReadPosts, isFalse);
      final unlisted = _writtenDetail('group-unlisted-outsider.json');
      expect(unlisted.listed, isFalse);
      expect(unlisted.typeLine, 'Private Unlisted');
      expect(unlisted.description, isNotEmpty);
      final manager = _writtenDetail('group-welcome-note-manager.json');
      expect(manager.viewer.canManage, isTrue);
      expect(manager.welcomeNote, startsWith('Welcome to Facility Heads Bengaluru!'));
    });

    test('a missing field: booleans false, lists empty, counts 0, listed true, joinApproval by type', () {
      final bare = _json.detail({'id': 'g', 'slug': 'g-1', 'name': 'G', 'visibility': 'PRIVATE'});
      expect(bare.listed, isTrue);
      expect(bare.joinApproval, GroupJoinApproval.admin);
      expect(bare.topics, isEmpty);
      expect(bare.memberCount, 0);
      expect(bare.viewer.canReadPosts, isFalse);
      expect(bare.waiting, isNull);
      expect(bare.connections.count, 0);
      expect(bare.activity, isNull);
      final public = _json.summary({'id': 'p', 'slug': 'p-1', 'name': 'P'});
      expect(public.visibility, GroupVisibility.public);
      expect(public.joinApproval, GroupJoinApproval.anyone);
      expect(public.viewerStatus, isNull);
      expect(public.membersLine, '0 members');
      expect(_json.summary({'id': 'one', 'slug': 'one-1', 'name': 'One', 'memberCount': 1}).membersLine, '1 member');
      expect(_json.summary({'id': 'k', 'slug': 'k-1', 'name': 'K', 'memberCount': 1204}).membersLine, '1,204 members');
    });

    test('pictures are kept as the stored path and as an address', () {
      final g = _json.summary({
        'id': 'g',
        'slug': 'g-1',
        'name': 'G',
        'logoUrl': '/uploads/logo.png',
        'coverUrl': '/uploads/cover.jpg',
      });
      expect(g.logoPath, '/uploads/logo.png');
      expect(g.logo?.url, 'http://api.test/uploads/logo.png');
      expect(g.coverPath, '/uploads/cover.jpg');
      expect(g.cover?.url, 'http://api.test/uploads/cover.jpg');
      final person = _json.person({
        'id': 'p',
        'firstName': '',
        'lastName': '',
        'avatarUrl': 'https://cdn.example/a.jpg',
      });
      expect(person.name, 'ICR member');
      expect(person.avatar?.url, 'https://cdn.example/a.jpg');
      expect(person.line, isNull);
    });
  });

  group('the lists', () {
    test('the directory', () {
      final page = _json.page(groupsMap('groups-directory-member.json'), _json.summary);
      expect(page.items, isNotEmpty);
      final byslug = {for (final g in page.items) g.slug: g};
      expect(byslug[facilityHeadsSlug]?.viewerStatus, GroupStanding.active);
      expect(byslug[facilityHeadsSlug]?.viewerRole, GroupRole.member);
      expect(byslug[puneSlug]?.viewerStatus, GroupStanding.requested);
      expect(byslug[puneSlug]?.viewerRole, isNull);
      expect(page.total, page.items.length);
      expect(page.hasNext, isFalse);
    });

    test('My groups holds ACTIVE and REQUESTED rows, by name', () {
      final page = _json.page(groupsMap('groups-mine.json'), _json.summary);
      expect(
        [for (final g in page.items) (g.name, g.viewerStatus)],
        [('Facility Heads Bengaluru', GroupStanding.active), ('Pune Site Heads (preview)', GroupStanding.requested)],
      );
      final owner = _json.page(groupsMap('groups-mine-owner-manager.json'), _json.summary);
      expect({for (final g in owner.items) g.viewerRole}, {GroupRole.manager, GroupRole.owner});
      expect(_json.page(groupsMap('groups-mine-empty.json'), _json.summary).items, isEmpty);
    });

    test('invitations: a plain one and one that sends a request', () {
      final rows = [for (final r in groupsWritten('invitations-two.json') as List) _json.invitation(r)];
      expect(rows, hasLength(2));
      expect(rows[0].group.slug, facilityHeadsSlug);
      expect(rows[0].group.viewerStatus, GroupStanding.invited);
      expect(rows[0].invitedBy?.name, 'Bina BranchAdmin');
      expect(rows[0].needsApproval, isFalse);
      expect(rows[0].invitedAt, DateTime.utc(2026, 12, 2, 11, 20));
      expect(rows[1].group.slug, puneSlug);
      expect(rows[1].invitedBy?.name, 'Bhavna Buyer');
      expect(rows[1].needsApproval, isTrue);
      expect((groupsFixture('invitations.json') as List), isEmpty);
    });

    test('suggestions', () {
      final rows = [for (final r in groupsFixture('suggestions.json') as List) _json.suggestion(r)];
      expect(
        [for (final s in rows) (s.slug, s.signal, s.score)],
        [
          (facilityHeadsSlug, GroupSignal.popular, 1),
          (puneSlug, GroupSignal.popular, 1),
          ('ai-development-group-61d439', GroupSignal.popular, 0),
        ],
      );
      expect(rows.first.isPrivate, isTrue);
      expect(rows.last.joinApproval, GroupJoinApproval.anyone);
      // A suggestion changed stays a suggestion.
      final joined = rows.last.copyWith(viewerStatus: GroupStanding.active, viewerRole: GroupRole.member);
      expect(joined, isA<SuggestedGroup>());
      expect(joined.signal, GroupSignal.popular);
      expect(joined.isMember, isTrue);
    });

    test("Home's suggestion as a group (settlement S2)", () {
      const suggestion = GroupSuggestion(
        id: 'g1',
        slug: 'net-zero',
        name: 'Net-Zero',
        isPrivate: true,
        memberCount: 86,
        joinApproval: GroupJoinApproval.admin,
        state: GroupJoinState.requested,
      );
      final g = GroupSummary.fromSuggestion(suggestion);
      expect([g.id, g.slug, g.name, g.memberCount], ['g1', 'net-zero', 'Net-Zero', 86]);
      expect(g.visibility, GroupVisibility.private);
      expect(g.joinApproval, GroupJoinApproval.admin);
      expect(g.viewerStatus, GroupStanding.requested);
      expect(g.viewerRole, isNull);
      final joined = GroupSummary.fromSuggestion(suggestion.copyWith(state: GroupJoinState.joined));
      expect(joined.viewerStatus, GroupStanding.active);
      expect(joined.viewerRole, GroupRole.member);
      expect(GroupSummary.fromSuggestion(suggestion.copyWith(state: GroupJoinState.none)).viewerStatus, isNull);
    });
  });

  group("a group's feed (the forum's cards, API §5.3)", () {
    const forum = ForumJson(apiBase: _base, viewerId: 'cmuwohhij000hmyas5lcsccm4');

    test('authorIsAdmin is read from the group list, and only there', () {
      final rows = (groupsMap('forum-threads-group.json')['data'] as List).cast<Map<String, dynamic>>();
      final posts = [for (final r in rows) forum.post(r)];
      final marks = {for (final p in posts) p.author.name: p.group?.authorIsAdmin};
      expect(marks['Vivek Vendor'], isTrue);
      expect(marks.values.where((v) => v == false), isNotEmpty);
      expect(posts.every((p) => p.group?.slug == facilityHeadsSlug && p.group!.isPrivate), isTrue);
      // A card elsewhere (no authorIsAdmin key) leaves it unknown, never false.
      final elsewhere = forum.post({
        ...rows.first,
        'group': {'kind': 'GROUP', 'id': 'x', 'name': 'X', 'slug': 'x-1', 'private': false},
      });
      expect(elsewhere.group?.authorIsAdmin, isNull);
    });

    test('groupPinned and impressions', () {
      final rows = (groupsMap('forum-threads-group-public-owner.json')['data'] as List).cast<Map<String, dynamic>>();
      final posts = [for (final r in rows) forum.post(r)];
      expect(posts.first.groupPinned, isTrue);
      expect(posts.skip(1).any((p) => p.groupPinned), isFalse);
      expect(posts.first.impressions, 58);
      expect(posts.first.copyWith(groupPinned: false).groupPinned, isFalse);
      expect(posts.first.copyWith().groupPinned, isTrue);
    });

    test("the author's own held post (hand-written)", () {
      final rows = ((groupsWritten('forum-threads-group-held.json') as Map)['data'] as List)
          .cast<Map<String, dynamic>>();
      final held = forum.post(rows.first);
      expect(held.heldForGroup, isTrue);
      expect(held.repostable, isFalse);
      expect(held.group?.authorIsAdmin, isFalse);
    });

    test("a repost box's + Follow is worked out as the card's", () {
      final row = (groupsMap('forum-threads-group.json')['data'] as List).first as Map<String, dynamic>;
      Map<String, dynamic> carrying(String authorId) => {
        ...row,
        'repostOf': {
          'id': 'orig',
          'slug': 'orig-1',
          'title': 'Original',
          'excerpt': 'The original.',
          'kind': 'POST',
          'createdAt': '2026-11-20T10:00:00.000Z',
          'author': {'id': authorId, 'firstName': 'Ori', 'lastName': 'Ginal', 'avatarUrl': null, 'headline': null},
        },
      };
      expect(forum.post(carrying('someone')).repostOf?.showFollow, isTrue);
      expect(forum.post(carrying('someone'), following: {'someone'}).repostOf?.showFollow, isFalse);
      expect(forum.post(carrying('cmuwohhij000hmyas5lcsccm4')).repostOf?.showFollow, isFalse);
      final box = forum.post(carrying('someone')).repostOf!;
      expect(box.copyWith(showFollow: false).showFollow, isFalse);
      expect(box.copyWith(showFollow: false).title, 'Original');
    });
  });

  group('glance, people, facets, held posts, analytics, places', () {
    test('the glance', () {
      final g = _json.glance(groupsMap('glance-outsider-private.json'));
      expect(g.newMembers, 0);
      expect(g.days, 7);
      expect(
        [for (final h in g.highlights) (h.filter, h.value, h.count)],
        [
          (GroupPeopleFilter.school, 'IIT Madras', 2),
          (GroupPeopleFilter.company, 'Acme FM', 3),
          (GroupPeopleFilter.location, 'Bengaluru', 3),
        ],
      );
      // A filter this app does not know is left out.
      expect(
        _json.glance({
          'newMembers': 2,
          'highlights': [
            {'filter': 'planet', 'value': 'Mars', 'count': 2},
          ],
        }).highlights,
        isEmpty,
      );
    });

    test('members, a request with its note, and the refusal of an outsider', () {
      final members = _json.page(groupsMap('members.json'), _json.member);
      expect(members.total, 5);
      expect(
        [for (final m in members.items) m.role],
        [GroupRole.owner, GroupRole.manager, GroupRole.member, GroupRole.member, GroupRole.member],
      );
      expect(members.items.first.since, DateTime.utc(2026, 11, 3, 6, 49, 47, 794));
      final pooja = members.items.last;
      expect(pooja.headline, isNull);
      expect(pooja.line, isNull);
      final request = _json.page(groupsMap('members-requests.json'), _json.member).items.single;
      expect(request.status, GroupStanding.requested);
      expect(request.note, 'I look after two campuses in Whitefield.');
      final refusal = groupsMap('members-outsider-403.json');
      expect([refusal['code'], groupsStatus('members-outsider-403.json')], ['GROUP.MEMBERS_PRIVATE', 403]);
    });

    test('facets: the four filters, and titles only on the members route', () {
      final f = _json.facets(groupsMap('members-facets.json'));
      expect([for (final v in f.of(GroupPeopleFilter.location)) (v.value, v.count)], [('Bengaluru', 3), ('Pune', 1)]);
      expect(f.of(GroupPeopleFilter.industry).first.value, 'FM_SERVICES');
      expect(f.of(GroupPeopleFilter.school).first.value, 'IIT Madras');
      expect(f.of(GroupPeopleFilter.company).first.value, 'Acme FM');
      expect(f.title, hasLength(4));
      expect(_json.facets(groupsMap('invite-candidates-facets.json')).title, isEmpty);
    });

    test('invite candidates', () {
      final page = _json.page(groupsMap('invite-candidates-search-requested.json'), _json.candidate);
      expect(page.items.first.name, 'Hema HiringManager');
      expect(page.items.first.standing, GroupInviteStanding.requested);
      expect(page.items.skip(1).every((c) => c.standing == GroupInviteStanding.none), isTrue);
      expect(page.items.every((c) => !c.connected), isTrue);
      final all = _json.page(groupsMap('invite-candidates.json'), _json.candidate);
      expect(all.total, 335);
      expect(all.hasNext, isTrue);
    });

    test('a held post, whole (hand-written)', () {
      final page = _json.page(groupsWritten('held-posts-one.json') as Map<String, dynamic>, _json.heldPost);
      final held = page.items.single;
      expect(held.id, 'cmx0heldpost0001myheld0001');
      expect(held.author?.name, 'Bhavna Buyer');
      expect(held.bodyHtml, startsWith('<p>We are choosing'));
      expect(held.images.single.url, 'http://api.test/uploads/held-bms-panel.jpg');
      expect(held.pollQuestion, 'Which BMS platform runs your sites?');
      expect(held.pollOptions, ['Honeywell', 'Siemens', 'Johnson Controls', 'Something else']);
      expect(held.hasPoll, isTrue);
      expect(held.fileName, isNull);
      expect(held.videos, isEmpty);
      expect(_json.page(groupsMap('held-posts.json'), _json.heldPost).items, isEmpty);
    });

    test("a held post's pictures and videos set in its body: the managers see what the group would (admin-2)", () {
      // `imageUrls` holds only the post's own pictures (`imageIds`); a video, and a picture written into the words,
      // are only in the body (the post box's `<video src="/uploads/…">`, the mobile app's inline media).
      final held = _json.heldPost(
        heldPostJson(
          'h',
          imageUrls: const ['/uploads/b.png', '/uploads/a.png'],
          bodyHtml:
              '<p>Site walk</p><p><img src="/uploads/a.png"><img src="/uploads/c.png"></p>'
              '<video src="/uploads/clip.mp4" controls></video><video src="https://cdn.test/v.mp4"></video>',
        ),
      );
      expect(
        [for (final p in held.images) p.url],
        ['http://api.test/uploads/b.png', 'http://api.test/uploads/a.png', 'http://api.test/uploads/c.png'],
        reason: "the post's own pictures first, then the body's, each once",
      );
      expect(held.videos, ['http://api.test/uploads/clip.mp4', 'https://cdn.test/v.mp4']);

      final alone = _json.heldPost(heldPostJson('v', bodyHtml: '<video src="/uploads/only.mp4" controls></video>'));
      expect(alone.videos, ['http://api.test/uploads/only.mp4']);
      expect(alone.images, isEmpty);
    });

    test('analytics: every day of the period, oldest first', () {
      final a = _json.analytics(groupsMap('analytics.json'));
      expect(a.days, 15);
      expect(a.timeZone, 'Asia/Kolkata');
      expect([a.totals.activeMembers, a.totals.newMembers, a.totals.posts, a.totals.postViews], [3, 2, 2, 10]);
      expect(a.series, hasLength(15));
      expect(a.series.first.day, DateTime(2026, 11, 19));
      expect(a.series.last.day, DateTime(2026, 12, 3));
      expect(a.series[2].figures.newMembers, 1);
      expect(_json.analytics(groupsMap('analytics-90-london.json')).timeZone, 'Europe/London');
      expect(_json.analytics(groupsMap('analytics-30-unknown-tz.json')).timeZone, 'Asia/Kolkata');
    });

    test('places: chapters, councils, then member groups', () {
      final places = [
        for (final r in groupsFixture('forum-groups-mine.json') as List) ?_json.place(r as Map<String, dynamic>),
      ];
      expect(places.first.kind, FeedGroupKind.chapter);
      expect(places.where((p) => p.kind == FeedGroupKind.council), hasLength(8));
      final groups = [
        for (final p in places)
          if (p.kind == FeedGroupKind.group) p,
      ];
      expect([for (final g in groups) (g.slug, g.isPrivate)], [(facilityHeadsSlug, true), (puneSlug, false)]);
      expect(groups.first.sitePath, '/groups/$facilityHeadsSlug');
    });

    test("the welcome note among the reader's notifications", () {
      final page = groupsWritten('notifications-welcome.json') as Map<String, dynamic>;
      final welcome = _json.welcomeIn(page, facilityHeadsSlug);
      expect(welcome?.note, startsWith('Welcome to Facility Heads Bengaluru!'));
      expect(welcome?.receivedAt, DateTime.utc(2026, 12, 3, 5, 59, 58));
      expect(_json.welcomeIn(page, puneSlug), isNull);
      expect(GroupWelcome.fromJson(welcome!.toJson())?.note, welcome.note);
    });
  });

  group('the repository: routes, queries, bodies', () {
    test('the directory, My groups, invitations and suggestions', () async {
      final api = groupsApi({
        'GET /groups': (_) => groupsFixture('groups-directory-search.json'),
        'GET /groups/mine': (_) => groupsFixture('groups-mine.json'),
        'GET /groups/invitations': (_) => groupsWritten('invitations-two.json'),
        'GET /groups/suggestions': (_) => groupsFixture('suggestions.json'),
      });
      final repo = groupsRepositoryOn(api);
      final found = await repo.directory(search: ' chiller ', page: 2);
      expect(api.last('GET /groups').query, {'page': 2, 'limit': 12, 'search': 'chiller'});
      expect(found.items, hasLength(2));
      await repo.directory();
      expect(api.last('GET /groups').query, {'page': 1, 'limit': 12});
      await repo.mine();
      expect(api.last('GET /groups/mine').query, {'page': 1, 'limit': 100});
      expect(await repo.invitations(), hasLength(2));
      expect(await repo.suggestions(), hasLength(3));
      expect(api.last('GET /groups/suggestions').query, {'limit': 6});
    });

    test('a group, and a 404 is GROUP.NOT_FOUND', () async {
      final api = groupsApi({
        'GET /groups/$facilityHeadsSlug': (_) => groupsFixture('group-owner-private.json'),
        'GET /groups/no-such-group-000000': (_) =>
            ApiReply(groupsStatus('group-not-found-404.json'), groupsFixture('group-not-found-404.json')),
        'GET /groups/gone-without-code': (_) => ApiReply(404, {'statusCode': 404, 'message': 'Not found'}),
      });
      final repo = groupsRepositoryOn(api);
      expect((await repo.group(facilityHeadsSlug)).viewer.canAdminister, isTrue);
      await expectLater(
        repo.group('no-such-group-000000'),
        throwsA(
          isA<ApiError>().having((e) => e.code, 'code', 'GROUP.NOT_FOUND').having((e) => e.statusCode, 'status', 404),
        ),
      );
      await expectLater(
        repo.group('gone-without-code'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'GROUP.NOT_FOUND')),
      );
    });

    test('the glance, and a 404 is an empty glance', () async {
      final api = groupsApi({
        'GET /groups/$facilityHeadsSlug/glance': (_) => groupsFixture('glance-outsider-private.json'),
        'GET /groups/blocked/glance': (_) => ApiReply.refusal(404, 'Group not found', code: 'GROUP.NOT_FOUND'),
      });
      final repo = groupsRepositoryOn(api);
      expect((await repo.glance(facilityHeadsSlug)).highlights, hasLength(3));
      expect((await repo.glance('blocked')).highlights, isEmpty);
    });

    test(
      "the group's posts: the forum list by groupSlug, the sort, the words; Follow from the following list",
      () async {
        final api = groupsApi({
          'GET /forum/threads': (_) => groupsFixture('forum-threads-group.json'),
          'GET /members/me/following': (_) => groupsPageJson([
            {'id': 'cmuwohhe7000gmyasu76joi1p'},
          ]),
        });
        final repo = groupsRepositoryOn(api);
        final page = await repo.posts(facilityHeadsSlug);
        expect(api.last('GET /forum/threads').query, {
          'groupSlug': facilityHeadsSlug,
          'sort': 'newest',
          'page': 1,
          'limit': 10,
        });
        expect(page.items, hasLength(3));
        expect(page.total, 3);
        final vivek = page.items.firstWhere((p) => p.author.id == 'cmuwohhe7000gmyasu76joi1p');
        expect(vivek.showFollow, isFalse);
        await repo.posts(facilityHeadsSlug, sort: GroupFeedSort.recommended, page: 2, search: ' chiller ');
        expect(api.last('GET /forum/threads').query, {
          'groupSlug': facilityHeadsSlug,
          'sort': 'top',
          'page': 2,
          'limit': 10,
          'search': 'chiller',
        });
      },
    );

    test('join with no note sends {}, with one the trimmed note; leave answers the group', () async {
      final api = groupsApi({
        'POST /groups/$facilityHeadsSlug/join': (_) => groupsWritten('join-joined.json'),
        'POST /groups/$puneSlug/join': (_) => groupsWritten('join-requested.json'),
        'POST /groups/$puneSlug/leave': (_) => groupsWritten('leave.json'),
      });
      final repo = groupsRepositoryOn(api);
      final joined = await repo.join(facilityHeadsSlug);
      expect(api.last('POST /groups/$facilityHeadsSlug/join').json, isEmpty);
      expect(joined.outcome, GroupJoinOutcome.joined);
      expect(joined.group?.viewer.status, GroupStanding.active);
      expect(joined.group?.viewer.postsHeld, isTrue);
      final asked = await repo.join(puneSlug, note: '  I run two sites.  ');
      expect(api.last('POST /groups/$puneSlug/join').json, {'note': 'I run two sites.'});
      expect(asked.outcome, GroupJoinOutcome.requested);
      expect(asked.group?.viewerStatus, GroupStanding.requested);
      await repo.join(puneSlug, note: '   ');
      expect(api.last('POST /groups/$puneSlug/join').json, isEmpty);
      final left = await repo.leave(puneSlug);
      expect(left.viewer.status, isNull);
      expect(left.viewer.canReadPosts, isTrue);
    });

    test('the bell, a pin and an unpin', () async {
      final api = groupsApi({
        'PUT /groups/$facilityHeadsSlug/notifications': (call) =>
            groupsWritten(call.json['posts'] == true ? 'bell-on.json' : 'bell-off.json'),
        'POST /groups/$puneSlug/posts/t1/pin': (_) => groupsWritten('pin.json'),
        'DELETE /groups/$puneSlug/posts/t1/pin': (_) => groupsWritten('unpin.json'),
      });
      final repo = groupsRepositoryOn(api);
      expect(await repo.setPostNotices(facilityHeadsSlug, false), isFalse);
      expect(api.last('PUT /groups/$facilityHeadsSlug/notifications').json, {'posts': false});
      expect(await repo.setPostNotices(facilityHeadsSlug, true), isTrue);
      expect(await repo.setPinned(puneSlug, 't1', true), isTrue);
      expect(await repo.setPinned(puneSlug, 't1', false), isFalse);
      expect(api.count('DELETE /groups/$puneSlug/posts/t1/pin'), 1);
    });

    test('people: status, admins=true, search, repeated filter keys; facets per list', () async {
      final api = groupsApi({
        'GET /groups/$facilityHeadsSlug/members': (_) => groupsFixture('members.json'),
        'GET /groups/$facilityHeadsSlug/members/facets': (_) => groupsFixture('members-facets.json'),
      });
      final repo = groupsRepositoryOn(api);
      await repo.people(
        facilityHeadsSlug,
        const GroupPeopleQuery(
          list: GroupPeopleList.admins,
          search: ' vi ',
          filters: {
            GroupPeopleFilter.location: ['Pune', 'Bengaluru'],
            GroupPeopleFilter.company: [],
            GroupPeopleFilter.school: ['IIT Madras, Chennai'],
          },
        ),
        page: 2,
      );
      expect(api.last('GET /groups/$facilityHeadsSlug/members').query, {
        'status': 'ACTIVE',
        'admins': 'true',
        'search': 'vi',
        'location': ['Pune', 'Bengaluru'],
        'school': ['IIT Madras, Chennai'],
        'page': 2,
        'limit': 20,
      });
      for (final (list, status) in [
        (GroupPeopleList.members, 'ACTIVE'),
        (GroupPeopleList.requests, 'REQUESTED'),
        (GroupPeopleList.invited, 'INVITED'),
        (GroupPeopleList.blocked, 'BLOCKED'),
      ]) {
        await repo.people(facilityHeadsSlug, GroupPeopleQuery(list: list));
        expect(api.last('GET /groups/$facilityHeadsSlug/members').query, {'status': status, 'page': 1, 'limit': 20});
      }
      await repo.facets(facilityHeadsSlug, list: GroupPeopleList.admins);
      expect(api.last('GET /groups/$facilityHeadsSlug/members/facets').query, {'status': 'ACTIVE', 'admins': 'true'});
      await repo.facets(facilityHeadsSlug, list: GroupPeopleList.requests);
      expect(api.last('GET /groups/$facilityHeadsSlug/members/facets').query, {'status': 'REQUESTED'});
    });

    test('inviting: candidates, facets, one invitation, its two outcomes and the limit', () async {
      var outcome = 'invite-invited.json';
      final api = groupsApi({
        'GET /groups/$facilityHeadsSlug/invite-candidates': (_) => groupsFixture('invite-candidates.json'),
        'GET /groups/$facilityHeadsSlug/invite-candidates/facets': (_) =>
            groupsFixture('invite-candidates-facets.json'),
        'POST /groups/$facilityHeadsSlug/invitations': (_) => outcome.contains('409')
            ? ApiReply(groupsStatus('written/$outcome'), groupsWritten(outcome))
            : groupsWritten(outcome),
      });
      final repo = groupsRepositoryOn(api);
      await repo.inviteCandidates(
        facilityHeadsSlug,
        search: 'hema',
        filters: {
          GroupPeopleFilter.industry: ['FM_SERVICES'],
        },
        page: 3,
      );
      expect(api.last('GET /groups/$facilityHeadsSlug/invite-candidates').query, {
        'page': 3,
        'limit': 20,
        'search': 'hema',
        'industry': ['FM_SERVICES'],
      });
      expect((await repo.inviteFacets(facilityHeadsSlug)).location, isNotEmpty);
      expect(await repo.invite(facilityHeadsSlug, 'u9'), GroupInviteOutcome.invited);
      expect(api.last('POST /groups/$facilityHeadsSlug/invitations').json, {'userId': 'u9'});
      outcome = 'invite-admitted.json';
      expect(await repo.invite(facilityHeadsSlug, 'u9'), GroupInviteOutcome.admitted);
      outcome = 'invite-limit-409.json';
      await expectLater(
        repo.invite(facilityHeadsSlug, 'u9'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'GROUP.INVITE_LIMIT')),
      );
    });

    test('managing people: approve, decline, remove (and block), unblock, a role', () async {
      const fh = facilityHeadsSlug;
      final api = groupsApi({
        'POST /groups/$fh/requests/u1/approve': (_) => groupsWritten('approve.json'),
        'POST /groups/$fh/requests/u1/decline': (_) => groupsWritten('decline.json'),
        'DELETE /groups/$fh/members/u1': (call) =>
            groupsWritten(call.query['block'] == 'true' ? 'remove-block.json' : 'remove.json'),
        'POST /groups/$fh/members/u1/unblock': (_) => groupsWritten('unblock.json'),
        'PATCH /groups/$fh/members/u1/role': (_) => groupsWritten('role.json'),
      });
      final repo = groupsRepositoryOn(api);
      await repo.approve(fh, 'u1');
      await repo.decline(fh, 'u1');
      await repo.remove(fh, 'u1');
      expect(api.last('DELETE /groups/$fh/members/u1').query, isEmpty);
      await repo.remove(fh, 'u1', block: true);
      expect(api.last('DELETE /groups/$fh/members/u1').query, {'block': 'true'});
      await repo.unblock(fh, 'u1');
      expect(await repo.setRole(fh, 'u1', GroupRole.manager), GroupRole.manager);
      expect(api.last('PATCH /groups/$fh/members/u1/role').json, {'role': 'MANAGER'});
      expect(api.calls.map((c) => c.key), [
        'POST /groups/$fh/requests/u1/approve',
        'POST /groups/$fh/requests/u1/decline',
        'DELETE /groups/$fh/members/u1',
        'DELETE /groups/$fh/members/u1',
        'POST /groups/$fh/members/u1/unblock',
        'PATCH /groups/$fh/members/u1/role',
      ]);
    });

    test('join rules: the body per approval, and NO_CRITERIA', () async {
      const fh = facilityHeadsSlug;
      final api = groupsApi({
        'PUT /groups/$fh/join-rules': (call) =>
            call.json['approval'] == 'CRITERIA' && (call.json['skills'] as List).isEmpty
            ? ApiReply(groupsStatus('written/no-criteria-400.json'), groupsWritten('no-criteria-400.json'))
            : groupsWritten('join-rules-criteria.json'),
      });
      final repo = groupsRepositoryOn(api);
      final saved = await repo.setJoinRules(
        fh,
        const GroupJoinRules(
          approval: GroupJoinApproval.criteria,
          industries: ['FM_SERVICES'],
          skills: ['hvac'],
          needsPhoto: true,
          minConnections: 10,
        ),
      );
      expect(api.last('PUT /groups/$fh/join-rules').json, {
        'approval': 'CRITERIA',
        'industries': ['FM_SERVICES'],
        'jobTitles': <String>[],
        'skills': ['hvac'],
        'needsPhoto': true,
        'minConnections': 10,
        'maxGroups': null,
      });
      expect(saved.joinApproval, GroupJoinApproval.criteria);
      expect(saved.joinRules?.jobTitles, ['facility manager', 'head of facilities']);
      expect(saved.joinRules?.minConnections, 10);
      expect(saved.joinRules?.maxGroups, isNull);
      await expectLater(
        repo.setJoinRules(fh, const GroupJoinRules(approval: GroupJoinApproval.criteria)),
        throwsA(
          isA<ApiError>().having((e) => e.code, 'code', 'GROUP.NO_CRITERIA').having((e) => e.statusCode, 's', 400),
        ),
      );
    });

    test('held posts: the page, release, reject, and a post no longer waiting', () async {
      const fh = facilityHeadsSlug;
      const t = 'cmx0heldpost0001myheld0001';
      var waiting = true;
      final api = groupsApi({
        'GET /groups/$fh/held-posts': (_) => groupsWritten('held-posts-one.json'),
        'POST /groups/$fh/held-posts/$t/release': (_) => waiting
            ? groupsWritten('release.json')
            : ApiReply(groupsStatus('written/held-not-waiting-404.json'), groupsWritten('held-not-waiting-404.json')),
        'POST /groups/$fh/held-posts/$t/reject': (_) => groupsWritten('reject.json'),
      });
      final repo = groupsRepositoryOn(api);
      expect((await repo.heldPosts(fh)).items.single.id, t);
      expect(api.last('GET /groups/$fh/held-posts').query, {'page': 1, 'limit': 50});
      await repo.release(fh, t);
      await repo.reject(fh, t);
      waiting = false;
      await expectLater(
        repo.release(fh, t),
        throwsA(
          isA<ApiError>()
              .having((e) => e.code, 'code', isNull)
              .having((e) => e.message, 'message', 'This post is not waiting for review.'),
        ),
      );
    });

    test('analytics: days and tz, tz left out when unknown', () async {
      const fh = facilityHeadsSlug;
      final api = groupsApi({'GET /groups/$fh/analytics': (_) => groupsFixture('analytics.json')});
      final repo = groupsRepositoryOn(api);
      await repo.analytics(fh, days: 30, timeZone: 'Asia/Kolkata');
      expect(api.last('GET /groups/$fh/analytics').query, {'days': 30, 'tz': 'Asia/Kolkata'});
      await repo.analytics(fh);
      expect(api.last('GET /groups/$fh/analytics').query, {'days': 15});
    });

    test('create, update (only the changes, never null), delete, upload', () async {
      final api = groupsApi({
        'POST /groups': (_) => ApiReply(groupsStatus('written/create.json'), groupsWritten('create.json')),
        'PATCH /groups/$facilityHeadsSlug': (_) => groupsWritten('update.json'),
        'DELETE /groups/$facilityHeadsSlug': (_) => groupsWritten('delete.json'),
        'POST /uploads': (_) => ApiReply(groupsStatus('written/upload.json'), groupsWritten('upload.json')),
      });
      final repo = groupsRepositoryOn(api);
      final made = await repo.create(
        const GroupDraft(
          name: ' Chennai  Facility Leads ',
          description: ' Facility leads across Chennai. ',
          location: 'Chennai, Tamil Nadu',
          logoPath: '/uploads/3f0a9c2b7d1e4a5b9c8d7e6f.png',
          industries: ['FM_SERVICES'],
          topics: ['#Audits'],
        ),
      );
      expect(api.last('POST /groups').json, {
        'name': 'Chennai Facility Leads',
        'description': 'Facility leads across Chennai.',
        'visibility': 'PUBLIC',
        'listed': true,
        'postApproval': true,
        'memberInvites': true,
        'industries': ['FM_SERVICES'],
        'topics': ['audits'],
        'location': 'Chennai, Tamil Nadu',
        'logoUrl': '/uploads/3f0a9c2b7d1e4a5b9c8d7e6f.png',
      });
      expect(made.viewer.canAdminister, isTrue);
      expect(made.viewerRole, GroupRole.owner);
      final before = _detail('group-owner-private.json');
      final saved = await repo.update(before.slug, {'location': 'Bengaluru, Karnataka', 'rules': ''});
      expect(api.last('PATCH /groups/$facilityHeadsSlug').json, {'location': 'Bengaluru, Karnataka', 'rules': ''});
      expect(saved.location, 'Bengaluru, Karnataka');
      await repo.delete(facilityHeadsSlug);
      expect(api.count('DELETE /groups/$facilityHeadsSlug'), 1);
      final path = await repo.uploadPicture(
        Uint8List.fromList([137, 80, 78, 71]),
        'logo.png',
        GroupPicturePurpose.logo,
      );
      expect(path, '/uploads/3f0a9c2b7d1e4a5b9c8d7e6f.png');
      final upload = api.last('POST /uploads');
      expect(upload.query, {'purpose': 'group-logo'});
      expect(upload.body, isA<FormData>());
      final form = upload.body! as FormData;
      expect(form.files.single.key, 'file');
      expect(form.files.single.value.filename, 'logo.png');
      expect(form.files.single.value.contentType.toString(), 'image/png');
    });

    test('places, job titles, cities and the welcome notice', () async {
      final api = groupsApi({
        'GET /forum/groups/mine': (_) => groupsFixture('forum-groups-mine.json'),
        'GET /job-titles': (_) => [
          {'id': 'j1', 'name': 'Facility Manager', 'active': true},
          {'id': 'j2', 'name': 'Retired title', 'active': false},
        ],
        'GET /locations/cities': (_) => [
          {
            'id': 'c1',
            'name': 'Pune',
            'state': {'name': 'Maharashtra'},
          },
        ],
        'GET /notifications': (_) => groupsWritten('notifications-welcome.json'),
      });
      final repo = groupsRepositoryOn(api);
      expect((await repo.places()).where((p) => p.kind == FeedGroupKind.group), hasLength(2));
      expect(await repo.jobTitles(), ['Facility Manager']);
      expect((await repo.cities()).single.label, 'Pune, Maharashtra');
      final note = await repo.welcomeNotice(facilityHeadsSlug);
      expect(api.last('GET /notifications').query, {'page': 1, 'limit': 20});
      expect(note?.note, startsWith('Welcome to Facility Heads Bengaluru!'));
      expect(await repo.welcomeNotice(puneSlug), isNull);
    });

    test('a refusal is the API sentence with its code', () async {
      final api = groupsApi({
        'POST /groups/$puneSlug/join': (_) =>
            ApiReply(groupsStatus('written/join-limit-409.json'), groupsWritten('join-limit-409.json')),
        'POST /groups/$facilityHeadsSlug/leave': (_) =>
            ApiReply(groupsStatus('written/last-owner-409.json'), groupsWritten('last-owner-409.json')),
      });
      final repo = groupsRepositoryOn(api);
      await expectLater(
        repo.join(puneSlug),
        throwsA(
          isA<ApiError>()
              .having((e) => e.code, 'code', 'GROUP.JOINED_LIMIT')
              .having((e) => e.message, 'message', startsWith('You belong to 100 groups')),
        ),
      );
      await expectLater(
        repo.leave(facilityHeadsSlug),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'GROUP.LAST_OWNER')),
      );
    });
  });

  group('the create form and the join rules', () {
    final before = _detail('group-owner-private.json');

    test('an edit sends only what changed, never null, never the type', () {
      final draft = GroupDraft.of(before);
      expect(draft.changesFrom(before), isEmpty);
      final changed = draft.copyWith(
        name: 'Facility  Heads   Bengaluru',
        description: before.description,
        location: '',
        rules: 'New rules.',
        visibility: GroupVisibility.public,
        listed: false,
        postApproval: false,
        industries: ['FM_SERVICES', 'DATA_CENTRE'],
        topics: ['HVAC', '#audits'],
        coverPath: '/uploads/new-cover.png',
      );
      final changes = changed.changesFrom(before);
      expect(changes, {
        'rules': 'New rules.',
        'location': '',
        'coverUrl': '/uploads/new-cover.png',
        'listed': false,
        'postApproval': false,
        'industries': ['FM_SERVICES', 'DATA_CENTRE'],
      });
      // Never null: the body's type holds no null (`Map<String, Object>`); and never the type.
      expect(changes.containsKey('visibility'), isFalse);
      // A removed picture is '' (null would answer 500).
      final withLogo = _json.detail({...groupsMap('group-owner-private.json'), 'logoUrl': '/uploads/logo.png'});
      expect(GroupDraft.of(withLogo).copyWith(clearLogo: true).changesFrom(withLogo), {'logoUrl': ''});
      // A public group is always listed: `listed` never goes for it.
      final public = _detail('group-owner-public.json');
      expect(GroupDraft.of(public).copyWith(listed: false).changesFrom(public), isEmpty);
    });

    test('a new group: blank optional fields left out, a private group may be unlisted', () {
      final body = const GroupDraft(
        name: 'Night Shift',
        description: 'Night shift engineers.',
        rules: '  ',
        visibility: GroupVisibility.private,
        listed: false,
        postApproval: false,
        memberInvites: false,
        topics: ['a', 'b', 'c', 'd', 'e', 'f'],
      ).toCreateJson();
      expect(body, {
        'name': 'Night Shift',
        'description': 'Night shift engineers.',
        'visibility': 'PRIVATE',
        'listed': false,
        'postApproval': false,
        'memberInvites': false,
        'industries': <String>[],
        'topics': ['a', 'b', 'c', 'd', 'e'],
      });
      expect(const GroupDraft(name: 'Open', description: 'x', listed: false).toCreateJson()['listed'], isTrue);
    });

    test('the join rules body: ADMIN alone, ANYONE with limits, CRITERIA with both', () {
      const rules = GroupJoinRules(
        approval: GroupJoinApproval.admin,
        industries: ['FM_SERVICES'],
        jobTitles: ['manager'],
        skills: ['hvac'],
        needsPhoto: true,
        minConnections: 10,
        maxGroups: 20,
      );
      expect(rules.toJson(), {'approval': 'ADMIN'});
      expect(
        GroupJoinRules(
          approval: GroupJoinApproval.anyone,
          industries: rules.industries,
          needsPhoto: true,
          minConnections: null,
          maxGroups: 20,
        ).toJson(),
        {'approval': 'ANYONE', 'needsPhoto': true, 'minConnections': null, 'maxGroups': 20},
      );
      expect(
        GroupJoinRules(
          approval: GroupJoinApproval.criteria,
          industries: rules.industries,
          jobTitles: rules.jobTitles,
          skills: rules.skills,
          minConnections: 10,
        ).toJson(),
        {
          'approval': 'CRITERIA',
          'industries': ['FM_SERVICES'],
          'jobTitles': ['manager'],
          'skills': ['hvac'],
          'needsPhoto': false,
          'minConnections': 10,
          'maxGroups': null,
        },
      );
    });

    test('the enumerations', () {
      expect(
        [for (final r in GroupRole.values) (r.api, r.rank, r.label)],
        [('OWNER', 3, 'Owner'), ('MANAGER', 2, 'Manager'), ('MEMBER', 1, 'Member')],
      );
      expect(
        [for (final f in GroupPeopleFilter.values) (f.key, f.label)],
        [('location', 'Locations'), ('company', 'Current company'), ('industry', 'Industry'), ('school', 'School')],
      );
      expect([GroupFeedSort.all.api, GroupFeedSort.recommended.api], ['newest', 'top']);
      expect([GroupPicturePurpose.cover.purpose, GroupPicturePurpose.logo.purpose], ['group-cover', 'group-logo']);
      expect(GroupManageSection.fromTab('pending'), GroupManageSection.pending);
      expect(GroupManageSection.fromTab('nope'), isNull);
      expect(GroupLegacyTab.fromTab('manage'), GroupLegacyTab.manage);
      expect(GroupLegacyTab.fromTab('posts'), isNull);
      expect(GroupsTab.fromTab('invitations'), GroupsTab.mine);
      expect(GroupsTab.fromTab('discover'), GroupsTab.discover);
      expect(GroupStanding.fromApi('BLOCKED'), GroupStanding.blocked);
      expect(GroupStanding.fromApi(null), isNull);
    });
  });

  group('the demo (FEED_SOURCE=demo)', () {
    test('seven groups, one in each standing; every write changes the world', () async {
      final demo = DemoGroupsRepository(now: DateTime(2026, 12, 3, 12));
      final mine = await demo.mine();
      expect(
        {for (final g in mine.items) g.slug: g.viewerStatus},
        {
          'facility-heads-bengaluru': GroupStanding.active,
          'pune-site-heads': GroupStanding.active,
          'soft-services-forum': GroupStanding.requested,
        },
      );
      expect((await demo.invitations()).single.group.slug, 'ifm-contracts');
      expect([for (final s in await demo.suggestions()) s.slug], ['chiller-plant-operators', 'net-zero-buildings']);
      final pune = await demo.group('pune-site-heads');
      expect(pune.id, 'demo-pune');
      expect(pune.memberCount, 214);
      final posts = await demo.posts('pune-site-heads');
      expect(posts.items, hasLength(6));
      expect(posts.items.first.groupPinned, isTrue);
      expect(posts.items.where((p) => p.group?.authorIsAdmin == true), isNotEmpty);
      // Joining a group that admits at once, then its welcome note.
      final joined = await demo.join('chiller-plant-operators');
      expect(joined.outcome, GroupJoinOutcome.joined);
      expect((await demo.welcomeNotice('chiller-plant-operators'))?.note, DemoGroupsRepository.chillerWelcome);
      expect((await demo.join('net-zero-buildings')).outcome, GroupJoinOutcome.requested);
      expect((await demo.posts('net-zero-buildings')).items, isEmpty);
      // The owner: waiting counts, a held post, and the last owner may not leave.
      final heads = await demo.group('facility-heads-bengaluru');
      expect(heads.waiting?.requests, 2);
      expect(heads.waiting?.heldPosts, 1);
      expect(heads.activity?.earned, isTrue);
      expect((await demo.heldPosts('facility-heads-bengaluru')).items.single.hasPoll, isTrue);
      await expectLater(
        demo.leave('facility-heads-bengaluru'),
        throwsA(isA<ApiError>().having((e) => e.code, 'c', 'GROUP.LAST_OWNER')),
      );
      // The owner's invite list: two connections first, one who asked to join, one already invited (§3.4).
      final candidates = (await demo.inviteCandidates('facility-heads-bengaluru')).items;
      expect(
        [for (final c in candidates.take(2)) (c.name, c.connected)],
        [('Meera Pillai', true), ('Sameer Joshi', true)],
      );
      expect(candidates.skip(2).any((c) => c.connected), isFalse);
      expect(
        [
          for (final c in candidates)
            if (c.standing != GroupInviteStanding.none) (c.name, c.standing),
        ],
        [('Arjun Nair', GroupInviteStanding.requested), ('Rohan Gupta', GroupInviteStanding.invited)],
      );
      // Two of Pune's six posts are by those who run it.
      final puneAdmins = [
        for (final p in (await demo.posts('pune-site-heads')).items)
          if (p.group?.authorIsAdmin == true) p.id,
      ];
      expect(puneAdmins, hasLength(2));
      final requests = await demo.people(
        'facility-heads-bengaluru',
        const GroupPeopleQuery(list: GroupPeopleList.requests),
      );
      await demo.approve('facility-heads-bengaluru', requests.items.first.id);
      expect((await demo.group('facility-heads-bengaluru')).waiting?.requests, 1);
      await expectLater(demo.group('nope'), throwsA(isA<ApiError>().having((e) => e.code, 'c', 'GROUP.NOT_FOUND')));
      expect(DemoGroupsRepository.tips.of('pune-site-heads').welcome?.note, DemoGroupsRepository.puneWelcome);
    });
  });

  group('settlement S5: every hand-written sample against the captured sample of the same DTO', () {
    final written =
        Directory(
            'test/fixtures/groups/written',
          ).listSync().whereType<File>().map((f) => f.uri.pathSegments.last).where((n) => n.endsWith('.json')).toList()
          ..sort();

    test('the check itself: a stray key, a missing key and a stray nested key all fail', () {
      final samples = [
        {
          'id': 'a',
          'name': 'A',
          'owner': {'id': 'p', 'firstName': 'P'},
          'waiting': null,
        },
        {
          'id': 'b',
          'name': 'B',
          'owner': {'id': 'q', 'firstName': 'Q'},
          'waiting': {'requests': 1},
        },
      ];
      expectShapeOf({'id': 'c', 'name': 'C', 'owner': null, 'waiting': null}, samples, at: 'ok');
      expect(
        () => expectShapeOf({'id': 'c', 'name': 'C', 'owner': null, 'waiting': null, 'extra': 1}, samples, at: 's'),
        throwsA(isA<TestFailure>()),
      );
      expect(
        () => expectShapeOf({'id': 'c', 'owner': null, 'waiting': null}, samples, at: 'm'),
        throwsA(isA<TestFailure>()),
      );
      expect(
        () => expectShapeOf(
          {
            'id': 'c',
            'name': 'C',
            'owner': {'id': 'r', 'firstName': 'R', 'nickname': 'X'},
            'waiting': null,
          },
          samples,
          at: 'n',
        ),
        throwsA(isA<TestFailure>()),
      );
    });

    test('the list is the contract’s (GROUPS.md §3.5)', () {
      expect(written, [
        'approve.json',
        'bell-off.json',
        'bell-on.json',
        'create.json',
        'decline.json',
        'delete.json',
        'forum-threads-group-held.json',
        'group-invited-private.json',
        'group-unlisted-outsider.json',
        'group-welcome-note-manager.json',
        'held-not-waiting-404.json',
        'held-posts-one.json',
        'invitations-two.json',
        'invite-admitted.json',
        'invite-invited.json',
        'invite-limit-409.json',
        'join-joined.json',
        'join-limit-409.json',
        'join-requested.json',
        'join-rules-criteria.json',
        'last-owner-409.json',
        'leave.json',
        'no-criteria-400.json',
        'notifications-welcome.json',
        'pin.json',
        'reject.json',
        'release.json',
        'remove-block.json',
        'remove.json',
        'role.json',
        'unblock.json',
        'unpin.json',
        'update.json',
        'upload.json',
      ]);
    });

    test('each says it was written by hand, and from which section', () {
      for (final name in written) {
        final request = groupsSample('written/$name')['_request'] as Map;
        expect(request['source'], startsWith('hand-written from api_contract.md §'), reason: name);
        expect(request['method'], isA<String>(), reason: name);
        expect(request['path'], startsWith('/api/v1/'), reason: name);
        expect(request['status'], isA<int>(), reason: name);
      }
    });

    // The captured samples of each DTO.
    final groupDtos = [
      for (final f in [
        'group-owner-private.json',
        'group-manager-private.json',
        'group-member-private-postsheld.json',
        'group-member-public.json',
        'group-owner-public.json',
        'group-requested-private.json',
        'group-requested-public.json',
        'group-outsider-private.json',
        'group-outsider-public.json',
        'group-signedout-private.json',
        'group-signedout-public.json',
        'group-staff-private.json',
      ])
        groupsFixture(f),
    ];
    final cards = [
      for (final f in [
        'groups-mine.json',
        'groups-mine-owner-manager.json',
        'groups-directory-member.json',
        'groups-directory-signedout.json',
        'groups-directory-search.json',
      ])
        ...(groupsMap(f)['data'] as List),
    ];
    final people = [for (final g in groupDtos) (g as Map)['owner']];
    final feedCards = [
      for (final f in [
        'forum-threads-group.json',
        'forum-threads-group-public-owner.json',
        'forum-threads-group-public-signedout.json',
        'forum-threads-group-top.json',
        'forum-threads-group-search.json',
      ])
        ...(groupsMap(f)['data'] as List),
    ];
    final pages = [
      groupsFixture('held-posts.json'),
      groupsFixture('members.json'),
      groupsFixture('forum-threads-group.json'),
    ];
    final codedRefusals = [
      groupsFixture('group-not-found-404.json'),
      groupsFixture('members-outsider-403.json'),
      groupsFixture('held-posts-member-403.json'),
      groupsFixture('analytics-member-403.json'),
    ];
    final uncodedRefusals = [groupsFixture('analytics-days7-400.json')];

    test('a group page (GroupDto)', () {
      for (final name in [
        'leave.json',
        'join-rules-criteria.json',
        'create.json',
        'update.json',
        'group-invited-private.json',
        'group-unlisted-outsider.json',
        'group-welcome-note-manager.json',
      ]) {
        expectShapeOf(groupsWritten(name), groupDtos, at: name);
      }
      for (final name in ['join-joined.json', 'join-requested.json']) {
        final body = groupsWritten(name) as Map;
        expect(body.keys.toSet(), {'outcome', 'group'}, reason: name);
        expectShapeOf(body['group'], groupDtos, at: '$name.group');
      }
    });

    test('an invitation (its card and its inviter)', () {
      for (final invitation in groupsWritten('invitations-two.json') as List) {
        final row = invitation as Map;
        expect(row.keys.toSet(), {'group', 'invitedBy', 'invitedAt', 'needsApproval'});
        expectShapeOf(row['group'], cards, at: 'invitations-two.group');
        expectShapeOf(row['invitedBy'], people, at: 'invitations-two.invitedBy');
      }
    });

    test("the author's held post among the group's cards", () {
      expectShapeOf(
        groupsWritten('forum-threads-group-held.json'),
        [
          for (final f in ['forum-threads-group.json', 'forum-threads-group-public-owner.json']) groupsFixture(f),
        ],
        at: 'forum-threads-group-held',
        // Only ever sent to the post's author (API §5.3), so no capture holds it.
        extra: {r'forum-threads-group-held.data[].heldForGroup'},
      );
      for (final row in (groupsWritten('forum-threads-group-held.json') as Map)['data'] as List) {
        expectShapeOf(row, feedCards, at: 'card', extra: {r'card.heldForGroup'});
      }
    });

    test('a page of held posts, and the notifications page', () {
      final held = groupsWritten('held-posts-one.json') as Map;
      expectShapeOf({'data': const [], 'meta': held['meta']}, pages, at: 'held-posts-one');
      for (final row in held['data'] as List) {
        expect((row as Map).keys.toSet(), {
          'id',
          'slug',
          'title',
          'excerpt',
          'author',
          'createdAt',
          'bodyHtml',
          'imageUrls',
          'fileName',
          'poll',
        });
        expectShapeOf(row['author'], people, at: 'held-posts-one.author');
      }
      final notices = groupsWritten('notifications-welcome.json') as Map;
      expectShapeOf({'data': const [], 'meta': notices['meta']}, pages, at: 'notifications-welcome');
    });

    test('refusals', () {
      for (final name in [
        'join-limit-409.json',
        'last-owner-409.json',
        'invite-limit-409.json',
        'no-criteria-400.json',
      ]) {
        expectShapeOf(groupsWritten(name), codedRefusals, at: name);
        expect((groupsWritten(name) as Map)['code'], startsWith('GROUP.'), reason: name);
        expect((groupsWritten(name) as Map)['statusCode'], groupsStatus('written/$name'), reason: name);
      }
      expectShapeOf(groupsWritten('held-not-waiting-404.json'), uncodedRefusals, at: 'held-not-waiting-404.json');
      expect((groupsWritten('held-not-waiting-404.json') as Map).containsKey('code'), isFalse);
    });

    test('the write answers, as the controllers send them (no capture: writes were not made)', () {
      final answers = {
        'approve.json': {'approved'},
        'decline.json': {'declined'},
        'remove.json': {'removed', 'blocked'},
        'remove-block.json': {'removed', 'blocked'},
        'unblock.json': {'unblocked'},
        'role.json': {'role'},
        'pin.json': {'pinned'},
        'unpin.json': {'pinned'},
        'bell-on.json': {'posts'},
        'bell-off.json': {'posts'},
        'release.json': {'released'},
        'reject.json': {'rejected'},
        'delete.json': {'removed'},
        'invite-invited.json': {'outcome'},
        'invite-admitted.json': {'outcome'},
        'upload.json': {'url', 'name', 'size', 'mimeType'},
      };
      for (final MapEntry(key: name, value: keys) in answers.entries) {
        expect((groupsWritten(name) as Map).keys.toSet(), keys, reason: name);
      }
    });
  });
}

/// Holds [written] to [samples] (captured answers of the same DTO, settlement S5): every key [written] has is among
/// the samples' keys (or named in [extra], a key no capture can hold, with its reason at the call), and every key all
/// the samples send is in [written]. Nested objects and lists of objects are held to the samples' values at the same
/// key; a place where every sample is null (a manager-only field to an outsider) holds nothing.
void expectShapeOf(Object? written, List<Object?> samples, {required String at, Set<String> extra = const {}}) {
  if (written is List) {
    final rows = [
      for (final s in samples)
        if (s is List) ...s,
    ];
    for (final w in written) {
      expectShapeOf(w, rows, at: '$at[]', extra: extra);
    }
    return;
  }
  if (written is! Map) return;
  final maps = samples.whereType<Map>().toList();
  if (maps.isEmpty) return;
  final union = {for (final m in maps) ...m.keys};
  final always = maps.map((m) => m.keys.toSet()).reduce((a, b) => a.intersection(b));
  for (final key in written.keys) {
    expect(union.contains(key) || extra.contains('$at.$key'), isTrue, reason: '$at.$key is in no captured sample');
  }
  for (final key in always) {
    expect(written.containsKey(key), isTrue, reason: '$at.$key is sent by every captured sample');
  }
  for (final key in written.keys) {
    expectShapeOf(written[key], [for (final m in maps) m[key]], at: '$at.$key', extra: extra);
  }
}
