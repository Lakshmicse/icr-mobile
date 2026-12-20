/// A job with many applicants, for the pipeline's counts, paging and rejections: the demo employer source (which pages
/// its rows as the API does, `skip: (page - 1) * limit` over the rows as they are now, and counts its summary from the
/// same rows) holding a generated pipeline, with everything a test asks written down by [SpyHiring].
library;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/jobs/employer/applicants_screen.dart';
import 'package:icr_mobile/features/jobs/employer/hiring_models.dart';

import 'hiring_fakes.dart';
import 'jobs_fakes.dart';

/// How many sit at each stage of the generated pipeline (120 in all).
const pagedStages = {'APPLIED': 70, 'SCREENING': 20, 'INTERVIEW': 15, 'OFFER': 5, 'HIRED': 3, 'REJECTED': 7};

/// The generated applicants nobody on the team has opened, by stage (37 in all).
const pagedUnviewed = {'APPLIED': 30, 'SCREENING': 7};

/// [stages] worth of applicants on `job-open`, ids `p-001`, `p-002`… in the order "Most Recent" lists them (each
/// applied an hour after the next), the first [unviewed] of each stage never opened.
List<Applicant> pagedApplicants({
  Map<String, int> stages = pagedStages,
  Map<String, int> unviewed = pagedUnviewed,
  String jobId = 'job-open',
}) {
  final rows = <Applicant>[];
  var n = 0;
  for (final MapEntry(key: stage, value: count) in stages.entries) {
    for (var i = 0; i < count; i++) {
      n++;
      final id = 'p-${n.toString().padLeft(3, '0')}';
      rows.add(
        Applicant(
          id: id,
          jobId: jobId,
          userId: 'u-$id',
          name: 'Candidate $n',
          stage: stage,
          appliedAt: hiringNow.subtract(Duration(hours: n)),
          viewedAt: i < (unviewed[stage] ?? 0) ? null : hiringNow.subtract(const Duration(hours: 1)),
          headline: 'Facilities professional',
          matchScore: 50 + n % 50,
        ),
      );
    }
  }
  return rows;
}

/// [SpyHiring] over a generated pipeline of many.
class PagedHiring extends SpyHiring {
  PagedHiring({Map<String, int> stages = pagedStages, Map<String, int> unviewed = pagedUnviewed})
    : super(
        applicants: pagedApplicants(stages: stages, unviewed: unviewed),
      );

  /// The applicants at [stage] now, in "Most Recent" order, read through the source itself (and left out of
  /// [applicantQueries], which stays the screen's).
  Future<List<String>> idsAt(String stage) async {
    final asked = applicantQueries.length;
    final ids = <String>[];
    for (var page = 1; ; page++) {
      final got = await applicants('job-open', stage: stage, page: page, limit: 100);
      ids.addAll(got.applicants.map((a) => a.id));
      if (!got.hasMore) break;
    }
    applicantQueries.removeRange(asked, applicantQueries.length);
    return ids;
  }
}

/// Opens the pipeline of [jobId] on a phone tall enough that every row asked for is built.
Future<RecordingLinks> openApplicants(
  WidgetTester tester,
  SpyHiring repo, {
  String jobId = 'job-open',
  String? title = 'Facilities Operations Lead',
  String? stage,
  Size size = const Size(390, 16000),
}) => openOnPhone(
  tester,
  (context, links) =>
      ApplicantsScreen(repository: repo, jobId: jobId, jobTitle: title, stage: stage, links: links, clock: hiringClock),
  size: size,
);

/// The ids of the pipeline rows on show, top to bottom.
List<String> shownIds(WidgetTester tester) {
  final rows = find.byWidgetPredicate((w) {
    final key = w.key;
    return key is ValueKey<String> && RegExp(r'^applicant-(p-\d+|app-[a-z]+)$').hasMatch(key.value);
  });
  final found = [
    for (final e in rows.evaluate()) ((e.widget.key! as ValueKey<String>).value.substring('applicant-'.length), e),
  ];
  found.sort((a, b) {
    final ya = tester.getTopLeft(find.byElementPredicate((x) => identical(x, a.$2))).dy;
    final yb = tester.getTopLeft(find.byElementPredicate((x) => identical(x, b.$2))).dy;
    return ya.compareTo(yb);
  });
  return [for (final f in found) f.$1];
}

/// Every stage tab's words, left to right. The tabs run sideways past the phone's edge and a tab is built only near
/// the part on show, so the row is walked from its start.
Future<List<String>> tabLabels(WidgetTester tester) async {
  final row = find.byWidgetPredicate((w) => w is Scrollable && w.axisDirection == AxisDirection.right).first;
  tester.state<ScrollableState>(row).position.jumpTo(0);
  await tester.pump();
  final labels = <String>[];
  for (final key in ['all', 'APPLIED', 'SCREENING', 'INTERVIEW', 'OFFER', 'HIRED', 'REJECTED']) {
    final tab = find.byKey(ValueKey('stage-$key'));
    await tester.dragUntilVisible(tab, row, const Offset(-60, 0));
    labels.add(tester.widget<Text>(find.descendant(of: tab, matching: find.byType(Text))).data!);
  }
  tester.state<ScrollableState>(row).position.jumpTo(0);
  await tester.pump();
  return labels;
}
