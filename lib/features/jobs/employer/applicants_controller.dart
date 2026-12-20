import 'dart:async';

import '../../../core/api/api_error.dart';
import 'hiring_models.dart';
import 'pipeline/pipeline_models.dart';
import 'post_job_controller.dart';

/// Where an application may be moved from each stage (`ALLOWED_APPLICATION_TRANSITIONS`). A rejection is final
/// (the owner's call of 11 Nov 2026): nothing leads out of Rejected.
const stageMoves = <String, List<String>>{
  'APPLIED': ['SCREENING', 'INTERVIEW', 'REJECTED'],
  'SCREENING': ['INTERVIEW', 'REJECTED'],
  'INTERVIEW': ['OFFER', 'REJECTED'],
  'OFFER': ['HIRED', 'REJECTED'],
  'HIRED': [],
  'REJECTED': [],
  'WITHDRAWN': [],
};

/// The stages at which an interview round can be booked (the website's `SCHEDULABLE_STAGES`): everything live
/// short of Hired, Offer included, since a round can still be held while an offer is out.
const schedulableStages = {'APPLIED', 'SCREENING', 'INTERVIEW', 'OFFER'};

/// The stages at which an offer can be made (the website's `OFFERABLE_STAGES`). Sending one moves the application to
/// Offer from any of them, which no move by hand does from Applied or Screening.
const offerableStages = {'APPLIED', 'SCREENING', 'INTERVIEW', 'OFFER'};

/// The stage as the hiring team words it (the website's pipeline: `PipelineSummaryStrip.stageNames`, and the Hire
/// dashboard's funnel, `HireDashboard.stages`); an unknown stage shows its key. The app's one map of stage names: the
/// pipeline, an applicant's page, the interview brief and the Hire dashboard all read it, and so does the job page's
/// Applied chip (`appliedLabel`), as the website's job page names the stage (`JobDetailPane.stageWords`). My Jobs and
/// My Applications word a member's own application in a job seeker's words, `seekerStatus` (`job_format.dart`).
String stageWord(String stage) => switch (stage) {
  'APPLIED' => 'Applied',
  'SCREENING' => 'Screening',
  'INTERVIEW' => 'Interview',
  'OFFER' => 'Offer',
  'HIRED' => 'Hired',
  'REJECTED' => 'Rejected',
  'WITHDRAWN' => 'Withdrawn',
  _ => stage,
};

/// The verb on the button that moves an application to [stage].
String moveVerb(String stage) => switch (stage) {
  'SCREENING' => 'Move to Screening',
  'INTERVIEW' => 'Move to Interview',
  'OFFER' => 'Move to Offer',
  'HIRED' => 'Mark as Hired',
  'REJECTED' => 'Reject',
  _ => 'Move to ${stageWord(stage)}',
};

/// The stages the pipeline shows, in order.
const pipelineStages = ['APPLIED', 'SCREENING', 'INTERVIEW', 'OFFER', 'HIRED', 'REJECTED'];

/// How the applicants are ordered (`GET /jobs/:id/applications?sort=`).
enum ApplicantSort {
  recent('recent', 'Most Recent'),
  match('match', 'Best Match'),
  qualifications('qualifications', 'Most Qualified');

  const ApplicantSort(this.api, this.label);
  final String api;
  final String label;
}

/// What a call came back with: its value, or what it threw.
typedef _Settled<T> = ({T? value, Object? error});

Future<_Settled<T>> _settle<T>(Future<T> Function() run) async {
  try {
    return (value: await run(), error: null);
  } catch (e) {
    return (value: null, error: e);
  }
}

/// A job's pipeline: one page at a time of its applicants (one stage, or every stage but Withdrawn), with sort and
/// filters, the counts around them from the summary, and the moves a recruiter makes from the list (move, reject,
/// rate). A move is shown at once and put back with the API's sentence if refused; the summary is then read again,
/// and its numbers replace the guess.
class ApplicantsController extends HiringController {
  ApplicantsController(super.repository, {required this.jobId, this.jobTitle, super.clock, String? stage})
    : _stage = stage;

  final String jobId;

