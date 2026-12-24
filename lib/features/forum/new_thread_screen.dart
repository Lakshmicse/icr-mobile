import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import '../../core/util/links.dart';
import '../../core/widgets/detail_sheet.dart';
import '../account/widgets/photo_picker.dart' show editIfPicture;
import '../feed/feed_models.dart';
import '../picture_editor/edit_picture.dart' show canEditPicture;
import 'composer_controller.dart';
import 'forum_file_picker.dart';
import 'forum_models.dart';
import 'forum_repository.dart';
import 'forum_styles.dart';
import 'mentions/mention_controller.dart';
import 'mentions/mention_widgets.dart';
import 'mentions/tag_suggestions.dart';
import 'rich_text_controller.dart';
import 'widgets/forum_bits.dart';
import 'widgets/forum_sheets.dart';
import 'widgets/rich_editor.dart';

/// Opens the composer over the screen that asked, for a new discussion or (with [editing]) to change one. Returns
/// what the forum stored, or null when the reader left without sending. [topicSlug] presets the topic of the page
/// the composer was opened from; [pickFile] stands in for the phone's file chooser.
Future<ForumThread?> openComposer(
  BuildContext context, {
  required ForumRepository repository,
  ForumThread? editing,
  ComposerMode mode = ComposerMode.discussion,
  String? topicSlug,
  String? initialTitle,
  String? initialBody,
  String? repostOfId,
  ForumAttachment? initialAttachment,
  Future<ForumFile?> Function()? pickFile,
  Future<List<ForumFile>> Function()? pickMedia,
}) {
  return Navigator.of(context).push<ForumThread>(
    MaterialPageRoute<ForumThread>(
      fullscreenDialog: true,
      builder: (_) => NewThreadScreen(
        repository: repository,
        editing: editing,
        mode: mode,
        topicSlug: topicSlug,
        initialTitle: initialTitle,
        initialBody: initialBody,
        repostOfId: repostOfId,
        initialAttachment: initialAttachment,
        pickFile: pickFile,
        pickMedia: pickMedia,
      ),
    ),
  );
}

/// The composer, laid out as the website's "Create a post" form (`ThreadComposer`): the two kinds, Category and
/// Sub-category (Optional), Discussion Title (or Your Poll Question), a poll's Answer Options, Discussion Details in a
/// rich-text editor (bold, italic, heading, lists, link), Add Tags and a file (the owner's wording, 12 Nov 2026). Validated as the API's DTO is, showing the API's own refusal, and keeping
/// what was typed when a send fails. One control posts it: the Post in the title bar (Save on an edit).
class NewThreadScreen extends StatefulWidget {
  const NewThreadScreen({
    super.key,
    required this.repository,
    this.editing,
    this.mode = ComposerMode.discussion,
    this.topicSlug,
    this.initialTitle,
    this.initialBody,
    this.repostOfId,
    this.initialAttachment,
    this.pickFile,
    this.pickMedia,
  });

  /// The discussion this post reposts, sent with it.
  final String? repostOfId;

  final ForumRepository repository;
  final ForumThread? editing;
  final ComposerMode mode;
  final String? topicSlug;

  /// A new post that starts from these words (a repost's quote).
  final String? initialTitle;
  final String? initialBody;

  /// A new post that starts with this file attached (a repost's copy of the original's picture).
  final ForumAttachment? initialAttachment;

  /// Asks for a file to attach; the phone's chooser by default.
  final Future<ForumFile?> Function()? pickFile;

  /// Asks for photos and videos (several at once); the phone's chooser by default.
  final Future<List<ForumFile>> Function()? pickMedia;

  @override
  State<NewThreadScreen> createState() => _NewThreadScreenState();
}

class _NewThreadScreenState extends State<NewThreadScreen> {
  late final ComposerController _c = ComposerController(
    repository: widget.repository,
    editing: widget.editing,
    mode: widget.mode,
    initialTitle: widget.initialTitle,
    initialBody: widget.initialBody,
    initialAttachment: widget.initialAttachment,
    repostOfId: widget.repostOfId,
  );
  late final TextEditingController _title = TextEditingController(text: _c.title);
  late final RichTextController _body = RichTextController(doc: _c.doc, maxChars: ForumLimits.bodyMax);

  /// The "@" picker of the details: who may be tagged, and who was.
  late final MentionController _mentions = MentionController(search: (q) => widget.repository.mentionable(q));
  final _tag = TextEditingController();

  /// The Tags field's "@" list: the people and companies a tag being typed may mean (owner, 3 Nov 2026).
  late final TagSuggestController _tagSuggest = TagSuggestController(
    searchPeople: (q) => widget.repository.mentionable(q),
    searchCompanies: (q) => widget.repository.companies(q),
  )..attach(_tag);
  final _options = <TextEditingController>[];
  final _scroll = ScrollController();
  String? _tagNote;
  int _bodyRevision = 0;

