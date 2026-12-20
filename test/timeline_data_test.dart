// The Home timeline's data: every field of the live samples (`test/fixtures/timeline/`, the local API on the LinkedIn
// pass) mapped onto the app's models, a card from portal `main` (dev.icr.org.in) without the LinkedIn-pass fields,
// the reasons' line above a post, and the requests the timeline's source sends.
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/feed/feed_models.dart';
import 'package:icr_mobile/features/feed/forum_json.dart';
import 'package:icr_mobile/features/forum/forum_models.dart' show ForumAttachment, ReportReason;
import 'package:icr_mobile/features/timeline/data/demo_timeline_repository.dart';
import 'package:icr_mobile/features/timeline/data/timeline_models.dart';
import 'package:icr_mobile/features/timeline/timeline_controller.dart';

import 'helpers/feed_fixtures.dart';

const _base = 'http://api.test/api/v1';
const _json = ForumJson(apiBase: _base, viewerId: timelineViewerId);

List<Map<String, dynamic>> _items(String file) =>
    ((timelineFixture(file) as Map<String, dynamic>)['data'] as List).cast<Map<String, dynamic>>();

Map<String, dynamic> _reason(String source, [Map<String, Object?> facts = const {}]) => {
  'source': source,
  'actor': null,
  'action': null,
  'topic': null,
  'group': null,
  'inGroup': false,
  'degree': null,
  'mutualCount': 0,
  'reaction': null,
  'followedBy': null,
  ...facts,
};

Map<String, Object?> _person(String id, String name, {String? avatar}) {
  final parts = name.split(' ');
  return {'id': id, 'firstName': parts.first, 'lastName': parts.skip(1).join(' '), 'avatarUrl': avatar};
}

