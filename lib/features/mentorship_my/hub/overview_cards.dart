import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/theme/app_colors.dart';
import '../../../core/util/links.dart' show openExternal;
import '../../mentor_desk/desk_overview_tab.dart' show DeskCompleteness, mentorProfilePath, toggleListing;
import '../../mentor_desk/mentor_desk_controller.dart';
import '../../mentor_desk/mentor_desk_models.dart';
import '../mentoring_format.dart';
import '../mentoring_links.dart';
import '../mentoring_models.dart';
import '../my_mentoring_controller.dart' show MentoringSide;
import '../widgets/blocks.dart' show BlueBand;
import '../widgets/kit.dart';
import 'overview_controller.dart' show FeaturedQuote;
import 'overview_model.dart';

/// Opens what a link on the Overview names.
typedef OverviewGo = void Function(OverviewTarget target);

// --- the frame every card shares ------------------------------------------------------------------------------------

/// A card's heading: its title, a count or note beside it, and an action at the right; no box, as the page's other
/// headings ([SectionTitle], with room for a count and an action together).
class OverviewHeading extends StatelessWidget {
  const OverviewHeading({
    super.key,
    required this.title,
    this.count,
    this.note,
    this.action,
    this.onAction,
    this.icon,
    this.titleIcon,
  });

  final String title;

  /// A small amber count beside the title ("Needs You 3").
  final int? count;

  /// Grey words at the right, before the action ("2 Active", "Private to You").
  final String? note;

  /// A glyph before [note] (the eye of "Private to You").
  final IconData? icon;

  /// A blue glyph after the title (the sparkle of "Recommended for You").
  final IconData? titleIcon;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 10),
      child: Row(
        children: [
          // The title takes the room the note and the link leave, so they sit at the right edge.
          Expanded(
            child: Row(
              children: [
                Flexible(child: Text(title, style: MentoringText.section)),
                if (titleIcon != null) ...[
                  const SizedBox(width: 6),
                  Icon(titleIcon, size: 15, color: AppColors.primary),
                ],
                if (count != null) ...[
                  const SizedBox(width: 6),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(color: AppColors.amber100, borderRadius: BorderRadius.circular(20)),
                    child: Text('$count', style: MentoringText.pill.copyWith(color: AppColors.amber800)),
                  ),
                ],
              ],
            ),
          ),
          if (note != null) ...[
            if (icon != null) ...[Icon(icon, size: 13, color: AppColors.outline), const SizedBox(width: 4)],
            Text(note!, style: MentoringText.meta),
          ],
          if (action != null) ...[
            if (note != null) const SizedBox(width: 10),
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
        ],
      ),
    );
  }
}

/// "Show All Mentees →": a card's foot, the full width, a hairline above it.
class OverviewFooterLink extends StatelessWidget {
  const OverviewFooterLink({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      child: InkWell(
        onTap: onTap,
        child: SizedBox(
          height: 44,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(label, style: MentoringText.buttonQuiet),
              const SizedBox(width: 4),
              const Icon(LucideIcons.arrowRight, size: 14, color: AppColors.primary),
            ],
          ),
        ),
      ),
    );
  }
}

/// A thin bar for how far something has come; [value] from 0 to 1.
class OverviewBar extends StatelessWidget {
  const OverviewBar({super.key, required this.value, this.color = AppColors.primary});

  final double value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: LinearProgressIndicator(
        value: value.clamp(0, 1).toDouble(),
        minHeight: 5,
        backgroundColor: AppColors.surfaceContainer,
        color: color,
      ),
    );
  }
}

/// "Dec" over "9" over "Wed": a day at the head of a row.
class OverviewDateBlock extends StatelessWidget {
  const OverviewDateBlock({super.key, required this.at});

  final DateTime at;