  @override
  void initState() {
    super.initState();
    for (final o in _c.pollOptions) {
      _options.add(TextEditingController(text: o));
    }
    _body.addListener(_bodyChanged);
    _bodyRevision = _body.revision;
    _c.start().then((_) => _c.presetTopic(widget.topicSlug));
  }

  @override
  void dispose() {
    _body.removeListener(_bodyChanged);
    _mentions.dispose();
    _tagSuggest.dispose();
    _c.dispose();
    _title.dispose();
    _body.dispose();
    _tag.dispose();
    _scroll.dispose();
    for (final o in _options) {
      o.dispose();
    }
    super.dispose();
  }

  /// The details changed (a word, a mark): the rules read the new document. A selection moving is not a change.
  void _bodyChanged() {
    if (_body.revision == _bodyRevision) return;
    _bodyRevision = _body.revision;
    _c.setMentions(_mentions.mentionsIn(_body.text));
    _c.setDoc(_body.doc);
  }

  Future<void> _send() async {
    // A tag typed and not yet added counts: the reader meant it. A person in it that matched no member holds the
    // post back, so nobody is tagged who would not be told.
    if (_tag.text.trim().isNotEmpty && !await _addTag()) {
      if (mounted && _tagNote != null) showMessage(context, _tagNote!);
      return;
    }
    if (!mounted) return;
    // Only the people whose "@Name" is still in the details are tagged.
    _c.setMentions(_mentions.mentionsIn(_body.text));
    final saved = await _c.send();
    if (!mounted) return;
    if (saved != null) {
      Navigator.of(context).pop(saved);
    } else if (_c.error != null) {
      // The refusal sits at the top: bring it into view, the form stays as typed.
      _scroll.animateTo(0, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    }
  }

  bool _matchingTag = false;

  /// Adds what was typed. A person ("@divyacn") is matched to the member first (`addTypedTags`), so the post names
  /// them by their handle and they are told; one nobody fits stays in the field with a note. True once nothing is
  /// left in the field.
  Future<bool> _addTag() async {
    final typed = _tag.text;
    if (!typed.contains('@')) {
      final note = _c.addTags(typed);
      _tag.clear();
      setState(() => _tagNote = note);
      return true;
    }
    if (_matchingTag) return false;
    setState(() => _matchingTag = true);
    final added = await _c.addTypedTags(typed);
    if (!mounted) return false;
    _tag.value = TextEditingValue(
      text: added.rest,
      selection: TextSelection.collapsed(offset: added.rest.length),
    );
    setState(() {
      _matchingTag = false;
      _tagNote = added.note;
    });
    return added.rest.trim().isEmpty;
  }

  /// A pick from the Tags field's "@" list: the person by their profile handle ("@vinay-kumar" — the API tells them,
  /// and a tap on the tag opens their profile), a company by its name; what was typed is replaced by it.
  void _addTagged(String tag) {
    final note = _c.addTags(tag);
    _tag.clear();
    setState(() => _tagNote = note);
  }

  /// "Add photos or videos": the phone's chooser, several at once; each goes up as it is picked.
  Future<void> _addMedia() async {
    final files = await (widget.pickMedia ?? pickForumMedia)();
    if (files.isEmpty || !mounted) return;
    final problem = await _c.addMedia(files);
    if (problem != null && mounted) showMessage(context, problem);
  }

  /// The pencil on a photo: the picture editor at the photo's own shape (owner, 24 Dec 2026), and the edited photo in
  /// its place.
  Future<void> _editMedia(int index) async {
    final bytes = _c.media[index].bytes;
    if (bytes == null) return;
    final name = _c.media[index].attachment.fileName ?? 'photo.png';
    final unchanged = ForumFile(bytes: bytes, name: name);
    final edited = await editIfPicture(
      context,
      unchanged,
      bytes: bytes,
      name: name,
      max: forumImageMaxBytes,
      rebuild: (b, n) => ForumFile(bytes: b, name: n),
    );
    if (edited == null || identical(edited, unchanged) || !mounted) return;
    final problem = await _c.replaceMedia(index, edited);
    if (problem != null && mounted) showMessage(context, problem);
  }

  Future<void> _attach() async {
    final picker = widget.pickFile ?? pickForumFile;
    final chosen = await picker();
    if (chosen == null || !mounted) return;
    // A photo goes through the picture editor first (owner, 24 Dec 2026), at its own shape; a PDF as it is.
    final file = await editIfPicture(
      context,
      chosen,
      bytes: chosen.bytes,
      name: chosen.name,
      max: forumImageMaxBytes,
      rebuild: (b, n) => ForumFile(bytes: b, name: n),
    );
    if (file == null || !mounted) return;
    final message = await _c.attach(file);
    if (message != null && mounted) showMessage(context, message);
  }

  Future<bool> _confirmLeave() async {
    if (!_c.hasUnsentWork) return true;
    return confirm(
      context,
      title: _c.isEdit ? 'Discard Your Changes?' : 'Discard This Draft?',
      body: _c.isEdit ? 'Your changes will not be saved.' : 'Your draft will be lost.',
      action: 'Discard',
    );
  }

  Future<void> _chooseTopic() async {
    final picked = await showModalBottomSheet<_TopicPick>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      barrierColor: AppColors.sheetScrim,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      clipBehavior: Clip.antiAlias,
      builder: (_) => _TopicSheet(nodes: _c.taxonomy, selectedKey: _c.topicKey, title: 'Category', searchAll: true),
    );
    if (picked == null) return;
    // A hit found under a category fills both boxes, as on the website.
    _c.setTopic(picked.category);
    if (picked.sub != null) _c.setSubtopic(picked.sub);
  }