void main() {
  group('the live timeline sample (timeline-top.json)', () {
    final items = _items('timeline-top.json');
    final posts = [for (final row in items) _json.post(row)];

    test('reads every item, in the server order, with its reason', () {
      expect(posts.map((p) => p.id), [for (final row in items) row['id']]);
      expect(posts.map((p) => p.reason?.source), [
        TimelineSource.group,
        TimelineSource.own,
        TimelineSource.connection,
        TimelineSource.own,
        TimelineSource.connection,
        TimelineSource.recommended,
        TimelineSource.group,
        TimelineSource.group,
        TimelineSource.connection,
        TimelineSource.network,
      ]);
    });

    test('an article post: no title of its own, no words, the article from the record', () {
      final p = posts[0];
      expect(p.kind, ThreadKind.post);
      expect(p.hasTitle, isFalse, reason: 'a POST never draws its title');
      expect(p.bodyHtml, '', reason: 'a wordless post sends an empty postHtml');
      expect(p.body, '');
      expect(p.hasWholeText, isTrue);
      final article = p.article!;
      expect(article.id, 'cmwycaq2p002smyk0fzmjjmq9');
      expect(article.slug, 'beyond-generative-ai-the-rise-of-agentic-ai-in-software-development');
      expect(article.title, startsWith('🚀 Beyond Generative AI'));
      expect(article.excerpt, startsWith('Artificial Intelligence is evolving'));
      expect(article.cover?.url, 'http://api.test/uploads/2e7de7b6ab1bae875d9b5a93.jpg');
      expect(article.readMinutes, 1);
      expect(article.sitePath, '/blogs/beyond-generative-ai-the-rise-of-agentic-ai-in-software-development');
      expect(p.reason!.group, 'Corporate & Commercial Real Estate Council');
      expect(p.reason!.inGroup, isFalse);
      expect(p.reason!.contextLine, isNull, reason: 'a GROUP post has no line above it');
      expect(p.reactionCounts, {ReactionKind.like: 1});
      expect(p.audience, PostAudience.anyone);
      expect(p.repostable, isTrue);
    });

    test("the reader's own group post: its words, its group and its impressions", () {
      final p = posts[1];
      expect(p.author.id, timelineViewerId);
      expect(p.impressions, 58);
      expect(p.bodyHtml, contains('the O&amp;M manuals'));
      expect(p.body, contains('the O&M manuals'), reason: 'the plain words decode the entities');
      expect(p.title, endsWith('…'));
      final group = p.group!;
      expect(group.kind, FeedGroupKind.group);
      expect(group.id, 'cmwuf3m0m004smygkpjcy1pc5');
      expect(group.name, 'Pune Site Heads (preview)');
      expect(group.isPrivate, isFalse);
      expect(group.sitePath, '/groups/pune-site-heads-preview-49f38b');
      expect(p.showFollow, isFalse, reason: "the reader's own post offers no Follow");
      expect(contextLineOf(p, viewerId: timelineViewerId), isNull);
    });

    test('a question from a connection: title over the excerpt, its latest comment', () {
      final p = posts[2];
      expect(p.kind, ThreadKind.question);
      expect(p.hasTitle, isTrue);
      expect(p.title, 'Which controllers can a Niagara supervisor take over without a rewrite?');
      expect(p.bodyHtml, isNull, reason: 'only a POST carries postHtml');
      expect(p.body, startsWith('We run a mix of three controller brands'));
      expect(p.tags, ['#niagara', '#bacnet']);
      expect(p.categoryKey, 'TECHNOLOGY_INNOVATION');
      expect(p.subcategoryKey, 'BUILDING_MANAGEMENT_SYSTEMS');
      expect(p.reason!.degree, 1);
      final latest = p.latestReply!;
      expect(latest.id, 'design-forums-thread-bharat-q-reply-b3');
      expect(latest.author.name, 'Sanjay Kulkarni');
      expect(latest.author.photo?.url, 'http://api.test/uploads/seed-avatar-male-14.jpg');
      expect(latest.excerpt, 'Put the router firmware versions in the handover pack too.');
    });

    test('a post in a private group is never offered for reposting', () {
      final p = posts[3];
      expect(p.group!.isPrivate, isTrue);
      expect(p.audience, PostAudience.anyone);
      expect(p.repostable, isFalse);
      expect(p.impressions, 21);
    });

    test('a document under the words', () {
      final file = posts[4].file!;
      expect(file.uploadId, 'b1ea5da194d4dbd980766360.pdf');
      expect(file.fileName, 'audit-checklist.pdf');
      expect(file.fileSize, 299);
      expect(file.url, 'http://api.test/uploads/b1ea5da194d4dbd980766360.pdf');
      expect(file.name, 'audit-checklist.pdf');
      expect(file.extension, 'PDF');
      expect(file.sizeLabel, '1 KB', reason: 'at least 1 KB, as the website words it');
      expect(posts[4].title, 'Shared a post');
      expect(posts[4].body, '');
    });

    test('a discussion with a photo from the card itself, LinkedIn counts and the reader reaction', () {
      final p = posts[5];
      expect(p.kind, ThreadKind.discussion);
      expect(p.images.single.url, 'http://api.test/uploads/design-home-post_control_room.jpg');
      expect(p.imageAlts, isEmpty, reason: 'imageAlts is omitted when no photo has any');
      expect(p.reactions, 184);
      expect(p.reactionCounts, {ReactionKind.like: 104, ReactionKind.insightful: 50, ReactionKind.celebrate: 30});
      expect(p.reactionKinds, [ReactionKind.like, ReactionKind.insightful, ReactionKind.celebrate]);
      expect(p.myReaction, ReactionKind.like);
      expect(p.comments, 52);
      expect(p.shares, 0, reason: 'shares come from repostCount');
      expect(p.pinned, isTrue);
      expect(p.reason!.topic, 'Technology');
      expect(p.reason!.contextLine!.kind, ContextLineKind.suggested);
    });

    test('a video: its path made an address', () {
      expect(posts[6].videos, ['http://api.test/uploads/e27b059bef3b27ef26575c40.mp4']);
      expect(posts[6].reactionCounts, {ReactionKind.celebrate: 1});
    });

    test('a poll post: the question, the close, the reader picks', () {
      final p = posts[7];
      final poll = p.poll!;
      expect(poll.question, 'How often do you audit your vendors on site?');
      expect(poll.closesAt, DateTime.parse('2026-12-01T08:13:13.292Z'));
      expect(poll.closed, isFalse);
      expect(poll.myOptionIds, isEmpty);
      expect(poll.myOptionId, isNull);
      expect(poll.voted, isFalse);
      expect(poll.allowMultiple, isFalse);
      expect(poll.resultsHidden, isFalse);
      expect(poll.anonymous, isFalse);
      expect(poll.options.map((o) => o.label), ['Every month', 'Every quarter', 'Twice a year', 'Once a year']);
      expect(poll.acceptsVotes, isTrue);
      expect(p.reason!.inGroup, isTrue);
      expect(p.reason!.group, 'Pune Site Heads (preview)');
    });

    test('NETWORK, commented: the actor and the line', () {
      final p = posts[9];
      final line = p.reason!.contextLine!;
      expect(line.kind, ContextLineKind.commented);
      expect(line.person!.name, 'Bharat Buyer');
      expect(line.person!.photo?.url, 'http://api.test/uploads/066be03694f7de86d61ce48a.jpg');
      expect(p.reason!.action, TimelineAction.commented);
      expect(p.author.photo?.url, 'http://api.test/uploads/design-persona-me.jpg');
    });
  });

  group('the other samples', () {
    test('Recent: network sources only, newest first, with the file post', () {
      final posts = [for (final row in _items('timeline-recent.json')) _json.post(row)];
      expect(posts, hasLength(5));
      const network = {
        TimelineSource.own,
        TimelineSource.connection,
        TimelineSource.following,
        TimelineSource.group,
        TimelineSource.network,
        TimelineSource.hashtag,
        TimelineSource.colleague,
      };
      expect(posts.every((p) => network.contains(p.reason!.source)), isTrue);
      expect(posts[1].file?.fileName, 'audit-checklist.pdf');
    });

    test('the visitor feed: popular posts, nothing personal, a line of "Suggested" at most', () {
      const visitor = ForumJson(apiBase: _base, viewerId: null);
      final posts = [for (final row in _items('timeline-public.json')) visitor.post(row)];
      expect(posts.map((p) => p.reason!.source).toSet(), {TimelineSource.popular});
      expect(posts.every((p) => p.myReaction == null && !p.saved && p.myRepostId == null), isTrue);
      expect(posts.every((p) => !p.showFollow), isTrue, reason: 'nobody to follow from when signed out');
      expect(posts.every((p) => p.impressions == null), isTrue);
      expect(posts[1].images.single.url, 'http://api.test/uploads/design-home-post_green_tower.jpg');
      expect(posts.first.reason!.contextLine!.kind, ContextLineKind.suggested);
    });
  });

  group('cards from portal main (dev.icr.org.in) and odd values', () {
    test('a main-shaped card without the LinkedIn-pass fields reads with defaults', () {
      final row = timelineCard('m1', words: 'Plain words.', repostCount: 2)
        ..remove('postHtml')
        ..remove('myRepostId')
        ..['excerpt'] = 'Plain words cut at a word…'
        ..['timeline'] = _reason('NETWORK', {'actor': _person('u-a', 'Asha Menon'), 'action': 'REACTED'});
      final p = _json.post(row);
      expect(p.kind, ThreadKind.post);
      expect(p.bodyHtml, isNull, reason: 'main sends no postHtml: only the excerpt is known');
      expect(p.hasWholeText, isFalse);
      expect(p.body, 'Plain words cut at a word…');
      expect(p.audience, PostAudience.anyone);
      expect(p.commentScope, CommentScope.anyone);
      expect(p.myRepostId, isNull);
      expect(p.original, isNull);
      expect(p.impressions, isNull);
      expect(p.imageAlts, isEmpty);
      expect(p.file, isNull);
      expect(p.shares, 2);
      final line = p.reason!.contextLine!;
      expect(line.kind, ContextLineKind.reacted);
      expect(line.reaction, ReactionKind.like, reason: 'main sends no reaction: the line reads "likes this"');
    });

    test('SUSTAINABLE reads as Like everywhere', () {
      expect(reactionKindFromApi('SUSTAINABLE'), ReactionKind.like);
      final p = _json.post(
        timelineCard('s1', likes: 5, reactions: {'SUSTAINABLE': 2, 'LIKE': 3}, myReaction: 'SUSTAINABLE'),
      );
      expect(p.reactionCounts, {ReactionKind.like: 5});
      expect(p.myReaction, ReactionKind.like);
      expect(p.reactions, 5);
    });

    test("LinkedIn's six, in LinkedIn's order, both ways", () {
      expect(ReactionKind.values, [
        ReactionKind.like,
        ReactionKind.celebrate,
        ReactionKind.support,
        ReactionKind.love,
        ReactionKind.insightful,
        ReactionKind.funny,
      ]);
      expect(reactionLabels.values, ['Like', 'Celebrate', 'Support', 'Love', 'Insightful', 'Funny']);
      for (final kind in ReactionKind.values) {
        expect(reactionKindFromApi(reactionKindToApi(kind)), kind);
      }
      expect(reactionKindFromApi('LOVE'), ReactionKind.love);
      expect(reactionKindFromApi('FUNNY'), ReactionKind.funny);
      expect(reactionKindFromApi('WOW'), isNull);
      expect(linkedinOnlyReactions, {ReactionKind.love, ReactionKind.funny});
      final p = _json.post(timelineCard('r1', likes: 4, reactions: {'LOVE': 1, 'FUNNY': 3, 'WOW': 9}));
      expect(p.reactionCounts, {ReactionKind.funny: 3, ReactionKind.love: 1}, reason: 'an unknown kind is left out');
      expect(p.reactionKinds, [ReactionKind.funny, ReactionKind.love]);
    });

    test('POST and CELEBRATION are kinds of their own; neither draws a title', () {
      expect(threadKindFromApi('POST'), ThreadKind.post);
      expect(threadKindFromApi('CELEBRATION'), ThreadKind.celebration);
      expect(threadKindFromApi('SOMETHING_NEW'), ThreadKind.discussion);
      for (final kind in ThreadKind.values) {
        expect(threadKindFromApi(threadKindToApi(kind)), kind);
      }
      final celebration = _json.post(
        timelineCard(
          'c1',
          kind: 'CELEBRATION',
          extra: {
            'achievement': {
              'certificateId': 'cert-1',
              'source': 'COURSE',
              'title': 'Certificate in Facility Operations',
              'issuer': 'ICR',
              'issuedByIcr': true,
              'issuerLogoUrl': '/uploads/icr-logo.png',
              'issuedAt': '2026-11-20T10:00:00.000Z',
              'holderId': 'u-c1',
              'holderName': 'Author c1',
              'valid': true,
              'verifyPath': '/learning/verify/cert-1',
              'imagePath': '/share-image/certificate/cert-1',
            },
          },
        ),
      );
      expect(celebration.hasTitle, isFalse);
      final cert = celebration.achievement!;
      expect(cert.title, 'Certificate in Facility Operations');
      expect(cert.issuerLogo?.url, 'http://api.test/uploads/icr-logo.png');
      expect(cert.image?.url, endsWith('/share-image/certificate/cert-1'), reason: 'a website path, not an upload');
      expect(cert.image?.url, isNot(contains('api.test')));
      expect(cert.verifyPath, '/learning/verify/cert-1');
      expect(cert.valid, isTrue);
    });

    test('who may comment: the scope, else the older flag', () {
      CommentScope scope(Map<String, Object?> extra) => _json.post(timelineCard('cs', extra: extra)).commentScope;
      expect(scope({}), CommentScope.anyone);
      expect(scope({'commentScope': 'CONNECTIONS'}), CommentScope.connections);
      expect(scope({'commentScope': 'NOBODY', 'commentsOff': true}), CommentScope.nobody);
      expect(scope({'commentsOff': true}), CommentScope.nobody, reason: 'main sends only commentsOff');
      expect(_json.post(timelineCard('cs2', extra: {'commentsOff': true})).commentsOff, isTrue);
    });

    test('who may read: the audience, and what may be reposted', () {
      FeedPost card(String? audience) {
        final row = timelineCard('a');
        if (audience == null) {
          row.remove('audience');
        } else {
          row['audience'] = audience;
        }
        return _json.post(row);
      }

      expect(card(null).audience, PostAudience.anyone);
      expect(card(null).repostable, isTrue);
      expect(card('CONNECTIONS').audience, PostAudience.connections);
      expect(card('CONNECTIONS').repostable, isFalse);
      expect(card('FOLLOWERS').repostable, isFalse);
      expect(card('FRIENDS').audience, isNull, reason: 'an audience the app does not know');
      expect(card('FRIENDS').repostable, isFalse);
      final pending = _json.post(timelineCard('p', extra: {'moderation': 'PENDING'}));
      expect(pending.pending, isTrue);
      expect(pending.repostable, isFalse);
    });

    test("a post waiting for its group's managers is not offered for reposting", () {
      // The author reads their own held post on Home; the API reposts nothing a group's managers have not let through
      // (`repostOfId` would be dropped and the words posted on their own).
      final held = _json.post(timelineCard('h', extra: {'heldForGroup': true}));
      expect(held.heldForGroup, isTrue);
      expect(held.audience, PostAudience.anyone);
      expect(held.pending, isFalse);
      expect(held.repostable, isFalse);
    });

    test("portal main: a document is the whole post's attachment; a pictured attachment stays a photo", () async {
      // Main's card sends no `file`; its whole post (`ForumThreadDto`) sends the document as `attachment`.
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'GET /forum/threads/slug-f1': (_) => {
          ...timelineCard('f1', words: 'Our audit.')..remove('postHtml'),
          'bodyHtml': '<p>Our audit.</p>',
          'attachment': {'uploadId': 'f1.pdf', 'fileName': 'audit.pdf', 'fileSize': 2048},
          'imageIds': const <String>[],
        },
        'GET /forum/threads/slug-f2': (_) => {
          ...timelineCard('f2', words: 'Site photo.')..remove('postHtml'),
          'bodyHtml': '<p>Site photo.</p>',
          'attachment': {'uploadId': 'site.jpg', 'fileName': 'site.jpg', 'fileSize': 99},
          'imageIds': const <String>[],
        },
      });
      final repo = timelineRepositoryOn(api);
      final doc = await repo.post('slug-f1');
      expect(doc.file?.uploadId, 'f1.pdf');
      expect(doc.file?.fileName, 'audit.pdf');
      expect(doc.file?.fileSize, 2048);
      expect(doc.file?.url, 'http://api.test/uploads/f1.pdf');
      expect(doc.images, isEmpty);
      final photo = await repo.post('slug-f2');
      expect(photo.file, isNull, reason: 'a picture is one of the photos, never a document');
      expect(photo.images.map((i) => i.url), ['http://api.test/uploads/site.jpg']);
      // The LinkedIn pass sends `file` beside the same attachment: the card's own wins.
      final lp = _json.post({
        ...timelineCard('f3'),
        'file': {'uploadId': 'f3.pdf', 'fileName': 'Plan.pdf', 'fileSize': 10},
        'attachment': {'uploadId': 'f3.pdf', 'fileName': 'plan.pdf', 'fileSize': 10},
      });
      expect(lp.file?.fileName, 'Plan.pdf');
      expect(_json.post(timelineCard('f4')).file, isNull, reason: 'a card list carries neither');
    });

    test('photos as bare file names, their ALT text, and the videos as paths', () {
      final p = _json.post(
        timelineCard(
          'ph',
          images: ['one.jpg', 'two.png'],
          videos: ['/uploads/clip.mp4'],
          extra: {
            'imageAlts': ['A plant room', ''],
          },
        ),
      );
      expect(p.images.map((i) => i.url), ['http://api.test/uploads/one.jpg', 'http://api.test/uploads/two.png']);
      expect(p.imageAlts, ['A plant room', '']);
      expect(p.videos, ['http://api.test/uploads/clip.mp4']);
    });

    test('a wordless repost carries the original whole; actions act on it', () {
      final original = timelineCard(
        'orig',
        words: 'The original words.',
        author: member('u-orig', 'Kiran Rao'),
        likes: 3,
        reactions: {'LIKE': 3},
        extra: {'myRepostId': 'mine-1', 'saved': true},
      )..remove('timeline');
      final row = timelineCard(
        'rp',
        words: '',
        author: member('u-reposter', 'Asha Menon'),
        extra: {'original': original, 'title': 'Shared a post', 'postHtml': ''},
      );
      final p = _json.post(row);
      expect(p.isWordlessRepost, isTrue);
      expect(p.actionTarget.id, 'orig');
      expect(p.original!.myRepostId, 'mine-1');
      expect(p.original!.saved, isTrue);
      expect(p.original!.reason, isNull);
      final line = contextLineOf(p, viewerId: 'someone-else')!;
      expect(line.kind, ContextLineKind.reposted);
      expect(line.person!.name, 'Asha Menon');
    });

    test('a repost with thoughts boxes its original, a gone one says so', () {
      final p = _json.post(
        timelineCard(
          'rt',
          words: 'My thoughts.',
          extra: {
            'repostOf': {
              'id': 'o1',
              'slug': 'slug-o1',
              'title': 'The opening line',
              'kind': 'POST',
              'excerpt': 'The opening line and more.',
              'images': ['tower.jpg'],
              'imageAlts': ['A tower'],
              'videos': <String>[],
              'article': null,
              'author': member('u-o1', 'Vikram Desai', headline: 'Head of Operations'),
              'createdAt': '2026-11-28T10:00:00.000Z',
            },
          },
        ),
      );
      final box = p.repostOf!;
      expect(box.id, 'o1');
      expect(box.kind, ThreadKind.post);
      expect(box.hasTitle, isFalse);
      expect(box.firstImage?.url, 'http://api.test/uploads/tower.jpg');
      expect(box.imageAlts, ['A tower']);
      expect(box.author.headline, 'Head of Operations');
      expect(box.firstVideo, isNull);
      final gone = _json.post(timelineCard('rg', extra: {'repostGone': true}));
      expect(gone.repostGone, isTrue);
      expect(gone.repostOf, isNull);
    });
  });

  group('the line above a post', () {
    TimelineReason reason(String source, [Map<String, Object?> facts = const {}]) =>
        _json.reason(_reason(source, facts))!;

    test('NETWORK names the actor and their reaction or comment', () {
      for (final (api, kind) in [
        ('LIKE', ReactionKind.like),
        ('CELEBRATE', ReactionKind.celebrate),
        ('SUPPORT', ReactionKind.support),
        ('LOVE', ReactionKind.love),
        ('INSIGHTFUL', ReactionKind.insightful),
        ('FUNNY', ReactionKind.funny),
      ]) {
        final line = reason('NETWORK', {
          'actor': _person('u-k', 'Kiran Rao'),
          'action': 'REACTED',
          'reaction': api,
        }).contextLine!;
        expect(line.kind, ContextLineKind.reacted);
        expect(line.reaction, kind);
        expect(line.person!.id, 'u-k');
      }
      expect(
        reason('NETWORK', {'actor': _person('u-k', 'Kiran Rao'), 'action': 'COMMENTED'}).contextLine!.kind,
        ContextLineKind.commented,
      );
      expect(reason('NETWORK').contextLine, isNull, reason: 'no actor, no line');
    });

    test('MUTUAL: followed by someone, else suggested', () {
      final followed = reason('MUTUAL', {'followedBy': _person('u-f', 'Farah Iqbal'), 'degree': 2}).contextLine!;
      expect(followed.kind, ContextLineKind.followedBy);
      expect(followed.person!.name, 'Farah Iqbal');
      expect(reason('MUTUAL').contextLine!.kind, ContextLineKind.suggested);
    });

    test('HASHTAG: because you follow it, when there is a topic', () {
      final line = reason('HASHTAG', {'topic': 'esg'}).contextLine!;
      expect(line.kind, ContextLineKind.hashtag);
      expect(line.topic, 'esg');
      expect(reason('HASHTAG').contextLine, isNull);
    });

    test('suggestions read "Suggested"; ties the reader has read nothing', () {
      for (final source in ['RECOMMENDED', 'POPULAR', 'DISCOVER']) {
        expect(reason(source).contextLine!.kind, ContextLineKind.suggested, reason: source);
      }
      for (final source in ['OWN', 'CONNECTION', 'FOLLOWING', 'GROUP', 'COLLEAGUE', 'SOMETHING_NEW']) {
        expect(reason(source).contextLine, isNull, reason: source);
      }
      expect(reason('SOMETHING_NEW').source, TimelineSource.unknown);
    });

    test("never on the reader's own post", () {
      final mine = _json.post(timelineCard('own', author: member('me', 'Me Myself'), source: 'POPULAR'));
      expect(contextLineOf(mine, viewerId: 'me'), isNull);
      expect(contextLineOf(mine, viewerId: 'another')!.kind, ContextLineKind.suggested);
    });
  });

  group('comments, reactions, relations and the rows (samples)', () {
    test('comments: the tree, an edit, a hide and a picture alone', () {
      final rows = ((timelineFixture('forum-replies-relevant.json') as Map)['data'] as List)
          .cast<Map<String, dynamic>>();
      final replies = [for (final r in rows) _json.reply(r)];
      expect(replies.first.id, 'design-home-reply-david-f11');
      expect(replies.first.editedAt, isNull);
      expect(replies.first.edited, isFalse);
      expect(replies.first.hiddenByMe, isFalse);
      expect(replies.first.reactionCounts, {ReactionKind.like: 2});
      final parent = replies.firstWhere((r) => r.children.isNotEmpty);
      expect(parent.children.first.parentId, parent.id);
      final edited = _json.reply({
        ...rows.first,
        'id': 'x1',
        'editedAt': '2026-10-31T10:00:00.000Z',
        'hiddenByMe': true,
        'bodyHtml': '',
        'attachment': {'uploadId': 'pic.jpg', 'fileName': 'site.jpg', 'fileSize': 900},
        'myReaction': 'FUNNY',
        'reactions': {'FUNNY': 1},
      });
      expect(edited.editedAt, DateTime.parse('2026-10-31T10:00:00.000Z'));
      expect(edited.edited, isTrue);
      expect(edited.hiddenByMe, isTrue);
      expect(edited.photo?.url, 'http://api.test/uploads/pic.jpg');
      expect(edited.wordless, isTrue);
      expect(edited.myReaction, ReactionKind.funny);
      expect(edited.liked, isTrue);
    });

    test('who reacted, a page at a time', () async {
      final api = FakeForum({
        'GET /forum/threads/design-home-thread-david/reactions': (_) => timelineFixture('forum-reactions.json'),
      });
      final page = await timelineRepositoryOn(api).reactors('design-home-thread-david', kind: ReactionKind.love);
      expect(page.total, 184);
      expect(page.hasMore, isTrue);
      expect(page.reactors.first.person.name, 'Nadia ContentAdmin');
      expect(page.reactors.first.reaction, ReactionKind.like);
      expect(api.seen.single.queryParameters, {'page': 1, 'limit': 20, 'reaction': 'LOVE'});
    });

    test('relations: state, degree and the label beside a name', () async {
      final api = FakeForum({'GET /network/relations': (_) => timelineFixture('network-relations.json')});
      final ids = ((timelineFixture('network-relations.json') as Map)['relations'] as Map).keys.cast<String>().toList();
      final relations = await timelineRepositoryOn(api).relations(ids);
      expect(api.seen.single.queryParameters['ids'], ids.join(','));
      final self = relations[timelineViewerId]!;
      expect(self.state, RelationState.self);
      expect(self.degreeLabel, isNull);
      final connected = relations['cmupai6id01ehmyzc9q8b4d7c']!;
      expect(connected.isConnected, isTrue);
      expect(connected.degreeLabel, '1st');
      final invitedMe = relations['cmuwohhr2000kmyasfd7mdiss']!;
      expect(invitedMe.state, RelationState.invitedMe);
      expect(invitedMe.invitationId, 'cmwvrfvj000almyf0g23rwi6y');
      final stranger = relations['design-home-user-david']!;
      expect(stranger.canConnect, isTrue);
      expect(stranger.degreeLabel, '3rd+', reason: 'out of network reads 3rd+');
      expect(const Relation(state: RelationState.none, degree: 2).degreeLabel, '2nd');
    });

    test('people you may know, with the reason worded', () async {
      final api = FakeForum({'GET /network/suggestions': (_) => timelineFixture('network-suggestions.json')});
      final people = await timelineRepositoryOn(api).suggestions(limit: 8);
      expect(api.seen.single.queryParameters, {'limit': 8});
      expect(people, hasLength(5));
      expect(people.first.person.name, 'Chetan CompanyAdmin');
      expect(people.first.subtitle, 'E2E Test Vendor Co', reason: 'no headline: the company');
      expect(people.first.reasonLine, 'Also at E2E Test Vendor Co');
      expect(people.last.subtitle, 'Facility Executive');
      expect(people.first.state, ConnectState.none);
      const mutual = PersonSuggestion(
        person: FeedAuthor(id: 'x', name: 'X Y'),
        reason: SuggestionReason(signal: SuggestionSignal.mutual, count: 4),
        mutualCount: 4,
        mutuals: [FeedAuthor(id: 'a', name: 'Asha Menon')],
      );
      expect(mutual.reasonLine, 'Asha and 3 other mutual connections');
      const one = PersonSuggestion(
        person: FeedAuthor(id: 'x', name: 'X Y'),
        reason: SuggestionReason(signal: SuggestionSignal.followsYou),
      );
      expect(one.reasonLine, 'Follows you');
    });

    test('groups you may like', () async {
      final api = FakeForum({'GET /groups/suggestions': (_) => timelineFixture('groups-suggestions.json')});
      final group = (await timelineRepositoryOn(api).groupSuggestions()).single;
      expect(api.seen.single.queryParameters, {'limit': 3});
      expect(group.slug, 'ai-development-group-61d439');
      expect(group.isPrivate, isFalse);
      expect(group.typeLine, 'Public group');
      expect(group.membersLine, '1 member');
      expect(group.reasonLine, 'Popular on ICR');
      expect(group.joinApproval, GroupJoinApproval.anyone);
      expect(group.state, GroupJoinState.none);
      expect(group.sitePath, '/groups/ai-development-group-61d439');
    });

    test('the rows of records: four rows of eight, stats and reasons worded', () async {
      final api = FakeForum({'GET /timeline/rails': (_) => timelineFixture('timeline-rails.json')});
      final rails = await timelineRepositoryOn(api).rails();
      expect(rails.map((r) => r.kind), [RailKind.jobs, RailKind.learning, RailKind.marketplace, RailKind.mentors]);
      expect(rails.every((r) => r.items.length == 8), isTrue);
      final job = rails[0].items.first;
      expect(job.title, 'Facilities Manager - Technology Campus');
      expect(job.subtitle, 'Global Infra Solutions');
      expect(job.picture?.url, 'http://api.test/uploads/design-lj-company-logo.png');
      expect(job.href, '/jobs/design-lj-job-extra-1');
      expect(job.stat!.text, 'Applied by 2 members');
      expect(job.reason.text, 'Chosen by 2 members');
      expect(job.metaLine, 'Hyderabad · Applied by 2 members');
      final course = rails[1].items[1];
      expect(course.stat, isNull);
      expect(course.picture, isNull);
      expect(course.reason.text, 'New on ICR');
      expect(course.metaLine, isNull);
      expect(rails[1].items.first.reason.text, '1 person in your contacts');
      expect(rails[2].items.first.stat!.text, 'Rated 4.7');
      expect(rails[3].items.first.stat!.text, '2 followers');
      expect(RailKind.marketplace.title, 'Popular on the Market Place');
      expect(RailKind.mentors.sitePath, '/mentorship/mentors');
    });
  });

  group('the requests the timeline source sends', () {
    test('page 1 fixes asOf; a later page sends it back, with the same size', () async {
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'GET /timeline': (o) => o.queryParameters['page'] == 1
            ? timelineFixture('timeline-top.json')
            : timelinePage([timelineCard('p2')], page: 2),
      });
      final repo = timelineRepositoryOn(api);
      final first = await repo.page();
      expect(first.posts, hasLength(10));
      expect(first.hasNext, isTrue);
      expect(first.total, 32);
      expect(first.asOf, DateTime.parse('2026-12-01T07:29:49.376Z'));
      expect(api.to('GET', '/timeline').single.queryParameters, {'sort': 'top', 'page': 1, 'limit': 10});
      await repo.page(page: 2, asOf: first.asOf);
      expect(api.to('GET', '/timeline').last.queryParameters, {
        'sort': 'top',
        'page': 2,
        'limit': 10,
        'asOf': '2026-12-01T07:29:49.376Z',
      });
    });

    test('a post read whole: the body without its pictures and videos, which join the lists', () async {
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'GET /forum/threads/slug-d1': (_) => {
          ...timelineCard('d1', kind: 'DISCUSSION', words: 'Short excerpt…'),
          'bodyHtml': '<p>Whole words.</p><img src="/uploads/body.jpg"><video src="/uploads/v.mp4" controls></video>',
          'imageIds': ['card.jpg'],
        },
      });
      final post = await timelineRepositoryOn(api).post('slug-d1');
      expect(post.bodyHtml, '<p>Whole words.</p>');
      expect(post.body, 'Whole words.');
      expect(post.images.map((i) => i.url), ['http://api.test/uploads/body.jpg']);
      expect(post.videos, ['http://api.test/uploads/v.mp4']);
      expect(post.hasWholeText, isTrue);
    });

    test('Repost instantly names the first post, its topic and tags', () async {
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'POST /forum/threads': (o) => timelineCard('made', words: '')..['postHtml'] = '',
      });
      final card = _json.post(
        timelineCard(
          'c',
          kind: 'DISCUSSION',
          extra: {
            'tags': ['hvac'],
            'category': {'id': 'k', 'key': 'TECHNOLOGY_INNOVATION', 'name': 'Technology', 'slug': 't'},
            'subcategory': {'id': 's', 'key': 'BMS', 'name': 'BMS', 'slug': 'b'},
          },
        ),
      );
      final made = await timelineRepositoryOn(api).repost(card);
      expect(made.id, 'made');
      expect(api.to('POST', '/forum/threads').single.data, {
        'kind': 'POST',
        'bodyHtml': '',
        'repostOfId': 'c',
        'topicCategory': 'TECHNOLOGY_INNOVATION',
        'topicSubcategory': 'BMS',
        'tags': ['hvac'],
      });
    });

    test('who can comment: the scope only where the server knows it', () async {
      final api = FakeForum({
        'PATCH /forum/threads/t1': (_) => {'id': 't1'},
      });
      final repo = timelineRepositoryOn(api);
      await repo.setCommentScope('t1', CommentScope.connections, linkedinPass: true);
      await repo.setCommentScope('t1', CommentScope.nobody, linkedinPass: false);
      final bodies = [for (final o in api.to('PATCH', '/forum/threads/t1')) o.data];
      expect(bodies, [
        {'commentScope': 'CONNECTIONS', 'commentsOff': false},
        {'commentsOff': true},
      ]);
    });

    test('signals: dwell always, the flags only when set', () async {
      final api = FakeForum({...timelineQuietRoutes()});
      await timelineRepositoryOn(api).signals(const [
        TimelineSignal(threadId: 'a', seen: true),
        TimelineSignal(threadId: 'b', dwellMs: 4000, expanded: true, photoOpened: true),
      ]);
      expect(api.to('POST', '/timeline/signals').single.data, {
        'signals': [
          {'threadId': 'a', 'seen': true, 'dwellMs': 0},
          {'threadId': 'b', 'dwellMs': 4000, 'expanded': true, 'photoOpened': true},
        ],
      });
    });

    test('the post box: what goes to the LinkedIn pass, and what portal main is never sent', () {
      final at = DateTime.utc(2026, 12, 3, 9, 30);
      final draft = PostDraft(
        bodyHtml: '<p>Handover day. #HVAC</p>',
        tags: const ['#HVAC', 'net zero', 'a', 'b', 'c', 'd'],
        imageIds: const ['p1.jpg', 'p2.jpg'],
        imageAlts: const ['A plant room', ''],
        audience: PostAudience.connections,
        commentScope: CommentScope.nobody,
        scheduledFor: at,
      );
      expect(draft.toCreateJson(linkedinPass: true), {
        'kind': 'POST',
        'bodyHtml': '<p>Handover day. #HVAC</p>',
        'tags': ['hvac', 'net-zero', 'a', 'b', 'c'],
        'imageIds': ['p1.jpg', 'p2.jpg'],
        'imageAlts': ['A plant room', ''],
        'audience': 'CONNECTIONS',
        'commentScope': 'NOBODY',
        'commentsOff': true,
        'scheduledFor': '2026-12-03T09:30:00.000Z',
      });
      final main = draft.toCreateJson(linkedinPass: false);
      expect(main.keys, isNot(contains('scheduledFor')), reason: 'main would post it at once');
      expect(main.keys, isNot(contains('commentScope')));
      expect(main.keys, isNot(contains('imageAlts')));
      expect(main['commentsOff'], isTrue);

      final poll = PostDraft(
        pollQuestion: 'Which?',
        pollOptions: const ['One', ' ', 'Two'],
        pollClosesAt: at,
        videoId: 'clip.mp4',
        document: const ForumAttachment(uploadId: 'f.pdf', fileName: 'f.pdf', fileSize: 10),
        repostOfId: 'orig',
        topicCategory: 'TECHNOLOGY_INNOVATION',
      ).toCreateJson(linkedinPass: true);
      expect(poll['pollQuestion'], 'Which?');
      expect(poll['pollOptions'], ['One', 'Two']);
      expect(poll['pollClosesAt'], '2026-12-03T09:30:00.000Z');
      expect(poll['bodyHtml'], '<video src="/uploads/clip.mp4" controls></video>');
      expect([poll['uploadId'], poll['fileName'], poll['fileSize']], ['f.pdf', 'f.pdf', 10]);
      expect(poll['repostOfId'], 'orig');
      expect(poll.containsKey('topicSubcategory'), isTrue, reason: 'sent with its category, null or not');

      final edit = draft.toUpdateJson(linkedinPass: false, removeDocument: true);
      expect(edit.keys, isNot(contains('scheduledFor')));
      expect(edit.keys, isNot(contains('pollOptions')));
      expect(edit['uploadId'], isNull);
      expect(edit.containsKey('uploadId'), isTrue, reason: 'null takes the document off');
    });

    test('an edit that keeps "Connections only" says so before the server check has answered', () {
      // Only the LinkedIn pass can have given a post that scope; `commentsOff: false` alone reads as Anyone there.
      const keep = PostDraft(bodyHtml: '<p>Fixed a typo.</p>', commentScope: CommentScope.connections);
      for (final linkedinPass in [false, true]) {
        final body = keep.toUpdateJson(linkedinPass: linkedinPass);
        expect(body['commentScope'], 'CONNECTIONS', reason: 'linkedinPass: $linkedinPass');
        expect(body['commentsOff'], isFalse);
      }
      // Anyone and No one are unchanged: portal main is sent only its own flag.
      expect(const PostDraft().toUpdateJson(linkedinPass: false).containsKey('commentScope'), isFalse);
      final off = const PostDraft(commentScope: CommentScope.nobody).toUpdateJson(linkedinPass: false);
      expect(off.containsKey('commentScope'), isFalse);
      expect(off['commentsOff'], isTrue);
    });

    test("an edit can take a photo's ALT text off: every photo's text is sent, blanks too", () {
      const cleared = PostDraft(imageIds: ['p.jpg', 'q.jpg'], imageAlts: ['', '']);
      expect(cleared.toUpdateJson(linkedinPass: true)['imageAlts'], ['', ''], reason: 'absent, the old text stays');
      expect(cleared.toUpdateJson(linkedinPass: false).containsKey('imageAlts'), isFalse, reason: 'main has none');
      // A new post leaves out a list with nothing in it, which stores the same blanks.
      expect(cleared.toCreateJson(linkedinPass: true).containsKey('imageAlts'), isFalse);
    });

    test("portal main keeps a poll's question as the post's opening words; the LinkedIn pass on the poll", () {
      const poll = PostDraft(pollQuestion: ' Which BMS do you run? ', pollOptions: ['Niagara', 'Desigo']);
      final main = poll.toCreateJson(linkedinPass: false);
      expect(main['bodyHtml'], '<p>Which BMS do you run?</p>', reason: 'main drops pollQuestion; it titles by this');
      expect(main.containsKey('pollQuestion'), isFalse);
      expect(main['pollOptions'], ['Niagara', 'Desigo']);
      final lp = poll.toCreateJson(linkedinPass: true);
      expect(lp['bodyHtml'], '', reason: 'unchanged on the LinkedIn pass');
      expect(lp['pollQuestion'], 'Which BMS do you run?');
      // The question is words, escaped, ahead of what was typed.
      const withWords = PostDraft(
        bodyHtml: '<p>For the new tower.</p>',
        pollQuestion: 'Chiller < 500 TR & "VFD"?',
        pollOptions: ['Yes', 'No'],
      );
      expect(
        withWords.toCreateJson(linkedinPass: false)['bodyHtml'],
        '<p>Chiller &lt; 500 TR &amp; &quot;VFD&quot;?</p><p>For the new tower.</p>',
      );
      // No poll, no question in the words.
      const noPoll = PostDraft(bodyHtml: '<p>Words.</p>', pollQuestion: 'Left over?');
      expect(noPoll.toCreateJson(linkedinPass: false)['bodyHtml'], '<p>Words.</p>');
    });

    test("Connect past the week's limit says the API's own sentence, not the rate limiter's", () async {
      const weekly = 'You have sent 100 invitations this week, the most allowed. You can send more next week.';
      var throttled = false;
      final api = FakeForum({
        'POST /network/invitations': (_) => throttled
            ? (429, '{"statusCode":429,"message":"ThrottlerException: Too Many Requests"}')
            : (429, '{"statusCode":429,"code":"NETWORK.WEEKLY_LIMIT","message":"$weekly"}'),
      });
      final repo = timelineRepositoryOn(api);
      await expectLater(
        repo.invite('u-1'),
        throwsA(
          isA<ApiError>()
              .having((e) => e.message, 'message', weekly)
              .having((e) => e.code, 'code', 'NETWORK.WEEKLY_LIMIT')
              .having((e) => e.statusCode, 'statusCode', 429),
        ),
      );
      throttled = true;
      await expectLater(
        repo.invite('u-1'),
        throwsA(isA<ApiError>().having((e) => e.message, 'message', 'Too many requests. Wait a minute and try again.')),
      );
    });

    test('a post written, a scheduled list and the hashtags', () async {
      final api = FakeForum({
        ...timelineQuietRoutes(),
        'POST /forum/threads': (o) => {
          ...timelineCard('new', words: 'Words.'),
          'bodyHtml': (o.data as Map)['bodyHtml'],
          'canEdit': true,
        },
        'GET /forum/scheduled-posts': (_) => [
          {
            ...timelineCard('later', words: 'Later.'),
            'bodyHtml': '<p>Later.</p>',
            'scheduledFor': '2026-12-05T08:00:00Z',
          },
        ],
        'GET /timeline/hashtags': (_) => {
          'following': ['esg'],
          'trending': [
            {'tag': 'hvac', 'posts': 4, 'following': false},
          ],
        },
      });
      final repo = timelineRepositoryOn(api);
      final made = await repo.createPost(const PostDraft(bodyHtml: '<p>Words.</p>'), linkedinPass: true);
      expect(made.id, 'new');
      expect(made.bodyHtml, '<p>Words.</p>');
      final later = (await repo.scheduledPosts()).single;
      expect(later.post.id, 'later');
      expect(later.at, DateTime.parse('2026-12-05T08:00:00Z'));
      final tags = await repo.hashtags();
      expect(tags.following, ['esg']);
      expect(tags.trending.single.tag, 'hvac');
      expect(tags.trending.single.posts, 4);
    });

    test('a poll vote sends its options; a report its reason', () async {
      final api = FakeForum({
        'POST /forum/threads/t1/poll/vote': (o) => {
          'id': 'poll',
          'question': 'Q?',
          'totalVotes': 1,
          'options': [
            {'id': 'o1', 'label': 'One', 'votes': 1},
          ],
          'myOptionId': 'o1',
          'myOptionIds': ['o1'],
          'allowMultiple': false,
          'closesAt': null,
          'closed': false,
          'anonymous': false,
          'resultsVisibility': 'AFTER_VOTE',
          'resultsHidden': false,
        },
        'POST /forum/reports': (_) => {'id': 'r', 'status': 'PENDING'},
      });
      final repo = timelineRepositoryOn(api);
      final poll = await repo.vote('t1', ['o1'], open: true);
      expect(api.to('POST', '/forum/threads/t1/poll/vote').single.data, {
        'optionIds': ['o1'],
      });
      expect(poll.picked('o1'), isTrue);
      expect(poll.closesAt, isNull);
      await repo.report(threadId: 't1', reason: ReportReason.spam, note: '  ');
      expect(api.to('POST', '/forum/reports').single.data, {'threadId': 't1', 'reason': 'SPAM'});
    });
  });

  group('helpers the cards word with', () {
    final now = DateTime.utc(2026, 12, 1, 12);

    test("a post's age, LinkedIn's way", () {
      expect(postAge(now.subtract(const Duration(seconds: 30)), now), 'now');
      expect(postAge(now.subtract(const Duration(minutes: 25)), now), '25m');
      expect(postAge(now.subtract(const Duration(hours: 21)), now), '21h');
      expect(postAge(now.subtract(const Duration(days: 3)), now), '3d');
      expect(postAge(now.subtract(const Duration(days: 14)), now), '2w');
      expect(postAge(now.subtract(const Duration(days: 125)), now), '4mo');
      expect(postAge(now.subtract(const Duration(days: 400)), now), '1yr');
    });

    test("a poll's time left, counted up", () {
      expect(pollTimeLeft(now.add(const Duration(days: 7)), now), '1w left');
      expect(pollTimeLeft(now.add(const Duration(days: 13, hours: 23)), now), '2w left');
      expect(pollTimeLeft(now.add(const Duration(days: 5, hours: 1)), now), '6d left');
      expect(pollTimeLeft(now.add(const Duration(hours: 4, minutes: 10)), now), '5h left');
      expect(pollTimeLeft(now.add(const Duration(minutes: 12)), now), '12m left');
      expect(pollTimeLeft(now.subtract(const Duration(minutes: 1)), now), isNull);
      expect(pollTimeLeft(null, now), isNull);
    });

    test('a post address, plain for a message and tagged for Copy link', () {
      final post = _json.post(timelineCard('u1'));
      expect(postUrl(post).path, '/community/slug-u1');
      expect(postUrl(post).query, isEmpty);
      final copied = postUrl(post, medium: 'copy_link', replyId: 'r9');
      expect(copied.queryParameters, {
        'utm_source': 'share_via',
        'utm_medium': 'copy_link',
        'utm_content': 'discussion',
      });
      expect(copied.fragment, 'reply-r9');
    });

    test('file sizes and counts', () {
      expect(const FeedFile(uploadId: 'a.docx', fileSize: 1258291).sizeLabel, '1.2 MB');
      expect(const FeedFile(uploadId: 'a.docx', fileSize: 20480).sizeLabel, '20 KB');
      expect(const FeedFile(uploadId: 'a.docx').extension, 'DOCX');
      expect(groupedNumber(1204), '1,204');
      expect(const FeedAuthor(id: 'a', name: 'Asha Menon').firstName, 'Asha');
    });
  });

  group('the designed sample (FEED_SOURCE=demo)', () {
    final repo = DemoTimelineRepository(now: DateTime.utc(2026, 12, 1, 12));

    Future<List<FeedPost>> everything() async {
      final out = <FeedPost>[];
      for (var page = 1; ; page++) {
        final read = await repo.page(page: page);
        out.addAll(read.posts);
        if (!read.hasNext) return out;
      }
    }

    test('holds a post of every kind the timeline draws', () async {
      final posts = await everything();
      expect(posts.map((p) => p.id).toSet(), hasLength(posts.length), reason: 'no repeats');
      final kinds = posts.map((p) => p.kind).toSet();
      expect(kinds, containsAll([ThreadKind.post, ThreadKind.discussion, ThreadKind.question, ThreadKind.celebration]));
      expect(posts.map((p) => p.images.length).toSet(), containsAll([1, 2, 3, 4, 7]));
      expect(posts.where((p) => p.videos.isNotEmpty), isNotEmpty);
      expect(posts.where((p) => p.file != null), isNotEmpty);
      expect(posts.where((p) => p.article != null), isNotEmpty);
      expect(posts.where((p) => p.poll != null && !p.poll!.voted), isNotEmpty);
      expect(posts.where((p) => p.poll?.voted == true), isNotEmpty);
      expect(posts.where((p) => p.repostOf != null), isNotEmpty);
      expect(posts.where((p) => p.original != null), isNotEmpty);
      expect(posts.where((p) => p.repostGone), isNotEmpty);
      expect(posts.where((p) => p.group != null), isNotEmpty);
      expect(posts.where((p) => p.audience == PostAudience.connections), isNotEmpty);
      expect(posts.where((p) => p.audience == PostAudience.followers), isNotEmpty);
      expect(posts.where((p) => p.commentsOff), isNotEmpty);
      expect(posts.where((p) => p.impressions != null && p.author.id == repo.viewerId), isNotEmpty);
      expect(posts.where((p) => p.mentions.isNotEmpty && p.tags.isNotEmpty), isNotEmpty);
      expect(posts.where((p) => p.body.split('\n').length > 3), isNotEmpty, reason: 'long words for "… more"');
      final sources = posts.map((p) => p.reason!.source).toSet();
      expect(sources, containsAll(TimelineSource.values.where((s) => s != TimelineSource.unknown)));
      final lines = posts.map((p) => contextLineOf(p, viewerId: repo.viewerId)?.kind).toSet();
      expect(lines, containsAll(ContextLineKind.values));
      final reacted = posts.map((p) => p.reason!.contextLine?.reaction).whereType<ReactionKind>().toSet();
      expect(reacted, contains(ReactionKind.love));
    });

    test('drives the controller: pages, the rows between them, comments and a vote', () async {
      final c = TimelineController(DemoTimelineRepository(now: DateTime.now()), seen: SeenPosts());
      addTearDown(c.dispose);
      await c.start();
      await Future<void>.delayed(Duration.zero);
      expect(c.capabilities.linkedinPass, isTrue);
      expect(c.posts, hasLength(10));
      expect(c.entries.whereType<TimelineModuleEntry>().map((e) => e.kind), [
        TimelineModuleKind.jobs,
        TimelineModuleKind.people,
        TimelineModuleKind.learning,
        TimelineModuleKind.groups,
        TimelineModuleKind.marketplace,
      ]);
      await c.loadMore();
      expect(c.entries.whereType<TimelineModuleEntry>().last.kind, TimelineModuleKind.mentors);
      final own = c.posts.first;
      expect(own.author.id, c.viewerId);
      await c.loadReplies(own);
      expect(c.repliesOf(own).replies.first.children, hasLength(2));
      expect(c.repliesOf(own).replies.any((r) => r.wordless && r.photo != null), isTrue);
      final poll = c.posts.firstWhere((p) => p.poll != null && !p.poll!.voted);
      expect(await c.vote(poll, [poll.poll!.options[1].id]), isNull);
      expect(c.postById(poll.id)!.poll!.voted, isTrue);
      expect(await c.undoVote(poll), isNull);
      expect(c.postById(poll.id)!.poll!.voted, isFalse);
    });
  });
}
