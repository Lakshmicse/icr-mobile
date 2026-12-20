import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/util/join_window.dart';
import '../../../core/util/links.dart' show openUrl;
import '../../../core/widgets/title_bar.dart';
import '../mentoring_clock.dart';
import '../mentoring_format.dart' show timeLabel, whenLabel;
import '../mentoring_models.dart';

/// Colours the mentoring screens add to the palette (the Mentor Profile's mint
/// pill, star and navy band, kept here so this folder stands on its own).
class MentoringColors {
  MentoringColors._();

  static const mint = Color(0xFF9DF4C8);
  static const mintInk = Color(0xFF0B3B27);
  static const green = Color(0xFF128A52);
  static const star = Color(0xFFF49400);
  static const navyDeep = Color(0xFF0F1B30);
  static const navyMid = Color(0xFF073258);

  /// The blue tint a row is drawn on when a notice or a link named it (the focused row).
  static const focus = Color(0xFFF0F5FC);
}

/// Type for the mentoring screens the designs do not draw: the Mentor
/// Profile's faces (Work Sans headings, IBM Plex Sans Medium text) at the
/// sizes a working screen needs, one step above the designs' 10 dp copy.
class MentoringText {
  MentoringText._();

  static final hero = AppText.workSans(16, FontWeight.w700, AppColors.onSurface, lineHeight: 21);
  static final section = AppText.workSans(13, FontWeight.w700, AppColors.onSurface, lineHeight: 18);
  static final cardTitle = AppText.workSans(12.5, FontWeight.w700, AppColors.onSurface, lineHeight: 17);
  static final name = AppText.workSans(12.5, FontWeight.w600, AppColors.onSurface, lineHeight: 17);
  static final body = AppText.plexSans(11.5, FontWeight.w500, AppColors.onSurfaceVariant, lineHeight: 17);
  static final bodyStrong = AppText.plexSans(11.5, FontWeight.w600, AppColors.onSurface, lineHeight: 17);
  static final meta = AppText.plexSans(10.5, FontWeight.w500, AppColors.outline, lineHeight: 15);
  static final pill = AppText.plexSans(9.5, FontWeight.w700, AppColors.onSurfaceVariant, lineHeight: 12, spacing: 0.2);
  static final button = AppText.plexSans(11.5, FontWeight.w600, Colors.white, lineHeight: 16);
  static final buttonQuiet = AppText.plexSans(11.5, FontWeight.w600, AppColors.primary, lineHeight: 16);
  static final tab = AppText.plexSans(11, FontWeight.w500, AppColors.onSurfaceVariant, lineHeight: 14);
  static final tabSelected = AppText.plexSans(11, FontWeight.w600, Colors.white, lineHeight: 14);
  static final statValue = AppText.workSans(17, FontWeight.w700, AppColors.onSurface, lineHeight: 21);
  static final statLabel = AppText.plexSans(10, FontWeight.w600, AppColors.outline, lineHeight: 13);
  static final quote = AppText.plexSans(
    11.5,
    FontWeight.w500,
    AppColors.onSurfaceVariant,
    lineHeight: 16,
  ).copyWith(fontStyle: FontStyle.italic);
  static final error = AppText.plexSans(11.5, FontWeight.w500, AppColors.error, lineHeight: 16);

  /// An entry of a ⋯ menu, the title bar's and every session row's: Material 3's menu label (labelLarge, 14 sp medium
  /// in ink, as PNGs 04 and 08 draw it), without Material's tracking, which the app's type leaves out.
  static final menuEntry = AppText.plexSans(14, FontWeight.w500, AppColors.onSurface, lineHeight: 20);

  // Forms.
  static final formTitle = AppText.workSans(14, FontWeight.w700, AppColors.slate900, lineHeight: 20);
  static final formLabel = AppText.plexSans(11, FontWeight.w600, AppColors.onSurface, lineHeight: 16);
  static final formHelp = AppText.plexSans(11, FontWeight.w400, AppColors.onSurfaceVariant, lineHeight: 16);
  static final formInput = AppText.plexSans(14, FontWeight.w400, AppColors.onSurface, lineHeight: 20);

