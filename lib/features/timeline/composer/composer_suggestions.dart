import 'package:flutter/material.dart';

import '../../feed/widgets/feed_avatar.dart';
import '../../forum/mentions/mention_controller.dart';
import '../look/li_look.dart';
import 'composer_rules.dart';
import 'post_box.dart';

/// The lists the words open as they are typed, docked over the foot of the post box (above the keyboard, where the
/// caret's line is in view): the people an "@" may mean (`GET /members/mentionable`, through the forum's
/// [MentionController]) and the tags a "#" may mean (the reader's followed and trending hashtags, six at most). Taps
/// in the list keep the words' focus, so the keyboard stays up.
class ComposerSuggestions extends StatelessWidget {
  const ComposerSuggestions({super.key, required this.box});

  final PostBox box;

  /// The list scrolls past this height (about four rows).
  static const maxHeight = 236.0;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([box, box.mentions]),
      builder: (context, _) {
        final mentions = box.mentions;
        Widget? body;
        if (mentions.open) {
          body = _people(mentions);
        } else {
          final tags = box.hashtagChoicesNow;
          if (tags.isNotEmpty) body = _tags(tags);
        }
        if (body == null) return const SizedBox.shrink();
        return TextFieldTapRegion(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              color: LiLook.white,
              border: Border(
                top: BorderSide(color: LiLook.divider, width: LiLook.hairline),
              ),
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: maxHeight),
              child: Material(type: MaterialType.transparency, child: body),
            ),
          ),
        );
      },
    );
  }

  Widget _people(MentionController mentions) {
    final results = mentions.results;
    if (results.isNotEmpty) {
      return ListView(
        key: const ValueKey('composer-mentions'),
        padding: EdgeInsets.zero,
        shrinkWrap: true,
        children: [
          for (final person in results)
            Semantics(
              button: true,
              label: 'Tag ${person.author.name}',
              excludeSemantics: true,
              child: InkWell(
                key: ValueKey('composer-mention:${person.id}'),
                onTap: () => mentions.pick(person),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: LiLook.side, vertical: 8),
                  child: Row(
                    children: [
                      FeedAvatar(
                        photo: person.author.photo,
                        initials: person.author.initials,
                        size: LiLook.composerPhoto,
                      ),
                      const SizedBox(width: LiLook.avatarGap),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              person.author.name,
                              style: LiType.commentName,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (person.headline != null)
                              Text(
                                person.headline!,
                                style: LiType.commentHeadline,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      );
    }
    final String note;
    if (mentions.loading || mentions.resultsFor == null) {
      note = ComposerWords.searchingPeople;
    } else if (mentions.failed) {
      note = ComposerWords.searchFailed;
    } else if ((mentions.query?.search.length ?? 0) < 2) {
      note = ComposerWords.typeAName;
    } else {
      note = ComposerWords.noOneFound;
    }
    return Padding(
      key: const ValueKey('composer-mentions-note'),
      padding: const EdgeInsets.symmetric(horizontal: LiLook.side, vertical: 14),
      child: Text(note, style: LiType.commentHint),
    );
  }

  Widget _tags(List<String> tags) => ListView(
    key: const ValueKey('composer-hashtags'),
    padding: EdgeInsets.zero,
    shrinkWrap: true,
    children: [
      for (final tag in tags)
        Semantics(
          button: true,
          label: '#$tag',
          excludeSemantics: true,
          child: InkWell(
            key: ValueKey('composer-hashtag:$tag'),
            onTap: () => box.pickHashtag(tag),
            child: SizedBox(
              height: LiLook.menuRow,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: LiLook.side),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Text('#$tag', style: LiType.pill),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}