  Future<void> _chooseSubtopic() async {
    final picked = await showModalBottomSheet<_SubChoice>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.white,
      barrierColor: AppColors.sheetScrim,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
      clipBehavior: Clip.antiAlias,
      builder: (_) => _TopicSheet(
        nodes: _c.subtopics,
        selectedKey: _c.subtopicKey,
        title: 'Sub-category (Optional)',
        allowNone: true,
      ),
    );
    if (picked != null) _c.setSubtopic(picked.node);
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final c = _c;
        // The words the website's form uses, by kind: a new poll, a question being edited, a discussion.
        final poll = c.isPoll;
        final question = c.kind == ThreadKind.question;
        final newPoll = !c.isEdit && poll;
        return PopScope(
          canPop: false,
          onPopInvokedWithResult: (didPop, _) async {
            if (didPop) return;
            final leave = await _confirmLeave();
            if (leave && context.mounted) Navigator.of(context).pop();
          },
          child: Scaffold(
            backgroundColor: Colors.white,
            body: SafeArea(
              bottom: false,
              child: Column(
                children: [
                  _Bar(
                    title: c.isEdit ? 'Edit Discussion' : (c.isPoll ? 'New Poll' : 'New Discussion'),
                    action: c.isEdit ? 'Save' : 'Post',
                    sending: c.sending,
                    onClose: () async {
                      final leave = await _confirmLeave();
                      if (leave && context.mounted) Navigator.of(context).pop();
                    },
                    onAction: _send,
                    enabled: !c.sending && !c.uploading,
                  ),
                  Expanded(
                    child: ListView(
                      controller: _scroll,
                      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
                      padding: const EdgeInsets.fromLTRB(ForumDesign.gutter, 14, ForumDesign.gutter, 28),
                      children: [
                        if (c.error != null) ...[
                          ForumNotice(
                            key: const ValueKey('composer-error'),
                            warn: true,
                            icon: LucideIcons.circleAlert,
                            title: 'Unable to Save',
                            text: c.error!,
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (c.access.requiresApproval && !c.isEdit) ...[
                          const ForumNotice(
                            key: ValueKey('composer-approval'),
                            icon: LucideIcons.clock,
                            text:
                                'A moderator reviews your first few posts before they are published. After a few are approved, your posts are published immediately.',
                          ),
                          const SizedBox(height: 14),
                        ],
                        if (!c.isEdit) ...[_Modes(controller: c), const SizedBox(height: 20)],
                        _TopicField(controller: c, onTopic: _chooseTopic, onSubtopic: _chooseSubtopic),
                        const SizedBox(height: 16),
                        _Field(
                          fieldKey: const ValueKey('composer-title'),
                          controller: _title,
                          label: newPoll ? 'Your Poll Question' : (question ? 'Your Question' : 'Discussion Title'),
                          hint: newPoll
                              ? 'e.g. Which CAFM platform does your team use today?'
                              : (question
                                    ? 'e.g. How are you benchmarking soft services rates across cities?'
                                    : 'e.g. Which measures reduced your energy use the most?'),
                          helper: newPoll
                              ? 'Keep your question clear and focused.'
                              : 'Use a specific title to attract relevant responses.',
                          maxLength: ForumLimits.titleMax,
                          error: c.touched ? c.titleProblem : null,
                          onChanged: c.setTitle,
                          textCapitalization: TextCapitalization.sentences,
                        ),
                        if (newPoll) ...[
                          const SizedBox(height: 16),
                          _PollEditor(controller: c, fields: _options, onChanged: () => setState(() {})),
                        ],
                        const SizedBox(height: 16),
                        Text(
                          c.bodyOptional ? 'Additional Context (Optional)' : 'Discussion Details',
                          style: composerLabelStyle,
                        ),
                        const SizedBox(height: 8),
                        RichEditor(
                          controller: _body,
                          placeholder: newPoll
                              ? 'Provide context to help members understand your question.'
                              : 'Describe your topic, question or experience...',
                          error: c.touched && c.bodyProblem != null,
                          mentions: _mentions,
                        ),
                        if (c.editLosesFormatting && !c.bodyUnchanged)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              'This post has a quote or code from the website that this editor cannot show. Editing the text converts them to plain paragraphs.',
                              key: const ValueKey('composer-rich-note'),
                              style: ForumDesign.meta,
                            ),
                          ),
                        const SizedBox(height: 20),
                        const Divider(height: 1, thickness: 1, color: AppColors.outlineVariant),
                        const SizedBox(height: 20),
                        _Tags(
                          controller: c,
                          field: _tag,
                          note: _tagNote,
                          onAdd: _addTag,
                          suggestions: TagSuggestions(
                            controller: _tagSuggest,
                            onPerson: (p) => _addTagged(tagForPerson(p)),
                            onCompany: (co) => _addTagged(tagForCompany(co)),
                          ),
                        ),
                        const SizedBox(height: 16),
                        _FileRow(controller: c, onAttach: _attach, onMedia: _addMedia, onEditMedia: _editMedia),
                        const SizedBox(height: 22),
                        if (c.attempted && c.problems.isNotEmpty)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Text(
                              c.problems.first,
                              key: const ValueKey('composer-problem'),
                              style: ForumDesign.notice.copyWith(color: AppColors.error),
                            ),
                          ),
                      ],
                    ),
                  ),
                  // The people the "@" in the details may mean, above the keyboard.
                  MentionSuggestions(controller: _mentions, margin: const EdgeInsets.fromLTRB(12, 6, 12, 8)),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar({
    required this.title,
    required this.action,
    required this.sending,
    required this.onClose,
    required this.onAction,
    required this.enabled,
  });

  final String title;
  final String action;
  final bool sending;
  final VoidCallback onClose;
  final VoidCallback onAction;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      decoration: const BoxDecoration(
        color: Colors.white,
        boxShadow: [BoxShadow(color: Color(0x0A000000), blurRadius: 4, offset: Offset(0, 1))],
      ),
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Close',
            child: InkResponse(
              key: const ValueKey('composer-close'),
              onTap: onClose,
              radius: 24,
              child: const SizedBox(
                width: 56,
                height: 56,
                child: Icon(LucideIcons.x, size: 22, color: AppColors.onSurfaceVariant),
              ),
            ),
          ),
          Expanded(
            child: Text(title, style: ForumDesign.sheetTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
          ),
          TextButton(
            key: const ValueKey('composer-bar-send'),
            onPressed: enabled ? onAction : null,
            child: Text(
              action,
              style: ForumDesign.chip.copyWith(
                color: enabled ? AppColors.primary : AppColors.outline,
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
    );
  }
}

/// The heading over a group of controls that is not a field (Details, Options): the website's bold subtitle.
final composerLabelStyle = AppText.plexSans(14, FontWeight.w600, const Color(0xE6000000), lineHeight: 18);

/// An outlined field of the composer, as the website's (Material's) text field: the label sits in the box and
/// floats onto its border, the helper under it is grey, and a field that is missing something is drawn with a red
/// border, never a red line of words.
InputDecoration composerDecoration({
  required String label,
  String? helper,
  String? hint,
  bool error = false,
  bool enabled = true,
  Widget? suffix,
}) {
  OutlineInputBorder border(Color color, [double width = 1]) => OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: BorderSide(color: color, width: width),
  );
  final idle = error ? AppColors.error : AppColors.composerBorder;
  final labelColor = enabled ? const Color(0x99000000) : const Color(0x61000000);
  return InputDecoration(
    labelText: label,
    labelStyle: composerFieldStyle.copyWith(color: labelColor),
    floatingLabelStyle: error ? composerFieldStyle.copyWith(color: AppColors.error) : null,
    hintText: hint,
    hintMaxLines: 1,
    hintStyle: composerFieldStyle.copyWith(color: AppColors.outline),
    helperText: helper,
    helperMaxLines: 3,
    helperStyle: AppText.plexSans(12, FontWeight.w400, const Color(0x99000000), lineHeight: 16),
    counterStyle: ForumDesign.count,
    enabled: enabled,
    suffixIcon: suffix,
    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
    border: border(idle),
    enabledBorder: border(idle, error ? 1.5 : 1),
    focusedBorder: border(error ? AppColors.error : AppColors.primary, 1.5),
    disabledBorder: border(AppColors.outlineVariant),
  );
}

class _Modes extends StatelessWidget {
  const _Modes({required this.controller});

  final ComposerController controller;

  @override
  Widget build(BuildContext context) {
    Widget tile(ComposerMode mode, IconData icon, String label, String hint) {
      final on = controller.mode == mode;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: Material(
            // The chosen mode takes the brand's pale tint; the others are the neutral tint. No outline.
            color: on ? AppColors.chipEmphasis : AppColors.surfaceContainer,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              key: ValueKey('mode:${mode.name}'),
              borderRadius: BorderRadius.circular(12),
              onTap: () => controller.setMode(mode),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(icon, size: 20, color: on ? AppColors.primary : AppColors.icon),
                    const SizedBox(height: 8),
                    Text(
                      label,
                      style: ForumDesign.author.copyWith(color: on ? AppColors.primary : AppColors.onSurface),
                    ),
                    Text(hint, style: ForumDesign.headline),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Side by side, as the composer first drew them.
    return Row(
      children: [
        tile(ComposerMode.discussion, LucideIcons.messagesSquare, 'Discussion', 'Ask or share'),
        const SizedBox(width: 10),
        tile(ComposerMode.poll, LucideIcons.chartBar, 'Poll', 'Let people vote'),
      ],
    );
  }
}

/// Category (required) and Sub-category (optional): both always on the form, as the website's. The sub-category
/// stays greyed until there is a category with sub-categories to pick from.
class _TopicField extends StatelessWidget {
  const _TopicField({required this.controller, required this.onTopic, required this.onSubtopic});

  final ComposerController controller;
  final VoidCallback onTopic;
  final VoidCallback onSubtopic;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    Widget picker(Key key, String label, String? value, VoidCallback onTap, {bool error = false, bool enabled = true}) {
      return InkWell(
        key: key,
        borderRadius: BorderRadius.circular(10),
        onTap: enabled ? onTap : null,
        child: InputDecorator(
          isEmpty: value == null,
          isFocused: false,
          decoration: composerDecoration(
            label: label,
            error: error,
            enabled: enabled,
            suffix: Icon(
              LucideIcons.chevronDown,
              size: 18,
              color: enabled ? AppColors.outline : AppColors.outlineVariant,
            ),
          ),
          child: Text(value ?? '', style: composerFieldStyle, maxLines: 1, overflow: TextOverflow.ellipsis),
        ),
      );
    }

    if (c.taxonomyLoading && c.taxonomy.isEmpty && c.editing == null) {
      return const SizedBox(
        height: 46,
        child: Align(
          alignment: Alignment.centerLeft,
          child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
        ),
      );
    }
    if (c.taxonomyError != null && c.taxonomy.isEmpty) {
      return Row(
        children: [
          Expanded(
            child: Text(
              'Unable to load categories: ${c.taxonomyError}',
              style: ForumDesign.notice.copyWith(color: AppColors.error),
            ),
          ),
          TextButton(
            key: const ValueKey('topics-retry'),
            onPressed: c.readTaxonomy,
            child: Text('Try Again', style: ForumDesign.metaLink),
          ),
        ],
      );
    }
    final problem = c.touched && c.topicProblem != null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        picker(const ValueKey('composer-topic'), 'Category *', c.topicName, onTopic, error: problem),
        const SizedBox(height: 16),
        picker(
          const ValueKey('composer-subtopic'),
          'Sub-category (Optional)',
          c.subtopicName,
          onSubtopic,
          enabled: c.subtopics.isNotEmpty,
        ),
      ],
    );
  }
}

/// A text field of the composer: floating label, the website's helper under it, a count only near the limit, and a
/// red border (no red words) while [error] is set.
class _Field extends StatelessWidget {
  const _Field({
    required this.fieldKey,
    required this.controller,
    required this.label,
    required this.onChanged,
    this.hint,
    this.helper,
    this.maxLength,
    this.error,
    this.textCapitalization = TextCapitalization.none,
  });

  final Key fieldKey;
  final TextEditingController controller;
  final String label;
  final String? hint;
  final String? helper;
  final ValueChanged<String> onChanged;
  final int? maxLength;
  final String? error;
  final TextCapitalization textCapitalization;

  @override
  Widget build(BuildContext context) {
    return TextField(
      key: fieldKey,
      controller: controller,
      onChanged: onChanged,
      maxLength: maxLength,
      // A count appears only near the limit (LinkedIn's does the same): 0/160 under an empty field is noise.
      buildCounter: (context, {required currentLength, required isFocused, required maxLength}) =>
          maxLength != null && currentLength >= maxLength * 0.8
          ? Text('$currentLength/$maxLength', style: ForumDesign.count)
          : null,
      textCapitalization: textCapitalization,
      // A title can run to 160 characters: it wraps on a phone rather than scrolling sideways.
      minLines: 1,
      maxLines: 3,
      textInputAction: TextInputAction.next,
      style: composerFieldStyle,
      decoration: composerDecoration(label: label, hint: hint, helper: helper, error: error != null),
    );
  }
}

/// The poll's options, drawn like the votes they become: a ring and the text in a bordered row, "Add Option" under
/// them and the website's hint beside it.
class _PollEditor extends StatelessWidget {
  const _PollEditor({required this.controller, required this.fields, required this.onChanged});

  final ComposerController controller;
  final List<TextEditingController> fields;
  final VoidCallback onChanged;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            Text('Answer Options', style: composerLabelStyle),
            const Spacer(),
            Text(
              '${c.pollOptions.length} of ${ForumLimits.pollMax}',
              style: AppText.plexSans(12, FontWeight.w400, const Color(0x99000000), lineHeight: 16),
            ),
          ],
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < c.pollOptions.length; i++)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: _OptionRow(
              index: i,
              field: fields[i],
              onChanged: (v) => c.setPollOption(i, v),
              onRemove: c.pollOptions.length > ForumLimits.pollMin
                  ? () {
                      c.removePollOption(i);
                      fields.removeAt(i).dispose();
                      onChanged();
                    }
                  : null,
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (c.pollOptions.length < ForumLimits.pollMax)
              TextButton.icon(
                key: const ValueKey('poll-add'),
                onPressed: () {
                  c.addPollOption();
                  fields.add(TextEditingController());
                  onChanged();
                },
                icon: const Icon(LucideIcons.plus, size: 16),
                label: Text('Add Option', style: composerLabelStyle.copyWith(color: AppColors.primary)),
                style: TextButton.styleFrom(padding: const EdgeInsets.symmetric(horizontal: 8)),
              ),
            Expanded(
              child: Text(
                'Members can select one option. Results are visible after voting.',
                textAlign: TextAlign.right,
                style: AppText.plexSans(12, FontWeight.w400, const Color(0x99000000), lineHeight: 16),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OptionRow extends StatefulWidget {
  const _OptionRow({required this.index, required this.field, required this.onChanged, required this.onRemove});

  final int index;
  final TextEditingController field;
  final ValueChanged<String> onChanged;
  final VoidCallback? onRemove;

  @override
  State<_OptionRow> createState() => _OptionRowState();
}

class _OptionRowState extends State<_OptionRow> {
  final _focus = FocusNode();

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([_focus, widget.field]),
      builder: (context, _) {
        final left = ForumLimits.optionChars - widget.field.text.length;
        return Container(
          constraints: const BoxConstraints(minHeight: 48),
          padding: const EdgeInsets.only(left: 14, right: 4),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: _focus.hasFocus ? AppColors.primary : AppColors.composerBorder,
              width: _focus.hasFocus ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 18,
                height: 18,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.outline, width: 2),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextField(
                  key: ValueKey('poll-field:${widget.index}'),
                  controller: widget.field,
                  focusNode: _focus,
                  maxLength: ForumLimits.optionChars,
                  onChanged: widget.onChanged,
                  textCapitalization: TextCapitalization.sentences,
                  style: composerFieldStyle,
                  decoration: InputDecoration(
                    hintText: 'Enter option ${widget.index + 1}',
                    hintStyle: composerFieldStyle.copyWith(color: AppColors.outline),
                    counterText: '',
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              if (left < 20) Text('$left', style: ForumDesign.count),
              if (widget.onRemove != null)
                InkResponse(
                  key: ValueKey('poll-remove:${widget.index}'),
                  onTap: widget.onRemove,
                  radius: 18,
                  child: const Padding(
                    padding: EdgeInsets.all(10),
                    child: Icon(LucideIcons.x, size: 18, color: AppColors.outline),
                  ),
                )
              else
                const SizedBox(width: 10),
            ],
          ),
        );
      },
    );
  }
}

class _Tags extends StatelessWidget {
  const _Tags({
    required this.controller,
    required this.field,
    required this.note,
    required this.onAdd,
    this.suggestions,
  });

  final ComposerController controller;
  final TextEditingController field;
  final String? note;
  final VoidCallback onAdd;

  /// Under the field: the people and companies an "@" being typed may mean.
  final Widget? suggestions;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (c.tags.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final tag in c.tags)
                  Container(
                    padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceContainer,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('#$tag', style: ForumDesign.tag),
                        InkResponse(
                          key: ValueKey('tag-remove:$tag'),
                          onTap: () => c.removeTag(tag),
                          radius: 14,
                          child: const Padding(
                            padding: EdgeInsets.all(4),
                            child: Icon(LucideIcons.x, size: 13, color: AppColors.primary),
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        if (c.tags.length < ForumLimits.tags)
          TextField(
            key: const ValueKey('composer-tag'),
            controller: field,
            onSubmitted: (_) => onAdd(),
            onChanged: (v) {
              // A comma ends a tag, as it does on the website.
              if (v.contains(',')) onAdd();
            },
            textInputAction: TextInputAction.done,
            style: composerFieldStyle,
            decoration: composerDecoration(
              label: 'Add Tags',
              hint: 'Add up to ${ForumLimits.tags} · @ to tag someone',
              helper: c.isEdit
                  ? 'Add relevant keywords to help members discover your discussion.'
                  : (c.isPoll
                        ? 'Add relevant keywords to improve discoverability.'
                        : 'Add relevant keywords to help members find your post.'),
              suffix: InkResponse(
                key: const ValueKey('tag-add'),
                onTap: onAdd,
                radius: 18,
                child: const Icon(LucideIcons.plus, size: 18, color: AppColors.primary),
              ),
            ),
          )
        else
          Text('Tag limit reached (${ForumLimits.tags}).', style: ForumDesign.meta),
        if (c.tags.length < ForumLimits.tags && suggestions != null) suggestions!,
        if (note != null)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(
              note!,
              key: const ValueKey('tag-note'),
              style: ForumDesign.notice.copyWith(color: AppColors.error),
            ),
          ),
      ],
    );
  }
}

class _FileRow extends StatelessWidget {
  const _FileRow({required this.controller, required this.onAttach, required this.onMedia, required this.onEditMedia});

