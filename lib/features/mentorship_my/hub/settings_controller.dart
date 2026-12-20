import 'package:flutter/foundation.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../become_mentor/become_mentor_models.dart';
import '../../become_mentor/become_mentor_repository.dart';
import '../../catalog/catalog_models.dart' show CatalogCategory;
import '../../mentor_desk/mentor_desk_controller.dart';
import '../../mentor_desk/mentor_desk_models.dart';
import '../../mentor_desk/mentor_desk_repository.dart';
import '../loader.dart';
import 'settings_models.dart';

/// What the Settings tab reads and writes, on the calls the app already makes: the Mentor Dashboard's
/// ([MentorDeskRepository]: the dashboard, `PUT /mentorship/mentors/me`, the weekly hours, the directory switch) and
/// My Mentor Profile's ([BecomeMentorRepository]: the readiness and the code of conduct). Two reads are its own: the
/// profile, read once for every field the form holds, and the service taxonomy the expertise areas are picked from.
class MentorSettingsRepository {
  MentorSettingsRepository({required this.api})
    : desk = MentorDeskRepository(api: api),
      become = BecomeMentorRepository(api: api);

  final ApiClient api;
  final MentorDeskRepository desk;
  final BecomeMentorRepository become;

  /// `GET /mentorship/mentors/me/dashboard`: the journey strip, the listing and the profile's strength.
  Future<DeskDashboard> dashboard() => desk.dashboard();

  /// `GET /mentorship/mentors/me`; null when the member has no mentor profile (the API answers an empty body).
  Future<SettingsProfile?> profile() async {
    try {
      final res = await api.dio.get<dynamic>('/mentorship/mentors/me');
      final data = res.data;
      if (data is! Map<String, dynamic> || data.isEmpty) return null;
      return SettingsProfile.fromJson(data);
    } catch (e) {
      throw ApiError.from(e);
    }
  }

  Future<MentorReadiness> readiness() => become.readiness();

  Future<CodeOfConduct> conduct() => become.codeOfConduct();

  Future<void> acceptConduct(String version) => become.acceptConduct(version);

  /// Sends only what changed; the API keeps every field a body leaves out.
  Future<void> save(Map<String, dynamic> changes) => desk.saveSettings(changes);

  /// Replaces the weekly hours (an empty list clears them).
  Future<void> saveHours(List<WeeklyBlock> blocks) => desk.saveHours(blocks);

  Future<void> setVisibility(bool discoverable) => desk.setVisibility(discoverable);

  /// The service taxonomy's two levels (`GET /categories/tree?kind=SERVICE&depth=2`), the website's
  /// `CategorySelectDb` options: each sub-category under its top category.
  Future<List<CatalogCategory>> expertiseTree() async {
    try {
      final res = await api.dio.get<dynamic>('/categories/tree', queryParameters: {'kind': 'SERVICE', 'depth': 2});
      final data = res.data;
      final rows = data is List ? data : (data is Map && data['data'] is List ? data['data'] as List : const []);
      return [
        for (final r in rows)
          if (r is Map) ?CatalogCategory.fromJson(r.cast<String, dynamic>()),
      ];
    } catch (e) {
      throw ApiError.from(e);
    }
  }
}

/// The Settings tab's reads and writes. A write answers the API's refusal as a sentence, or null when it went
/// through, and reads again what it changed.
///
/// Given the page's [desk], the tab shares its dashboard: the page has read it already (the header shows it), so the
/// tab does not read it again when it opens, and a save's read of it changes the page's header at the same time.
class MentorSettingsController extends ChangeNotifier {
  MentorSettingsController(this.repository, {MentorDeskController? desk}) : _desk = desk {
    dashboard = desk?.dashboard ?? Loader(repository.dashboard, _notify);
    desk?.addListener(_notify);
    profile = Loader(repository.profile, _notify);
    readiness = Loader(repository.readiness, _notify);
    conduct = Loader(repository.conduct, _notify);
    tree = Loader(repository.expertiseTree, _notify);
  }

  final MentorSettingsRepository repository;
  final MentorDeskController? _desk;

  late final Loader<DeskDashboard> dashboard;
  late final Loader<SettingsProfile?> profile;
  late final Loader<MentorReadiness> readiness;
  late final Loader<CodeOfConduct> conduct;
  late final Loader<List<CatalogCategory>> tree;

  bool _disposed = false;

  /// The first read: everything the tab shows, as [refresh] reads it, but a dashboard the page has read already.
  Future<void> start() => _read(dashboard: _desk == null ? dashboard.load : dashboard.ensure);

  /// Everything the tab shows, the code of conduct too (a new version makes Listing and Conduct ask for it again); the
  /// taxonomy only when there are areas to name, and once. Pull to refresh, and the way back from My Mentor Profile.
  Future<void> refresh() => _read(dashboard: dashboard.load);

  Future<void> _read({required Future<void> Function() dashboard}) async {
    await Future.wait([profile.load(), dashboard(), readiness.load(), conduct.load()]);
    if ((profile.data?.expertiseKeys ?? const []).isNotEmpty) await tree.ensure();
  }

  /// The profile has loaded (or failed) once: the tab can draw.
  bool get settled => profile.loaded || profile.error != null;

  Future<String?> _act(Future<void> Function() action) async {
    try {
      await action();
      return null;
    } catch (e) {
      return ApiError.from(e).message;
    }
  }

  /// `PUT /mentorship/mentors/me` with what changed, then the profile, the dashboard (its strength) and the readiness
  /// (the journey strip's Profile beat) again, as the website's save does.
  Future<String?> save(Map<String, dynamic> changes) => _act(() async {
    await repository.save(changes);
    await Future.wait([profile.load(), dashboard.load(), readiness.load()]);
  });

  /// `PUT /mentorship/mentors/me/availability`, then the profile and the dashboard again.
  Future<String?> saveHours(List<WeeklyBlock> blocks) => _act(() async {
    await repository.saveHours(blocks);
    await Future.wait([profile.load(), dashboard.load()]);
  });

  /// Taking new mentees, on its own and at once. The switch moves straight away and goes back on a refusal.
  Future<String?> setVisibility(bool on) async {
    final before = profile.data;
    if (before != null) {
      profile.data = before.withDiscoverable(on);
      _notify();
    }
    try {
      await repository.setVisibility(on);
      await Future.wait([profile.load(), dashboard.load()]);
      return null;
    } catch (e) {
      profile.data = before;
      _notify();
      return ApiError.from(e).message;
    }
  }

  /// Records the agreement to the current code of conduct, then reads the readiness, the profile and the dashboard
  /// again, as the website does: accepting renews the listing, and lists again a profile its renewal had paused, so
  /// My Listing, Taking New Mentees and the journey strip change with Listing and Conduct.
  Future<String?> acceptConduct() => _act(() async {
    await conduct.ensure();
    final version = conduct.data?.version;
    if (version == null || version.isEmpty) {
      throw ApiError('The code of conduct has not loaded yet. Try again in a moment.');
    }
    await repository.acceptConduct(version);
    await Future.wait([readiness.load(), profile.load(), dashboard.load()]);
  });

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    // The page's desk is the page's: only stop listening to it.
    _desk?.removeListener(_notify);
    super.dispose();
  }
}
