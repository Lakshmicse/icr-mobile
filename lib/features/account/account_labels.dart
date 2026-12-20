/// The words the website shows for the API's codes, copied from `@icr/shared`
/// (`USER_ROLE_LABELS`, `JOB_INDUSTRIES`, `EMPLOYMENT_TYPE_LABELS`,
/// `CAREER_BREAK_REASON_LABELS`, `COMPANY_SIZES`, the organisation types) and
/// the notification preferences' rows (`messages/en/notifications.json`).
library;

const userRoleLabels = {
  'SUPER_ADMIN': 'Super Admin',
  'COMPANY_ADMIN': 'Company Admin',
  'BRANCH_ADMIN': 'Office Admin',
  'VENDOR': 'Seller',
  'BUYER': 'Buyer',
  'PROFESSIONAL': 'Professional',
  'RECRUITER': 'Recruiter',
  'HIRING_MANAGER': 'Hiring Manager',
  'LEARNING_ADMIN': 'Learning Administrator',
  'PARTNER_ADMIN': 'Partner Administrator',
  'GUEST': 'Guest',
};

String roleLabel(String? role) => userRoleLabels[role] ?? (role ?? '');

/// The profile checklist's items as the owner wants them read (12 Nov 2026),
/// by the sentence the API sends (`PROFESSIONAL_CHECKS` in `@icr/shared`'s
/// `discovery.ts`). The API's sentence stays the key the screen matches on;
/// an item not listed here reads as sent.
const completionTaskLabels = {
  'Write a professional summary': 'Write a Professional Summary',
  'List your skills': 'Add Skills',
  'Add your work history': 'Add Work History',
  'Add your education': 'Add Education',
};

String completionTaskLabel(String item) => completionTaskLabels[item] ?? item;

/// `JOB_INDUSTRIES`, in the website's order.
const industries = <(String, String)>[
  ('CRE_SERVICES', 'Commercial real estate services'),
  ('FM_SERVICES', 'Facility management services'),
  ('CORPORATE_OCCUPIER', 'Corporate occupier'),
  ('DEVELOPER', 'Developer & builder'),
  ('REIT_INVESTOR', 'REIT & investor'),
  ('COWORKING', 'Coworking & flexible space'),
  ('RETAIL_MALL', 'Retail & malls'),
  ('HOSPITALITY', 'Hospitality'),
  ('HEALTHCARE', 'Healthcare'),
  ('DATA_CENTRE', 'Data centres'),
  ('MANUFACTURING', 'Manufacturing & industrial'),
  ('LOGISTICS', 'Logistics & warehousing'),
  ('EDUCATION', 'Education'),
  ('BFSI', 'Banking & financial services'),
  ('TECHNOLOGY', 'Technology'),
  ('PUBLIC_SECTOR', 'Government & public sector'),
];

String? industryLabel(String? key) {
  for (final (k, label) in industries) {
    if (k == key) return label;
  }
  return key;
}

/// `COMPANY_SIZES`, written with an en dash as the website shows them.
const companySizes = <(String, String)>[
  ('1-10', '1–10'),
  ('11-50', '11–50'),
  ('51-200', '51–200'),
  ('201-500', '201–500'),
  ('500+', '500+'),
];

/// `LegalStructure`: the organisation types.
const legalStructures = <(String, String)>[
  ('PRIVATE_LIMITED', 'Private limited'),
  ('PUBLIC_LIMITED', 'Public limited'),
  ('LLP', 'LLP'),
  ('PARTNERSHIP', 'Partnership'),
  ('SOLE_PROPRIETORSHIP', 'Sole proprietorship'),
  ('GOVERNMENT', 'Government / PSU'),
  ('TRUST_NGO', 'Trust / NGO / Society'),
  ('OTHER', 'Other'),
];

const employmentTypes = <(String, String)>[
  ('FULL_TIME', 'Full-Time'),
  ('PART_TIME', 'Part-Time'),
  ('CONTRACT', 'Contract'),
  ('INTERNSHIP', 'Internship'),
  ('TEMPORARY', 'Temporary'),
  ('FREELANCE', 'Freelance / Consultant'),
  ('VOLUNTEER', 'Volunteer'),
  ('OTHER', 'Other'),
];

String? employmentTypeLabel(String? key) {
  for (final (k, label) in employmentTypes) {
    if (k == key) return label;
  }
  return null;
}

const careerBreakReasons = <(String, String)>[
  ('CAREGIVING', 'Caring for family'),
  ('PARENTING', 'Raising children'),
  ('HEALTH', 'Health and recovery'),
  ('BEREAVEMENT', 'Bereavement'),
  ('RELOCATION', 'Moving cities'),
  ('TRAVEL', 'Travel'),
  ('STUDY', 'Study or upskilling'),
  ('CAREER_CHANGE', 'Changing careers'),
  ('REDUNDANCY', 'Role made redundant'),
  ('VOLUNTEERING', 'Volunteering'),
  ('PERSONAL_PROJECT', 'Personal project'),
  ('GAP_YEAR', 'Gap year'),
  ('RETIREMENT', 'Retirement'),
  ('OTHER', 'Other'),
];

