import 'dart:typed_data';

import 'workspace_models.dart';

/// What the learner's course page and class calendar read and write. The API's (`ApiWorkspaceRepository`), the
/// demo's (`DemoWorkspaceRepository`), or a test's.
abstract class WorkspaceRepository {
  /// `GET /learning/me/courses/:codeOrId`. Throws a [WorkspaceRefusal] for the API's two 403s.
  Future<CourseWorkspace> workspace(String code);

  /// `PUT /learning/me/courses/:codeOrId/modules/:moduleId { done }`.
  Future<ModuleTally> markModule(String code, String moduleId, bool done);

  /// `GET /learning/me/courses/:codeOrId/assignments`, by due date then created.
  Future<List<MyAssignment>> assignments(String code);

  /// `POST /uploads?purpose=learning-assignment`.
  Future<UploadedWork> uploadWork(Uint8List bytes, String name);

  /// `PUT /learning/me/courses/:codeOrId/assignments/:assignmentId { text?, uploadId?, fileName?, fileSize? }`.
  Future<AssignmentSubmission> handIn(String code, String assignmentId, {String? html, UploadedWork? file});

  /// A stored file's bytes, read with the member's session (`GET /uploads/<name>`).
  Future<Uint8List> fileBytes(String url);

  /// `GET /learning/me/courses/:codeOrId/attendance`.
  Future<CourseSchedule> schedule(String code);

  /// `GET /learning/me/classes?from&to`, every class of every course in the span.
  Future<List<ClassEvent>> classes(DateTime from, DateTime to);
}