  static const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final l = at.toLocal();
    return SizedBox(
      width: 42,
      child: Column(
        children: [
          Text(_months[l.month - 1], style: MentoringText.meta.copyWith(color: AppColors.primary)),
          Text('${l.day}', style: MentoringText.statValue),
          Text(_days[l.weekday - 1], style: MentoringText.meta),
        ],
      ),
    );
  }
}

/// A spinner where a card's rows will be.
class OverviewSpinner extends StatelessWidget {
  const OverviewSpinner({super.key});

  @override
  Widget build(BuildContext context) => const Padding(
    padding: EdgeInsets.symmetric(vertical: 18),
    child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))),
  );
}

/// A grey sentence in place of a card's rows.
class OverviewQuiet extends StatelessWidget {
  const OverviewQuiet(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(text, style: MentoringText.body),
  );
}

String _sideWord(MentoringSide side) => side == MentoringSide.mentor ? 'As Mentor' : 'As Mentee';

// --- the four numbers -----------------------------------------------------------------------------------------------

/// "Mentorship Overview · Private to You": the four numbers, two by two, hairlines between them.
class OverviewFigures extends StatelessWidget {
  const OverviewFigures({super.key, required this.kpis});

  final List<OverviewKpi> kpis;

  @override
  Widget build(BuildContext context) {
    final rows = [for (var i = 0; i < kpis.length; i += 2) kpis.sublist(i, (i + 2).clamp(0, kpis.length))];
    return Column(
      key: const ValueKey('overview-figures'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OverviewHeading(title: 'Mentorship Overview', note: 'Private to You', icon: LucideIcons.eye),
        const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
        for (final row in rows) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, k) in row.indexed) ...[
                  if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: AppColors.cardRule),
                  Expanded(
                    child: Padding(padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 12, 10, 8, 10), child: _Figure(k)),
                  ),
                ],
                if (row.length == 1) const Expanded(child: SizedBox()),
              ],
            ),
          ),
          const Divider(height: 1, thickness: 1, color: AppColors.cardRule),
        ],
      ],
    );
  }
}

class _Figure extends StatelessWidget {
  const _Figure(this.k);

  final OverviewKpi k;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: ValueKey('kpi-${k.key}'),
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(k.label, style: MentoringText.bodyStrong),
        const SizedBox(height: 2),
        Wrap(
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 4,
          children: [
            Text(k.value, style: MentoringText.statValue.copyWith(fontSize: 20, color: AppColors.primary)),
            if (k.star) const Icon(Icons.star_rounded, size: 20, color: MentoringColors.star),
            if (k.suffix != null) Text(k.suffix!, style: MentoringText.meta),
          ],
        ),
        if (k.meter != null) ...[const SizedBox(height: 4), OverviewBar(value: k.meter! / 100)],
        const SizedBox(height: 3),
        Text(
          k.sub,
          style: k.warning
              ? MentoringText.meta.copyWith(color: AppColors.amber800, fontWeight: FontWeight.w600)
              : MentoringText.meta,
        ),
      ],
    );
  }
}

// --- Needs You ------------------------------------------------------------------------------------------------------

IconData _glyph(NeedGlyph g) => switch (g) {
  NeedGlyph.time => LucideIcons.calendarClock,
  NeedGlyph.payment => LucideIcons.indianRupee,
  NeedGlyph.lapse => LucideIcons.hourglass,
  NeedGlyph.problem => LucideIcons.triangleAlert,
  NeedGlyph.person => LucideIcons.userPlus,
  NeedGlyph.request => LucideIcons.inbox,
  NeedGlyph.group => LucideIcons.users,
  NeedGlyph.notes => LucideIcons.notebookPen,
  NeedGlyph.event => LucideIcons.calendarCheck,
};

/// Everything waiting on the member, from both sides, in one list: each row opens where the thing is answered. A
/// mentee's card is left out when nothing waits; a mentor's stays, saying so, with its ticks ([keepWhenClear]).
class OverviewNeedsCard extends StatefulWidget {
  const OverviewNeedsCard({
    super.key,
    required this.items,
    required this.go,
    this.waiting,
    this.clear = const [],
    this.dual = false,
    this.keepWhenClear = false,
    this.loading = false,
  });

