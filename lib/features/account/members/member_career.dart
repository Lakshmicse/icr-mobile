import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_colors.dart';
import '../account_labels.dart';
import '../account_models.dart';
import '../account_rules.dart' show TimelineDates, experienceKeys, newerFirst;
import '../profile/profile_kit.dart' show ClampedText;
import '../widgets/account_kit.dart';

/// One line of a member's career: a role or a career break.
sealed class CareerEntry {
  const CareerEntry();

  TimelineDates get dates;
}

class CareerRole extends CareerEntry {
  const CareerRole(this.role);

  final Experience role;

  @override
  TimelineDates get dates => (
    startYear: role.startYear,
    startMonth: role.startMonth,
    endYear: role.endYear,
    endMonth: role.endMonth,
    isCurrent: role.isCurrent,
  );
}

class CareerPause extends CareerEntry {
  const CareerPause(this.pause);

  final CareerBreak pause;

  @override
  TimelineDates get dates => (
    startYear: pause.startYear,
    startMonth: pause.startMonth,
    endYear: pause.endYear,
    endMonth: pause.endMonth,
    isCurrent: pause.isCurrent,
  );
}

/// The roles and the career breaks as one list, newest first (the website's `experienceTimeline`: the open ones
/// first, then by when each ended, then by when it began; equal dates keep their order).
List<CareerEntry> memberCareer(MemberProfile m) => newerFirst<CareerEntry>([
  for (final r in m.experience) CareerRole(r),
  for (final b in m.careerBreaks) CareerPause(b),
], (e) => experienceKeys(e.dates));

/// A block of the Experience card: one company's roles in a row, or a career break.
sealed class CareerBlock {
  const CareerBlock();
}

class CompanyRoles extends CareerBlock {
  CompanyRoles(this.key, this.roles);

  /// The company: its page's id when a role is linked to one, else its name in lower case.
  final String key;
  final List<Experience> roles;
}

class PauseBlock extends CareerBlock {
  const PauseBlock(this.pause);

  final CareerBreak pause;
}

/// The same company (`companyKey`): its page when the role is linked to one, else its name.
String companyKey(Experience r) => r.company?.id ?? r.organisation.trim().toLowerCase();

/// Roles in a row at one company become one block, as LinkedIn shows a promotion (`groupCompanyRoles`). Only
/// neighbours group: a break or another employer between two roles stays between them, so the list still reads in
/// date order.
List<CareerBlock> groupCompanyRoles(List<CareerEntry> entries) {
  final out = <CareerBlock>[];
  for (final entry in entries) {
    switch (entry) {
      case CareerPause(:final pause):
        out.add(PauseBlock(pause));
      case CareerRole(:final role):
        final last = out.isEmpty ? null : out.last;
        final key = companyKey(role);
        if (last is CompanyRoles && last.key == key) {
          last.roles.add(role);
        } else {
          out.add(CompanyRoles(key, [role]));
        }
    }
  }
  return out;
}

/// One company's roles as one length of time, LinkedIn's "6 yrs 2 mos" (`formatTenure`): overlaps and gaps are not
/// counted twice; a role with neither an end nor "current" is left out; one ended with only a year counts to its
/// December, never past today. '' when no role can be counted.
String companyTenure(List<Experience> roles, {DateTime? now}) {
  final today = now ?? DateTime.now();
  final cap = today.year * 12 + today.month;
  final spans = <({int from, int to})>[];
  for (final r in roles) {
    final endYear = r.isCurrent ? today.year : r.endYear;
    if (endYear == null) continue;
    final endMonth = r.isCurrent ? today.month : (r.endMonth ?? 12);
    spans.add((from: r.startYear * 12 + (r.startMonth ?? 1), to: math.min(endYear * 12 + endMonth, cap)));
  }
  if (spans.isEmpty) return '';
  spans.sort((a, b) => a.from.compareTo(b.from));
  var total = 0;
  var from = spans.first.from;
  var to = spans.first.to;
  for (final s in spans.skip(1)) {
    if (s.from > to) {
      total += to - from;
      from = s.from;
      to = s.to;
    } else {
      to = math.max(to, s.to);
    }
  }
  return careerDuration(math.max(0, total + (to - from)));
}

/// Several roles at one company (`CompanyRolesView`): the company's logo, its name and the time there, then each role
/// on a dotted line, newest first: the title, the kind of employment, "Mar 2019 — Present · 3 yrs 2 mos", the city
/// and two lines of what they did. The company's name opens its page when the roles are linked to one.
///
/// Keys: `expCompany.<first role's id>` on the company, `exp.<id>` per role (the ids a single role's row carries).
class CompanyRolesTile extends StatelessWidget {
  const CompanyRolesTile({super.key, required this.roles, this.onOpenCompany, this.now});

  final List<Experience> roles;

  /// Opens the linked company's page by its id.
  final ValueChanged<String>? onOpenCompany;
  final DateTime? now;

  static const _rail = 44.0;

  @override
  Widget build(BuildContext context) {
    final first = roles.first;
    final company = first.company;
    final tenure = companyTenure(roles, now: now);
    final head = Row(
      children: [
        CompanyLogo(url: first.logoUrl ?? company?.logoUrl, name: first.organisation, size: _rail),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(first.organisation, style: AccountText.itemTitle),
              if (tenure.isNotEmpty) Text(tenure, style: AccountText.meta),
            ],
          ),
        ),
      ],
    );
    final headKey = first.id == null ? null : Key('expCompany.${first.id}');
    final open = onOpenCompany;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (company != null && open != null)
          Semantics(
            button: true,
            child: InkWell(key: headKey, onTap: () => open(company.id), child: head),
          )
        else
          KeyedSubtree(key: headKey, child: head),
        const SizedBox(height: 8),
        for (var i = 0; i < roles.length; i++) _role(roles[i], last: i == roles.length - 1),
      ],
    );
  }

  Widget _role(Experience r, {required bool last}) {
    final kind = employmentTypeLabel(r.employmentType);
    final range = careerRange(
      startYear: r.startYear,
      startMonth: r.startMonth,
      endYear: r.endYear,
      endMonth: r.endMonth,
      current: r.isCurrent,
      now: now,
    );
    return Stack(
      key: r.id == null ? null : Key('exp.${r.id}'),
      children: [
        // The line from this role's dot down to the next.
        if (!last)
          Positioned(
            left: (_rail - 3) / 2,
            top: 22,
            bottom: 0,
            width: 3,
            child: const DecoratedBox(
              decoration: BoxDecoration(color: AppColors.slate200, borderRadius: BorderRadius.all(Radius.circular(2))),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(
              width: _rail,
              child: Padding(
                padding: EdgeInsets.only(top: 6),
                child: Center(
                  child: DecoratedBox(
                    decoration: BoxDecoration(color: AppColors.slate300, shape: BoxShape.circle),
                    child: SizedBox.square(dimension: 10),
                  ),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: EdgeInsets.only(bottom: last ? 0 : 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(r.title, style: AccountText.itemTitle),
                    if (kind != null) Text(kind, style: AccountText.body),
                    Text(range, style: AccountText.meta),
                    if (r.city != null) Text(r.city!, style: AccountText.meta),
                    if (r.description != null) ...[const SizedBox(height: 6), ClampedText(r.description!, maxLines: 2)],
                  ],
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
