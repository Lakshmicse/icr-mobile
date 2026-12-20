import 'dart:ui' show Color;

import 'package:flutter/foundation.dart';

import '../../../core/api/api_error.dart';
import '../../notifications/viewer_time_zone.dart';
import '../../timeline/look/li_look.dart';
import '../data/group_models.dart';
import '../groups_controller.dart';

/// One of the four figures the API counts for a group (GROUPS.md §2.15, WEB §16.7), with its words and its line.
enum GroupFigure {
  newMembers('New members', 'People who joined in this period and are still members.', LiLook.chartNewMembers),
  activeMembers(
    'Active members',
    "Members who posted, commented, reacted or opened one of the group's posts. Each member counts once.",
    LiLook.chartActiveMembers,
    dashed: true,
  ),
  posts('Posts', 'Posts that reached the group. A reviewed post counts on the day it was approved.', LiLook.chartPosts),
  postViews(
    'Post views',
    "Times the group's posts were seen on the timeline or opened, counting each member once per post.",
    LiLook.chartPostViews,
  );

  const GroupFigure(this.label, this.help, this.colour, {this.dashed = false});

  /// The tile's and the legend's word.
  final String label;

  /// The sentence behind its info button.
  final String help;

  /// Its line on the chart: the website's colour; Active members dashed (5 on, 5 off).
  final Color colour;
  final bool dashed;

  /// Its value in [figures].
  int of(GroupFigures figures) => switch (this) {
    newMembers => figures.newMembers,
    activeMembers => figures.activeMembers,
    posts => figures.posts,
    postViews => figures.postViews,
  };
}

/// What Member demographics counts the members by: their job title (LinkedIn's first), or one of the people filters.
enum GroupDemographic {
  title('Job title'),
  location('Locations'),
  company('Current company'),
  industry('Industry'),
  school('School');

  const GroupDemographic(this.label);

  /// The choice's words ("Show members by: Job title").
  final String label;

  /// This choice's values in [facets], the commonest first.
  List<GroupFacetValue> of(GroupFacets facets) => switch (this) {
    title => facets.title,
    location => facets.location,
    company => facets.company,
    industry => facets.industry,
    school => facets.school,
  };
}

/// A group's Growth or Engagement page (GROUPS.md §2.15, §4.7): the activity over the last 15, 30 or 90 days
/// (`GET /groups/:slug/analytics?days=&tz=`, read again on each range, in the phone's zone when one is known:
/// decision 56), and, for Growth, the members' facets for Member demographics (`GET …/members/facets?status=ACTIVE`,
/// once).
class GroupAnalyticsController extends ChangeNotifier {
  GroupAnalyticsController(this.groups, this.slug, {required this.growth, String? Function()? timeZone})
    : _timeZone = timeZone ?? viewerTimeZone;

  final GroupsController groups;
  final String slug;

  /// Growth (new and active members, demographics) or Engagement (posts and post views).
  final bool growth;

  /// The zone the days are counted in (`viewerTimeZone()`); null leaves `tz` out (the API counts in Asia/Kolkata).
  final String? Function() _timeZone;

  /// The three periods, in days; the first is the default.
  static const ranges = [15, 30, 90];

  /// How many values Member demographics lists.
  static const demographicsShown = 10;

  int _days = ranges.first;
  GroupAnalytics? _analytics;
  bool _loading = false;
  String? _error;
  int _generation = 0;
  GroupFacets? _facets;
  bool _facetsLoading = false;
  GroupDemographic? _facet;
  bool _disposed = false;

  /// The period shown.
  int get days => _days;

  /// The period's activity once read (null while it is read: the figures show "–").
  GroupAnalytics? get analytics => _analytics;
  bool get loading => _loading;

  /// The API's sentence when the period could not be read.
  String? get error => _error;

  /// This page's two figures.
  List<GroupFigure> get figures => growth
      ? const [GroupFigure.newMembers, GroupFigure.activeMembers]
      : const [GroupFigure.posts, GroupFigure.postViews];

  /// Nothing happened: every day's value of this page's figures is 0 ("No data available").
  bool get noData {
    final read = _analytics;
    if (read == null) return false;
    return read.series.every((d) => figures.every((f) => f.of(d.figures) == 0));
  }

  /// The members' facets, once read (Growth only); null while they are read.
  GroupFacets? get facets => _facets;
  bool get facetsLoading => _facetsLoading;

  /// What Member demographics may count by: Job title only when the API sent titles.
  List<GroupDemographic> get facetChoices => [
    for (final d in GroupDemographic.values)
      if (d != GroupDemographic.title || (_facets?.title.isNotEmpty ?? false)) d,
  ];

  /// The choice shown: the one picked when it is offered, else the first offered.
  GroupDemographic get facet {
    final picked = _facet;
    final choices = facetChoices;
    return picked != null && choices.contains(picked) ? picked : choices.first;
  }

  /// The top values of [facet], the commonest first (at most [demographicsShown]).
  List<GroupFacetValue> get demographics {
    final read = _facets;
    if (read == null) return const [];
    return facet.of(read).take(demographicsShown).toList();
  }

  /// The members the shares are counted against (the group's member count, at least 1).
  int get memberCount {
    final count = groups.viewOf(slug).group?.memberCount ?? 0;
    return count < 1 ? 1 : count;
  }

  /// Reads the activity over [days]; an answer to an older range is dropped.
  Future<void> load(int days) async {
    final generation = ++_generation;
    _days = days;
    _analytics = null;
    _loading = true;
    _error = null;
    _notify();
    try {
      final read = await groups.repository.analytics(slug, days: days, timeZone: _timeZone());
      if (generation != _generation) return;
      _analytics = read;
    } catch (e) {
      if (generation != _generation) return;
      _error = ApiError.from(e).message;
    } finally {
      if (generation == _generation) {
        _loading = false;
        _notify();
      }
    }
  }

  /// Reads the members' facets once (Growth's Member demographics); a failure shows none.
  Future<void> loadFacets() async {
    if (_facets != null || _facetsLoading) return;
    _facetsLoading = true;
    _notify();
    try {
      _facets = await groups.repository.facets(slug);
    } catch (_) {
      _facets = GroupFacets.empty;
    } finally {
      _facetsLoading = false;
      _notify();
    }
  }

  /// Counts the members by [choice].
  void setFacet(GroupDemographic choice) {
    if (_facet == choice) return;
    _facet = choice;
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