  final List<OverviewNeed> items;
  final String? waiting;
  final List<String> clear;
  final bool dual;
  final bool keepWhenClear;
  final bool loading;
  final OverviewGo go;

  @override
  State<OverviewNeedsCard> createState() => _OverviewNeedsCardState();
}

class _OverviewNeedsCardState extends State<OverviewNeedsCard> {
  bool _all = false;

  @override
  Widget build(BuildContext context) {
    final w = widget;
    if (!w.keepWhenClear && !w.loading && w.items.isEmpty && w.waiting == null) return const SizedBox.shrink();
    final shown = _all ? w.items : w.items.take(needsLimit).toList();
    final hidden = w.items.length - shown.length;
    return Column(
      key: const ValueKey('overview-needs'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(title: 'Needs You', count: !w.loading && w.items.isNotEmpty ? w.items.length : null),
        if (w.loading)
          const OverviewSpinner()
        else if (w.items.isEmpty)
          const OverviewQuiet('Nothing waiting on you.')
        else ...[
          for (final n in shown) _NeedRow(need: n, dual: w.dual, go: w.go),
          if (w.items.length > needsLimit)
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                key: const ValueKey('needs-more'),
                onPressed: () => setState(() => _all = !_all),
                child: Text(_all ? 'Show Fewer' : 'Show $hidden More', style: MentoringText.buttonQuiet),
              ),
            ),
        ],
        if (!w.loading && (w.waiting != null || w.clear.isNotEmpty))
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (w.waiting != null) MetaLine(icon: LucideIcons.clock, text: w.waiting!),
                for (final c in w.clear) MetaLine(icon: LucideIcons.check, text: c, color: AppColors.successInk),
              ],
            ),
          ),
      ],
    );
  }
}

class _NeedRow extends StatelessWidget {
  const _NeedRow({required this.need, required this.dual, required this.go});

