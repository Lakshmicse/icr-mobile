/// How a course or a batch is taught, in the website's words (`LEARNING_DELIVERY_MODE_LABELS`,
/// `packages/shared/src/enums.ts`), by the key the API stores. The one map the learner's course pages, the class
/// calendar and the partner console all read, so a mode reads the same wherever it is shown. A chip sets these words
/// in Title Case; a sentence or a list keeps them as they are.
library;

const learningDeliveryModeLabels = <String, String>{
  'VIRTUAL': 'Virtual — live online',
  'ONLINE': 'Online — self-paced',
  'IN_PERSON': 'In person',
  'HYBRID': 'Hybrid',
};
