/// The pieces of My Network's landing (NETWORK.md D4, D5), drawn with the kit (`look/mn_kit.dart`) from plain values:
/// the "Invites received" block with up to three invitations, a suggestion card worked out from an [MnSuggestion],
/// the grid's foot (a page on its way, a failed page, the end), the skeleton while the first page is read, and the
/// empty state. The screen (`my_network_screen.dart`) reads the controller and hands these their values and actions.
///
/// Words: LinkedIn's where it has them ("Manage my network", "Invites received", "Remove `name` as a suggestion"),
/// else the website's `community.json` (`InvitationsPanel`, `PeopleYouMayKnow`), else the app's own, in sentence case
/// (the app-wide Title Case pass does not apply here, L3). The app's own: [mnNoSuggestionsTitle], [mnNoSuggestionsBody],
/// [mnLoadingSuggestions], [mnSignInTitle], [mnSignInBody].
library;

import 'package:flutter/material.dart';

import '../../../../core/util/time_ago.dart';
import '../../../timeline/look/li_icons.dart';
import '../../../timeline/look/li_look.dart';
import '../../connections/connection_models.dart';
import '../../connections/connection_words.dart' show acceptName, groupedCount, ignoreName, messageTo;
import '../look/mn_kit.dart';
import '../my_network_controller.dart' show MnTileState;
import '../my_network_words.dart';

// =====================================================================================================================
// Words
// =====================================================================================================================

/// The row over the invitations: LinkedIn's "Invites received" (n11), with the website's count when any wait
/// (`InvitationsPanel.invitesReceived`, "Invites received ({count})").
String mnInvitesReceivedTitle(int waiting) =>
    waiting > 0 ? '$mnInvitesReceived (${groupedCount(waiting)})' : mnInvitesReceived;

/// The invitations' failure (`InvitationsPanel.couldNotLoad`).
const mnCouldNotLoadInvitations = 'We could not load your invitations. Try again.';

/// The landing has nobody to suggest (the website draws nothing; the app says so, D4). The list's floor is everyone
/// else on ICR who is active and public (the API's MEMBER signal), so it is empty only when nobody is left to suggest:
/// it fills as more members join. Joining a chapter or council adds nobody new, and member groups never feed it (the
/// API's GROUP is a chapter or a council), so the sentence names neither.
const mnNoSuggestionsTitle = 'No one to suggest yet';
const mnNoSuggestionsBody = 'People you may know appear here as more members join ICR.';

/// What a screen reader says while the first page of suggestions is read.
const mnLoadingSuggestions = 'Loading people you may know';

/// No session's controller above the landing (the app shows no tab signed out, D19; kept for a screen shown alone).
const mnSignInTitle = 'Sign in to see your network';
const mnSignInBody = 'Your invitations, connections and people you may know are here once you are signed in.';

// =====================================================================================================================
// Numbers measured for the landing (the kit holds the rest)
// =====================================================================================================================

/// The landing's own lengths, measured on the private captures `n11`-`n17` (1080 x 2400 px, 2.625 px per dp; columns
/// read with `work/pxa.py col`), beside the kit's ([MnLook]):
///
/// | What | LinkedIn | Capture |
/// |---|---|---|
/// | Band between two blocks | 21 px (8 dp) of #E9E5DF ([MnLook.bandHeight]) | n11 y 896-916, n12 y 168-188, 1620-1640 |
/// | Band under "Invites received" | 42 px (16 dp) of #E9E5DF: the block's band and the next block's, stacked | n11 y 1037-1078 |
/// | "Invites received" row | 120 px (45.71 dp); the app's 43.34 dp at 16 sp (owner, 20 Dec 2026), the kit's section row ([MnSectionHeader]) | n11 y 917-1036 |
/// | Title row to first card | 0: the row ends where the cards' edge starts | n11 y 1079-1198, n12 y 1641-1760 |
/// | Under a grid's last row | 48 dp holding LinkedIn's 32 dp "Show all" (not built here, owner 3 Dec 2026); the app leaves [gridFoot] | n12 y 1494-1619 |
/// | Top bar | slides away going down (content right under the status bar), back going up | n12-n17 |
/// | Status bar shadow | none while the bar is away (rows under the status bar pure #FFFFFF, unlike Home's) | n12 x 540 y 50-89, n15 x 1060 y 40-119 |
abstract final class MnLandingLook {
  /// The band under the invitations block (n11): two of LinkedIn's 8 dp bands, stacked.
  static const invitesBand = 42 * LiLook.refPx;