  final ComposerController controller;
  final VoidCallback onAttach;
  final VoidCallback onMedia;
  final ValueChanged<int> onEditMedia;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final file = c.attachment;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Photos and videos first (owner, 11 Nov 2026: several on one discussion), then the one file.
        if (c.media.isNotEmpty) ...[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final (i, m) in c.media.indexed)
                _MediaThumb(
                  item: m,
                  index: i,
                  onRemove: () => c.removeMedia(i),
                  onEdit: !m.isVideo && m.bytes != null && canEditPicture(m.bytes!) && !c.uploading
                      ? () => onEditMedia(i)
                      : null,
                ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        OutlinedButton.icon(
          key: const ValueKey('composer-media'),
          onPressed: c.uploading ? null : onMedia,
          icon: const Icon(LucideIcons.image, size: 16),
          label: Text(
            c.media.isEmpty ? 'Add Photos or Videos' : 'Add More Photos or Videos',
            style: ForumDesign.chip.copyWith(fontSize: 13),
          ),
          style: OutlinedButton.styleFrom(
            foregroundColor: AppColors.primary,
            side: const BorderSide(color: AppColors.composerBorder),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
          ),
        ),
        const SizedBox(height: 8),
        if (file != null)
          AttachmentTile(
            key: const ValueKey('composer-file'),
            attachment: file,
            onRemove: c.canRemoveAttachment ? c.removeAttachment : null,
          ),
        if (file != null) const SizedBox(height: 8),
        Row(
          children: [
            OutlinedButton.icon(
              key: const ValueKey('composer-attach'),
              onPressed: c.uploading ? null : onAttach,
              icon: const Icon(LucideIcons.paperclip, size: 16),
              label: Text(
                file == null ? 'Attach File' : 'Replace Attachment',
                style: ForumDesign.chip.copyWith(fontSize: 13),
              ),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: const BorderSide(color: AppColors.composerBorder),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
              ),
            ),
            const SizedBox(width: 12),
            if (c.uploading) ...[
              const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              const SizedBox(width: 8),
              Text('Uploading…', style: ForumDesign.meta),
            ],
          ],
        ),
      ],
    );
  }
}

