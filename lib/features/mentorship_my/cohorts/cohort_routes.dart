import 'package:flutter/material.dart';

import '../../../core/util/screen_trail.dart';
import '../mentoring_links.dart';
import '../pairing_forms.dart' show SharePicker;
import 'cohort_composer.dart';
import 'cohort_manage.dart';
import 'cohort_models.dart';
import 'cohort_repository.dart';

export 'cohort_models.dart' show cohortManagePath, newCohortPath;

/// Opens the form for a new cohort (`/mentorship/mentor/programmes/new`, My Mentoring's "Open a Cohort"). Once saved,
/// the new cohort's own page takes the form's place, as the website goes on to it. Resolves when the member is back
/// where they started (after Cancel, or after leaving that page), so the caller can read its list again.
Future<void> openNewCohort(
  BuildContext context, {
  MentorshipLinks? links,
  CohortOrganiserRepository? repository,
  SharePicker? pickFile,
}) async {
  ScaffoldMessenger.maybeOf(context)?.hideCurrentSnackBar();
  Route<void>? landed;
  await Navigator.of(context).push<bool>(
    MaterialPageRoute<bool>(
      fullscreenDialog: true,
      builder: (_) => SitePlace(
        path: newCohortPath,
        child: CohortComposerScreen(
          repository: repository,
          onCreated: (form, slug) {
            final page = cohortManageRoute(slug, links: links, repository: repository, pickFile: pickFile);
            landed = page;
            Navigator.of(form).pushReplacement<void, bool>(page, result: true);
          },
        ),
      ),
    ),
  );
  final page = landed;
  if (page != null) await page.popped;
}

/// Opens the organiser's page of one cohort (`/mentorship/mentor/programmes/<slug>`, My Mentoring's "Manage").
/// Resolves when the member leaves it.
Future<void> openCohortManage(
  BuildContext context,
  String slug, {
  MentorshipLinks? links,
  CohortOrganiserRepository? repository,
  SharePicker? pickFile,
}) =>
    Navigator.of(context).push<void>(cohortManageRoute(slug, links: links, repository: repository, pickFile: pickFile));

/// The organiser's page of one cohort as a route, marked with its page of the website.
Route<void> cohortManageRoute(
  String slug, {
  MentorshipLinks? links,
  CohortOrganiserRepository? repository,
  SharePicker? pickFile,
}) => MaterialPageRoute<void>(
  builder: (_) => SitePlace(
    path: cohortManagePath(slug),
    child: CohortManageScreen(slug: slug, links: links, repository: repository, pickFile: pickFile),
  ),
);