  // The navy band.
  static final planKicker = AppText.plexSans(8, FontWeight.w700, const Color(0xFFDCE6F2), lineHeight: 10, spacing: 0.6);
  static final planTitle = AppText.workSans(13, FontWeight.w700, Colors.white, lineHeight: 18);
  static final planLine = AppText.plexSans(10, FontWeight.w400, Colors.white, lineHeight: 14);
  static final planButton = AppText.workSans(10.5, FontWeight.w700, AppColors.primary, lineHeight: 14);
}

/// A bundled or uploaded picture filling its box; [fallback] when there is none.
class Photo extends StatelessWidget {
  const Photo({super.key, required this.picture, this.fallback, this.fit = BoxFit.cover});

  final FeedPicture? picture;
  final Widget? fallback;
  final BoxFit fit;

  @override
  Widget build(BuildContext context) {
    final blank = fallback ?? const ColoredBox(color: AppColors.surfaceContainer);
    final asset = picture?.asset;
    final url = picture?.url;
    if (asset != null) return SizedBox.expand(child: Image.asset(asset, fit: fit));
    if (url != null) {
      return SizedBox.expand(
        child: CachedNetworkImage(
          imageUrl: url,
          fit: fit,
          errorWidget: (_, _, _) => blank,
          placeholder: (_, _) => blank,
        ),
      );
    }
    return SizedBox.expand(child: blank);
  }
}

/// Two letters on a soft tile, for a person with no photo.
class InitialsTile extends StatelessWidget {
  const InitialsTile({super.key, required this.name, this.style});

  final String name;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    final initials = parts.isEmpty ? '?' : '${parts.first[0]}${parts.length > 1 ? parts.last[0] : ''}'.toUpperCase();
    return ColoredBox(
      color: AppColors.surfaceContainer,
      child: Center(
        child: Text(initials, style: style ?? TextStyle(fontSize: 18, color: AppColors.outline.withValues(alpha: 0.9))),
      ),
    );
  }
}

/// A section screen of the mentoring flow: the title bar (back, title, bell)
/// over [body], with an optional bar pinned at the foot.
class MentoringPage extends StatelessWidget {
  const MentoringPage({
    super.key,
    required this.title,
    required this.body,
    required this.onBell,
    this.onBack,
    this.unread = 0,
    this.bottomBar,
    this.actions = const [],
  });

  final String title;
  final Widget body;
  final VoidCallback? onBack;
  final VoidCallback onBell;
  final int unread;
  final Widget? bottomBar;

  /// Drawn in the title bar left of the bell (a side screen's calendar and More).
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: Colors.white),
      child: Scaffold(
        backgroundColor: Colors.white,
        body: SafeArea(
          bottom: bottomBar == null,
          child: Column(
            children: [
              if (actions.isEmpty)
                TitleBar(title: title, onBack: onBack, unread: unread, onBell: onBell)
              else
                // With glyphs beside it the title gives way (an ellipsis under large text) rather than push them
                // off the bar; it sits where the bar puts a title (18.75 dp after the arrow: 12 + 6.75).
                TitleBar(
                  onBack: onBack,
                  unread: unread,
                  onBell: onBell,
                  actions: actions,
                  middle: Padding(
                    padding: const EdgeInsets.only(left: 6.75),
                    child: Text(title, style: AppText.barTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              Expanded(child: body),
              ?bottomBar,
            ],
          ),
        ),
      ),
    );
  }
}

/// Marks a tab body drawn inside a page's own scroll (My Mentoring's header card scrolls away above its tabs): a list
/// under it that keeps a scroll controller of its own uses the page's ([PrimaryScrollController]) instead, so scrolling
/// it moves the page too. A list without a controller does so already.
class SharesPageScroll extends InheritedWidget {
  const SharesPageScroll({super.key, required super.child});

  /// The page's scroll controller when [context] is under a [SharesPageScroll]; null elsewhere.
  static ScrollController? controllerOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SharesPageScroll>() == null
      ? null
      : PrimaryScrollController.maybeOf(context);

  /// Whether [context] is drawn inside a page's own scroll (without depending on it: for a callback, not a build).
  static bool within(BuildContext context) => context.getInheritedWidgetOfExactType<SharesPageScroll>() != null;