  final OverviewNeed need;
  final bool dual;
  final OverviewGo go;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = switch (need.tone) {
      NeedTone.error => (AppColors.errorContainer, AppColors.onErrorContainer),
      NeedTone.info => (MentoringColors.focus, AppColors.primary),
      _ => (AppColors.amber100, AppColors.amber800),
    };
    return MentoringCard(
      key: ValueKey('need-${need.key}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(8)),
            child: Icon(_glyph(need.glyph), size: 17, color: ink),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(need.title, style: MentoringText.bodyStrong),
                    if (dual) StatusPill(_sideWord(need.side)),
                  ],
                ),
                if (need.body != null && need.body!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(need.body!, style: MentoringText.body),
                  ),
                ActionWrap(
                  top: 8,
                  children: [
                    QuietButton(
                      key: ValueKey('need-action-${need.key}'),
                      label: need.action,
                      onPressed: () => go(need.target),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// --- Up Next --------------------------------------------------------------------------------------------------------

/// The next three booked sessions, from both sides for someone on both: pairing sessions and paid calls, each with its
/// agenda or service, the call link once there is one, and (a mentor's own row) the way to add one.
class OverviewUpNextCard extends StatelessWidget {
  const OverviewUpNextCard({
    super.key,
    required this.rows,
    required this.loading,
    required this.dual,
    required this.menteeOnly,
    required this.go,
    required this.onLink,
    required this.now,
  });

  final List<UpNextEntry> rows;
  final bool loading;
  final bool dual;
  final bool menteeOnly;
  final OverviewGo go;

  /// "Add Meeting Link" or its pencil on the mentor's own row.
  final void Function(UpNextEntry entry) onLink;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final shown = rows.take(3).toList();
    return Column(
      key: const ValueKey('overview-up-next'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(title: 'Up Next', action: 'View Calendar', onAction: () => go(const TabTarget('calendar'))),
        if (loading)
          const OverviewSpinner()
        else if (shown.isEmpty)
          OverviewQuiet(
            menteeOnly
                ? 'No session has been scheduled yet. Your mentor will confirm a time once you request one.'
                : 'Nothing booked. Sessions scheduled by you or a mentee, including paid sessions, appear here.',
          )
        else
          for (final r in shown) _UpNextRow(entry: r, dual: dual, go: go, onLink: onLink, now: now),
      ],
    );
  }
}

class _UpNextRow extends StatelessWidget {
  const _UpNextRow({
    required this.entry,
    required this.dual,
    required this.go,
    required this.onLink,
    required this.now,
  });

  final UpNextEntry entry;
  final bool dual;
  final OverviewGo go;
  final void Function(UpNextEntry entry) onLink;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final e = entry;
    final name = e.counterpart?.name;
    final title = e.title ?? (name != null ? '1:1 Session with $name' : '1:1 Session');
    final link = meetingUri(e.meetingLink);
    final mine = e.side == MentoringSide.mentor;
    final inPerson = e.mode == 'IN_PERSON';
    // The buttons run the row's full width under the day and the words, so "Join Call from 3:45 PM" keeps one line.
    return MentoringCard(
      key: ValueKey('up-next-${e.id}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              OverviewDateBlock(at: e.at),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(title, style: MentoringText.cardTitle),
                        if (e.paid) const StatusPill('Paid', tone: PillTone.blue),
                        if (dual) StatusPill(_sideWord(e.side)),
                      ],
                    ),
                    // Under a paid call's title, who it is with in the website's words ("1:1 session with {name}"):
                    // a detail line, so in sentence case.
                    if (e.title != null && name != null) Text('1:1 session with $name', style: MentoringText.meta),
                    Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(
                        '${timeLabel(e.at)} · ${e.durationMin} min · ${modeLabel(e.mode)} · ${daysAway(e.at, now)}',
                        style: MentoringText.meta.copyWith(color: AppColors.onSurfaceVariant),
                      ),
                    ),
                    if (inPerson && e.place != null) OverviewVenueLine(place: e.place!),
                    if (e.agenda != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('Agenda: ${e.agenda}', style: MentoringText.body, maxLines: 2),
                      )
                    else if (!e.paid && !mine)
                      Padding(
                        padding: const EdgeInsets.only(top: 2),
                        child: Text('No agenda yet. Add one so your mentor can prepare.', style: MentoringText.meta),
                      ),
                  ],
                ),
              ),
            ],
          ),
          ActionWrap(
            top: 8,
            children: [
              QuietButton(key: ValueKey('up-next-details-${e.id}'), label: 'Details', onPressed: () => go(e.details)),
              if (link != null) JoinButton(link: link, startsAt: e.at, durationMin: e.durationMin, label: 'Join Call'),
              if (link == null && mine && !inPerson)
                QuietButton(
                  key: ValueKey('up-next-link-${e.id}'),
                  label: 'Add Meeting Link',
                  icon: LucideIcons.link,
                  onPressed: () => onLink(e),
                ),
              if (link != null && mine)
                IconButton(
                  key: ValueKey('up-next-edit-link-${e.id}'),
                  tooltip: 'Change Meeting Link',
                  onPressed: () => onLink(e),
                  icon: const Icon(LucideIcons.pencil, size: 16, color: AppColors.outline),
                ),
            ],
          ),
          if (link == null && !mine && !inPerson)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text('Link not shared yet', style: MentoringText.meta),
            ),
        ],
      ),
    );
  }
}

/// Where an in-person session happens, under its time line, with Directions when the mentor dropped a pin: the
/// website's `VenueLine` ("Where: {venue}", then " · Directions" opening Google Maps at the pin). The row draws it only
/// for a session in person that names a place.
class OverviewVenueLine extends StatelessWidget {
  const OverviewVenueLine({super.key, required this.place});

