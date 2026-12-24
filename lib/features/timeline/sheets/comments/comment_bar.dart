import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../../core/auth/auth_controller.dart';
import '../../../account/widgets/photo_picker.dart' show editIfPicture;
import '../../../feed/feed_models.dart';
import '../../../feed/session_viewer.dart' show viewerOf;
import '../../../feed/widgets/feed_avatar.dart';
import '../../../forum/forum_models.dart' show ForumFile;
import '../../../forum/mentions/mention_controller.dart';
import '../../../forum/mentions/mention_widgets.dart' show MentionEscape;
import '../../look/li_icons.dart';
import '../../look/li_look.dart';
import '../../timeline_controller.dart';
import '../sheet_look.dart';
import '../sheet_shells.dart';
import 'comments_session.dart';

/// The foot of the comments sheet and the post page (spec §5.4, `comments-open.png`): a full-width 1 dp line, then
/// the reader's 32 dp photo at x 12.2 dp and LinkedIn's pill (x 52.2-399.2 dp, 44.2 dp tall, fully round, a 1 dp
/// #E8E8E8 border, no fill) holding "Add a comment..." in 14 sp 400 #666666, 4.2 dp above the bar's foot.
///
/// What the comment control allows (HOME_TIMELINE.md §1.10) decides what stands there: comments off, no box; a
/// Connections-only post the reader may not answer, LinkedIn's sentence in its place; a locked discussion, the
/// website's sentence. While the box has the focus or holds something it shows the photo button (the LinkedIn pass:
/// [CommentsSession.offersPhoto]) and Send inside the pill; `Replying to <name>` (or the edit being made) sits above
/// it with an X, and the "@" picker's people above that.
class CommentBar extends StatelessWidget {
  const CommentBar({super.key, required this.session, this.autofocus = false});

  final CommentsSession session;
  final bool autofocus;

  /// LinkedIn's sentence where a Connections-only post's box would be.
  static const connectionsOnly = 'Only connections can comment on this post. You can still react or share it.';

  /// The website's sentence under a locked discussion (`feed.ReplyComposer.thisDiscussionIsLockedSo`).
  static const locked = 'This discussion is locked, so it is not taking new replies.';

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<TimelineController>();
    final post = controller.postById(session.item.actionTarget.id) ?? session.item.actionTarget;
    final Widget? body;
    if (controller.canComment(session.item)) {
      // The box alone listens to the words and the focus (the rows above do not).
      body = ListenableBuilder(
        listenable: session.boxChanges,
        builder: (context, _) => _Box(session: session, autofocus: autofocus),
      );
    } else if (post.locked) {
      body = _Sentence(key: const ValueKey('comment-locked'), text: locked);
    } else if (post.commentScope == CommentScope.connections) {
      // The controller says no only once the author's relation is known to be no connection: while it is on its way,
      // failed or came back empty, the box stands and the API has the last word (HOME_TIMELINE §5.1). So the sentence
      // never reaches a reader who may be a connection, and a build never asks again: canComment's one read is
      // batched and not repeated after a failure (§1.15).
      body = _Sentence(key: const ValueKey('comment-connections-only'), text: connectionsOnly);
    } else {
      // Comments off (LinkedIn draws no box), or a post awaiting review.
      body = null;
    }
    if (body == null) return const SizedBox.shrink();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const ColoredBox(
          color: LiLook.divider,
          child: SizedBox(height: LiLook.hairline),
        ),
        body,
      ],
    );
  }
}

class _Sentence extends StatelessWidget {
  const _Sentence({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(LiLook.side, LiLook.side, LiLook.side, LiLook.side),
    child: Text(text, style: LiType.repliesNotice, textHeightBehavior: liParagraph),
  );
}

class _Box extends StatelessWidget {
  const _Box({required this.session, required this.autofocus});

  final CommentsSession session;
  final bool autofocus;

  Future<void> _send(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final error = await session.send();
    if (error != null) liToast(messenger, error);
  }

  Future<void> _photo(BuildContext context) async {
    final messenger = ScaffoldMessenger.maybeOf(context);
    final error = await session.attachPhoto(
      // The picture editor at the photo's own shape first (owner, 24 Dec 2026), as every picture the app uploads.
      edit: (file) async => !context.mounted
          ? null
          : editIfPicture(
              context,
              file,
              bytes: file.bytes,
              name: file.name,
              rebuild: (bytes, name) => ForumFile(bytes: bytes, name: name),
            ),
    );
    if (error != null) liToast(messenger, error);
  }

