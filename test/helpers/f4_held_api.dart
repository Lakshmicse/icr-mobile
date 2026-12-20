/// A fake API that holds some answers back, for a test that looks at My Mentoring frame by frame while a read is still
/// on its way (F4, 11 Dec 2026): the four reads that say whether a mentor bought anything, or any read a test picks.
/// Shared by `test/my_mentoring_page_test.dart` and `test/f3_g1_calendar_sides_test.dart`.
library;

import 'dart:async';

import 'package:dio/dio.dart' show RequestOptions, ResponseBody;

import 'mentoring_cast.dart';

/// The four reads that say whether a mentor bought anything (`MyMentoringHubController._readBought`): a purchase as the
/// buyer, a plan term, a cohort place and a group seat.
bool isBoughtRead(RequestOptions o) => switch ('${o.method} ${o.path}') {
  'GET /mentor-services/purchases/mine' => o.queryParameters['side'] == 'BUYER',
  'GET /mentor-plans/subscriptions/mine' ||
  'GET /mentorship/programmes/mine' ||
  'GET /mentorship/group-sessions/mine/upcoming' => true,
  _ => false,
};

/// A [FakeApi] whose answers to the requests [held] picks wait until [release].
class HeldApi extends FakeApi {
  HeldApi(super.routes, this.held);

  final bool Function(RequestOptions options) held;
  final _gate = Completer<void>();

  /// Lets every held answer, and any later one, through.
  void release() {
    if (!_gate.isCompleted) _gate.complete();
  }

  @override
  Future<ResponseBody> fetch(
    RequestOptions options,
    Stream<List<int>>? requestStream,
    Future<void>? cancelFuture,
  ) async {
    if (!_gate.isCompleted && held(options)) await _gate.future;
    return super.fetch(options, requestStream, cancelFuture);
  }
}
