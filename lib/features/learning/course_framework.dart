/// The website's learning framework (`frontend/src/features/learning/data/framework.ts`): how a course is taught
/// (`LEARNING_FORMATS`) and the competency domains it maps to (`COMPETENCY_DOMAINS`), by the keys the API stores, and
/// the words for a delivery mode (`LEARNING_DELIVERY_MODE_LABELS`).
library;

import 'package:flutter/widgets.dart';
import 'package:material_symbols_icons/symbols.dart';

import 'delivery_mode_words.dart';
import 'learning_models.dart';

/// One way a course is taught.
class LearningFormat {
  const LearningFormat(this.key, this.title, this.description, this.icon);

  final String key;
  final String title;
  final String description;
  final IconData icon;
}

/// The website's formats, in its order.
const learningFormats = <LearningFormat>[
  LearningFormat(
    'classroom',
    'Instructor-Led Classroom Programs',
    'Face-to-face cohorts led by practising CRE and FM faculty.',
    Symbols.school,
  ),
  LearningFormat(
    'virtual',
    'Virtual Live Training',
    'Live online sessions with the same faculty, without the travel.',
    Symbols.cast,
  ),
  LearningFormat(
    'executive',
    'Executive Education',
    'Short, intensive programmes built for heads of workplace and real estate.',
    Symbols.workspace_premium,
  ),
  LearningFormat(
    'corporate',
    'Corporate Learning Programs',
    'Cohorts delivered in-house and mapped to your organisation’s operating model.',
    Symbols.business,
  ),
  LearningFormat(
    'bootcamp',
    'Bootcamps & Workshops',
    'Hands-on, few-day formats to build a specific capability fast.',
    Symbols.construction,
  ),
  LearningFormat(
    'masterclass',
    'Masterclasses',
    'Single-topic deep dives with recognised subject matter experts.',
    Symbols.psychology,
  ),
  LearningFormat(
    'conference',
    'Industry Conferences',
    'Knowledge sessions and summits across the ICR chapter network.',
    Symbols.event_note,
  ),
  LearningFormat(
    'webinar',
    'Webinars & Expert Talks',
    'Short online sessions on emerging practice, free to members.',
    Symbols.laptop,
  ),
  LearningFormat(
    'case-study',
    'Case Study Learning',
    'Real portfolio and workplace scenarios worked through as a cohort.',
    Symbols.article,
  ),
  LearningFormat(
    'capstone',
    'Capstone Projects',
    'An assessed project applying the credential to your own estate.',
    Symbols.assignment,
  ),
  LearningFormat(
    'cpd',
    'Continuous Professional Development',
    'Ongoing credits that keep a credential current throughout your career.',
    Symbols.trending_up,
  ),
];

/// One domain of the ICR Professional Competency Framework.
class CompetencyDomain {
  const CompetencyDomain(this.key, this.label, this.icon);

  final String key;
  final String label;
  final IconData icon;
}

/// The website's 24 domains, in its order.
const competencyDomains = <CompetencyDomain>[
  CompetencyDomain('corporate-real-estate', 'Corporate Real Estate', Symbols.apartment),
  CompetencyDomain('facility-management', 'Facility Management', Symbols.engineering),
  CompetencyDomain('workplace-strategy', 'Workplace Strategy', Symbols.space_dashboard),
  CompetencyDomain('workplace-experience', 'Workplace Experience', Symbols.chair),
  CompetencyDomain('real-estate-finance', 'Real Estate Finance', Symbols.savings),
  CompetencyDomain('portfolio-management', 'Portfolio Management', Symbols.folder_special),
  CompetencyDomain('property-asset-management', 'Property & Asset Management', Symbols.inventory_2),
  CompetencyDomain('building-operations', 'Building Operations', Symbols.build),
  CompetencyDomain('engineering-maintenance', 'Engineering & Maintenance', Symbols.handyman),
  CompetencyDomain('capital-projects', 'Capital Projects', Symbols.construction),
  CompetencyDomain('sustainability-esg', 'Sustainability & ESG', Symbols.energy_savings_leaf),
  CompetencyDomain('energy-management', 'Energy Management', Symbols.bolt),
  CompetencyDomain('health-safety-risk', 'Health, Safety & Risk', Symbols.health_and_safety),
  CompetencyDomain('smart-buildings-iot', 'Smart Buildings & IoT', Symbols.sensors),
  CompetencyDomain('ai-digital-transformation', 'AI & Digital Transformation', Symbols.smart_toy),
  CompetencyDomain('data-analytics-bi', 'Data Analytics & Business Intelligence', Symbols.analytics),
  CompetencyDomain('procurement-contract', 'Procurement & Contract Management', Symbols.request_quote),
  CompetencyDomain('vendor-management', 'Vendor Management', Symbols.handshake),
  CompetencyDomain('customer-experience', 'Customer Experience', Symbols.support_agent),
  CompetencyDomain('leadership-strategy', 'Leadership & Strategic Management', Symbols.emoji_events),
  CompetencyDomain('communication-stakeholder', 'Communication & Stakeholder Management', Symbols.forum),
  CompetencyDomain('innovation-design-thinking', 'Innovation & Design Thinking', Symbols.lightbulb),
  CompetencyDomain('governance-ethics', 'Governance, Ethics & Compliance', Symbols.balance),
  CompetencyDomain('business-continuity', 'Business Continuity & Resilience', Symbols.shield),
];

/// The formats [course] is taught in, in the table's order; a key the table does not know is dropped.
List<LearningFormat> formatsOf(Course course) => [
  for (final f in learningFormats)
    if (course.formats.contains(f.key)) f,
];

/// The known domains [course] maps to, in the table's order; a key the table does not know is dropped.
List<CompetencyDomain> domainsOf(Course course) => [
  for (final d in competencyDomains)
    if (course.domains.contains(d.key)) d,
];

/// A delivery mode in words (`learningDeliveryModeLabels`, the words the partner console and the class calendar read
/// too): "Virtual — live online"; anything else as typed.
String? deliveryModeText(String? value) => switch (value) {
  null => null,
  _ => learningDeliveryModeLabels[value] ?? (value.trim().isEmpty ? null : value),
};

/// A run's mode as the API stores it (`VIRTUAL`, `IN_PERSON`…); a source that kept only the tab's mode is read by
/// that.
String runModeKey(CourseRun run) => run.apiMode ?? (run.mode == DeliveryMode.inPerson ? 'IN_PERSON' : 'VIRTUAL');
