/// The description's helpers: the Key Requirement Details (the website's `requirementDetails.ts`, ported) and
/// [withoutEmptyPrompts] (from its `checklistRules.ts`).
///
/// The details suppliers usually ask before they can price a facility service are asked as fields of their own
/// (owner's call, 3 Nov 2026), not as lines the buyer adds to the description. The API still stores one description,
/// so the answers travel as labelled lines at its top ("Frequency: Daily"), followed by whatever else the buyer wrote.
/// The labels and choices written there are English, like the rest of a requirement's stored text: the supplier reads
/// them. [splitDescription] reads them back for an edit and for "Post a similar requirement".
library;

/// The six details, in page order.
enum DetailId { scope, size, frequency, start, hours, sites }

/// How long each answer may be (`DETAIL_MAX`).
const detailMax = <DetailId, int>{
  DetailId.scope: 1000,
  DetailId.size: 120,
  DetailId.frequency: 40,
  DetailId.start: 10,
  DetailId.hours: 120,
  DetailId.sites: 3,
};

/// The label each answer is stored under (`STORED_LABEL`).
const _storedLabel = <DetailId, String>{
  DetailId.scope: 'Scope of work',
  DetailId.size: 'Size or quantity',
  DetailId.frequency: 'Frequency',
  DetailId.start: 'Start date',
  DetailId.hours: 'Working hours',
  DetailId.sites: 'Number of sites',
};

/// The frequency choices, by id; the English is what is stored (`FREQUENCIES`).
const frequencies = <String, String>{
  'oneOff': 'One-off',
  'daily': 'Daily',
  'weekly': 'Weekly',
  'fortnightly': 'Fortnightly',
  'monthly': 'Monthly',
  'quarterly': 'Quarterly',
  'annually': 'Annually',
  'roundTheClock': '24x7',
};

/// What the form shows for each frequency, in Title Case (the website's `frequencies.*` words).
const frequencyLabels = <String, String>{
  'oneOff': 'One-Off',
  'daily': 'Daily',
  'weekly': 'Weekly',
  'fortnightly': 'Fortnightly',
  'monthly': 'Monthly',
  'quarterly': 'Quarterly',
  'annually': 'Annually',
  'roundTheClock': '24×7',
};

/// The answers. Each is optional; `frequency` is an id of [frequencies]; `start` is a day, `YYYY-MM-DD`.
class RequirementDetails {
  const RequirementDetails({
    this.scope = '',
    this.size = '',
    this.frequency = '',
    this.start = '',
    this.hours = '',
    this.sites = '',
  });

  static const empty = RequirementDetails();

  final String scope;
  final String size;
  final String frequency;
  final String start;
  final String hours;
  final String sites;

  String operator [](DetailId id) => switch (id) {
    DetailId.scope => scope,
    DetailId.size => size,
    DetailId.frequency => frequency,
    DetailId.start => start,
    DetailId.hours => hours,
    DetailId.sites => sites,
  };

  /// The same answers with [id] set to [value].
  RequirementDetails withValue(DetailId id, String value) => RequirementDetails(
    scope: id == DetailId.scope ? value : scope,
    size: id == DetailId.size ? value : size,
    frequency: id == DetailId.frequency ? value : frequency,
    start: id == DetailId.start ? value : start,
    hours: id == DetailId.hours ? value : hours,
    sites: id == DetailId.sites ? value : sites,
  );

  /// How many are answered.
  int get answered => detailLines(this).length;

  @override
  bool operator ==(Object other) => other is RequirementDetails && DetailId.values.every((id) => this[id] == other[id]);

  @override
  int get hashCode => Object.hashAll([for (final id in DetailId.values) this[id]]);

  @override
  String toString() =>
      'RequirementDetails(${[for (final id in DetailId.values) '${id.name}: ${this[id]}'].join(', ')})';
}

const _months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];

/// "2026-11-15" → "15 Nov 2026": a calendar day, read the same in every timezone.
String _storedDay(String iso) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(iso);
  if (m == null) return iso;
  return '${int.parse(m[3]!)} ${_months[int.parse(m[2]!) - 1]} ${m[1]}';
}

/// "15 Nov 2026" → "2026-11-15", or null for anything else.
String? _dayFromStored(String text) {
  final m = RegExp(r'^(\d{1,2}) ([A-Z][a-z]{2}) (\d{4})$').firstMatch(text.trim());
  final month = m == null ? -1 : _months.indexOf(m[2]!);
  if (m == null || month < 0) return null;
  return '${m[3]}-${'${month + 1}'.padLeft(2, '0')}-${m[1]!.padLeft(2, '0')}';
}

/// A day as the details hold it: `YYYY-MM-DD`.
String detailDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-${'${day.month}'.padLeft(2, '0')}-${'${day.day}'.padLeft(2, '0')}';

