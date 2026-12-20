import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../../core/util/links.dart';
import 'mentoring_format.dart';
import 'mentoring_links.dart';
import 'mentoring_models.dart';
import 'my_mentoring_controller.dart';
import 'sessions/side_rows.dart' show revealOnce;
import 'widgets/blocks.dart';
import 'widgets/kit.dart';
import 'widgets/request_sheets.dart';

/// A mentor answers a request: [accept] pairs them, otherwise it is declined
/// with a note. The sheet stays open, with what was typed, on a refusal.
Future<void> respondToRequest(
  BuildContext context,
  MyMentoringController c,
  MentoringRequest r, {
  required bool accept,
}) async {
  final bool sent;
  if (accept) {
    sent = await showAcceptRequestSheet(
      context,
      request: r,
      onSend: (note, cadence) => c.respond(r, accept: true, note: note, cadence: cadence),
    );
  } else {
    sent = await showDeclineRequestSheet(
      context,
      request: r,
      onSend: (note) => c.respond(r, accept: false, note: note),
    );
  }
  if (sent && context.mounted) {
    showMessage(
      context,
      accept ? 'You are now ${r.mentee.firstName}\'s mentor.' : 'Declined. ${r.mentee.firstName} has been notified.',
    );
  }
}

// ---------------------------------------------------------------------------
// Saved mentors
// ---------------------------------------------------------------------------

/// The shortlist: mentors the member saved with the heart (the website's `SavedMentorsPanel`). Remove wears the same
/// heart, filled, as Find Mentors' cards and the mentor's page do for a saved mentor.
class SavedTab extends StatelessWidget {
  const SavedTab({super.key, required this.controller, required this.links});

  final MyMentoringController controller;
  final MentorshipLinks links;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    // A read not started yet is one to wait for: whoever shows the tab starts it after the first frame, which must not
    // say there are none (LB-7; the website's spinner first).
    final loading = !c.saved.loaded && c.saved.error == null;
    final failed = !c.saved.loaded ? c.saved.error : null;
    final rows = c.saved.data ?? const <SavedMentor>[];
    final children = <Widget>[
      if (rows.isEmpty)
        EmptyNote(
          icon: Icons.favorite_border,
          title: 'No Saved Mentors Yet',
          body: 'Save a mentor from their profile to build a shortlist before you send a request. Only you can see it.',
          action: 'Browse Mentors',
          onAction: () => links.directory(context),
        )
      else ...[
        Text('${rows.length} saved. Only you can see this list.', style: MentoringText.meta),
        const SizedBox(height: 10),
        for (final m in rows)
          MentoringCard(
            onTap: () => links.mentor(context, m.mentorProfileId),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                PersonRow(person: m.person, size: 48),
                MetaLine(icon: LucideIcons.star, text: ratingLine(m.rating, m.ratingCount)),
                MetaLine(
                  icon: LucideIcons.calendarCheck,
                  text: m.openSlots > 0 ? countLabel(m.openSlots, 'open mentoring slot') : 'No open mentoring slots',
                  color: m.openSlots > 0 ? MentoringColors.mintInk : null,
                ),
                if (m.city != null) MetaLine(icon: LucideIcons.mapPin, text: m.city!),
                ActionWrap(
                  children: [
                    SolidButton(label: 'View Profile', onPressed: () => links.mentor(context, m.mentorProfileId)),
                    QuietButton(
                      key: ValueKey('saved-remove-${m.mentorProfileId}'),
                      label: 'Remove',
                      icon: Icons.favorite,
                      onPressed: () async {
                        final refusal = await c.unsave(m);
                        if (context.mounted) {
                          showMessage(context, refusal ?? '${m.person.firstName} removed from your list.');
                        }
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
      ],
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Saved Mentors',
      onRefresh: () => c.refreshTab(MyTab.saved),
      children: loading || failed != null ? const [] : children,
    );
  }
}

// ---------------------------------------------------------------------------
// Certificates
// ---------------------------------------------------------------------------

/// Certificates the member earned by finishing a mentorship or a programme.
class CertificatesTab extends StatelessWidget {
  const CertificatesTab({super.key, required this.controller, this.links});

  final MyMentoringController controller;
  final MentorshipLinks? links;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final loading = !c.certificates.loaded && c.certificates.loading;
    final failed = !c.certificates.loaded ? c.certificates.error : null;
    final rows = c.certificates.data ?? const <MentoringCertificate>[];
    final children = <Widget>[
      if (rows.isEmpty)
        const EmptyNote(
          icon: LucideIcons.award,
          title: 'No Certificates Available Yet',
          body: 'A certificate is issued when a mentorship or a programme you took part in is marked complete.',
        )
      else
        for (final cert in rows)
          MentoringCard(
            onTap: () => showCertificateSheet(context, cert, links: links),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: AppColors.chipEmphasis, borderRadius: BorderRadius.circular(10)),
                  child: const Icon(LucideIcons.award, size: 22, color: AppColors.primary),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(cert.title, style: MentoringText.cardTitle),
                      const SizedBox(height: 2),
                      Text(
                        [
                          if (cert.counterpartName != null) 'With ${cert.counterpartName}',
                          if (cert.programName != null) cert.programName!,
                          'Issued ${dayLabel(cert.issuedAt)}',
                        ].join(' · '),
                        style: MentoringText.meta,
                      ),
                    ],
                  ),
                ),
                const Icon(LucideIcons.chevronRight, size: 16, color: AppColors.outline),
              ],
            ),
          ),
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Certificates',
      onRefresh: () => c.refreshTab(MyTab.certificates),
      children: loading || failed != null ? const [] : children,
    );
  }
}