  /// White under a grid's last row before the next band: the landing's side margin, so the grid sits in an even frame
  /// (LinkedIn's 48 dp held its "Show all", which the app does not build).
  static const gridFoot = MnLook.side;

  /// A card's height with a one-line name, a two-line headline, a reason and the pill (the kit's measured 255.62 dp),
  /// the skeleton's.
  static const cardHeight =
      MnLook.cardPhotoTop +
      MnLook.cardPhoto +
      MnLook.cardPad +
      MnLook.cardNameLine +
      MnLook.cardLineLine +
      MnLook.cardLinePitch +
      MnLook.cardPad +
      MnLook.reasonLine +
      MnLook.cardPad +
      MnLook.pill +
      MnLook.cardPad;
}

// =====================================================================================================================
// Invites received
// =====================================================================================================================

/// LinkedIn's "Invites received" row (n11: the title and the arrow, "Manage all invitations"), opening the Invitation
/// manager, and under it the first three received invitations as the website's landing lists them: photo, name,
/// headline, the shared connections (else when it came), the note, and the Ignore and Accept circles. An accepted
/// invitation stays where it was: "You and `name` are now connected" with Message. While the invitations are read the
/// row stands alone (the website draws nothing); a failed read says so under it, with Try again.
///
/// Keys: `mn-invites-received`, `mn-invitation-<id>`, `mn-invitation-ignore-<id>`, `mn-invitation-accept-<id>`,
/// `mn-invitation-message-<id>` (an accepted row's Message).
class MnInvitesBlock extends StatelessWidget {
  const MnInvitesBlock({
    super.key,
    required this.waiting,
    required this.rows,
    required this.onOpenManager,
    this.failed = false,
    this.onRetry,
    this.isBusy,
    this.onAccept,
    this.onIgnore,
    this.onOpenMember,
    this.onMessage,
    this.now,
  });

  /// Invitations waiting for an answer (the badge's number).
  final int waiting;

  /// The rows to draw (at most three, an accepted one kept).
  final List<ConnectionInvitation> rows;
  final VoidCallback onOpenManager;
  final bool failed;
  final VoidCallback? onRetry;
  final bool Function(String invitationId)? isBusy;
  final ValueChanged<ConnectionInvitation>? onAccept;
  final ValueChanged<ConnectionInvitation>? onIgnore;
  final ValueChanged<ConnectionPerson>? onOpenMember;
  final ValueChanged<ConnectionPerson>? onMessage;

  /// "Now", for when an invitation came; the clock when null.
  final DateTime? now;

  @override
  Widget build(BuildContext context) {
    final title = mnInvitesReceivedTitle(waiting);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MnSectionHeader(
          key: const ValueKey('mn-invites-received'),
          title: title,
          onTap: onOpenManager,
          semanticLabel: '$title, $mnManageAllInvitations',
        ),
        if (failed && rows.isEmpty)
          MnErrorRow(message: mnCouldNotLoadInvitations, onRetry: onRetry ?? () {}, retryLabel: mnTryAgain),
        for (final (i, invitation) in rows.indexed) _row(invitation, last: i == rows.length - 1),
      ],
    );
  }

  Widget _row(ConnectionInvitation invitation, {required bool last}) {
    final person = invitation.person;
    final name = person.fullName;
    final open = onOpenMember == null ? null : () => onOpenMember!(person);
    if (invitation.accepted) {
      return MnAcceptedRow(
        key: ValueKey('mn-invitation-${invitation.id}'),
        name: name,
        sentence: mnNowConnectedRow(name),
        photoUrl: person.avatarUrl,
        onMessage: onMessage == null ? null : () => onMessage!(person),
        messageSemanticLabel: messageTo(name),
        messageKey: ValueKey('mn-invitation-message-${invitation.id}'),
        onTap: open,
        divider: !last,
      );
    }
    final busy = isBusy?.call(invitation.id) ?? false;
    final line = person.line.trim();
    final sentAt = invitation.sentAt;
    final sub = invitation.mutualCount > 0
        ? mnMutualCount(invitation.mutualCount)
        : (sentAt == null ? null : timeAgo(sentAt, now: now));
    return MnPersonRow(
      key: ValueKey('mn-invitation-${invitation.id}'),
      name: name,
      headline: line.isEmpty ? null : line,
      subLine: sub,
      note: invitation.note,
      photoUrl: person.avatarUrl,
      onTap: open,
      divider: !last,
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          MnCircleButton(
            key: ValueKey('mn-invitation-ignore-${invitation.id}'),
            kind: MnCircleKind.ignore,
            semanticLabel: ignoreName(name),
            busy: busy,
            onTap: onIgnore == null ? null : () => onIgnore!(invitation),
          ),
          const SizedBox(width: MnLook.circleGap),
          MnCircleButton(
            key: ValueKey('mn-invitation-accept-${invitation.id}'),
            kind: MnCircleKind.accept,
            semanticLabel: acceptName(name),
            busy: busy,
            onTap: onAccept == null ? null : () => onAccept!(invitation),
          ),
        ],
      ),
    );
  }
}

