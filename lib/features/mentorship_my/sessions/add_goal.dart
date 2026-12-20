import 'package:flutter/material.dart';

import '../mentoring_models.dart';
import '../mentoring_repository.dart';
import '../pairing_controller.dart';
import '../pairing_forms.dart' show GoalForm;
import '../widgets/forms.dart' show showFormSheet;
import '../widgets/kit.dart';

/// "Add Goal" on a side's Goals tab: with one live pairing it opens that pairing's goal form; with more, a sheet titled
/// [chooseTitle] ("Choose a Mentee", "Choose a Mentor") lists them first. The form names the person the goal is with,
/// since nothing else on the tab does. True when a goal was added.
Future<bool> showAddGoalFlow(
  BuildContext context, {
  required MentoringRepository repository,
  required List<Pairing> pairings,
  required String chooseTitle,
}) async {
  if (pairings.isEmpty) return false;
  final pairing = pairings.length == 1
      ? pairings.single
      : await showModalBottomSheet<Pairing>(
          context: context,
          showDragHandle: true,
          isScrollControlled: true,
          // A list longer than the screen stops under the status bar, as a form sheet does.
          useSafeArea: true,
          backgroundColor: Colors.white,
          builder: (sheet) => _ChoosePairing(title: chooseTitle, pairings: pairings),
        );
  if (pairing == null || !context.mounted) return false;
  final controller = PairingController(repository, pairing.id);
  try {
    return await showFormSheet(
      context,
      (_) => GoalForm(controller: controller, withName: pairing.counterpart.firstName),
    );
  } finally {
    controller.dispose();
  }
}

class _ChoosePairing extends StatelessWidget {
  const _ChoosePairing({required this.title, required this.pairings});

  final String title;
  final List<Pairing> pairings;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(title, style: MentoringText.formTitle),
            const SizedBox(height: 6),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final p in pairings)
                    MentoringCard(
                      key: ValueKey('choose-${p.id}'),
                      onTap: () => Navigator.pop(context, p),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      child: PersonRow(person: p.counterpart),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