/// A certificate in full, with the number anyone can check it by.
Future<void> showCertificateSheet(BuildContext context, MentoringCertificate cert, {MentorshipLinks? links}) {
  final site = MentorshipLinks.of(context, links);
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    // Taller than the screen, it stops under the status bar, as a form sheet does.
    useSafeArea: true,
    backgroundColor: Colors.white,
    builder: (sheet) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(LucideIcons.badgeCheck, size: 28, color: AppColors.primary),
            const SizedBox(height: 8),
            Text(cert.title, style: MentoringText.hero),
            const SizedBox(height: 4),
            Text(
              cert.kind == 'MENTOR' ? 'Awarded for mentoring' : 'Awarded for completing a mentorship',
              style: MentoringText.body,
            ),
            if (cert.counterpartName != null) MetaLine(icon: LucideIcons.users, text: 'With ${cert.counterpartName}'),
            if (cert.programName != null) MetaLine(icon: LucideIcons.layers, text: cert.programName!),
            MetaLine(
              icon: LucideIcons.clock,
              text: '${countLabel(cert.sessionsCount, 'session')} · ${_hours(cert.hours)}',
            ),
            MetaLine(icon: LucideIcons.calendarDays, text: 'Issued ${dayLabel(cert.issuedAt)}'),
            MetaLine(icon: LucideIcons.hash, text: cert.certificateId),
            ActionWrap(
              top: 14,
              children: [
                SolidButton(
                  label: 'Verify Online',
                  icon: LucideIcons.externalLink,
                  onPressed: () => site.openSite(sheet, '/mentorship/certificates/${cert.certificateId}'),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

String _hours(double h) =>
    h == h.roundToDouble() ? '${h.round()} hr' : '${h.toStringAsFixed(2).replaceFirst(RegExp(r'0$'), '')} hr';

// ---------------------------------------------------------------------------
// Reports
// ---------------------------------------------------------------------------

/// The concerns the member raised, and what ICR told them. [focusId] is the report a concern notice names
/// (`?concern=`): drawn on the focus tint and brought into view once, under [focusKey].
class ReportsTab extends StatelessWidget {
  const ReportsTab({super.key, required this.controller, required this.onOpenPairing, this.focusId, this.focusKey});

  final MyMentoringController controller;
  final ValueChanged<String> onOpenPairing;
  final String? focusId;
  final GlobalKey? focusKey;

  Widget _ring(String id, Widget row) {
    final key = focusKey;
    if (id != focusId || key == null) return row;
    revealOnce(key);
    return KeyedSubtree(key: key, child: row);
  }

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final loading = !c.concerns.loaded && c.concerns.loading;
    final failed = !c.concerns.loaded ? c.concerns.error : null;
    final rows = c.concerns.data ?? const <MentoringConcern>[];
    final children = <Widget>[
      if (rows.isEmpty)
        const EmptyNote(
          icon: LucideIcons.flag,
          title: 'No Reports',
          body:
              'You have not raised a concern. You can raise one from any mentorship. It goes to ICR, not to the other person.',
        )
      else
        for (final r in rows)
          _ring(
            r.id,
            MentoringCard(
              tint: r.id == focusId ? MentoringColors.focus : null,
              onTap: r.mentorshipId == null ? null : () => onOpenPairing(r.mentorshipId!),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text(r.category.label, style: MentoringText.cardTitle)),
                      if (r.urgent) ...[const StatusPill('Urgent', tone: PillTone.red), const SizedBox(width: 6)],
                      StatusPill(r.statusLabel, tone: r.closed ? PillTone.grey : PillTone.blue),
                    ],
                  ),
                  MetaLine(icon: LucideIcons.calendarDays, text: 'Raised ${dayLabel(r.createdAt)}'),
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(r.detail, style: MentoringText.body),
                  ),
                  if (r.outcomeNote != null)
                    Container(
                      margin: const EdgeInsets.only(top: 10),
                      padding: const EdgeInsets.all(10),
                      width: double.infinity,
                      decoration: BoxDecoration(
                        color: AppColors.surfaceContainerLow,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'FROM ICR',
                            style: MentoringText.pill.copyWith(color: AppColors.outline, letterSpacing: 0.8),
                          ),
                          const SizedBox(height: 3),
                          Text(r.outcomeNote!, style: MentoringText.body),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
    ];
    return LoadedList(
      loading: loading,
      error: failed,
      errorTitle: 'Unable to Load My Reports',
      onRefresh: () => c.refreshTab(MyTab.reports),
      // A report a notice named is built wherever it sits, so it can be brought into view.
      cacheExtent: focusId == null ? null : 4000,
      children: loading || failed != null ? const [] : children,
    );
  }
}
