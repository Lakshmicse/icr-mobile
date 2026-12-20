import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart' show showMessage;
import '../../core/widgets/title_bar.dart';
import '../learning/course_sheet.dart' show showCourseSheet;
import '../learning/learning_models.dart' show Course;
import '../notifications/notification_router.dart';
import '../notifications/notification_scope.dart';
import '../notifications/notifications_screen.dart' show openNotifications;
import '../shell/app_shell.dart';
import 'api_workspace_repository.dart';
import 'assignments_tab.dart';
import 'class_calendar_links.dart';
import 'demo_workspace_repository.dart';
import 'hand_in_sheet.dart' show WorkPicker;
import 'schedule_tab.dart';
import 'syllabus_tab.dart';
import 'workspace_controller.dart';
import 'workspace_files.dart';
import 'workspace_format.dart';
import 'workspace_kit.dart';
import 'workspace_models.dart';
import 'workspace_repository.dart';
import 'workspace_rules.dart';

/// Opens the learner's course page for [code] (the website's `/learning/courses/<code>[?tab=]`), on the tab [tab]
/// names. True when something the member did there changed what My Courses shows. The one entry point the app's
/// routes and notices use.
///
/// [fromMyCourses] says My Courses opened it, so the page's My Courses button only closes it.
Future<bool> openCourseWorkspace(BuildContext context, String code, {String? tab, bool fromMyCourses = false}) async {
  var changed = false;
  final scope = NotificationScope.of(context);
  await AppShell.push<void>(
    context,
    (c) => scope.wrap(
      CourseWorkspaceScreen(
        code: code,
        initialTab: workspaceTabFromQuery(tab),
        fromMyCourses: fromMyCourses,
        onBack: () => Navigator.of(c).pop(),
        onChanged: () => changed = true,
      ),
    ),
  );
  return changed;
}

/// Opens a course the member holds from My Courses, as the website's tile does (`learnerCourseHref`): a confirmed or
/// finished place opens the learner's course page, anything else the course sheet. True when something changed.
///
/// A caller other than My Courses (the hub's cards, the timeline) passes [fromMyCourses] false, so the page's My
/// Courses button opens My Courses rather than only closing the page.
Future<bool> openLearnerCourse(BuildContext context, Course course, {bool fromMyCourses = true}) async {
  final target = learnerCourseTarget(status: course.enrolment?.status);
  if (target == LearnerTarget.workspace) {
    return openCourseWorkspace(context, course.code, fromMyCourses: fromMyCourses);
  }
  await showCourseSheet(context, course);
  return false;
}

/// The learner's own page for a course they hold a confirmed place on (the website's `CourseWorkspacePage`): the
/// title, the progress bar, the finished line with View Certificate, and the Syllabus, Assignments and Schedule.
///
/// A member with no place is sent to the course's own page, a recorded course to its player, and a place still
/// waiting is told so. The website's dashboard sidebar and hero around the page are not drawn: on the phone the
/// Learning hub is that sidebar.
class CourseWorkspaceScreen extends StatefulWidget {
  const CourseWorkspaceScreen({
    super.key,
    required this.code,
    this.initialTab = WorkspaceTab.syllabus,
    this.fromMyCourses = false,
    required this.onBack,
    this.onChanged,
    this.repository,
    this.device,
    this.clock,
    this.pickFile,
    this.files,
  });

  /// The course's code, slug or id.
  final String code;
  final WorkspaceTab initialTab;

  /// Opened from My Courses: its My Courses button only closes this page. Opened from anywhere else (a notice, a
  /// chat, the timeline, My Calendar), the button closes it and opens My Courses, as the website's link does.
  final bool fromMyCourses;
  final VoidCallback onBack;

  /// Called when a module was ticked, so My Courses can read its places again.
  final VoidCallback? onChanged;

  /// Seams for tests; the API's (or the demo's) when null.
  final WorkspaceRepository? repository;
  final ClassCalendarDevice? device;
  final DateTime Function()? clock;
  final WorkPicker? pickFile;

  /// Where a handout or a handed-in file is read and saved; the phone's when null.
  final WorkspaceFiles? files;

  @override
  State<CourseWorkspaceScreen> createState() => _CourseWorkspaceScreenState();
}

class _CourseWorkspaceScreenState extends State<CourseWorkspaceScreen> {
  late final WorkspaceController _controller;
  bool _handedOff = false;

  DateTime Function() get _clock => widget.clock ?? DateTime.now;

  WorkspaceFiles get _files => widget.files ?? const WorkspaceFiles();

