import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons_500.dart';

import '../../core/auth/session_user.dart';
import 'workspaces.dart';

/// The profile menu's rows for [user], as the owner's drawer design draws them (6 Nov 2026): Company, Marketplace,
/// Mentorship, Learning and Jobs, each opening its pages as tabs. What each row holds follows the website's sidebar for
/// the role (`personasFor` in `personas.ts`, overrides included; owner, 5 Nov 2026: "as per the user access"):
///
/// * **Company** — the company's own pages (My Company, its offices and certifications, Team, the operations consoles)
///   for the roles that run them, and "My companies" for every member, where they switch, join or create one.
/// * **Marketplace** — the website's Buy, Sell and Find companies: My Requirements for a company that buys, My
///   Products and My Services for one that sells, and the public boards for everyone.
/// * **Mentorship**, **Learning** — the member's own.
/// * **Jobs** — the hiring team's pages for the roles that hire (Interviews alone for a hiring manager), the job board,
///   and the member's own career pages.
/// * **Account** (6 Nov 2026) — the member's membership pages and Refer & Earn, the website's Account workspace.
///
/// The Company row holds the company the member runs, and "My companies" for everyone (owner, 7 Nov 2026: "Company
/// is displayed under account. Should be under Company"), where a company is created to hire, sell or buy with.
///
/// A Super Admin gets the member's rows, as a company admin has them (owner, 28 Dec 2026: "the menus are different
/// hence I want it same for the Super admin account"; until then it had the staff consoles Engage, Learn, Content and
/// Admin). The other ICR staff, a Learning Admin and a Partner Admin, keep their Learning Center console in place of
/// the member's rows ([consoleOnly]). Only pages the app shows as its own screens are listed ([opens]): a page that
/// would hand the member to the website is left out (owner: no website redirects), and a row left with no page goes.
List<Workspace> workspacesFor(SessionUser user, {required bool Function(String path) opens}) {
  final role = user.role;
  final superAdmin = role == 'SUPER_ADMIN';
  final out = <Workspace>[];

  void add(String key, String label, IconData icon, String blurb, Color tint, List<WorkspaceItem> items) {
    final seen = <String>{};
    final kept = [
      for (final i in items)
        if (opens(i.path) && seen.add(i.path)) i,
    ];
    if (kept.isEmpty) return;
    out.add(
      Workspace(
        key: key,
        label: label,
        icon: icon,
        blurb: blurb,
        sections: [WorkspaceSection(key: key, title: label, icon: icon, tint: tint, items: kept)],
      ),
    );
  }

  // What the member does with the company they act for: nothing when acting as themselves. A Super Admin hires and
  // sells with no company of their own (the API lets ICR's operator do both), so their rows are a company admin's.
  final forCompany = user.companyId != null;
  final hires = superAdmin || forCompany && const ['RECRUITER', 'BRANCH_ADMIN', 'COMPANY_ADMIN'].contains(role);
  final sells = superAdmin || forCompany && const ['VENDOR', 'COMPANY_ADMIN'].contains(role);
  final runsCompany =
      superAdmin ||
      forCompany && const ['COMPANY_ADMIN', 'VENDOR', 'BUYER', 'RECRUITER', 'BRANCH_ADMIN'].contains(role);
  // The API's candidate pages (`PERSON_ROLES`: applications, saved jobs) are closed to ICR staff, so a Super Admin's
  // Jobs row has the hiring pages and none of a job seeker's.
  final seeksJobs = !superAdmin;
  // Staff of a partner institute: anyone given a learning role there, and the admin of a company ICR approved as a
  // learning partner (`UserDto.learningPartner`; the API sends an admin no learning roles of their own).
  final partnerStaff =
      forCompany && (user.learningRoles.isNotEmpty || (role == 'COMPANY_ADMIN' && user.learningPartner));

  // The member's rows, as the owner's table lays them out (6 Nov 2026): what every user has, what a mentor adds,
  // and what a company and a partner institute add — each row only with what the role may do.
  if (!consoleOnly(user)) {
    // The rows' words are the owner's document "Mobile Profile Screen Text Changes" (12 Nov 2026), title case
    // throughout. The search pages (jobs, mentors, suppliers) left the rows: the tabs are those searches.
    // The Company row, first, above Jobs (owner, 14 Nov 2026: "First Company and then Jobs"; it sat second,
    // under Jobs, from 12 Nov): "My companies" for everyone — where a member
    // switches to, joins or creates one (owner, 7 Nov 2026: it sat under Account) — then the company the member
    // runs: its dashboard and its team. Owner, 14 Nov 2026: Company is My Companies, Dashboard and Manage Team;
    // View Enquiries & RFQs and Bid for Enquiries & RFQs left it, since requirements are the Marketplace row's (My
    // Requirements, Enquiries and RFQ), as are the products and services.
    add('company', 'Company', LucideIcons500.building, 'Your company, and the companies you belong to', _blue, [
      _yourCompanies,
      if (runsCompany) ...[
        const WorkspaceItem('Dashboard', Icons.dashboard_outlined, '/company'),
        const WorkspaceItem('Manage Team', Icons.groups_outlined, '/manage/team'),
        if (role == 'RECRUITER' || role == 'BRANCH_ADMIN') _myLocations,
      ],
    ]);

    // Everyone who hires or interviews for the company: the website's pinned Hire dashboard first, and My Interviews
    // (P06; until 11 Dec 2026 only a hiring manager had Interviews).
    final hiringTeam = hires || (role == 'HIRING_MANAGER' && forCompany);
    add('jobs', 'Jobs', LucideIcons500.briefcase, 'Your applications, saved jobs and the board', _orange, [
      if (hiringTeam) const WorkspaceItem('Hire Dashboard', Icons.dashboard_outlined, '/dashboard/hire'),
      // The company's hiring, for the roles that hire: the jobs, the hiring team, candidates, projects.
      if (hires) ...const [
        WorkspaceItem('Manage Jobs', Icons.work_outline, '/manage/jobs'),
        WorkspaceItem('Manage Hiring Team', Icons.groups_outlined, '/manage/team'),
        WorkspaceItem('Source Candidates', Icons.person_search_outlined, '/talent'),
        WorkspaceItem('Projects', Icons.folder_special_outlined, '/manage/projects'),
      ],
      if (hiringTeam) _myInterviews,
      if (seeksJobs) ...const [
        WorkspaceItem('My Applications', Icons.assignment_ind_outlined, '/career/applications'),
        WorkspaceItem('My Saved Jobs', Icons.bookmark_border, '/career/saved'),
      ],
    ]);

    // Learning: a partner institute's staff run it from here, with no row of their own (owner, 16 Nov 2026: "We
    // don't have to give separate tab, if they are learning partner make the admin modules details reflect else it
    // will be only 3 tabs My Courses, My Attempts and My Certificates"). The institute's pages come first, as the
    // company's hiring does in Jobs; the member's own three follow.
    add('learning', 'Learning', LucideIcons500.graduationCap, 'Your courses, attempts and certificates', _violet, [
      if (partnerStaff) ...const [
        WorkspaceItem('Manage Courses', Icons.menu_book_outlined, '/admin/learning/courses'),
        WorkspaceItem('Manage Team', Icons.group_add_outlined, '/manage/team'),
        WorkspaceItem('Manage Batches', Icons.event_outlined, '/admin/learning/batches'),
        WorkspaceItem('Enrolment', Icons.how_to_reg_outlined, '/admin/learning/enrolments'),
        // The enquiries from its course pages and its own page (the website's Enquiries console), native.
        WorkspaceItem('Enquiries', Icons.mark_email_unread_outlined, '/admin/learning/enquiries'),
      ],
      const WorkspaceItem('My Courses', Icons.school_outlined, '/learning?mine=1'),
      // The learner's class calendar (P13, the website's `/learning/calendar`).
      const WorkspaceItem('My Calendar', Icons.calendar_month_outlined, '/learning/calendar'),
      const WorkspaceItem('My Attempts', Icons.history, '/learning/attempts'),
      const WorkspaceItem('My Certificates', Icons.workspace_premium_outlined, '/learning/certificates'),
    ]);

    // My Mentoring, the one mentoring page, for everyone as the website's row (owner, 10 Dec 2026; it replaced the
    // Mentor Dashboard; `docs/mentoring/MENTORING_SIDES.md` §6.1 and §10), opening on Overview; then its two sides'
    // tabs: My Mentor Engagements for anyone who mentors, then My Mentoring Sessions (the drawer drops it for a member
    // who only mentors, once it knows: `ProfileDrawerData`); then an applicant's profile.
    add('mentorship', 'Mentorship', LucideIcons500.users, 'Your sessions and mentors', _blue, [
      const WorkspaceItem('My Mentoring', Icons.volunteer_activism_outlined, myMentoringPath),
      if (actsAsMentor(user))
        const WorkspaceItem('My Mentor Engagements', Icons.handshake_outlined, mentorEngagementsPath),
      const WorkspaceItem('My Mentoring Sessions', Icons.event_note_outlined, mentoringSessionsPath),
      if (hasMentorApplication(user))
        const WorkspaceItem('My Mentor Profile', Icons.how_to_reg_outlined, '/mentorship/become-a-mentor'),
      // No "Become a Mentor" in this row, for anyone (owner, 24 Dec 2026: "Remove Become a Mentor from the Mentorship
      // row"; the website's sidebar still has one). A member applies from the Mentorship page's banner ("Apply as
      // Mentor"), from search (for one who may apply, `canOfferToMentor`) and from Saathi's chips.
    ]);

    add('marketplace', 'Marketplace', LucideIcons500.shoppingBag, 'Requirements and suppliers', _teal, [
      // The member's own requirements (posted from that page), a seller's catalogue, and everything posted on ICR.
      const WorkspaceItem('My Requirements', Icons.request_quote_outlined, '/manage/requirements'),
      if (sells) ..._myCatalogue,
      const WorkspaceItem('Enquiries and RFQ', Icons.list_alt_outlined, '/rfq'),
      // The category browser, for every member (MART-9; the website's Market Place menu).
      const WorkspaceItem('Categories', Icons.category_outlined, '/categories'),
    ]);

    // Account among the main rows (owner, 6 Nov 2026): the member's membership pages and Refer & Earn as its tabs.
    add('account', 'Account', LucideIcons500.user, 'Your membership and Refer & Earn', _blue, [
      ...myAccountSection.items,
      ...referralsSection.items,
    ]);
  }

  // The Learning Center console, for a Learning Admin and a Partner Admin (a partner institute's own pages).
  if (consoleOnly(user)) {
    add(
      'learn',
      'Learn',
      LucideIcons500.bookOpen,
      'Mock exams, assessments, courses and the question banks',
      _violet,
      role == 'PARTNER_ADMIN'
          ? _partnerLearning
          : [
              for (final item in _learningCenter)
                if (!partnerConsolePaths.contains(item.path)) item,
            ],
    );
  }
  return out;
}

