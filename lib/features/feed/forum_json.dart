import '../../core/config.dart';
import '../timeline/data/timeline_models.dart';
import 'feed_models.dart';

/// The forum's JSON (`ForumThreadCardDto`, `ForumReplyDto`, `ForumAuthorDto`, `ForumPollDto`) as the cards draw
/// it. One mapping for the Home timeline, the Forums tab and the discussion page, so a post reads the same in each.
///
/// A timeline item is the same card plus `timeline` (why it was ranked), so [post] reads that too. Every field the
/// LinkedIn pass added is optional here: dev.icr.org.in runs the portal's `main`, which sends none of them.
class ForumJson {
  const ForumJson({required this.apiBase, required this.viewerId});

  /// The API's base URL, for turning `/uploads/...` paths into addresses.
  final String apiBase;
  final String? viewerId;

  /// The topics a green tag is drawn for: the design tints Sustainability and Site Audit green and the rest
  /// (Real Estate Tech, #POLL) blue. The forum files them under the taxonomy's level-1 categories, so the tint
  /// follows the family of the level-1 category.
  static const greenFamilies = {'SUSTAINABILITY_ESG', 'HEALTH_SAFETY_ENVIRONMENT', 'LANDSCAPE', 'CORPORATE_WELLNESS'};

  /// A post's card. [following] is who the reader follows: "Follow" is offered for everyone else.
  FeedPost post(Map<String, dynamic> row, {Set<String> following = const {}}) {
    final author = this.author(row['author'] as Map<String, dynamic>);
    final pollJson = row['poll'] as Map<String, dynamic>?;
    final isPoll = pollJson != null;
    final family = _map(row['category'])?['key'] as String? ?? '';
    final category = _map(row['subcategory']) ?? _map(row['category']);
    final counts = reactionCountsOf(row['reactions']);
    final kinds = topReactionKinds(counts);
    final likes = (row['likes'] as num?)?.toInt() ?? 0;
    final status = row['status'] as String? ?? 'OPEN';
    final kind = threadKindFromApi(row['kind'] as String?);
    // A timeline post's words are `postHtml` (the LinkedIn pass): its whole body without the pictures and videos set
    // in it. Without it (portal `main`, any other kind) the card has the list's excerpt only.
    final postHtml = kind == ThreadKind.post ? row['postHtml'] as String? : null;
    final originalJson = _map(row['original']);
    return FeedPost(
      id: row['id'] as String,
      slug: row['slug'] as String,
      author: author,
      createdAt: DateTime.parse(row['createdAt'] as String),
      title: row['title'] as String? ?? '',
      body: postHtml != null ? plainText(postHtml) : row['excerpt'] as String? ?? '',
      bodyHtml: postHtml,
      mentions: postHtml == null ? const [] : mentionsIn(postHtml),
      topic: isPoll ? 'Poll' : topic(category?['name'] as String?),
      topicTone: !isPoll && greenFamilies.contains(family) ? TopicTone.green : TopicTone.blue,
      tags: (row['tags'] as List? ?? const []).map((t) => '#$t').toList(),
      images: [for (final name in row['images'] as List? ?? const []) ?picture(name as String?)],
      imageAlts: [for (final alt in row['imageAlts'] as List? ?? const []) alt is String ? alt : ''],
      videos: [for (final path in row['videos'] as List? ?? const []) ?upload(path as String?)],
      reactions: likes,
      reactionKinds: kinds.isEmpty && likes > 0 ? const [ReactionKind.like] : kinds,
      reactionCounts: counts,
      myReaction: reactionKindFromApi(row['myReaction'] as String?) ?? (row['myVote'] == 1 ? ReactionKind.like : null),
      comments: (row['replyCount'] as num?)?.toInt() ?? 0,
      shares: (row['repostCount'] as num?)?.toInt(),
      views: (row['viewCount'] as num?)?.toInt(),
      saved: row['saved'] == true,
      showFollow: viewerId != null && author.id != viewerId && !following.contains(author.id),
      poll: isPoll ? poll(pollJson, open: status == 'OPEN') : null,
      kind: kind,
      locked: status != 'OPEN',
      pinned: row['pinned'] == true,
      answered: row['hasAcceptedAnswer'] == true,
      categoryKey: family.isEmpty ? null : family,
      subcategoryKey: _map(row['subcategory'])?['key'] as String?,
      audience: postAudienceFromApi(row['audience']),
      commentScope: commentScopeFromApi(row['commentScope'], commentsOff: row['commentsOff']),
      repostOf: _repostOf(_map(row['repostOf']), following: following),
      original: originalJson == null ? null : post(originalJson, following: following),
      myRepostId: row['myRepostId'] as String?,
      repostGone: row['repostGone'] == true,
      impressions: (row['impressions'] as num?)?.toInt(),
      file: _file(_map(row['file']) ?? _document(_map(row['attachment']))),
      article: _article(_map(row['article'])),
      achievement: _achievement(_map(row['achievement'])),
      group: _group(_map(row['group'])),
      pending: row['moderation'] == 'PENDING',
      heldForGroup: row['heldForGroup'] == true,
      latestReply: _latestReply(_map(row['latestReply'])),
      reason: reason(_map(row['timeline'])),
      groupPinned: row['groupPinned'] == true,
    );
  }

