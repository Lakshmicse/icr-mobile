import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../core/api/api_client.dart';
import '../../core/api/api_error.dart';
import '../../core/config.dart';
import 'workspace_models.dart';
import 'workspace_repository.dart';
import 'workspace_rules.dart' show notEnrolledPath;

/// The learner's course page and class calendar on the ICR API (`learning.controller.ts`, the `me/courses/*` and
/// `me/classes` routes, and `POST /uploads`).
class ApiWorkspaceRepository implements WorkspaceRepository {
  ApiWorkspaceRepository({required this.api});

  final ApiClient api;

  Dio get _dio => api.dio;

  static String _seg(String s) => Uri.encodeComponent(s);

  /// The code the API names a refusal of the workspace with (`COURSE_NOT_ENROLLED_CODE`).
  static const notEnrolledCode = 'COURSE_NOT_ENROLLED';

  @override
  Future<CourseWorkspace> workspace(String code) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/learning/me/courses/${_seg(code)}');
      return CourseWorkspace.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      throw _refusal(e, code) ?? ApiError.from(e);
    }
  }

  /// The API's two 403s, read by their code (the sentence arrives in the reader's language): no place, with where
  /// the course's page is; or a place still waiting, with the API's sentence.
  ///
  /// The website also covers an API from before that code (30 Nov 2026), which answered both with a bare 403, by
  /// reading the member's own places (`holdsPlaceOn`). The app does not: dev.icr.org.in and icr.org.in have both run
  /// an API with the code since the 4 Dec 2026 deploy (`2c850bd4`).
  static WorkspaceRefusal? _refusal(DioException e, String code) {
    final response = e.response;
    if (response?.statusCode != 403) return null;
    final data = response!.data;
    final body = data is Map ? data : const {};
    if (body['code'] == notEnrolledCode) {
      final courseCode = body['courseCode'] is String ? body['courseCode'] as String : code;
      final path = body['coursePath'] is String ? body['coursePath'] as String : null;
      return WorkspaceRefusal.notEnrolled(notEnrolledPath(courseCode, path));
    }
    return WorkspaceRefusal.notConfirmed(ApiError.from(e).message);
  }

  @override
  Future<ModuleTally> markModule(String code, String moduleId, bool done) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/learning/me/courses/${_seg(code)}/modules/${_seg(moduleId)}',
        data: {'done': done},
      );
      return ModuleTally.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<List<MyAssignment>> assignments(String code) async {
    try {
      final res = await _dio.get<List<dynamic>>('/learning/me/courses/${_seg(code)}/assignments');
      return [
        for (final row in res.data ?? const [])
          if (row is Map) MyAssignment.fromJson(row.cast<String, dynamic>()),
      ];
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<UploadedWork> uploadWork(Uint8List bytes, String name) async {
    final mime = workMimeFor(name);
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(
        bytes,
        filename: name,
        contentType: mime == null ? null : DioMediaType.parse(mime),
      ),
    });
    try {
      final res = await _dio.post<Map<String, dynamic>>(
        '/uploads',
        data: form,
        queryParameters: {'purpose': 'learning-assignment'},
      );
      final data = res.data ?? const {};
      final url = (data['url'] as String?) ?? '';
      // The API hands back `/uploads/<stored name>`; a hand-in stores the name.
      final stored = url.split('/').where((s) => s.isNotEmpty).lastOrNull ?? url;
      return UploadedWork(
        uploadId: stored,
        name: (data['name'] as String?) ?? name,
        size: (data['size'] as num?)?.toInt() ?? bytes.length,
        mimeType: (data['mimeType'] as String?) ?? mime,
      );
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<AssignmentSubmission> handIn(String code, String assignmentId, {String? html, UploadedWork? file}) async {
    try {
      final res = await _dio.put<Map<String, dynamic>>(
        '/learning/me/courses/${_seg(code)}/assignments/${_seg(assignmentId)}',
        data: {
          if (html != null && html.isNotEmpty) 'text': html,
          if (file != null) ...{'uploadId': file.uploadId, 'fileName': file.name, 'fileSize': file.size},
        },
      );
      return AssignmentSubmission.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<Uint8List> fileBytes(String url) async {
    try {
      final res = await _dio.get<List<int>>(
        AppConfig.absoluteUrl(url, apiBase: _dio.options.baseUrl)!,
        options: Options(responseType: ResponseType.bytes),
      );
      return Uint8List.fromList(res.data ?? const []);
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<CourseSchedule> schedule(String code) async {
    try {
      final res = await _dio.get<Map<String, dynamic>>('/learning/me/courses/${_seg(code)}/attendance');
      return CourseSchedule.fromJson(res.data ?? const {});
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }

  @override
  Future<List<ClassEvent>> classes(DateTime from, DateTime to) async {
    try {
      final res = await _dio.get<List<dynamic>>(
        '/learning/me/classes',
        queryParameters: {'from': from.toUtc().toIso8601String(), 'to': to.toUtc().toIso8601String()},
      );
      return [
        for (final row in res.data ?? const [])
          if (row is Map) ClassEvent.fromJson(row.cast<String, dynamic>()),
      ];
    } on DioException catch (e) {
      throw ApiError.from(e);
    }
  }
}

/// The type a hand-in file is sent as, by its name: what the `learning-assignment` upload takes.
String? workMimeFor(String name) {
  final dot = name.lastIndexOf('.');
  return switch (dot < 0 ? '' : name.substring(dot + 1).toLowerCase()) {
    'pdf' => 'application/pdf',
    'png' => 'image/png',
    'jpg' || 'jpeg' => 'image/jpeg',
    'webp' => 'image/webp',
    _ => null,
  };
}