  @override
  bool updateShouldNotify(SharesPageScroll oldWidget) => false;
}

/// Loading, failed-with-Retry or the content, inside a pull-to-refresh list.
class LoadedList extends StatelessWidget {
  const LoadedList({
    super.key,
    required this.loading,
    required this.error,
    required this.onRefresh,
    required this.children,
    this.errorTitle = 'Unable to Load This',
    this.padding = const EdgeInsets.fromLTRB(16, 12, 16, 28),
    this.controller,
    this.cacheExtent,
  });

  final bool loading;
  final String? error;
  final Future<void> Function() onRefresh;
  final List<Widget> children;
  final String errorTitle;
  final EdgeInsets padding;

  /// The list's scroll controller (a screen that pages as the list nears its end listens to it).
  final ScrollController? controller;

  /// How far past the screen the rows are built (the list's default when null): a list that brings a named row into
  /// view builds its rows ahead, since a row not built yet cannot be scrolled to.
  final double? cacheExtent;

  @override
  Widget build(BuildContext context) {
    final Widget content;
    if (loading && children.isEmpty) {
      content = ListView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        children: const [
          SizedBox(
            height: 360,
            child: Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
          ),
        ],
      );
    } else if (error != null && children.isEmpty) {
      content = ListView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        children: [
          EmptyNote(
            icon: LucideIcons.cloudOff,
            title: errorTitle,
            body: error!,
            action: 'Try Again',
            onAction: onRefresh,
          ),
        ],
      );
    } else {
      content = ListView(
        controller: controller,
        physics: const AlwaysScrollableScrollPhysics(),
        padding: padding,
        cacheExtent: cacheExtent,
        children: children,
      );
    }
    return RefreshIndicator(color: AppColors.primary, onRefresh: onRefresh, child: content);
  }
}

/// A centred icon, title, sentence and optional button: an empty list or a failure.
class EmptyNote extends StatelessWidget {
  const EmptyNote({
    super.key,
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
    this.actionIcon,
    this.compact = false,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  /// A glyph before the button's words, where the same button elsewhere on the page has one (Goals' "+ Add Goal").
  final IconData? actionIcon;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: compact ? const EdgeInsets.fromLTRB(16, 20, 16, 20) : const EdgeInsets.fromLTRB(32, 48, 32, 48),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 28 : 36, color: AppColors.outline),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: MentoringText.section),
          const SizedBox(height: 6),
          Text(body, textAlign: TextAlign.center, style: MentoringText.body),
          if (action != null) ...[
            const SizedBox(height: 14),
            QuietButton(label: action!, icon: actionIcon, onPressed: onAction),
          ],
        ],
      ),
    );
  }
}

/// The row of these screens: no outline (the owner's rule, Nov 2026), set on the page's own margin and
/// closed by a 1 px hairline, so a run of them reads as rows. Only [padding]'s top and bottom apply.
class MentoringCard extends StatelessWidget {
  const MentoringCard({super.key, required this.child, this.onTap, this.padding = const EdgeInsets.all(14), this.tint});

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  /// A pale fill that marks a row asking for attention, in place of an outline. A tinted row is a
  /// rounded block set in from the page margin, and has no hairline of its own.
  final Color? tint;

  @override
  Widget build(BuildContext context) {
    if (tint != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Material(
          color: tint,
          borderRadius: BorderRadius.circular(10),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding, child: child),
          ),
        ),
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: Colors.white,
          child: InkWell(
            onTap: onTap,
            child: Padding(padding: padding.copyWith(left: 0, right: 0), child: child),
          ),
        ),
        const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
      ],
    );
  }
}

