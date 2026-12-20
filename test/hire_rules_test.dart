import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/hire/hire_models.dart';
import 'package:icr_mobile/features/hire/hire_rules.dart';
import 'package:icr_mobile/features/hire/hire_words.dart';
import 'package:icr_mobile/features/jobs/employer/applicants_controller.dart' show stageWord;

import 'hire_fakes.dart';

/// The Hire screens' rules (JOBS-3, JOBS-12), copied from the website's `manage/interviews/page.tsx`,
/// `interviewPlace.ts`, `HireDashboard.tsx`, `HiringManagerDashboard.tsx` and `RangeSelector.tsx`.
void main() {
  final now = hireNow; // 26 Oct 2026, 09:00
  final hour = const Duration(hours: 1);

  group('PanelInterview.fromJson reads a /interviews/mine row', () {
    test('the round, its place, the candidate and the job', () {
      final iv = PanelInterview.fromJson(mineRowJson());
      expect(iv.id, 'iv-1');
      expect(iv.round, 2);
      expect(iv.title, 'Operations panel');
      expect(iv.scheduledAt, DateTime.utc(2026, 10, 26, 10).toLocal());
      expect(iv.scheduledAt.isUtc, isFalse);
      expect(iv.mode, 'IN_PERSON');
      expect(iv.meetingLink, isNull);
      expect(iv.feedbackGiven, isFalse);
      expect(iv.application!.candidateName, 'Asha Menon');
      expect(iv.application!.headline, 'Facilities head');
      expect(iv.application!.experienceYears, 9);
      expect(iv.application!.jobId, 'j1');
      expect(iv.application!.jobTitle, 'Facilities Operations Lead');
    });

    test('the caller\'s own feedback receipt marks the scorecard in', () {
      expect(
        PanelInterview.fromJson(
          mineRowJson(
            feedback: [
              {'id': 'f1'},
            ],
          ),
        ).feedbackGiven,
        isTrue,
      );
      expect(PanelInterview.fromJson(mineRowJson()).feedbackGiven, isFalse);
    });

    test('the résumé sent with the application wins over the profile résumé', () {
      expect(PanelInterview.fromJson(mineRowJson()).application!.resumeUrl, '/uploads/private/sent.pdf');
      expect(
        PanelInterview.fromJson(mineRowJson(resumeFileUrl: null)).application!.resumeUrl,
        '/uploads/private/profile.docx',
      );
      expect(
        PanelInterview.fromJson(mineRowJson(resumeFileUrl: null, profileResume: null)).application!.resumeUrl,
        isNull,
      );
    });
  });

  group('a panel row', () {
    test('the address is an in-person round\'s location, trimmed, its lines kept', () {
      final iv = PanelInterview.fromJson(mineRowJson());
      expect(interviewAddress(iv), 'Tower B, 4th floor\nBaner, Pune');
      expect(interviewAddress(panel('v', at: now, location: 'Somewhere')), isNull);
    });

    test('the map: the pasted link, else a search for the address, else none; never for a video round', () {
      expect(
        interviewMapUrl(panel('a', at: now, mode: 'IN_PERSON', location: 'Tower B', mapLink: ' https://maps.app/x ')),
        'https://maps.app/x',
      );
      expect(
        interviewMapUrl(panel('b', at: now, mode: 'IN_PERSON', location: 'Tower B, 4th floor & co')),
        'https://www.google.com/maps/search/?api=1&query=Tower%20B%2C%204th%20floor%20%26%20co',
      );
      expect(interviewMapUrl(panel('c', at: now, mode: 'IN_PERSON')), isNull);
      expect(interviewMapUrl(panel('d', at: now, mode: 'VIDEO', mapLink: 'https://maps.app/x')), isNull);
    });

    test('a scorecard in turns SCHEDULED, and only SCHEDULED, into Completed', () {
      expect(shownStatus(panel('a', at: now, feedback: true)), 'COMPLETED');
      expect(shownStatus(panel('b', at: now, feedback: true, status: 'RESCHEDULED')), 'RESCHEDULED');
      expect(shownStatus(panel('c', at: now, status: 'NO_SHOW')), 'NO_SHOW');
      expect(shownStatus(panel('d', at: now)), 'SCHEDULED');
      expect(panelStatusWord('NO_SHOW'), 'No Show');
      expect(panelStatusWord('RESCHEDULED'), 'Rescheduled');
    });

    test('the scorecard state: submitted, opens later, give feedback, or nothing for a cancelled round', () {
      expect(panelState(panel('a', at: now.subtract(hour), feedback: true), now), PanelState.feedbackSubmitted);
      expect(panelState(panel('b', at: now.add(hour)), now), PanelState.scorecardOpens);
      expect(panelState(panel('c', at: now.subtract(hour)), now), PanelState.giveFeedback);
      // Starting this very moment is no longer "to come" (strictly after now).
      expect(panelState(panel('d', at: now), now), PanelState.giveFeedback);
      expect(panelState(panel('e', at: now.add(hour), status: 'CANCELLED'), now), PanelState.none);
      expect(panelState(panel('f', at: now.subtract(hour), status: 'CANCELLED'), now), PanelState.none);
    });

    test('Join Meeting: a link, a round to come, not cancelled', () {
      expect(canJoin(panel('a', at: now.add(hour), link: 'https://meet/x'), now), isTrue);
      expect(canJoin(panel('b', at: now.subtract(hour), link: 'https://meet/x'), now), isFalse);
      expect(canJoin(panel('c', at: now.add(hour), link: 'https://meet/x', status: 'CANCELLED'), now), isFalse);
      expect(canJoin(panel('d', at: now.add(hour)), now), isFalse);
    });

    test('the words: heading, facts and the round line', () {
      expect(candidateForJob('Asha Menon', 'Facilities Lead'), 'Asha Menon — Facilities Lead');
      expect(candidateFacts('Facilities head', 9), 'Facilities head · 9 years of experience');
      expect(candidateFacts(null, 9), '9 years of experience');
      expect(candidateFacts('Facilities head', null), 'Facilities head');
      expect(candidateFacts(null, null), isNull);
      expect(yearsOfExperience(1), '1 year of experience');
      expect(
        roundLine(2, 'Operations panel', DateTime(2026, 12, 11, 15, 30), 'IN_PERSON'),
        'Round 2 · Operations panel · 11 Dec 2026, 3:30 PM · In Person',
      );
      expect(roundLine(1, null, DateTime(2026, 12, 11, 9, 5), 'VIDEO'), 'Round 1 · 11 Dec 2026, 9:05 AM · Video');
    });
  });

  group('Needs You', () {
    final recruiter = viewerAs('RECRUITER');
    final rows = [
      panel('old', at: now.subtract(const Duration(days: 3))),
      panel('past-done', at: now.subtract(const Duration(days: 2)), feedback: true),
      panel('yesterday', at: now.subtract(const Duration(days: 1))),
      panel('soon', at: now.add(const Duration(hours: 3, minutes: 30))),
      panel('later', at: now.add(const Duration(hours: 20))),
      panel('cancelled-past', at: now.subtract(hour), status: 'CANCELLED'),
      panel('cancelled-soon', at: now.add(hour), status: 'CANCELLED'),
      panel('next-week', at: now.add(const Duration(days: 7))),
    ];

    test('in order: new applications, the next 24 hours, scorecards owed', () {
      final needs = hireNeeds(recruiter, 7, rows, now);
      expect(needs.map((n) => n.id), ['new-applications', 'interviews-today', 'feedback-due']);
      expect(needs[0].text, '7 new applications are waiting for review');
      expect(needs[0].action, 'Review');
      expect(needs[1].text, 'You have 2 interviews in the next 24 hours');
      expect(needs[1].meta, 'First at 12:30 PM');
      expect(needs[1].action, 'Open');
      expect(needs[2].text, '2 interviews are awaiting your feedback');
      expect(needs[2].action, 'Give Feedback');
      // The oldest round owing a scorecard, as the API orders them.
      expect(needs[2].interviewId, 'old');
    });

    test('each sentence in the singular', () {
      final needs = hireNeeds(recruiter, 1, [panel('a', at: now.add(hour)), panel('b', at: now.subtract(hour))], now);
      expect(needs[0].text, '1 new application is waiting for review');
      expect(needs[1].text, 'You have 1 interview in the next 24 hours');
      expect(needs[2].text, '1 interview is awaiting your feedback');
      expect(newApplicationsNeed(12000), '12,000 new applications are waiting for review');
    });

    test('the 24 hours start now (counted) and end 24 hours later (not counted)', () {
      final today = dueTodayOf([
        panel('now', at: now),
        panel('edge', at: now.add(const Duration(hours: 24))),
        panel('inside', at: now.add(const Duration(hours: 23, minutes: 59))),
      ], now);
      expect(today.map((i) => i.id), ['now', 'inside']);
    });

    test('nothing waiting: no rows', () {
      expect(hireNeeds(recruiter, 0, const [], now), isEmpty);
      expect(hireNeeds(recruiter, null, null, now), isEmpty);
    });

    test('verify only for a company admin whose company is not verified', () {
      final admin = viewerAs('COMPANY_ADMIN', verified: false);
      expect(hireNeeds(admin, 0, const [], now).single.text, 'Verify Northwind Facilities to publish jobs');
      expect(hireNeeds(admin, 0, const [], now).single.action, 'Verify Now');
      expect(
        hireNeeds(viewerAs('COMPANY_ADMIN', verified: false, companyName: null), 0, const [], now).single.text,
        'Verify your company to publish jobs',
      );
      expect(hireNeeds(viewerAs('COMPANY_ADMIN', verified: true), 0, const [], now), isEmpty);
      expect(hireNeeds(viewerAs('COMPANY_ADMIN'), 0, const [], now), isEmpty);
      expect(hireNeeds(viewerAs('RECRUITER', verified: false), 0, const [], now), isEmpty);
      expect(hireNeeds(viewerAs('COMPANY_ADMIN', verified: false, companyId: null), 0, const [], now), isEmpty);
    });

    test('upcoming leaves out cancelled and past rounds, soonest first', () {
      expect(upcomingOf(rows, now).map((i) => i.id), ['soon', 'later', 'next-week']);
    });
  });

  group('the interviewer\'s figures', () {
    final rows = [
      panel('2-days', at: now.subtract(const Duration(days: 2)), feedback: true),
      panel('10-days', at: now.subtract(const Duration(days: 10))),
      panel('60-days', at: now.subtract(const Duration(days: 60)), feedback: true),
      panel('200-days', at: now.subtract(const Duration(days: 200))),
      panel('cancelled', at: now.subtract(const Duration(days: 1)), status: 'CANCELLED'),
      panel('tomorrow', at: now.add(const Duration(days: 1))),
      panel('cancelled-later', at: now.add(const Duration(days: 2)), status: 'CANCELLED'),
    ];

    test('the last 7, 30, 90 days and 12 months', () {
      final week = interviewerStats(rows, const HirePeriod(HireRange.days7), now);
      expect(week, (upcoming: 1, held: 1, feedbackGiven: 1, awaiting: 2));
      expect(interviewerStats(rows, const HirePeriod(HireRange.days30), now).held, 2);
      expect(interviewerStats(rows, const HirePeriod(HireRange.days90), now), (
        upcoming: 1,
        held: 3,
        feedbackGiven: 2,
        awaiting: 2,
      ));
      expect(interviewerStats(rows, const HirePeriod(HireRange.months12), now).held, 4);
    });

    test('a custom period runs from its first midnight to the midnight after its last day', () {
      final p = HirePeriod.custom(DateTime(2026, 10, 15), DateTime(2026, 10, 16));
      expect(periodBounds(p, now), (DateTime(2026, 10, 15), DateTime(2026, 10, 17)));
      final stats = interviewerStats(rows, p, now);
      expect(stats.held, 1); // 10 days before 26 Oct, 09:00
      expect(stats.awaiting, 2); // whatever the period
      expect(stats.upcoming, 1);
      // A period running past now holds only what is already past.
      final wide = interviewerStats(rows, HirePeriod.custom(DateTime(2026, 10, 20), DateTime(2026, 10, 30)), now);
      expect(wide.held, 1);
    });

    test('a preset counts back from now', () {
      expect(periodBounds(HirePeriod.initial, now), (now.subtract(const Duration(days: 7)), now));
      expect(HirePeriod.initial.label, 'Last 7 Days');
      expect(HirePeriod.custom(DateTime(2026, 10, 1), DateTime(2026, 10, 31)).label, '1 Oct 2026 – 31 Oct 2026');
    });

    test('a custom period needs both days, in order, three years at most', () {
      expect(customPeriodProblem(null, DateTime(2026, 10, 1)), 'Pick both days.');
      expect(customPeriodProblem(DateTime(2026, 10, 1), null), 'Pick both days.');
      expect(customPeriodProblem(DateTime(2026, 10, 2), DateTime(2026, 10, 1)), 'The end day is before the start day.');
      expect(customPeriodProblem(DateTime(2026, 10, 1), DateTime(2026, 10, 1)), isNull);
      final start = DateTime(2023, 1, 1);
      expect(customPeriodProblem(start, DateTime(2023, 1, 1 + 1097)), isNull); // 1,098 days
      expect(customPeriodProblem(start, DateTime(2023, 1, 1 + 1098)), 'Pick a period of three years or less.');
    });
  });

  group('RecruiterReport.fromJson', () {
    test('the totals, the funnel in the API\'s order and the busiest jobs', () {
      final r = RecruiterReport.fromJson(reportJson());
      expect(r.applications, 42);
      expect(r.hires, 1);
      expect(r.funnel.map((f) => '${f.stage} ${f.count}'), [
        'APPLIED 42',
        'SCREENING 18',
        'INTERVIEW 9',
        'OFFER 3',
        'HIRED 1',
      ]);
      expect(r.topJobs.first.title, 'Facilities Operations Lead');
      expect(r.topJobs.first.openedAt, DateTime.utc(2026, 10, 2, 6, 30).toLocal());
      expect(r.topJobs.last.openedAt, isNull);
      expect(r.lock, isNull);
    });

    test('a plan lock: the server\'s sentence and whose plans to link; the totals stay', () {
      final r = RecruiterReport.fromJson(reportJson(locked: true));
      expect(r.lock!.message, 'Recruitment analytics comes with Job Portal Gold.');
      expect(r.lock!.pricingSlug, 'corporate');
      expect(r.funnel, isEmpty);
      expect(r.topJobs, isEmpty);
      expect(r.applications, 42);
    });

    test('the words around it', () {
      expect(stageWord('SCREENING'), 'Screening');
      expect(stageWord('SOMETHING_NEW'), 'SOMETHING_NEW');
      expect(seePlans('Job Portal'), 'See Job Portal Plans');
      expect(seePlans(null), 'See Plans');
      expect(topJobLine(21, 1, DateTime(2026, 10, 2)), '21 Applications · 1 Hired · Opened 2 Oct 2026');
      expect(topJobLine(1, 0, null), '1 Application · 0 Hired · Opened –');
      expect(upcomingLead(DateTime(2027, 1, 4, 15, 30)), '4 Jan, 3:30 PM');
      expect(itemCount(1), '1 item');
      expect(itemCount(3), '3 items');
      expect(hireSubtitle('Northwind Facilities'), 'Northwind Facilities · hiring, last 30 days');
    });
  });
}
