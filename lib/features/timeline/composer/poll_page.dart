import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../look/li_icons.dart';
import '../look/li_look.dart';
import 'composer_environment.dart';
import 'composer_look.dart';
import 'composer_rules.dart';

/// LinkedIn's "Create a poll", a page over the post box (web_behaviour §3.2, the website's `PollDialog`): the
/// question (140 characters), two options to begin with and "Add option" up to four (30 characters each, all
/// different), how long it runs (1 day, 3 days, 1 week, 2 weeks), and the reminder about sensitive questions. Done
/// answers the poll; the X answers null and the box keeps what it had.
Future<ComposerPoll?> openPollPage(BuildContext context, {ComposerPoll? initial}) => Navigator.of(
  context,
).push(MaterialPageRoute<ComposerPoll>(fullscreenDialog: true, builder: (_) => PollPage(initial: initial)));

/// The poll step's page; open it with [openPollPage]. Its English is the website's `forum.PollDialog`.
class PollPage extends StatefulWidget {
  const PollPage({super.key, this.initial});

  /// The poll already in the post, when it is edited.
  final ComposerPoll? initial;

  static const title = 'Create a poll';
  static const question = 'Your question*';
  static const questionHint = 'E.g., How do you commute to work?';
  static const optionHints = [
    'E.g., Public transportation',
    'E.g., Drive myself',
    'E.g., Carpool',
    'E.g., Work from home',
  ];
  static const remove = 'Remove';
  static const addOption = 'Add option';
  static const optionsDiffer = 'Each option must be different.';
  static const duration = 'Poll duration';
  static const sensitive =
      "We don't allow requests for political opinions, medical information or other sensitive data.";

  static String option(int number) => 'Option $number*';

  @override
  State<PollPage> createState() => _PollPageState();
}

class _PollPageState extends State<PollPage> {
  late final TextEditingController _question = TextEditingController(text: widget.initial?.question ?? '');
  late final List<TextEditingController> _options = [
    for (final o in (widget.initial?.options.isNotEmpty ?? false) ? widget.initial!.options : const ['', ''])
      TextEditingController(text: o),
  ];
  late int _days = widget.initial?.days ?? PostLimits.pollDefaultDays;