  final MeetingPlace place;

  @override
  Widget build(BuildContext context) {
    final style = MentoringText.meta.copyWith(color: AppColors.onSurfaceVariant);
    final where = 'Where: ${place.location}';
    final directions = place.directions;
    return Padding(
      padding: const EdgeInsets.only(top: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(top: 1),
            child: Icon(LucideIcons.mapPin, size: 13, color: AppColors.outline),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: directions == null
                ? Text(where, style: style)
                : OverviewLinkText(
                    before: '$where · ',
                    link: 'Directions',
                    style: style,
                    onTap: () => openExternal(context, directions),
                  ),
          ),
        ],
      ),
    );
  }
}

/// A sentence with one link inside it, as the website writes `<link>…</link>` in its copy: [before], the link in the
/// brand blue, then [after].
class OverviewLinkText extends StatefulWidget {
  const OverviewLinkText({
    super.key,
    required this.before,
    required this.link,
    required this.onTap,
    this.after = '',
    this.style,
  });

  final String before;
  final String link;
  final String after;
  final VoidCallback onTap;

  /// The words' style; [MentoringText.body] by default. The link keeps its size and turns blue and semi-bold.
  final TextStyle? style;

  @override
  State<OverviewLinkText> createState() => _OverviewLinkTextState();
}

class _OverviewLinkTextState extends State<OverviewLinkText> {
  late final _tap = TapGestureRecognizer()..onTap = () => widget.onTap();

  @override
  void dispose() {
    _tap.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = widget.style ?? MentoringText.body;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: widget.before),
          TextSpan(
            text: widget.link,
            style: style.copyWith(color: AppColors.primary, fontWeight: FontWeight.w600),
            recognizer: _tap,
          ),
          if (widget.after.isNotEmpty) TextSpan(text: widget.after),
        ],
      ),
    );
  }
}

// --- the mentor's mentees -------------------------------------------------------------------------------------------

/// Everyone the mentor is working with: since when, the next session when one is booked, and how far through a paid
/// term they are (or how many sessions were held).
class OverviewRosterCard extends StatelessWidget {
  const OverviewRosterCard({
    super.key,
    required this.active,
    required this.roster,
    required this.loading,
    required this.upNext,
    required this.terms,
    required this.go,
  });

  final int active;
  final List<Pairing> roster;
  final bool loading;

  /// The mentor's diary, soonest first: each mentee's first entry is their next session.
  final List<UpNextEntry> upNext;

  /// The terms the mentor sold: a mentee's plan, when there is one.
  final List<PlanTerm> terms;
  final OverviewGo go;

  @override
  Widget build(BuildContext context) {
    return Column(
      key: const ValueKey('overview-roster'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(title: 'Mentees', note: '$active Active'),
        if (loading && roster.isEmpty)
          const OverviewSpinner()
        else if (roster.isEmpty)
          const OverviewQuiet('No mentees yet. Accepted requests appear here as active mentorships.')
        else ...[
          for (final m in roster) _RosterRow(pairing: m, upNext: upNext, terms: terms, go: go),
          OverviewFooterLink(
            label: 'Show All Mentees',
            onTap: () => go(const TabTarget('work', sub: 'mentees')),
          ),
        ],
      ],
    );
  }
}

class _RosterRow extends StatelessWidget {
  const _RosterRow({required this.pairing, required this.upNext, required this.terms, required this.go});

  final Pairing pairing;
  final List<UpNextEntry> upNext;
  final List<PlanTerm> terms;
  final OverviewGo go;

