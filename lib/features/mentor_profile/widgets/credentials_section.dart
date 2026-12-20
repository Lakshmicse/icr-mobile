import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../mentor_profile_models.dart';
import '../mentor_profile_styles.dart';

/// "Credentials", after Education and before the skills, as the website's `CredentialsSection` draws it: one row per
/// credential the mentor evidenced, each under the same check (ICR shows what the member lists and does not grade
/// it), "Certified Supply Chain Professional (CSCP)" over "ASCM · 2019"; then the codes they typed but did not
/// evidence, as outlined chips. Nothing when there is neither.
class CredentialsSection extends StatelessWidget {
  const CredentialsSection({super.key, required this.profile});

  final MentorProfile profile;

  @override
  Widget build(BuildContext context) {
    final p = profile;
    final codes = p.selfDeclaredCodes;
    if (p.credentials.isEmpty && codes.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.fromLTRB(10.2, 12.7, 10.2, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Credentials', style: MentorText.sectionWide),
          const SizedBox(height: 16.2),
          for (final c in p.credentials) ...[_CredentialRow(credential: c), const SizedBox(height: 14)],
          if (codes.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(11.4, 0, 0, 16.6),
              child: Wrap(spacing: 6.3, runSpacing: 5.4, children: [for (final code in codes) _CodeChip(code: code)]),
            )
          else
            const SizedBox(height: 2.6),
        ],
      ),
    );
  }
}

class _CredentialRow extends StatelessWidget {
  const _CredentialRow({required this.credential});

  final MentorCredential credential;

  @override
  Widget build(BuildContext context) {
    final c = credential;
    final line = c.issuedLine;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(width: 11.4),
        const Padding(
          padding: EdgeInsets.only(top: 1),
          child: Icon(LucideIcons.circleCheck, size: 15, color: AppColors.primary),
        ),
        const SizedBox(width: 10.5),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.only(right: 11.4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(c.title, style: MentorText.school),
                if (line != null) ...[
                  const SizedBox(height: 4),
                  Text(line, style: MentorText.batch, maxLines: 1, overflow: TextOverflow.ellipsis),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// A self-declared code: the Skills chips' size, outlined with a hairline, no fill.
class _CodeChip extends StatelessWidget {
  const _CodeChip({required this.code});

  final String code;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 28.4,
      padding: const EdgeInsets.symmetric(horizontal: 8.55),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.outlineVariant),
        borderRadius: BorderRadius.circular(14.2),
      ),
      child: Center(widthFactor: 1, child: Text(code, style: MentorText.skill)),
    );
  }
}
