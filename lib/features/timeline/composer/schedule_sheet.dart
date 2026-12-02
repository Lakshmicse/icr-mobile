import 'package:flutter/material.dart';

import '../../../core/api/api_error.dart';
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import 'composer_environment.dart';
import 'composer_look.dart';
import 'composer_rules.dart';
import 'composer_sheets.dart';
import 'post_box.dart';

/// LinkedIn's "Schedule post", opened from the clock (HOME_TIMELINE.md §1.12, the website's `SchedulePost`; only on
/// a server with the LinkedIn pass, §1.14): two tabs, "Schedule post" and "Scheduled (N)". The first holds the date
/// and the time (10 minutes to 3 months ahead), the line that reads the moment back or says what is wrong with it,
/// and Confirm, which hands the time to the box (its pill then reads Schedule). The second lists the reader's
/// scheduled posts (`GET /forum/scheduled-posts`), each to edit, reschedule (or put up now) or delete.
///
/// [problem] opens it on the time the box holds with the reason it can no longer be used. [onEdit] opens a scheduled
/// post in the box; [onNotice] is told what changed on the list.
Future<void> showScheduleSheet(
  BuildContext context, {
  required PostBox box,
  required ComposerEnvironment environment,
  required ValueChanged<ScheduledPost> onEdit,
  required ValueChanged<String> onNotice,
}) => showComposeSheet<void>(
  context,
  builder: (context) => _ScheduleSheet(box: box, environment: environment, onEdit: onEdit, onNotice: onNotice),
);

/// The step's English (the website's `forum.SchedulePost`).
abstract final class ScheduleWords {
  static const title = 'Schedule post';
  static const scheduled = 'Scheduled';
  static const date = 'Date*';
  static const time = 'Time*';
  static const confirm = 'Confirm';
  static const loadFailed = 'Your scheduled posts could not be loaded. Try again in a moment.';
  static const emptyTitle = 'No scheduled posts';
  static const emptyText =
      'Posts you schedule wait here until their time. You can edit, reschedule or delete them before they go up.';
  static const pollOnly = 'A poll';
  static const noWords = 'A post with no words';
  static const edit = 'Edit post';
  static const reschedule = 'Reschedule';
  static const delete = 'Delete';
  static const cancel = 'Cancel';
  static const postNow = 'Post now';
  static const saveTime = 'Save time';
  static const deleteTitle = 'Delete scheduled post?';
  static const deleteText = "It will not be posted, and this can't be undone.";
  static const actionFailed = 'That did not work. Try again.';
  static const deleted = 'Your scheduled post was deleted.';

  static String scheduledCount(int count) => 'Scheduled ($count)';
  static String postingAt(String when) => 'Posting at $when';
  static String willPostOn(String when) => 'Will post on $when';
  static String rescheduled(String when) => 'Your post is rescheduled for $when.';
  static String photosOnly(int count) => count == 1 ? 'A post with a photo' : 'A post with $count photos';
}

class _ScheduleSheet extends StatefulWidget {
  const _ScheduleSheet({required this.box, required this.environment, required this.onEdit, required this.onNotice});

  final PostBox box;
  final ComposerEnvironment environment;
  final ValueChanged<ScheduledPost> onEdit;
  final ValueChanged<String> onNotice;

  @override
  State<_ScheduleSheet> createState() => _ScheduleSheetState();
}

class _ScheduleSheetState extends State<_ScheduleSheet> {
  var _listTab = false;
  late DateTime _at = widget.box.scheduleAt ?? ScheduleWindow.suggested(widget.environment.now());
  List<ScheduledPost>? _posts;
  bool _failed = false;

