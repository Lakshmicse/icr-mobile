import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/config.dart';
import 'api_work_email_repository.dart';
import 'demo_work_email_repository.dart';
import 'work_email_repository.dart';

final _apiRepositories = Expando<ApiWorkEmailRepository>('workEmail');
DemoWorkEmailRepository? _demo;

/// The work-email source the quote sheet and the requirement composer use when none is passed: one provided above
/// (`Provider<WorkEmailRepository>`), else the design's sample in a demo build, else one per signed-in API client.
///
/// With no API client above at all it falls back to a fresh sample. The app always provides an [ApiClient], so that
/// step never runs on a phone: it is what widget tests reach when they pump a screen with no client, and keeps them
/// sending with a name and a number filled in.
WorkEmailRepository workEmailRepositoryOf(BuildContext context) {
  final provided = Provider.of<WorkEmailRepository?>(context, listen: false);
  if (provided != null) return provided;
  if (AppConfig.demo) return _demo ??= DemoWorkEmailRepository();
  final api = Provider.of<ApiClient?>(context, listen: false);
  if (api != null) return _apiRepositories[api] ??= ApiWorkEmailRepository(api: api);
  return DemoWorkEmailRepository();
}
