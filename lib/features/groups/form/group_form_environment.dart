import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../feed/feed_models.dart';

/// A picture chosen on the phone: its bytes and its file's name.
@immutable
class GroupPictureFile {
  const GroupPictureFile({required this.bytes, required this.name});

  final Uint8List bytes;
  final String name;
}

/// Asks the phone for a picture; null when the member backs out.
typedef GroupPicturePicker = Future<GroupPictureFile?> Function();

/// Reads a picture the group already has back into its bytes (the editor redraws it); null when it cannot be read.
typedef GroupPictureLoader = Future<Uint8List?> Function(BuildContext context, FeedPicture picture);

/// What the create and edit form takes from outside the groups feature (GROUPS.md §8.2): the phone's picture chooser
/// (`FilePicker.pickFile(type: image)`) and a way to read the group's current cover or logo back for "Edit picture".
/// The app provides none of it, and the form uses the phone and the API; a test puts a
/// `Provider<GroupFormEnvironment>` above the screen that opens the form (`openGroupForm` reads it from there, as
/// `openPostComposer` reads `ComposerEnvironment`), so no platform chooser and no network is needed. The editor decodes
/// whatever comes back at most 2,400 px wide (`decodeEditSource`).
@immutable
class GroupFormEnvironment {
  const GroupFormEnvironment({this.pickPicture = pickGroupPicture, this.loadPicture = loadGroupPicture});

  final GroupPicturePicker pickPicture;
  final GroupPictureLoader loadPicture;
}

/// The phone's picture chooser (the system photo picker on Android and iOS). Its type is checked by the editor, which
/// takes PNG, JPEG and WebP only.
Future<GroupPictureFile?> pickGroupPicture() async {
  final file = await FilePicker.pickFile(type: FileType.image);
  if (file == null) return null;
  return GroupPictureFile(bytes: await file.readAsBytes(), name: file.name);
}

/// A group's picture as bytes: a bundled one (the demo) from the app's assets, an uploaded one through the app's API
/// client (as every other download), or straight from its address when no client is in reach.
Future<Uint8List?> loadGroupPicture(BuildContext context, FeedPicture picture) async {
  try {
    final asset = picture.asset;
    if (asset != null) {
      final data = await rootBundle.load(asset);
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    }
    final url = picture.url;
    if (url == null) return null;
    final api = context.read<ApiClient?>();
    if (api != null) {
      final res = await api.dio.get<List<int>>(url, options: Options(responseType: ResponseType.bytes));
      final bytes = res.data;
      return bytes == null ? null : Uint8List.fromList(bytes);
    }
    final data = await NetworkAssetBundle(Uri.parse(url)).load(url);
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  } catch (_) {
    return null;
  }
}
