import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/api/api_error.dart';
import '../../core/theme/app_colors.dart';
import '../account/widgets/photo_picker.dart' show editIfPicture;
import '../feed/forum_json.dart';
import 'workspace_controller.dart';
import 'workspace_kit.dart';
import 'workspace_models.dart';
import 'workspace_rules.dart';

/// Asks the phone for a file to hand in; null when the member backed out. A test passes its own.
typedef WorkPicker = Future<PickedWork?> Function();

/// The phone's file chooser, offering what the `learning-assignment` upload takes.
Future<PickedWork?> pickWorkFile() async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: workExtensions);
  if (file == null) return null;
  return PickedWork(bytes: await file.readAsBytes(), name: file.name);
}

/// Hand work in (`HandIn`, `CourseAssignmentsPanel.tsx`): the answer as plain text, sent as paragraphs, and a file,
/// uploaded as soon as it is picked. True once the work was handed in.
///
/// On the website the editor sits in the page and only Cancel closes it. Here Cancel closes it too; Back or a tap on
/// the dimmed page asks first once the answer or file was changed, and does nothing while a file uploads or the work
/// is being sent. It is never dragged away, since a drag closes a sheet without asking.
Future<bool> showHandInSheet(
  BuildContext context, {
  required WorkspaceController controller,
  required MyAssignment assignment,
  WorkPicker? pickFile,
}) async {
  final done = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    enableDrag: false,
    backgroundColor: Colors.white,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => HandInSheet(controller: controller, assignment: assignment, pickFile: pickFile ?? pickWorkFile),
  );
  return done == true;
}

class HandInSheet extends StatefulWidget {
  const HandInSheet({super.key, required this.controller, required this.assignment, required this.pickFile});

  final WorkspaceController controller;
  final MyAssignment assignment;
  final WorkPicker pickFile;

  @override
  State<HandInSheet> createState() => _HandInSheetState();
}

