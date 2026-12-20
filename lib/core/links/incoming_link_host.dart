import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../util/links.dart' show SiteRouteOpener, SiteRoutes;
import 'incoming_links.dart';

/// What a page of the website opens in the app, for [IncomingLinkHost.route].
typedef IncomingLinkRoute = SiteRouteOpener? Function(Uri uri);

/// Opens the pages of the website handed to the app from outside ([IncomingLinks]) in the signed-in app. It is
/// mounted around the shell (`lib/app.dart`), so it is there only while a member is signed in: a link that came while
/// signed out opens right after the sign-in, and one that opened the app opens over the app as it starts, Home under
/// it, so Back leaves the page for Home.
///
/// Right after a sign-in it waits until the app itself is on screen: sign-up signs the new member in at "About You"
/// and still asks "Your Work" on the same screen, above the app, which a page opened then would cover (or, for a tab's
/// page, close: `AppShell.goToTab` goes back to the shell). Once the app has been on screen, a page that comes opens at
/// once, over whatever is open, and so does one that comes after the app is built again for another company.
///
/// A page opens as a link inside the app does ([SiteRoutes.inApp]): the app's own screen for it, else the app's web
/// view, signed in. One the app must not show (a payment, a file) goes to the phone's browser by name
/// ([IncomingLinks.browse]), never through url_launcher, which Android would hand straight back to the app. The
/// website's own pages that sit where the router reads a record's id are the router's to name, as for a link inside
/// the app (`/events/mine` the web view, `/mentorship/groups/new` the app's composer: `_inAppRecord` in
/// `lib/app_screens.dart`).
class IncomingLinkHost extends StatefulWidget {
  const IncomingLinkHost({super.key, required this.child, this.links, this.route});

  final Widget child;

  /// Where the links come from; [IncomingLinks.instance] when null.
  final IncomingLinks? links;

  /// What a page opens; [SiteRoutes.inApp] when null.
  final IncomingLinkRoute? route;

  @override
  State<IncomingLinkHost> createState() => _IncomingLinkHostState();
}

class _IncomingLinkHostState extends State<IncomingLinkHost> {
  late final IncomingLinkOpener _opener = _open;
  bool _attached = false;
  bool _attaching = false;

  IncomingLinks _of(IncomingLinkHost w) => w.links ?? IncomingLinks.instance;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _attachWhenUp();
  }

  /// Attaches once the app is on screen: its route is the top one (no sign-up step over it), or the app has been on
  /// screen since the sign-in. Asking whether the route is current also rebuilds this when that changes. It attaches
  /// after the frame, not while the app is being built: what is waiting is taken then, and the sign-in screen's
  /// notice, still fading out, hears of it.
  void _attachWhenUp() {
    if (_attached || _attaching) return;
    final onTop = ModalRoute.isCurrentOf(context) ?? true;
    if (!onTop && !_of(widget).shellUp) return;
    _attaching = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _attaching = false;
      if (!mounted || _attached) return;
      _attached = true;
      _of(widget).attach(_opener);
    });
  }

  @override
  void didUpdateWidget(IncomingLinkHost old) {
    super.didUpdateWidget(old);
    if (_attached && _of(old) != _of(widget)) {
      _of(old).detach(_opener);
      _of(widget).attach(_opener);
    }
  }

  @override
  void dispose() {
    if (_attached) _of(widget).detach(_opener);
    super.dispose();
  }

  Future<void> _open(Uri uri) async {
    // After a frame: the shell under the host is built by then, and so is the links' resolver it reads. One is asked
    // for, since nothing else may draw one (a link taken as the host attaches, after a frame).
    final scheduler = SchedulerBinding.instance..ensureVisualUpdate();
    await scheduler.endOfFrame;
    if (!mounted) return;
    final open = (widget.route ?? SiteRoutes.inApp)(uri);
    if (open == null) {
      await _of(widget).browse(uri);
      return;
    }
    await open(context);
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