  /// A member as the forum sends them (`ForumAuthorDto`, or the timeline's lighter `TimelinePersonDto`).
  FeedAuthor author(Map<String, dynamic> json) {
    final url = AppConfig.absoluteUrl(json['avatarUrl'] as String?, apiBase: apiBase);
    final name = '${json['firstName'] ?? ''} ${json['lastName'] ?? ''}'.trim();
    return FeedAuthor(
      id: json['id'] as String,
      name: name.isEmpty ? 'ICR member' : name,
      headline: json['headline'] as String?,
      photo: url == null ? null : FeedPicture.network(url),
    );
  }

  FeedPoll poll(Map<String, dynamic> json, {required bool open}) {
    final mine = json['myOptionId'] as String?;
    final picks = [for (final id in json['myOptionIds'] as List? ?? const []) id as String];
    return FeedPoll(
      id: json['id'] as String,
      totalVotes: (json['totalVotes'] as num?)?.toInt() ?? 0,
      myOptionId: mine ?? (picks.isEmpty ? null : picks.first),
      myOptionIds: picks.isEmpty && mine != null ? [mine] : picks,
      open: open,
      question: (json['question'] as String?)?.trim().isEmpty == true ? null : json['question'] as String?,
      closesAt: DateTime.tryParse(json['closesAt'] as String? ?? ''),
      closed: json['closed'] == true,
      allowMultiple: json['allowMultiple'] == true,
      resultsHidden: json['resultsHidden'] == true,
      anonymous: json['anonymous'] == true,
      options: (json['options'] as List)
          .cast<Map<String, dynamic>>()
          .map(
            (o) => FeedPollOption(
              id: o['id'] as String,
              label: o['label'] as String? ?? '',
              votes: (o['votes'] as num?)?.toInt() ?? 0,
            ),
          )
          .toList(),
    );
  }

