// A member's page, read (B4, 11 Dec 2026): the profile is drawn the moment it is read, before the discussions, and
// what the opener hands over (`MemberPreview`) is drawn only while the page is read, and only on its own member's page.
import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/account/account_models.dart';
import 'package:icr_mobile/features/account/demo_account_repository.dart';
import 'package:icr_mobile/features/account/members/member_preview.dart';
import 'package:icr_mobile/features/account/members/member_profile_controller.dart';

/// The sample repository, with each read of the discussions held until the test lets it go.
class _PostsOnHold extends DemoAccountRepository {
  final held = <Completer<List<ForumPost>>>[];

  @override
  Future<List<ForumPost>> memberPosts(String userId, {int limit = 5}) {
    calls.add('memberPosts:$userId');
    final read = Completer<List<ForumPost>>();
    held.add(read);
    return read.future;
  }
}

void main() {
  /// The signed-in person, as `GET /users/me/profile` answers.
  const me = MyProfile(
    id: 'me',
    email: 'mary@example.com',
    firstName: 'Mary Ann',
    lastName: 'Smith',
    role: 'PROFESSIONAL',
    profileSlug: 'mary-ann-smith',
    designation: 'Facilities Manager',
    jobTitle: 'Site Lead',
    avatarUrl: '/uploads/mary.jpg',
    coverImage: 'skyline',
    hasResume: true,
    location: 'Pune, Maharashtra',
    yearsExperience: 9,
  );

  /// Their own page, as `GET /members/me` answers it: the page's words, which are what it shows once read.
  const ownPage = MemberProfile(
    id: 'me',
    firstName: 'Mary Ann',
    lastName: 'Smith',
    profileSlug: 'mary-ann-smith',
    headline: 'Head of Facilities',
    isOwner: true,
    signedIn: true,
  );

  const asha = MemberProfile(
    id: 'm-asha',
    firstName: 'Asha',
    lastName: 'Verma',
    profileSlug: 'asha-verma',
    signedIn: true,
  );

  DemoAccountRepository repoWith(MemberProfile m) => DemoAccountRepository()
    ..members = {m.id: m}
    ..posts = {m.id: demoPosts};

  group('reading the page', () {
    test('the profile is drawn before the discussions answer, and they fill in after', () async {
      final repo = _PostsOnHold()..members = {asha.id: asha};
      final c = MemberProfileController(repo, 'm-asha');
      addTearDown(c.dispose);
      var told = 0;
      c.addListener(() => told++);

      final done = c.load();
      expect(c.loading, isTrue);
      expect(told, 1, reason: 'once, as the read starts');

      await Future<void>.delayed(Duration.zero);
      expect(repo.calls, ['member:m-asha', 'memberPosts:m-asha']);
      expect(c.member?.fullName, 'Asha Verma');
      expect(c.loading, isFalse, reason: 'the page does not wait for the discussions');
      expect(told, 2, reason: 'the page is told the moment the profile is read');
      expect(c.posts, isEmpty);

      repo.held.single.complete(demoPosts);
      await done;
      expect(c.posts.map((p) => p.id), ['post-1']);
      expect(told, 3, reason: 'and again when the discussions are in');
    });

    test('the discussions failing leaves the page drawn and says so', () async {
      final repo = repoWith(asha)..failures['memberPosts'] = ApiError('x', statusCode: 500);
      final c = MemberProfileController(repo, 'm-asha');
      addTearDown(c.dispose);
      await c.load();
      expect(c.member?.fullName, 'Asha Verma');
      expect(c.loadError, isNull);
      expect(c.postsFailed, isTrue);
    });

    test('a pull to refresh keeps the page up and finishes only once both reads are back', () async {
      final repo = _PostsOnHold()..members = {asha.id: asha};
      final c = MemberProfileController(repo, 'm-asha');
      addTearDown(c.dispose);
      final first = c.load();
      await Future<void>.delayed(Duration.zero);
      repo.held.last.complete(const []);
      await first;

      var finished = false;
      final refresh = c.load(refresh: true).then((_) => finished = true);
      expect(c.loading, isFalse, reason: 'the page stays up while it is read again');
      await Future<void>.delayed(Duration.zero);
      expect(repo.count('member'), 2);
      expect(repo.count('memberPosts'), 2);
      expect(finished, isFalse, reason: "the pull's spinner waits for the discussions too");
      repo.held.last.complete(demoPosts);
      await refresh;
      expect(finished, isTrue);
      expect(c.posts, isNotEmpty);
    });
  });

  group('what the opener hands over', () {
    test(
      'is served while the page is read, for its own id or its slug in any case, and dropped once it is read',
      () async {
        for (final key in ['me', 'Mary-Ann-Smith']) {
          final c = MemberProfileController(repoWith(ownPage), key, preview: MemberPreview.mine(me));
          expect(c.preview?.name, 'Mary Ann Smith', reason: 'opened as $key');
          final done = c.load();
          expect(c.preview?.name, 'Mary Ann Smith', reason: 'while the page is read');
          await done;
          expect(c.preview, isNull, reason: 'the page itself is drawn now');
          expect(c.member?.headline, 'Head of Facilities', reason: "the page's own words, nothing of the preview kept");
          c.dispose();
        }
      },
    );

    test("another member's is never used", () {
      for (final key in ['m-asha', 'asha-verma']) {
        final c = MemberProfileController(repoWith(asha), key, preview: MemberPreview.mine(me));
        expect(c.preview, isNull, reason: 'opened as $key');
        c.dispose();
      }
    });

    test('a failed read drops it, and Try Again does not bring it back', () async {
      final repo = DemoAccountRepository()..members = {};
      final c = MemberProfileController(repo, 'me', preview: MemberPreview.mine(me));
      addTearDown(c.dispose);
      expect(c.preview, isNotNull);

      await c.load();
      expect(c.loading, isFalse);
      expect(c.loadStatus, 404);
      expect(c.preview, isNull);

      repo.members = {ownPage.id: ownPage};
      final retry = c.load();
      expect(c.loading, isTrue);
      expect(c.preview, isNull, reason: 'Try Again reads the page with its outline, not the preview');
      await retry;
      expect(c.member?.fullName, 'Mary Ann Smith');
      expect(c.preview, isNull);
    });
  });

  group('MemberPreview.mine', () {
    test("names me as my public page does, with my headline, picture, cover, place and years, as my own page", () {
      final p = MemberPreview.mine(me);
      expect(p.id, 'me');
      expect(p.slug, 'mary-ann-smith');
      expect(p.name, 'Mary Ann Smith');
      expect(p.initials, 'MS');
      expect((p.name, p.initials), (ownPage.fullName, ownPage.initials), reason: "the public page's own rule");
      expect(p.headline, 'Facilities Manager', reason: 'the designation first, as the API words the headline');
      expect(p.avatarUrl, '/uploads/mary.jpg');
      expect(p.coverImage, 'skyline');
      expect(p.place, 'Pune, Maharashtra');
      expect(p.yearsExperience, 9);
      expect(p.isOwner, isTrue);
      expect(p.matches('me'), isTrue);
      expect(p.matches('MARY-ANN-SMITH'), isTrue);
      expect(p.matches('m-asha'), isFalse);
    });

    test('with no designation the headline is the résumé title', () {
      const titled = MyProfile(
        id: 'me',
        email: 'mary@example.com',
        firstName: 'Mary',
        lastName: 'Smith',
        role: 'PROFESSIONAL',
        jobTitle: 'Site Lead',
        hasResume: true,
      );
      expect(MemberPreview.mine(titled).headline, 'Site Lead');
      expect(MemberPreview.mine(titled).slug, isNull);
      expect(MemberPreview.mine(titled).matches('me'), isTrue);
    });

    test("with no name it is 'ICR member', as the public page says, never the email", () {
      const nameless = MyProfile(
        id: 'me',
        email: 'someone@example.com',
        firstName: '',
        lastName: '',
        role: 'PROFESSIONAL',
      );
      final p = MemberPreview.mine(nameless);
      expect(p.name, 'ICR member');
      expect(p.initials, '?');
      expect(nameless.fullName, 'someone@example.com', reason: 'which is why MyProfile.fullName is not used');
      expect(nameless.initials, 'S');
    });
  });
}
