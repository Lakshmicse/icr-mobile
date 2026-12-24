import 'package:flutter/material.dart';
import 'package:material_symbols_icons/symbols.dart';

import '../../../../core/api/api_error.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../forum/widgets/forum_sheets.dart' show SheetAction, showActionSheet;
import '../../account_models.dart';
import '../../account_rules.dart';
import '../../widgets/account_kit.dart';
import '../../widgets/photo_picker.dart' show PictureFrame, editPickedPhoto;
import '../profile_controller.dart';
import '../profile_fields.dart' show DateSelectField;
import '../profile_kit.dart';
import 'resume_files.dart';

/// "My Résumé": the résumés the person uploaded, to view, rename, replace, make the default or delete, as the
/// website's `ResumeLibraryCard`. Only rows with a file are listed. The file-less one is the résumé ICR writes from
/// sign-up and the profile (the one their summary, skills and preferences live on): it is not something they added,
/// so it stays out of sight, but it still counts toward the five and the first upload fills it.
class ResumeLibrarySection extends StatefulWidget {
  const ResumeLibrarySection({super.key, required this.controller, required this.pickResume, required this.openResume});

  final MyProfileController controller;
  final ResumePicker pickResume;
  final ResumeOpener openResume;

  @override
  State<ResumeLibrarySection> createState() => _ResumeLibrarySectionState();
}

class _ResumeLibrarySectionState extends State<ResumeLibrarySection> {
  /// An upload or another write is on its way.
  bool _busy = false;

  /// What the last action could not do, at the top of the card until the next one.
  String? _error;

  MyProfileController get _c => widget.controller;

  /// The API's sentence, or [fallback] when it sent none of its own.
  static String _sentence(Object e, String fallback) {
    final message = ApiError.from(e).message;
    return message.startsWith('Something went wrong') ? fallback : message;
  }

  Future<void> _act(Future<void> Function() action, String fallback) async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await action();
    } catch (e) {
      if (mounted) setState(() => _error = _sentence(e, fallback));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _uploadFailed = 'The upload failed. Use a PDF, Word document or image up to 10 MB.';

  Future<void> _add() async {
    final file = await _pick();
    if (file == null || !mounted) return;
    await _act(() => _c.addResume(file), _uploadFailed);
  }

  Future<void> _replace(ResumeSummary r) async {
    final file = await _pick();
    if (file == null || !mounted) return;
    await _act(() => _c.replaceResume(r.id, file), _uploadFailed);
  }

  /// A résumé from the phone; a picture of one through the picture editor first (owner, 24 Dec 2026), at its own
  /// shape. Null when the person backs out of either.
  Future<PickedPhoto?> _pick() async {
    final chosen = await widget.pickResume();
    if (chosen == null || !mounted) return null;
    return editPickedPhoto(context, chosen, PictureFrame.ownShape, max: maxResumeBytes);
  }

  Future<void> _makeDefault(ResumeSummary r) =>
      _act(() => _c.makeDefaultResume(r.id), 'That résumé could not be made the default.');

  Future<void> _rename(ResumeSummary r) async {
    setState(() => _error = null);
    await showEditSheet<bool>(
      context,
      builder: (_) => _RenameSheet(title: r.title, save: (title) => _c.renameResume(r.id, title)),
    );
  }

  Future<void> _delete(ResumeSummary r) async {
    final n = r.applicationCount;
    if (n > 0) {
      // Nothing to delete: the record belongs to the employer too.
      await showDialog<void>(
        context: context,
        builder: (dialog) => AlertDialog(
          backgroundColor: Colors.white,
          title: Text('Delete “${r.title}”?', style: AccountText.cardTitle),
          content: Text(
            'It is attached to $n ${n == 1 ? 'application' : 'applications'} and cannot be deleted. That record '
            'belongs to the employer too.',
            style: AccountText.body,
          ),
          actions: [
            TextButton(
              key: const Key('profile.resumes.ok'),
              onPressed: () => Navigator.of(dialog).pop(),
              child: const Text('OK'),
            ),
          ],
        ),
      );
      return;
    }
    final sure = await confirmAction(
      context,
      title: 'Delete “${r.title}”?',
      message: 'The file is removed from your library. Applications you already sent are not affected.',
      confirm: 'Delete',
    );
    if (!sure || !mounted) return;
    await _act(() => _c.deleteResume(r.id), 'That résumé could not be deleted.');
  }

  void _menu(ResumeSummary r) => showActionSheet(
    context,
    title: r.title,
    actions: [
      SheetAction(
        key: const Key('profile.resumes.rename'),
        label: 'Rename',
        icon: Symbols.edit,
        onTap: () => _rename(r),
      ),
      SheetAction(
        key: const Key('profile.resumes.replace'),
        label: 'Replace File',
        icon: Symbols.upload_file,
        onTap: () => _replace(r),
      ),
      if (!r.isDefault) ...[
        SheetAction(
          key: const Key('profile.resumes.default'),
          label: 'Set as Default',
          icon: Symbols.star,
          onTap: () => _makeDefault(r),
        ),
        SheetAction(
          key: const Key('profile.resumes.delete'),
          label: 'Delete',
          icon: Symbols.delete,
          destructive: true,
          onTap: () => _delete(r),
        ),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final s = _c.resumes;
    final all = s.value ?? const <ResumeSummary>[];
    final rows = [
      for (final r in all)
        if (r.hasFile) r,
    ];
    final hasBlank = all.any((r) => !r.hasFile);
    // A file-less row to fill means there is room even at the cap.
    final canAdd = s.ready && !_busy && (all.length < maxResumes || hasBlank);
    return SectionCard(
      title: 'My Résumé',
      note: 'Private to You',
      loading: s.loading && !s.ready,
      extraAction: _busy
          ? const Padding(
              padding: EdgeInsets.all(10),
              child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
            )
          : CardIconButton(
              key: const Key('profile.resumes.add'),
              icon: Icons.add_rounded,
              tooltip: 'Add Résumé',
              onPressed: canAdd ? _add : null,
            ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) _ErrorLine(message: _error!, onClose: () => setState(() => _error = null)),
          if (s.error != null && !s.ready)
            SectionLoadError(what: 'résumés', message: s.error!, onRetry: () => _c.retryCard(s))
          else
            for (final (i, r) in rows.indexed)
              _ResumeRow(
                key: Key('profile.resumes.row.${r.id}'),
                resume: r,
                divider: i > 0,
                onView: () => widget.openResume(context, r.fileUrl!, r.title),
                onMenu: _busy ? null : () => _menu(r),
              ),
        ],
      ),
    );
  }
}

