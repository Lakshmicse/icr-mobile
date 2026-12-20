import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../core/theme/app_colors.dart';
import '../career/career_widgets.dart' show CareerNotice, StatusPill;
import '../jobs/employer/interview_brief_models.dart' show interviewModeWord;
import 'hire_dashboard_controller.dart';
import 'hire_models.dart';
import 'hire_words.dart';
import 'widgets/dashboard_parts.dart';
import 'widgets/hire_kit.dart';
import 'widgets/panel_interview_row.dart' show panelStatusTone;
import 'widgets/period_picker.dart';

/// The hiring manager's Hire dashboard (the website's `HiringManagerDashboard`): a welcome, the period, four
/// figures about their panels, two quick actions and the rounds to come.
class InterviewerDashboard extends StatelessWidget {
  const InterviewerDashboard({
    super.key,
    required this.controller,
    required this.onOpenInterview,
    required this.onMyInterviews,
    required this.onMessages,
    required this.onJob,
    required this.onLink,
    this.pickRange,
  });

  final HireDashboardController controller;
  final ValueChanged<String> onOpenInterview;
  final VoidCallback onMyInterviews;
  final VoidCallback onMessages;

  /// A job's page, by its id.
  final ValueChanged<String> onJob;

  /// A round's call link.
  final ValueChanged<Uri> onLink;
  final RangePicker? pickRange;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    final stats = c.stats;
    String figure(int Function() read) => stats == null ? statLoading : '${read()}';
    final upcoming = c.upcoming.take(6).toList();
    return Column(
      key: const ValueKey('interviewer-dashboard'),
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                welcomeBack(c.viewer?.firstName),
                key: const ValueKey('interviewer-welcome'),
                style: HireText.heading,
              ),
              const SizedBox(height: 2),
              Text(interviewerDashboard, style: HireText.body),
              const SizedBox(height: 10),
              PeriodPicker(value: c.period, onChanged: c.setPeriod, today: c.now, pickRange: pickRange),
            ],
          ),
        ),
        const SizedBox(height: 12),
        const HireRule(),
        _Stats(
          values: [
            ('stat-upcoming', statUpcoming, figure(() => stats!.upcoming)),
            ('stat-held', statHeld, figure(() => stats!.held)),
            ('stat-feedback-given', statFeedbackGiven, figure(() => stats!.feedbackGiven)),
            ('stat-awaiting', statAwaiting, figure(() => stats!.awaiting)),
          ],
        ),
        QuickActionRows(
          actions: [
            QuickAction(
              id: 'my-interviews',
              label: quickMyInterviews,
              icon: LucideIcons.calendarDays,
              onTap: onMyInterviews,
            ),
            QuickAction(id: 'messages', label: quickMessages, icon: LucideIcons.messageSquare, onTap: onMessages),
          ],
        ),
        // Headed as the board's list, so the first figure's "Upcoming Interviews" is not said twice.
        const HireHeading(title: upcomingTitle),
        const HireRule(),
        if (c.interviewsLoading && c.interviews == null)
          const SectionSpinner()
        else if (c.interviews == null)
          CareerNotice(
            key: const ValueKey('interviewer-error'),
            icon: LucideIcons.cloudOff,
            title: loadInterviewsFailed,
            body: c.interviewsError ?? '',
            action: tryAgain,
            onAction: c.reloadInterviews,
          )
        else if (upcoming.isEmpty)
          const CareerNotice(
            key: ValueKey('interviewer-empty'),
            icon: LucideIcons.calendarX,
            title: noScheduledTitle,
            body: noScheduledBody,
          )
        else
          for (final iv in upcoming) ...[
            _InterviewerRow(interview: iv, onOpen: onOpenInterview, onJob: onJob, onLink: onLink),
            const HireRule(),
          ],
      ],
    );
  }
}

/// The four figures two by two, hairlines between them; "—" while the panels load.
class _Stats extends StatelessWidget {
  const _Stats({required this.values});

  final List<(String, String, String)> values;

  @override
  Widget build(BuildContext context) {
    final rows = [for (var i = 0; i < values.length; i += 2) values.sublist(i, i + 2)];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final row in rows) ...[
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (final (i, (key, label, value)) in row.indexed) ...[
                  if (i > 0) const VerticalDivider(width: 1, thickness: 1, color: AppColors.cardRule),
                  Expanded(
                    child: Padding(
                      key: ValueKey(key),
                      padding: const EdgeInsets.fromLTRB(16, 12, 12, 12),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(label, style: HireText.bodyStrong),
                          const SizedBox(height: 2),
                          Text(value, key: ValueKey('$key-value'), style: HireText.figure),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const HireRule(),
        ],
      ],
    );
  }
}

/// A round to come on the interviewer's list: the round (which opens its page), the candidate and the job (which
/// opens the job), when, and the mode (which opens the call when there is a link) beside the status.
class _InterviewerRow extends StatelessWidget {
  const _InterviewerRow({required this.interview, required this.onOpen, required this.onJob, required this.onLink});

  final PanelInterview interview;
  final ValueChanged<String> onOpen;
  final ValueChanged<String> onJob;
  final ValueChanged<Uri> onLink;

  @override
  Widget build(BuildContext context) {
    final iv = interview;
    final app = iv.application;
    final name = app?.candidateName ?? '';
    final jobId = app?.jobId;
    final jobTitle = app?.jobTitle;
    final link = iv.meetingLink;
    final mode = StatusPill(interviewModeWord(iv.mode), icon: link == null ? null : LucideIcons.video);
    return Padding(
      key: ValueKey('interviewer-row-${iv.id}'),
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            key: ValueKey('interviewer-open-${iv.id}'),
            onTap: () => onOpen(iv.id),
            child: Text(iv.title ?? roundWord(iv.round), style: HireText.link),
          ),
          const SizedBox(height: 2),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Text(name.isEmpty ? emDash : name, style: HireText.bodyStrong),
              Text(' · ', style: HireText.body),
              if (jobId != null && jobTitle != null)
                InkWell(
                  key: ValueKey('interviewer-job-${iv.id}'),
                  onTap: () => onJob(jobId),
                  child: Text(jobTitle, style: HireText.body.copyWith(color: AppColors.primary)),
                )
              else
                Text(jobTitle ?? emDash, style: HireText.body),
            ],
          ),
          Text(interviewWhen(iv.scheduledAt), style: HireText.meta),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (link != null)
                InkWell(
                  key: ValueKey('interviewer-mode-${iv.id}'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: () {
                    final uri = Uri.tryParse(link);
                    if (uri != null) onLink(uri);
                  },
                  child: mode,
                )
              else
                KeyedSubtree(key: ValueKey('interviewer-mode-${iv.id}'), child: mode),
              StatusPill(panelStatusWord(iv.status), tone: panelStatusTone(iv.status)),
            ],
          ),
        ],
      ),
    );
  }
}
