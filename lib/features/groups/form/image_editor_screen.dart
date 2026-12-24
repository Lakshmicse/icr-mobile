import 'dart:typed_data';

import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../picture_editor/picture_editor_screen.dart';
import '../../picture_editor/picture_frame.dart';
import '../data/group_models.dart';
import '../groups_scope.dart';
import 'group_form_environment.dart';

/// The frame a group's picture is edited in (GROUPS.md §2.19): its 4:1 cover, at most 1,776 px wide, or its square
/// logo, at most 1,024 px.
PictureFrame groupPictureFrame(GroupPicturePurpose purpose) =>
    purpose == GroupPicturePurpose.cover ? PictureFrame.groupCover : PictureFrame.logo;

/// The picture editor ([PictureEditorScreen], shared with every other upload since 24 Dec 2026) for a group's cover or
/// logo: opened inside the groups' scope, with "Change photo" through the [GroupFormEnvironment] above [context] (the
/// form provides its own). The PNG to upload, or null when the member backs out.
Future<Uint8List?> openGroupPictureEditor(
  BuildContext context, {
  required Uint8List source,
  required String fileName,
  required GroupPicturePurpose purpose,
}) {
  final environment = context.read<GroupFormEnvironment?>() ?? const GroupFormEnvironment();
  return GroupsScope.push<Uint8List>(
    context,
    (_) => GroupPictureEditorScreen(source: source, fileName: fileName, purpose: purpose, environment: environment),
    fullscreenDialog: true,
  );
}

/// The editor's page for a group's picture: the shared editor in the group's frame.
class GroupPictureEditorScreen extends StatelessWidget {
  const GroupPictureEditorScreen({
    super.key,
    required this.source,
    required this.fileName,
    required this.purpose,
    this.environment = const GroupFormEnvironment(),
  });

  final Uint8List source;
  final String fileName;
  final GroupPicturePurpose purpose;
  final GroupFormEnvironment environment;

  @override
  Widget build(BuildContext context) => PictureEditorScreen(
    source: source,
    fileName: fileName,
    frame: groupPictureFrame(purpose),
    pickAnother: () async => (await environment.pickPicture())?.bytes,
  );
}
