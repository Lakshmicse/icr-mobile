import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../career/career_widgets.dart' show PillTone, StatusPill;
import '../hire_models.dart';
import '../hire_rules.dart';
import '../hire_words.dart';
import 'hire_kit.dart';

/// The tone of a round's status chip: Completed green, Cancelled and No Show red, the rest grey.
PillTone panelStatusTone(String status) => switch (status) {
  'COMPLETED' => PillTone.success,
  'CANCELLED' || 'NO_SHOW' => PillTone.danger,
  _ => PillTone.neutral,
};

/// One round on My Interviews, as the website's `InterviewRow`: who, for which job, when and where, its status, the
/// scorecard's state, and the buttons that open the interview's page, the call, the map and the résumé. Full width;
/// the list draws a hairline between rows.
class PanelInterviewRow extends StatelessWidget {
  const PanelInterviewRow({
    super.key,
    required this.interview,
    required this.now,
    required this.onOpen,
    required this.onGiveFeedback,
    required this.onLink,
    required this.onResume,
  });

  final PanelInterview interview;
  final DateTime now;

  /// "Open Interview": the interview's page.
  final VoidCallback onOpen;

  /// "Give Feedback": the interview's page, for its scorecard.
  final VoidCallback onGiveFeedback;

  /// "Join Meeting" and "Open in Google Maps": the address to open.
  final ValueChanged<Uri> onLink;

  /// "View Résumé": the file's address.
  final ValueChanged<String> onResume;

  @override
  Widget build(BuildContext context) {
    final iv = interview;
    final id = iv.id;
    final app = iv.application;
    final name = app?.candidateName ?? '';
    final facts = candidateFacts(app?.headline, app?.experienceYears);
    final status = shownStatus(iv);
    final state = panelState(iv, now);
    final address = interviewAddress(iv);
    final map = interviewMapUrl(iv);
    final resume = app?.resumeUrl;
    return Padding(
      key: ValueKey('panel-$id'),
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            candidateForJob(name.isEmpty ? candidateFallback : name, app?.jobTitle ?? ''),
            style: HireText.bodyStrong,
          ),
          if (facts != null) Text(facts, style: HireText.body),
          Text(roundLine(iv.round, iv.title, iv.scheduledAt, iv.mode), style: HireText.body),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              StatusPill(panelStatusWord(status), key: ValueKey('panel-status-$id'), tone: panelStatusTone(status)),
              ...switch (state) {
                PanelState.feedbackSubmitted => [
                  StatusPill(
                    feedbackSubmitted,
                    key: ValueKey('panel-feedback-submitted-$id'),
                    tone: PillTone.success,
                    icon: LucideIcons.check,
                  ),
                ],
                PanelState.scorecardOpens => [
                  OutlinedPill(scorecardOpensAfter, key: ValueKey('panel-scorecard-opens-$id')),
                ],
                PanelState.giveFeedback => [
                  HireButton(
                    key: ValueKey('panel-give-feedback-$id'),
                    label: giveFeedback,
                    filled: true,
                    onPressed: onGiveFeedback,
                  ),
                ],
                PanelState.none => const <Widget>[],
              },
            ],
          ),
          if (address != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(address, key: ValueKey('panel-address-$id'), style: HireText.body, softWrap: true),
            ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              HireButton(key: ValueKey('panel-open-$id'), label: openInterview, onPressed: onOpen),
              if (canJoin(iv, now))
                HireButton(
                  key: ValueKey('panel-join-$id'),
                  label: joinMeeting,
                  icon: LucideIcons.video,
                  onPressed: () {
                    final uri = Uri.tryParse(iv.meetingLink!);
                    if (uri != null) onLink(uri);
                  },
                ),
              if (map != null && canOpenMap(iv, now))
                HireButton(
                  key: ValueKey('panel-maps-$id'),
                  label: openInMaps,
                  icon: LucideIcons.mapPin,
                  onPressed: () {
                    final uri = Uri.tryParse(map);
                    if (uri != null) onLink(uri);
                  },
                ),
              if (resume != null)
                HireButton(
                  key: ValueKey('panel-resume-$id'),
                  label: viewResume,
                  icon: LucideIcons.eye,
                  onPressed: () => onResume(resume),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