class _HandInSheetState extends State<HandInSheet> {
  late final TextEditingController _answer;
  late final String _openedText;
  UploadedWork? _openedFile;
  UploadedWork? _file;
  bool _uploading = false;
  bool _sending = false;
  bool _asking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final sub = widget.assignment.submission;
    _openedText = sub?.text == null ? '' : ForumJson.htmlToText(sub!.text!);
    _answer = TextEditingController(text: _openedText)..addListener(_onAnswer);
    final stored = sub?.uploadId;
    if (stored != null) {
      _file = UploadedWork(uploadId: stored, name: sub!.fileName ?? 'File', size: sub.fileSize ?? 0);
    }
    _openedFile = _file;
  }

  @override
  void dispose() {
    _answer
      ..removeListener(_onAnswer)
      ..dispose();
    super.dispose();
  }

  /// The answer or the file differs from what the sheet opened with.
  bool get _dirty => _answer.text.trim() != _openedText.trim() || _file?.uploadId != _openedFile?.uploadId;

  bool _wasDirty = false;

  /// Redraws when typing first changes the answer, or puts it back, so Back knows whether to ask.
  void _onAnswer() {
    final dirty = _dirty;
    if (dirty != _wasDirty) setState(() => _wasDirty = dirty);
  }

  /// Back or a tap on the dimmed page, refused while something would be lost: nothing while a file uploads or the
  /// work is being sent, else "Discard Your Changes?".
  Future<void> _onLeave() async {
    if (_uploading || _sending || _asking || !_dirty) return;
    _asking = true;
    final discard = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        backgroundColor: Colors.white,
        title: Text('Discard Your Changes?', style: WorkspaceText.stateTitle),
        content: Text('Your answer has not been handed in.', style: WorkspaceText.body),
        actions: [
          TextButton(
            key: const ValueKey('hand-in-keep'),
            onPressed: () => Navigator.pop(dialog, false),
            child: Text('Keep Editing', style: WorkspaceText.buttonQuiet),
          ),
          TextButton(
            key: const ValueKey('hand-in-discard'),
            onPressed: () => Navigator.pop(dialog, true),
            child: Text('Discard', style: WorkspaceText.buttonQuiet.copyWith(color: AppColors.error)),
          ),
        ],
      ),
    );
    _asking = false;
    if (discard == true && mounted) Navigator.of(context).pop(false);
  }

  bool get _again => widget.assignment.submission?.status == SubmissionStatus.returned;

  Future<void> _attach() async {
    setState(() => _error = null);
    PickedWork? picked;
    try {
      picked = await widget.pickFile();
    } catch (_) {
      picked = null;
    }
    if (picked == null || !mounted) return;
    // A picture goes through the picture editor first (owner, 24 Dec 2026), at its own shape; a document as it is.
    final chosen = picked;
    picked = await editIfPicture(
      context,
      chosen,
      bytes: chosen.bytes,
      name: chosen.name,
      max: workMaxBytes,
      rebuild: (bytes, name) => PickedWork(bytes: bytes, name: name),
    );
    if (picked == null || !mounted) return;
    final problem = workFileProblem(picked.name, picked.size);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() => _uploading = true);
    try {
      final uploaded = await widget.controller.repository.uploadWork(picked.bytes, picked.name);
      if (!mounted) return;
      setState(() {
        _file = uploaded;
        _wasDirty = _dirty;
      });
    } catch (e) {
      if (mounted) setState(() => _error = 'Unable to hand in. ${ApiError.from(e).message}');
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _send() async {
    final text = _answer.text.trim();
    final html = text.isEmpty ? '' : ForumJson.textToHtml(text);
    final problem = handInProblem(html, hasFile: _file != null);
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await widget.controller.handIn(widget.assignment.id, html: html.isEmpty ? null : html, file: _file);
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) {
        setState(() {
          _sending = false;
          _error = 'Unable to hand in. ${ApiError.from(e).message}';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final insets = MediaQuery.of(context).viewInsets.bottom;
    return PopScope<bool>(
      canPop: !_uploading && !_sending && !_dirty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _onLeave();
      },
      child: Padding(
        padding: EdgeInsets.only(bottom: insets),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(workspaceGutter, 10, workspaceGutter, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 36,
                  height: 4,
                  decoration: BoxDecoration(color: AppColors.outlineVariant, borderRadius: BorderRadius.circular(2)),
                ),
              ),
              const SizedBox(height: 14),
              Text(
                _again ? 'Hand In Again' : 'Hand In',
                key: const ValueKey('hand-in-title'),
                style: WorkspaceText.heading,
              ),
              const SizedBox(height: 4),
              Text(widget.assignment.title, style: WorkspaceText.meta),
              const SizedBox(height: 14),
              Text('My Answer', style: WorkspaceText.statLabel),
              const SizedBox(height: 6),
              TextField(
                key: const ValueKey('hand-in-answer'),
                controller: _answer,
                minLines: 6,
                maxLines: 12,
                keyboardType: TextInputType.multiline,
                textCapitalization: TextCapitalization.sentences,
                style: WorkspaceText.bodyInk,
                decoration: InputDecoration(
                  hintText: 'Write your answer here, or attach a file below.',
                  hintStyle: WorkspaceText.body.copyWith(color: AppColors.outline),
                  isDense: true,
                  contentPadding: const EdgeInsets.all(12),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.outlineVariant),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                    borderSide: const BorderSide(color: AppColors.outlineVariant),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  WorkspaceButton(
                    key: const ValueKey('hand-in-attach'),
                    label: _uploading ? 'Uploading…' : (_file != null ? 'Replace File' : 'Attach a File'),
                    icon: LucideIcons.paperclip,
                    outline: true,
                    onPressed: _uploading || _sending ? null : _attach,
                  ),
                  if (_file != null)
                    InputChip(
                      key: const ValueKey('hand-in-file'),
                      label: Text(_file!.name, style: WorkspaceText.chip),
                      backgroundColor: Colors.white,
                      side: const BorderSide(color: AppColors.outlineVariant),
                      shape: const StadiumBorder(),
                      deleteIcon: const Icon(LucideIcons.x, size: 14),
                      deleteButtonTooltipMessage: 'Remove File',
                      onDeleted: _sending
                          ? null
                          : () => setState(() {
                              _file = null;
                              _wasDirty = _dirty;
                            }),
                    ),
                ],
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(_error!, key: const ValueKey('hand-in-error'), style: WorkspaceText.error),
              ],
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  WorkspaceButton(
                    label: 'Cancel',
                    outline: true,
                    onPressed: _sending ? null : () => Navigator.of(context).pop(false),
                  ),
                  const SizedBox(width: 8),
                  WorkspaceButton(
                    key: const ValueKey('hand-in-send'),
                    label: 'Hand In',
                    busy: _sending,
                    onPressed: _uploading ? null : _send,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
