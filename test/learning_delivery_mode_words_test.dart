import 'package:flutter_test/flutter_test.dart';
import 'package:icr_mobile/features/learning/course_framework.dart' show deliveryModeText;
import 'package:icr_mobile/features/learning_workspace/workspace_models.dart' show ClassMode;
import 'package:icr_mobile/features/partner_console/partner_console_models.dart' show deliveryModeLabel;

/// A delivery mode reads the same wherever the app shows it: on a learner's course pages, on the class calendar and
/// in the partner console, in the website's words (`LEARNING_DELIVERY_MODE_LABELS`, packages/shared/src/enums.ts).
void main() {
  const website = {
    'VIRTUAL': 'Virtual — live online',
    'ONLINE': 'Online — self-paced',
    'IN_PERSON': 'In person',
    'HYBRID': 'Hybrid',
  };

  test('the learner, the class calendar and the partner console word each mode as the website does', () {
    for (final MapEntry(:key, :value) in website.entries) {
      expect(deliveryModeText(key), value, reason: 'learner $key');
      expect(deliveryModeLabel(key), value, reason: 'partner console $key');
      expect(ClassMode.fromApi(key).label, value, reason: 'class calendar $key');
    }
  });

  test('a course that states its delivery in its own words keeps them', () {
    expect(deliveryModeText('Face to face and live virtual training'), 'Face to face and live virtual training');
    expect(deliveryModeLabel('Virtual live training'), 'Virtual live training');
  });
}
