/// The post box's rules as pure Dart: the limits the API holds a timeline post to, the "#" being typed, the tags a
/// post's words carry, the schedule's window and how a moment is written, and the box's English (web_behaviour §3.2,
/// api_contract §5.10–§5.11, the website's `PostComposer`, `SchedulePost`, `PollDialog` and `forum.json`).
library;

import '../../feed/feed_models.dart';

/// What a timeline post may be (`TIMELINE_POST_MAX_CHARS`, `MAX_FORUM_IMAGES`, the upload caps, `POST_POLL_LIMITS`).
abstract final class PostLimits {
  /// A post's words, counted as plain text (the API's 400 beyond it).
  static const chars = 3000;

  /// The count shows from 90 % of [chars] (the website's foot).
  static const countFrom = 2700;
  static const photos = 10;
  static const altChars = 1000;
  static const tags = 5;
  static const pictureBytes = 10 * 1024 * 1024;
  static const videoBytes = 50 * 1024 * 1024;
  static const pollQuestion = 140;
  static const pollOption = 30;
  static const pollMinOptions = 2;
  static const pollMaxOptions = 4;

  /// "Poll duration": 1 day, 3 days, 1 week (chosen first), 2 weeks.
  static const pollDays = [1, 3, 7, 14];
  static const pollDefaultDays = 7;
}

/// What a file chooser may offer for each thing a post carries (the API's `forum-attachment` list).
const composerPhotoExtensions = ['png', 'jpg', 'jpeg', 'webp'];

/// One video: MP4, WebM or MOV (50 MB at most).
const composerVideoExtensions = ['mp4', 'webm', 'mov'];

/// One document: PDF, Word or Excel (the website's "PDF, Word or Excel").
const composerDocumentExtensions = ['pdf', 'doc', 'docx', 'xls', 'xlsx'];

/// The extension of [name], lower-case, without the dot ('' when it has none).
String extensionOf(String name) {
  final dot = name.lastIndexOf('.');
  return dot < 0 || dot == name.length - 1 ? '' : name.substring(dot + 1).toLowerCase();
}

// --- English (the website's `forum.json` unless noted) -----------------------------------------------------------

/// The box's English: LinkedIn's where the spec quotes it, else the website's (HOME_TIMELINE.md §1.3), sentence case
/// as LinkedIn writes it (the app's Title Case pass does not reach the timeline).
abstract final class ComposerWords {
  /// LinkedIn's placeholder (spec §6.2, §9).
  static const placeholder = 'Share your thoughts ...';
  static const anyone = 'Anyone';
  static const connections = 'Connections only';
  static const followers = 'Followers';

  /// LinkedIn's third choice of who may comment (its Comment control); the website's pill says "Off".
  static const nobody = 'No one';
  static const post = 'Post';
  static const posting = 'Posting…';
  static const schedule = 'Schedule';
  static const scheduling = 'Scheduling…';
  static const save = 'Save';
  static const saving = 'Saving…';
  static const close = 'Close';
  static const schedulePost = 'Schedule post';
  static const addPhoto = 'Add a photo';
  static const addVideo = 'Add a video';
  static const addDocument = 'Add a document';
  static const createPoll = 'Create a poll';
  static const editPoll = 'Edit poll';
  static const removePoll = 'Remove poll';
  static const more = 'More';
  static const uploading = 'Uploading…';
  static const oneKind = 'A post takes photos, a single video or a document, one kind at a time.';
  static const pollTakesNoMedia = 'A poll stands on its own: it cannot carry photos, a video or a document.';
  static const tooManyPhotos = 'A post takes up to 10 photos; the extra ones were left out.';
  static const videoTooBig = 'A video can be up to 50 MB.';

  /// The API's own refusal of a large file (api_contract §1.3).
  static const fileTooBig = 'A file may be up to 10 MB.';
  static const wrongType = 'Choose PNG, JPEG or WebP pictures, or an MP4, WebM or MOV video.';
  static const pollFixed = "A poll can't be changed once it's posted.";
  static const couldNotPost = 'Could not post that. Try again.';
  static const couldNotOpen = 'The post could not be opened. Try again.';
  static const firstPostsReviewed =
      'Your first few posts are read by a moderator before they go public. Once a couple are approved, everything '
      'you write publishes straight away.';
  static const removePhoto = 'Remove this photo';
  static const editPhoto = 'Edit this photo';
  static const removeVideo = 'Remove the video';
  static const removeDocument = 'Remove the document';
  static const alt = 'ALT';
  static const altTitle = 'Alternative text';
  static const altHelp = 'Describe this photo for people who use a screen reader: what it shows, and any words in it.';
  static const clearTime = 'Clear the scheduled time';
  static const changeTime = 'Change';

  // After the box closes (`forum.ShareUpdateCard`, `forum.PostDialog`, `feed.RepostDialog`).
  static const postLive = 'Your post is on the timeline.';
  static const viewPost = 'View post';
  static const postHeld = 'Your post is with a moderator and goes live once approved.';
  static const postHeldForGroup = "Your post is waiting for the group's managers. You will be told when it is visible.";
  static const reposted = 'Reposted. Your followers will see it on their timelines.';
  static const scheduledSaved = 'Your scheduled post is saved.';
  static const postedNow = 'Your post is up.';