/// ICR staff whose menu is their console and Settings, never the member's rows: a Learning Admin and a Partner Admin.
/// A Super Admin's menu is a member's (owner, 28 Dec 2026).
bool consoleOnly(SessionUser user) => isStaff(user) && user.role != 'SUPER_ADMIN';

/// The menu's Account rows for [user]: My Account (the member's plans), Saved Items, Referrals and Settings. A
/// Learning Admin and a Partner Admin hold no membership, bookmarks or referrals, so theirs is Settings alone.
class AccountMenu {
  const AccountMenu({this.myAccount = myAccountSection, this.savedItems = true, this.referrals = referralsSection});

  const AccountMenu.staff() : myAccount = null, savedItems = false, referrals = null;

  /// Null: no My Account row.
  final WorkspaceSection? myAccount;
  final bool savedItems;

  /// Null: no Referrals row.
  final WorkspaceSection? referrals;
}

AccountMenu accountMenuFor(SessionUser user) => consoleOnly(user) ? const AccountMenu.staff() : const AccountMenu();

// --- The website's rows (`NAV_ITEM` in `nav.ts`) ---------------------------------------------------------------------

const _blue = Color(0xFF1D63A3);
const _teal = Color(0xFF0E7490);
const _violet = Color(0xFF7C3AED);
const _orange = Color(0xFFEA580C);