String careerBreakLabel(String? key) {
  for (final (k, label) in careerBreakReasons) {
    if (k == key) return label;
  }
  return key ?? 'Career break';
}

/// The notification preferences' rows: label and hint, by category id.
const notificationCategories = <String, (String, String)>{
  'messages': ('Messages', 'New direct messages.'),
  'jobs': ('Jobs and Applications', 'Applications, interviews, offers, job alerts and profile views.'),
  'procurement': ('Requirements and Bids', 'Requirements, enquiries, bids and shortlists.'),
  'mentoring': ('Mentoring', 'Requests, sessions, reminders, tasks and feedback.'),
  'learning': ('Courses and Assignments', 'Assignments, grades and course enquiries.'),
  'events': ('Events', 'Invitations, talk proposals and sponsorships.'),
  'community': ('Community and Articles', 'Replies to your posts, accepted answers, followers and articles.'),
  'verification': ('Verification and Credentials', 'Verification reviews, certificates and credentials.'),
  'team': ('Team and Company', 'Invitations and requests to join a company team.'),
  'membership': ('Membership and Rewards', 'Renewal reminders, expiry, price changes and referral rewards.'),
  'onboarding': ('Getting Started', 'Reminders to finish setting up your account.'),
  'general': ('Other Updates', 'Other updates from ICR.'),
  'payments': ('Payments and Receipts', 'Receipts, purchases, refunds and payment problems.'),
  'support': ('Support Requests', 'Replies and updates on your support requests.'),
  'security': ('Account and Security', 'Sign-in codes, password resets and email verification.'),
};

/// Languages the website suggests for a profile (`LANGUAGE_SUGGESTIONS`).
const languageSuggestions = [
  'English',
  'Hindi',
  'Bengali',
  'Marathi',
  'Telugu',
  'Tamil',
  'Gujarati',
  'Kannada',
  'Malayalam',
  'Punjabi',
  'Odia',
  'Urdu',
  'Assamese',
  'Konkani',
];

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

String monthName(int month) => _months[(month - 1).clamp(0, 11)];

/// "Mar 2019" or "2019".
String careerDate(int year, int? month) => month == null ? '$year' : '${monthName(month)} $year';

/// "Mar 2019 — Present · 3 yrs 2 mos", as the website's role rows read.
String careerRange({
  required int startYear,
  int? startMonth,
  int? endYear,
  int? endMonth,
  required bool current,
  DateTime? now,
}) {
  final start = careerDate(startYear, startMonth);
  final end = current || endYear == null ? 'Present' : careerDate(endYear, endMonth);
  final today = now ?? DateTime.now();
  final toYear = current || endYear == null ? today.year : endYear;
  final toMonth = current || endYear == null ? today.month : (endMonth ?? 12);
  final months = (toYear * 12 + toMonth) - (startYear * 12 + (startMonth ?? 1));
  return '$start — $end · ${careerDuration(months)}';
}

/// "3 yrs 2 mos", "1 yr", "Less than a month".
String careerDuration(int months) {
  if (months < 1) return 'Less than a month';
  final y = months ~/ 12;
  final m = months % 12;
  final parts = [if (y > 0) '$y ${y == 1 ? 'yr' : 'yrs'}', if (m > 0) '$m ${m == 1 ? 'mo' : 'mos'}'];
  return parts.join(' ');
}

/// "Sep 2026" from an ISO date.
String monthYear(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? '' : '${monthName(d.month)} ${d.year}';
}

/// The skills the website's sign-up offers (`ONBOARDING_SKILL_GROUPS`); anything else may be typed.
const skillSuggestions = [
  'HVAC',
  'Electrical systems',
  'Fire & life safety',
  'Preventive maintenance',
  'BMS / building automation',
  'Lease administration',
  'Budgeting & cost control',
  'Vendor management',
  'SLA & KPI management',
  'Space planning',
  'Team leadership',
  'Energy management',
  'Sustainability & green buildings',
  'EHS compliance',
  'Client relationship management',
];

/// The ready-made covers' ids, in the order the website offers them.
const coverIds = ['blueprint', 'skyline', 'campus', 'brand', 'teal', 'waves', 'marble', 'ink'];

/// The most rows each career list holds (`MAX_EXPERIENCE_ROWS` and its kin).
const maxExperienceRows = 20;
const maxEducationRows = 10;
const maxCareerBreakRows = 10;

/// `PROFILE_LIMITS`: what the API refuses beyond these.
const maxSkills = 50;
const maxSkillLength = 80;
const maxLanguages = 8;
const maxLanguageLength = 40;
const maxAboutLength = 2000;

// --- job preferences and the diversity declaration (P07) -------------------------------------------------------
//
// P07's own copies of the shared tables (`NEXT_ROLE_STATUS_LABELS`, `WORK_MODE_LABELS`, `SHIFT_PREFERENCE_LABELS`,
// `NOTICE_PERIOD_LABELS`, `JOB_FUNCTIONS`, `GENDER_LABELS`, `JOB_DIVERSITY_CATEGORY_LABELS`): the talent search and
// the apply sheet hold theirs, and the words match them.

