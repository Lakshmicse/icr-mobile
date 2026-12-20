/// The courses the course sheet suggests beside one (the website's `rankRelatedCourses`,
/// `components/learning/course/relatedCourses.ts`) and the lowest price a place on one costs (`fromPrice`,
/// `AddedToCartDrawer.tsx`).
library;

import 'dart:math' as math;

import 'enrol/course_offer.dart';
import 'learning_models.dart';

/// Up to [limit] other taught courses from [all], best first: two points for each competency domain shared with
/// [course] and one for the same awarding body (two of ICR's own courses count as the same). Equal scores keep the
/// catalogue's order, as the website's stable sort does (Dart's `List.sort` is not stable, so the index decides).
/// Certification programmes are left out, as the website ranks only its development courses.
List<Course> rankRelatedCourses(List<Course> all, Course course, int limit) {
  final scored = <(Course, int, int)>[];
  for (final (i, c) in all.indexed) {
    if (c.kind != CourseKind.development || c.id == course.id) continue;
    final shared = c.domains.where(course.domains.contains).length;
    final sameBody = c.provider?.id == course.provider?.id ? 1 : 0;
    scored.add((c, shared * 2 + sameBody, i));
  }
  scored.sort((a, b) {
    final byScore = b.$2.compareTo(a.$2);
    return byScore != 0 ? byScore : a.$3.compareTo(b.$3);
  });
  return [for (final s in scored.take(limit)) s.$1];
}

/// The lowest price a place on [course] costs, by the rule checkout prices by: nothing unless the course is paid;
/// then each run's price (or the course's where a run has none) after the run's own offer; with no runs, the
/// course's price.
int fromPrice(Course course, {DateTime? now}) {
  if (!course.paidAccess) return 0;
  int afterOffer(CourseRun run) {
    final list = run.priceAmount ?? course.priceAmount ?? 0;
    return list - offerPaisa(list, runOffer(run, now: now)?.percent ?? 0);
  }

  return course.runs.isEmpty ? (course.priceAmount ?? 0) : course.runs.map(afterOffer).reduce(math.min);
}