  @override
  void dispose() {
    _question.dispose();
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  List<String> get _filled => [
    for (final o in _options)
      if (o.text.trim().isNotEmpty) o.text.trim(),
  ];

  bool get _distinct => _filled.map((o) => o.toLowerCase()).toSet().length == _filled.length;

  bool get _ready =>
      _question.text.trim().isNotEmpty &&
      _filled.length >= PostLimits.pollMinOptions &&
      _filled.length == _options.length &&
      _distinct;

  void _done() {
    if (!_ready) return;
    Navigator.of(context).pop(ComposerPoll(question: _question.text.trim(), options: _filled, days: _days));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: LiLook.white,
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              height: LiLook.topBar,
              child: Row(
                children: [
                  _Close(onTap: () => Navigator.of(context).pop()),
                  Expanded(
                    child: Semantics(header: true, child: Text(PollPage.title, style: LiType.sendTitle, maxLines: 1)),
                  ),
                  _DonePill(enabled: _ready, onTap: _done),
                  const SizedBox(width: ComposerLook.headRight),
                ],
              ),
            ),
            const Divider(height: LiLook.hairline, thickness: LiLook.hairline, color: LiLook.divider),
            Expanded(
              child: ListView(
                key: const ValueKey('composer-poll-page'),
                padding: const EdgeInsets.all(LiLook.sheetPad),
                children: [
                  _Field(
                    fieldKey: const ValueKey('composer-poll-question'),
                    label: PollPage.question,
                    hint: PollPage.questionHint,
                    controller: _question,
                    max: PostLimits.pollQuestion,
                    lines: 2,
                    onChanged: () => setState(() {}),
                  ),
                  for (final (i, option) in _options.indexed) ...[
                    const SizedBox(height: 12),
                    _Field(
                      fieldKey: ValueKey('composer-poll-option:$i'),
                      label: PollPage.option(i + 1),
                      hint: PollPage.optionHints[i],
                      controller: option,
                      max: PostLimits.pollOption,
                      onChanged: () => setState(() {}),
                      action: i >= PostLimits.pollMinOptions
                          ? _TextAction(
                              key: ValueKey('composer-poll-remove:$i'),
                              label: PollPage.remove,
                              onTap: () {
                                final gone = _options[i];
                                setState(() => _options.removeAt(i));
                                // Its field lets go of it in this frame; only then may it be disposed.
                                WidgetsBinding.instance.addPostFrameCallback((_) => gone.dispose());
                              },
                            )
                          : null,
                    ),
                  ],
                  if (_options.length < PostLimits.pollMaxOptions) ...[
                    const SizedBox(height: 12),
                    Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _AddOption(onTap: () => setState(() => _options.add(TextEditingController()))),
                    ),
                  ],
                  if (!_distinct) ...[
                    const SizedBox(height: 8),
                    Text(
                      PollPage.optionsDiffer,
                      key: const ValueKey('composer-poll-differ'),
                      style: LiType.commentHint.copyWith(color: ComposerLook.danger),
                    ),
                  ],
                  const SizedBox(height: 20),
                  Text(PollPage.duration, style: LiType.panel),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final days in PostLimits.pollDays)
                        _DurationPill(days: days, chosen: days == _days, onTap: () => setState(() => _days = days)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Text(PollPage.sensitive, style: LiType.composerSubline),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Close extends StatelessWidget {
  const _Close({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: ComposerWords.close,
    excludeSemantics: true,
    child: InkResponse(
      key: const ValueKey('composer-poll-close'),
      onTap: onTap,
      radius: ComposerLook.closeBox / 2,
      child: const SizedBox.square(
        dimension: ComposerLook.closeBox,
        child: Center(child: LiIcon(LiGlyph.close, size: ComposerLook.closeGlyph)),
      ),
    ),
  );
}

/// "Done": the post box's Post pill (grey until the poll is whole).
class _DonePill extends StatelessWidget {
  const _DonePill({required this.enabled, required this.onTap});

  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: enabled,
    label: ComposerWords.done,
    excludeSemantics: true,
    child: GestureDetector(
      key: const ValueKey('composer-poll-done'),
      behavior: HitTestBehavior.opaque,
      onTap: enabled ? onTap : null,
      child: Container(
        constraints: const BoxConstraints(minWidth: LiLook.postPillWidth),
        height: LiLook.roundButton,
        padding: const EdgeInsets.symmetric(horizontal: ComposerLook.postPad),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: enabled ? LiLook.blue : LiLook.divider,
          borderRadius: BorderRadius.circular(LiLook.roundButton / 2),
        ),
        child: Text(ComposerWords.done, style: enabled ? LiType.postButton : LiType.postButtonDisabled),
      ),
    ),
  );
}

/// A labelled field of the step: the label above (14 sp #666666), a box with a 1 dp outline and 4 dp corners, and
/// "used/max" under it at the right.
class _Field extends StatelessWidget {
  const _Field({
    required this.fieldKey,
    required this.label,
    required this.hint,
    required this.controller,
    required this.max,
    required this.onChanged,
    this.lines = 1,
    this.action,
  });

  final Key fieldKey;
  final String label;
  final String hint;
  final TextEditingController controller;
  final int max;
  final int lines;
  final VoidCallback onChanged;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    OutlineInputBorder outline(Color color, double width) => OutlineInputBorder(
      borderRadius: BorderRadius.circular(LiLook.fieldRadius),
      borderSide: BorderSide(color: color, width: width),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: Text(label, style: LiType.commentHint)),
            ?action,
          ],
        ),
        const SizedBox(height: 4),
        TextField(
          key: fieldKey,
          controller: controller,
          style: LiType.fieldInput,
          minLines: lines,
          maxLines: lines == 1 ? 1 : 4,
          inputFormatters: [LengthLimitingTextInputFormatter(max)],
          onChanged: (_) => onChanged(),
          cursorColor: LiLook.text,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: LiType.commentHint,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
            enabledBorder: outline(LiLook.secondary, LiLook.hairline),
            focusedBorder: outline(LiLook.text, 2),
            border: outline(LiLook.secondary, LiLook.hairline),
          ),
        ),
        const SizedBox(height: 4),
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: ListenableBuilder(
            listenable: controller,
            builder: (context, _) => Text('${controller.text.length}/$max', style: LiType.composerSubline),
          ),
        ),
      ],
    );
  }
}

class _TextAction extends StatelessWidget {
  const _TextAction({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: label,
    excludeSemantics: true,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
        child: Text(label, style: LiType.menuRow.copyWith(color: LiLook.secondary)),
      ),
    ),
  );
}

/// "+ Add option": the modules' outlined pill (spec §4.2) with a 16 dp plus.
class _AddOption extends StatelessWidget {
  const _AddOption({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    label: PollPage.addOption,
    excludeSemantics: true,
    child: Material(
      color: LiLook.white,
      shape: const StadiumBorder(
        side: BorderSide(color: LiLook.blue, width: LiLook.hairline),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        key: const ValueKey('composer-poll-add-option'),
        onTap: onTap,
        child: SizedBox(
          height: LiLook.pillButton,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.pillButtonPad),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const LiIcon(LiGlyph.plus, size: 16, color: LiLook.blue),
                const SizedBox(width: 4),
                Text(PollPage.addOption, style: LiType.pill),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}

/// A duration: a 32 dp pill, filled in LinkedIn's selection green when chosen, else outlined in #666666.
class _DurationPill extends StatelessWidget {
  const _DurationPill({required this.days, required this.chosen, required this.onTap});

  final int days;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final label = ComposerWords.pollDuration(days);
    return Semantics(
      button: true,
      selected: chosen,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: chosen ? ComposerLook.chosen : LiLook.white,
        shape: StadiumBorder(
          side: chosen ? BorderSide.none : const BorderSide(color: LiLook.secondary, width: LiLook.hairline),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: ValueKey('composer-poll-duration:$days'),
          onTap: onTap,
          child: SizedBox(
            height: LiLook.pillButton,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: LiLook.pillButtonPad),
              child: Center(widthFactor: 1, child: Text(label, style: chosen ? LiType.postButton : LiType.menuRow)),
            ),
          ),
        ),
      ),
    );
  }
}