  @override
  Widget build(BuildContext context) {
    final m = pairing;
    final next = upNext
        .where((r) => r.side == MentoringSide.mentor && r.counterpart?.id == m.mentee.id)
        .firstOrNull
        ?.at;
    final term = termOf(m.id, terms);
    final allowance = term?.sessionsAllowance ?? 0;
    // Month and year on the one clock, the member's, as the website's roster card reads both (T3-4).
    final started = m.startedAt.toLocal();
    final since = 'Mentee since ${OverviewDateBlock._months[started.month - 1]} ${started.year}';
    final lead = [?m.mentee.subline, since].join(' · ');
    return MentoringCard(
      key: ValueKey('roster-${m.id}'),
      padding: const EdgeInsets.symmetric(vertical: 12),
      onTap: () => go(SiteTarget('/mentorship/my/${m.id}')),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PersonRow(person: m.mentee, subline: next == null ? lead : '$lead · Next session ${dayLabel(next)}'),
                Padding(
                  padding: const EdgeInsets.only(left: 50, top: 6),
                  child: allowance > 0
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text('Sessions Completed', style: MentoringText.meta)),
                                Text(
                                  '${term!.sessionsUsed.clamp(0, allowance)} of $allowance',
                                  style: MentoringText.meta.copyWith(fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 3),
                            OverviewBar(value: term.sessionsUsed / allowance),
                          ],
                        )
                      : Text(
                          m.sessionsCount > 0 ? '${countLabel(m.sessionsCount, 'session')} held' : 'No sessions yet',
                          style: MentoringText.meta.copyWith(
                            fontWeight: FontWeight.w600,
                            color: m.sessionsCount > 0 ? AppColors.onSurfaceVariant : AppColors.amber800,
                          ),
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 6),
          const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.outline),
        ],
      ),
    );
  }
}

// --- the mentor's listing and reputation -------------------------------------------------------------------------------

/// "Directory Listing": whether members can find the mentor, what holds a profile back, and for a profile that is live
/// (listed, hidden or paused) the switch that lists or hides it (the Mentor Dashboard's) and the ways to the public
/// profile, as the website keeps them to an approved profile; a draft's one way to its form is the callout's Finish.
class OverviewListingCard extends StatelessWidget {
  const OverviewListingCard({
    super.key,
    required this.controller,
    required this.dashboard,
    required this.links,
    required this.go,
    this.listedUntil,
  });

  final MentorDeskController controller;
  final DeskDashboard dashboard;
  final MentorshipLinks links;
  final OverviewGo go;

  /// Until when the listing runs (the readiness's `approvalExpiresAt`); shown only while the mentor is listed. The
  /// website's card has no date, and under "Hidden from the directory" or "Paused" it would say the opposite.
  final DateTime? listedUntil;

