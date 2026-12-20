import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../mentoring_links.dart';
import '../mentoring_repository.dart';
import '../my_mentoring_controller.dart';
import '../my_mentoring_tabs.dart' show CertificatesTab, ReportsTab, SavedTab;
import '../pairing_screen.dart' show openPairing;
import '../widgets/kit.dart';

/// "Saved Mentors" from a side's ⋯: the shortlist, as My Mentoring's Saved tab shows it.
Future<void> openSavedMentorsPage(BuildContext context, {MyMentoringController? controller, MentorshipLinks? links}) =>
    _open(
      context,
      title: 'Saved Mentors',
      tab: MyTab.saved,
      controller: controller,
      links: links,
      body: (c, l) => SavedTab(controller: c, links: l),
    );

/// "Certificates" from a side's ⋯: what the member earned, as mentee and as mentor.
Future<void> openCertificatesPage(BuildContext context, {MyMentoringController? controller, MentorshipLinks? links}) =>
    _open(
      context,
      title: 'Certificates',
      tab: MyTab.certificates,
      controller: controller,
      links: links,
      body: (c, l) => CertificatesTab(controller: c, links: l),
    );

/// "Reports" from a side's ⋯: the concerns the member raised and what ICR said; a report opens its mentorship.
/// [focusId] is the report a concern notice names (`?concern=`): ringed, and brought into view once.
Future<void> openReportsPage(
  BuildContext context, {
  MyMentoringController? controller,
  MentorshipLinks? links,
  String? focusId,
}) {
  // One key for the page's life, so the report is brought into view once, not on every read.
  final focusKey = focusId == null ? null : GlobalKey(debugLabel: 'concern-$focusId');
  return _open(
    context,
    title: 'Reports',
    tab: MyTab.reports,
    controller: controller,
    links: links,
    body: (c, l) => Builder(
      builder: (page) => ReportsTab(
        controller: c,
        focusId: focusId,
        focusKey: focusKey,
        onOpenPairing: (id) => openPairing(page, id, links: l),
      ),
    ),
  );
}

Future<void> _open(
  BuildContext context, {
  required String title,
  required MyTab tab,
  required MyMentoringController? controller,
  required MentorshipLinks? links,
  required Widget Function(MyMentoringController controller, MentorshipLinks links) body,
}) {
  final resolved = MentorshipLinks.resolve(context, links);
  // A link or a notice opens the page with no screen behind it: it reads with its own controller.
  final repository = controller == null ? MentoringRepository(api: context.read<ApiClient>()) : null;
  return Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => _MorePage(
        title: title,
        tab: tab,
        controller: controller,
        repository: repository,
        links: resolved,
        body: body,
      ),
    ),
  );
}

class _MorePage extends StatefulWidget {
  const _MorePage({
    required this.title,
    required this.tab,
    required this.controller,
    required this.repository,
    required this.links,
    required this.body,
  });

  final String title;
  final MyTab tab;
  final MyMentoringController? controller;
  final MentoringRepository? repository;
  final MentorshipLinks links;
  final Widget Function(MyMentoringController controller, MentorshipLinks links) body;

  @override
  State<_MorePage> createState() => _MorePageState();
}

class _MorePageState extends State<_MorePage> {
  late final MyMentoringController _c = widget.controller ?? MyMentoringController(widget.repository!);
  bool get _own => widget.controller == null;

  @override
  void initState() {
    super.initState();
    // After the frame: a read tells the controller's listeners at once, and the screen behind may be listening.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _c.ensureTab(widget.tab);
    });
  }

  @override
  void dispose() {
    if (_own) _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return MentoringPage(
      title: widget.title,
      onBell: () => widget.links.notifications(context),
      body: ListenableBuilder(listenable: _c, builder: (context, _) => widget.body(_c, widget.links)),
    );
  }
}
