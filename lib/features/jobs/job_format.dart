import '../career/application_logic.dart' show AppStatus;
import '../career/career_format.dart' show formatDay;
import 'employer/applicants_controller.dart' show stageWord;
import 'job_models.dart';

/// "₹18L - ₹25L / yr", as the design writes a salary; null when hidden.
String? salaryLabel(Job job) {
  if (!job.salaryVisible) return null;
  final values = [?job.salaryMin, ?job.salaryMax].where((v) => v > 0).toList();
  if (values.isEmpty) return null;
  final period = switch (job.salaryPeriod) {
    'MONTHLY' => '/ mo',
    'HOURLY' => '/ hr',
    _ => '/ yr',
  };
  return '${values.map(_short).join(' - ')} $period';
}

String _short(double n) {
  String trim(double v) => v == v.roundToDouble() ? v.toInt().toString() : v.toStringAsFixed(1);
  if (n >= 1e7) return '₹${trim(n / 1e7)}Cr';
  if (n >= 1e5) return '₹${trim(n / 1e5)}L';
  if (n >= 1e3) return '₹${trim(n / 1e3)}K';
  return '₹${n.round()}';
}

/// "Posted 3 Days Ago", as the website's job page writes it.
String? postedAgo(DateTime? at, [DateTime? now]) {
  if (at == null) return null;
  final days = (now ?? DateTime.now()).difference(at).inDays;
  if (days <= 0) return 'Posted Today';
  if (days == 1) return 'Posted Yesterday';
  if (days < 30) return 'Posted $days Days Ago';
  final months = days ~/ 30;
  return 'Posted $months Month${months == 1 ? '' : 's'} Ago';
}

/// The count after "Posted 3 Days Ago": "142 Applicants" or "310 Views" when the
/// API tells (only the job's own team gets either), else "2 Openings".
String? applicantsOrOpenings(Job job) {
  if (job.applicants != null) return '${job.applicants} Applicant${job.applicants == 1 ? '' : 's'}';
  if (job.views != null) return '${job.views} View${job.views == 1 ? '' : 's'}';
  if (job.openings != null && job.openings! > 0) return '${job.openings} Opening${job.openings == 1 ? '' : 's'}';
  return null;
}

/// "8+ years" / "3–7 years" for a requirement line.
String? experienceLabel(Job job) {
  final min = job.experienceMin;
  final max = job.experienceMax;
  if (min == null && max == null) return null;
  if (min != null && max != null && max > min) return '$min–$max years';
  if (min != null && min > 0) return '$min+ years';
  if (max != null) return 'Up to $max years';
  return null;
}

/// "3–7 Yrs Exp", "8+ Yrs Exp", "Up to 5 Yrs Exp", "Freshers Welcome": the job page's experience chip, as the
/// website's `experienceRange` (`formatExperienceRange`) words it, in Title Case.
String? experienceChip(Job job) {
  final min = job.experienceMin;
  final max = job.experienceMax;
  if (min != null && max != null) return min == 0 && max == 0 ? 'Freshers Welcome' : '$min–$max Yrs Exp';
  if (min != null) return min == 0 ? 'Freshers Welcome' : '$min+ Yrs Exp';
  if (max != null) return 'Up to $max Yrs Exp';
  return null;
}

/// A shift (`SHIFT_PREFERENCE_LABELS`): "Day Shift".
String? shiftLabel(String? shift) => switch (shift) {
  'DAY' => 'Day Shift',
  'NIGHT' => 'Night Shift',
  'ROTATIONAL' => 'Rotational Shifts',
  'FLEXIBLE' => 'Flexible Shifts',
  _ => null,
};

/// A seniority (`SENIORITY_LABELS`): "Mid-Level".
String? seniorityLabel(String? seniority) => switch (seniority) {
  'INTERN' => 'Intern',
  'JUNIOR' => 'Junior',
  'MID' => 'Mid-Level',
  'SENIOR' => 'Senior',
  'LEAD' => 'Lead',
  'DIRECTOR' => 'Director',
  'EXECUTIVE' => 'Executive',
  _ => null,
};

/// "Apply by 12 Jan 2027" while the closing date is still ahead; null once it has passed (the page then says
/// "Applications Closed").
String? applyByLabel(Job job, DateTime now) {
  final deadline = job.applyDeadline;
  if (deadline == null || deadline.isBefore(now)) return null;
  return 'Apply by ${formatDay(deadline, year: true)}';
}

/// Where the member's own application stands, in a job seeker's words, for My Jobs: the career tracker's rule
/// (`statusOf` in `career/application_logic.dart`, the website's `applicationsModel.statusOf`) on what My Jobs holds of
/// the application, so My Jobs and My Applications, which read the same `GET /applications/mine`, word it alike. An
/// APPLIED one the hiring team has opened ([viewedAt]) is "Viewed", and an offer the member turned down (the newest
/// offer's [offerStatus] is DECLINED) is "Offer Declined" though the stage stays OFFER; a stage the app does not know
/// yet is "Applied", as the tracker has it. The job page's chip says the stage itself instead ([appliedLabel]).
AppStatus seekerStatus(String stage, {DateTime? viewedAt, String? offerStatus}) => switch (stage) {
  'WITHDRAWN' => AppStatus.withdrawn,
  'REJECTED' => AppStatus.notSelected,
  'HIRED' => AppStatus.hired,
  'OFFER' => offerStatus == 'DECLINED' ? AppStatus.offerDeclined : AppStatus.offer,
  'INTERVIEW' => AppStatus.interviewing,
  'SCREENING' => AppStatus.inReview,
  _ => viewedAt != null ? AppStatus.viewed : AppStatus.applied,
};

