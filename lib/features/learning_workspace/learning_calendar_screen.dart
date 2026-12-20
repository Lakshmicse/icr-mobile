import 'dart:async';

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/config.dart';
import '../../core/theme/app_colors.dart';
import '../../core/widgets/title_bar.dart';
import '../notifications/notification_scope.dart';
import '../notifications/notifications_screen.dart' show openNotifications;
import '../shell/app_shell.dart';
import 'api_workspace_repository.dart';
import 'calendar_controller.dart';
import 'class_agenda_row.dart';
import 'class_calendar_links.dart';
import 'class_month_grid.dart';
import 'course_workspace_screen.dart';
import 'demo_workspace_repository.dart';
import 'workspace_format.dart';
import 'workspace_kit.dart';
import 'workspace_models.dart';
import 'workspace_repository.dart';
import 'workspace_rules.dart';

/// My Calendar (the website's `/learning/calendar`, `LearningCalendar.tsx`): every class of every course the member
/// is enrolled on, the month as a grid with a dot per class, and under it the month's classes still to come (or, in
/// a month gone by, all of them) by day, In Person or Virtual, each with Join and Add to Calendar.
class LearningCalendarScreen extends StatefulWidget {
  const LearningCalendarScreen({super.key, required this.onBack, this.repository, this.device, this.clock});

  final VoidCallback onBack;

  /// Seams for tests; the API's (or the demo's) when null.
  final WorkspaceRepository? repository;
  final ClassCalendarDevice? device;
  final DateTime Function()? clock;

  @override
  State<LearningCalendarScreen> createState() => _LearningCalendarScreenState();
}

class _LearningCalendarScreenState extends State<LearningCalendarScreen> {
  late final WorkspaceRepository _repository;
  late final CalendarController _controller;
  Timer? _tick;

  DateTime Function() get _clock => widget.clock ?? DateTime.now;
  ClassCalendarDevice get _device => widget.device ?? const SystemClassCalendarDevice();

