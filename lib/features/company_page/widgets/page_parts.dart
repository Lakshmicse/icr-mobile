import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../career/career_styles.dart';
import '../../career/company_insights_controller.dart' show InsightList;

/// The page's text: one scale (the career screens'), with a section heading LinkedIn's size.
class PageText {
  PageText._();

  static final sectionTitle = CareerText.companyName;
  static final body = CareerText.body.copyWith(fontSize: 12.5, height: 18 / 12.5);
  static final bodyStrong = CareerText.bodyStrong.copyWith(fontSize: 12.5, height: 18 / 12.5);
  static final meta = CareerText.meta.copyWith(fontSize: 11, height: 15 / 11);
  static final link = CareerText.link.copyWith(fontSize: 12);
}

/// A rule between the page's sections, full width.
class PageRule extends StatelessWidget {
  const PageRule({super.key, this.indent = 0});

  final double indent;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(left: indent),
    child: const Divider(height: 1, thickness: 1, color: AppColors.blockRule),
  );
}

/// One section: its heading (and a line under it), an action at the heading's end, then what it holds.
class PageSection extends StatelessWidget {
  const PageSection({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.padding = const EdgeInsets.fromLTRB(16, 16, 16, 16),
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(child: Text(title, style: PageText.sectionTitle)),
            ?trailing,
          ],
        ),
        if (subtitle != null) ...[const SizedBox(height: 2), Text(subtitle!, style: PageText.meta)],
        const SizedBox(height: 10),
        child,
      ],
    ),
  );
}

/// An empty or failed part: an icon, a heading, a sentence and an optional button.
class PageNotice extends StatelessWidget {
  const PageNotice({
    super.key,
    required this.title,
    required this.body,
    this.icon = LucideIcons.info,
    this.action,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(22, 24, 22, 20),
    child: Column(
      children: [
        Icon(icon, size: 30, color: AppColors.outline),
        const SizedBox(height: 10),
        Text(title, textAlign: TextAlign.center, style: PageText.bodyStrong.copyWith(fontSize: 14)),
        const SizedBox(height: 4),
        Text(body, textAlign: TextAlign.center, style: PageText.body),
        if (action != null) ...[
          const SizedBox(height: 14),
          OutlinedButton(
            key: const ValueKey('page-retry'),
            onPressed: onAction,
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.primary,
              side: const BorderSide(color: AppColors.outlineVariant),
              shape: const StadiumBorder(),
            ),
            child: Text(action!, style: PageText.link),
          ),
        ],
      ],
    ),
  );
}

class PageLoading extends StatelessWidget {
  const PageLoading({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 36),
    child: Center(child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4))),
  );
}

/// A tab's rows with their loading, error and "View More", hairlines between them.
class PagedRows<T> extends StatelessWidget {
  const PagedRows({
    super.key,
    required this.list,
    required this.onRetry,
    required this.onMore,
    required this.empty,
    required this.builder,
    this.lead = const [],
  });

  final InsightList<T> list;
  final VoidCallback onRetry;
  final VoidCallback onMore;
  final Widget empty;
  final Widget Function(T item) builder;
  final List<Widget> lead;

  @override
  Widget build(BuildContext context) {
    if (list.error != null && list.items.isEmpty) {
      return PageNotice(
        key: const ValueKey('tab-error'),
        icon: LucideIcons.cloudOff,
        title: 'Unable to Load This Section',
        body: list.error!,
        action: 'Try Again',
        onAction: onRetry,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ...lead,
        if (!list.loaded)
          const PageLoading()
        else if (list.items.isEmpty)
          empty
        else
          for (final (i, item) in list.items.indexed) ...[if (i > 0) const PageRule(indent: 16), builder(item)],
        if (list.hasMore)
          Center(
            child: list.loadingMore
                ? const Padding(
                    padding: EdgeInsets.all(12),
                    child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2)),
                  )
                : TextButton(
                    key: const ValueKey('view-more'),
                    onPressed: onMore,
                    child: Text('View More', style: PageText.link),
                  ),
          ),
      ],
    );
  }
}

/// A description clamped to a few lines with "Read More" / "Read Less".
class ClampedAbout extends StatefulWidget {
  const ClampedAbout({super.key, required this.text, this.lines = 4});

  final String text;
  final int lines;

  @override
  State<ClampedAbout> createState() => _ClampedAboutState();
}

class _ClampedAboutState extends State<ClampedAbout> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final style = PageText.body;
      final painter = TextPainter(
        text: TextSpan(text: widget.text, style: style),
        maxLines: widget.lines,
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: box.maxWidth);
      final long = painter.didExceedMaxLines;
      painter.dispose();
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            widget.text,
            style: style,
            maxLines: _open || !long ? null : widget.lines,
            overflow: _open || !long ? null : TextOverflow.ellipsis,
          ),
          if (long)
            GestureDetector(
              key: const ValueKey('about-more'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _open = !_open),
              child: Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(_open ? 'Read Less' : 'Read More', style: PageText.link),
              ),
            ),
        ],
      );
    },
  );
}

/// The rows of a label and a value ("Response Time: Within 4 hours").
class LabelValue extends StatelessWidget {
  const LabelValue({super.key, required this.label, required this.value, this.onTap});

  final String label;
  final String value;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Text.rich(
        TextSpan(
          children: [
            TextSpan(text: '$label ', style: PageText.bodyStrong),
            TextSpan(text: value, style: onTap == null ? PageText.body : PageText.link),
          ],
        ),
      ),
    ),
  );
}