  @override
  Widget build(BuildContext context) {
    final viewer = viewerOf(Provider.of<AuthController?>(context)?.user);
    final target = session.replyingTo;
    final editing = session.editing;
    final active = session.focus.hasFocus || session.hasContent || session.uploading;
    final photo = session.photo;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Mentions(controller: session.mentions),
        if (target != null || editing != null)
          _Context(
            text: editing != null ? 'Editing your comment' : 'Replying to ${target!.author.name}',
            onClose: session.cancel,
          ),
        if (photo != null || session.uploading)
          _PhotoPreview(
            uploading: session.uploading,
            name: photo?.fileName ?? photo?.uploadId,
            onRemove: session.removePhoto,
          ),
        Padding(
          padding: const EdgeInsets.only(
            top: SheetLook.boxTop - LiLook.hairline,
            bottom: SheetLook.boxFoot,
            right: SheetLook.boxRight,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(
                  left: LiLook.commentPhotoLeft,
                  top: SheetLook.barPhotoTop - SheetLook.boxTop,
                ),
                child: FeedAvatar(photo: viewer.photo, initials: viewer.initials, size: LiLook.commentPhoto),
              ),
              const SizedBox(width: SheetLook.boxLeft - LiLook.commentPhotoLeft - LiLook.commentPhoto),
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: LiLook.commentBox),
                  child: DecoratedBox(
                    decoration: const ShapeDecoration(
                      shape: StadiumBorder(
                        side: BorderSide(color: LiLook.divider, width: LiLook.hairline),
                      ),
                    ),
                    child: Row(
                      children: [
                        const SizedBox(width: SheetLook.boxHintInset),
                        Expanded(
                          child: MentionEscape(
                            controller: session.mentions,
                            child: TextField(
                              key: const ValueKey('comment-box'),
                              controller: session.text,
                              focusNode: session.focus,
                              autofocus: autofocus,
                              enabled: !session.sending,
                              minLines: 1,
                              maxLines: 5,
                              style: LiType.commentInput,
                              cursorColor: LiLook.text,
                              keyboardType: TextInputType.multiline,
                              textCapitalization: TextCapitalization.sentences,
                              decoration: InputDecoration(
                                isCollapsed: true,
                                border: InputBorder.none,
                                hintText: target != null ? 'Add a reply...' : 'Add a comment...',
                                hintStyle: LiType.commentHint,
                                hintMaxLines: 1,
                                contentPadding: const EdgeInsets.symmetric(vertical: 12),
                              ),
                            ),
                          ),
                        ),
                        if (active) ...[
                          if (session.offersPhoto)
                            _RoundGlyph(
                              key: const ValueKey('comment-photo'),
                              glyph: LiGlyph.image,
                              label: 'Add a photo',
                              onTap: session.uploading || session.sending ? null : () => _photo(context),
                            ),
                          _RoundGlyph(
                            key: const ValueKey('comment-send'),
                            glyph: LiGlyph.send,
                            label: editing != null ? 'Save' : 'Post',
                            color: session.canSend ? LiLook.blue : LiLook.disabledText,
                            busy: session.sending,
                            onTap: session.canSend && !session.sending ? () => _send(context) : null,
                          ),
                          const SizedBox(width: 6),
                        ] else
                          const SizedBox(width: LiLook.side),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// A 40 dp round touch target with a 24 dp glyph, inside the pill.
class _RoundGlyph extends StatelessWidget {
  const _RoundGlyph({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.color = LiLook.secondary,
    this.busy = false,
  });

  final LiGlyph glyph;
  final String label;
  final VoidCallback? onTap;
  final Color color;
  final bool busy;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: onTap != null,
    label: label,
    excludeSemantics: true,
    child: InkResponse(
      onTap: onTap,
      radius: 20,
      child: SizedBox.square(
        dimension: 40,
        child: Center(
          child: busy
              ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
              : LiIcon(glyph, size: LiLook.menuIcon, color: color),
        ),
      ),
    ),
  );
}

/// "Replying to Asha Menon" / "Editing your comment" with an X, over the box at x 52.2 dp.
class _Context extends StatelessWidget {
  const _Context({required this.text, required this.onClose});

  final String text;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: SheetLook.boxLeft, right: 4, top: 6),
    child: Row(
      children: [
        Expanded(
          child: Text(
            text,
            key: const ValueKey('comment-context'),
            style: LiType.commentMeta,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        Semantics(
          button: true,
          label: 'Cancel',
          excludeSemantics: true,
          child: InkResponse(
            key: const ValueKey('comment-context-close'),
            onTap: onClose,
            radius: 16,
            child: const SizedBox.square(
              dimension: LiLook.cornerButton,
              child: Center(child: LiIcon(LiGlyph.close, size: LiLook.cornerGlyph)),
            ),
          ),
        ),
      ],
    ),
  );
}

/// The picture added to the comment: its name on a grey chip with an X, or a spinner while it uploads.
class _PhotoPreview extends StatelessWidget {
  const _PhotoPreview({required this.uploading, required this.name, required this.onRemove});

  final bool uploading;
  final String? name;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: SheetLook.boxLeft, right: SheetLook.boxRight, top: 8),
    child: Align(
      alignment: Alignment.centerLeft,
      child: DecoratedBox(
        decoration: BoxDecoration(color: LiLook.fieldFill, borderRadius: BorderRadius.circular(LiLook.chipRadius)),
        child: Padding(
          padding: const EdgeInsets.only(left: LiLook.chipPad),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const LiIcon(LiGlyph.image, size: 20),
              const SizedBox(width: 6),
              Flexible(
                child: Text(
                  uploading ? 'Adding your photo…' : (name ?? 'Photo'),
                  key: const ValueKey('comment-photo-name'),
                  style: LiType.commentMeta,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (uploading)
                const Padding(
                  padding: EdgeInsets.all(8),
                  child: SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                )
              else
                Semantics(
                  button: true,
                  label: 'Remove photo',
                  excludeSemantics: true,
                  child: InkResponse(
                    key: const ValueKey('comment-photo-remove'),
                    onTap: onRemove,
                    radius: 16,
                    child: const SizedBox.square(
                      dimension: LiLook.cornerButton,
                      child: Center(child: LiIcon(LiGlyph.close, size: LiLook.cornerGlyph)),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// The people the "@" being typed may mean, above the box, in LinkedIn's type: a 40 dp photo at x 16, the name in
/// 14 sp 600 and the headline in 12 sp 400 #666666; "Searching people…" or "No one found." while there are none.
class _Mentions extends StatelessWidget {
  const _Mentions({required this.controller});

  final MentionController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      if (!controller.open) return const SizedBox.shrink();
      final people = controller.results;
      final Widget body;
      if (people.isNotEmpty) {
        body = ListView(
          key: const ValueKey('mention-suggestions'),
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          children: [
            for (final person in people)
              Semantics(
                button: true,
                label: 'Tag ${person.name}',
                excludeSemantics: true,
                child: InkWell(
                  key: ValueKey('mention-option:${person.id}'),
                  onTap: () => controller.pick(person),
                  child: SizedBox(
                    height: 56,
                    child: Row(
                      children: [
                        const SizedBox(width: LiLook.moduleLeft),
                        FeedAvatar(
                          photo: person.author.photo,
                          initials: person.author.initials,
                          size: LiLook.composerPhoto,
                        ),
                        const SizedBox(width: LiLook.moduleRowPad),
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                person.name,
                                style: LiType.commentName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (person.author.headline != null)
                                Text(
                                  person.author.headline!,
                                  style: LiType.commentHeadline,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(width: LiLook.moduleRight),
                      ],
                    ),
                  ),
                ),
              ),
          ],
        );
      } else {
        final searching = controller.loading || controller.resultsFor == null;
        body = Padding(
          padding: const EdgeInsets.all(LiLook.moduleLeft),
          child: Text(
            searching
                ? 'Searching people…'
                : controller.failed
                ? 'Unable to search people. Try again.'
                : (controller.query?.search.length ?? 0) < 2
                ? 'Type a name to tag someone.'
                : 'No one found.',
            key: const ValueKey('mention-note'),
            style: LiType.commentHint,
          ),
        );
      }
      // Taps in the list belong to the field's own region, so the field keeps the focus and the keyboard stays.
      return TextFieldTapRegion(
        child: ConstrainedBox(
          key: const ValueKey('mention-panel'),
          constraints: const BoxConstraints(maxHeight: 200),
          child: Material(color: LiLook.white, child: body),
        ),
      );
    },
  );
}
