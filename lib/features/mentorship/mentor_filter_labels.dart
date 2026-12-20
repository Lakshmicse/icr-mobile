/// The words Find Mentors' Filters sheet and its "Filtered By" chips put on the directory's own values: the career
/// stages a mentor offers mentorship to (`MentorAudience`), the ways they mentor (`MentorshipMode`) and the budget
/// bands (the website's `FilterSidebar` `BUDGETS`). The website's labels (`MENTOR_AUDIENCE_LABELS`,
/// `MENTORSHIP_MODE_LABELS`) in the app's Title Case. These are the Find Mentors screens' own copies, so the directory
/// does not import the signed-in mentoring screens: the modes are the app's one map, `meetingModes` in
/// `mentorship_my/mentoring_models.dart`, which every other screen reads and a test holds this copy to.
library;

import 'mentorship_format.dart';

/// `MentorAudience`, in the website's order, as the sheet and the chips word them.
const mentorAudienceLabels = <String, String>{
  'EARLY_CAREER': 'Early Career',
  'WORKING_PROFESSIONAL': 'Working Professional',
  'CAREER_SWITCHER': 'Career Switcher',
  'PEOPLE_LEADER': 'People Leader',
  'RETURNER': 'Returning After a Break',
};

/// `MentorshipMode`, in the website's order.
const mentorModeLabels = <String, String>{
  'VIDEO': 'Video Call',
  'PHONE': 'Phone',
  'IN_PERSON': 'In Person',
  'CHAT': 'Chat',
};

/// An audience's words; a value the app does not know is shown as it came (the website does the same).
String audienceLabel(String value) => mentorAudienceLabels[value] ?? value;

/// A mode's words; a value the app does not know is shown as it came.
String modeLabel(String value) => mentorModeLabels[value] ?? value;

/// One of the Budget (Per Month) chips: "Free Programme" (`freeOnly`: mentors who sell no plan), or a ceiling on a
/// mentor's cheapest plan per month (`maxPlanPaisa`).
class BudgetBand {
  const BudgetBand({required this.id, this.freeOnly = false, this.maxPlanPaisa});

  final String id;
  final bool freeOnly;
  final int? maxPlanPaisa;

  String get label => budgetLabel(freeOnly: freeOnly, maxPlanPaisa: maxPlanPaisa);
}

/// The website's bands, in its order (`FilterSidebar.tsx` `BUDGETS`): coarse on purpose, since most mentors sell no
/// plan and those who do price in round thousands.
const budgetBands = <BudgetBand>[
  BudgetBand(id: 'free', freeOnly: true),
  BudgetBand(id: 'under10k', maxPlanPaisa: 1000000),
  BudgetBand(id: 'under25k', maxPlanPaisa: 2500000),
  BudgetBand(id: 'under50k', maxPlanPaisa: 5000000),
];