  /// A reply and the answers the forum nested under it.
  FeedReply reply(Map<String, dynamic> json) {
    final author = this.author(json['author'] as Map<String, dynamic>);
    final attachment = _map(json['attachment']);
    final uploadId = attachment?['uploadId'] as String?;
    final created = DateTime.parse(json['createdAt'] as String);
    final editedAt = DateTime.tryParse(json['editedAt'] as String? ?? '');
    final mine = reactionKindFromApi(json['myReaction'] as String?) ?? (json['myVote'] == 1 ? ReactionKind.like : null);
    final url = uploadId == null ? null : AppConfig.absoluteUrl('/uploads/$uploadId', apiBase: apiBase);
    return FeedReply(
      id: json['id'] as String,
      author: author,
      body: plainText(json['bodyHtml'] as String? ?? ''),
      createdAt: created,
      meta: organisationOf(author.headline),
      role: roleOf(author.headline),
      likes: (json['likes'] as num?)?.toInt() ?? 0,
      liked: mine != null,
      myReaction: mine,
      reactionCounts: reactionCountsOf(json['reactions']),
      parentId: json['parentId'] as String?,
      canEdit: json['canEdit'] == true,
      accepted: json['accepted'] == true,
      pending: json['moderation'] == 'PENDING',
      attachmentName: uploadId == null ? null : (attachment?['fileName'] as String? ?? uploadId),
      attachmentUrl: url,
      photo: url != null && isPicture(uploadId!) ? FeedPicture.network(url) : null,
      edited: editedAt != null,
      editedAt: editedAt,
      hiddenByMe: json['hiddenByMe'] == true,
      bodyHtml: json['bodyHtml'] as String?,
      mentions: mentionsIn(json['bodyHtml'] as String?),
      children: (json['children'] as List? ?? const []).cast<Map<String, dynamic>>().map(reply).toList(),
    );
  }

  /// Why the timeline ranked a post (`TimelineReasonDto`); null on a forum list, which carries none.
  TimelineReason? reason(Map<String, dynamic>? json) {
    if (json == null) return null;
    final actor = _map(json['actor']);
    final followedBy = _map(json['followedBy']);
    return TimelineReason(
      source: timelineSourceFromApi(json['source']),
      actor: actor == null ? null : author(actor),
      action: switch (json['action']) {
        'REACTED' => TimelineAction.reacted,
        'COMMENTED' => TimelineAction.commented,
        _ => null,
      },
      reaction: reactionKindFromApi(json['reaction'] as String?),
      followedBy: followedBy == null ? null : author(followedBy),
      topic: json['topic'] as String?,
      group: json['group'] as String?,
      inGroup: json['inGroup'] == true,
      degree: (json['degree'] as num?)?.toInt(),
      mutualCount: (json['mutualCount'] as num?)?.toInt() ?? 0,
    );
  }

  /// How many reacted with each kind (`reactions`): kinds the app does not know are left out of the per-kind counts
  /// (the total, `likes`, still counts them); a retired Sustainable adds to Like.
  static Map<ReactionKind, int> reactionCountsOf(Object? json) {
    final counts = <ReactionKind, int>{};
    if (json is! Map) return counts;
    for (final e in json.entries) {
      final kind = reactionKindFromApi(e.key as String?);
      final n = (e.value as num?)?.toInt() ?? 0;
      if (kind != null && n > 0) counts[kind] = (counts[kind] ?? 0) + n;
    }
    return counts;
  }

  /// The post a repost with words carries. Its "+ Follow" ([RepostedPost.showFollow]) is worked out as the card's own
  /// is: offered for anyone the reader ([viewerId]) does not follow ([following]) and is not.
  RepostedPost? _repostOf(Map<String, dynamic>? json, {Set<String> following = const {}}) {
    if (json == null || json['id'] == null || json['author'] == null) return null;
    final by = author(json['author'] as Map<String, dynamic>);
    return RepostedPost(
      id: json['id'] as String,
      slug: json['slug'] as String? ?? '',
      title: json['title'] as String? ?? '',
      excerpt: json['excerpt'] as String? ?? '',
      kind: threadKindFromApi(json['kind'] as String?),
      author: by,
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      images: [for (final name in json['images'] as List? ?? const []) ?picture(name as String?)],
      imageAlts: [for (final alt in json['imageAlts'] as List? ?? const []) alt is String ? alt : ''],
      videos: [for (final path in json['videos'] as List? ?? const []) ?upload(path as String?)],
      article: _article(_map(json['article'])),
      showFollow: viewerId != null && by.id != viewerId && !following.contains(by.id),
    );
  }