  @override
  void initState() {
    super.initState();
    _repository =
        widget.repository ??
        (AppConfig.demo ? DemoWorkspaceRepository() : ApiWorkspaceRepository(api: context.read<ApiClient>()));
    _controller = CalendarController(repository: _repository, clock: widget.clock)..load();
    // A class leaves "upcoming" and Join comes and goes as time passes; a minute's tick is enough.
    _tick = Timer.periodic(const Duration(minutes: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _openCourse(ClassEvent e) async {
    final scope = NotificationScope.of(context);
    await AppShell.push<void>(
      context,
      (c) => scope.wrap(
        CourseWorkspaceScreen(
          code: e.courseCode,
          initialTab: WorkspaceTab.schedule,
          onBack: () => Navigator.of(c).pop(),
          repository: _repository,
          device: widget.device,
          clock: widget.clock,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            TitleBar(title: 'My Calendar', onBack: widget.onBack, onBell: () => openNotifications(context)),
            Expanded(
              child: ListenableBuilder(listenable: _controller, builder: (context, _) => _body()),
            ),
          ],
        ),
      ),
    );
  }

  Widget _body() {
    final c = _controller;
    final now = _clock();
    final month = c.cursor;
    final where = c.where;
    final visible = c.events.where((e) => meetsAs(e.mode, where)).toList();
    final counts = whereCounts(c.events, month);
    final ofMonth = monthEvents(visible, month);
    final listed = upcomingOrAll(ofMonth, now);
    final groups = groupByDay(listed.events);
    int classesOn(DateTime day) => visible.where((e) => sameDay(e.startsAt, day)).length;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: c.refresh,
      child: ListView(
        key: const ValueKey('calendar-list'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 32),
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(workspaceGutter, 14, workspaceGutter, 6),
            child: Text(
              'Every class of every course you are enrolled on. Join from here when a class is about to start.',
              style: WorkspaceText.meta,
            ),
          ),
          _MonthBar(controller: c),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8),
            child: ClassMonthGrid(
              month: month,
              today: c.today,
              selected: c.selected,
              classesOn: classesOn,
              onSelect: c.select,
            ),
          ),
          const SizedBox(height: 12),
          WorkspaceTabs<ClassWhere>(
            tabs: [
              (ClassWhere.inPerson, 'In Person (${counts.inPerson})'),
              (ClassWhere.virtual, 'Virtual (${counts.virtual})'),
            ],
            selected: where,
            onSelect: c.pick,
          ),
          if (c.error != null && !c.loaded)
            WorkspaceState(
              icon: LucideIcons.circleAlert,
              title: 'Unable to Load Classes',
              body: c.error!,
              actions: [WorkspaceButton(label: 'Try Again', outline: true, onPressed: c.refresh)],
            )
          else if (groups.isEmpty)
            WorkspaceState(
              icon: LucideIcons.calendarX,
              title: where == ClassWhere.inPerson
                  ? 'No In-Person Classes in ${monthName(month)}'
                  : 'No Virtual Classes in ${monthName(month)}',
              body: c.loading
                  ? 'Loading your classes…'
                  : 'Classes appear here once you are enrolled on a cohort and your institute has set its timetable.',
            )
          else ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(workspaceGutter, 16, workspaceGutter, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    listed.upcoming ? 'Upcoming in ${monthName(month)}' : 'Classes in ${monthName(month)}',
                    style: WorkspaceText.heading,
                  ),
                  const SizedBox(height: 2),
                  Text(classCount(listed.events.length), style: WorkspaceText.meta),
                ],
              ),
            ),
            for (final g in groups) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(workspaceGutter, 14, workspaceGutter, 2),
                child: Text(
                  sameDay(g.day, c.today) ? '${shortDay(g.day)} · Today' : shortDay(g.day),
                  style: WorkspaceText.meta.copyWith(
                    fontWeight: FontWeight.w800,
                    color: sameDay(g.day, c.today) ? AppColors.primary : AppColors.onSurfaceVariant,
                  ),
                ),
              ),
              for (final (i, e) in g.events.indexed) ...[
                if (i > 0) const WorkspaceHairline(indent: 56),
                ClassAgendaRow(event: e, clock: _clock, device: _device, onOpen: () => _openCourse(e)),
              ],
              const WorkspaceHairline(),
            ],
          ],
        ],
      ),
    );
  }
}

/// ‹ December 2026 › and Today, with a small spinner while the month is read.
class _MonthBar extends StatelessWidget {
  const _MonthBar({required this.controller});

  final CalendarController controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 4, workspaceGutter, 8),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Previous Month',
            onPressed: () => c.move(-1),
            icon: const Icon(LucideIcons.chevronLeft, size: 20, color: AppColors.onSurfaceVariant),
          ),
          Expanded(
            child: Text(
              monthYear(c.cursor),
              textAlign: TextAlign.center,
              style: WorkspaceText.heading.copyWith(fontSize: 18),
            ),
          ),
          IconButton(
            tooltip: 'Next Month',
            onPressed: () => c.move(1),
            icon: const Icon(LucideIcons.chevronRight, size: 20, color: AppColors.onSurfaceVariant),
          ),
          const SizedBox(width: 4),
          OutlinedButton(
            key: const ValueKey('calendar-today'),
            onPressed: c.goToday,
            style: OutlinedButton.styleFrom(
              shape: const StadiumBorder(),
              side: const BorderSide(color: AppColors.outlineVariant),
              foregroundColor: AppColors.primary,
              minimumSize: const Size(0, 32),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              visualDensity: VisualDensity.compact,
            ),
            child: const Text('Today'),
          ),
          SizedBox(
            width: 24,
            child: c.loading
                ? const Padding(
                    padding: EdgeInsets.only(left: 8),
                    child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }
}
