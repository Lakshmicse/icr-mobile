import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/util/app_actions.dart';
import '../../../core/widgets/workspace_embed.dart';
import '../../notifications/notifications_bell.dart';
import '../../notifications/unread_counts.dart';
import '../../timeline/look/li_icons.dart';
import '../../timeline/look/li_look.dart';
import '../feed_models.dart';
import 'feed_avatar.dart';

/// The bar over Home, Learning and Mentorship, drawn as LinkedIn's Android top bar (spec §1.2) with ICR's bell kept,
/// since ICR's bottom bar has no Notifications tab (HOME_TIMELINE.md §1.4):
/// `[me 60.2][search pill, flexible][3.8][post 44.2][messages 44.2][bell 44.2][8]`, 44 dp (116 px) of white with no
/// divider and no shadow. Everything left of the pill, and the spacing of the buttons, is LinkedIn's to the pixel; the
/// bell's slot makes the pill 44.2 dp narrower than LinkedIn's.
///
/// The three actions default to the app-level [AppActions] (the shell fills them in), so every tab shows the same bar
/// with no callback passed down. On Home the bar floats: it is the `title` of a floating `SliverAppBar`
/// (`toolbarHeight: HomeHeader.height`, `titleSpacing: 0`, no elevation, no surface tint), and [LiStatusShadow] sits
/// under the status bar while it is scrolled away. It sizes itself to [height] and the width it is given.
class HomeHeader extends StatelessWidget {
  const HomeHeader({
    super.key,
    required this.photo,
    required this.initials,
    required this.unread,
    required this.onAvatarTap,
    required this.onBellTap,
    this.onSearchTap,
    this.onCompose,
    this.onMessages,
    this.searchController,
    this.onSearch,
  });

  /// LinkedIn's 44 dp bar, as Android draws it at 420 dpi (116 px).
  static const height = LiLook.topBar;

  final FeedPicture? photo;
  final String initials;
  final int unread;
  final VoidCallback onAvatarTap;
  final VoidCallback onBellTap;

  /// Defaults to [AppActions.openSearch].
  final VoidCallback? onSearchTap;

  /// "+": defaults to [AppActions.composePost].
  final VoidCallback? onCompose;

  /// Defaults to [AppActions.openMessages].
  final VoidCallback? onMessages;

  /// Ignored: kept so the screens that still pass them compile. The search field is a button now; a tap opens
  /// the global search, where the typing happens.
  final TextEditingController? searchController;
  final ValueChanged<String>? onSearch;

  @override
  Widget build(BuildContext context) {
    final search = _SearchPill(onTap: onSearchTap ?? () => AppActions.openSearch?.call(context));
    // Inside a workspace's tab the workspace's bar has the back arrow and the bell: the search stays, in the same
    // height the screens leave for this bar.
    if (WorkspaceEmbed.of(context)) {
      return Material(
        color: LiLook.white,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: LiLook.side),
            child: Center(child: search),
          ),
        ),
      );
    }
    return Material(
      color: LiLook.white,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            Semantics(
              button: true,
              label: 'Your account',
              // The photo's initials are not read out after the name of the button.
              excludeSemantics: true,
              child: GestureDetector(
                key: const ValueKey('home-avatar'),
                behavior: HitTestBehavior.opaque,
                onTap: onAvatarTap,
                child: SizedBox(
                  width: LiLook.meButton,
                  height: height,
                  child: Center(
                    child: _AccountAvatar(photo: photo, initials: initials),
                  ),
                ),
              ),
            ),
            Expanded(child: search),
            const SizedBox(width: LiLook.pillGap),
            _BarButton(
              key: const ValueKey('home-compose'),
              label: 'Start a post',
              glyph: LiGlyph.create,
              onTap: onCompose ?? () => AppActions.composePost?.call(context),
            ),
            _BarButton(
              key: const ValueKey('home-messages'),
              label: 'Messages',
              glyph: LiGlyph.messaging,
              dot: messagesUnread(context) > 0,
              onTap: onMessages ?? () => AppActions.openMessages?.call(context),
            ),
            // The app's live count, not the one the screen read when it loaded: the dot goes once everything is read.
            LiveUnread(
              fallback: unread,
              builder: (context, unread) => _BarButton(
                key: const ValueKey('home-bell'),
                label: unread > 0 ? 'Notifications, $unread unread' : 'Notifications',
                glyph: LiGlyph.bell,
                dot: unread > 0,
                onTap: onBellTap,
              ),
            ),
            const SizedBox(width: LiLook.barEndMargin),
          ],
        ),
      ),
    );
  }
}