  /// The job's title for the header: given by the opener, else read once (`GET /jobs/:id`).
  String? jobTitle;

  List<Applicant> _applicants = const [];
  PipelineSummary? _summary;
  String? _stage;
  ApplicantSort _sort = ApplicantSort.recent;
  int? _minRating;
  bool _qualifiedOnly = false;
  bool _loading = false;
  bool _loaded = false;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 1;
  String? _error;
  final Set<String> _busy = {};

  /// Which load owns the screen: a reply to an older one (another stage, sort or filter) is dropped.
  int _generation = 0;
  int _summaryRead = 0;

  /// Moves on each change to the rows on show (a page added, a row moved, rated, put back or refreshed), so a
  /// re-read of the pages that started before it knows its answer is out of date.
  int _rowsVersion = 0;

  List<Applicant> get applicants => _applicants;

  /// The counts around the list; null until read, or when it could not be.
  PipelineSummary? get summary => _summary;

  /// Whether the tabs and the header have numbers to show.
  bool get hasCounts => _summary != null;
  Map<String, int> get counts => _summary?.stageCounts ?? const {};

  /// The stage on show; null is every stage.
  String? get stage => _stage;
  ApplicantSort get sort => _sort;
  int? get minRating => _minRating;
  bool get qualifiedOnly => _qualifiedOnly;

  /// A rating or "Qualified" narrows the list (the website's "filters").
  bool get filtered => _minRating != null || _qualifiedOnly;
  bool get loading => _loading;
  bool get loaded => _loaded;
  String? get error => _error;

  /// Whether a next page holds more, and whether it is being read.
  bool get hasMore => _hasMore;
  bool get loadingMore => _loadingMore;

  bool busy(String id) => _busy.contains(id);

  /// Everyone on the pipeline under the filters, from the summary (0 until it answers).
  int get total => _summary?.total ?? 0;
  int count(String? stage) => stage == null ? total : (_summary?.count(stage) ?? 0);

  /// Applicants nobody on the team has opened, at any stage (the summary's `unviewed`).
  int get unviewed => _summary?.unviewed ?? 0;

  Future<void> start() async {
    await Future.wait([_load(), loadUnread(), _readTitle()]);
  }

  /// Pull to refresh: page 1 again, with fresh counts.
  Future<void> refresh() async {
    await Future.wait([_load(keepRows: true), loadUnread(), _readTitle()]);
  }

  Future<ApplicantsPage> _read(int page) => repository.applicants(
    jobId,
    stage: _stage,
    sort: _sort.api,
    minRating: _minRating,
    qualifiedOnly: _qualifiedOnly,
    page: page,
    limit: pipelinePageSize,
  );

  Future<PipelineSummary> _readSummary() =>
      repository.pipelineSummary(jobId, stage: _stage, minRating: _minRating, qualifiedOnly: _qualifiedOnly);

  static List<Applicant> _live(Iterable<Applicant> rows) => [
    for (final a in rows)
      if (a.stage != 'WITHDRAWN') a,
  ];

  /// Page 1 and the summary together. [keepRows] keeps what is on show if the list cannot be read (a refresh);
  /// a new stage, sort or filter clears it, so the error says why the list is empty.
  Future<void> _load({bool keepRows = false}) async {
    final generation = ++_generation;
    _loading = true;
    _error = null;
    notifyListeners();
    final pageCall = _settle(() => _read(1));
    final summaryCall = _settle(_readSummary);
    final page = await pageCall;
    final summary = await summaryCall;
    if (generation != _generation || disposed) return;
    final rows = page.value;
    if (rows == null) {
      _error = ApiError.from(page.error!).message;
      if (!keepRows) {
        _applicants = const [];
        _hasMore = false;
      }
    } else {
      _applicants = _live(rows.applicants);
      _page = 1;
      _hasMore = rows.hasMore;
      _loaded = true;
      _rowsVersion++;
    }
    // Counts that could not be read are not guessed: the tabs show their names alone.
    _summary = summary.value;
    _summaryRead++;
    _loading = false;
    notifyListeners();
  }

