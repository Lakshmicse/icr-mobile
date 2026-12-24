import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/util/links.dart';
import '../mentoring_format.dart';
import '../mentoring_links.dart';
import '../mentoring_models.dart';
import '../pairing_forms.dart' show SharePicker, editSharePicture, shareFileProblem;
import '../widgets/forms.dart';
import '../widgets/kit.dart';
import 'cohort_controller.dart';

/// The cohort library on the organiser's page (the website's `ResourceShelf` for a `programId`): what is shared,
/// drawn as the pairing's library draws it, with Share a Link or File, a tap to open and Remove where the API allows.
class CohortLibrarySection extends StatelessWidget {
  const CohortLibrarySection({super.key, required this.controller, required this.links, required this.pickFile});

  final CohortManageController controller;
  final MentorshipLinks links;
  final SharePicker pickFile;

  @override
  Widget build(BuildContext context) {
    final shelf = controller.library;
    final rows = shelf.data;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionTitle(title: 'Cohort Library', action: 'Share a Link or File', onAction: () => _add(context)),
        Text('Everyone accepted onto the cohort can open these.', style: MentoringText.body),
        const SizedBox(height: 4),
        if (rows == null && shelf.error != null)
          EmptyNote(
            compact: true,
            icon: LucideIcons.cloudOff,
            title: 'Unable to Load the Library',
            body: shelf.error!,
            action: 'Try Again',
            onAction: shelf.load,
          )
        else if (rows == null)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 20),
            child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))),
          )
        else if (rows.isEmpty)
          const EmptyNote(
            compact: true,
            icon: LucideIcons.folderOpen,
            title: 'Nothing Shared Yet',
            body: 'Add a link or upload a file. Everyone here can open it.',
          )
        else
          for (final r in rows)
            MentoringCard(
              key: ValueKey('resource-${r.id}'),
              padding: const EdgeInsets.all(12),
              onTap: () => _open(context, r),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(r.isUpload ? LucideIcons.fileDown : LucideIcons.link, size: 18, color: AppColors.primary),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(r.title, style: MentoringText.cardTitle),
                        Text(
                          '${r.kindLabel}${r.fileSize == null ? '' : ' · ${fileSizeLabel(r.fileSize!)}'}'
                          '${r.addedByName.isEmpty ? '' : ' · ${r.addedByName}'}',
                          style: MentoringText.meta,
                        ),
                        if (r.note != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 4),
                            child: Text(r.note!, style: MentoringText.body),
                          ),
                      ],
                    ),
                  ),
                  if (r.canRemove)
                    IconButton(
                      key: ValueKey('remove-${r.id}'),
                      tooltip: 'Remove',
                      icon: const Icon(LucideIcons.trash2, size: 16, color: AppColors.outline),
                      onPressed: () => _remove(context, r),
                    ),
                ],
              ),
            ),
      ],
    );
  }

  Future<void> _add(BuildContext context) async {
    final sent = await showFormSheet(context, (_) => CohortResourceForm(controller: controller, pickFile: pickFile));
    if (sent && context.mounted) showMessage(context, 'Shared.');
  }

  Future<void> _remove(BuildContext context, SharedResource r) async {
    final refusal = await controller.removeResource(r);
    if (context.mounted) showMessage(context, refusal ?? 'Removed.');
  }

  /// A file is read with the session's token and handed to the phone (it is private); a link opens as a link.
  void _open(BuildContext context, SharedResource r) {
    final url = r.url;
    if (url == null) return;
    if (r.isUpload) {
      links.download(context, () => controller.repository.downloadBytes(url), r.fileName ?? r.title);
      return;
    }
    final uri = meetingUri(url);
    if (uri != null) openUrl(context, uri);
  }
}

/// Shares a link or a file with the cohort: the pairing's form (`ResourceLinkForm`), its words and checks, sent to
/// the cohort's library.
class CohortResourceForm extends StatefulWidget {
  const CohortResourceForm({super.key, required this.controller, required this.pickFile});

  final CohortManageController controller;
  final SharePicker pickFile;

  @override
  State<CohortResourceForm> createState() => _CohortResourceFormState();
}

class _CohortResourceFormState extends State<CohortResourceForm> {
  final _title = TextEditingController();
  final _url = TextEditingController();
  final _note = TextEditingController();
  String _kind = 'OTHER';
  bool _file = false;
  PickedShare? _picked;
  String? _problem;
  bool _busy = false;

