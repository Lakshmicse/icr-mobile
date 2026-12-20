import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Opens a profile's photo or cover full size: the app's one picture viewer, as the website's `ViewablePhoto` and
/// `ViewableCover` are its one (a mentor's page and a member's page both open it). LinkedIn's near-black panel over the
/// whole screen, the app's bars included (the root navigator), the picture in the middle and a white cross at the top
/// right; Back closes it too. [round] draws a photo as a circle up to 500 dp across, smaller where the screen is (room
/// is left for the cross); otherwise the picture is a cover at its 4:1 across the screen, with small corners. [label]
/// names what is shown ("Asha Verma's photo").
Future<void> showPictureViewer(
  BuildContext context, {
  required Widget picture,
  required String label,
  bool round = true,
}) => Navigator.of(context, rootNavigator: true).push<void>(
  PageRouteBuilder<void>(
    opaque: true,
    barrierLabel: 'Close',
    transitionDuration: const Duration(milliseconds: 180),
    reverseTransitionDuration: const Duration(milliseconds: 140),
    pageBuilder: (_, _, _) => PictureViewer(picture: picture, label: label, round: round),
    transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
  ),
);

/// The viewer's page; [showPictureViewer] pushes it. Key `picture.viewer`, its cross `picture.viewer.close`.
class PictureViewer extends StatelessWidget {
  const PictureViewer({super.key, required this.picture, required this.label, this.round = true});

  /// LinkedIn's viewer panel (the website's `PANEL`), so the picture is what is lit.
  static const panel = Color(0xFF1B1F23);

  final Widget picture;
  final String label;
  final bool round;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light.copyWith(statusBarColor: panel, systemNavigationBarColor: panel),
      child: Material(
        key: const Key('picture.viewer'),
        color: panel,
        child: SafeArea(
          child: Stack(
            children: [
              Positioned.fill(
                child: LayoutBuilder(
                  builder: (context, box) {
                    final across = math.max(0.0, box.maxWidth - 32);
                    final Widget shown = round
                        ? ClipOval(
                            child: SizedBox.square(
                              // The website's `min(500px, 100%, 100vh - 184px)`: room above and below for the cross.
                              dimension: math.max(0.0, math.min(500.0, math.min(across, box.maxHeight - 112))),
                              child: picture,
                            ),
                          )
                        : SizedBox(
                            width: across,
                            child: AspectRatio(
                              aspectRatio: 4,
                              child: ClipRRect(borderRadius: BorderRadius.circular(4), child: picture),
                            ),
                          );
                    return Center(
                      child: Semantics(label: label, image: true, container: true, child: shown),
                    );
                  },
                ),
              ),
              Positioned(
                top: 4,
                right: 4,
                child: IconButton(
                  key: const Key('picture.viewer.close'),
                  tooltip: 'Close',
                  onPressed: () => Navigator.of(context).maybePop(),
                  // The website's `CloseIcon`.
                  icon: const Icon(Icons.close, size: 28, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
