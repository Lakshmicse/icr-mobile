import '../../feed/feed_models.dart';
import '../groups_controller.dart';

/// The places a member may post to, for the post box's "Post to … Group" (GROUPS.md §2.21): the chapters, councils
/// and member groups the website's box lists (`GET /forum/groups/mine`), and a member group's logo for the badge on
/// the writer's photo. The post box reads it from the context it is opened from (null: no "Group" row).
abstract class PostPlaces {
  /// The places (chapters, then councils, then member groups), kept five minutes and dropped on any membership
  /// change; none when they cannot be read.
  Future<List<FeedGroupRef>> load();

  /// A member group's logo (`GET /groups/:slug`, kept); null for a chapter, a council, or a group with none (the
  /// default logo art).
  Future<FeedPicture?> logoOf(FeedGroupRef place);
}

/// [PostPlaces] from the session's [GroupsController], which keeps them and drops them on a membership change.
/// Not a `Listenable`: the post box asks when it opens its panel.
class GroupPostPlaces implements PostPlaces {
  GroupPostPlaces(this.controller);

  final GroupsController controller;

  @override
  Future<List<FeedGroupRef>> load() => controller.places();

  @override
  Future<FeedPicture?> logoOf(FeedGroupRef place) async {
    if (place.kind != FeedGroupKind.group || place.slug.isEmpty) return null;
    return place.logo ?? await controller.logoOf(place.slug);
  }
}
