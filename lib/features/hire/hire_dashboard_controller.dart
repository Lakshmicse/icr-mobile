import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../jobs/employer/hiring_repository.dart';
import 'hire_models.dart';
import 'hire_repository.dart';
import 'hire_rules.dart';
import 'hire_words.dart';

/// Which dashboard the Hire workspace shows.
enum HireDashboardView {
  /// Who is looking is not known yet.
  loading,

  /// Who is looking could not be read.
  error,

  /// The hiring team's board: needs, figures, funnel, busiest jobs, quick actions, upcoming rounds.
  board,

  /// A hiring manager's: their panels and scorecards.
  interviewer,

  /// A role the Hire workspace is not for.
  noAccess,
}

/// The Hire dashboard's state. Reads who is looking first; then, for the board, the panels, the report, the two
/// application counts and the open jobs at once, each failing on its own to a dash; for a hiring manager, the
/// panels alone. Read again, a part that was showing and cannot be read keeps what it showed.
class HireDashboardController extends ChangeNotifier {
  HireDashboardController(this.repository, this.hiring, {DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  final HireRepository repository;

  /// The employer source: the bell's count.
  final HiringRepository hiring;
  final DateTime Function() clock;

  HireViewer? _viewer;
  String? _error;
  bool _viewerLoading = false;
  List<PanelInterview>? _interviews;
  bool _interviewsLoading = false;
  String? _interviewsError;
  RecruiterReport? _report;
  bool _reportLoading = false;
  int? _newApplications;
  bool _newApplicationsLoading = false;
  int? _inInterview;
  int? _openJobs;
  int _unread = 0;
  HirePeriod _period = HirePeriod.initial;
  DateTime? _now;
  bool _disposed = false;

  HireViewer? get viewer => _viewer;
  String? get error => _error;
  List<PanelInterview>? get interviews => _interviews;
  bool get interviewsLoading => _interviewsLoading;

  /// Why the panels could not be read, while none are held.
  String? get interviewsError => _interviews == null ? _interviewsError : null;
  RecruiterReport? get report => _report;
  bool get reportLoading => _reportLoading;
  int? get newApplications => _newApplications;
  int? get inInterview => _inInterview;
  int get unread => _unread;
  HirePeriod get period => _period;

  /// The moment the rounds are judged at, fixed per load.
  DateTime get now => _now ??= clock();

  /// Open jobs: none without a company (and nothing asked), else the count, null until it is in.
  int? get openJobs => _viewer?.companyId == null ? 0 : _openJobs;

  HireDashboardView get view {
    final v = _viewer;
    if (v == null) return _error != null ? HireDashboardView.error : HireDashboardView.loading;
    if (v.isHiringManager) return HireDashboardView.interviewer;
    if (hireBoardRoles.contains(v.role)) return HireDashboardView.board;
    return HireDashboardView.noAccess;
  }

  /// What is waiting on the member, most urgent first.
  List<HireNeed> get needs {
    final v = _viewer;
    return v == null ? const [] : hireNeeds(v, _newApplications, _interviews, now);
  }

  /// Needs You shows a spinner while the counts it is built from are on their way and nothing is listed yet.
  bool get needsLoading => _newApplicationsLoading || _interviewsLoading;

  /// The rounds to come, soonest first.
  List<PanelInterview> get upcoming => upcomingOf(_interviews ?? const [], now);

  /// The interviewer's four figures for the period; null until the panels are in.
  InterviewerStats? get stats {
    final rows = _interviews;
    return rows == null ? null : interviewerStats(rows, _period, now);
  }

  Future<void> start() => _load();

  /// Pull to refresh, Try Again, and the way back from every page opened from the dashboard (the website's dashboard
  /// reads every count again whenever it shows): everything read again, what is on screen kept meanwhile. Gives the
  /// API's sentence when a part that was showing could not be read again (it keeps what it showed), else null.
  Future<String?> refresh() => _load();

  /// The interviewer's Try Again under a list that could not be read: the panels alone.
  Future<void> reloadInterviews() async {
    _now = null;
    await _readInterviews();
    _notify();
  }

  void setPeriod(HirePeriod p) {
    _period = p;
    _notify();
  }

  Future<String?> _load() async {
    if (_viewerLoading) return null;
    _viewerLoading = true;
    _error = null;
    _now = null;
    _notify();
    final held = _viewer;
    final unread = _readUnread();
    String? failed;
    try {
      _viewer = await repository.viewer();
    } catch (e) {
      _error = ApiError.from(e).message;
      // The page stays as it was for the person it was showing.
      if (held != null) failed = _error;
    }
    _viewerLoading = false;
    final v = _viewer;
    // Another company or role since the last reading (a company switch): nothing shown so far is theirs.
    if (held != null && v != null && (held.companyId != v.companyId || held.role != v.role)) _forget();
    _notify();
    if (v == null) {
      await unread;
      return null;
    }
    final parts = await Future.wait<String?>([
      unread.then((_) => null),
      if (v.isHiringManager) _readInterviews(),
      if (!v.isHiringManager && hireBoardRoles.contains(v.role)) ..._board(v),
    ]);
    return failed ?? parts.nonNulls.firstOrNull;
  }

  void _forget() {
    _interviews = null;
    _interviewsError = null;
    _report = null;
    _newApplications = null;
    _inInterview = null;
    _openJobs = null;
  }

  List<Future<String?>> _board(HireViewer v) => [
    _readInterviews(),
    if (v.hasCompany) ...[
      _readReport(),
      _readNewApplications(),
      _count(() => repository.applicationsAt('INTERVIEW'), _inInterview, (n) => _inInterview = n),
      _count(() => repository.openJobs(v.companyId!), _openJobs, (n) => _openJobs = n),
    ],
  ];

  /// Each reading below gives the API's sentence when it failed while something was showing (which stays), else null.
  Future<String?> _readInterviews() async {
    final held = _interviews != null;
    _interviewsLoading = true;
    _notify();
    String? failed;
    try {
      _interviews = await repository.myInterviews();
      _interviewsError = null;
    } catch (e) {
      // The board's parts built from the panels say nothing rather than something wrong.
      _interviewsError = ApiError.from(e).message;
      if (held) failed = _interviewsError;
    }
    _interviewsLoading = false;
    _notify();
    return failed;
  }

  Future<String?> _readReport() async {
    _reportLoading = true;
    _notify();
    String? failed;
    try {
      _report = await repository.recruiterReport(days: hireWindowDays);
    } catch (e) {
      if (_report != null) failed = ApiError.from(e).message;
    }
    _reportLoading = false;
    _notify();
    return failed;
  }

  Future<String?> _readNewApplications() async {
    _newApplicationsLoading = true;
    _notify();
    final failed = await _count(
      () => repository.applicationsAt('APPLIED'),
      _newApplications,
      (n) => _newApplications = n,
    );
    _newApplicationsLoading = false;
    _notify();
    return failed;
  }

  /// A count: the new value, else what was [held] (and the API's sentence), else a dash.
  Future<String?> _count(Future<int> Function() read, int? held, void Function(int? n) set) async {
    String? failed;
    try {
      set(await read());
    } catch (e) {
      if (held != null) {
        failed = ApiError.from(e).message;
      } else {
        set(null);
      }
    }
    _notify();
    return failed;
  }

  Future<void> _readUnread() async {
    try {
      _unread = await hiring.unreadNotifications();
    } catch (_) {
      // The bell keeps its count.
    }
    _notify();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
