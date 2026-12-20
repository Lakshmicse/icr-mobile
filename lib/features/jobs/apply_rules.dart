/// What an application may need beyond the note and the answers, ported from `@icr/shared`
/// (`enums.ts`, `profile-rules.ts`, `linkedin.ts`), which the API runs on the same input, so
/// the form can ask first and refuse locally what the API would refuse.
library;

/// The groups a posting can be opened to (`JOB_DIVERSITY_CATEGORY_LABELS`), in the app's Title Case.
const diversityLabels = <String, String>{
  'WOMEN': 'Women',
  'WOMEN_RETURNING': 'Women Returning to Work',
  'EX_DEFENCE': 'Ex-Defence Personnel',
  'DIFFERENTLY_ABLED': 'Persons with Disabilities',
  'LGBTQ': 'LGBTQ+',
};

const _audience = <String, String>{
  'WOMEN': 'women',
  'WOMEN_RETURNING': 'women returning to work',
  'EX_DEFENCE': 'ex-defence',
  'DIFFERENTLY_ABLED': 'differently-abled',
  'LGBTQ': 'LGBTQ+',
};

/// "women or ex-defence candidates".
String diversityAudienceSentence(Iterable<String> categories) {
  final nouns = {for (final c in categories) ?_audience[c]};
  return nouns.isEmpty ? 'these candidates' : '${nouns.join(' or ')} candidates';
}

/// The gender a posting is restricted to (`JobGenderPreference` to `Gender`); null when open to anyone.
String? genderRequiredBy(String? preference) => switch (preference) {
  'MALE' => 'MAN',
  'FEMALE' => 'WOMAN',
  'OTHER' => 'NON_BINARY',
  _ => null,
};

/// "This role accepts applications only from female candidates.": the API's own refusal
/// (`validation.gender.onlyFor.*`, `genderOnlyMessage`), so the form can say it before the API does.
String? genderOnlySentence(String? preference) => switch (genderRequiredBy(preference)) {
  'MAN' => 'This role accepts applications only from male candidates.',
  'WOMAN' => 'This role accepts applications only from female candidates.',
  'NON_BINARY' => 'This role accepts applications only from non-binary people.',
  _ => null,
};

/// The genders a person can give (`GENDER_LABELS`), in the website's order.
const genderChoices = <(String, String)>[
  ('WOMAN', 'Female'),
  ('MAN', 'Male'),
  ('NON_BINARY', 'Non-Binary'),
  ('PREFER_NOT_TO_SAY', 'Prefer Not to Say'),
];

/// Whether a gender on file is locked (`genderIsLocked`): once a person holds a gender a posting can match, only ICR
/// support changes it. "Prefer not to say" and no gender stay open.
bool genderIsLocked(String? gender) => gender == 'WOMAN' || gender == 'MAN' || gender == 'NON_BINARY';

/// Whether someone of [gender] may apply to a posting with [preference] (`genderMeetsPreference`).
bool genderMeetsPreference(String? preference, String? gender) {
  final wanted = genderRequiredBy(preference);
  return wanted == null || gender == wanted;
}

/// "Female Only": the chip a gender-specific posting shows (`JobDetailPane`'s `genderOnly`); null when open to anyone.
String? jobGenderOnlyChip(String? preference) => switch (preference) {
  'MALE' => 'Male Only',
  'FEMALE' => 'Female Only',
  'OTHER' => 'Other / Non-Binary Only',
  _ => null,
};

const _womenGroups = {'WOMEN', 'WOMEN_RETURNING'};

/// Whether [next] declares a women's group that [previous] did not hold (`addsWomenGroup`).
bool addsWomenGroup(Iterable<String> next, [Iterable<String> previous = const []]) =>
    next.any((c) => _womenGroups.contains(c) && !previous.contains(c));

/// "Declaring Women…": the line over the gender choice when a women's group is ticked while the gender is open.
const womenGroupsAskGender =
    'Declaring “Women” or “Women Returning to Work” needs your gender on your profile. Choose it to apply.';

/// Why a declaration cannot go with a gender (`diversityProblems`); null when it can. [previous] is what was on file.
String? womenGroupProblem(String? gender, Iterable<String> identities, [Iterable<String> previous = const []]) {
  if (gender == 'MAN' && identities.any(_womenGroups.contains)) {
    return '“Women” and “Women Returning to Work” do not go with the gender Male. Change one of them.';
  }
  if (!genderIsLocked(gender) && addsWomenGroup(identities, previous)) {
    return 'To declare “Women” or “Women Returning to Work”, first set your gender to Female or Non-Binary.';
  }
  return null;
}

/// Whether a posting names its disability types (`showsDisabilityTypes`): only one opened to persons with
/// disabilities alone, since beside another group the line reads as if it applied to everyone.
bool showsDisabilityTypes(Iterable<String> categories) {
  final unique = categories.toSet();
  return unique.length == 1 && unique.contains('DIFFERENTLY_ABLED');
}

const _womenPerks = [
  'Maternity leaves',
  'Onsite creche facility',
  'Flexi working',
  'Work from home',
  'Childcare assistance',
  'New parents policy',
];

