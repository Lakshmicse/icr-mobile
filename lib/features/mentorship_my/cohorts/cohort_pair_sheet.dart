import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import '../../../core/api/api_error.dart';
import '../mentoring_models.dart';
import '../widgets/kit.dart';
import 'cohort_controller.dart';
import 'cohort_models.dart';

/// Pairs one accepted mentee (the website's `PairDialog`): the cohort's accepted mentors, ranked for them by the
/// matching engine, each with up to three reasons and the score, and Pair on each. True once paired.
Future<bool> showCohortPairSheet(
  BuildContext context, {
  required CohortManageController controller,
  required CohortEnrolment mentee,
}) async {
  final paired = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: Colors.white,
    builder: (_) => _PairSheet(controller: controller, mentee: mentee),
  );
  return paired == true;
}

class _PairSheet extends StatefulWidget {
  const _PairSheet({required this.controller, required this.mentee});

  final CohortManageController controller;
  final CohortEnrolment mentee;

  @override
  State<_PairSheet> createState() => _PairSheetState();
}

class _PairSheetState extends State<_PairSheet> {
  List<MatchSuggestion>? _suggestions;
  Map<String, CohortEnrolment> _mentors = const {};
  String? _loadError;
  String? _problem;
  String? _pairing;

  @override
  void initState() {
    super.initState();
    _load();
  }

  /// The ranking and the accepted mentors' names, read together as the website reads them.
  Future<void> _load() async {
    setState(() => _loadError = null);
    try {
      final results = await Future.wait<Object>([
        widget.controller.suggestionsFor(widget.mentee),
        widget.controller.acceptedMentors(),
      ]);
      if (!mounted) return;
      setState(() {
        _suggestions = results[0] as List<MatchSuggestion>;
        _mentors = {for (final m in results[1] as List<CohortEnrolment>) m.id: m};
      });
    } catch (e) {
      if (mounted) setState(() => _loadError = ApiError.from(e).message);
    }
  }

  Future<void> _pair(String mentorEnrolmentId) async {
    setState(() {
      _pairing = mentorEnrolmentId;
      _problem = null;
    });
    final refusal = await widget.controller.pair(widget.mentee, mentorEnrolmentId);
    if (!mounted) return;
    if (refusal != null) {
      setState(() {
        _pairing = null;
        _problem = refusal;
      });
      return;
    }
    Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final goal = widget.mentee.goalSummary;
    final suggestions = _suggestions;
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: SingleChildScrollView(
          child: Column(
            key: const ValueKey('pair-sheet'),
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Pair ${widget.mentee.person.name}', style: MentoringText.formTitle),
              if (goal != null) Callout(text: goal),
              const SizedBox(height: 8),
              if (_loadError != null)
                EmptyNote(
                  compact: true,
                  icon: LucideIcons.cloudOff,
                  title: 'Unable to Load the Mentors',
                  body: _loadError!,
                  action: 'Try Again',
                  onAction: _load,
                )
              else if (suggestions == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Center(
                    child: SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.4)),
                  ),
                )
              else if (suggestions.isEmpty)
                const EmptyNote(
                  compact: true,
                  icon: LucideIcons.users,
                  title: 'No Mentors Accepted Yet',
                  body: 'Accept a mentor onto the cohort first. Pairing only offers people already on it.',
                )
              else
                for (final s in suggestions)
                  _SuggestionRow(
                    key: ValueKey('suggestion-${s.mentorEnrolmentId}'),
                    suggestion: s,
                    mentor: _mentors[s.mentorEnrolmentId],
                    busy: _pairing == s.mentorEnrolmentId,
                    onPair: _pairing == null ? () => _pair(s.mentorEnrolmentId) : null,
                  ),
              if (_problem != null) ...[const SizedBox(height: 10), Text(_problem!, style: MentoringText.error)],
              const SizedBox(height: 14),
              Align(
                alignment: Alignment.centerRight,
                child: QuietButton(
                  key: const ValueKey('pair-close'),
                  label: 'Close',
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One ranked mentor: who they are (the cohort's accepted mentors name them; "Mentor" when the list does not), the
/// score, up to three reasons (each with its detail on a long press), and Pair.
class _SuggestionRow extends StatelessWidget {
  const _SuggestionRow({super.key, required this.suggestion, required this.mentor, required this.busy, this.onPair});

  final MatchSuggestion suggestion;
  final CohortEnrolment? mentor;
  final bool busy;
  final VoidCallback? onPair;

  static const _unnamed = Person(id: '', firstName: 'Mentor', lastName: '');

  @override
  Widget build(BuildContext context) {
    final s = suggestion;
    final score = s.scoreLabel;
    return MentoringCard(
      padding: const EdgeInsets.symmetric(vertical: 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          PersonRow(
            person: mentor?.person ?? _unnamed,
            trailing: score == null ? null : StatusPill(score, tone: PillTone.blue),
          ),
          if (s.signals.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(left: 50, top: 8),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final g in s.signals.take(3))
                    g.detail == null ? StatusPill(g.label) : Tooltip(message: g.detail!, child: StatusPill(g.label)),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 50),
            child: ActionWrap(
              top: 10,
              children: [
                SolidButton(
                  key: ValueKey('pair-with-${s.mentorEnrolmentId}'),
                  label: 'Pair',
                  icon: LucideIcons.handshake,
                  busy: busy,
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