  /// The title, when the opener did not know it (a notice, a link).
  Future<void> _readTitle() async {
    if ((jobTitle ?? '').trim().isNotEmpty) return;
    try {
      final job = await repository.pipelineJob(jobId);
      if (job.title.isEmpty) return;
      jobTitle = job.title;
      notifyListeners();
    } catch (_) {
      // The header shows the counts alone.
    }
  }

  /// The next page, after the rows on show ("View More").
  Future<void> loadMore() async {
    if (_loadingMore || !_hasMore || _loading) return;
    final generation = _generation;
    _loadingMore = true;
    notifyListeners();
    try {
      final next = await _read(_page + 1);
      if (generation != _generation) return;
      _append(next.applicants);
      _hasMore = next.hasMore;
      _page++;
      _rowsVersion++;
    } catch (_) {
      // A failed "View More" keeps what is on show; the button tries again.
    } finally {
      _loadingMore = false;
      notifyListeners();
    }
  }

  void _append(Iterable<Applicant> rows) {
    final shown = {for (final a in _applicants) a.id};
    _applicants = [
      ..._applicants,
      for (final a in _live(rows))
        if (shown.add(a.id)) a,
    ];
  }

  /// A row left the stage on show, so every later row moved up one on the server: the last page read now ends with
  /// the row that was first on the next. Reading it again and adding the rows not shown yet means "View More" skips
  /// nobody.
  Future<void> _refill() async {
    if (!_hasMore) return;
    final generation = _generation;
    try {
      final again = await _read(_page);
      if (generation != _generation) return;
      _append(again.applicants);
      _hasMore = again.hasMore;
      _rowsVersion++;
      notifyListeners();
    } catch (_) {
      // "View More" still reads the next page; at worst one row waits for a refresh.
    }
  }

  /// Reads the counts again without a spinner; the guess stays if they cannot be read.
  Future<void> _rereadSummary() async {
    final generation = _generation;
    final read = ++_summaryRead;
    try {
      final fresh = await _readSummary();
      if (generation != _generation || read != _summaryRead) return;
      _summary = fresh;
      notifyListeners();
    } catch (_) {
      // Keep the guessed numbers.
    }
  }

  /// Reads the pages on show again in place (after an application was open, or a round booked from a row), so a
  /// row's interview or offer line follows without losing the place in a long list. An answer that a change made
  /// meanwhile has overtaken (View More, a move, a rating) is not laid over it: the pages are read again, up to
  /// [_reloadTries] times, and otherwise what is on show stays.
  Future<void> reload() async {
    unawaited(loadUnread());
    for (var tries = 0; tries < _reloadTries; tries++) {
      final generation = _generation;
      final version = _rowsVersion;
      final pages = _page;
      final ({List<Applicant> rows, int read, bool more}) got;
      try {
        got = await _readPages(pages);
      } catch (_) {
        break; // What is on show stays.
      }
      if (generation != _generation || disposed) return;
      if (version != _rowsVersion || pages != _page) continue;
      // A row whose move is still on its way keeps what the member did to it.
      final mine = {
        for (final a in _applicants)
          if (_busy.contains(a.id)) a.id: a,
      };
      final seen = <String>{};
      _applicants = [
        for (final a in _live(got.rows))
          if (seen.add(a.id)) mine[a.id] ?? a,
      ];
      _page = got.read;
      _hasMore = got.more;
      _rowsVersion++;
      notifyListeners();
      break;
    }
    await _rereadSummary();
  }

  static const _reloadTries = 3;

  /// Pages 1 to [pages] as they are now, one after another, stopping at the last there is.
  Future<({List<Applicant> rows, int read, bool more})> _readPages(int pages) async {
    final rows = <Applicant>[];
    var read = 0;
    var more = false;
    for (var p = 1; p <= pages; p++) {
      final got = await _read(p);
      rows.addAll(got.applicants);
      read = p;
      more = got.hasMore;
      if (!more) break;
    }
    return (rows: rows, read: read, more: more);
  }

  Future<void> selectStage(String? stage) {
    if (stage == _stage) return Future.value();
    _stage = stage;
    return _load();
  }

