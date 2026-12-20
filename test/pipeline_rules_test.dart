import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/jobs/employer/applicant_detail_screen.dart' show activityWords;
import 'package:icr_mobile/features/jobs/employer/applicant_next_step.dart';
import 'package:icr_mobile/features/jobs/employer/applicants_controller.dart';
import 'package:icr_mobile/features/jobs/employer/hiring_models.dart';
import 'package:icr_mobile/features/jobs/employer/pipeline/pipeline_models.dart';
import 'package:icr_mobile/features/jobs/employer/pipeline/stage_empty.dart';

/// The pipeline's rules, held to the website's: `ALLOWED_APPLICATION_TRANSITIONS`, `OFFERABLE_STAGES` and
/// `SCHEDULABLE_STAGES` (`packages/shared/src/enums.ts`), `ApplicationRejectionReason` and its labels, the summary's
/// shape (`PipelineSummaryDto`, `packages/shared/src/pipeline.ts`) and the hiring team's words (`hiring.json`).
void main() {
  group('where an application may go', () {
    test('a rejection is final; every other row is the website\'s table', () {
      expect(stageMoves['REJECTED'], isEmpty);
      expect(stageMoves, {
        'APPLIED': ['SCREENING', 'INTERVIEW', 'REJECTED'],
        'SCREENING': ['INTERVIEW', 'REJECTED'],
        'INTERVIEW': ['OFFER', 'REJECTED'],
        'OFFER': ['HIRED', 'REJECTED'],
        'HIRED': <String>[],
        'REJECTED': <String>[],
        'WITHDRAWN': <String>[],
      });
    });

    test('the table is not the card\'s filled button: at Interview it is Schedule Interview (owner, 14 Dec 2026)', () {
      // `stageMoves` still lists Offer first from Interview, as the website does, and Build 46 filled "Move to Offer"
      // from it. The owner's call: after Move to Interview the next step is booking a round, so the Next Step card
      // fills what `applicantNextStepOf` says (test/applicant_next_step_test.dart) and keeps Move to Offer outlined.
      expect(stageMoves['INTERVIEW']!.first, 'OFFER');
      expect(applicantNextStepOf('INTERVIEW', const [], const []), ApplicantNextStep.schedule);
      expect(applicantNextStepOf('APPLIED', const [], const []), ApplicantNextStep.move(stageMoves['APPLIED']!.first));
      expect(
        applicantNextStepOf('SCREENING', const [], const []),
        ApplicantNextStep.move(stageMoves['SCREENING']!.first),
      );
    });

    test('an offer and an interview may each start from Applied, Screening, Interview or Offer', () {
      expect(offerableStages, {'APPLIED', 'SCREENING', 'INTERVIEW', 'OFFER'});
      expect(schedulableStages, {'APPLIED', 'SCREENING', 'INTERVIEW', 'OFFER'});
    });

    test('the stages are the website\'s words', () {
      expect(
        [for (final s in pipelineStages) stageWord(s)],
        ['Applied', 'Screening', 'Interview', 'Offer', 'Hired', 'Rejected'],
      );
      expect(stageWord('SCREENING'), 'Screening');
      expect(stageWord('REJECTED'), 'Rejected');
      expect(moveVerb('SCREENING'), 'Move to Screening');
      expect(moveVerb('INTERVIEW'), 'Move to Interview');
      expect(moveVerb('OFFER'), 'Move to Offer');
      expect(moveVerb('HIRED'), 'Mark as Hired');
      expect(moveVerb('REJECTED'), 'Reject');
    });
  });

  group('rejection reasons', () {
    test('six, in the website\'s order, with its words and Title Case for the chips', () {
      expect(
        [for (final r in RejectionReason.values) r.api],
        ['MUST_HAVES', 'EXPERIENCE', 'SALARY', 'LOCATION', 'POSITION_FILLED', 'OTHER'],
      );
      expect(
        [for (final r in RejectionReason.values) r.label],
        [
          "Doesn't meet must-haves",
          'Not enough experience',
          'Salary expectation too high',
          "Location doesn't suit",
          'Position filled',
          'Other',
        ],
      );
      expect(
        [for (final r in RejectionReason.values) r.chip],
        [
          "Doesn't Meet Must-Haves",
          'Not Enough Experience',
          'Salary Expectation Too High',
          "Location Doesn't Suit",
          'Position Filled',
          'Other',
        ],
      );
    });

    test('read from the API: a known value, or nothing', () {
      expect(RejectionReason.fromApi('POSITION_FILLED'), RejectionReason.positionFilled);
      expect(RejectionReason.fromApi(null), isNull);
      expect(RejectionReason.fromApi('BUDGET'), isNull);
    });

    test('an application carries its reason, kept by copyWith', () {
      final a = Applicant.fromJson({
        'id': 'A1',
        'jobId': 'J1',
        'applicantId': 'U1',
        'stage': 'REJECTED',
        'createdAt': '2026-10-20T10:00:00.000Z',
        'rejectionReason': 'SALARY',
        'applicant': {'firstName': 'Rhea', 'lastName': 'Shah'},
      });
      expect(a.rejectionReason, 'SALARY');
      expect(a.copyWith(rating: 3).rejectionReason, 'SALARY');
      expect(a.copyWith(rejectionReason: 'OTHER').rejectionReason, 'OTHER');
    });

    test(
      'the message offered to the candidate is the website\'s, naming the job; {first name} is left for the API',
      () {
        expect(
          rejectionMessageFor('Facilities Operations Lead'),
          'Hi {first name},\n\nThank you for applying for Facilities Operations Lead. We’ve decided to move forward '
          'with other candidates for this role.\n\nWe wish you the best, and we hope you’ll apply for our future '
          'openings.',
        );
        expect(rejectionMessageFor(null), contains('Thank you for applying for this job.'));
        expect(rejectionMessageFor('  '), contains('Thank you for applying for this job.'));
      },
    );
  });

  group('the summary', () {
    final full = {
      'stageCounts': {'APPLIED': 70, 'SCREENING': 20, 'INTERVIEW': 15, 'OFFER': 5, 'HIRED': 3, 'REJECTED': 7},
      'reachedCounts': {'APPLIED': 125, 'SCREENING': 50, 'INTERVIEW': 30, 'OFFER': 8, 'HIRED': 3},
      'views': {'all': 70, 'unreviewed': 30, 'top': 12, 'must': 9, 'new': 22},
      'rejectionReasons': {'POSITION_FILLED': 4, 'SALARY': 2},
      'rejectedWithoutReason': 1,
      'averageMatch': 71.6,
      'qualified': 41,
      'screened': 88,
      'unviewed': 37,
      'skills': [
        {'skill': 'HVAC', 'count': 40},
        {'skill': 'Audits', 'count': 12},
      ],
    };

    test('every field is read', () {
      final s = PipelineSummary.fromJson(full);
      expect(s.stageCounts['APPLIED'], 70);
      expect(s.reachedCounts['APPLIED'], 125);
      expect(s.views, {'all': 70, 'unreviewed': 30, 'top': 12, 'must': 9, 'new': 22});
      expect(s.rejectionReasons, {'POSITION_FILLED': 4, 'SALARY': 2});
      expect(s.rejectedWithoutReason, 1);
      expect(s.averageMatch, 72);
      expect(s.qualified, 41);
      expect(s.screened, 88);
      expect(s.unviewed, 37);
      expect([for (final k in s.skills) '${k.skill} ${k.count}'], ['HVAC 40', 'Audits 12']);
    });

    test('the total leaves no stage out, and a stage nobody is at counts 0', () {
      final s = PipelineSummary.fromJson(full);
      expect(s.total, 120);
      expect(s.count('HIRED'), 3);
      expect(s.count('WITHDRAWN'), 0);
      expect(PipelineSummary.fromJson(const {}).total, 0);
      expect(PipelineSummary.fromJson(const {'averageMatch': null}).averageMatch, isNull);
    });

    test('a move is guessed from one stage to the other until the next summary', () {
      final s = PipelineSummary.fromJson(full).moved('APPLIED', 'SCREENING');
      expect(s.count('APPLIED'), 69);
      expect(s.count('SCREENING'), 21);
      expect(s.total, 120);
      expect(s.unviewed, 37);
      expect(PipelineSummary.fromJson(full).moved('HIRED', 'OFFER').moved('HIRED', 'OFFER').count('HIRED'), 1);
    });

    test('the job a pipeline names', () {
      final job = PipelineJob.fromJson({'id': 'j1', 'title': ' Energy Manager ', 'status': 'OPEN'});
      expect(job.title, 'Energy Manager');
      expect(job.status, 'OPEN');
      expect(pipelinePageSize, 50);
    });
  });

  group('the words', () {
    test('an archive by a missed must-have reads as the website\'s trail', () {
      expect(
        activityWords(ActivityEvent(type: 'AUTO_ARCHIVED', at: DateTime(2026, 10, 26))),
        'Archived automatically: a must-have answer was missed',
      );
      expect(
        activityWords(
          ActivityEvent(type: 'STAGE_CHANGE', at: DateTime(2026, 10, 26), fromStage: 'APPLIED', toStage: 'REJECTED'),
        ),
        'Moved from applied to rejected',
      );
    });

    test('an empty list says what the website says', () {
      expect(pipelineNobody.title, 'No Applicants Yet');
      expect(
        pipelineNobody.body,
        'Candidates who apply will appear here, organised by stage. Share the public job link or source candidates to '
        'get started.',
      );
      expect(pipelineNoMatch.title, 'No Candidates Match These Filters');
      expect(pipelineNoMatch.body, 'Loosen or clear the filters to see the rest of your pipeline.');
      expect(pipelineNoMatch.action, 'Clear Filters');
      expect(
        {for (final s in pipelineStages) s: stageEmpty(s).title},
        {
          'APPLIED': 'No Applicants Yet',
          'SCREENING': 'No Candidates in Screening',
          'INTERVIEW': 'No Interviews Yet',
          'OFFER': 'No Offers Yet',
          'HIRED': 'No Hires Yet',
          'REJECTED': 'No Rejected Candidates',
        },
      );
      expect(stageEmpty('REJECTED').body, contains('A rejection is final'));
      expect(stageEmpty('SCREENING').body, 'No candidates are in screening. Move one from Applied.');
      for (final s in pipelineStages) {
        expect(stageEmpty(s).action, isNull, reason: s);
      }
    });
  });
}
