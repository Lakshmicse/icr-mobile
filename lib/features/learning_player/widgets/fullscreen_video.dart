import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// The video on a black page of its own, the phone turned sideways with the system bars hidden (the website's full
/// screen). The same player is drawn here through [builder], redrawn whenever [listenable] says something changed;
/// leaving puts every orientation and the system bars back.
class FullscreenVideo {
  FullscreenVideo._();

  /// How the page turns the phone; a test records the calls.
  @visibleForTesting
  static Future<void> Function(List<DeviceOrientation> orientations) orient = SystemChrome.setPreferredOrientations;

  /// How the page hides and shows the system bars; a test records the calls.
  @visibleForTesting
  static Future<void> Function(SystemUiMode mode) uiMode = _uiMode;

  static Future<void> _uiMode(SystemUiMode mode) => SystemChrome.setEnabledSystemUIMode(mode);

  /// Back to the real calls (between tests).
  @visibleForTesting
  static void reset() {
    orient = SystemChrome.setPreferredOrientations;
    uiMode = _uiMode;
  }

  static Future<void> _safely(Future<void> Function() call) async {
    try {
      await call();
    } catch (_) {
      // A platform with nothing to turn.
    }
  }

  /// Pushes the full-screen page and waits until it is left. [onPushed] is handed the page's route, so the player
  /// can leave it by itself (when the video ends).
  static Future<void> open(
    BuildContext context, {
    required Listenable listenable,
    required WidgetBuilder builder,
    ValueChanged<Route<void>>? onPushed,
  }) async {
    final navigator = Navigator.of(context, rootNavigator: true);
    await _safely(() => orient(const [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]));
    await _safely(() => uiMode(SystemUiMode.immersiveSticky));
    final route = PageRouteBuilder<void>(
      opaque: true,
      pageBuilder: (_, _, _) => _FullscreenPage(listenable: listenable, builder: builder),
      transitionsBuilder: (_, animation, _, child) => FadeTransition(opacity: animation, child: child),
    );
    try {
      final left = navigator.push(route);
      onPushed?.call(route);
      await left;
    } finally {
      await restore();
    }
  }

  /// The phone upright again, with its system bars.
  static Future<void> restore() async {
    await _safely(() => orient(const []));
    await _safely(() => uiMode(SystemUiMode.edgeToEdge));
  }
}

class _FullscreenPage extends StatelessWidget {
  const _FullscreenPage({required this.listenable, required this.builder});

  final Listenable listenable;
  final WidgetBuilder builder;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      key: const ValueKey('lesson-video-fullscreen-page'),
      backgroundColor: Colors.black,
      body: Center(
        child: ListenableBuilder(listenable: listenable, builder: (context, _) => builder(context)),
      ),
    );
  }
}