/// The shadow LinkedIn draws under the white status bar while its top bar has scrolled away (spec §1.1): 16 px
/// (6.1 dp) of black fading from 9 % to nothing, sampled over white as #E7E7E7 … #FEFEFE. Lay it over the top of the
/// list, right under the status bar, only while the bar is fully hidden (there is no shadow under a visible bar).
class LiStatusShadow extends StatelessWidget {
  const LiStatusShadow({super.key});

  static const height = LiLook.statusShadow;

  /// One stop per pixel row of the capture, at the row's middle, then clear.
  static final _ramp = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [for (final alpha in LiLook.statusShadowAlphas) Color.fromARGB(alpha, 0, 0, 0), const Color(0x00000000)],
    stops: [for (var i = 0; i < LiLook.statusShadowAlphas.length; i++) (i + 0.5) / LiLook.statusShadowAlphas.length, 1],
  );

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: SizedBox(
      height: height,
      width: double.infinity,
      child: DecoratedBox(decoration: BoxDecoration(gradient: _ramp)),
    ),
  );
}

/// The reader's photo, centred in the 60.2 dp "me" button: 22.9 dp of it shows (LinkedIn's ghost measured 60 px), with
/// ICR's online dot on its lower right, scaled from the 32 dp photo it was drawn for (12 dp, a 2 dp ring).
class _AccountAvatar extends StatelessWidget {
  const _AccountAvatar({required this.photo, required this.initials});

  final FeedPicture? photo;
  final String initials;

  static const _dot = 9.0;
  static const _dotAt = LiLook.meAvatar * 0.84 - _dot / 2;

  @override
  Widget build(BuildContext context) {
    return SizedBox.square(
      dimension: LiLook.meAvatar,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          FeedAvatar(photo: photo, initials: initials, size: LiLook.meAvatar),
          Positioned(
            left: _dotAt,
            top: _dotAt,
            child: Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(
                color: AppColors.online,
                shape: BoxShape.circle,
                border: Border.all(color: Colors.white, width: 1.5),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// LinkedIn's search: a 32 dp white pill with a 1 dp #B2B2B2 border (3 px, as Android draws it), the 16 dp magnifier
/// 11.8 dp inside its left edge and "Search" 8 dp after it. The hint's baseline sits where Android's padded TextView
/// puts it ([LiLook.pillHintBaseline]), not where a centred Flutter line would. It is a button: it opens the search
/// screen, where the typing happens.
class _SearchPill extends StatelessWidget {
  const _SearchPill({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const shape = StadiumBorder(
      side: BorderSide(color: LiLook.pillBorder, width: LiLook.hairline),
    );
    const hintLeft = LiLook.pillGlyphInset + LiLook.pillGlyph + LiLook.pillHintGap;
    return Semantics(
      button: true,
      label: 'Search ICR',
      excludeSemantics: true,
      child: SizedBox(
        height: LiLook.pillHeight,
        child: Material(
          color: LiLook.white,
          shape: shape,
          child: InkWell(
            key: const ValueKey('home-search'),
            customBorder: shape,
            onTap: onTap,
            child: Stack(
              children: [
                const Positioned(
                  left: LiLook.pillGlyphInset,
                  top: (LiLook.pillHeight - LiLook.pillGlyph) / 2,
                  child: LiIcon(LiGlyph.search, size: LiLook.pillGlyph, color: LiLook.icon),
                ),
                Positioned(
                  left: hintLeft,
                  right: LiLook.pillRadius,
                  top: 0,
                  child: Baseline(
                    baseline: LiLook.pillHintBaseline,
                    baselineType: TextBaseline.alphabetic,
                    child: Text('Search', style: LiType.searchHint, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// One of the bar's 44.2 dp buttons: a 24 dp glyph in LinkedIn's 60 % grey where Android centres it
/// ([LiLook.barGlyphInset]), with ICR's red dot on the glyph's top right when there is something unread.
class _BarButton extends StatelessWidget {
  const _BarButton({super.key, required this.label, required this.glyph, required this.onTap, this.dot = false});

  final String label;
  final LiGlyph glyph;
  final VoidCallback onTap;
  final bool dot;

  /// The dot's middle sits 4 dp in from the glyph box's right edge and 3 dp down from its top.
  static const _dot = 12.0;
  static const _glyphAt = LiLook.barGlyphInset;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 20,
        child: SizedBox.square(
          dimension: LiLook.barButton,
          child: Stack(
            children: [
              Positioned(
                left: _glyphAt,
                top: _glyphAt,
                child: LiIcon(glyph, size: LiLook.barGlyph, color: LiLook.secondary),
              ),
              if (dot)
                Positioned(
                  left: _glyphAt + LiLook.barGlyph - 4 - _dot / 2,
                  top: _glyphAt + 3 - _dot / 2,
                  child: Container(
                    width: _dot,
                    height: _dot,
                    decoration: BoxDecoration(
                      color: AppColors.error,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