/// A held day back as a date, or null.
DateTime? detailDate(String value) {
  final m = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(value.trim());
  return m == null ? null : DateTime(int.parse(m[1]!), int.parse(m[2]!), int.parse(m[3]!));
}

/// An answer as it is stored after its label.
String _storedValue(DetailId id, String value) {
  final v = value.trim();
  if (id == DetailId.frequency) return frequencies[v] ?? v;
  if (id == DetailId.start) return _storedDay(v);
  // A scope written over several lines stays one line after its label.
  return id == DetailId.scope ? v.replaceAll(RegExp(r'\s*\n\s*'), '; ') : v;
}

/// The answers given, as labelled lines.
List<String> detailLines(RequirementDetails? details) => [
  for (final id in DetailId.values)
    if ((details?[id] ?? '').trim().isNotEmpty) '${_storedLabel[id]}: ${_storedValue(id, details![id])}',
];

/// Whether any detail is answered.
bool hasDetails(RequirementDetails? details) => detailLines(details).isNotEmpty;

/// The description as sent: the answered details, then what the buyer wrote, a blank line between.
String composeDescription(RequirementDetails? details, String text) {
  final lines = detailLines(details).join('\n');
  final rest = text.trim();
  return [lines, rest].where((s) => s.isNotEmpty).join('\n\n');
}

/// A stored description taken apart again: each labelled line this form wrote goes back to its field, and everything
/// else stays text. A line it cannot read back (a date in another form, a frequency not on the list) stays text, so
/// nothing is lost.
({RequirementDetails details, String text}) splitDescription(String description) {
  final values = <DetailId, String>{};
  final kept = <String>[];
  for (final line in description.split('\n')) {
    final id = DetailId.values.where((d) => line.startsWith('${_storedLabel[d]}: ')).firstOrNull;
    final value = id == null ? '' : line.substring(_storedLabel[id]!.length + 2).trim();
    String? read;
    if (id != null && value.isNotEmpty && (values[id] ?? '').isEmpty) {
      read = switch (id) {
        DetailId.frequency => frequencies.entries.where((f) => f.value == value).firstOrNull?.key,
        DetailId.start => _dayFromStored(value),
        DetailId.sites => RegExp(r'^\d{1,3}$').hasMatch(value) ? value : null,
        _ => value,
      };
    }
    if (id != null && read != null) {
      values[id] = read;
    } else {
      kept.add(line);
    }
  }
  return (
    details: RequirementDetails(
      scope: values[DetailId.scope] ?? '',
      size: values[DetailId.size] ?? '',
      frequency: values[DetailId.frequency] ?? '',
      start: values[DetailId.start] ?? '',
      hours: values[DetailId.hours] ?? '',
      sites: values[DetailId.sites] ?? '',
    ),
    text: kept.join('\n').replaceFirst(RegExp(r'^\n+'), '').trim(),
  );
}

/// What is wrong with each answer, by detail: too long, a start day before [today], a number of sites outside 1-999.
Map<DetailId, String> detailProblems(RequirementDetails details, {required DateTime today}) {
  final out = <DetailId, String>{};
  for (final id in DetailId.values) {
    final v = details[id];
    if (v.length > detailMax[id]!) out[id] = 'Use at most ${detailMax[id]} characters';
  }
  final start = detailDate(details.start);
  if (!out.containsKey(DetailId.start) && start != null && start.isBefore(today)) {
    out[DetailId.start] = 'Pick today or a later date';
  }
  final sites = details.sites.trim();
  if (!out.containsKey(DetailId.sites) && sites.isNotEmpty) {
    final n = int.tryParse(sites);
    if (n == null || n < 1 || n > 999) out[DetailId.sites] = 'Enter a number from 1 to 999';
  }
  return out;
}

final _labelOnly = RegExp(r'^[^\n:]{1,60}:[ \t]*$');
final _labelled = RegExp(r'^[^\n:]{1,60}:');

/// The text without the prompt lines nobody answered ("Service frequency:" with nothing after it), which older
/// descriptions still carry. A label-only line still introduces content when the line below it is not another label
/// ("Scope of work:" over a list), so only one followed by nothing, a blank line or another label goes. Used before a
/// requirement is sent.
String withoutEmptyPrompts(String text) {
  final lines = text.split('\n');
  final kept = <String>[];
  for (final (i, line) in lines.indexed) {
    if (!_labelOnly.hasMatch(line)) {
      kept.add(line);
      continue;
    }
    final next = lines.skip(i + 1).where((l) => l.trim().isNotEmpty).firstOrNull;
    final below = i + 1 < lines.length ? lines[i + 1] : null;
    if (next != null && below != null && below.trim().isNotEmpty && !_labelled.hasMatch(next)) kept.add(line);
  }
  return kept.join('\n').replaceAll(RegExp(r'\n{3,}'), '\n\n').trim();
}
