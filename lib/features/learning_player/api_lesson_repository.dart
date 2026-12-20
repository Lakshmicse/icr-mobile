import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/config.dart';
import '../feed/feed_models.dart' show FeedPicture;
import '../learning/learning_models.dart' show CourseReview, CourseReviews;
import 'lesson_models.dart';
import 'lesson_repository.dart';

/// The lesson player on the ICR API (website: `features/learning/lessons.ts`). Every path segment is encoded.
class ApiLessonRepository implements LessonRepository {
  ApiLessonRepository({required this.api});

  final ApiClient api;

  /// How many reviews the Reviews tab reads, as the course sheet does.
  static const reviewsPerPage = 20;

  /// The app's own stream mode: the API then hands back the CloudFront cookies the player must send itself.
  static const _app = {'client': 'app'};

  String _e(String s) => Uri.encodeComponent(s);
  String _lesson(String id, String leaf) => '/learning/me/lessons/${_e(id)}/$leaf';

  /// A root-relative address (`/uploads/x`, `/api/v1/learning/lesson-documents/…`) on the API's own origin.
  String _absolute(String path) => AppConfig.absoluteUrl(path, apiBase: api.dio.options.baseUrl) ?? path;

  @override
  Future<LessonWorkspace> workspace(String code) async {
    try {
      final res = await api.dio.get<Map<String, dynamic>>('/learning/me/courses/${_e(code)}');
      return LessonWorkspace.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      // No place, or a cancelled one (COURSE_NOT_ENROLLED), or one still waiting (a bare 403): the course page is
      // where that is put right.
      if (e.response?.statusCode == 403) {
        final body = _body(e);
        throw CourseNotEnrolled(body['courseCode'] is String ? body['courseCode'] as String : code);
      }
      throw ApiError.from(e);
    }
  }

  @override
  Future<LessonPlayback> playback(String lessonId) =>
      _playback(() => api.dio.post<Map<String, dynamic>>(_lesson(lessonId, 'playback'), data: _app));

  @override
  Future<LessonPlayback> preview(String code, String lessonId) => _playback(
    () =>
        api.dio.post<Map<String, dynamic>>('/learning/courses/${_e(code)}/lessons/${_e(lessonId)}/preview', data: _app),
    preview: true,
  );

  Future<LessonPlayback> _playback(
    Future<Response<Map<String, dynamic>>> Function() call, {
    bool preview = false,
  }) async {
    try {
      final res = await call();
      return LessonPlayback.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      final body = _body(e);
      if (body['code'] == 'LESSON_LOCKED') throw LessonLocked.fromBody(body);
      if (preview && e.response?.statusCode == 429) throw const PreviewRateLimited();
      throw ApiError.from(e);
    }
  }

  @override
  Future<ProgressResult> saveProgress(String lessonId, ProgressBeat beat) async {
    final res = await _send(
      () => api.dio.put<Map<String, dynamic>>(_lesson(lessonId, 'progress'), data: beat.toJson()),
    );
    return ProgressResult.fromJson(res);
  }

  @override
  Future<ProgressResult> complete(String lessonId) async {
    final res = await _send(() => api.dio.post<Map<String, dynamic>>(_lesson(lessonId, 'complete')));
    return ProgressResult.fromJson(res);
  }

  @override
  Future<QuizResult> submitQuiz(String lessonId, Map<String, List<int>> answers) async {
    final res = await _send(
      () => api.dio.post<Map<String, dynamic>>(
        _lesson(lessonId, 'quiz'),
        data: {
          'answers': [
            for (final e in answers.entries) {'questionId': e.key, 'selected': e.value},
          ],
        },
      ),
    );
    return QuizResult.fromJson(res);
  }

  @override
  Future<Uint8List> documentBytes(LessonDocument doc) => _bytes(doc.url);

  @override
  Future<Uint8List> resourceBytes(LessonResource resource) => _bytes(resource.url);

  Future<Uint8List> _bytes(String path) async {
    try {
      final res = await api.dio.get<List<int>>(_absolute(path), options: Options(responseType: ResponseType.bytes));
      return Uint8List.fromList(res.data ?? const []);
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<CourseReviews> reviews(String code) async {
    final res = await _send(
      () => api.dio.get<Map<String, dynamic>>(
        '/learning/courses/${_e(code)}/reviews',
        queryParameters: {'page': 1, 'limit': reviewsPerPage},
      ),
    );
    final rows = [
      for (final r in (res['data'] as List? ?? const []))
        if (r is Map) r.cast<String, dynamic>(),
    ];
    final meta = res['meta'] is Map ? (res['meta'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return CourseReviews(
      total: (meta['total'] as num?)?.toInt() ?? rows.length,
      items: [
        for (final r in rows)
          if ((r['body'] as String? ?? '').trim().isNotEmpty) _review(r),
      ],
    );
  }

  CourseReview _review(Map<String, dynamic> r) {
    final author = r['author'] is Map ? (r['author'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    final role = r['roleLabel'];
    final photo = AppConfig.absoluteUrl(author['avatarUrl'] as String?, apiBase: api.dio.options.baseUrl);
    return CourseReview(
      id: r['id'] as String? ?? '',
      body: (r['body'] as String? ?? '').trim(),
      author: author['name'] as String? ?? 'An ICR member',
      role: role is String && role.trim().isNotEmpty ? role : null,
      photo: photo == null ? null : FeedPicture.network(photo),
      rating: (r['rating'] as num?)?.toInt(),
    );
  }

  Future<Map<String, dynamic>> _send(Future<Response<Map<String, dynamic>>> Function() call) async {
    try {
      return (await call()).data ?? const {};
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  static Map<String, dynamic> _body(DioException e) {
    final data = e.response?.data;
    return data is Map ? data.cast<String, dynamic>() : const {};
  }
}
