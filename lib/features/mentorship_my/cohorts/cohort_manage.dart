import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_client.dart';
import '../../../core/util/links.dart' show showMessage;
import '../loader.dart';
import '../mentoring_links.dart';
import '../mentoring_models.dart';
import '../pairing_forms.dart' show SharePicker, pickShareFile;
import '../widgets/forms.dart' show showTextSheet;
import '../widgets/kit.dart';
import 'cohort_composer.dart';
import 'cohort_controller.dart';
import 'cohort_library.dart';
import 'cohort_models.dart';
import 'cohort_pair_sheet.dart';
import 'cohort_repository.dart';

/// The organiser's page of one cohort (the website's `ProgrammeManage`, `/mentorship/mentor/programmes/<slug>`): the
/// cohort's name and state, its public page, Edit, Publish or Close Intake; then the mentees' and mentors'
/// applications to accept, decline and pair; then the cohort library. Closing a cohort and issuing its certificates
/// stays with ICR staff, as on the website.
class CohortManageScreen extends StatefulWidget {
  const CohortManageScreen({super.key, required this.slug, this.links, this.repository, this.pickFile, this.onBack});

  final String slug;
  final MentorshipLinks? links;
  final CohortOrganiserRepository? repository;

  /// The library's file chooser: the phone's by default, a test's stand-in otherwise.
  final SharePicker? pickFile;
  final VoidCallback? onBack;

  @override
  State<CohortManageScreen> createState() => _CohortManageScreenState();
}

class _CohortManageScreenState extends State<CohortManageScreen> {
  late final CohortManageController _c;
  late final MentorshipLinks _links;

  @override
  void initState() {
    super.initState();
    final repository = widget.repository ?? CohortOrganiserRepository(api: context.read<ApiClient>());
    _links = MentorshipLinks.of(context, widget.links);
    _c = CohortManageController(repository, widget.slug)..load();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _c,
      builder: (context, _) {
        final c = _c.cohort.data;
        return MentoringPage(
          title: 'Manage Cohort',
          onBack: widget.onBack,
          onBell: () => _links.notifications(context),
          body: LoadedList(
            loading: _c.cohort.loading && c == null,
            error: c == null ? _c.cohort.error : null,
            errorTitle: 'Unable to Load This Cohort',
            onRefresh: _c.load,
            children: c == null ? const [] : _content(context, c),
          ),
        );
      },
    );
  }

  List<Widget> _content(BuildContext context, CohortDetail c) {
    if (!c.canOrganise) {
      return [const Callout(text: 'Only this cohort\'s organisers can manage it.', tone: PillTone.amber)];
    }
    final (nextLabel, next) = switch (c.status) {
      CohortStatus.draft => ('Publish — Open Applications', CohortStatus.open),
      CohortStatus.open => ('Close Intake — Start the Cohort', CohortStatus.running),
      _ => (null, null),
    };
    return [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(child: Text(c.name, style: MentoringText.hero)),
          const SizedBox(width: 10),
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: StatusPill(c.statusLabel, tone: c.tone),
          ),
        ],
      ),
      MetaLine(icon: LucideIcons.users, text: c.countsLine),
      ActionWrap(
        children: [
          QuietButton(
            key: const ValueKey('cohort-public-page'),
            label: 'Public Page',
            icon: LucideIcons.externalLink,
            onPressed: () => _links.openSite(context, '/mentorship/programmes/${c.slug}'),
          ),
          QuietButton(
            key: const ValueKey('cohort-edit'),
            label: 'Edit',
            icon: LucideIcons.pencil,
            onPressed: _c.savingStatus ? null : () => _edit(c),
          ),
          // The longest label fits a phone's row; on a narrow screen or with large text it shrinks, never spills.
          if (next != null && nextLabel != null)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: SolidButton(
                key: const ValueKey('cohort-status-action'),
                label: nextLabel,
                busy: _c.savingStatus,
                onPressed: () => _setStatus(next),
              ),
            ),
        ],
      ),
      if (c.status == CohortStatus.draft)
        const Callout(text: 'This cohort is a draft. Nobody can see or apply to it until you publish it.'),
      if (c.status == CohortStatus.running)
        const Callout(text: 'ICR staff close a cohort and issue its certificates. Tell us when you are finished.'),
      ..._side('Mentees', _c.mentees),
      ..._side('Mentors', _c.mentors),
      const SizedBox(height: 4),
      CohortLibrarySection(controller: _c, links: _links, pickFile: widget.pickFile ?? pickShareFile),
    ];
  }

  /// One side's applications, in the API's order (waiting first), each with what can be done about it.
  List<Widget> _side(String title, Loader<List<CohortEnrolment>> side) {
    final rows = side.data;
    return [
      SectionTitle(title: title),
      if (rows == null && side.error != null)
        EmptyNote(
          compact: true,
          icon: LucideIcons.cloudOff,
          title: 'Unable to Load $title',
          body: side.error!,
          action: 'Try Again',
          onAction: side.load,
        )
      else if (rows == null)
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Center(child: SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2.2))),
        )
      else if (rows.isEmpty)
        const EmptyNote(
          compact: true,
          icon: LucideIcons.inbox,
          title: 'No Applications Yet',
          body: 'They appear here as they arrive.',
        )
      else
        for (final e in rows)
          _EnrolmentRow(
            key: ValueKey('enrolment-${e.id}'),
            enrolment: e,
            busy: _c.deciding.contains(e.id),
            onAccept: () => _accept(e),
            onDecline: () => _decline(e),
            onPair: () => _pair(e),
          ),
    ];
  }

  Future<void> _setStatus(CohortStatus next) async {
    final refusal = await _c.setStatus(next);
    if (!mounted) return;
    showMessage(context, refusal ?? (next == CohortStatus.open ? 'Published.' : 'The cohort has started.'));
  }

  Future<void> _edit(CohortDetail c) async {
    final saved = await editCohort(context, c, repository: _c.repository);
    if (!saved || !mounted) return;
    showMessage(context, 'Saved.');
    await _c.cohort.load();
  }

  Future<void> _accept(CohortEnrolment e) async {
    final refusal = await _c.accept(e);
    if (mounted) showMessage(context, refusal ?? 'Accepted.');
  }

  Future<void> _decline(CohortEnrolment e) async {
    final first = e.person.firstName.trim();
    final sent = await showTextSheet(
      context,
      title: 'Decline This Application',
      subtitle: '${first.isEmpty ? 'They are' : '$first is'} shown this verbatim, so write it to them.',
      label: 'Reason',
      submitLabel: 'Decline',
      danger: true,
      maxLength: 1000,
      onSend: (note) async => note.isEmpty ? 'Give a reason. The applicant is shown it verbatim.' : _c.decline(e, note),
    );
    if (sent && mounted) showMessage(context, 'Declined.');
  }

  Future<void> _pair(CohortEnrolment mentee) async {
    final paired = await showCohortPairSheet(context, controller: _c, mentee: mentee);
    if (paired && mounted) showMessage(context, 'Paired.');
  }
}

