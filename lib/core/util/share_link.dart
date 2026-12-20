/// The address a share sends, in the website's one shape on every channel (`frontend/src/lib/shareLink.ts`), as
/// LinkedIn's own shares carry `?utm_source=share_via&utm_content=profile&utm_medium=…`:
///
/// - `utm_source=share_via`: it came from ICR's share menu;
/// - `utm_medium`: where it was sent ([ShareChannel]);
/// - `utm_content`: what was shared (`profile`, `job`, `course`…), read from the path ([shareContentOf]).
///
/// Any query the page already carries is kept, and so is its fragment; an earlier share's three tags are replaced,
/// not stacked. A new share or Copy Link uses [shareLink] too, so the website counts it like its own.
library;

/// Where a share was sent, as the website names it (`ShareChannel`). The app sends [native] from the phone's share
/// sheet and [copyLink] from Copy Link; the others are the website's own share buttons.
enum ShareChannel {
  linkedin('linkedin'),
  whatsapp('whatsapp'),
  x('x'),
  facebook('facebook'),
  email('email'),
  copyLink('copy_link'),
  native('native');

  const ShareChannel(this.tag);

  /// The `utm_medium` value.
  final String tag;

  /// The channel a `utm_medium` value names. Any other value is refused, so a typo cannot send a tag the website
  /// does not know.
  static ShareChannel byTag(String tag) => values.firstWhere(
    (c) => c.tag == tag,
    orElse: () => throw ArgumentError.value(tag, 'tag', 'Not a share channel'),
  );
}

/// What a page is, by the first segment of its path (the website's `CONTENT_BY_SECTION`).
const _contentBySection = {
  'members': 'profile',
  'companies': 'company',
  'vendors': 'company',
  'jobs': 'job',
  'products': 'product',
  'rfq': 'requirement',
  'tenders': 'requirement',
  'events': 'event',
  'chapters': 'chapter',
  'councils': 'council',
  'groups': 'group',
  'community': 'discussion',
  'blogs': 'article',
  'documents': 'document',
  'pricing': 'plan',
  'membership': 'plan',
};

/// The `utm_content` of a page at [path] (the website's `contentOf`): a mentor, a course, a job… and `page` for
/// anything the website does not name.
String shareContentOf(String path) {
  final segments = path.split('/').where((s) => s.isNotEmpty).toList();
  final first = segments.isEmpty ? null : segments.first;
  final second = segments.length > 1 ? segments[1] : null;
  if (first == 'mentorship') {
    return switch (second) {
      'mentors' => 'mentor',
      'groups' => 'group_session',
      'programmes' => 'programme',
      'certificates' => 'certificate',
      _ => 'mentorship',
    };
  }
  if (first == 'learning') {
    return switch (second) {
      'certificates' || 'verify' => 'certificate',
      'resources' || 'flash-cards' => 'flash_cards',
      'mock-tests' => 'mock_exam',
      'assessment' => 'assessment',
      'partners' => 'institute',
      _ => 'course',
    };
  }
  return _contentBySection[first] ?? 'page';
}

const _shareTags = {'utm_source', 'utm_medium', 'utm_content'};

/// [page] tagged for a share sent through [channel] (the website's `shareLink`).
Uri shareLink(Uri page, ShareChannel channel) => page.replace(
  queryParameters: <String, List<String>>{
    for (final e in page.queryParametersAll.entries)
      if (!_shareTags.contains(e.key)) e.key: e.value,
    'utm_source': ['share_via'],
    'utm_medium': [channel.tag],
    'utm_content': [shareContentOf(page.path)],
  },
);