  @override
  Widget build(BuildContext context) {
    final profile = dashboard.profile!;
    final status = profile.status;
    final usable = status == DeskStatus.approved || status == DeskStatus.paused;
    final (line, dot) = dashboard.isListed
        ? ('Visible to all ICR members', MentoringColors.green)
        : status == DeskStatus.approved
        ? ('Hidden from the directory', AppColors.outline)
        : (status.label, status == DeskStatus.pending ? AppColors.primary : AppColors.outline);
    return Column(
      key: const ValueKey('overview-listing'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(title: 'Directory Listing', action: 'Manage', onAction: () => go(const TabTarget('settings'))),
        Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(line, key: const ValueKey('listing-line'), style: MentoringText.bodyStrong),
            ),
          ],
        ),
        if (listedUntil != null && dashboard.isListed)
          Padding(
            padding: const EdgeInsets.only(top: 2, left: 16),
            child: Text('Listed until ${dayLabel(listedUntil!)}', style: MentoringText.meta),
          ),
        if (status == DeskStatus.pending)
          const Callout(text: 'Your profile is not listed yet. We will let you know as soon as it is.'),
        if (status == DeskStatus.rejected)
          Callout(
            tone: PillTone.amber,
            text: 'Changes needed. ${profile.reviewNote ?? 'ICR turned this profile down and asked for changes.'}',
          ),
        if (status == DeskStatus.draft)
          Callout(
            tone: PillTone.amber,
            text: 'Your profile is a draft and is not yet visible to members.',
            actions: [QuietButton(label: 'Finish', onPressed: () => go(const SiteTarget(mentorProfilePath)))],
          ),
        if (status == DeskStatus.paused)
          const Callout(
            tone: PillTone.amber,
            text:
                'Your profile is paused. It is hidden from the directory and takes no new requests. '
                'You continue with your current mentees.',
          ),
        if (usable)
          SwitchRow(
            key: const ValueKey('overview-open-switch'),
            title: 'Open to New Mentees',
            // The website's one sentence (`VisibilityCard`'s `whenOff`), whichever way the switch is set: the line
            // above it says whether the mentor is listed.
            sentence:
                'When this option is turned off, members cannot find you in the directory or send you new requests. '
                'Existing mentorships will not be affected.',
            value: profile.discoverable,
            onChanged: status == DeskStatus.paused ? null : (v) => toggleListing(context, controller, v),
          ),
        // The website's "Edit public profile" and "View as member" sit with the switch, in its approved block.
        if (usable)
          ActionWrap(
            top: 6,
            children: [
              QuietButton(
                label: 'Edit Public Profile',
                icon: LucideIcons.pencil,
                onPressed: () => go(const SiteTarget(mentorProfilePath)),
              ),
              if (dashboard.isListed)
                QuietButton(
                  label: 'View as Member',
                  icon: LucideIcons.eye,
                  onPressed: () => links.mentor(context, profile.id),
                ),
            ],
          ),
      ],
    );
  }
}

/// "Reputation": the rating the mentor's mentees gave, the way to the reviews themselves, and how complete the profile
/// is while an item is missing (the first three, each opening its form, under the website's "To strengthen your
/// profile:"). The card ends at Improve Profile, with no rule of its own.
class OverviewReputationCard extends StatelessWidget {
  const OverviewReputationCard({super.key, required this.dashboard, required this.links, required this.onReviews});

  final DeskDashboard dashboard;
  final MentorshipLinks links;
  final VoidCallback onReviews;

  @override
  Widget build(BuildContext context) {
    final p = dashboard.profile!;
    return Column(
      key: const ValueKey('overview-reputation'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OverviewHeading(title: 'Reputation', action: 'See My Reviews', onAction: onReviews),
        if (p.ratingCount > 0)
          Row(
            children: [
              Text(p.rating.toStringAsFixed(1), style: MentoringText.statValue.copyWith(fontSize: 22)),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _RatingStars(rating: p.rating),
                    Text('Average rating · based on ${countLabel(p.ratingCount, 'review')}', style: MentoringText.meta),
                  ],
                ),
              ),
            ],
          )
        else ...[
          Text('No Ratings Yet', style: MentoringText.bodyStrong),
          Text('Mentees can rate you after a completed session.', style: MentoringText.meta),
        ],
        // How complete the profile is, only while an item is missing (owner, 14 Nov 2026: a done card goes).
        if (dashboard.missing.isNotEmpty) ...[
          const SizedBox(height: 4),
          DeskCompleteness(dashboard: dashboard, links: links),
        ],
      ],
    );
  }
}

/// Five stars filled to [rating], to the tenth, as the website's `<Rating precision={0.1}>` draws them: the rating is
/// rounded to the tenth first, and a star it has only partly earned is its outline with the filled star laid over it
/// from the left as far as the rating goes (4.6: four stars and three fifths of the fifth).
class _RatingStars extends StatelessWidget {
  const _RatingStars({required this.rating});

  final double rating;

  static const _full = Icon(Icons.star_rounded, size: 16, color: MentoringColors.star);
  static const _empty = Icon(Icons.star_outline_rounded, size: 16, color: AppColors.outline);

  @override
  Widget build(BuildContext context) {
    final tenths = (rating * 10).round();
    return Row(children: [for (var i = 0; i < 5; i++) _star((tenths - i * 10).clamp(0, 10) / 10)]);
  }

