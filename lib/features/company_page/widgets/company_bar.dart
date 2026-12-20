import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../marketplace/marketplace_styles.dart';
import '../../marketplace/quote_models.dart' show ownListingNote;

/// The bar pinned at a seller's foot (the website's phone bar): "Request for Quote (RFQ)" and the message icon for a
/// buyer, the note about quote requests for the company's own team acting for it.
class CompanyBar extends StatelessWidget {
  const CompanyBar({
    super.key,
    required this.name,
    required this.own,
    required this.canMessage,
    required this.onQuote,
    required this.onMessage,
  });

  final String name;

  /// The viewer acts for this company: the note, no buttons.
  final bool own;

  /// The message icon: while the company takes messages and the viewer is not on its team.
  final bool canMessage;
  final VoidCallback onQuote;
  final VoidCallback onMessage;

  static const height = 66.0;

  @override
  Widget build(BuildContext context) => Container(
    decoration: const BoxDecoration(
      color: Colors.white,
      border: Border(top: BorderSide(color: AppColors.blockRule, width: 1)),
    ),
    child: SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, 12, canMessage && !own ? 4 : 12, 12),
        child: Row(
          children: [
            Expanded(
              child: own
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(ownListingNote, key: const ValueKey('own-listing'), style: MartText.sheetRowMuted),
                    )
                  : Material(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(21),
                      child: InkWell(
                        key: const ValueKey('request-quote'),
                        borderRadius: BorderRadius.circular(21),
                        onTap: onQuote,
                        child: SizedBox(
                          height: 42,
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(LucideIcons.zap, size: 14, color: Colors.white),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  'Request for Quote (RFQ)',
                                  style: MartText.rfqButton,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
            ),
            if (canMessage && !own)
              Tooltip(
                message: 'Send Message',
                child: Semantics(
                  button: true,
                  label: 'Message $name',
                  child: InkResponse(
                    key: const ValueKey('message-supplier'),
                    onTap: onMessage,
                    radius: 26,
                    child: const SizedBox(
                      width: 56,
                      height: 42,
                      child: Icon(LucideIcons.send, size: 21, color: AppColors.primary),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
