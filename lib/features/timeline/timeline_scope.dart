import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'timeline_controller.dart';
import 'timeline_nav.dart';

/// Gives the Home timeline's [TimelineController] and [TimelineNav] to everything below it, so cards, rows, sheets and
/// the post page read them with `context.read/watch` instead of long lists of callbacks.
///
/// The scope does not own the controller: whoever made it disposes of it (`app.dart` keeps one per signed-in member
/// and company, like the other tabs' controllers). Placed above Home, the scope also tells the controller when the
/// app goes to the background and comes back ([observeLifecycle]): what the reader did on screen is sent then, and
/// the check for new posts pauses.
///
/// A sheet or a page pushed on the root navigator sits above the scope, so it is wrapped again with [wrap] (or opened
/// with [push]).
class TimelineScope extends StatefulWidget {
  const TimelineScope({
    super.key,
    required this.controller,
    required this.nav,
    required this.child,
    this.observeLifecycle = true,
  });

  final TimelineController controller;
  final TimelineNav nav;
  final Widget child;

  /// Forward the app's lifecycle to the controller. True for the one scope above Home; [wrap] passes false.
  final bool observeLifecycle;

  /// [child] under the controller and nav that [context] reads: for a sheet's or a pushed page's builder, which is
  /// built above the scope.
  static Widget wrap(BuildContext context, Widget child) => TimelineScope(
    controller: context.read<TimelineController>(),
    nav: context.read<TimelineNav>(),
    observeLifecycle: false,
    child: child,
  );

  /// Pushes [builder]'s page on [context]'s navigator, inside the same controller and nav.
  static Future<T?> push<T>(BuildContext context, WidgetBuilder builder, {bool fullscreenDialog = false}) {
    final controller = context.read<TimelineController>();
    final nav = context.read<TimelineNav>();
    return Navigator.of(context).push<T>(
      MaterialPageRoute<T>(
        fullscreenDialog: fullscreenDialog,
        builder: (route) => TimelineScope(
          controller: controller,
          nav: nav,
          observeLifecycle: false,
          child: Builder(builder: builder),
        ),
      ),
    );
  }

  @override
  State<TimelineScope> createState() => _TimelineScopeState();
}

class _TimelineScopeState extends State<TimelineScope> {
  AppLifecycleListener? _lifecycle;

  @override
  void initState() {
    super.initState();
    _listen();
  }

  @override
  void didUpdateWidget(TimelineScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.observeLifecycle != widget.observeLifecycle || oldWidget.controller != widget.controller) {
      _lifecycle?.dispose();
      _lifecycle = null;
      _listen();
    }
  }

  void _listen() {
    if (!widget.observeLifecycle) return;
    _lifecycle = AppLifecycleListener(
      onStateChange: (state) => widget.controller.setAppActive(state == AppLifecycleState.resumed),
    );
  }

  @override
  void dispose() {
    _lifecycle?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<TimelineController>.value(value: widget.controller),
      Provider<TimelineNav>.value(value: widget.nav),
    ],
    child: widget.child,
  );
}
