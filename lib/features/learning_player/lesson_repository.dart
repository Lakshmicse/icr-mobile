import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../core/api/api_client.dart';
import '../../core/config.dart';
import '../learning/learning_models.dart' show CourseReviews;
import 'api_lesson_repository.dart';
import 'demo_lesson_repository.dart';
import 'lesson_models.dart';

/// Where the lesson player reads and writes. The API's refusals come back as [LessonLocked] (a lesson that will
/// not open), [CourseNotEnrolled] (no confirmed place, from [workspace]) and [PreviewRateLimited] (429 on
/// [preview]); anything else as the app's `ApiError`.
abstract class LessonRepository {
  /// The learner's course: `GET /learning/me/courses/:code`.
  Future<LessonWorkspace> workspace(String code);

  /// A pass for one lesson of a course the learner is on: `POST /learning/me/lessons/:id/playback`.
  Future<LessonPlayback> playback(String lessonId);

  /// A pass for a free preview, anyone may ask: `POST /learning/courses/:code/lessons/:id/preview`.
  Future<LessonPlayback> preview(String code, String lessonId);

  /// One heartbeat: `PUT /learning/me/lessons/:id/progress`.
  Future<ProgressResult> saveProgress(String lessonId, ProgressBeat beat);

  /// Mark a notes lesson done: `POST /learning/me/lessons/:id/complete`.
  Future<ProgressResult> complete(String lessonId);

  /// One attempt at a quiz: `POST /learning/me/lessons/:id/quiz`, the answers in question order.
  Future<QuizResult> submitQuiz(String lessonId, Map<String, List<int>> answers);

  /// A notes lesson's PDF, from its pass-carrying address.
  Future<Uint8List> documentBytes(LessonDocument doc);

  /// A lesson's stored file, through the uploads door with the learner's sign-in.
  Future<Uint8List> resourceBytes(LessonResource resource);

  /// The course's reviews: `GET /learning/courses/:code/reviews?page=1&limit=20`.
  Future<CourseReviews> reviews(String code);
}

/// The player's source for a screen that was not handed one: the API, or the bundled sample course under
/// `FEED_SOURCE=demo` (as `learning_hub/hub_factory.dart` does).
LessonRepository lessonRepositoryFor(BuildContext context) =>
    AppConfig.demo ? DemoLessonRepository() : ApiLessonRepository(api: context.read<ApiClient>());
