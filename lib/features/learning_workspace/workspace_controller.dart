import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../learning/notify_safely.dart';
import 'workspace_models.dart';
import 'workspace_repository.dart';

/// One list a tab reads: loading, the rows, or why they could not be read.
class TabLoad<T> {
  bool started = false;
  bool loading = false;
  T? data;
  String? error;
  int _generation = 0;
}

/// The learner's course page: the workspace (Syllabus), and the Assignments and Schedule read the first time their
/// tab opens. A module tick moves the count at once and is put back if the API refuses it.
class WorkspaceController extends ChangeNotifier with NotifySafely {
  WorkspaceController({required this.repository, required this.code, WorkspaceTab initialTab = WorkspaceTab.syllabus})
    : _tab = initialTab;

  final WorkspaceRepository repository;

  /// The course's code, slug or id, as the link named it.
  final String code;

  CourseWorkspace? _workspace;
  WorkspaceRefusal? _refusal;
  String? _error;
  bool _offline = false;
  bool _loading = true;
  int _generation = 0;
  WorkspaceTab _tab;
  bool _changed = false;
  final Set<String> _ticking = {};

  final assignments = TabLoad<List<MyAssignment>>();
  final schedule = TabLoad<CourseSchedule>();

  CourseWorkspace? get workspace => _workspace;
  WorkspaceRefusal? get refusal => _refusal;
  String? get error => _error;

  /// The first read failed for want of a connection (its [error] then says so), not by the API's answer.
  bool get offline => _offline;
  bool get loading => _loading;
  WorkspaceTab get tab => _tab;

  /// Something the member did here changed what My Courses shows (a module ticked).
  bool get changed => _changed;

  /// A module whose tick is on its way.
  bool ticking(String moduleId) => _ticking.contains(moduleId);

  /// Reads the workspace. [quiet] keeps what is on screen while it reads (after a tick, a pull to refresh).
  Future<void> load({bool quiet = false}) async {
    final generation = ++_generation;
    if (!quiet) {
      _loading = true;
      _error = null;
      notifyListeners();
    }
    try {
      final w = await repository.workspace(code);
      if (generation != _generation) return;
      _workspace = w;
      _refusal = null;
      _error = null;
    } on WorkspaceRefusal catch (r) {
      if (generation != _generation) return;
      _refusal = r;
    } catch (e) {
      if (generation != _generation) return;
      // A failed quiet read keeps the page; only a first read shows the error.
      if (_workspace == null) {
        final error = ApiError.from(e);
        _error = error.message;
        _offline = error.isOffline;
      }
    } finally {
      if (generation == _generation) {
        _loading = false;
        notifyListeners();
      }
    }
    if (_workspace != null) _openTab(_tab);
  }

  /// Everything again: the workspace and whichever tab lists were read.
  Future<void> refresh() async {
    await Future.wait([
      load(quiet: _workspace != null),
      if (assignments.started) loadAssignments(),
      if (schedule.started) loadSchedule(),
    ]);
  }

  void setTab(WorkspaceTab tab) {
    if (tab == _tab) return;
    _tab = tab;
    notifyListeners();
    _openTab(tab);
  }

  void _openTab(WorkspaceTab tab) {
    if (tab == WorkspaceTab.assignments && !assignments.started) loadAssignments();
    if (tab == WorkspaceTab.schedule && !schedule.started) loadSchedule();
  }

  /// Ticks a module off or takes the tick back. Answers the API's refusal (the tick is put back), else null.
  Future<String?> markModule(String moduleId, bool done) async {
    final w = _workspace;
    if (w == null || _ticking.contains(moduleId)) return null;
    final before = w;
    final now = DateTime.now();
    final modules = [
      for (final m in w.modules)
        if (m.id == moduleId) (done ? m.copyWith(completedAt: now) : m.copyWith(clearCompleted: true)) else m,
    ];
    _workspace = w.copyWith(modules: modules, modulesDone: modules.where((m) => m.done).length);
    _ticking.add(moduleId);
    notifyListeners();
    try {
      final tally = await repository.markModule(code, moduleId, done);
      _changed = true;
      final current = _workspace;
      if (current != null) {
        _workspace = current.copyWith(modulesTotal: tally.modulesTotal, modulesDone: tally.modulesDone);
      }
      _ticking.remove(moduleId);
      notifyListeners();
      // Read again for what the tick may have finished: the place, the callout, the certificate.
      await load(quiet: true);
      return null;
    } catch (e) {
      _workspace = before;
      _ticking.remove(moduleId);
      notifyListeners();
      return ApiError.from(e).message;
    }
  }

  Future<void> loadAssignments() => _loadTab(assignments, () => repository.assignments(code));

  Future<void> loadSchedule() => _loadTab(schedule, () => repository.schedule(code));

  Future<void> _loadTab<T>(TabLoad<T> load, Future<T> Function() read) async {
    final generation = ++load._generation;
    load
      ..started = true
      ..loading = true;
    if (load.data == null) load.error = null;
    notifyListeners();
    try {
      final data = await read();
      if (generation != load._generation) return;
      load
        ..data = data
        ..error = null;
    } catch (e) {
      if (generation != load._generation) return;
      load.error = ApiError.from(e).message;
    } finally {
      if (generation == load._generation) {
        load.loading = false;
        notifyListeners();
      }
    }
  }

  /// Uploads [file] when given, then hands the work in and reads the assignments again. Throws the API's refusal.
  Future<void> handIn(String assignmentId, {String? html, UploadedWork? file}) async {
    await repository.handIn(code, assignmentId, html: html, file: file);
    await loadAssignments();
  }
}
