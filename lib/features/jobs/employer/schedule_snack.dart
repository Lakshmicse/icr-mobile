import 'package:flutter/material.dart';

import '../../../core/util/links.dart' show showMessage;

/// "Asha Rao moved to interview." with **Schedule**, after a move to Interview when booking a round is then the next
/// step (`applicantNextStepOf` on the applicant's page, `applicantRowNextStep` on the pipeline). Schedule opens the same
/// interview sheet as the screen's own button.
///
/// The app's snacks go to the one root messenger, so a snack follows the reader to the next screen. This one belongs
/// to the screen that showed it: it goes when that screen is left (call [dismiss] from `dispose`) or covered by
/// another page, and Schedule acts only while that screen is the one in front, so it never opens a sheet over another
/// screen or does nothing on one. Returns null, after a plain snack, when the screen is not in front any more.
class ScheduleSnack {
  ScheduleSnack._(this._route, this._messenger);

  final ModalRoute<Object?>? _route;
  final ScaffoldMessengerState _messenger;
  ScaffoldFeatureController<SnackBar, SnackBarClosedReason>? _controller;

  /// Until the messenger reports it closed.
  bool _open = true;

  /// Once it is on screen; from then until it closes it is the messenger's current snack, the only one its controller
  /// may close.
  bool _visible = false;

  /// Its screen was left or covered: no Schedule, and it goes as soon as it may.
  bool _gone = false;

  static ScheduleSnack? show(
    BuildContext context, {
    required String message,
    required Key actionKey,
    required VoidCallback onSchedule,
  }) {
    final route = ModalRoute.of(context);
    if (!(route?.isCurrent ?? true)) {
      showMessage(context, message);
      return null;
    }
    final messenger = ScaffoldMessenger.of(context)..hideCurrentSnackBar();
    final snack = ScheduleSnack._(route, messenger);
    final controller = messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        persist: false, // a snack with an action would otherwise stay over every screen until pressed
        onVisible: snack._shown,
        action: SnackBarAction(
          key: actionKey,
          label: 'Schedule',
          onPressed: () {
            if (snack._inFront) onSchedule();
          },
        ),
      ),
    );
    snack._controller = controller;
    route?.secondaryAnimation?.addStatusListener(snack._covered);
    controller.closed.whenComplete(snack._closed);
    return snack;
  }

  bool get _inFront => _open && !_gone && (_route?.isCurrent ?? true);

  /// Takes the snack away, for a screen being left. A screen is left while the widget tree is locked, so the snack is
  /// closed once the frame ends.
  void dismiss() {
    if (_gone || !_open) return;
    _gone = true;
    _detach();
    if (_visible) WidgetsBinding.instance.addPostFrameCallback((_) => _close());
  }

  void _shown() {
    _visible = true;
    // Left before it came on screen (queued behind another snack): it goes now.
    if (_gone) _close();
  }

  void _covered(AnimationStatus status) {
    // A page pushed over the screen drives its secondary animation; a sheet over it does not.
    if (status == AnimationStatus.forward || status == AnimationStatus.completed) dismiss();
  }

  void _close() {
    // Not when the whole app went with the screen: the messenger is gone, and its snacks with it.
    if (_open && _visible && _messenger.mounted) _controller?.close();
  }

  void _closed() {
    _open = false;
    _detach();
  }

  void _detach() => _route?.secondaryAnimation?.removeStatusListener(_covered);
}
