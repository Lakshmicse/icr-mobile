import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../jobs/employer/hiring_repository.dart';
import 'hire_models.dart';
import 'hire_repository.dart';

/// What My Interviews shows.
enum PanelsView {
  /// Nothing to show yet.
  loading,

  /// The role does not open the page, or the API refused the list (403).
  noAccess,

  /// The list could not be read.
  error,

  /// No rounds and no company to sit on a panel for.
  noCompany,

  /// No rounds.
  empty,

  /// The rounds.
  list,
}

/// My Interviews' state: who is looking and every round they sit on the panel of, in the API's order (oldest first).
class PanelInterviewsController extends ChangeNotifier {
  PanelInterviewsController(this.repository, this.hiring, {DateTime Function()? clock}) : clock = clock ?? DateTime.now;

  final HireRepository repository;

  /// The employer source: the bell's count.
  final HiringRepository hiring;
  final DateTime Function() clock;

  HireViewer? _viewer;
  List<PanelInterview>? _interviews;
  String? _error;
  bool _forbidden = false;
  bool _loading = false;
  int _unread = 0;
  DateTime? _now;
  bool _disposed = false;

  HireViewer? get viewer => _viewer;
  List<PanelInterview> get interviews => _interviews ?? const [];
  String? get error => _error;
  int get unread => _unread;
  bool get loading => _loading;

  /// The moment the rows are judged at (to come, started), fixed per load so a row never changes under a tap.
  DateTime get now => _now ??= clock();

  PanelsView get view {
    final v = _viewer;
    if (_forbidden || (v != null && !interviewPageRoles.contains(v.role))) return PanelsView.noAccess;
    final rows = _interviews;
    if (rows == null) return _error != null ? PanelsView.error : PanelsView.loading;
    if (rows.isNotEmpty) return PanelsView.list;
    return v != null && v.lacksCompany ? PanelsView.noCompany : PanelsView.empty;
  }

  Future<void> start() => _load(quiet: false);

  /// Pull to refresh, Try Again, and the way back from switching company. Gives the API's sentence when the rows on
  /// screen could not be read again (they stay), else null; the same for [reload].
  Future<String?> refresh() => _load(quiet: false);

  /// After an interview's page: the rows read again, the list kept on screen meanwhile.
  Future<String?> reload() => _load(quiet: true);

  Future<String?> _load({required bool quiet}) async {
    if (_loading) return null;
    _loading = true;
    final heldViewer = _viewer;
    final heldRows = _interviews != null;
    if (!quiet) _error = null;
    _notify();
    final results = await Future.wait<String?>([
      _readViewer().then((_) => null),
      _readInterviews(),
      _readUnread().then((_) => null),
    ]);
    final failed = results[1];
    // Acting for another company since (a company switch): the rows still held were the other company's.
    final moved = heldViewer != null && _viewer != null && heldViewer.companyId != _viewer!.companyId;
    if (moved && failed != null) _interviews = null;
    _now = null;
    _loading = false;
    _notify();
    return heldRows && !moved ? failed : null;
  }

  Future<void> _readViewer() async {
    try {
      _viewer = await repository.viewer();
    } catch (_) {
      // The list still shows; only the no-company and no-access notices need the viewer.
    }
  }

  /// The API's sentence when the list could not be read (a refusal shows as no access instead), else null.
  Future<String?> _readInterviews() async {
    try {
      _interviews = await repository.myInterviews();
      _error = null;
      _forbidden = false;
      return null;
    } catch (e) {
      final err = ApiError.from(e);
      if (err.statusCode == 403) {
        _forbidden = true;
        return null;
      }
      _error = err.message;
      return _error;
    }
  }

  Future<void> _readUnread() async {
    try {
      _unread = await hiring.unreadNotifications();
    } catch (_) {
      // The bell keeps its count.
    }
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
