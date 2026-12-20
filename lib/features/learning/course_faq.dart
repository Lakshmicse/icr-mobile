/// Two lists the course sheet words from the course's own record, never authored anywhere: the questions a course
/// page gets asked (`CourseFaq`, `components/learning/course/CourseFooterBands.tsx`) and what the enrolment includes
/// (`WhatYouGet`, `course/CourseIntro.tsx`). The words are the website's, byte for byte.
library;

import 'course_framework.dart';
import 'learning_models.dart';

/// The questions with their answers, in the website's order. A question the course's data cannot answer is not
/// asked; whether it is certified and how to register always are.
List<(String, String)> courseFaqs(Course course) {
  final runs = course.runs;
  final modes = {for (final r in runs) runModeKey(r)}.map(deliveryModeText).whereType<String>().join(', ');
  final places = {for (final r in runs) ?r.location}.toList();
  final provider = course.provider;
  final language = course.language;
  return [
    if (language != null) ('What language is the course taught in?', '${course.title} is delivered in $language.'),
    if (modes.isNotEmpty)
      (
        'What formats is it offered in?',
        places.isEmpty
            ? 'Scheduled runs are delivered ${modes.toLowerCase()}. Pick a date in the panel above to see what that '
                  'run includes.'
            : 'Scheduled runs are delivered ${modes.toLowerCase()}, in ${places.join(', ')}. Pick a date in the panel '
                  'above to see what that run includes.',
      ),
    (
      'Is this course certified by an official body?',
      provider == null
          ? 'It is ICR’s own course, and the certificate is issued by ICR. Every certificate carries a number anyone '
                'can check against the public register.'
          : provider.verified
          ? 'It is awarded by ${provider.name}, an institute ICR has verified. Your certificate carries their name.'
          : 'It is awarded by ${provider.name}. Your certificate carries their name.',
    ),
    (
      'How do I register?',
      runs.isNotEmpty
          ? 'Choose a date in the panel and enrol from there. You will need a professional account, which takes a '
                'minute to create.'
          : 'Choose a date in the panel when the next cohort is announced and enrol from there. You will need a '
                'professional account, which takes a minute to create.',
    ),
    if (course.prerequisites.isNotEmpty) ('Do I need anything before I start?', course.prerequisites.join(' · ')),
    if (course.cpdCredits > 0)
      ('Does it count toward CPD?', 'Completing it logs ${course.cpdCredits} CPD credits against your record.'),
  ];
}

/// What the enrolment includes, as facts rather than promises, in the website's order; the last line (who awards
/// the credential) is always there.
List<String> whatYouGet(Course course) {
  final modules = course.modules.length;
  final provider = course.provider;
  return [
    if (course.durationLabel != null) '${course.durationLabel} of teaching',
    if (modules > 0) modules == 1 ? '1 module of syllabus' : '$modules modules of syllabus',
    if (course.cpdCredits > 0) '${course.cpdCredits} CPD credits toward your record',
    if (course.language != null) 'Taught in ${course.language}',
    if (course.brochureUrl != null) 'A prospectus to take away',
    provider == null ? 'A certificate of completion from ICR' : 'A credential awarded by ${provider.name}',
  ];
}
