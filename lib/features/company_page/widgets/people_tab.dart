import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../career/insights_models.dart' show CompanyPerson;
import '../company_page_controller.dart';
import '../company_page_models.dart';
import 'join_request.dart';
import 'page_parts.dart';

/// The People tab (`CompanyPeopleTab`): the way to join first, then the people listed at the company, searchable once
/// there are more than a page of them.
class CompanyPeopleTab extends StatefulWidget {
  const CompanyPeopleTab({
    super.key,
    required this.c,
    required this.onJoin,
    required this.onAccept,
    required this.onProfile,
  });

  final CompanyPageController c;
  final VoidCallback onJoin;
  final VoidCallback onAccept;
  final void Function(String userId) onProfile;

  @override
  State<CompanyPeopleTab> createState() => _CompanyPeopleTabState();
}

class _CompanyPeopleTabState extends State<CompanyPeopleTab> {
  late final _search = TextEditingController(text: widget.c.peopleSearch);
  Timer? _wait;

  @override
  void dispose() {
    _wait?.cancel();
    _search.dispose();
    super.dispose();
  }

  void _typed(String words) {
    _wait?.cancel();
    _wait = Timer(const Duration(milliseconds: 300), () => widget.c.searchPeople(words));
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.c;
    final list = c.people;
    final name = c.name;
    final searching = c.peopleSearch.isNotEmpty;
    final total = list.total ?? 0;
    final showSearch = total > companyPeoplePage || searching;
    final join = c.viewer.joinState;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (join != JoinState.none) ...[
          Padding(
            key: const ValueKey('join-card'),
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Are You Part of $name?', style: PageText.sectionTitle),
                const SizedBox(height: 4),
                Text(
                  'Ask to join its team on ICR. Once an admin approves, you are listed here. Add it to the experience on '
                  'your profile too, so people see where you work.',
                  style: PageText.body,
                ),
                const SizedBox(height: 10),
                JoinRequestControl(
                  state: join,
                  sending: c.joining,
                  contained: true,
                  onAsk: widget.onJoin,
                  onAccept: widget.onAccept,
                ),
              ],
            ),
          ),
          const PageRule(),
        ],
        if (list.loaded && (total > 0 || searching))
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Text(
              searching
                  ? '$total ${total == 1 ? 'person' : 'people'} on ICR matching "${c.peopleSearch}"'
                  : 'Members from this organisation ($total)',
              key: const ValueKey('people-count'),
              style: PageText.body,
            ),
          ),
        if (showSearch)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 16, 6),
            child: SizedBox(
              height: 38,
              child: TextField(
                key: const ValueKey('people-search'),
                controller: _search,
                onChanged: _typed,
                textInputAction: TextInputAction.search,
                style: PageText.body,
                decoration: InputDecoration(
                  hintText: 'Search people at $name',
                  hintStyle: PageText.meta,
                  prefixIcon: const Icon(LucideIcons.search, size: 16, color: AppColors.outline),
                  isDense: true,
                  contentPadding: const EdgeInsets.symmetric(vertical: 8),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(19),
                    borderSide: const BorderSide(color: AppColors.blockRule),
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(19),
                    borderSide: const BorderSide(color: AppColors.blockRule),
                  ),
                ),
              ),
            ),
          ),
        PagedRows<CompanyPerson>(
          list: list,
          onRetry: c.retryPeople,
          onMore: c.morePeople,
          empty: searching
              ? PageNotice(
                  key: const ValueKey('people-empty'),
                  icon: LucideIcons.search,
                  title: 'No One Called “${c.peopleSearch}”',
                  body: 'Try another name.',
                )
              : PageNotice(
                  key: const ValueKey('people-empty'),
                  icon: LucideIcons.users,
                  title: 'No One from $name Is Listed Yet',
                  body: 'Team members appear here once an admin has approved them and their profile is public.',
                ),
          builder: (p) => _PersonRow(person: p, onTap: () => widget.onProfile(p.id)),
        ),
      ],
    );
  }
}

/// A person as LinkedIn lists them: photo, name, two lines of headline, their years, and "View Profile".
class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.person, required this.onTap});

  final CompanyPerson person;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final photo = person.photo;
    final years = person.years ?? 0;
    return InkWell(
      key: ValueKey('person-${person.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            CircleAvatar(
              radius: 28,
              backgroundColor: AppColors.surfaceContainer,
              backgroundImage: photo?.url == null ? null : CachedNetworkImageProvider(photo!.url!),
              child: photo?.url == null
                  ? Text(person.initials, style: PageText.bodyStrong.copyWith(color: AppColors.outline))
                  : null,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(person.name, style: PageText.bodyStrong, maxLines: 1, overflow: TextOverflow.ellipsis),
                  if ((person.headline ?? '').isNotEmpty)
                    Text(person.headline!, style: PageText.meta, maxLines: 2, overflow: TextOverflow.ellipsis),
                  if (years > 0)
                    Text(years == 1 ? '1 year experience' : '$years years experience', style: PageText.meta),
                ],
              ),
            ),
            TextButton(
              key: ValueKey('view-profile-${person.id}'),
              onPressed: onTap,
              child: Text('View Profile', style: PageText.link),
            ),
          ],
        ),
      ),
    );
  }
}