  /// A whole post's (`ForumThreadDto`) attachment when it is not a picture: portal `main` sends a document only there,
  /// never as the card's `file` (the LinkedIn pass sends both, and `file` wins). A picture, by its name or its stored
  /// file, is one of the post's photos ([photoPaths]), never a document.
  static Map<String, dynamic>? _document(Map<String, dynamic>? attachment) {
    final id = attachment?['uploadId'] as String?;
    if (id == null || id.isEmpty || isPicture(id)) return null;
    final name = attachment!['fileName'] as String?;
    return name != null && isPicture(name) ? null : attachment;
  }

  FeedFile? _file(Map<String, dynamic>? json) {
    final uploadId = json?['uploadId'] as String?;
    if (uploadId == null || uploadId.isEmpty) return null;
    return FeedFile(
      uploadId: uploadId,
      fileName: json!['fileName'] as String?,
      fileSize: (json['fileSize'] as num?)?.toInt(),
      url: upload(uploadId),
    );
  }

  FeedArticle? _article(Map<String, dynamic>? json) {
    if (json == null || json['id'] == null) return null;
    final cover = AppConfig.absoluteUrl(json['coverUrl'] as String?, apiBase: apiBase);
    return FeedArticle(
      id: json['id'] as String,
      slug: json['slug'] as String? ?? '',
      title: json['title'] as String? ?? '',
      excerpt: json['excerpt'] as String? ?? '',
      cover: cover == null ? null : FeedPicture.network(cover),
      readMinutes: ((json['readMinutes'] as num?)?.toInt() ?? 1).clamp(1, 1 << 20),
    );
  }

  /// A celebration's certificate. Its picture and its check are the website's pages (site origin), not uploads.
  FeedAchievement? _achievement(Map<String, dynamic>? json) {
    if (json == null || json['certificateId'] == null) return null;
    final imagePath = json['imagePath'] as String?;
    final logo = AppConfig.absoluteUrl(json['issuerLogoUrl'] as String?, apiBase: apiBase);
    return FeedAchievement(
      certificateId: json['certificateId'] as String,
      title: json['title'] as String? ?? '',
      source: json['source'] as String?,
      issuer: json['issuer'] as String?,
      issuedByIcr: json['issuedByIcr'] == true,
      issuerLogo: logo == null ? null : FeedPicture.network(logo),
      issuedAt: DateTime.tryParse(json['issuedAt'] as String? ?? ''),
      holderId: json['holderId'] as String?,
      holderName: json['holderName'] as String?,
      valid: json['valid'] != false,
      verifyPath: json['verifyPath'] as String?,
      image: imagePath == null || imagePath.isEmpty
          ? null
          : FeedPicture.network(imagePath.startsWith('http') ? imagePath : AppConfig.sitePage(imagePath).toString()),
    );
  }

  FeedGroupRef? _group(Map<String, dynamic>? json) {
    if (json == null || json['id'] == null) return null;
    final logo = AppConfig.absoluteUrl(json['logoUrl'] as String?, apiBase: apiBase);
    return FeedGroupRef(
      id: json['id'] as String,
      slug: json['slug'] as String? ?? '',
      name: json['name'] as String? ?? '',
      kind: switch (json['kind']) {
        'CHAPTER' => FeedGroupKind.chapter,
        'COUNCIL' => FeedGroupKind.council,
        _ => FeedGroupKind.group,
      },
      isPrivate: json['private'] == true,
      logo: logo == null ? null : FeedPicture.network(logo),
      // Only a group's own list sends it; elsewhere it stays unknown (null), never "not an admin".
      authorIsAdmin: json['authorIsAdmin'] is bool ? json['authorIsAdmin'] as bool : null,
    );
  }

  FeedReplyPreview? _latestReply(Map<String, dynamic>? json) {
    if (json == null || json['id'] == null || json['author'] == null) return null;
    final attachment = _map(json['attachment']);
    final uploadId = attachment?['uploadId'] as String?;
    final isPhoto = uploadId != null && isPicture(uploadId);
    return FeedReplyPreview(
      id: json['id'] as String,
      author: author(json['author'] as Map<String, dynamic>),
      excerpt: json['excerpt'] as String? ?? '',
      createdAt: DateTime.tryParse(json['createdAt'] as String? ?? '') ?? DateTime.fromMillisecondsSinceEpoch(0),
      photo: isPhoto ? picture(uploadId) : null,
      attachmentName: uploadId == null || isPhoto ? null : (attachment?['fileName'] as String? ?? uploadId),
    );
  }