/// "Sessions ........ Book a session": a heading with an optional action, or with a grey [note] at the right
/// ("Newest First") when it has none.
class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.action, this.onAction, this.top = 18, this.note});

  final String title;
  final String? action;
  final VoidCallback? onAction;
  final double top;

  /// How the rows under it are ordered, or what they hold, in grey at the right; drawn only without an [action].
  final String? note;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(top: top, bottom: 10),
      child: Row(
        children: [
          Expanded(child: Text(title, style: MentoringText.section)),
          if (action == null && note != null)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Text(note!, style: MentoringText.meta),
            ),
          if (action != null)
            Semantics(
              button: true,
              child: InkWell(
                onTap: onAction,
                borderRadius: BorderRadius.circular(6),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
                  child: Text(action!, style: MentoringText.buttonQuiet),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

enum PillTone { mint, blue, amber, grey, red }

/// A small status word in a tinted pill ("Active", "Awaiting reply").
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.tone = PillTone.grey});

  final String label;
  final PillTone tone;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = switch (tone) {
      PillTone.mint => (MentoringColors.mint, MentoringColors.mintInk),
      PillTone.blue => (const Color(0xFFE7EEFF), AppColors.primary),
      PillTone.amber => (AppColors.amber100, AppColors.amber800),
      PillTone.grey => (AppColors.surfaceContainer, AppColors.onSurfaceVariant),
      PillTone.red => (AppColors.errorContainer, AppColors.onErrorContainer),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: MentoringText.pill.copyWith(color: ink)),
    );
  }
}

/// A round photo, or the person's initials.
class PersonAvatar extends StatelessWidget {
  const PersonAvatar({super.key, required this.person, this.size = 40});

  final Person person;
  final double size;

  @override
  Widget build(BuildContext context) {
    return ClipOval(
      child: SizedBox(
        width: size,
        height: size,
        child: Photo(
          picture: person.photo,
          fallback: InitialsTile(
            name: person.name,
            style: AppText.workSans(size * 0.36, FontWeight.w600, AppColors.onSurfaceVariant),
          ),
        ),
      ),
    );
  }
}

/// A person on one line: photo, name, a line under it, and something at the end.
class PersonRow extends StatelessWidget {
  const PersonRow({super.key, required this.person, this.subline, this.trailing, this.size = 40});

  final Person person;
  final String? subline;
  final Widget? trailing;
  final double size;

  @override
  Widget build(BuildContext context) {
    final line = subline ?? person.subline;
    return Row(
      children: [
        PersonAvatar(person: person, size: size),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(person.name, style: MentoringText.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              if (line != null && line.isNotEmpty)
                Text(line, style: MentoringText.meta, maxLines: 2, overflow: TextOverflow.ellipsis),
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 8), trailing!],
      ],
    );
  }
}

/// A glyph and a short fact ("Sat 24 Oct, 7:00 PM").
class MetaLine extends StatelessWidget {
  const MetaLine({super.key, required this.icon, required this.text, this.color});

  final IconData icon;
  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Icon(icon, size: 13, color: color ?? AppColors.outline),
          ),
          const SizedBox(width: 6),
          Expanded(
            child: Text(text, style: MentoringText.meta.copyWith(color: color ?? AppColors.onSurfaceVariant)),
          ),
        ],
      ),
    );
  }
}

