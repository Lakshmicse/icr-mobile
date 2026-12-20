import 'package:flutter/material.dart';

import '../../core/config.dart';
import '../../core/util/links.dart' show openUrl;
import '../learning_hub/learning_doors.dart' show pushLearningPage;
import 'lesson_models.dart';
import 'lesson_player_screen.dart';
import 'lesson_repository.dart';
import 'lesson_rules.dart';
import 'lesson_words.dart';

export 'lesson_rules.dart' show lessonPath, continueLabel;

/// Opens the lesson player on [lessonId] of course [code], as a Learning page. With [replace] the page it was opened
/// from leaves the history (a course address that only leads on to its lesson, as the website's workspace page
/// redirects), so Back goes where that page would have.
Future<void> openLessonPlayer(
  BuildContext context, {
  required String code,
  required String lessonId,
  bool replace = false,
  LessonRepository? repository,
  LessonWorkspace? workspace,
  ReviewsBuilder? reviewsBuilder,
}) {
  final from = replace ? ModalRoute.of(context) : null;
  final pushed = pushLearningPage<void>(
    context,
    (route, onBack) => LessonPlayerScreen(
      code: code,
      lessonId: lessonId,
      onBack: onBack,
      repository: repository,
      workspace: workspace,
      reviewsBuilder: reviewsBuilder,
    ),
  );
  if (from != null && !from.isFirst && from.isActive) from.navigator?.removeRoute(from);
  return pushed;
}

/// A recorded course's door (`/learning/courses/<code>` for a course with lessons): reads the course and opens the
/// lesson to continue (where the learner stopped, else the first). A course with no lessons says so; a member with no
/// place on it is sent to the course's page; a course that will not open says that.
Future<void> openRecordedCourse(
  BuildContext context,
  String code, {
  LessonRepository? repository,
  bool replace = false,
  LessonOpener open = openUrl,
}) async {
  final repo = repository ?? lessonRepositoryFor(context);
  final messenger = ScaffoldMessenger.maybeOf(context);
  void say(String text) => messenger
    ?..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(text)));
  final LessonWorkspace workspace;
  try {
    workspace = await repo.workspace(code);
  } on CourseNotEnrolled {
    if (context.mounted) await open(context, AppConfig.sitePage(coursePagePath(code)));
    return;
  } catch (_) {
    say(LessonWords.couldNotOpenCourse);
    return;
  }
  final lessonId = resumeLessonId(workspace);
  if (lessonId == null) {
    say(LessonWords.noLessonsYet);
    return;
  }
  if (!context.mounted) return;
  await openLessonPlayer(
    context,
    code: code,
    lessonId: lessonId,
    replace: replace,
    repository: repo,
    workspace: workspace,
  );
}