  TimelineController get _timeline => widget.box.timeline;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final posts = await _timeline.repository.scheduledPosts();
      if (!mounted) return;
      setState(() {
        _posts = posts;
        _failed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  void _confirm() {
    if (ScheduleWindow.problem(_at, widget.environment.now()) != null) return;
    widget.box.setSchedule(_at);
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.environment.now();
    final posts = _posts;
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.85),
      child: Column(
        key: const ValueKey('composer-schedule'),
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            height: LiLook.tabRow,
            child: Row(
              children: [
                _Tab(
                  key: const ValueKey('composer-schedule-tab'),
                  label: ScheduleWords.title,
                  selected: !_listTab,
                  onTap: () => setState(() => _listTab = false),
                ),
                _Tab(
                  key: const ValueKey('composer-scheduled-tab'),
                  label: posts == null ? ScheduleWords.scheduled : ScheduleWords.scheduledCount(posts.length),
                  selected: _listTab,
                  onTap: () => setState(() => _listTab = true),
                ),
              ],
            ),
          ),
          const Divider(height: LiLook.hairline, thickness: LiLook.hairline, color: LiLook.divider),
          if (!_listTab)
            Padding(
              padding: const EdgeInsets.fromLTRB(LiLook.sheetPad, LiLook.sheetPad, LiLook.sheetPad, LiLook.sheetPad),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  ScheduleFields(
                    prefix: 'composer-schedule',
                    at: _at,
                    now: now,
                    environment: widget.environment,
                    onChanged: (at) => setState(() => _at = at),
                  ),
                  const SizedBox(height: 24),
                  ComposeSheetButton(
                    key: const ValueKey('composer-schedule-confirm'),
                    label: ScheduleWords.confirm,
                    filled: true,
                    onTap: ScheduleWindow.problem(_at, now) == null ? _confirm : null,
                  ),
                ],
              ),
            )
          else
            Flexible(child: _list(now)),
        ],
      ),
    );
  }

  Widget _list(DateTime now) {
    final posts = _posts;
    if (_failed) {
      return const _Note(key: ValueKey('composer-scheduled-failed'), text: ScheduleWords.loadFailed);
    }
    if (posts == null) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(
          child: SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.blue)),
        ),
      );
    }
    if (posts.isEmpty) {
      return Padding(
        key: const ValueKey('composer-scheduled-empty'),
        padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const LiIcon(LiGlyph.clock, size: 38, color: LiLook.secondary),
            const SizedBox(height: 8),
            Text(ScheduleWords.emptyTitle, style: LiType.sendTitle, textAlign: TextAlign.center),
            const SizedBox(height: 4),
            Text(
              ScheduleWords.emptyText,
              style: LiType.repliesNotice,
              textHeightBehavior: liParagraph,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      );
    }
    return ListView.separated(
      key: const ValueKey('composer-scheduled-list'),
      shrinkWrap: true,
      padding: EdgeInsets.zero,
      itemCount: posts.length,
      separatorBuilder: (_, _) => const Padding(
        padding: EdgeInsets.symmetric(horizontal: LiLook.dividerInset),
        child: Divider(height: LiLook.hairline, thickness: LiLook.hairline, color: LiLook.divider),
      ),
      itemBuilder: (context, i) => _ScheduledRow(
        key: ValueKey('composer-scheduled:${posts[i].post.id}'),
        scheduled: posts[i],
        timeline: _timeline,
        environment: widget.environment,
        editingThis: posts[i].post.id == widget.box.editing?.id,
        onEdit: () {
          Navigator.of(context).pop();
          widget.onEdit(posts[i]);
        },
        onMoved: (sentence) {
          widget.onNotice(sentence);
          _load();
        },
      ),
    );
  }
}