/// The blue button of these screens, 36 dp, 8 dp corners.
class SolidButton extends StatelessWidget {
  const SolidButton({super.key, required this.label, required this.onPressed, this.icon, this.busy = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final enabled = onPressed != null && !busy;
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: enabled ? AppColors.primary : AppColors.primary.withValues(alpha: 0.5),
        borderRadius: BorderRadius.circular(8),
        child: InkWell(
          onTap: enabled ? onPressed : null,
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (busy)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  else if (icon != null)
                    Icon(icon, size: 15, color: Colors.white),
                  if (busy || icon != null) const SizedBox(width: 7),
                  Text(label, style: MentoringText.button),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The white outlined button beside it ("Message", "Withdraw").
class QuietButton extends StatelessWidget {
  const QuietButton({super.key, required this.label, required this.onPressed, this.icon, this.danger = false});

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final ink = danger ? AppColors.error : AppColors.primary;
    final enabled = onPressed != null;
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: const BorderSide(color: AppColors.outlineVariant),
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: Material(
        color: Colors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onPressed,
          child: SizedBox(
            height: 36,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (icon != null) ...[
                    Icon(icon, size: 15, color: enabled ? ink : AppColors.outline),
                    const SizedBox(width: 6),
                  ],
                  Text(label, style: MentoringText.buttonQuiet.copyWith(color: enabled ? ink : AppColors.outline)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The one Join for a booked call, read through `core/util/join_window.dart`:
/// pressable from 15 minutes before the start until 30 minutes after the end,
/// greyed with the time it opens before that, and gone after. A row adds it only
/// while `joinShown(...)` says so, so a call long over leaves no gap.
class JoinButton extends StatelessWidget {
  JoinButton({
    super.key,
    required this.link,
    required DateTime startsAt,
    required int durationMin,
    this.label = 'Join',
    this.clock,
  }) : windows = [JoinWindow(startsAt, durationMin)];

  /// A multi-day session: open while any of its days is.
  const JoinButton.days({super.key, required this.link, required this.windows, this.label = 'Join', this.clock});

  final Uri link;
  final List<JoinWindow> windows;
  final String label;

  /// "Now"; the mentoring clock tests pin when not given.
  final DateTime Function()? clock;

  @override
  Widget build(BuildContext context) {
    return JoinWindowBuilder(
      windows: windows,
      clock: clock ?? () => mentoringNow(),
      builder: (context, state, window) => switch (state) {
        JoinState.open => SolidButton(label: label, icon: LucideIcons.video, onPressed: () => openUrl(context, link)),
        // Takes the tap, so pressing it early does nothing rather than open the card behind it.
        JoinState.early => GestureDetector(
          onTap: () {},
          child: QuietButton(
            key: const ValueKey('join-later'),
            // One call's card already says the day; a multi-day one names the day that opens next.
            label: '$label from ${windows.length > 1 ? whenLabel(window!.opensAt) : timeLabel(window!.opensAt)}',
            icon: LucideIcons.video,
            onPressed: null,
          ),
        ),
        JoinState.closed => const SizedBox.shrink(),
      },
    );
  }
}

/// Buttons in a row that wraps on a narrow phone.
class ActionWrap extends StatelessWidget {
  const ActionWrap({super.key, required this.children, this.top = 12});

  final List<Widget> children;
  final double top;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: EdgeInsets.only(top: top),
      child: Wrap(spacing: 8, runSpacing: 8, children: children),
    );
  }
}

/// A switch with its title and sentence, built as `SwitchListTile` builds it (one tap target, its parts read as one)
/// on fixed insets: the words start 15 dp into the row and end 14 dp above its foot, whether the sentence takes one
/// line or two, and with one line the row is design 15's 64 dp. A list tile centres its words instead, which moved
/// them when the sentence wrapped. My Listing's "Accepting New Requests" and the Dashboard's "Let Members Find Me" are
/// both one, so the control sits alike on the two screens. [onChanged] null greys it out.
class SwitchRow extends StatelessWidget {
  const SwitchRow({
    super.key,
    required this.title,
    required this.sentence,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String sentence;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final changed = onChanged;
    return MergeSemantics(
      child: InkWell(
        onTap: changed == null ? null : () => changed(!value),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 15, bottom: 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: MentoringText.bodyStrong),
                    Text(sentence, style: MentoringText.meta),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 16),
            ExcludeFocus(
              child: Switch.adaptive(value: value, onChanged: changed),
            ),
          ],
        ),
      ),
    );
  }
}

/// A row of tabs as separate pills on the page, as the Career and Supplier Mart rows are: the open one
/// solid blue, the rest white with a hairline. Scrolls sideways when the labels outgrow the phone and
/// brings the open tab into view.
class SegmentTabs extends StatefulWidget {
  const SegmentTabs({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelect,
    this.badges,
    this.pillPadding = 14,
  });

  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelect;

  /// A count beside a label ("Requests 2"); zero or missing draws none.
  final List<int>? badges;

  /// Each pill's room either side of its words: 14, or 12 where five tabs must fit a phone's width (the two sides).
  final double pillPadding;

  @override
  State<SegmentTabs> createState() => _SegmentTabsState();
}

class _SegmentTabsState extends State<SegmentTabs> {
  final _keys = <int, GlobalKey>{};

  GlobalKey _key(int i) => _keys.putIfAbsent(i, GlobalKey.new);

  @override
  void initState() {
    super.initState();
    _reveal();
  }

  @override
  void didUpdateWidget(SegmentTabs old) {
    super.didUpdateWidget(old);
    if (old.selected != widget.selected || old.labels.length != widget.labels.length) _reveal();
  }

  void _reveal() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final ctx = _keys[widget.selected]?.currentContext;
      final box = ctx?.findRenderObject();
      if (ctx == null || box == null || !mounted) return;
      // The strip's own scroll only: on My Mentoring the strip sits inside the page's scroll, which a reveal through
      // every scrollable (`Scrollable.ensureVisible`) would move too, opening the header card again.
      Scrollable.maybeOf(ctx)?.position.ensureVisible(box, duration: const Duration(milliseconds: 200), alignment: 0.5);
    });
  }

