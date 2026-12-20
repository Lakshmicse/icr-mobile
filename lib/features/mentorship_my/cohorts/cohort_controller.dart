import 'package:flutter/foundation.dart';

import '../../../core/api/api_error.dart';
import '../loader.dart';
import '../mentoring_models.dart';
import 'cohort_models.dart';
import 'cohort_repository.dart';

/// What the organiser's page of one cohort holds: the cohort, both sides' applications and the library, each read on
/// its own as the website reads them, and the actions on them. An action answers the API's refusal as a sentence, or
/// null once it went through, and reads again what it changed.
class CohortManageController extends ChangeNotifier {
  CohortManageController(this.repository, this.slug);

  final CohortOrganiserRepository repository;
  final String slug;

  late final cohort = Loader<CohortDetail>(() => repository.cohort(slug), _changed);
  late final mentees = Loader<List<CohortEnrolment>>(
    () => repository.enrolments(_id, role: ProgrammeRole.mentee),
    _changed,
  );
  late final mentors = Loader<List<CohortEnrolment>>(
    () => repository.enrolments(_id, role: ProgrammeRole.mentor),
    _changed,
  );
  late final library = Loader<List<SharedResource>>(() => repository.resources(_id), _changed);

  /// A status change on its way.
  bool savingStatus = false;

  /// The applications being decided.
  final Set<String> deciding = {};

  bool _disposed = false;

  String get _id => cohort.data?.id ?? '';

  void _changed() {
    if (!_disposed) notifyListeners();
  }

  /// Reads the cohort, then (for someone who runs it) both sides and the library.
  Future<void> load() async {
    await cohort.load();
    if (cohort.data?.canOrganise != true) return;
    await Future.wait([mentees.load(), mentors.load(), library.load()]);
  }

  /// Publishes a draft or closes the intake: the whole cohort goes back with the new status.
  Future<String?> setStatus(CohortStatus next) async {
    final c = cohort.data;
    if (c == null || savingStatus) return null;
    savingStatus = true;
    _changed();
    try {
      await repository.update(c.id, c.body(status: next));
      await cohort.load();
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    } finally {
      savingStatus = false;
      _changed();
    }
  }

  Future<String?> accept(CohortEnrolment e) => _decide(e, accept: true);

  Future<String?> decline(CohortEnrolment e, String note) => _decide(e, accept: false, note: note);

  Future<String?> _decide(CohortEnrolment e, {required bool accept, String? note}) async {
    if (deciding.contains(e.id)) return null;
    deciding.add(e.id);
    _changed();
    try {
      await repository.decide(e.id, accept: accept, note: note);
      await Future.wait([_side(e.role).load(), cohort.load()]);
      return null;
    } catch (err) {
      return ApiError.from(err).message;
    } finally {
      deciding.remove(e.id);
      _changed();
    }
  }

  /// Pairs [mentee] with the mentor whose application is [mentorEnrolmentId].
  Future<String?> pair(CohortEnrolment mentee, String mentorEnrolmentId) async {
    try {
      await repository.pair(_id, mentorEnrolmentId: mentorEnrolmentId, menteeEnrolmentId: mentee.id);
    } catch (e) {
      return ApiError.from(e).message;
    }
    await Future.wait([mentees.load(), mentors.load(), cohort.load()]);
    return null;
  }

  /// The cohort's accepted mentors, read when a mentee is paired (the names beside the ranked suggestions).
  Future<List<CohortEnrolment>> acceptedMentors() =>
      repository.enrolments(_id, role: ProgrammeRole.mentor, status: CohortEnrolmentStatus.accepted.api);

  Future<List<MatchSuggestion>> suggestionsFor(CohortEnrolment mentee) => repository.suggest(_id, mentee.id);

  Future<String?> addResourceLink({required String title, required String url, String kind = 'OTHER', String? note}) =>
      _library(() => repository.addResourceLink(_id, title: title, url: url, kind: kind, note: note));

  Future<String?> addResourceFile({
    required PickedShare file,
    required String title,
    String kind = 'OTHER',
    String? note,
  }) => _library(
    () => repository.addResourceFile(
      _id,
      bytes: file.bytes,
      name: file.name,
      mimeType: file.mimeType,
      title: title,
      kind: kind,
      note: note,
    ),
  );

  Future<String?> removeResource(SharedResource r) => _library(() => repository.removeResource(r.id));

  Future<String?> _library(Future<void> Function() action) async {
    try {
      await action();
    } catch (e) {
      return ApiError.from(e).message;
    }
    await library.load();
    return null;
  }

  Loader<List<CohortEnrolment>> _side(ProgrammeRole role) => role == ProgrammeRole.mentor ? mentors : mentees;

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