class _Tab extends StatelessWidget {
  const _Tab({super.key, required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    selected: selected,
    label: label,
    excludeSemantics: true,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: LiLook.sheetPad),
        // The selected tab's underline spans its words and sits on the rule under the tabs (the Reactions sheet's
        // indicator, spec §5.5, in the primary ink).
        child: IntrinsicWidth(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Center(
                  child: Text(
                    label,
                    style: selected ? LiType.sendTitle : LiType.sendTitle.copyWith(color: LiLook.secondary),
                  ),
                ),
              ),
              Container(height: LiLook.tabUnderline, color: selected ? LiLook.text : null),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The date and the time a post goes up, one under the other, and the line that reads the moment back ("Posting at
/// Wed, 25 Nov, 3:15 pm") or says what is wrong with it. Each field opens the phone's picker; the date is offered only
/// within the window (10 minutes to 3 months ahead).
class ScheduleFields extends StatelessWidget {
  const ScheduleFields({
    super.key,
    required this.prefix,
    required this.at,
    required this.now,
    required this.environment,
    required this.onChanged,
  });

  final String prefix;
  final DateTime at;
  final DateTime now;
  final ComposerEnvironment environment;
  final ValueChanged<DateTime> onChanged;

  Future<void> _pickDate(BuildContext context) async {
    final first = ScheduleWindow.earliest(now).toLocal();
    final last = ScheduleWindow.latest(now).toLocal();
    final local = at.toLocal();
    final firstDay = DateTime(first.year, first.month, first.day);
    final lastDay = DateTime(last.year, last.month, last.day);
    final today = DateTime(local.year, local.month, local.day);
    final initial = today.isBefore(firstDay) ? firstDay : (today.isAfter(lastDay) ? lastDay : today);
    final day = await environment.pickDate(context, initial: initial, first: firstDay, last: lastDay);
    if (day == null) return;
    onChanged(DateTime(day.year, day.month, day.day, local.hour, local.minute));
  }

  Future<void> _pickTime(BuildContext context) async {
    final local = at.toLocal();
    final time = await environment.pickTime(
      context,
      initial: TimeOfDay(hour: local.hour, minute: local.minute),
    );
    if (time == null) return;
    onChanged(DateTime(local.year, local.month, local.day, time.hour, time.minute));
  }

  @override
  Widget build(BuildContext context) {
    final problem = ScheduleWindow.problem(at, now);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _PickerField(
          key: ValueKey('$prefix-date'),
          label: ScheduleWords.date,
          value: dayLabel(at),
          onTap: () => _pickDate(context),
        ),
        const SizedBox(height: 16),
        _PickerField(
          key: ValueKey('$prefix-time'),
          label: ScheduleWords.time,
          value: clockLabel(at),
          onTap: () => _pickTime(context),
        ),
        const SizedBox(height: 4),
        Semantics(
          liveRegion: true,
          child: Text(
            problem == null ? ScheduleWords.postingAt(scheduleLabel(at, now)) : ScheduleWindow.sentence(problem),
            key: ValueKey('$prefix-line'),
            style: LiType.commentHint.copyWith(color: problem == null ? LiLook.text : ComposerLook.danger),
          ),
        ),
      ],
    );
  }
}

/// A field that opens a picker: the label above (14 sp #666666), the value in a 40 dp box with a 1 dp outline.
class _PickerField extends StatelessWidget {
  const _PickerField({super.key, required this.label, required this.value, required this.onTap});