  /// A stored file's address: a card's photo arrives as a bare file name (`images[]`, `file.uploadId`), a video as
  /// its `/uploads/<file>` path, an avatar as a path or a full URL. Null for an empty value.
  String? upload(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final v = value.trim();
    if (v.startsWith('http://') || v.startsWith('https://') || v.startsWith('/')) {
      return AppConfig.absoluteUrl(v, apiBase: apiBase);
    }
    return AppConfig.absoluteUrl('/uploads/$v', apiBase: apiBase);
  }

  /// [upload]'s address as a picture; null for an empty value.
  FeedPicture? picture(String? value) {
    final url = upload(value);
    return url == null ? null : FeedPicture.network(url);
  }

  static Map<String, dynamic>? _map(Object? value) => value is Map<String, dynamic> ? value : null;

  static final _mentionAnchor = RegExp(
    r'''<a\b[^>]*?\bhref\s*=\s*["']/members/([^"'#?/\s]+)["'][^>]*>\s*@([^<]+?)\s*</a>''',
    caseSensitive: false,
  );

  /// The members a post's or reply's HTML tags: each `<a href="/members/{id}">@Name</a>`, once.
  static List<Mention> mentionsIn(String? html) {
    if (html == null || html.isEmpty || !html.contains('/members/')) return const [];
    final seen = <Mention>{};
    for (final m in _mentionAnchor.allMatches(html)) {
      final name = decodeEntities(m.group(2)!).trim();
      if (name.isNotEmpty) seen.add(Mention(id: Uri.decodeComponent(m.group(1)!), name: name));
    }
    return seen.toList();
  }

  static final _separator = RegExp(r'\s(?:at|@|·)\s+');

  /// The organisation a headline names, for the line under a reply's name: "General Counsel at Brookfield
  /// Properties" and "Director · Brookfield" both give the part after the separator; a headline with neither
  /// is shown whole.
  static String? organisationOf(String? headline) {
    final text = headline?.trim();
    if (text == null || text.isEmpty) return null;
    final match = RegExp(r'\s(?:at|@|·)\s+(.+)$').firstMatch(text);
    return match?.group(1)?.trim() ?? text;
  }

  /// The role a headline names, for the pill beside a reply's name: "VP Sustainability at Brookfield
  /// Properties" gives "VP Sustainability". A headline with no organisation in it has no role of its own (it is
  /// the line under the name, whole).
  static String? roleOf(String? headline) {
    final text = headline?.trim();
    if (text == null || text.isEmpty) return null;
    final match = _separator.firstMatch(text);
    if (match == null) return null;
    final role = text.substring(0, match.start).trim();
    return role.isEmpty ? null : role;
  }

  /// A category's name as the card's meta line prints it, in the forum's own words ("Other / Specialty Services"):
  /// a label, never a hashtag. A tag a person typed is a real `#tag` and sits under the words.
  static String? topic(String? name) {
    final label = name?.trim();
    return label == null || label.isEmpty ? null : label;
  }

  /// A discussion's photos as `/uploads/<file>` paths, in order and once each: the forum's own list (`images` on a
  /// card, `imageIds` on a discussion, since Nov 2026), a pictured attachment on a server that predates the list,
  /// then any picture written into the body.
  static List<String> photoPaths(Map<String, dynamic> json) {
    final out = <String>[];
    void add(String path) {
      if (!out.contains(path)) out.add(path);
    }

    for (final id in (json['images'] as List? ?? json['imageIds'] as List? ?? const [])) {
      add('/uploads/$id');
    }
    final upload = (json['attachment'] as Map<String, dynamic>?)?['uploadId'] as String?;
    if (upload != null && isPicture(upload)) add('/uploads/$upload');
    imageSources(json['bodyHtml'] as String? ?? '').forEach(add);
    return out;
  }

