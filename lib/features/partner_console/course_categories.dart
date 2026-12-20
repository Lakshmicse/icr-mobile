import 'partner_console_models.dart';

/// The subjects a course is filed under (the website's `COURSE_CATEGORIES`, `packages/shared/src/enums.ts`), in
/// their order: what Master Data's Course categories list was seeded with. The course sheet offers the live list
/// (`GET /masters` → `courseCategories`) and falls back to this one while it loads, when the API sends none, or
/// when it cannot be read, as the website's `useCourseCategoryOptions` does. A key is permanent: courses store it.
const courseCategorySeed = <CourseCategory>[
  CourseCategory(key: 'MANAGEMENT_LEADERSHIP', name: 'Management & Leadership'),
  CourseCategory(key: 'FINANCE_ACCOUNTING', name: 'Finance & Accounting'),
  CourseCategory(key: 'HUMAN_RESOURCES', name: 'Human Resources'),
  CourseCategory(key: 'PROCUREMENT_CONTRACTS', name: 'Procurement & Contracts'),
  CourseCategory(key: 'ARTIFICIAL_INTELLIGENCE', name: 'AI - Artificial Intelligence'),
  CourseCategory(key: 'ADMINISTRATION_SOFT_SKILLS', name: 'Administration And Soft Skills'),
  CourseCategory(key: 'AUDIT_GOVERNANCE_COMPLIANCE', name: 'Audit, Governance & Compliance'),
  CourseCategory(key: 'ENGINEERING_MAINTENANCE', name: 'Engineering & Maintenance'),
  CourseCategory(key: 'EXECUTIVE_EDUCATION', name: 'Executive Education'),
  CourseCategory(key: 'FACILITY_MANAGEMENT', name: 'Facility Management'),
  CourseCategory(key: 'FINANCIAL_SERVICES', name: 'Financial Services'),
  CourseCategory(key: 'HEALTHCARE', name: 'Healthcare'),
  CourseCategory(key: 'HOSPITALITY_TOURISM', name: 'Hospitality And Tourism'),
  CourseCategory(key: 'INFORMATION_TECHNOLOGY', name: 'Information And Technology (IT)'),
  CourseCategory(key: 'PROJECTS', name: 'Projects'),
  CourseCategory(key: 'QUALITY_MANAGEMENT', name: 'Quality Management'),
  CourseCategory(key: 'RISK_MANAGEMENT', name: 'Risk Management'),
  CourseCategory(key: 'SALES_MARKETING', name: 'Sales & Marketing'),
  CourseCategory(key: 'SUPPLY_CHAIN_OPERATIONS', name: 'Supply Chain & Operations'),
  CourseCategory(key: 'TECHNOLOGY_DEVELOPMENT', name: 'Technology & Development'),
];

/// The subjects on offer, and whether they are Master Data's own list. [live] is false while the seed only stands
/// in for it: before `GET /masters` answers, and when it sends no list or cannot be read. The sheet then cannot tell
/// a key staff added under Master Data from an old service-taxonomy key, so Save does not judge the key: it asks
/// for a name and a category, as the website's does, and leaves the key to the API.
class CourseCategoryOptions {
  const CourseCategoryOptions(this.items, {required this.live});

  /// The seeded twenty standing in for Master Data's list.
  static const standIn = CourseCategoryOptions(courseCategorySeed, live: false);

  final List<CourseCategory> items;
  final bool live;
}

/// The entry for [key] among [options], or null: a key the list does not hold (an old service-taxonomy key such
/// as `SUSTAINABILITY`, or one staff retired) reads as unset, as the website's picker shows it blank.
CourseCategory? courseCategoryOf(String? key, List<CourseCategory> options) {
  if (key == null || key.isEmpty) return null;
  for (final c in options) {
    if (c.key == key) return c;
  }
  return null;
}

/// The name of [key] among [options], or null when the list does not hold it.
String? courseCategoryName(String? key, List<CourseCategory> options) => courseCategoryOf(key, options)?.name;
