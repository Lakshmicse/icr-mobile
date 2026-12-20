import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../account/account_labels.dart' show roleLabel;
import '../../career/career_styles.dart';
import '../../career/career_widgets.dart' show CareerNotice;
import '../hire_models.dart';
import '../hire_words.dart';
import 'hire_kit.dart';

/// The website's `NoCompany` for a page whose work belongs to a company: someone acting as themselves who belongs
/// to companies is offered the switch; someone who belongs to none is told how to be invited, and may create one.
class NoCompanyNotice extends StatelessWidget {
  const NoCompanyNotice({
    super.key,
    required this.lead,
    required this.holdsCompanies,
    required this.onSwitch,
    required this.onCreate,
    required this.onSupport,
  });

  /// What on the page belongs to a company ("Interview panels are made up of a company's team.").
  final String lead;

  /// They belong to at least one company (`GET /me/companies`).
  final bool holdsCompanies;
  final VoidCallback onSwitch;
  final VoidCallback onCreate;
  final VoidCallback onSupport;

  @override
  Widget build(BuildContext context) {
    if (holdsCompanies) {
      return CareerNotice(
        icon: LucideIcons.building2,
        title: personalAccountTitle,
        body: switchDescription(lead),
        action: switchCompany,
        onAction: onSwitch,
      );
    }
    return CareerNotice(
      icon: LucideIcons.building2,
      title: notLinkedTitle,
      body: inviteOrCreateDescription(lead),
      action: createCompany,
      onAction: onCreate,
      secondary: contactSupport,
      onSecondary: onSupport,
    );
  }
}

/// The website's `NoAccess` for a page the person's role does not open: when one of their other companies gives
/// them a role that does, one button per such company ("Northwind Facilities · Recruiter"), which switches to it
/// where the page stays; otherwise "Access Denied".
class NoAccessNotice extends StatelessWidget {
  const NoAccessNotice({super.key, required this.elsewhere, required this.onSwitch, this.busy = false, this.onBack});

  /// The other companies where they hold a role that opens the page.
  final List<HeldCompany> elsewhere;
  final ValueChanged<HeldCompany> onSwitch;

  /// A switch is on its way: the buttons wait, as the website's do.
  final bool busy;

  /// "Back to Dashboard"; left out when null.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final switching = elsewhere.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 44, 28, 32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (!switching) ...[
            Container(
              width: 56,
              height: 56,
              decoration: const BoxDecoration(color: AppColors.surfaceContainer, shape: BoxShape.circle),
              child: const Icon(LucideIcons.lock, size: 26, color: AppColors.onSurfaceVariant),
            ),
            const SizedBox(height: 12),
          ],
          Text(
            switching ? switchToOpenTitle : accessDeniedTitle,
            textAlign: TextAlign.center,
            style: AppText.postTitle.copyWith(fontSize: 16, height: 1.3),
          ),
          const SizedBox(height: 6),
          Text(switching ? switchToOpenBody : accessDeniedBody, textAlign: TextAlign.center, style: CareerText.body),
          const SizedBox(height: 16),
          for (final c in elsewhere)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: HireButton(
                key: ValueKey('switch-to-${c.companyId}'),
                label: '${c.name} · ${roleLabel(c.role)}',
                filled: true,
                onPressed: busy ? null : () => onSwitch(c),
              ),
            ),
          if (onBack != null)
            TextButton(
              key: const ValueKey('back-to-dashboard'),
              onPressed: onBack,
              child: Text(backToDashboard, style: CareerText.link),
            ),
        ],
      ),
    );
  }
}