  @override
  void initState() {
    super.initState();
    final repository =
        widget.repository ??
        (AppConfig.demo ? DemoWorkspaceRepository() : ApiWorkspaceRepository(api: context.read<ApiClient>()));
    _controller = WorkspaceController(repository: repository, code: widget.code, initialTab: widget.initialTab)
      ..addListener(_onChange);
    _controller.load();
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_onChange)
      ..dispose();
    super.dispose();
  }

  /// A refusal that names another page, or a recorded course: this page gives way to it.
  void _onChange() {
    if (_handedOff) return;
    final refusal = _controller.refusal;
    if (refusal is WorkspaceNotEnrolled) return _handOff(refusal.coursePath);
    final w = _controller.workspace;
    if (w != null && w.recorded) {
      final lesson = w.resumeLessonId ?? firstLessonId(w.modules);
      if (lesson != null) _handOff(lessonPath(w.code, lesson));
    }
  }

  /// Leaves this page and opens [path] in its place (the website's `router.replace`).
  void _handOff(String path) {
    _handedOff = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final navigator = Navigator.of(context);
      final router = NotificationRouter.of(context);
      widget.onBack();
      unawaited(router.openHref(navigator.context, path));
    });
  }

  Future<void> _tick(WorkspaceModule module, bool done) async {
    final error = await _controller.markModule(module.id, done);
    if (!mounted) return;
    if (error != null) {
      showMessage(context, error);
    } else {
      widget.onChanged?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TitleBar(title: 'My Course', onBack: widget.onBack, onBell: () => openNotifications(context)),
            Expanded(
              child: ListenableBuilder(listenable: _controller, builder: (context, _) => _body()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _myCourses() => WorkspaceButton(label: 'My Courses', outline: true, onPressed: _toMyCourses);

  /// The website's link to `/learning/courses`: this page closes, and unless My Courses opened it, My Courses opens.
  void _toMyCourses() {
    if (widget.fromMyCourses) return widget.onBack();
    final navigator = Navigator.of(context);
    final router = NotificationRouter.of(context);
    widget.onBack();
    unawaited(router.openHref(navigator.context, myCoursesPath));
  }

  Widget _body() {
    final c = _controller;
    final w = c.workspace;
    final refusal = c.refusal;
    if (refusal is WorkspaceNotConfirmed) {
      return _scrolling(
        WorkspaceState(
          icon: LucideIcons.clock,
          title: 'Place Not Confirmed Yet',
          body: refusal.message,
          actions: [_myCourses()],
        ),
      );
    }
    if (refusal is WorkspaceNotEnrolled || (w == null && c.loading)) return const WorkspaceSpinner();
    if (w == null) {
      return _scrolling(
        WorkspaceState(
          icon: LucideIcons.circleAlert,
          title: 'Unable to Open Course',
          body: c.offline ? c.error! : 'We could not open this course.',
          actions: [
            WorkspaceButton(label: 'Try Again', onPressed: c.load),
            _myCourses(),
          ],
        ),
      );
    }
    if (w.recorded) {
      if (w.resumeLessonId != null || firstLessonId(w.modules) != null) return const WorkspaceSpinner();
      return _scrolling(
        WorkspaceState(
          icon: LucideIcons.circlePlay,
          title: 'No Lessons Yet',
          body: 'This course has no lessons yet. Please check back soon.',
          actions: [_myCourses()],
        ),
      );
    }
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: c.refresh,
      child: ListView(
        key: const ValueKey('workspace-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          _Header(workspace: w),
          WorkspaceTabs<WorkspaceTab>(
            tabs: [for (final t in WorkspaceTab.values) (t, t.label)],
            selected: c.tab,
            onSelect: c.setTab,
          ),
          switch (c.tab) {
            WorkspaceTab.syllabus => SyllabusTab(controller: c, workspace: w, onTick: _tick, files: _files),
            WorkspaceTab.assignments => AssignmentsTab(
              controller: c,
              clock: _clock,
              pickFile: widget.pickFile,
              files: _files,
            ),
            WorkspaceTab.schedule => ScheduleTab(
              controller: c,
              courseTitle: w.title,
              clock: _clock,
              device: widget.device ?? const SystemClassCalendarDevice(),
            ),
          },
        ],
      ),
    );
  }

  /// A state block that can still be pulled to read again.
  Widget _scrolling(Widget child) => RefreshIndicator(
    color: AppColors.primary,
    onRefresh: _controller.load,
    child: ListView(physics: const AlwaysScrollableScrollPhysics(), children: [child]),
  );
}

/// The course title, the progress bar with "3 of 8 done", and once every module is done the finished line.
class _Header extends StatelessWidget {
  const _Header({required this.workspace});

  final CourseWorkspace workspace;

  @override
  Widget build(BuildContext context) {
    final w = workspace;
    final percent = progressPercent(w.modulesDone, w.modulesTotal);
    return Padding(
      padding: const EdgeInsets.fromLTRB(workspaceGutter, 16, workspaceGutter, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(w.title, maxLines: 3, overflow: TextOverflow.ellipsis, style: WorkspaceText.pageTitle),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Semantics(
                  label: 'Course progress',
                  value: '$percent%',
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      key: const ValueKey('workspace-progress'),
                      value: percent / 100,
                      minHeight: 8,
                      color: AppColors.primary,
                      backgroundColor: const Color(0xFFE7EAEE),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              ConstrainedBox(
                constraints: const BoxConstraints(minWidth: 92),
                child: Text(
                  doneOfTotal(w.modulesDone, w.modulesTotal),
                  textAlign: TextAlign.right,
                  style: WorkspaceText.meta,
                ),
              ),
            ],
          ),
          if (isFinished(w.modulesDone, w.modulesTotal)) ...[
            const SizedBox(height: 14),
            WorkspaceCallout(
              key: const ValueKey('workspace-finished'),
              tone: CalloutTone.success,
              icon: LucideIcons.award,
              text: finishedLine(hasCertificate: w.certificate != null, cpdCredits: w.cpdCredits),
              action: w.certificate == null
                  ? null
                  : TextButton(
                      key: const ValueKey('view-certificate'),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.zero,
                        visualDensity: VisualDensity.compact,
                        foregroundColor: AppColors.emerald700,
                      ),
                      onPressed: () => openWorkspaceHref(context, certificatePath(w.code)),
                      child: const Text('View Certificate'),
                    ),
            ),
          ],
        ],
      ),
    );
  }
}