  Widget _star(double fill) {
    if (fill >= 1) return _full;
    if (fill <= 0) return _empty;
    return Stack(
      alignment: Alignment.centerLeft,
      children: [
        _empty,
        ClipRect(
          child: Align(alignment: Alignment.centerLeft, widthFactor: fill, child: _full),
        ),
      ],
    );
  }
}

// --- the mentor's group sessions and placement ----------------------------------------------------------------------

/// The group sessions the mentor hosts that are still ahead, drafts included, the next three; and the way to host one.
class OverviewGroupSessionsCard extends StatelessWidget {
  const OverviewGroupSessionsCard({
    super.key,
    required this.sessions,
    required this.loading,
    required this.now,
    required this.go,
    required this.onCreate,
  });

  final List<GroupSession> sessions;
  final bool loading;
  final DateTime now;
  final OverviewGo go;
  final VoidCallback onCreate;

  @override
  Widget build(BuildContext context) {
    final ahead = [
      for (final g in sessions)
        if ((g.status == 'SCHEDULED' || g.status == 'DRAFT') && g.scheduledAt.isAfter(now)) g,
    ]..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return Column(
      key: const ValueKey('overview-groups'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const OverviewHeading(title: 'Group Sessions'),
        if (loading && sessions.isEmpty)
          const OverviewSpinner()
        else if (ahead.isEmpty) ...[
          Text('No Group Sessions Scheduled', style: MentoringText.bodyStrong),
          Text(
            'Share your expertise with multiple mentees at once, without affecting your 1:1 availability.',
            style: MentoringText.body,
          ),
        ] else
          for (final g in ahead.take(3))
            MentoringCard(
              key: ValueKey('group-${g.id}'),
              padding: const EdgeInsets.symmetric(vertical: 10),
              onTap: () => go(SiteTarget('/mentorship/groups/${g.id}')),
              child: Row(
                children: [
                  OverviewDateBlock(at: g.scheduledAt),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(g.title, style: MentoringText.cardTitle),
                            if (g.status == 'DRAFT') const StatusPill('Draft'),
                          ],
                        ),
                        Text(
                          '${timeLabel(g.scheduledAt)} · ${g.durationMin} min · '
                          '${g.capacity == null ? g.seatsTaken : '${g.seatsTaken} of ${g.capacity}'} registered',
                          style: MentoringText.meta,
                        ),
                      ],
                    ),
                  ),
                  const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.outline),
                ],
              ),
            ),
        ActionWrap(
          children: [
            QuietButton(
              key: const ValueKey('create-group'),
              label: 'Create a Group Session',
              icon: LucideIcons.plus,
              onPressed: onCreate,
            ),
          ],
        ),
      ],
    );
  }
}

/// "Get Featured": a month at the top of the mentor directory with a Featured badge, its price, and until when a
/// running one lasts. Buying it is a payment, which the website takes: the button opens it there.
class OverviewFeaturedCard extends StatelessWidget {
  const OverviewFeaturedCard({super.key, required this.quote, required this.onGet});

  final FeaturedQuote quote;
  final VoidCallback onGet;

  @override
  Widget build(BuildContext context) {
    final until = quote.runningUntil;
    return Padding(
      key: const ValueKey('overview-featured'),
      padding: const EdgeInsets.only(top: 18),
      child: BlueBand(
        kicker: 'Promoted Placement',
        title: 'Get Featured',
        body: [
          'Appear at the top of mentor search results with a Featured badge for the duration of your promotion.',
          '${inr(quote.listPaisa)} per month + GST.',
          if (until != null) 'Featured until ${dayLabel(until)}.',
        ].join(' '),
        buttonLabel: until != null ? 'Extend' : 'Get Featured',
        icon: LucideIcons.sparkles,
        onPressed: onGet,
      ),
    );
  }
}
