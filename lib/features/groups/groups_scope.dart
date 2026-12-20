import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../core/util/screen_trail.dart' show SitePlace;
import '../timeline/timeline_controller.dart';
import '../timeline/timeline_nav.dart';
import '../timeline/timeline_scope.dart';
import 'data/post_places.dart';
import 'groups_controller.dart';
import 'groups_nav.dart';

/// Gives the groups feature's controller, nav and post places to everything below it (GROUPS.md §5.2, decision 4).
///
/// The group pages are pushed on the app's one navigator, above the session's providers, so each is wrapped again:
/// [push] (or [wrap] for a sheet) reads the groups' three and the timeline's controller and nav from the context it
/// is given and puts them back above the page, so the post card, its sheets, the comments, the post page and the post
/// box work inside it as on Home. The scope owns nothing: the session's controllers are disposed by `app.dart`.
class GroupsScope extends StatelessWidget {
  const GroupsScope({super.key, required this.groups, required this.nav, required this.places, required this.child});

  final GroupsController groups;
  final GroupsNav nav;
  final PostPlaces places;
  final Widget child;

  /// [child] under everything [context] reads (a sheet's or a pushed page's builder, built above the scopes): the
  /// groups' controller, nav and places, and the timeline's controller and nav.
  static Widget wrap(BuildContext context, Widget child) {
    final groups = context.read<GroupsController>();
    return GroupsScope(
      groups: groups,
      nav: context.read<GroupsNav>(),
      places: context.read<PostPlaces?>() ?? GroupPostPlaces(groups),
      child: TimelineScope(
        controller: context.read<TimelineController>(),
        nav: context.read<TimelineNav>(),
        observeLifecycle: false,
        child: child,
      ),
    );
  }

  /// Pushes [builder]'s page on [context]'s navigator inside the scopes; [place] is its website path (`SitePlace`,
  /// so Android's restore reopens it, decision 64); [replace] puts it in place of the page on top
  /// (`pushReplacement`).
  static Future<T?> push<T>(
    BuildContext context,
    WidgetBuilder builder, {
    String? place,
    bool fullscreenDialog = false,
    bool replace = false,
  }) {
    final groups = context.read<GroupsController>();
    final nav = context.read<GroupsNav>();
    final places = context.read<PostPlaces?>() ?? GroupPostPlaces(groups);
    final timeline = context.read<TimelineController>();
    final timelineNav = context.read<TimelineNav>();
    final route = MaterialPageRoute<T>(
      fullscreenDialog: fullscreenDialog,
      builder: (_) => GroupsScope(
        groups: groups,
        nav: nav,
        places: places,
        child: TimelineScope(
          controller: timeline,
          nav: timelineNav,
          observeLifecycle: false,
          child: SitePlace(
            path: place,
            child: Builder(builder: builder),
          ),
        ),
      ),
    );
    final navigator = Navigator.of(context);
    return replace ? navigator.pushReplacement<T, Object?>(route) : navigator.push<T>(route);
  }

  @override
  Widget build(BuildContext context) => MultiProvider(
    providers: [
      ChangeNotifierProvider<GroupsController>.value(value: groups),
      Provider<GroupsNav>.value(value: nav),
      Provider<PostPlaces>.value(value: places),
    ],
    child: child,
  );
}

/// The website paths of the pages under the one [context] is on, the nearest first: each pushed page's outermost
/// [SitePlace] ([GroupsScope.push] gives every group page one), read from the navigator's overlay, which holds every
/// page that keeps its state, the covered ones included, bottom to top. Pages without a place are skipped. A group
/// page and Manage's pages read it to close back to what lies under them once the group is deleted (GROUPS.md §2.13).
List<String> sitePlacesBelow(BuildContext context) {
  Element? mine;
  context.visitAncestorElements((element) {
    if (element.widget is SitePlace) {
      mine = element;
      return false;
    }
    return true;
  });
  final overlay = Navigator.maybeOf(context)?.overlay;
  if (overlay == null) return const [];
  final found = <(Element, String?)>[];
  void visit(Element element) {
    final widget = element.widget;
    if (widget is SitePlace) {
      found.add((element, widget.path));
      return;
    }
    element.visitChildren(visit);
  }

  overlay.context.visitChildElements(visit);
  final at = mine == null ? -1 : found.indexWhere((f) => identical(f.$1, mine));
  final below = at < 0 ? found : found.sublist(0, at);
  return [for (final (_, path) in below.reversed) ?path];
}