/// A topic (or sub-topic) chosen from a list that can be searched.
class _SubChoice {
  const _SubChoice(this.node);

  final TaxonomyNode? node;
}

/// What the Category sheet hands back: the category, and the sub-category when the search found one under it.
class _TopicPick {
  const _TopicPick(this.category, [this.sub]);

  final TaxonomyNode category;
  final TaxonomyNode? sub;
}

class _TopicSheet extends StatefulWidget {
  const _TopicSheet({
    required this.nodes,
    required this.selectedKey,
    required this.title,
    this.allowNone = false,
    this.searchAll = false,
  });

  final List<TaxonomyNode> nodes;
  final String? selectedKey;
  final String title;
  final bool allowNone;

  /// The Category box's rule on the website: an empty box lists the categories, typing matches anywhere in a node's
  /// path (category › sub-category), the deeper hits grouped under their category, and picking one fills both.
  final bool searchAll;

  @override
  State<_TopicSheet> createState() => _TopicSheetState();
}

class _TopicSheetState extends State<_TopicSheet> {
  final _query = TextEditingController();

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  void _pick(TaxonomyNode? node, {TaxonomyNode? under}) {
    // The category sheet returns a pick; a sub-category sheet returns a wrapper, so "none" can be told from a dismissal.
    if (widget.allowNone) {
      Navigator.pop(context, _SubChoice(node));
    } else if (under != null) {
      Navigator.pop(context, _TopicPick(under, node));
    } else {
      Navigator.pop(context, _TopicPick(node!));
    }
  }

