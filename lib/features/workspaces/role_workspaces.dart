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
/// ICR staff get their consoles instead of the member's rows (Engage, Learn, Content, Admin; the website leaves the
/// member's workspaces out for them). Only pages the app shows as its own screens are listed ([opens]): a page that
/// would hand the member to the website is left out (owner: no website redirects), and a row left with no page goes.
List<Workspace> workspacesFor(SessionUser user, {required bool Function(String path) opens}) {
  final role = user.role;
  final staff = isStaff(user);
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

  // What the member does with the company they act for: nothing when acting as themselves.
  final forCompany = user.companyId != null;
  final hires = forCompany && const ['RECRUITER', 'BRANCH_ADMIN', 'COMPANY_ADMIN'].contains(role);
  final sells = forCompany && const ['VENDOR', 'COMPANY_ADMIN'].contains(role);
  final runsCompany =
      forCompany && const ['COMPANY_ADMIN', 'VENDOR', 'BUYER', 'RECRUITER', 'BRANCH_ADMIN'].contains(role);
  // Staff of a partner institute: anyone given a learning role there, and the admin of a company ICR approved as a
  // learning partner (`UserDto.learningPartner`; the API sends an admin no learning roles of their own).
  final partnerStaff =
      forCompany && (user.learningRoles.isNotEmpty || (role == 'COMPANY_ADMIN' && user.learningPartner));

  // The member's rows, as the owner's table lays them out (6 Nov 2026): what every user has, what a mentor adds,
  // and what a company and a partner institute add — each row only with what the role may do.
  if (!staff) {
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
      const WorkspaceItem('My Applications', Icons.assignment_ind_outlined, '/career/applications'),
      const WorkspaceItem('My Saved Jobs', Icons.bookmark_border, '/career/saved'),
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
        const WorkspaceItem('My Mentor Profile', Icons.how_to_reg_outlined, '/mentorship/become-a-mentor')
      // The website's sidebar offers "Become a mentor" to anyone who may apply (`canOfferToMentor`), and so does this
      // row, with or without a company (owner, 24 Dec 2026: the "Explore more on ICR" block that held it for a member
      // acting as themselves was removed).
      // It opens the form, as the website's console row and every "Become a mentor" button do (`useBecomeMentorHref`,
      // `nav.ts`). The page about mentoring on ICR (`/become-a-mentor`) is for a link from outside the app.
      else if (!actsAsMentor(user) && canOfferToMentor(user))
        const WorkspaceItem('Become a Mentor', Icons.volunteer_activism_outlined, '/mentorship/become-a-mentor'),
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

  // ICR's own operator keeps the company and market consoles. The catalogue (My Products, My Services) is the
  // Marketplace's, as it is for a member (owner, 14 Nov 2026: "My Products and My Services should be under
  // Marketplace").
  if (role == 'SUPER_ADMIN') {
    add('company', 'Company', LucideIcons500.building, 'Companies, offices and operations', _blue, [
      ..._myBusiness,
      _team,
      ..._operations,
    ]);
    add('marketplace', 'Marketplace', LucideIcons500.shoppingBag, 'Requirements, suppliers and products', _teal, const [
      WorkspaceItem('My Requirements', Icons.request_quote_outlined, '/manage/requirements'),
      ..._myCatalogue,
      WorkspaceItem('Browse RFQs', Icons.request_quote_outlined, '/rfq'),
      WorkspaceItem('Tenders', Icons.gavel_outlined, '/tenders'),
      WorkspaceItem("Enquiries and RFQ's", Icons.gavel_outlined, '/manage/bids'),
      WorkspaceItem('Advertise', Icons.campaign_outlined, '/advertise'),
      WorkspaceItem('Supplier Mart', Icons.storefront_outlined, '/vendors'),
      _companies,
      WorkspaceItem('Products', Icons.inventory_2_outlined, '/products'),
      WorkspaceItem('Categories', Icons.category_outlined, '/categories'),
    ]);
    add('jobs', 'Jobs', LucideIcons500.briefcase, 'Hiring across ICR', _orange, [
      ..._hiring,
      const WorkspaceItem('Jobs', Icons.work_outline, '/jobs'),
    ]);
  }

  // ICR's own consoles.
  if (role == 'SUPER_ADMIN') {
    add('engage', 'Engage', LucideIcons500.messagesSquare, 'Messages, community and mentorship', _violet, _engage);
  }
  if (staff) {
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
  if (role == 'SUPER_ADMIN') {
    add('content', 'Content', LucideIcons500.fileText, 'Community, publishing and growth', _blue, _content);
    add('admin', 'Admin', LucideIcons500.shieldCheck, 'Access, trust queues and master data', _slate, _admin);
  }
  return out;
}

/// The menu's Account rows for [user]: My Account (the member's plans), Saved Items, Referrals and Settings. ICR staff
/// hold no membership, bookmarks or referrals, so theirs is Settings alone.
class AccountMenu {
  const AccountMenu({this.myAccount = myAccountSection, this.savedItems = true, this.referrals = referralsSection});

  const AccountMenu.staff() : myAccount = null, savedItems = false, referrals = null;

  /// Null: no My Account row.
  final WorkspaceSection? myAccount;
  final bool savedItems;

  /// Null: no Referrals row.
  final WorkspaceSection? referrals;
}

AccountMenu accountMenuFor(SessionUser user) => isStaff(user) ? const AccountMenu.staff() : const AccountMenu();

// --- The website's rows (`NAV_ITEM` in `nav.ts`) ---------------------------------------------------------------------

const _blue = Color(0xFF1D63A3);
const _teal = Color(0xFF0E7490);
const _violet = Color(0xFF7C3AED);
const _slate = Color(0xFF475569);
const _orange = Color(0xFFEA580C);

const _myLocations = WorkspaceItem('My Locations', Icons.place_outlined, '/manage/locations');
const _team = WorkspaceItem('Team', Icons.groups_outlined, '/manage/team');
const _companies = WorkspaceItem('Companies', Icons.business_outlined, '/companies');
const _yourCompanies = WorkspaceItem('My Companies', Icons.apartment_outlined, '/account/companies');
const _interviews = WorkspaceItem('Interviews', Icons.event_note_outlined, '/manage/interviews');
const _myInterviews = WorkspaceItem('My Interviews', Icons.event_note_outlined, '/manage/interviews');

const _myBusiness = [
  WorkspaceItem('My Company', Icons.storefront_outlined, '/company'),
  _myLocations,
  WorkspaceItem('My Certifications', Icons.workspace_premium_outlined, '/manage/certifications'),
];

/// A seller's catalogue: the Marketplace row's, never the Company row's (owner, 12 and 14 Nov 2026).
const _myCatalogue = [
  WorkspaceItem('My Products', Icons.inventory_2_outlined, '/manage/products'),
  WorkspaceItem('My Services', Icons.handyman_outlined, '/manage/services'),
];

const _operations = [
  WorkspaceItem('CRM', Icons.contact_phone_outlined, '/crm'),
  WorkspaceItem('Payments', Icons.payments_outlined, '/payments'),
  WorkspaceItem('Marketing', Icons.campaign_outlined, '/marketing'),
  WorkspaceItem('CMS', Icons.article_outlined, '/cms'),
];

const _hiring = [
  WorkspaceItem('My Jobs', Icons.work_outline, '/manage/jobs'),
  WorkspaceItem('Source Candidates', Icons.person_search_outlined, '/talent'),
  WorkspaceItem('Projects', Icons.folder_special_outlined, '/manage/projects'),
  _interviews,
  WorkspaceItem('Hiring Reports', Icons.insights_outlined, '/manage/reports'),
];

const _engage = [
  WorkspaceItem('Messages', Icons.chat_outlined, '/messaging'),
  WorkspaceItem('Community', Icons.forum_outlined, '/community'),
  WorkspaceItem('Chapters', Icons.groups_outlined, '/chapters'),
  WorkspaceItem('Councils', Icons.diversity_3_outlined, '/councils'),
  WorkspaceItem('Events', Icons.event_note_outlined, '/events'),
  WorkspaceItem('Mentor directory', Icons.travel_explore, '/mentorship/mentors'),
  WorkspaceItem('Reviews', Icons.star_outline, '/reviews'),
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

const _content = [
  WorkspaceItem('Community Manager', Icons.diversity_3_outlined, '/admin/community'),
  WorkspaceItem('Forum Moderation', Icons.gavel_outlined, '/admin/forum'),
  WorkspaceItem('Mentorship', Icons.handshake_outlined, '/admin/mentorship'),
  WorkspaceItem('Blog Manager', Icons.article_outlined, '/admin/blogs'),
  WorkspaceItem('CMS', Icons.article_outlined, '/cms'),
  WorkspaceItem('Contact Inbox', Icons.mark_email_unread_outlined, '/admin/contact'),
  WorkspaceItem('Homepage Content', Icons.web_outlined, '/admin/homepage'),
  WorkspaceItem('Ads & Featured', Icons.star_outline, '/admin/promotions'),
  WorkspaceItem('Marketing', Icons.campaign_outlined, '/marketing'),
];

const _admin = [
  WorkspaceItem('Admin Portal', Icons.admin_panel_settings_outlined, '/admin'),
  WorkspaceItem('Users', Icons.groups_outlined, '/admin/users'),
  WorkspaceItem('Companies', Icons.business_outlined, '/admin/companies'),
  WorkspaceItem('Roles & Permissions', Icons.admin_panel_settings_outlined, '/admin/roles'),
  WorkspaceItem('Support Desk', Icons.headset_mic_outlined, '/admin/support'),
  WorkspaceItem('Verification', Icons.verified_user_outlined, '/admin/verification'),
  WorkspaceItem('Moderation', Icons.gavel_outlined, '/admin/moderation'),
  WorkspaceItem('Job review', Icons.work_outline, '/admin/jobs/review'),
  WorkspaceItem('Subscriptions', Icons.workspace_premium_outlined, '/admin/subscriptions'),
  WorkspaceItem('Discount codes', Icons.local_offer_outlined, '/admin/coupons'),
  WorkspaceItem('Referrals', Icons.card_giftcard_outlined, '/admin/referrals'),
  WorkspaceItem('Credits', Icons.toll_outlined, '/admin/credits'),
  WorkspaceItem('Onboarding', Icons.rocket_launch_outlined, '/admin/onboarding'),
  WorkspaceItem('Categories', Icons.category_outlined, '/admin/categories'),
  WorkspaceItem('Locations', Icons.place_outlined, '/admin/locations'),
  WorkspaceItem('Certifications', Icons.workspace_premium_outlined, '/admin/certifications'),
];