// =====================================================================================================================
// A suggestion card
// =====================================================================================================================

/// The kit's card for [suggestion], as the website's tile works its words out: the headline (else the company unless
/// the reason names it), the reason line (a shared connection's face and "… is a mutual connection", a place's mark and
/// its bare name, a worded reason with its glyph, or nothing for someone simply on ICR), and the pill for [state]:
/// Connect (sends at once), Pending (asks to withdraw), Connected (a state). Key: `mn-card-<id>`.
Widget mnLandingCard({
  required MnSuggestion suggestion,
  required MnTileState state,
  bool busy = false,
  VoidCallback? onConnect,
  VoidCallback? onWithdraw,
  VoidCallback? onDismiss,
  VoidCallback? onOpen,
}) {
  final person = suggestion.person;
  final name = person.fullName;
  final why = suggestion.why;
  final mutual = why.kind == MnWhyKind.mutual;
  final place = why.kind == MnWhyKind.place;
  final (pill, onPill, pillSentence) = switch (state) {
    MnTileState.connect => (MnPillKind.connect, onConnect, mnConnectName(name)),
    MnTileState.pending => (MnPillKind.pending, onWithdraw, mnPendingName(name)),
    MnTileState.connected => (MnPillKind.connected, null, MnSuggestionCard.pillSentence(MnPillKind.connected, name)),
  };
  return MnSuggestionCard(
    key: ValueKey('mn-card-${suggestion.id}'),
    name: name,
    headline: suggestion.line,
    reason: why.text,
    reasonPhotoUrl: mutual ? why.face?.avatarUrl : null,
    reasonPhotoName: mutual ? why.face?.fullName : null,
    reasonMarkUrl: place ? why.imageUrl : null,
    reasonMarkName: place ? why.text : null,
    reasonGlyph: why.kind == MnWhyKind.reason ? mnReasonGlyph(why.signal) : null,
    photoUrl: person.avatarUrl,
    cover: person.coverImage,
    pill: pill,
    onPill: onPill,
    pillSemanticLabel: pillSentence,
    pillBusy: busy,
    onDismiss: onDismiss,
    dismissSemanticLabel: mnDismissName(name),
    onOpen: onOpen,
  );
}

/// The 16 dp glyph before a worded reason (the website draws one per reason; Home's people row gives Active the
/// clock): shared connections and an unnamed place the two people, a follow the follower, Active the clock.
LiGlyph? mnReasonGlyph(MnSignal signal) => switch (signal) {
  MnSignal.mutual || MnSignal.company || MnSignal.school || MnSignal.group => LiGlyph.connections,
  MnSignal.followsYou || MnSignal.youFollow => LiGlyph.followers,
  MnSignal.active => LiGlyph.clock,
  MnSignal.member => null,
};

// =====================================================================================================================
// A list's foot, the skeleton, the empty state
// =====================================================================================================================

/// The foot under a list of cards: LinkedIn's spinner while a next page is on its way ("Loading more people"), the
/// failure and Try again when it could not be had, else [MnLandingLook.gridFoot] of white ([end] null: nothing, for
/// a list with no cards drawn).
class MnGridFoot extends StatelessWidget {
  const MnGridFoot({super.key, required this.loading, required this.error, required this.onRetry, this.end = true});