  @override
  Widget build(BuildContext context) {
    final labels = widget.labels;
    return SizedBox(
      height: 30,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            for (var i = 0; i < labels.length; i++) ...[if (i > 0) const SizedBox(width: 6), _tab(i, labels[i])],
          ],
        ),
      ),
    );
  }

  Widget _tab(int i, String label) {
    final on = i == widget.selected;
    final badge = widget.badges != null && i < widget.badges!.length ? widget.badges![i] : 0;
    return Semantics(
      key: _key(i),
      button: true,
      selected: on,
      // A filled pill, never an outline (the owner's rule, Nov 2026): the brand for the tab shown, a quiet grey else.
      child: Material(
        color: on ? AppColors.primary : const Color(0xFFEEF1F4),
        shape: const StadiumBorder(),
        child: InkWell(
          customBorder: const StadiumBorder(),
          onTap: () => widget.onSelect(i),
          child: Container(
            height: 30,
            alignment: Alignment.center,
            padding: EdgeInsets.symmetric(horizontal: widget.pillPadding),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: on ? MentoringText.tabSelected : MentoringText.tab),
                if (badge > 0) ...[
                  const SizedBox(width: 5),
                  Container(
                    constraints: const BoxConstraints(minWidth: 16),
                    height: 16,
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: on ? Colors.white : AppColors.primary,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      '$badge',
                      style: MentoringText.pill.copyWith(color: on ? AppColors.primary : Colors.white),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A number over a caption, for a strip of totals: plain figures on the page, no box and no fill (owner,
/// 6 Nov 2026: "these designs should not have the background colour and efficiently use the space").
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.value, required this.label});

  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value, style: MentoringText.statValue),
            const SizedBox(height: 2),
            Text(label, style: MentoringText.statLabel, maxLines: 2),
          ],
        ),
      ),
    );
  }
}

/// A tinted band that says what is waiting, with its own buttons.
class Callout extends StatelessWidget {
  const Callout({super.key, required this.text, this.tone = PillTone.blue, this.actions = const []});

  final String text;
  final PillTone tone;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final fill = switch (tone) {
      PillTone.mint => AppColors.emerald50,
      PillTone.amber => AppColors.amber50,
      PillTone.red => const Color(0xFFFEF2F2),
      PillTone.grey => AppColors.slate50,
      PillTone.blue => const Color(0xFFF0F5FC),
    };
    return Container(
      margin: const EdgeInsets.only(top: 10),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(8)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(text, style: MentoringText.body.copyWith(color: AppColors.onSurface)),
          if (actions.isNotEmpty) ActionWrap(top: 8, children: actions),
        ],
      ),
    );
  }
}

/// "Withdraw This Request?" — a Withdraw acts only after a yes (owner, 7 Nov 2026: "sometimes user might have
/// clicked withdraw by mistake"). True when the member confirmed.
Future<bool> confirmWithdraw(BuildContext context, {String? title, required String body}) async {
  final ok = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      key: const ValueKey('withdraw-confirm'),
      title: Text(title ?? 'Withdraw This Request?'),
      content: Text(body),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Keep It')),
        TextButton(
          key: const ValueKey('withdraw-yes'),
          onPressed: () => Navigator.pop(dialog, true),
          child: const Text('Withdraw'),
        ),
      ],
    ),
  );
  return ok == true && context.mounted;
}
