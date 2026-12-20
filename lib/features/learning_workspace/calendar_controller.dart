import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../learning/notify_safely.dart';
import 'workspace_models.dart';
import 'workspace_repository.dart';
import 'workspace_rules.dart';

/// My Calendar (`LearningCalendar.tsx`): the month on screen, the day picked, the In Person / Virtual tab, and the
/// classes of each six-week span read once (paging back to a month already seen asks nothing).
class CalendarController extends ChangeNotifier with NotifySafely {
  CalendarController({required this.repository, DateTime Function()? clock}) : clock = clock ?? DateTime.now {
    final now = this.clock();
    today = DateTime(now.year, now.month, now.day);
    _cursor = DateTime(now.year, now.month);
    _selected = today;
  }

  final WorkspaceRepository repository;
  final DateTime Function() clock;

  /// The day the page opened on.
  late final DateTime today;

  late DateTime _cursor;
  late DateTime _selected;
  ClassWhere? _picked;

  final Map<String, List<ClassEvent>> _spans = {};
  final Map<String, String> _errors = {};
  final Set<String> _reading = {};

  /// The first day of the month on screen.
  DateTime get cursor => _cursor;
  DateTime get selected => _selected;

  /// The tab the member picked; null while the page chooses (`autoWhere`).
  ClassWhere? get picked => _picked;

  static String _key(DateTime month) => '${month.year}-${month.month}';

  String get _current => _key(_cursor);

  /// The classes of the six weeks the grid shows; empty until they are read.
  List<ClassEvent> get events => _spans[_current] ?? const [];

  /// Whether the span on screen has been read.
  bool get loaded => _spans.containsKey(_current);
  bool get loading => _reading.contains(_current);
  String? get error => _errors[_current];

  /// The tab on screen: the member's pick, else the half holding the next class.
  ClassWhere get where => _picked ?? autoWhere(events, _cursor, clock());

  /// Reads the span on screen unless it was read. [force] reads it again (a pull to refresh, Try Again).
  Future<void> load({bool force = false}) async {
    final month = _cursor;
    final key = _key(month);
    if (!force && (_spans.containsKey(key) || _reading.contains(key))) return;
    _reading.add(key);
    _errors.remove(key);
    notifyListeners();
    final span = gridSpan(month.year, month.month);
    try {
      _spans[key] = await repository.classes(span.from, span.to);
    } catch (e) {
      _errors[key] = ApiError.from(e).message;
    } finally {
      _reading.remove(key);
      notifyListeners();
    }
  }

  Future<void> refresh() => load(force: true);

  /// Another month (`move`): today is selected when it is this month, else the 1st.
  void move(int delta) {
    _cursor = DateTime(_cursor.year, _cursor.month + delta);
    final thisMonth = _cursor.year == today.year && _cursor.month == today.month;
    _selected = thisMonth ? today : _cursor;
    notifyListeners();
    load();
  }

  /// Back to today's month, today selected.
  void goToday() {
    _cursor = DateTime(today.year, today.month);
    _selected = today;
    notifyListeners();
    load();
  }

  /// Picks a day; one of a month either side moves the page to its month (`select`).
  void select(DateTime day) {
    _selected = DateTime(day.year, day.month, day.day);
    if (day.year != _cursor.year || day.month != _cursor.month) {
      _cursor = DateTime(day.year, day.month);
      notifyListeners();
      load();
      return;
    }
    notifyListeners();
  }

  void pick(ClassWhere where) {
    _picked = where;
    notifyListeners();
  }
}
