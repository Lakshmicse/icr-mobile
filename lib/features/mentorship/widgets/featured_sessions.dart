import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/widgets/section_heading.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../mentorship_format.dart';
import '../mentorship_models.dart';
import '../mentorship_styles.dart';
import 'landing_blocks.dart';

/// Where Featured Sessions' View More goes: every group session (a page the app opens).
const featuredSessionsPath = '/mentorship/groups';

/// How many sessions the landing lists.
const featuredSessionsShown = 4;

/// The landing's "Featured Sessions" (the website's `FeaturedSessions`, `GET /mentorship/group-sessions` with seats,
/// soonest first): its heading with View More, then up to four sessions as a ruled list, each with its kicker pill,
/// its title, when it is ("WED, 17 DEC, 6:30 PM · 4 SEATS LEFT"), its host and the website's button. A row and its
/// button both open the session's page, which registers or takes payment through its own checkout: nothing is bought
/// from the landing. With no sessions there is no section.
class FeaturedSessions extends StatelessWidget {
  const FeaturedSessions({super.key, required this.sessions, required this.onOpen, required this.onViewMore});

  final List<FeaturedSession> sessions;
  final void Function(FeaturedSession) onOpen;
  final VoidCallback onViewMore;

  @override
  Widget build(BuildContext context) {
    if (sessions.isEmpty) return const SizedBox.shrink();
    final shown = sessions.take(featuredSessionsShown).toList();
    return Column(
      key: const ValueKey('featured-sessions'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const SizedBox(height: 16),
        LandingHeading(
          title: 'Featured Sessions',
          left: 15.2,
          right: 27,
          trailing: ViewMore(key: const ValueKey('featured-sessions-more'), onTap: onViewMore),
        ),
        const SizedBox(height: 14),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (i, s) in shown.indexed) ...[
                if (i > 0) const Hairline(color: AppColors.cardRule),
                _SessionRow(session: s, onTap: () => onOpen(s)),
              ],
            ],
          ),
        ),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _SessionRow extends StatelessWidget {
  const _SessionRow({required this.session, required this.onTap});

  final FeaturedSession session;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final s = session;
    // The actions that do something now are filled; looking, waiting and a full session are outlined.
    final filled = s.action == SessionAction.reserveSeat || s.action == SessionAction.registerFree;
    return InkWell(
      key: ValueKey('featured-session-${s.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(0, 14, 0, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 21.7,
              padding: const EdgeInsets.symmetric(horizontal: 10.3),
              alignment: Alignment.center,
              decoration: BoxDecoration(color: AppColors.surfaceContainer, borderRadius: BorderRadius.circular(11)),
              child: Text(s.kicker, style: MentorshipText.pill, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(height: 9),
            Text(s.title, style: MentorshipText.sessionTitle, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 6),
            Text(s.when, style: MentorshipText.sessionWhen, maxLines: 1, overflow: TextOverflow.ellipsis),
            if (s.host.isNotEmpty) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  FeedAvatar(photo: s.hostPhoto, initials: s.hostInitials, size: 24),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.host,
                      style: MentorshipText.sessionHost,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            Material(
              color: filled ? AppColors.primary : Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(4.5),
                side: filled ? BorderSide.none : const BorderSide(color: AppColors.cardRule),
              ),
              child: InkWell(
                key: ValueKey('featured-session-button-${s.id}'),
                borderRadius: BorderRadius.circular(4.5),
                onTap: onTap,
                child: SizedBox(
                  height: 32,
                  width: double.infinity,
                  child: Center(
                    child: Text(
                      s.action.label,
                      style: filled ? MentorshipText.sessionButton : MentorshipText.sessionButtonOutlined,
                    ),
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