  Future<void> setSort(ApplicantSort sort) {
    if (sort == _sort) return Future.value();
    _sort = sort;
    return _load();
  }

  Future<void> setMinRating(int? rating) {
    if (rating == _minRating) return Future.value();
    _minRating = rating;
    return _load();
  }

  Future<void> setQualifiedOnly(bool on) {
    if (on == _qualifiedOnly) return Future.value();
    _qualifiedOnly = on;
    return _load();
  }

  /// The rating and "Qualified" off; the stage stays (the website's "Clear filters").
  Future<void> clearFilters() {
    if (!filtered) return Future.value();
    _minRating = null;
    _qualifiedOnly = false;
    return _load();
  }

  void _swap(String id, Applicant Function(Applicant) change) {
    _applicants = [for (final a in _applicants) a.id == id ? change(a) : a];
  }

  void _count(String from, String to) {
    _summary = _summary?.moved(from, to);
  }

  /// Takes [id] off a stage tab it no longer belongs on; true when it left.
  bool _leave(String id, String stage) {
    if (_stage == null || _stage == stage) return false;
    final before = _applicants.length;
    _applicants = _applicants.where((x) => x.id != id).toList();
    return _applicants.length != before;
  }

  /// Applies [change] to [a]'s row at once, sends [send], and on success lets the row leave a stage tab, the next
  /// row slide up and the counts be read again; on refusal puts the row back and hands over the API's sentence.
  Future<String?> _change(
    Applicant a,
    String to,
    Future<void> Function() send,
    Applicant Function(Applicant) change,
  ) async {
    if (_busy.contains(a.id)) return null;
    final before = _applicants.where((x) => x.id == a.id).firstOrNull ?? a;
    final from = before.stage;
    _busy.add(a.id);
    _swap(a.id, change);
    _count(from, to);
    _rowsVersion++;
    notifyListeners();
    try {
      await send();
    } catch (e) {
      _swap(a.id, (_) => before);
      _count(to, from);
      _busy.remove(a.id);
      _rowsVersion++;
      notifyListeners();
      return ApiError.from(e).message;
    }
    _busy.remove(a.id);
    final left = _leave(a.id, to);
    _rowsVersion++;
    notifyListeners();
    if (left) unawaited(_refill());
    unawaited(_rereadSummary());
    return null;
  }

  /// Moves an application to [to]; the row follows at once (and leaves the list if another stage is on
  /// show), put back with the API's sentence if refused.
  Future<String?> move(Applicant a, String to, {String? note}) =>
      _change(a, to, () => repository.moveStage(a.id, to, note: note), (x) => x.copyWith(stage: to));

  /// Rejects an application with the team's reason and, when written, the message the candidate gets. Final: the
  /// API allows no move out of Rejected.
  Future<String?> reject(Applicant a, RejectDecision decision) => _change(
    a,
    'REJECTED',
    () => repository.moveStage(a.id, 'REJECTED', rejectionReason: decision.reason.api, message: decision.message),
    (x) => x.copyWith(stage: 'REJECTED', rejectionReason: decision.reason.api),
  );

  /// Gives the application 1-5 stars; null when saved, else the API's sentence.
  Future<String?> rate(Applicant a, int rating) async {
    final before = a.rating;
    _swap(a.id, (x) => x.copyWith(rating: rating));
    _rowsVersion++;
    notifyListeners();
    try {
      await repository.addNote(a.id, rating: rating);
      return null;
    } catch (e) {
      _swap(a.id, (x) => x.copyWith(rating: before ?? 0));
      _rowsVersion++;
      notifyListeners();
      return ApiError.from(e).message;
    }
  }

  /// The detail screen changed an application (or opened it, which marks it viewed): keep the pipeline's row in
  /// step, then read the counts again.
  void changed(Applicant updated) {
    final old = _applicants.where((a) => a.id == updated.id).firstOrNull;
    if (old != null && old.stage != updated.stage) _count(old.stage, updated.stage);
    _swap(updated.id, (_) => updated);
    final left = old != null && _leave(updated.id, updated.stage);
    _rowsVersion++;
    notifyListeners();
    if (left) unawaited(_refill());
    unawaited(_rereadSummary());
  }
}