  @override
  void dispose() {
    _title.dispose();
    _url.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final chosen = await widget.pickFile();
    if (chosen == null || !mounted) return;
    final f = await editSharePicture(context, chosen);
    if (f == null || !mounted) return;
    final bad = shareFileProblem(f);
    setState(() {
      _problem = bad;
      _picked = bad == null ? f : null;
      if (bad == null && _title.text.trim().isEmpty) {
        _title.text = f.name.replaceFirst(RegExp(r'\.[^.]+$'), '');
      }
    });
  }

  Future<void> _submit() async {
    if (_title.text.trim().length < 2) {
      setState(() => _problem = 'Enter a title of at least 2 characters.');
      return;
    }
    if (_file) {
      if (_picked == null) {
        setState(() => _problem = 'Choose the file to share.');
        return;
      }
    } else {
      if (_url.text.trim().isEmpty) {
        setState(() => _problem = 'Paste the link to share.');
        return;
      }
      final bad = linkProblem(_url.text, max: 2000);
      if (bad != null) {
        setState(() => _problem = bad);
        return;
      }
    }
    setState(() {
      _busy = true;
      _problem = null;
    });
    final c = widget.controller;
    final refusal = _file
        ? await c.addResourceFile(file: _picked!, title: _title.text, kind: _kind, note: _note.text)
        : await c.addResourceLink(title: _title.text, url: normaliseLink(_url.text), kind: _kind, note: _note.text);
    if (!mounted) return;
    if (refusal != null) {
      setState(() {
        _busy = false;
        _problem = refusal;
      });
      return;
    }
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    return MentoringForm(
      title: _file ? 'Share a File' : 'Share a Link',
      subtitle: 'Everyone accepted onto the cohort can open it.',
      submitLabel: 'Share',
      busy: _busy,
      problem: _problem,
      onSubmit: _submit,
      children: [
        FieldBlock(
          label: 'Link or File',
          child: Wrap(
            spacing: 6,
            children: [
              ChoiceChip(
                key: const ValueKey('share-link'),
                label: const Text('Link'),
                selected: !_file,
                onSelected: (_) => setState(() => _file = false),
              ),
              ChoiceChip(
                key: const ValueKey('share-file'),
                label: const Text('File'),
                selected: _file,
                onSelected: (_) => setState(() => _file = true),
              ),
            ],
          ),
        ),
        FieldBlock(
          label: 'Title',
          child: TextField(
            key: const ValueKey('resource-title'),
            controller: _title,
            maxLength: 160,
            style: MentoringText.formInput,
            decoration: fieldDecoration('Cohort reading list'),
          ),
        ),
        if (_file)
          FieldBlock(
            label: 'File',
            help: 'A PDF or an image, up to 10 MB.',
            child: Row(
              children: [
                QuietButton(
                  key: const ValueKey('choose-file'),
                  label: _picked == null ? 'Choose a File' : 'Choose Another',
                  icon: LucideIcons.paperclip,
                  onPressed: _busy ? null : _choose,
                ),
                if (_picked != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      '${_picked!.name} · ${fileSizeLabel(_picked!.bytes.length)}',
                      key: const ValueKey('picked-file'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MentoringText.meta,
                    ),
                  ),
                ],
              ],
            ),
          )
        else
          FieldBlock(
            label: 'Link',
            child: TextField(
              key: const ValueKey('resource-url'),
              controller: _url,
              keyboardType: TextInputType.url,
              style: MentoringText.formInput,
              decoration: fieldDecoration('https://'),
            ),
          ),
        FieldBlock(
          label: 'Resource Type',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: key, value: label) in resourceKinds.entries)
                ChoiceChip(label: Text(label), selected: _kind == key, onSelected: (_) => setState(() => _kind = key)),
            ],
          ),
        ),
        FieldBlock(
          label: 'Why It Is Useful (Optional)',
          child: TextField(
            key: const ValueKey('resource-note'),
            controller: _note,
            minLines: 2,
            maxLines: 3,
            maxLength: 500,
            style: MentoringText.formInput,
            decoration: fieldDecoration('Start with the first chapter'),
          ),
        ),
      ],
    );
  }
}
