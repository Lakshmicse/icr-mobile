import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_error.dart';
import '../../../core/util/links.dart' show showMessage;
import '../../mentor_desk/offerings/offerings_controller.dart';
import '../../mentor_desk/offerings/offerings_repository.dart';
import '../../mentor_desk/offerings/session_sheets.dart' show showSessionSheet;

/// "Open Session" on a group session the member hosts: the host's own sheet (its days, the roster, Record Attendance,
/// Edit, Cancel), as Offerings opens it. Reads the session first; a failed read says the API's sentence. [api] is the
/// client to read with, the one provided above the app when null.
Future<void> openHostedGroupSession(BuildContext context, String groupSessionId, {ApiClient? api}) async {
  final repository = OfferingsRepository(api: api ?? context.read<ApiClient>());
  try {
    final session = await repository.session(groupSessionId);
    if (!context.mounted) return;
    final controller = OfferingsController(repository);
    try {
      await showSessionSheet(context, controller, session);
    } finally {
      controller.dispose();
    }
  } catch (e) {
    if (context.mounted) showMessage(context, ApiError.from(e).message);
  }
}
