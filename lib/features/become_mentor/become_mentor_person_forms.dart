import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../account/widgets/photo_picker.dart' show editIfPicture;
import '../mentorship_my/mentoring_format.dart';
import '../mentorship_my/widgets/forms.dart';
import '../mentorship_my/widgets/kit.dart';
import 'become_mentor_models.dart';
import 'become_mentor_widgets.dart';

/// Chooses a file on the phone; null when the person backs out. A screen takes one of these in its constructor so a
/// test can hand a file in without a platform picker.
typedef FilePick = Future<PickedFile?> Function();

/// The most a piece of evidence may weigh (10 MB). The photo is the profile's own sheet since 11 Dec 2026.
const maxEvidenceBytes = 10 * 1024 * 1024;

/// A PDF or a picture of a certificate, a letter, a proof of employment.
Future<PickedFile?> pickEvidenceFromDevice() async {
  final file = await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf', 'png', 'jpg', 'jpeg', 'webp'],
  );
  if (file == null) return null;
  return PickedFile(bytes: await file.readAsBytes(), name: file.name);
}

/// The sentence for a file that is too heavy, or null when it is fine.
String? fileProblem(PickedFile f, {required int max}) =>
    f.bytes.length <= max ? null : 'The file is too large. Choose one under ${max ~/ (1024 * 1024)} MB.';

// ---------------------------------------------------------------------------
// Evidence
// ---------------------------------------------------------------------------

/// Attaches a document as evidence (a certificate, a proof of employment, a reference). The file is uploaded first,
/// then attached; ICR staff may check it.
class DocumentForm extends StatefulWidget {
  const DocumentForm({super.key, required this.pick, required this.onSave});

  final FilePick pick;
  final Future<String?> Function(PickedFile file, String kind, String? label) onSave;

  @override
  State<DocumentForm> createState() => _DocumentFormState();
}

class _DocumentFormState extends State<DocumentForm> with SheetState<DocumentForm> {
  String _kind = 'CERTIFICATION';
  final _label = TextEditingController();
  PickedFile? _file;

  @override
  void dispose() {
    _label.dispose();
    super.dispose();
  }

  Future<void> _choose() async {
    final chosen = await widget.pick();
    if (chosen == null || !mounted) return;
    // A picture goes through the picture editor first (owner, 24 Dec 2026), at its own shape; a PDF as it is.
    final f = await editIfPicture(
      context,
      chosen,
      bytes: chosen.bytes,
      name: chosen.name,
      max: maxEvidenceBytes,
      rebuild: (bytes, name) => PickedFile(bytes: bytes, name: name, mimeType: 'image/png'),
    );
    if (f == null || !mounted) return;
    setState(() {
      _file = f;
      problem = fileProblem(f, max: maxEvidenceBytes);
    });
  }

  @override
  Widget build(BuildContext context) {
    return frame(
      title: 'Add a Document',
      subtitle:
          'A supporting document, such as a certificate, proof of employment or a reference. ICR staff may check it. A PDF or an image, under 10 MB.',
      submitLabel: 'Attach',
      onSubmit: busy
          ? null
          : () => send(
              () => _file == null ? 'Choose the file to attach.' : fileProblem(_file!, max: maxEvidenceBytes),
              () => widget.onSave(_file!, _kind, _label.text),
            ),
      children: [
        FieldBlock(
          label: 'Document Type',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final MapEntry(key: key, value: label) in mentorDocumentKinds.entries)
                ChoiceChip(
                  key: ValueKey('kind-$key'),
                  label: Text(label),
                  selected: _kind == key,
                  onSelected: (_) => setState(() => _kind = key),
                ),
            ],
          ),
        ),
        FieldBlock(
          label: 'Label (Optional)',
          child: TextField(
            key: const ValueKey('doc-label'),
            controller: _label,
            maxLength: 200,
            style: MentoringText.formInput,
            decoration: fieldDecoration('CFMP certificate, 2021').copyWith(counterText: ''),
          ),
        ),
        FieldBlock(
          label: 'File',
          child: Row(
            children: [
              QuietButton(
                key: const ValueKey('doc-choose'),
                label: _file == null ? 'Choose a File' : 'Choose Another',
                icon: LucideIcons.paperclip,
                onPressed: busy ? null : _choose,
              ),
              if (_file != null) ...[
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${_file!.name} · ${fileSizeLabel(_file!.bytes.length)}',
                    key: const ValueKey('doc-file'),
                    style: MentoringText.meta,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }
}
