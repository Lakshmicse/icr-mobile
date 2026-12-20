import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/api/api_error.dart';
import '../../feed/widgets/feed_avatar.dart';
import '../../network/connections/connection_words.dart' show failedSentence;
import '../../network/connections/widgets/invitation_row.dart' show connectionPicture;
import '../../timeline/look/li_group_kit.dart';
import '../widgets/account_kit.dart';
import 'member_extras_repository.dart';

/// "More Profiles for You", last on a member's page, as the website's `WhoToFollow` there: each person's photo, name,
/// company (else why they are suggested, under the company when there is one) and Follow, which turns to a
/// Following that waits once done. A row opens that member's page.
///
/// Keys: `member.moreProfiles`, `more.<id>`, `more.follow.<id>`.
class MoreProfilesCard extends StatefulWidget {
  const MoreProfilesCard({super.key, required this.people, required this.onFollow, this.onOpen});

  final List<MemberSuggestion> people;

  /// Follows someone; a refusal throws.
  final Future<void> Function(String userId) onFollow;

  /// Opens a member's page by id.
  final ValueChanged<String>? onOpen;

  @override
  State<MoreProfilesCard> createState() => _MoreProfilesCardState();
}

class _MoreProfilesCardState extends State<MoreProfilesCard> {
  final Set<String> _followed = {};
  final Set<String> _busy = {};

  Future<void> _follow(MemberSuggestion p) async {
    if (_busy.contains(p.id) || _followed.contains(p.id)) return;
    setState(() => _busy.add(p.id));
    try {
      await widget.onFollow(p.id);
      if (mounted) setState(() => _followed.add(p.id));
    } catch (e) {
      if (mounted) showGroupToast(context, e is ApiError ? e.message : failedSentence);
    }
    if (mounted) setState(() => _busy.remove(p.id));
  }

  @override
  Widget build(BuildContext context) => KeyedSubtree(
    key: const Key('member.moreProfiles'),
    child: AccountCard(
      title: 'More Profiles for You',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < widget.people.length; i++) ...[
            if (i > 0) const SizedBox(height: 8),
            _row(widget.people[i]),
          ],
        ],
      ),
    ),
  );

  Widget _row(MemberSuggestion p) {
    final first = p.company ?? p.reason;
    final second = p.company != null ? p.reason : null;
    final done = _followed.contains(p.id);
    return Row(
      key: Key('more.${p.id}'),
      children: [
        Expanded(
          child: InkWell(
            onTap: widget.onOpen == null ? null : () => widget.onOpen!(p.id),
            child: Row(
              children: [
                FeedAvatar(photo: connectionPicture(p.avatarUrl), initials: p.initials, size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p.fullName, style: AccountText.itemTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (first != null)
                        Text(first, style: AccountText.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
                      if (second != null)
                        Text(second, style: AccountText.meta, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        LiGroupPill(
          key: Key('more.follow.${p.id}'),
          label: done ? 'Following' : 'Follow',
          look: LiPillLook.primary,
          enabled: !done && !_busy.contains(p.id),
          onTap: () => unawaited(_follow(p)),
        ),
      ],
    );
  }
}