  final bool loading;
  final bool error;
  final VoidCallback onRetry;

  /// Leave the white under the grid (a list with cards on screen).
  final bool end;

  @override
  Widget build(BuildContext context) {
    if (loading) {
      return Semantics(label: mnLoadingMore, child: const MnLoadingRow());
    }
    if (error) {
      return MnErrorRow(message: mnCouldNotLoad, onRetry: onRetry, retryLabel: mnTryAgain);
    }
    return SizedBox(height: end ? MnLandingLook.gridFoot : 1);
  }
}

/// Two rows of grey cards where People you may know will be, while its first page is read (as Home draws grey cards
/// while its first page is read). Key: `mn-landing-skeleton`.
class MnLandingSkeleton extends StatelessWidget {
  const MnLandingSkeleton({super.key, this.rows = 2});

  final int rows;

  @override
  Widget build(BuildContext context) => Semantics(
    label: mnLoadingSuggestions,
    child: ExcludeSemantics(
      child: Padding(
        key: const ValueKey('mn-landing-skeleton'),
        padding: const EdgeInsets.symmetric(horizontal: MnLook.side),
        child: Column(
          children: [
            for (var i = 0; i < rows; i++) ...[
              if (i > 0) const SizedBox(height: MnLook.cardGap),
              const MnCardRow(left: _SkeletonCard(), right: _SkeletonCard()),
            ],
            const SizedBox(height: MnLandingLook.gridFoot),
          ],
        ),
      ),
    ),
  );
}

/// A card's frame with grey where its cover, photo, words and pill go.
class _SkeletonCard extends StatelessWidget {
  const _SkeletonCard();

  static const _bar = LiLook.divider;
  static const _block = LiLook.fieldFill;

  @override
  Widget build(BuildContext context) {
    Widget bar(double widthFactor, double height) => FractionallySizedBox(
      widthFactor: widthFactor,
      child: Container(
        height: height,
        decoration: BoxDecoration(color: _bar, borderRadius: BorderRadius.circular(height / 2)),
      ),
    );
    const shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(MnLook.cardRadius)),
      side: BorderSide(color: MnLook.cardEdge, width: LiLook.hairline),
    );
    return Material(
      color: LiLook.white,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: SizedBox(
        height: MnLandingLook.cardHeight,
        child: Stack(
          children: [
            const Positioned(
              left: 0,
              top: 0,
              right: 0,
              height: MnLook.cardCover,
              child: ColoredBox(color: _block),
            ),
            Positioned(
              left: 0,
              right: 0,
              top: MnLook.cardPhotoTop,
              child: Center(
                child: Container(
                  width: MnLook.cardPhoto,
                  height: MnLook.cardPhoto,
                  decoration: BoxDecoration(
                    color: _bar,
                    shape: BoxShape.circle,
                    border: Border.all(color: LiLook.white, width: 2),
                  ),
                ),
              ),
            ),
            Positioned(
              left: MnLook.cardPad,
              right: MnLook.cardPad,
              top: MnLook.cardPhotoTop + MnLook.cardPhoto + MnLook.cardPad + 4,
              child: Column(
                children: [
                  bar(0.6, 12),
                  const SizedBox(height: 10),
                  bar(0.85, 10),
                  const SizedBox(height: 7),
                  bar(0.55, 10),
                ],
              ),
            ),
            Positioned(
              left: MnLook.cardPad,
              right: MnLook.cardPad,
              bottom: MnLook.cardPad + MnLook.pill + MnLook.cardPad + 3,
              child: bar(0.5, 8),
            ),
            Positioned(
              left: MnLook.cardPad,
              right: MnLook.cardPad,
              bottom: MnLook.cardPad,
              height: MnLook.pill,
              child: const DecoratedBox(
                decoration: ShapeDecoration(
                  shape: StadiumBorder(
                    side: BorderSide(color: _bar, width: LiLook.hairline),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Nobody to suggest: the groups' people picture, [mnNoSuggestionsTitle] and [mnNoSuggestionsBody], under the
/// "People you may know" title.
class MnNoSuggestions extends StatelessWidget {
  const MnNoSuggestions({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.only(bottom: 32),
    child: MnEmptyState(title: mnNoSuggestionsTitle, body: mnNoSuggestionsBody, top: 8),
  );
}