  static bool isPicture(String file) => RegExp(r'\.(jpe?g|png|webp|gif)$', caseSensitive: false).hasMatch(file);

  /// A photo's name as a caption ("BIM Feasibility Lab.jpg" → "BIM Feasibility Lab"), when it reads as words:
  /// letters and spaces, short. A camera's "IMG_2041.jpg" is no caption.
  static String? caption(String? fileName) {
    if (fileName == null) return null;
    final words = fileName.replaceFirst(RegExp(r'\.[A-Za-z0-9]{2,5}$'), '').replaceAll(RegExp(r'[_-]+'), ' ').trim();
    return RegExp(r"^[A-Za-z][A-Za-z' ]{2,31}$").hasMatch(words) ? words : null;
  }

  /// The `src` of each `<img>` in a body, in order.
  static List<String> imageSources(String html) => [
    for (final m in RegExp(r'''<img\b[^>]*?\bsrc\s*=\s*["']([^"']+)["']''', caseSensitive: false).allMatches(html))
      m.group(1)!,
  ];

  /// The `src` of each `<video>` in a body, in order.
  static List<String> videoSources(String html) => [
    for (final m in RegExp(r'''<video\b[^>]*?\bsrc\s*=\s*["']([^"']+)["']''', caseSensitive: false).allMatches(html))
      m.group(1)!,
  ];

  /// A body without the pictures and videos set in it (a card draws those from its own lists): what `postHtml` is
  /// to a timeline post's body, for a discussion read whole. Paragraphs left empty by it go too.
  static String withoutInlineMedia(String html) => html
      .replaceAll(RegExp(r'<video\b[^>]*>.*?</video>', caseSensitive: false, dotAll: true), '')
      .replaceAll(RegExp(r'<(img|video)\b[^>]*/?>', caseSensitive: false), '')
      .replaceAll(RegExp(r'<p>\s*</p>', caseSensitive: false), '')
      .trim();

  static String decodeEntities(String text) => text
      .replaceAll('&nbsp;', ' ')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll('&quot;', '"')
      .replaceAll('&#39;', "'")
      .replaceAll('&#x27;', "'")
      .replaceAll('&amp;', '&');

  /// A body as plain text, paragraphs on their own lines.
  static String plainText(String html) => decodeEntities(
    html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|li|h\d|blockquote)>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<[^>]+>'), ''),
  ).replaceAll(RegExp(r'\n{2,}'), '\n').trim();

  static String escape(String text) =>
      text.replaceAll('&', '&amp;').replaceAll('<', '&lt;').replaceAll('>', '&gt;').replaceAll('"', '&quot;');

  /// What a person typed, as the forum's HTML: escaped (it is words, not markup), one `<p>` per paragraph (a blank
  /// line), single line breaks kept.
  static String textToHtml(String text) {
    final paragraphs = text.trim().split(RegExp(r'\n\s*\n')).map((p) => p.trim()).where((p) => p.isNotEmpty);
    return paragraphs.map((p) => '<p>${escape(p).replaceAll('\n', '<br>')}</p>').join();
  }

  /// The forum's HTML as text a person can edit: the inverse of [textToHtml] for what the app wrote, and the
  /// words of anything richer the website's editor wrote.
  static String htmlToText(String html) => decodeEntities(
    html
        .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'</(p|div|h\d|blockquote|ul|ol)>', caseSensitive: false), '\n\n')
        .replaceAll(RegExp(r'<li[^>]*>', caseSensitive: false), '• ')
        .replaceAll(RegExp(r'</li>', caseSensitive: false), '\n')
        .replaceAll(RegExp(r'<img\b[^>]*>', caseSensitive: false), '')
        .replaceAll(RegExp(r'<[^>]+>'), ''),
  ).replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}