/// One applicant's page: the whole application and what the hiring team does to it.
class ApplicantDetailController extends HiringController {
  ApplicantDetailController(super.repository, {required Applicant seed, this.onChanged, super.clock}) : _seed = seed;

  final Applicant _seed;

  /// Tells the pipeline a change so its row follows.
  final void Function(Applicant applicant)? onChanged;

  ApplicantDetail? _detail;
  List<TeamMember> _team = const [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  ApplicantDetail? get detail => _detail;
  Applicant get applicant => _detail?.applicant ?? _seed;
  List<TeamMember> get team => _team;
  bool get loading => _loading;
  bool get busy => _busy;
  String? get error => _error;

  Future<void> start() async {
    _loading = true;
    _error = null;
    notifyListeners();
    try {
      _detail = await repository.applicant(_seed.id);
      // Opening an application is how the team's "viewed" receipt is written.
      onChanged?.call(_detail!.applicant);
    } catch (e) {
      _error = ApiError.from(e).message;
    } finally {
      _loading = false;
      notifyListeners();
    }
    await loadUnread();
  }

  Future<void> _reload() async {
    final fresh = await repository.applicant(_seed.id);
    _detail = fresh;
    onChanged?.call(fresh.applicant);
  }

  Future<String?> _run(Future<void> Function() work) async {
    _busy = true;
    notifyListeners();
    try {
      await work();
      await _reload();
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<String?> move(String to, {String? note}) => _run(() => repository.moveStage(_seed.id, to, note: note));

  /// Rejects the application with the team's reason and, when written, the message the candidate gets.
  Future<String?> reject(RejectDecision decision) => _run(
    () => repository.moveStage(_seed.id, 'REJECTED', rejectionReason: decision.reason.api, message: decision.message),
  );

  Future<String?> addNote({String? note, int? rating}) {
    if ((note ?? '').trim().isEmpty && rating == null) return Future.value('Add a note or a rating.');
    return _run(() => repository.addNote(_seed.id, note: note, rating: rating));
  }

  Future<String?> schedule(InterviewDraft draft) {
    final problem = draft.problem(clock());
    if (problem != null) return Future.value(problem);
    return _run(() async {
      await repository.scheduleInterview(_seed.id, draft);
    });
  }

  /// A new time or place for a round.
  Future<String?> reschedule(TeamInterview interview, InterviewDraft draft) {
    final problem = draft.problem(clock());
    if (problem != null) return Future.value(problem);
    return _run(() async {
      await repository.updateInterview(interview.id, draft: draft);
    });
  }

  /// CANCELLED, COMPLETED or NO_SHOW.
  Future<String?> setInterviewStatus(TeamInterview interview, String status) => _run(() async {
    await repository.updateInterview(interview.id, status: status);
  });

  Future<String?> makeOffer(OfferDraft draft, {bool send = true}) {
    final problem = draft.problem(clock());
    if (problem != null) return Future.value(problem);
    return _run(() async {
      await repository.makeOffer(_seed.id, draft, send: send);
    });
  }

  /// Changes a drafted or sent offer.
  Future<String?> editOffer(TeamOffer offer, OfferDraft draft) {
    final problem = draft.problem(clock());
    if (problem != null) return Future.value(problem);
    return _run(() async {
      await repository.updateOffer(offer.id, draft);
    });
  }

  /// Sends a drafted offer; the application moves to Offer.
  Future<String?> sendOffer(TeamOffer offer) => _run(() async {
    await repository.sendOffer(offer.id);
  });

  Future<({String? conversationId, String? error})> message() async {
    try {
      return (conversationId: await repository.messageApplicant(_seed.id), error: null);
    } catch (e) {
      return (conversationId: null, error: ApiError.from(e).message);
    }
  }

  /// The people who can be on a panel, read the first time they are asked for.
  Future<void> loadTeam() async {
    if (_team.isNotEmpty) return;
    try {
      _team = await repository.teamMembers();
      notifyListeners();
    } catch (_) {
      // The sheet offers "me" alone.
    }
  }
}
