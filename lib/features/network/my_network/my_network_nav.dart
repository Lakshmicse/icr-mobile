import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/util/screen_trail.dart' show SitePlace;
import '../../shell/app_shell.dart';
import '../../shell/icr_bottom_nav.dart' show AppTab;
import '../connections/connection_models.dart' show InvitationDirection;
import '../connections/manage_invitations_screen.dart' show openManageInvitations;
import 'connections/my_connections_screen.dart';
import 'follow/my_follow_screen.dart';
import 'landing/my_network_screen.dart';
import 'manage/manage_my_network_screen.dart';
import 'my_network_controller.dart';

/// The website path a My Network page stands for (D13), for `SitePlace` (Android's restore) and for links: `/network`
/// (the landing), `/network?tab=invitations[&direction=sent][&focus=<id>]`, `/network?tab=connections`,
/// `/network?tab=following[&list=followers]`, and the app's own `/network?tab=manage` (Manage my network, which the
/// website draws as the overview card on its landing; the website opens its landing for it).
String myNetworkPath({String? tab, bool sent = false, String? focusId, bool followers = false}) {
  final query = [
    if (tab != null && tab.isNotEmpty) 'tab=${Uri.encodeQueryComponent(tab)}',
    if (tab == 'invitations' && sent) 'direction=sent',
    if (tab == 'invitations' && focusId != null && focusId.isNotEmpty) 'focus=${Uri.encodeQueryComponent(focusId)}',
    if (tab == 'following' && followers) 'list=followers',
  ];
  return query.isEmpty ? '/network' : '/network?${query.join('&')}';
}

/// Where My Network's pages open from anywhere in the app (NETWORK.md "Seams"). The pages are pushed over the shell
/// with [AppShell.push], above the session's providers, so [push] puts the session's [MyNetworkController] back
/// above each page (as `GroupsScope.push` does for Groups) and names its website path.
abstract final class MyNetworkNav {
  /// The My Network tab: the shell leaves any page pushed over it and shows the tab. Outside a shell (a screen
  /// mounted alone) the landing is pushed instead.
  static void selectTab(BuildContext context) {
    final controller = MyNetworkController.of(context);
    if (AppShell.currentTab(context) == null) {
      unawaited(
        Navigator.of(context).push<void>(
          MaterialPageRoute<void>(
            builder: (_) => _scoped(controller, SitePlace(path: myNetworkPath(), child: const MyNetworkScreen())),
          ),
        ),
      );
    } else {
      AppShell.goToTab(context, AppTab.network);
    }
    controller?.tabShown();
  }

  /// The Invitation manager (P08's `openManageInvitations`): Received, or Sent; [focusId] is the invitation a
  /// notification named, which the list opens on.
  static Future<void> openInvitationManager(BuildContext context, {bool sent = false, String? focusId}) =>
      openManageInvitations(
        context,
        direction: sent ? InvitationDirection.sent : InvitationDirection.received,
        focusId: focusId,
      );

  /// The reader's Connections (D7).
  static Future<void> openConnections(BuildContext context) =>
      push<void>(context, (_) => const MyConnectionsScreen(), place: myNetworkPath(tab: 'connections'));

  /// Following and followers (D8), on Followers when [followers].
  static Future<void> openFollowing(BuildContext context, {bool followers = false}) => push<void>(
    context,
    (_) => MyFollowScreen(followers: followers),
    place: myNetworkPath(tab: 'following', followers: followers),
  );

  /// Manage my network (D9).
  static Future<void> openManageMyNetwork(BuildContext context) =>
      push<void>(context, (_) => const ManageMyNetworkScreen(), place: myNetworkPath(tab: 'manage'));

  /// Pushes a My Network page over the shell, with the session's controller above it and [place] as its website
  /// path.
  static Future<T?> push<T>(BuildContext context, WidgetBuilder builder, {String? place}) {
    final controller = MyNetworkController.of(context);
    return AppShell.push<T>(
      context,
      (_) => _scoped(
        controller,
        SitePlace(
          path: place,
          child: Builder(builder: builder),
        ),
      ),
    );
  }

  static Widget _scoped(MyNetworkController? controller, Widget child) =>
      controller == null ? child : ChangeNotifierProvider<MyNetworkController>.value(value: controller, child: child);

  /// Whether [uri] is the website's My Network (`/network`, any host, a trailing slash allowed).
  static bool isMyNetworkUri(Uri uri) {
    var path = uri.path;
    while (path.length > 1 && path.endsWith('/')) {
      path = path.substring(0, path.length - 1);
    }
    return path == '/network';
  }

  /// Opens what a `/network` link names (D13): `?tab=invitations[&direction=sent][&focus=<id>]` the Invitation
  /// manager, `?tab=connections` the Connections page, `?tab=following[&list=followers]` Following and followers on
  /// the right tab, `?tab=manage` Manage my network; `/network`, `?tab=grow` and any other tab the My Network tab.
  /// False, opening nothing, when [uri] is not `/network`.
  static bool openPath(BuildContext context, Uri uri) {
    if (!isMyNetworkUri(uri)) return false;
    final query = uri.queryParameters;
    final focus = query['focus']?.trim();
    switch (query['tab']) {
      case 'invitations':
        unawaited(
          openInvitationManager(
            context,
            sent: query['direction'] == 'sent',
            focusId: focus == null || focus.isEmpty ? null : focus,
          ),
        );
      case 'connections':
        unawaited(openConnections(context));
      case 'following':
        unawaited(openFollowing(context, followers: query['list'] == 'followers'));
      case 'manage':
        unawaited(openManageMyNetwork(context));
      default:
        selectTab(context);
    }
    return true;
  }
}
