import 'package:flutter/material.dart';

import '../../features/auth/linkedin_style.dart';
import 'incoming_links.dart';

/// The sign-in screen while a page of the website opened from outside the app waits for the sign-in
/// ([IncomingLinks.waiting]): a slim line over it says the page opens once signed in, and "Open in Browser" lets a
/// visitor who only wants to read it (a shared job, a certificate's check, the quote form) read it on the website
/// instead. Without it, the app would be the only way into those pages on a phone that has it, and only signed in.
///
/// [child] keeps its place whether the line shows or not, so what was typed on the sign-in screen stays.
class IncomingLinkNotice extends StatelessWidget {
  const IncomingLinkNotice({super.key, required this.child, this.links});

  final Widget child;

  /// Where the links come from; [IncomingLinks.instance] when null.
  final IncomingLinks? links;

  @override
  Widget build(BuildContext context) {
    final intake = links ?? IncomingLinks.instance;
    final c = LiColors.of(context);
    return ValueListenableBuilder<Uri?>(
      valueListenable: intake.waiting,
      child: child,
      builder: (context, link, child) => ColoredBox(
        color: c.page,
        child: Column(
          children: [
            if (link != null)
              Material(
                color: c.page,
                child: SafeArea(
                  bottom: false,
                  child: Container(
                    key: const ValueKey('incoming-link-notice'),
                    padding: const EdgeInsets.fromLTRB(24, 4, 12, 4),
                    decoration: BoxDecoration(
                      border: Border(bottom: BorderSide(color: c.hairline)),
                    ),
                    child: Row(
                      children: [
                        Expanded(child: Text('Sign in to open this page.', style: LiType.small(c))),
                        TextButton(
                          onPressed: () => intake.browse(link),
                          style: TextButton.styleFrom(foregroundColor: c.link),
                          child: Text('Open in Browser', style: LiType.link(c).copyWith(fontSize: 14)),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            Expanded(
              key: const ValueKey('incoming-link-page'),
              child: MediaQuery.removePadding(context: context, removeTop: link != null, child: child!),
            ),
          ],
        ),
      ),
    );
  }
}