  // Leaving (`forum.PostDialog`).
  static const saveDraftTitle = 'Save this post as a draft?';
  static const saveDraftText = 'The post you started will be here when you return.';
  static const saveDraft = 'Save as draft';
  static const discard = 'Discard';
  static const discardChangesTitle = 'Discard changes?';
  static const discardChangesText = 'The changes you made to this post will be lost.';
  static const discardPostTitle = 'Discard this post?';
  static const discardPostText = 'What you wrote will not be kept.';
  static const keepEditing = 'Keep editing';

  // Post settings (`forum.PostSettingsPills`; the comment heading is the brief's).
  static const whoCanSee = 'Who can see your post?';
  static const whoCanComment = 'Who can comment?';
  static const anyoneHint = 'Anyone on or off ICR';
  static const followersHint = 'Only the members who follow you';
  static const done = 'Done';

  // A place to post to (GROUPS.md §2.21): a group's own box, and "Post to … Group" in Home's (the website's
  // `forum.PostComposer.placeholder`, `forum.PostSettingsPills` and `groups.GroupPage.posted`).
  /// The placeholder of a box fixed to a place: the website's group box (ICR has no per-group prompt, LI-MEM §9.2).
  static const groupPlaceholder = 'What do you want to talk about?';

  /// The line after posting to one of the reader's member groups from Home's box.
  static const postedToGroup = 'Posted to the group.';

  /// The row under "Who can see your post?" that leads to the reader's places.
  static const group = 'Group';

  /// The places panel's title, and its back arrow.
  static const postToGroup = 'Post to a group';
  static const back = 'Back';

  /// The places panel's sub-headings.
  static const myGroups = 'My groups';
  static const myChapters = 'My chapters';
  static const myCouncils = 'My councils';

  /// Under a private member group's name in the places panel.
  static const privateGroupHint = 'Private group: only its members will see it';

  // Mentions (the app's own "@" picker words, `mention_widgets.dart`).
  static const searchingPeople = 'Searching people…';
  static const searchFailed = 'Unable to search people. Try again.';
  static const typeAName = 'Type a name to tag someone.';
  static const noOneFound = 'No one found.';

  static String uploadFailed(String name) => 'Could not upload $name. Try again.';

  /// "2,950 characters left", "1 character left", "-5 characters left" (ICU's English plural reads the number's
  /// size, so -1 is "one").
  static String charsLeft(int left) => '${_grouped(left)} ${left.abs() == 1 ? 'character' : 'characters'} left';
  static String audience(PostAudience a) => switch (a) {
    PostAudience.anyone => anyone,
    PostAudience.connections => connections,
    PostAudience.followers => followers,
  };
  static String scope(CommentScope s) => switch (s) {
    CommentScope.anyone => anyone,
    CommentScope.connections => connections,
    CommentScope.nobody => nobody,
  };

  /// The line under the name, where LinkedIn's says "Add collaborators" (HOME_TIMELINE.md §1.12).
  static String comments(CommentScope s) => 'Comments: ${scope(s)}';
  static String pollRuns(int days) => 'Poll runs for ${pollDuration(days)}';
  static String pollDuration(int days) => switch (days) {
    1 => '1 day',
    3 => '3 days',
    7 => '1 week',
    14 => '2 weeks',
    _ => '$days days',
  };
  static String reposting(String name) => 'The post by $name that you are reposting';
  static String scheduledFor(String when) => 'Scheduled for $when';
  static String scheduledAt(String when) => 'Your post is scheduled for $when.';
  static String photoN(int index, int count) => 'Photo $index of $count';
  static String altFor(int index) => 'Alternative text for photo $index';

  static String _grouped(int n) {
    final digits = n.abs().toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');
    return n < 0 ? '-$digits' : digits;
  }
}

// --- "#" ---------------------------------------------------------------------------------------------------------------

/// A `#topic` in a post's words: "#" at the start or after a space or "(", then 2 to 32 letters, digits or "_" (the
/// website's `hashtagsIn` and its link rule).
final hashtagPattern = RegExp(r'(^|[\s(])#([\p{L}\p{N}_]{2,32})', unicode: true);

/// The `#topics` typed in [text], lower-case, once each, in the order written: what becomes the post's tags.
List<String> hashtagsIn(String text) {
  final found = <String>[];
  for (final m in hashtagPattern.allMatches(text)) {
    final tag = m.group(2)!.toLowerCase();
    if (!found.contains(tag)) found.add(tag);
  }
  return found;
}

/// The "#" being typed right before the caret: where the "#" is, and what follows it.
class HashtagQuery {
  const HashtagQuery({required this.start, required this.text});

  /// Where the "#" is in the words.
  final int start;

  /// What follows it up to the caret, lower-case for matching.
  final String text;

  int get end => start + 1 + text.length;

  @override
  bool operator ==(Object other) => other is HashtagQuery && other.start == start && other.text == text;