const _myLocations = WorkspaceItem('My Locations', Icons.place_outlined, '/manage/locations');
const _yourCompanies = WorkspaceItem('My Companies', Icons.apartment_outlined, '/account/companies');
const _myInterviews = WorkspaceItem('My Interviews', Icons.event_note_outlined, '/manage/interviews');

/// A seller's catalogue: the Marketplace row's, never the Company row's (owner, 12 and 14 Nov 2026).
const _myCatalogue = [
  WorkspaceItem('My Products', Icons.inventory_2_outlined, '/manage/products'),
  WorkspaceItem('My Services', Icons.handyman_outlined, '/manage/services'),
];

/// The Learning Center console's sections (`LEARNING_SECTIONS`), then its public pages.
const _learningCenter = [
  WorkspaceItem('Mock exams', Icons.assignment_outlined, '/admin/learning/mock-exams'),
  WorkspaceItem('Assessments', Icons.quiz_outlined, '/admin/learning/assessments'),
  WorkspaceItem('ICR courses', Icons.school_outlined, '/admin/learning/icr-courses'),
  WorkspaceItem('Batches', Icons.co_present_outlined, '/admin/learning/batches'),
  WorkspaceItem('Team', Icons.groups_outlined, '/admin/learning/team'),
  WorkspaceItem('Enrolments', Icons.how_to_reg_outlined, '/admin/learning/enrolments'),
  WorkspaceItem('Enquiries', Icons.mark_email_unread_outlined, '/admin/learning/enquiries'),
  WorkspaceItem('Flash cards', Icons.style_outlined, '/admin/learning/flash-cards'),
  WorkspaceItem('Knowledge Center', Icons.functions, '/admin/learning/knowledge-center'),
  WorkspaceItem('Attempts', Icons.history, '/admin/learning/attempts'),
  WorkspaceItem('Learner reviews', Icons.reviews_outlined, '/admin/learning/learner-reviews'),
  WorkspaceItem('Course review', Icons.fact_check_outlined, '/admin/learning/course-review'),
  WorkspaceItem('Learning', Icons.menu_book_outlined, '/learning'),
  WorkspaceItem('Get Involved', Icons.emoji_events_outlined, '/get-involved'),
];

/// The pages the app draws as a partner institute's console (`lib/features/partner_console`). ICR's own Learning Center
/// has pages at the same addresses (every institute's batches and enrolments), which stay the staff console's: the
/// app's screens are the institute's, and would only tell ICR staff so.
const partnerConsolePaths = {'/admin/learning/courses', '/admin/learning/batches', '/admin/learning/enrolments'};

/// A partner institute's own pages.
const _partnerLearning = [
  WorkspaceItem('Courses', Icons.co_present_outlined, '/admin/learning/courses'),
  WorkspaceItem('Batches', Icons.co_present_outlined, '/admin/learning/batches'),
  WorkspaceItem('Team', Icons.groups_outlined, '/admin/learning/team'),
  WorkspaceItem('Enrolments', Icons.how_to_reg_outlined, '/admin/learning/enrolments'),
  WorkspaceItem('Enquiries', Icons.mark_email_unread_outlined, '/admin/learning/enquiries'),
];