  List<String> get _words => _query.text.toLowerCase().split(RegExp(r'\s+')).where((w) => w.isNotEmpty).toList();

  /// Every word typed sits somewhere in the path (the website's `filterPaths`).
  bool _matches(List<String> words, List<String> path) {
    final haystack = path.join(' ').toLowerCase();
    return words.every(haystack.contains);
  }

  @override
  Widget build(BuildContext context) {
    final words = _words;
    final nodes = [
      for (final n in widget.nodes)
        if (_matches(words, [n.name])) n,
    ];
    // The deeper hits, each category's together under its name.
    final groups = <({TaxonomyNode top, List<TaxonomyNode> subs})>[
      if (widget.searchAll && words.isNotEmpty)
        for (final top in widget.nodes)
          if (top.children.any((s) => _matches(words, [top.name, s.name])))
            (
              top: top,
              subs: [
                for (final s in top.children)
                  if (_matches(words, [top.name, s.name])) s,
              ],
            ),
    ];
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SizedBox(
        height: MediaQuery.sizeOf(context).height * 0.75,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(top: 11, height: 28, rule: false),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(widget.title, style: ForumDesign.sheetTitle),
            ),
            if (widget.searchAll || widget.nodes.length > 8)
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                child: TextField(
                  key: const ValueKey('topic-search'),
                  controller: _query,
                  onChanged: (_) => setState(() {}),
                  style: ForumDesign.field,
                  decoration: InputDecoration(
                    hintText: widget.searchAll ? 'Type a category or sub-category' : 'Search categories',
                    hintStyle: ForumDesign.fieldHint,
                    prefixIcon: const Icon(LucideIcons.search, size: 18, color: AppColors.outline),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.outlineVariant),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.outlineVariant),
                    ),
                  ),
                ),
              ),
            Expanded(
              child: ListView(
                children: [
                  if (widget.allowNone)
                    ListTile(
                      key: const ValueKey('topic-none'),
                      dense: true,
                      title: Text('None', style: ForumDesign.sheetRow),
                      trailing: widget.selectedKey == null
                          ? const Icon(LucideIcons.check, size: 18, color: AppColors.primary)
                          : null,
                      onTap: () => _pick(null),
                    ),
                  for (final n in nodes)
                    ListTile(
                      key: ValueKey('topic-option:${n.key}'),
                      dense: true,
                      title: Text(n.name, style: ForumDesign.sheetRow),
                      trailing: n.key == widget.selectedKey
                          ? const Icon(LucideIcons.check, size: 18, color: AppColors.primary)
                          : null,
                      onTap: () => _pick(n),
                    ),
                  for (final g in groups) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 12, 16, 2),
                      child: Text(
                        g.top.name,
                        key: ValueKey('topic-group:${g.top.key}'),
                        style: ForumDesign.sheetRow.copyWith(fontWeight: FontWeight.w700),
                      ),
                    ),
                    for (final s in g.subs)
                      ListTile(
                        key: ValueKey('topic-hit:${g.top.key}:${s.key}'),
                        dense: true,
                        contentPadding: const EdgeInsets.only(left: 28, right: 16),
                        title: Text(s.name, style: ForumDesign.sheetRow),
                        onTap: () => _pick(s, under: g.top),
                      ),
                  ],
                  if (nodes.isEmpty && groups.isEmpty)
                    Padding(
                      padding: const EdgeInsets.all(24),
                      child: Text(
                        widget.searchAll ? 'No matching categories.' : 'No matches found.',
                        style: ForumDesign.sheetHint,
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// A picked photo or video in the composer: a 72 dp square (the picture, or a dark tile with a play glyph) with
/// an × that takes it off and, on a photo picked now, a pencil that opens the picture editor.
class _MediaThumb extends StatelessWidget {
  const _MediaThumb({required this.item, required this.index, required this.onRemove, this.onEdit});

  final ForumMediaItem item;
  final int index;
  final VoidCallback onRemove;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final bytes = item.bytes;
    final url = item.attachment.url;
    final Widget picture;
    if (item.isVideo) {
      picture = const ColoredBox(
        color: Color(0xFF1F1F1F),
        child: Center(child: Icon(LucideIcons.play, size: 22, color: Colors.white)),
      );
    } else if (bytes != null) {
      picture = Image.memory(
        Uint8List.fromList(bytes),
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.surfaceContainer),
      );
    } else if (url != null) {
      picture = Image.network(
        url,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.surfaceContainer),
      );
    } else {
      picture = const ColoredBox(color: AppColors.surfaceContainer);
    }
    return Semantics(
      label: item.isVideo ? 'Video ${index + 1}' : 'Photo ${index + 1}',
      child: SizedBox(
        key: ValueKey('media-thumb-$index'),
        width: 72,
        height: 72,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ClipRRect(borderRadius: BorderRadius.circular(8), child: picture),
            Positioned(
              top: 2,
              right: 2,
              child: Material(
                color: Colors.black54,
                shape: const CircleBorder(),
                child: InkWell(
                  key: ValueKey('media-remove-$index'),
                  customBorder: const CircleBorder(),
                  onTap: onRemove,
                  child: const Padding(
                    padding: EdgeInsets.all(3),
                    child: Icon(LucideIcons.x, size: 14, color: Colors.white),
                  ),
                ),
              ),
            ),
            if (onEdit != null)
              Positioned(
                top: 2,
                left: 2,
                child: Semantics(
                  button: true,
                  label: 'Edit photo ${index + 1}',
                  excludeSemantics: true,
                  child: Material(
                    color: Colors.black54,
                    shape: const CircleBorder(),
                    child: InkWell(
                      key: ValueKey('media-edit-$index'),
                      customBorder: const CircleBorder(),
                      onTap: onEdit,
                      child: const Padding(
                        padding: EdgeInsets.all(3),
                        child: Icon(LucideIcons.pencil, size: 14, color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