/// How "Ready for my next role" reads on the card and the header's chip (`NEXT_ROLE_STATUS_LABELS`).
const nextRoleStatusLabels = <String, String>{
  'READY_NOW': 'Ready to start now',
  'OPEN_TO_OFFERS': 'Open to the right offer',
};

/// The sheet's "Are You Looking?" choices, 'OFF' being not looking.
const nextRoleStatusOptions = <(String, String)>[
  ('OFF', 'Not Looking Right Now'),
  ('READY_NOW', 'Ready to Start Now'),
  ('OPEN_TO_OFFERS', 'Open to the Right Offer'),
];

/// The sheet's "Who Can See It?" choices, with their hints.
const nextRoleVisibilityLabels = <String, (String, String)>{
  'RECRUITERS': ('Recruiters Only', 'Companies hiring on ICR see it in talent search, never your current company.'),
  'EVERYONE': (
    'Everyone',
    'A green NEXT ROLE ring on your photo and a line on your public profile. Anyone can see it, your current '
        'company included.',
  ),
};

/// Who sees the status, on the card's line.
const nextRoleSeenBy = <String, String>{'RECRUITERS': 'Seen by recruiters only', 'EVERYONE': 'Seen by everyone'};

/// `WORK_MODE_LABELS`.
const workModeLabels = <String, String>{'ONSITE': 'On-Site', 'REMOTE': 'Remote', 'HYBRID': 'Hybrid'};

/// `SHIFT_PREFERENCE_LABELS`.
const shiftLabels = <String, String>{
  'DAY': 'Day Shift',
  'NIGHT': 'Night Shift',
  'ROTATIONAL': 'Rotational Shifts',
  'FLEXIBLE': 'Flexible Shifts',
};

/// `NOTICE_PERIOD_LABELS`: when they can start, by notice period in days. Title Case, as every choice in the app's
/// lists is (the website writes "Within 15 days"), so the Availability list reads in one case with its "No
/// Preference" and "Serving Notice".
const noticePeriodLabels = <int, String>{
  0: 'Immediately',
  15: 'Within 15 Days',
  30: 'Within 30 Days',
  60: 'Within 60 Days',
  90: 'Within 90 Days',
};

/// `JOB_FUNCTIONS`, the seed list the website falls back to while Master Data is unread.
const jobFunctions = <(String, String)>[
  ('FACILITIES_OPS', 'Facilities operations'),
  ('HARD_SERVICES', 'Hard services / engineering'),
  ('SOFT_SERVICES', 'Soft services'),
  ('PROJECT_MGMT', 'Project & fit-out management'),
  ('TRANSACTIONS', 'Transactions & leasing'),
  ('PORTFOLIO_ASSET', 'Portfolio & asset management'),
  ('WORKPLACE_EXP', 'Workplace experience'),
  ('HSE_COMPLIANCE', 'Health, safety & compliance'),
  ('ENERGY_SUSTAIN', 'Energy & sustainability'),
  ('PROCUREMENT', 'Procurement & vendor management'),
  ('FINANCE_LEASE_ADMIN', 'Finance & lease administration'),
  ('TECH_SYSTEMS', 'Technology & building systems'),
  ('SECURITY', 'Security'),
  ('HR_ADMIN', 'People & administration'),
  ('SALES_BD', 'Sales & business development'),
];

/// `GENDER_LABELS`, in the website's order.
const genderLabels = <String, String>{
  'WOMAN': 'Female',
  'MAN': 'Male',
  'NON_BINARY': 'Non-Binary',
  'PREFER_NOT_TO_SAY': 'Prefer Not to Say',
};

/// The choice that clears the gender.
const genderNotStated = 'Not Stated';

/// `JOB_DIVERSITY_CATEGORY_LABELS`, in the website's order.
const diversityGroupLabels = <String, String>{
  'WOMEN': 'Women',
  'WOMEN_RETURNING': 'Women Returning to Work',
  'EX_DEFENCE': 'Ex-Defence Personnel',
  'DIFFERENTLY_ABLED': 'Persons with Disabilities',
  'LGBTQ': 'LGBTQ+',
};

/// Rupees with Indian grouping, as the website's `formatNumber` prints them in English: 1200000 → "12,00,000".
String rupees(int amount) {
  final negative = amount < 0;
  final digits = amount.abs().toString();
  if (digits.length <= 3) return '${negative ? '-' : ''}$digits';
  final last3 = digits.substring(digits.length - 3);
  var rest = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (rest.length > 2) {
    groups.insert(0, rest.substring(rest.length - 2));
    rest = rest.substring(0, rest.length - 2);
  }
  if (rest.isNotEmpty) groups.insert(0, rest);
  return '${negative ? '-' : ''}${groups.join(',')},$last3';
}

/// Whole numbers with Indian grouping (the analytics figures).
String groupedNumber(int n) => rupees(n);