  final String label;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: '${label.replaceAll('*', '')}, $value',
    excludeSemantics: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: LiType.commentHint),
        const SizedBox(height: 4),
        Material(
          color: LiLook.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(LiLook.fieldRadius),
            side: const BorderSide(color: LiLook.secondary, width: LiLook.hairline),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: SizedBox(
              height: ComposerLook.fieldHeight,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text(value, style: LiType.fieldInput),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

/// One scheduled post: when it goes up, its opening words, and Edit post, Reschedule and Delete. The one the box is
/// editing offers none of them: it is already open, and the box's own foot moves its time.
class _ScheduledRow extends StatefulWidget {
  const _ScheduledRow({
    super.key,
    required this.scheduled,
    required this.timeline,
    required this.environment,
    required this.editingThis,
    required this.onEdit,
    required this.onMoved,
  });

  final ScheduledPost scheduled;
  final TimelineController timeline;
  final ComposerEnvironment environment;
  final bool editingThis;
  final VoidCallback onEdit;

  /// The list changed: the sentence to show, then the list is read again.
  final ValueChanged<String> onMoved;

  @override
  State<_ScheduledRow> createState() => _ScheduledRowState();
}

class _ScheduledRowState extends State<_ScheduledRow> {
  bool _moving = false;
  bool _busy = false;
  String? _failure;
  late DateTime _at = widget.scheduled.at;

  TimelineController get _timeline => widget.timeline;

  String get _what {
    final post = widget.scheduled.post;
    final words = post.body.trim();
    if (words.isNotEmpty) return words;
    if (post.images.isNotEmpty) return ScheduleWords.photosOnly(post.images.length);
    if (post.poll != null) return ScheduleWords.pollOnly;
    return ScheduleWords.noWords;
  }

  Future<void> _move(DateTime? at) async {
    setState(() {
      _busy = true;
      _failure = null;
    });
    final now = widget.environment.now();
    try {
      await _timeline.repository.reschedule(widget.scheduled.post.id, at);
      if (at == null) _timeline.insertOwnPost(widget.scheduled.post);
      if (!mounted) return;
      setState(() {
        _busy = false;
        _moving = false;
      });
      widget.onMoved(at == null ? ComposerWords.postedNow : ScheduleWords.rescheduled(scheduleLabel(at, now)));
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = _sentence(e);
      });
    }
  }

  Future<void> _delete() async {
    final sure = await showComposeSheet<bool>(
      context,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ComposeSheetTitle(ScheduleWords.deleteTitle),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.sheetPad),
            child: Text(ScheduleWords.deleteText, style: LiType.repliesNotice, textHeightBehavior: liParagraph),
          ),
          Padding(
            padding: const EdgeInsets.all(LiLook.sheetPad),
            child: Row(
              children: [
                Expanded(
                  child: ComposeSheetButton(label: ScheduleWords.cancel, onTap: () => Navigator.of(context).pop(false)),
                ),
                const SizedBox(width: LiLook.sheetButtonGap),
                Expanded(
                  child: ComposeSheetButton(
                    key: const ValueKey('composer-scheduled-delete-confirm'),
                    label: ScheduleWords.delete,
                    filled: true,
                    onTap: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() {
      _busy = true;
      _failure = null;
    });
    try {
      await _timeline.repository.deleteThread(widget.scheduled.post.id);
      if (!mounted) return;
      setState(() => _busy = false);
      widget.onMoved(ScheduleWords.deleted);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _failure = _sentence(e);
      });
    }
  }

  static String _sentence(Object error) {
    final e = ApiError.from(error);
    return e.statusCode == null || e.statusCode! >= 500 ? ScheduleWords.actionFailed : e.message;
  }

  @override
  Widget build(BuildContext context) {
    final now = widget.environment.now();
    final id = widget.scheduled.post.id;
    final idle = !_busy && !widget.editingThis;
    return Padding(
      padding: const EdgeInsets.fromLTRB(LiLook.sheetPad, 12, LiLook.sheetPad, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const LiIcon(LiGlyph.clock, size: 16, color: LiLook.secondary),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  ScheduleWords.willPostOn(scheduleLabel(widget.scheduled.at, now)),
                  style: LiType.composerSubline,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            _what,
            style: widget.scheduled.post.body.trim().isEmpty ? LiType.repliesNotice : LiType.body,
            textHeightBehavior: liParagraph,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              _Action(
                key: ValueKey('composer-scheduled-edit:$id'),
                label: ScheduleWords.edit,
                onTap: idle ? widget.onEdit : null,
              ),
              _Action(
                key: ValueKey('composer-reschedule:$id'),
                label: ScheduleWords.reschedule,
                onTap: idle
                    ? () => setState(() {
                        _at = widget.scheduled.at;
                        _failure = null;
                        _moving = !_moving;
                      })
                    : null,
              ),
              _Action(
                key: ValueKey('composer-scheduled-delete:$id'),
                label: ScheduleWords.delete,
                onTap: idle ? _delete : null,
              ),
            ],
          ),
          if (_moving) ...[
            const SizedBox(height: 8),
            ScheduleFields(
              prefix: 'composer-reschedule-$id',
              at: _at,
              now: now,
              environment: widget.environment,
              onChanged: (at) => setState(() => _at = at),
            ),
            const SizedBox(height: 12),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                _Action(
                  label: ScheduleWords.cancel,
                  muted: true,
                  onTap: _busy ? null : () => setState(() => _moving = false),
                ),
                _Action(
                  key: ValueKey('composer-post-now:$id'),
                  label: ScheduleWords.postNow,
                  onTap: _busy ? null : () => _move(null),
                ),
                _Action(
                  key: ValueKey('composer-save-time:$id'),
                  label: _busy ? ComposerWords.saving : ScheduleWords.saveTime,
                  onTap: _busy || ScheduleWindow.problem(_at, now) != null ? null : () => _move(_at),
                ),
              ],
            ),
          ],
          if (_failure != null) ...[
            const SizedBox(height: 8),
            Text(
              _failure!,
              key: ValueKey('composer-scheduled-failure:$id'),
              style: LiType.commentHint.copyWith(color: ComposerLook.danger),
            ),
          ],
        ],
      ),
    );
  }
}

/// A text action of a scheduled post: 14 sp 600 #0A66C2 (the comment's "Follow"), grey when it cannot be pressed.
class _Action extends StatelessWidget {
  const _Action({super.key, required this.label, required this.onTap, this.muted = false});

  final String label;
  final VoidCallback? onTap;
  final bool muted;

  @override
  Widget build(BuildContext context) {
    final color = onTap == null ? LiLook.disabledText : (muted ? LiLook.secondary : LiLook.blue);
    return Semantics(
      button: true,
      enabled: onTap != null,
      label: label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(0, 8, 16, 8),
          child: Text(label, style: LiType.pill.copyWith(color: color)),
        ),
      ),
    );
  }
}

class _Note extends StatelessWidget {
  const _Note({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(LiLook.sheetPad),
    child: Text(
      text,
      style: LiType.commentHint.copyWith(color: ComposerLook.danger),
      textHeightBehavior: liParagraph,
    ),
  );
}
