import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/buttons.dart';
import '../../../core/widgets/detail_sheet.dart' show SheetHandle;
import '../../../core/widgets/section_heading.dart' show Hairline;
import '../messaging_styles.dart';

/// Where the phone is, as the composer's Location pill found it.
class FoundLocation {
  const FoundLocation({required this.latitude, required this.longitude, this.accuracy});

  final double latitude;
  final double longitude;

  /// How close the point is, in metres; null when the phone did not measure it.
  final double? accuracy;

  String get _lat => latitude.toStringAsFixed(6);
  String get _lng => longitude.toStringAsFixed(6);

  /// "12.971599, 77.594563", as the link carries them.
  String get coordinates => '$_lat, $_lng';

  /// The link the message carries; "Open in Maps" opens the same one, so what is checked is what is sent.
  String get link => 'https://maps.google.com/?q=$_lat,$_lng';

  /// The message (9 Nov 2026: the API has no place message, so a map link anyone can open is the message).
  String get message => '📍 My location: $link';
}

/// "Accurate to about 14 m", "Accurate to about 2.4 km"; never less than a metre.
String accuracyLine(double metres) {
  final m = metres.round();
  if (m < 1000) return 'Accurate to about ${m < 1 ? 1 : m} m';
  final km = (metres / 1000).toStringAsFixed(1).replaceFirst(RegExp(r'\.0$'), '');
  return 'Accurate to about $km km';
}

/// Opens [ShareLocationSheet] over the thread. True only on Send; Cancel, a tap outside, a swipe down or Back send
/// nothing.
Future<bool> showShareLocationSheet(
  BuildContext context, {
  required FoundLocation found,
  required VoidCallback onViewMap,
}) async {
  final send = await showModalBottomSheet<bool>(
    context: context,
    backgroundColor: Colors.white,
    isScrollControlled: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(16))),
    builder: (_) => ShareLocationSheet(found: found, onViewMap: onViewMap),
  );
  return send == true;
}

/// "Send This Location?": what the Location pill found, asked before anything is sent (B9, 11 Dec 2026: one tap used
/// to send it at once). The point and how close it is, "Open in Maps" (the phone's map app; the sheet stays open for
/// the answer), then Cancel and Send.
class ShareLocationSheet extends StatelessWidget {
  const ShareLocationSheet({super.key, required this.found, required this.onViewMap});

  final FoundLocation found;
  final VoidCallback onViewMap;

  @override
  Widget build(BuildContext context) {
    final accuracy = found.accuracy;
    return SafeArea(
      top: false,
      // Scrolls only when it cannot fit (a phone on its side with the largest text); otherwise it never takes a drag,
      // so a swipe down still closes the sheet.
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
        child: Column(
          key: const ValueKey('location-sheet'),
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SheetHandle(rule: false, height: 28, top: 10),
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.primary.withValues(alpha: 0.08), shape: BoxShape.circle),
                  child: const Icon(LucideIcons.mapPin, size: 20, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Send This Location?', style: ChatText.sheetTitle),
                      const SizedBox(height: 2),
                      Text('Everyone in this conversation will see it.', style: ChatText.meetingSub),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Hairline(),
            _Fact(key: const ValueKey('location-point'), icon: LucideIcons.crosshair, text: found.coordinates),
            // Only a measured accuracy is said (the phone reports 0 when it has none).
            if (accuracy != null && accuracy.isFinite && accuracy > 0)
              _Fact(
                key: const ValueKey('location-accuracy'),
                icon: LucideIcons.locateFixed,
                text: accuracyLine(accuracy),
              ),
            const SizedBox(height: 4),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton.icon(
                key: const ValueKey('location-map'),
                onPressed: onViewMap,
                icon: const Icon(LucideIcons.map, size: 16),
                label: const Text('Open in Maps'),
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.primary,
                  minimumSize: const Size(0, 44),
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  textStyle: ChatText.fileAction,
                ),
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    key: const ValueKey('location-cancel'),
                    onPressed: () => Navigator.of(context).pop(false),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.slate600,
                      side: const BorderSide(color: AppColors.outlineVariant),
                      minimumSize: const Size.fromHeight(46),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: const Text('Cancel'),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  flex: 2,
                  child: PrimaryButton(
                    key: const ValueKey('location-send'),
                    label: 'Send',
                    icon: Icons.send,
                    height: 46,
                    onPressed: () => Navigator.of(context).pop(true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// One fact under the title: a glyph and a line (as the Join sheet's).
class _Fact extends StatelessWidget {
  const _Fact({super.key, required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.onSurfaceVariant),
        const SizedBox(width: 10),
        Expanded(child: Text(text, style: ChatText.meetingLine)),
      ],
    ),
  );
}
