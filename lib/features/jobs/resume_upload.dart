/// A new résumé while applying (the website's `ApplyDialog` "Upload a new resume"): the phone's file chooser, and the
/// button under the résumé choice.
library;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text.dart';
import 'apply_rules.dart';
import 'job_models.dart';
import 'jobs_styles.dart';

/// How the apply form asks for a file; a test stands in for the phone's chooser.
typedef PickResumeFile = Future<ResumeFile?> Function();

/// Asks the phone for a PDF, a Word document or an image and reads it. Null when the member backed out.
Future<ResumeFile?> pickResumeFile() async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: resumeExtensions);
  if (file == null) return null;
  return ResumeFile(bytes: await file.readAsBytes(), name: file.name);
}

/// "Upload a New Résumé" (or "Library Full (5)" once the library holds five), with a spinner while one is on its way,
/// and the line saying where new uploads go.
class ResumeUploadButton extends StatelessWidget {
  const ResumeUploadButton({super.key, required this.count, required this.busy, required this.onPressed, this.problem});

  /// How many résumés the member has.
  final int count;
  final bool busy;
  final VoidCallback? onPressed;

  /// Why the last upload did not go through.
  final String? problem;

  bool get full => count >= maxResumes;

  @override
  Widget build(BuildContext context) {
    final enabled = !busy && !full && onPressed != null;
    final color = enabled ? AppColors.primary : AppColors.outline;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton.icon(
          key: const ValueKey('apply-upload-resume'),
          style: TextButton.styleFrom(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            minimumSize: const Size(0, 36),
            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
          onPressed: enabled ? onPressed : null,
          icon: busy
              ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
              : Icon(LucideIcons.upload, size: 16, color: color),
          label: Text(
            full ? 'Library Full ($maxResumes)' : 'Upload a New Résumé',
            style: AppText.link.copyWith(fontSize: 13, color: color),
          ),
        ),
        Text('New uploads are saved to your résumé library for next time.', style: JobsText.formHelp),
        if (problem != null) ...[
          const SizedBox(height: 4),
          Text(
            problem!,
            key: const ValueKey('apply-upload-problem'),
            style: JobsText.formHelp.copyWith(color: AppColors.error),
          ),
        ],
      ],
    );
  }
}