/// One application: the person and their line, the state, why they applied (in quotes, for the organisers), the
/// reason given with a decision, and Accept and Decline while it waits, or Pair for an accepted mentee.
class _EnrolmentRow extends StatelessWidget {
  const _EnrolmentRow({
    super.key,
    required this.enrolment,
    required this.busy,
    required this.onAccept,
    required this.onDecline,
    required this.onPair,
  });

  final CohortEnrolment enrolment;
  final bool busy;
  final VoidCallback onAccept;
  final VoidCallback onDecline;
  final VoidCallback onPair;

  @override
  Widget build(BuildContext context) {
    final e = enrolment;
    final waiting = e.status == CohortEnrolmentStatus.applied;
    final pairable = e.status == CohortEnrolmentStatus.accepted && e.role == ProgrammeRole.mentee;
    return MentoringCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonRow(
            person: e.person,
            trailing: StatusPill(e.status.label, tone: e.status.tone),
          ),
          if (e.motivation != null)
            Padding(
              padding: const EdgeInsets.only(left: 50, top: 6),
              child: Text('“${e.motivation}”', style: MentoringText.quote),
            ),
          if (e.decisionNote != null)
            Padding(
              padding: const EdgeInsets.only(left: 50, top: 4),
              child: Text('Reason given: ${e.decisionNote}', style: MentoringText.meta),
            ),
          if (waiting || pairable)
            Padding(
              padding: const EdgeInsets.only(left: 50),
              child: ActionWrap(
                top: 10,
                children: [
                  if (waiting) ...[
                    QuietButton(
                      key: ValueKey('accept-${e.id}'),
                      label: 'Accept',
                      icon: LucideIcons.check,
                      onPressed: busy ? null : onAccept,
                    ),
                    QuietButton(
                      key: ValueKey('decline-${e.id}'),
                      label: 'Decline',
                      icon: LucideIcons.x,
                      onPressed: busy ? null : onDecline,
                    ),
                  ],
                  if (pairable)
                    QuietButton(
                      key: ValueKey('pair-${e.id}'),
                      label: 'Pair',
                      icon: LucideIcons.handshake,
                      onPressed: onPair,
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