/// The perks the composer suggests for each group (`DIVERSITY_PERK_SUGGESTIONS`): how a posting's perks are told apart.
const diversityPerkSuggestions = <String, List<String>>{
  'WOMEN': _womenPerks,
  'WOMEN_RETURNING': _womenPerks,
  'EX_DEFENCE': [
    'Veteran hiring program',
    'Transition assistance program',
    'Military leave policy',
    'Flexi working',
    'Veteran mentorship program',
    'Disability and PTSD support',
  ],
  'DIFFERENTLY_ABLED': [
    'Accessible workspace',
    'Assistive technologies',
    'Disability inclusion hiring program',
    'Flexi working',
    'Employee Assistance Program (EAP)',
  ],
  'LGBTQ': [
    'Gender-neutral washrooms',
    'Same-sex partner benefits',
    'Gender affirmation & transition support',
    'Inclusive health insurance for partners',
    'LGBTQ+ employee resource group',
    'Anti-discrimination & anti-harassment policy',
    'Flexi working',
  ],
};

String _perkKey(String perk) => perk.trim().toLowerCase();

/// A posting's perks under the group each is for (`groupDiversityPerks`): a perk goes to the one group that suggests
/// it; one two groups suggest ("Flexi working"), or one typed in, goes to the null group, listed last. With one group or
/// none everything is one null group. Empty groups are left out.
List<({String? category, List<String> perks})> groupDiversityPerks(List<String> perks, List<String> categories) {
  final groups = categories.toSet().toList();
  if (groups.length < 2) {
    return perks.isEmpty
        ? const []
        : [
            (category: null, perks: [...perks]),
          ];
  }
  final byGroup = <String?, List<String>>{};
  for (final perk in perks) {
    final key = _perkKey(perk);
    final owners = groups.where((c) => (diversityPerkSuggestions[c] ?? const []).any((p) => _perkKey(p) == key));
    final owner = owners.length == 1 ? owners.single : null;
    (byGroup[owner] ??= []).add(perk);
  }
  return [
    for (final c in <String?>[...groups, null])
      if (byGroup.containsKey(c)) (category: c, perks: byGroup[c]!),
  ];
}

// --- résumé files ------------------------------------------------------------------------------------------------

/// What a résumé file may be (`RESUME_ACCEPT`): a PDF, a Word document or an image.
const resumeExtensions = ['pdf', 'doc', 'docx', 'png', 'jpg', 'jpeg', 'webp'];

/// Up to 10 MB (`RESUME_MAX_BYTES`).
const resumeMaxBytes = 10 * 1024 * 1024;

/// How many résumés a member keeps (`MAX_RESUMES_PER_USER`).
const maxResumes = 5;

/// The sentence for a file the upload refuses (`ApplyDialog.uploadFailed`).
const resumeUploadFailed = 'The upload failed. Use a PDF, Word document or image up to 10 MB.';

/// Why a file cannot be a résumé (`resumeFileProblem`): 'wrongType', 'tooBig', or null when it can.
String? resumeFileProblem(String name, int size) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  if (!resumeExtensions.contains(ext)) return 'wrongType';
  if (size > resumeMaxBytes) return 'tooBig';
  return null;
}

/// "PDF", "DOCX", "JPG": what a stored résumé is, from its path (`resumeFormat`); "FILE" when the path does not say.
String resumeFormat(String fileUrl) {
  final path = fileUrl.split('?').first;
  final dot = path.lastIndexOf('.');
  final ext = dot < 0 ? '' : path.substring(dot + 1);
  return RegExp(r'^[a-z0-9]{2,5}$', caseSensitive: false).hasMatch(ext) ? ext.toUpperCase() : 'FILE';
}

/// The title a new upload is saved under: the file's name without its extension (as the website), "Résumé" when
/// that is shorter than the API's 2 characters, and no longer than its 120.
String resumeTitleFrom(String fileName) {
  final title = fileName.replaceFirst(RegExp(r'\.[^.]+$'), '').trim();
  if (title.length < 2) return 'Résumé';
  return title.length > 120 ? title.substring(0, 120).trim() : title;
}

final _linkedinHosts = RegExp(r'^(?:[a-z0-9-]+\.)*linkedin\.com$|^lnkd\.in$');

/// The https link of a LinkedIn profile, or null when the text is not one
/// (`normalizeLinkedInUrl`): a scheme is optional, a bare host is not a profile.
String? normalizeLinkedIn(String? raw) {
  final trimmed = raw?.trim() ?? '';
  if (trimmed.isEmpty) return null;
  final withScheme = RegExp(r'^[a-zA-Z][a-zA-Z0-9+.-]*:').hasMatch(trimmed) ? trimmed : 'https://$trimmed';
  final url = Uri.tryParse(withScheme);
  if (url == null || !url.hasAuthority) return null;
  if (url.scheme != 'https' && url.scheme != 'http') return null;
  if (!_linkedinHosts.hasMatch(url.host.toLowerCase())) return null;
  if (url.path.isEmpty || url.path == '/') return null;
  return 'https://${url.host.toLowerCase()}${url.path.replaceAll(RegExp(r'/+$'), '')}';
}

/// Why a LinkedIn link cannot be sent; null when it is empty (no link) or good.
String? linkedinProblem(String? raw) {
  if ((raw ?? '').trim().isEmpty) return null;
  return normalizeLinkedIn(raw) == null ? 'Enter your LinkedIn profile link, such as linkedin.com/in/your-name.' : null;
}