/// The job page's chip for the member's application, as the website's job page words it (`JobDetailPane`: "Applied",
/// else "Applied — interview"): "Applied" while that is the stage, else "Applied • Interview", in the names the hiring
/// team's lists give the stages ([stageWord]).
String appliedLabel(String? stage) => stage == null || stage == 'APPLIED' ? 'Applied' : 'Applied • ${stageWord(stage)}';

/// "8,400+ employees" from the API's size bucket.
String? companySizeLabel(String? size) => switch (size) {
  null || '' => null,
  '500+' => '500+ employees',
  _ => '$size employees',
};

/// A company type as the design words it ("Real Estate").
String? companyKindLabel(String? type) => switch (type) {
  'CORPORATE' => 'Corporate Occupier',
  'FACILITY_MANAGEMENT' => 'Facility Management',
  'SUPPLIER' => 'Supplier',
  'CONSULTANT' => 'Consultancy',
  'REAL_ESTATE' => 'Real Estate',
  'TRAINING_INSTITUTE' => 'Training Institute',
  _ => null,
};

/// A company's industry (`Company.industry`, a `JOB_INDUSTRIES` key) as the
/// design words a tagline: "Commercial Real Estate Services".
String? companyIndustryLabel(String? key) => switch (key) {
  'CRE_SERVICES' => 'Commercial Real Estate Services',
  'FM_SERVICES' => 'Facility Management Services',
  'CORPORATE_OCCUPIER' => 'Corporate Occupier',
  'DEVELOPER' => 'Developer & Builder',
  'REIT_INVESTOR' => 'REIT & Investor',
  'COWORKING' => 'Coworking & Flexible Space',
  'RETAIL_MALL' => 'Retail & Malls',
  'HOSPITALITY' => 'Hospitality',
  'HEALTHCARE' => 'Healthcare',
  'DATA_CENTRE' => 'Data Centres',
  'MANUFACTURING' => 'Manufacturing & Industrial',
  'LOGISTICS' => 'Logistics & Warehousing',
  'EDUCATION' => 'Education',
  'BFSI' => 'Banking & Financial Services',
  'TECHNOLOGY' => 'Technology',
  'PUBLIC_SECTOR' => 'Government & Public Sector',
  _ => null,
};

/// The first sentence of a company's description, when it is short enough to
/// stand as a tagline under the name (one line of the sheet's header).
String? shortFirstSentence(String? text, {int maxChars = 56}) {
  final plain = text?.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (plain == null || plain.isEmpty) return null;
  final end = RegExp(r'[.!?](\s|$)').firstMatch(plain)?.start;
  final sentence = (end == null ? plain : plain.substring(0, end)).trim();
  return sentence.isEmpty || sentence.length > maxChars ? null : sentence;
}

/// Numbers with thousands separators: 8400 → "8,400".
String groupThousands(int n) => n.toString().replaceAllMapped(RegExp(r'(\d)(?=(\d{3})+$)'), (m) => '${m[1]},');

/// A job description's HTML, as blocks the sheet can draw: paragraphs,
/// headings and list items.
class DescriptionBlock {
  const DescriptionBlock.paragraph(this.text) : kind = BlockKind.paragraph;
  const DescriptionBlock.heading(this.text) : kind = BlockKind.heading;
  const DescriptionBlock.item(this.text) : kind = BlockKind.item;

  final BlockKind kind;
  final String text;
}

enum BlockKind { paragraph, heading, item }

List<DescriptionBlock> descriptionBlocks(String? html) {
  if (html == null || html.trim().isEmpty) return const [];
  final blocks = <DescriptionBlock>[];
  final tag = RegExp(r'<(/?)(p|li|h[1-6]|div|br|ul|ol)\b[^>]*>', caseSensitive: false);
  var buffer = StringBuffer();
  var kind = BlockKind.paragraph;
  void flush() {
    final text = _plain(buffer.toString());
    if (text.isNotEmpty) {
      blocks.add(switch (kind) {
        BlockKind.heading => DescriptionBlock.heading(text),
        BlockKind.item => DescriptionBlock.item(text),
        BlockKind.paragraph => DescriptionBlock.paragraph(text),
      });
    }
    buffer = StringBuffer();
  }

  var last = 0;
  for (final m in tag.allMatches(html)) {
    buffer.write(html.substring(last, m.start));
    last = m.end;
    final closing = m[1] == '/';
    final name = m[2]!.toLowerCase();
    if (name == 'br') {
      buffer.write('\n');
      continue;
    }
    if (name == 'ul' || name == 'ol') {
      flush();
      kind = BlockKind.paragraph;
      continue;
    }
    flush();
    if (closing) {
      kind = BlockKind.paragraph;
    } else {
      kind = name == 'li' ? BlockKind.item : (name.startsWith('h') ? BlockKind.heading : BlockKind.paragraph);
    }
  }
  buffer.write(html.substring(last));
  flush();
  // A plain-text description with blank lines between paragraphs.
  if (blocks.length == 1 && blocks.single.kind == BlockKind.paragraph && blocks.single.text.contains('\n\n')) {
    return blocks.single.text.split(RegExp(r'\n{2,}')).map((p) => DescriptionBlock.paragraph(p.trim())).toList();
  }
  return blocks;
}

String _plain(String html) => html
    .replaceAll(RegExp(r'<[^>]+>'), '')
    .replaceAll('&nbsp;', ' ')
    .replaceAll('&amp;', '&')
    .replaceAll('&lt;', '<')
    .replaceAll('&gt;', '>')
    .replaceAll('&quot;', '"')
    .replaceAll('&#39;', "'")
    .replaceAll(RegExp(r'[ \t]+'), ' ')
    .replaceAll(RegExp(r' *\n *'), '\n')
    .trim();