  @override
  int get hashCode => Object.hash(start, text);
}

final _tagChar = RegExp(r'[\p{L}\p{N}_]', unicode: true);

/// The "#partial" right before [caret] in [text], or null: the website's `hashAtCaret` (a "#" at the start or after a
/// space or "(", up to 32 letters after it).
HashtagQuery? hashtagQueryAt(String text, int caret) {
  if (caret < 1 || caret > text.length) return null;
  var i = caret - 1;
  while (i >= 0 && _tagChar.hasMatch(text[i])) {
    i--;
  }
  if (i < 0 || text[i] != '#') return null;
  final typed = text.substring(i + 1, caret);
  if (typed.length > 32) return null;
  if (i > 0 && !RegExp(r'[\s(]').hasMatch(text[i - 1])) return null;
  return HashtagQuery(start: i, text: typed);
}

/// [text] with the typed "#partial" replaced by "#tag " (a space after it, unless one follows), and the caret after.
({String text, int caret}) insertHashtag(String text, HashtagQuery query, int caret, String tag) {
  final before = text.substring(0, query.start);
  final after = text.substring(caret.clamp(query.start, text.length));
  final spaced = after.isNotEmpty && RegExp(r'^[\s.,;:!?)]').hasMatch(after);
  final written = '#$tag${spaced ? '' : ' '}';
  return (text: '$before$written$after', caret: before.length + written.length);
}

/// What the "#" list offers for [partial]: the tags the reader follows, then the month's trending ones, once each,
/// that start with what was typed and are not it already; six at most (the website's `HashtagMenu`).
List<String> hashtagChoices({
  required List<String> following,
  required List<String> trending,
  required String partial,
  int shown = 6,
}) {
  final pool = <String>[];
  for (final tag in [...following, ...trending]) {
    final t = tag.toLowerCase();
    if (!pool.contains(t)) pool.add(t);
  }
  final p = partial.toLowerCase();
  return pool.where((t) => t.startsWith(p) && t != p).take(shown).toList();
}

// --- the schedule (`packages/shared/src/schedule.ts`, `components/articles/scheduleTime.ts`) -------------------------

/// Why a time cannot be used: [invalid] (none), [tooSoon] (under 10 minutes ahead) or [tooFar] (over 3 months).
enum ScheduleProblem { invalid, tooSoon, tooFar }

/// When a post may be scheduled for: the API's one window for posts and articles (`schedule.ts`), checked here with no
/// leeway so a time the box accepted is not refused a second later.
abstract final class ScheduleWindow {
  static const minMinutes = 10;
  static const maxMonths = 3;

  static DateTime earliest(DateTime now) => now.add(const Duration(minutes: minMinutes));

  /// Three calendar months on, as the API counts them: JavaScript's `setUTCMonth(+3)`, whose day runs over into the
  /// next month as Dart's `DateTime.utc` does (30 Nov + 3 months is 2 Mar).
  static DateTime latest(DateTime now) {
    final u = now.toUtc();
    return DateTime.utc(u.year, u.month + maxMonths, u.day, u.hour, u.minute, u.second, u.millisecond);
  }

  /// Why [at] cannot be used now, or null when it can (screens check with no leeway; the API allows 2 minutes).
  static ScheduleProblem? problem(DateTime? at, DateTime now) {
    if (at == null) return ScheduleProblem.invalid;
    if (at.isBefore(earliest(now))) return ScheduleProblem.tooSoon;
    if (at.isAfter(latest(now))) return ScheduleProblem.tooFar;
    return null;
  }

  /// What the fields open on: the next quarter hour at least an hour away, on the reader's clock.
  static DateTime suggested(DateTime now) {
    const quarter = 15 * 60 * 1000;
    final ms = now.add(const Duration(hours: 1)).millisecondsSinceEpoch;
    return DateTime.fromMillisecondsSinceEpoch(((ms + quarter - 1) ~/ quarter) * quarter);
  }

  static String sentence(ScheduleProblem problem) => switch (problem) {
    ScheduleProblem.invalid => 'Choose a date and a time.',
    ScheduleProblem.tooSoon => 'Choose a time at least $minMinutes minutes from now.',
    ScheduleProblem.tooFar => 'Choose a time within the next $maxMonths months.',
  };
}

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "Wed, 25 Nov, 3:15 pm" on the reader's clock, the year named only when it is not this one (the website's
/// `scheduleLabel` in English).
String scheduleLabel(DateTime at, DateTime now) {
  final d = at.toLocal();
  final year = d.year == now.toLocal().year ? '' : ' ${d.year}';
  return '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]}$year, ${clockLabel(d)}';
}

/// "Wed, 25 Nov 2026": the date field's words.
String dayLabel(DateTime at) {
  final d = at.toLocal();
  return '${_weekdays[d.weekday - 1]}, ${d.day} ${_months[d.month - 1]} ${d.year}';
}

/// "3:15 pm": the time field's words.
String clockLabel(DateTime at) {
  final d = at.toLocal();
  final hour = d.hour % 12 == 0 ? 12 : d.hour % 12;
  return '$hour:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'am' : 'pm'}';
}
