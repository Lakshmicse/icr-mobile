/// The address a share sends, in the website's one shape (`frontend/src/lib/shareLink.ts` and its spec): the three
/// tags, what was shared read from the path, the page's own query and fragment kept.
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/core/util/share_link.dart';

Uri _at(String path) => Uri.parse('https://icr.org.in$path');

void main() {
  test('tags a profile the way LinkedIn tags its shares', () {
    expect(
      shareLink(_at('/members/meera-iyer'), ShareChannel.whatsapp).toString(),
      'https://icr.org.in/members/meera-iyer?utm_source=share_via&utm_medium=whatsapp&utm_content=profile',
    );
  });

  test('names what was shared from the path', () {
    String? content(String path) => shareLink(_at(path), ShareChannel.copyLink).queryParameters['utm_content'];
    expect(content('/jobs/j1'), 'job');
    expect(content('/companies/c1?tab=jobs'), 'company');
    expect(content('/mentorship/mentors/m1'), 'mentor');
    expect(content('/learning/professional-development/CFM'), 'course');
    expect(content('/learning/resources/capital-planning'), 'flash_cards');
    expect(content('/something-else'), 'page');
  });

  test('every section the website names, and its mentorship and learning pages', () {
    const expected = {
      '/members/m1': 'profile',
      '/companies/c1': 'company',
      '/vendors/v1': 'company',
      '/jobs': 'job',
      '/products/p1': 'product',
      '/rfq/r1': 'requirement',
      '/tenders/t1': 'requirement',
      '/events/e1': 'event',
      '/chapters/c1': 'chapter',
      '/councils/c1': 'council',
      '/groups/g1': 'group',
      '/community/s1': 'discussion',
      '/blogs/b1': 'article',
      '/documents/d1': 'document',
      '/pricing/supplier': 'plan',
      '/membership': 'plan',
      '/mentorship': 'mentorship',
      '/mentorship/groups/g1': 'group_session',
      '/mentorship/programmes/p1': 'programme',
      '/mentorship/certificates/c1': 'certificate',
      '/learning': 'course',
      '/learning/certificates/c1': 'certificate',
      '/learning/verify/v1': 'certificate',
      '/learning/flash-cards/f1': 'flash_cards',
      '/learning/mock-tests/m1': 'mock_exam',
      '/learning/assessment/a1': 'assessment',
      '/learning/partners/p1': 'institute',
      '/': 'page',
      '': 'page',
    };
    for (final e in expected.entries) {
      expect(shareContentOf(e.key), e.value, reason: e.key);
    }
  });

  test("keeps the page's own query and fragment, and replaces an earlier share's tags", () {
    final once = shareLink(_at('/companies/c1?tab=jobs#open'), ShareChannel.linkedin);
    final again = shareLink(once, ShareChannel.email);
    expect(again.queryParameters['tab'], 'jobs');
    expect(again.fragment, 'open');
    expect(again.queryParametersAll['utm_medium'], ['email']);
    expect(again.queryParametersAll['utm_source'], ['share_via']);
    expect(again.queryParametersAll['utm_content'], ['company']);
  });

  test('only the three share tags are replaced: another tag the page carries stays, in its place', () {
    final link = shareLink(_at('/jobs/j1?utm_campaign=autumn&utm_source=old&ref=1'), ShareChannel.native);
    expect(link.queryParametersAll, {
      'utm_campaign': ['autumn'],
      'ref': ['1'],
      'utm_source': ['share_via'],
      'utm_medium': ['native'],
      'utm_content': ['job'],
    });
  });

  test('an absolute address on the site', () {
    expect(
      shareLink(Uri.parse('https://icr.org.in/events/fm-summit'), ShareChannel.x).toString(),
      'https://icr.org.in/events/fm-summit?utm_source=share_via&utm_medium=x&utm_content=event',
    );
  });

  test("the channels are the website's, and an unknown one is refused", () {
    expect(ShareChannel.values.map((c) => c.tag), [
      'linkedin',
      'whatsapp',
      'x',
      'facebook',
      'email',
      'copy_link',
      'native',
    ]);
    expect(ShareChannel.byTag('copy_link'), ShareChannel.copyLink);
    expect(() => ShareChannel.byTag('share'), throwsArgumentError);
  });
}
