import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../account/account_repository.dart';
import '../account/widgets/account_session.dart' show accountRepositoryOf, maybeAuth;
import '../jobs/jobs_controller.dart';
import '../jobs/jobs_navigation.dart';
import 'hire_dashboard_screen.dart';
import 'hire_repository.dart';
import 'my_interviews_screen.dart';

/// The two Hire pages as the app's shell opens them: the Jobs area's employer source and links (the
/// `JobsController` the shell holds above its tabs), with the Hire source made beside it.
///
///     myInterviewsPage(shell, navigation: appJobsNavigation(shell));
Widget myInterviewsPage(BuildContext shell, {required JobsNavigation navigation, VoidCallback? onBack}) {
  final jobs = shell.read<JobsController>();
  return MyInterviewsScreen(
    repository: hireRepositoryFor(jobs.hiring),
    hiring: jobs.hiring,
    links: jobs.links,
    navigation: navigation,
    onBack: onBack,
    switchTo: _switchInPlace(shell),
  );
}

/// The Hire dashboard (`/dashboard/hire`), as [myInterviewsPage].
Widget hireDashboardPage(BuildContext shell, {required JobsNavigation navigation, VoidCallback? onBack}) {
  final jobs = shell.read<JobsController>();
  return HireDashboardScreen(
    repository: hireRepositoryFor(jobs.hiring),
    hiring: jobs.hiring,
    links: jobs.links,
    navigation: navigation,
    onBack: onBack,
    switchTo: _switchInPlace(shell),
  );
}

/// The website's switch on `NoAccess` (`useSwitchCompany`): the session moves to the company and the page stays,
/// opening as that company — the account's switch with its fresh session adopted, as the requirement form's and My
/// Companies' are. Both are read now: they sit above the shell, which the switch builds again. Null where there is no
/// session to switch (a page shown on its own), and the pages then open My Companies.
Future<void> Function(String companyId)? _switchInPlace(BuildContext shell) {
  final auth = maybeAuth(shell);
  if (auth == null) return null;
  final AccountRepository accounts;
  try {
    accounts = accountRepositoryOf(shell);
  } on ProviderNotFoundException {
    return null;
  }
  return (companyId) async {
    final tokens = await accounts.switchCompany(companyId);
    await auth.adoptSession(accessToken: tokens.accessToken, refreshToken: tokens.refreshToken, user: tokens.user);
  };
}

/// Opens My Interviews over whatever is showing (`/manage/interviews` from a link or a notice).
Future<void> openMyInterviews(BuildContext shell, {required JobsNavigation navigation}) =>
    Navigator.of(shell).push<void>(MaterialPageRoute(builder: (_) => myInterviewsPage(shell, navigation: navigation)));

/// Opens the Hire dashboard over whatever is showing (`/dashboard/hire` from a link).
Future<void> openHireDashboard(BuildContext shell, {required JobsNavigation navigation}) =>
    Navigator.of(shell).push<void>(MaterialPageRoute(builder: (_) => hireDashboardPage(shell, navigation: navigation)));