/// One résumé: its icon, title, the Default chip, when it changed and how many applications carry it, View and ⋮.
class _ResumeRow extends StatelessWidget {
  const _ResumeRow({super.key, required this.resume, required this.divider, required this.onView, this.onMenu});

  final ResumeSummary resume;
  final bool divider;
  final VoidCallback onView;
  final VoidCallback? onMenu;

  @override
  Widget build(BuildContext context) {
    final r = resume;
    final n = r.applicationCount;
    final meta = [
      if (r.updatedAt != null) 'Updated ${DateSelectField.format(r.updatedAt!)}',
      if (n > 0) 'Used in $n ${n == 1 ? 'application' : 'applications'}',
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (divider) const Divider(height: 1, thickness: 1, color: AppColors.slate100),
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            children: [
              Icon(Symbols.description, size: 24, color: r.isDefault ? AppColors.primary : AppColors.slate600),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            r.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AccountText.itemTitle,
                          ),
                        ),
                        if (r.isDefault) ...[
                          const SizedBox(width: 6),
                          AccountChip(
                            label: 'Default',
                            icon: Symbols.star,
                            color: AccountChip.blue.$1,
                            ink: AccountChip.blue.$2,
                          ),
                        ],
                      ],
                    ),
                    if (meta.isNotEmpty) ...[const SizedBox(height: 2), Text(meta, style: AccountText.meta)],
                  ],
                ),
              ),
              TextButton(
                key: Key('profile.resumes.view.${r.id}'),
                onPressed: onView,
                style: TextButton.styleFrom(
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                ),
                child: Text('View', style: AccountText.link),
              ),
              CardIconButton(
                key: Key('profile.resumes.menu.${r.id}'),
                icon: Symbols.more_vert,
                tooltip: 'More Actions for ${r.title}',
                onPressed: onMenu,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// What an action could not do, in red at the top of the card, with a × to put it away.
class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.message, required this.onClose});

  final String message;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const Key('profile.resumes.error'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(10, 4, 0, 4),
      decoration: BoxDecoration(color: const Color(0xFFFFF1F2), borderRadius: BorderRadius.circular(10)),
      child: Row(
        children: [
          Expanded(child: Text(message, style: AccountText.error.copyWith(fontSize: 13.5))),
          IconButton(
            key: const Key('profile.resumes.dismissError'),
            tooltip: 'Dismiss',
            visualDensity: VisualDensity.compact,
            onPressed: onClose,
            icon: const Icon(Icons.close_rounded, size: 18, color: AppColors.slate500),
          ),
        ],
      ),
    );
  }
}

/// "Rename Résumé": a title of 2 to 120 characters. A refusal shows beside Save and keeps what was typed.
class _RenameSheet extends StatefulWidget {
  const _RenameSheet({required this.title, required this.save});

  final String title;
  final Future<void> Function(String title) save;

  @override
  State<_RenameSheet> createState() => _RenameSheetState();
}

class _RenameSheetState extends State<_RenameSheet> {
  late final _text = TextEditingController(text: widget.title);
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool get _valid => _text.text.trim().length >= minResumeTitle;

  Future<void> _save() async {
    if (_saving || !_valid) return;
    if (_text.text.trim() == widget.title) {
      Navigator.of(context).pop(false);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.save(_text.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = _ResumeLibrarySectionState._sentence(e, 'That could not be renamed.'));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return EditSheet(
      key: const Key('profile.resumes.renameSheet'),
      title: 'Rename Résumé',
      saving: _saving,
      error: _error,
      dirty: _text.text.trim() != widget.title,
      onSave: _valid ? _save : null,
      children: [
        AccountField(
          fieldKey: const Key('profile.resumes.title'),
          label: 'Title',
          controller: _text,
          maxLength: maxResumeTitle,
          textInputAction: TextInputAction.done,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => _save(),
        ),
      ],
    );
  }
}
