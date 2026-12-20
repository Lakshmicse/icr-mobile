/// The person's own account, as the API describes it: their profile
/// (`GET /users/me/profile` and the career lists), other members' public
/// pages (`GET /members/:id`), the companies they belong to (`GET /me/companies`)
/// and their settings. Field names follow the API's.
library;

String? _str(Object? v) {
  if (v is! String) return null;
  final t = v.trim();
  return t.isEmpty ? null : t;
}

int? _int(Object? v) => v is num ? v.toInt() : (v is String ? int.tryParse(v) : null);

List<String> _strings(Object? v) => [
  for (final s in (v as List? ?? const []))
    if (s is String && s.trim().isNotEmpty) s.trim(),
];

Map<String, dynamic> _map(Object? v) => v is Map ? v.cast<String, dynamic>() : const {};

/// "Leave this field as it is", for a `copyWith` whose nullable fields are cleared by passing null.
const Object _keep = Object();

// --- lookups ---------------------------------------------------------------------------------------------------

/// A city from the masters (`GET /locations/cities`).
class CityOption {
  const CityOption({required this.id, required this.name, this.state});

  final String id;
  final String name;
  final String? state;

  /// "Pune, Maharashtra", as the website's pickers write a place.
  String get label => state == null ? name : '$name, $state';

  factory CityOption.fromJson(Map<String, dynamic> json) => CityOption(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    state: _str(_map(json['state'])['name']),
  );

  @override
  bool operator ==(Object other) => other is CityOption && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

/// A company page on ICR, as a search finds it (`GET /companies?search=`).
class CompanyHit {
  const CompanyHit({required this.id, required this.name, this.city, this.logoUrl});

  final String id;
  final String name;
  final String? city;
  final String? logoUrl;

  factory CompanyHit.fromJson(Map<String, dynamic> json) => CompanyHit(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    city: _str(json['city']),
    logoUrl: _str(json['logoUrl']),
  );
}

// --- career history --------------------------------------------------------------------------------------------

/// The company page a role links to (`LinkedCompanyRefDto`).
class LinkedCompany {
  const LinkedCompany({required this.id, required this.name, this.logoUrl});

  final String id;
  final String name;
  final String? logoUrl;

  static LinkedCompany? fromJson(Object? json) {
    final m = _map(json);
    if (m['id'] is! String) return null;
    return LinkedCompany(id: m['id'] as String, name: m['name'] as String? ?? '', logoUrl: _str(m['logoUrl']));
  }
}

/// One role in the person's career history (`ExperienceDto`). [id] is null
/// for a role not saved yet.
class Experience {
  const Experience({
    this.id,
    required this.title,
    required this.organisation,
    this.company,
    this.employmentType,
    this.city,
    this.industryKeys = const [],
    required this.startYear,
    this.startMonth,
    this.endYear,
    this.endMonth,
    this.isCurrent = false,
    this.description,
    this.logoUrl,
  });

  final String? id;
  final String title;
  final String organisation;
  final LinkedCompany? company;
  final String? employmentType;
  final String? city;
  final List<String> industryKeys;
  final int startYear;
  final int? startMonth;
  final int? endYear;
  final int? endMonth;
  final bool isCurrent;
  final String? description;

  /// The employer's logo: the linked page's, or one ICR matched by name.
  final String? logoUrl;

  /// The role as `PUT /profile/experience` takes it (`cleanExperience` on the
  /// website): trimmed, empty strings left out, no end for a current role.
  Map<String, dynamic> toRow() => {
    'title': title.trim(),
    'organisation': organisation.trim(),
    'companyId': ?company?.id,
    'employmentType': ?employmentType,
    if (city != null && city!.trim().isNotEmpty) 'city': city!.trim(),
    'industryKeys': industryKeys,
    'startYear': startYear,
    'startMonth': ?startMonth,
    if (!isCurrent) 'endYear': ?endYear,
    if (!isCurrent) 'endMonth': ?endMonth,
    'isCurrent': isCurrent,
    if (description != null && description!.trim().isNotEmpty) 'description': description!.trim(),
  };

  factory Experience.fromJson(Map<String, dynamic> json) => Experience(
    id: json['id'] as String?,
    title: json['title'] as String? ?? '',
    organisation: json['organisation'] as String? ?? '',
    company: LinkedCompany.fromJson(json['company']),
    employmentType: _str(json['employmentType']),
    city: _str(json['city']),
    industryKeys: _strings(json['industryKeys']),
    startYear: _int(json['startYear']) ?? DateTime.now().year,
    startMonth: _int(json['startMonth']),
    endYear: _int(json['endYear']),
    endMonth: _int(json['endMonth']),
    isCurrent: json['isCurrent'] == true,
    description: _str(json['description']),
    // The API names it `organisationLogoUrl`: the linked page's logo, or one ICR matched by name.
    logoUrl: _str(json['organisationLogoUrl']) ?? _str(json['logoUrl']) ?? _str(_map(json['company'])['logoUrl']),
  );

  Experience copyWith({String? id}) => Experience(
    id: id ?? this.id,
    title: title,
    organisation: organisation,
    company: company,
    employmentType: employmentType,
    city: city,
    industryKeys: industryKeys,
    startYear: startYear,
    startMonth: startMonth,
    endYear: endYear,
    endMonth: endMonth,
    isCurrent: isCurrent,
    description: description,
    logoUrl: logoUrl,
  );
}

/// One qualification (`EducationDto`).
class Education {
  const Education({
    this.id,
    required this.institution,
    this.university,
    this.degree,
    this.fieldOfStudy,
    this.startYear,
    this.endYear,
    this.grade,
  });

  final String? id;
  final String institution;
  final String? university;
  final String? degree;
  final String? fieldOfStudy;
  final int? startYear;
  final int? endYear;
  final String? grade;

  /// As `PUT /profile/education` takes it (`cleanEducation`).
  Map<String, dynamic> toRow() {
    String? t(String? v) => v == null || v.trim().isEmpty ? null : v.trim();
    return {
      'institution': institution.trim(),
      'university': ?t(university),
      'degree': ?t(degree),
      'fieldOfStudy': ?t(fieldOfStudy),
      'startYear': ?startYear,
      'endYear': ?endYear,
      'grade': ?t(grade),
    };
  }

  factory Education.fromJson(Map<String, dynamic> json) => Education(
    id: json['id'] as String?,
    institution: json['institution'] as String? ?? '',
    university: _str(json['university']),
    degree: _str(json['degree']),
    fieldOfStudy: _str(json['fieldOfStudy']),
    startYear: _int(json['startYear']),
    endYear: _int(json['endYear']),
    grade: _str(json['grade']),
  );
}

/// A pause in a career (`CareerBreakDto`).
class CareerBreak {
  const CareerBreak({
    this.id,
    required this.reason,
    required this.startYear,
    this.startMonth,
    this.endYear,
    this.endMonth,
    this.isCurrent = false,
    this.description,
  });

  final String? id;
  final String reason;
  final int startYear;
  final int? startMonth;
  final int? endYear;
  final int? endMonth;
  final bool isCurrent;
  final String? description;

  Map<String, dynamic> toRow() => {
    'reason': reason,
    'startYear': startYear,
    'startMonth': ?startMonth,
    if (!isCurrent) 'endYear': ?endYear,
    if (!isCurrent) 'endMonth': ?endMonth,
    'isCurrent': isCurrent,
    if (description != null && description!.trim().isNotEmpty) 'description': description!.trim(),
  };

  factory CareerBreak.fromJson(Map<String, dynamic> json) => CareerBreak(
    id: json['id'] as String?,
    reason: json['reason'] as String? ?? 'OTHER',
    startYear: _int(json['startYear']) ?? DateTime.now().year,
    startMonth: _int(json['startMonth']),
    endYear: _int(json['endYear']),
    endMonth: _int(json['endMonth']),
    isCurrent: json['isCurrent'] == true,
    description: _str(json['description']),
  );
}

/// The five links on a profile (`SocialLinksDto`).
class ProfileLinks {
  const ProfileLinks({this.linkedin, this.website, this.twitter, this.github, this.portfolio});

  final String? linkedin;
  final String? website;
  final String? twitter;
  final String? github;
  final String? portfolio;

  static const labels = {
    'linkedinUrl': 'LinkedIn',
    'websiteUrl': 'Website',
    'twitterUrl': 'X (Twitter)',
    'githubUrl': 'GitHub',
    'portfolioUrl': 'Portfolio',
  };

  Map<String, String?> toMap() => {
    'linkedinUrl': linkedin,
    'websiteUrl': website,
    'twitterUrl': twitter,
    'githubUrl': github,
    'portfolioUrl': portfolio,
  };

  /// The links that are set, by their key.
  Map<String, String> get present => {
    for (final e in toMap().entries)
      if (e.value != null) e.key: e.value!,
  };

  factory ProfileLinks.fromJson(Map<String, dynamic> json) => ProfileLinks(
    linkedin: _str(json['linkedinUrl']),
    website: _str(json['websiteUrl']),
    twitter: _str(json['twitterUrl']),
    github: _str(json['githubUrl']),
    portfolio: _str(json['portfolioUrl']),
  );
}

/// A certificate or licence on the profile (`CredentialDto`).
class Credential {
  const Credential({
    required this.id,
    required this.source,
    required this.name,
    this.code,
    this.issuer,
    this.issuedAt,
    this.expiresAt,
    this.expired = false,
    this.status,
    this.credentialUrl,
    this.fileUrl,
    this.fileName,
    this.reviewNote,
    this.certificateId,
    this.href,
  });

  final String id;

  /// `ICR_EXAM`, `ICR_MENTORING` (both issued by ICR, read-only) or `EXTERNAL`.
  final String source;
  final String name;
  final String? code;
  final String? issuer;
  final String? issuedAt;
  final String? expiresAt;
  final bool expired;

  /// `SELF_DECLARED`, `PENDING`, `VERIFIED` or `REJECTED`.
  final String? status;
  final String? credentialUrl;
  final String? fileUrl;
  final String? fileName;
  final String? reviewNote;
  final String? certificateId;

  /// The website page of a credential ICR issued ("/learning/certificates/capital-planning-foundation").
  final String? href;

  bool get editable => source == 'EXTERNAL';

  String get sourceLabel => switch (source) {
    'ICR_EXAM' => 'Issued by ICR',
    'ICR_MENTORING' => 'Earned mentoring',
    _ => 'External credential',
  };

  String? get statusLabel => !editable
      ? null
      : switch (status) {
          'VERIFIED' => 'Verified',
          'PENDING' => 'Certificate on file',
          'SELF_DECLARED' => 'Self-declared',
          'REJECTED' => 'Not accepted',
          _ => null,
        };

  factory Credential.fromJson(Map<String, dynamic> json) => Credential(
    id: json['id'] as String,
    source: json['source'] as String? ?? 'EXTERNAL',
    name: json['name'] as String? ?? '',
    code: _str(json['code']),
    issuer: _str(json['issuer']),
    issuedAt: _str(json['issuedAt']),
    expiresAt: _str(json['expiresAt']),
    expired: json['expired'] == true,
    status: _str(json['status']),
    credentialUrl: _str(json['credentialUrl']),
    fileUrl: _str(json['fileUrl']),
    fileName: _str(json['fileName']),
    reviewNote: _str(json['reviewNote']),
    certificateId: _str(json['certificateId']),
    href: _str(json['href']),
  );
}

/// What a credential form sends (`UpsertCredentialDto`): blanks are left out.
class CredentialDraft {
  const CredentialDraft({
    required this.name,
    this.issuer,
    this.issuedOn,
    this.expiresOn,
    this.credentialUrl,
    this.code,
    this.fileUrl,
    this.fileName,
  });

  final String name;
  final String? issuer;

  /// Calendar days.
  final DateTime? issuedOn;
  final DateTime? expiresOn;
  final String? credentialUrl;
  final String? code;
  final String? fileUrl;
  final String? fileName;

  static String? _t(String? v) => v == null || v.trim().isEmpty ? null : v.trim();

  /// A day as the website sends it: `new Date('YYYY-MM-DD').toISOString()`, midnight UTC.
  static String day(DateTime d) => DateTime.utc(d.year, d.month, d.day).toIso8601String();

  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'code': ?_t(code),
    'issuer': ?_t(issuer),
    if (issuedOn != null) 'issuedAt': day(issuedOn!),
    if (expiresOn != null) 'expiresAt': day(expiresOn!),
    'credentialUrl': ?_t(credentialUrl),
    'fileUrl': ?_t(fileUrl),
    'fileName': ?_t(fileName),
  };
}

/// The profile's completeness: a score and what is missing, in the API's words.
class Completeness {
  const Completeness({required this.score, this.missing = const []});

  final int score;
  final List<String> missing;

  factory Completeness.fromJson(Object? json) {
    final m = _map(json);
    return Completeness(score: _int(m['score']) ?? 0, missing: _strings(m['missing']));
  }
}

/// The person's own profile (`GET /users/me/profile`): the account row and the
/// default résumé, which holds the About summary and the skills.
class MyProfile {
  const MyProfile({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.role,
    this.profileSlug,
    this.designation,
    this.yearsExperience,
    this.languages = const [],
    this.workEmail,
    this.workEmailVerified = false,
    this.phone,
    this.phoneVerified = false,
    this.altPhone,
    this.birthMonth,
    this.birthDay,
    this.avatarUrl,
    this.coverImage,
    this.companyName,
    this.hasResume = false,
    this.jobTitle,
    this.summary,
    this.skills = const [],
    this.location,
    this.completeness = const Completeness(score: 0),
    this.preferences = JobPreferences.none,
    this.declaration = DiversityDeclaration.none,
  });

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final String role;
  final String? profileSlug;

  /// The headline under the name ("Facilities Manager").
  final String? designation;
  final int? yearsExperience;
  final List<String> languages;
  final String? workEmail;

  /// The work email was confirmed by a code.
  final bool workEmailVerified;

  /// E.164 ("+919876543210").
  final String? phone;
  final bool phoneVerified;
  final String? altPhone;

  /// The birthday, month (1–12) and day, no year; only the person sees it.
  final int? birthMonth;
  final int? birthDay;
  final String? avatarUrl;

  /// A ready-made cover's id or an uploaded `/uploads/...` image.
  final String? coverImage;

  /// The active company's name.
  final String? companyName;

  /// False for the roles that hold no résumé (staff): About and Skills are not theirs.
  final bool hasResume;
  final String? jobTitle;
  final String? summary;
  final List<String> skills;
  final String? location;
  final Completeness completeness;

  /// What they want next and "Ready for my next role" (the default résumé's); [JobPreferences.none] without one.
  final JobPreferences preferences;

  /// The private gender and groups (`User.gender`, `User.diversityIdentities`), never shown to employers.
  final DiversityDeclaration declaration;

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? email : n;
  }

  String get initials {
    final f = firstName.isNotEmpty ? firstName[0] : '';
    final l = lastName.isNotEmpty ? lastName[0] : '';
    final both = '$f$l'.toUpperCase();
    return both.isNotEmpty ? both : (email.isNotEmpty ? email[0].toUpperCase() : '?');
  }

  /// The headline the page shows: the designation, else the résumé's title.
  String? get headline => designation ?? jobTitle;

  /// "/members/pooja-professional", the public page.
  String get publicPath => '/members/${profileSlug ?? id}';

  /// This profile with the fields given changed (the sample member's writes). A nullable field passed as null is
  /// cleared; one left out keeps its value.
  MyProfile copyWith({
    String? firstName,
    String? lastName,
    Object? designation = _keep,
    Object? yearsExperience = _keep,
    List<String>? languages,
    Object? workEmail = _keep,
    bool? workEmailVerified,
    Object? phone = _keep,
    bool? phoneVerified,
    Object? altPhone = _keep,
    Object? avatarUrl = _keep,
    Object? coverImage = _keep,
    bool? hasResume,
    Object? jobTitle = _keep,
    Object? summary = _keep,
    List<String>? skills,
    Object? location = _keep,
    Completeness? completeness,
    JobPreferences? preferences,
    DiversityDeclaration? declaration,
  }) {
    T? pick<T>(Object? given, T? current) => identical(given, _keep) ? current : given as T?;
    return MyProfile(
      id: id,
      email: email,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      role: role,
      profileSlug: profileSlug,
      designation: pick<String>(designation, this.designation),
      yearsExperience: pick<int>(yearsExperience, this.yearsExperience),
      languages: languages ?? this.languages,
      workEmail: pick<String>(workEmail, this.workEmail),
      workEmailVerified: workEmailVerified ?? this.workEmailVerified,
      phone: pick<String>(phone, this.phone),
      phoneVerified: phoneVerified ?? this.phoneVerified,
      altPhone: pick<String>(altPhone, this.altPhone),
      birthMonth: birthMonth,
      birthDay: birthDay,
      avatarUrl: pick<String>(avatarUrl, this.avatarUrl),
      coverImage: pick<String>(coverImage, this.coverImage),
      companyName: companyName,
      hasResume: hasResume ?? this.hasResume,
      jobTitle: pick<String>(jobTitle, this.jobTitle),
      summary: pick<String>(summary, this.summary),
      skills: skills ?? this.skills,
      location: pick<String>(location, this.location),
      completeness: completeness ?? this.completeness,
      preferences: preferences ?? this.preferences,
      declaration: declaration ?? this.declaration,
    );
  }

  factory MyProfile.fromJson(Map<String, dynamic> json) {
    final user = _map(json['user']);
    final resume = json['resume'] is Map ? _map(json['resume']) : null;
    return MyProfile(
      id: user['id'] as String? ?? '',
      email: user['email'] as String? ?? '',
      firstName: user['firstName'] as String? ?? '',
      lastName: user['lastName'] as String? ?? '',
      role: user['role'] as String? ?? 'PROFESSIONAL',
      profileSlug: _str(user['profileSlug']),
      designation: _str(user['designation']),
      yearsExperience: _int(user['yearsExperience']),
      languages: _strings(user['languages']),
      workEmail: _str(user['workEmail']),
      workEmailVerified: user['workEmailVerified'] == true,
      phone: _str(user['phone']),
      phoneVerified: user['phoneVerified'] == true,
      altPhone: _str(user['altPhone']),
      birthMonth: _int(user['birthMonth']),
      birthDay: _int(user['birthDay']),
      avatarUrl: _str(user['avatarUrl']),
      coverImage: _str(user['coverImage']),
      companyName: _str(_map(json['company'])['name']),
      hasResume: resume != null,
      jobTitle: _str(resume?['jobTitle']),
      summary: _str(resume?['summary']),
      skills: _strings(resume?['skills']),
      location: _str(resume?['location']),
      completeness: Completeness.fromJson(json['completeness']),
      preferences: resume == null ? JobPreferences.none : JobPreferences.fromJson(resume),
      declaration: DiversityDeclaration.fromJson(user),
    );
  }
}

/// A file the API took (`POST /uploads`): the `/uploads/...` path to save.
class UploadedFile {
  const UploadedFile({required this.url, required this.name});

  final String url;
  final String name;
}

/// A photo the person chose on their phone, ready to upload.
class PickedPhoto {
  const PickedPhoto({required this.bytes, required this.name, this.mimeType});

  final List<int> bytes;
  final String name;

  /// `image/jpeg`, `image/png`, `image/webp`, a PDF or a Word document; read from [name] when null.
  final String? mimeType;

  /// Always explicit: the API refuses `application/octet-stream` for these uploads.
  String get contentType {
    if (mimeType != null) return mimeType!;
    final lower = name.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.doc')) return 'application/msword';
    if (lower.endsWith('.docx')) return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    return 'image/jpeg';
  }
}

// --- other members ---------------------------------------------------------------------------------------------

/// Followers and following, and whether the viewer follows (`follow` on a member).
class FollowState {
  const FollowState({required this.followers, required this.following, required this.viewerFollows});

  final int followers;
  final int following;
  final bool viewerFollows;

  factory FollowState.fromJson(Object? json) {
    final m = _map(json);
    return FollowState(
      followers: _int(m['followers']) ?? 0,
      following: _int(m['following']) ?? 0,
      viewerFollows: m['viewerFollows'] == true,
    );
  }

  FollowState copyWith({int? followers, bool? viewerFollows}) => FollowState(
    followers: followers ?? this.followers,
    following: following,
    viewerFollows: viewerFollows ?? this.viewerFollows,
  );
}

/// A credential as a public page lists it.
class PublicCredential {
  const PublicCredential({required this.name, this.code, this.issuer, this.issuedAt, this.url, this.verified = false});

  final String name;
  final String? code;
  final String? issuer;
  final String? issuedAt;
  final String? url;
  final bool verified;

  factory PublicCredential.fromJson(Map<String, dynamic> json) => PublicCredential(
    name: json['name'] as String? ?? '',
    code: _str(json['code']),
    issuer: _str(json['issuer']),
    issuedAt: _str(json['issuedAt']),
    url: _str(json['credentialUrl']),
    verified: json['status'] == 'VERIFIED',
  );
}

/// A chapter or council the member is in.
class MemberGroup {
  const MemberGroup({required this.slug, required this.name, this.city});

  final String slug;
  final String name;
  final String? city;

  factory MemberGroup.fromJson(Map<String, dynamic> json) =>
      MemberGroup(slug: json['slug'] as String? ?? '', name: json['name'] as String? ?? '', city: _str(json['city']));
}

/// Another member's public page (`GET /members/:id`; the id or the profile slug).
class MemberProfile {
  const MemberProfile({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.profileSlug,
    this.avatarUrl,
    this.coverImage,
    this.headline,
    this.city,
    this.companyName,
    this.companyLogoUrl,
    this.memberSince,
    this.about,
    this.skills = const [],
    this.languages = const [],
    this.yearsExperience,
    this.experience = const [],
    this.careerBreaks = const [],
    this.education = const [],
    this.links = const ProfileLinks(),
    this.credentials = const [],
    this.reputation = 0,
    this.threads = 0,
    this.replies = 0,
    this.acceptedAnswers = 0,
    this.chapters = const [],
    this.councils = const [],
    this.mentorProfileId,
    this.follow = const FollowState(followers: 0, following: 0, viewerFollows: false),
    this.isOwner = false,
    this.signedIn = false,
    this.readyForNextRole = false,
    this.blocked = false,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String? profileSlug;
  final String? avatarUrl;
  final String? coverImage;

  /// "Facilities Manager · Acme", from the current role.
  final String? headline;
  final String? city;
  final String? companyName;
  final String? companyLogoUrl;
  final String? memberSince;
  final String? about;
  final List<String> skills;
  final List<String> languages;
  final int? yearsExperience;
  final List<Experience> experience;
  final List<CareerBreak> careerBreaks;
  final List<Education> education;
  final ProfileLinks links;
  final List<PublicCredential> credentials;
  final int reputation;
  final int threads;
  final int replies;
  final int acceptedAnswers;
  final List<MemberGroup> chapters;
  final List<MemberGroup> councils;
  final String? mentorProfileId;
  final FollowState follow;

  /// The page is the viewer's own.
  final bool isOwner;

  /// The page was read with a session (`viewer` set).
  final bool signedIn;

  /// The viewer blocked this member (`viewer.blocked`, Nov 2026): the page then
  /// offers Unblock instead of Follow and Message.
  final bool blocked;
  final bool readyForNextRole;

  String get fullName {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? 'ICR member' : n;
  }

  String get initials {
    final f = firstName.isNotEmpty ? firstName[0] : '';
    final l = lastName.isNotEmpty ? lastName[0] : '';
    final both = '$f$l'.toUpperCase();
    return both.isEmpty ? '?' : both;
  }

  /// "/members/pooja-professional", the page on the website.
  String get sitePath => '/members/${profileSlug ?? id}';

  factory MemberProfile.fromJson(Map<String, dynamic> json) {
    final forum = _map(json['forum']);
    final viewer = json['viewer'] is Map ? _map(json['viewer']) : null;
    final company = _map(json['company']);
    List<Map<String, dynamic>> rows(String key) => [
      for (final r in (json[key] as List? ?? const []))
        if (r is Map) r.cast<String, dynamic>(),
    ];
    return MemberProfile(
      id: json['id'] as String,
      firstName: json['firstName'] as String? ?? '',
      lastName: json['lastName'] as String? ?? '',
      profileSlug: _str(json['profileSlug']),
      avatarUrl: _str(json['avatarUrl']),
      coverImage: _str(json['coverImage']),
      headline: _str(json['headline']),
      city: _str(json['city']),
      companyName: _str(company['name']),
      companyLogoUrl: _str(company['logoUrl']),
      memberSince: _str(json['memberSince']),
      about: _str(json['about']),
      skills: _strings(json['skills']),
      languages: _strings(json['languages']),
      yearsExperience: _int(json['yearsExperience']),
      experience: rows('experience').map(Experience.fromJson).toList(),
      careerBreaks: rows('careerBreaks').map(CareerBreak.fromJson).toList(),
      education: rows('education').map(Education.fromJson).toList(),
      links: ProfileLinks.fromJson(_map(json['links'])),
      credentials: rows('credentials').map(PublicCredential.fromJson).toList(),
      reputation: _int(forum['reputation']) ?? 0,
      threads: _int(forum['threads']) ?? 0,
      replies: _int(forum['replies']) ?? 0,
      acceptedAnswers: _int(forum['acceptedAnswers']) ?? 0,
      chapters: rows('chapters').map(MemberGroup.fromJson).toList(),
      councils: rows('councils').map(MemberGroup.fromJson).toList(),
      mentorProfileId: _str(json['mentorProfileId']),
      follow: FollowState.fromJson(json['follow']),
      isOwner: viewer?['isOwner'] == true,
      signedIn: viewer != null,
      blocked: viewer?['blocked'] == true,
      readyForNextRole: json['nextRole'] is Map,
    );
  }

  MemberProfile withFollow(FollowState next) => _with(follow: next);

  MemberProfile withBlocked(bool value) => _with(blocked: value);

  MemberProfile _with({FollowState? follow, bool? blocked}) => MemberProfile(
    id: id,
    firstName: firstName,
    lastName: lastName,
    profileSlug: profileSlug,
    avatarUrl: avatarUrl,
    coverImage: coverImage,
    headline: headline,
    city: city,
    companyName: companyName,
    companyLogoUrl: companyLogoUrl,
    memberSince: memberSince,
    about: about,
    skills: skills,
    languages: languages,
    yearsExperience: yearsExperience,
    experience: experience,
    careerBreaks: careerBreaks,
    education: education,
    links: links,
    credentials: credentials,
    reputation: reputation,
    threads: threads,
    replies: replies,
    acceptedAnswers: acceptedAnswers,
    chapters: chapters,
    councils: councils,
    mentorProfileId: mentorProfileId,
    follow: follow ?? this.follow,
    isOwner: isOwner,
    signedIn: signedIn,
    readyForNextRole: readyForNextRole,
    blocked: blocked ?? this.blocked,
  );
}

/// One of a member's discussions (`ForumThreadCardDto`, the fields a row needs).
class ForumPost {
  const ForumPost({
    required this.id,
    required this.slug,
    required this.title,
    this.excerpt,
    this.category,
    this.replyCount = 0,
    this.viewCount = 0,
    this.createdAt,
    this.lastActivityAt,
    this.answered = false,
  });

  final String id;
  final String slug;
  final String title;
  final String? excerpt;
  final String? category;
  final int replyCount;
  final int viewCount;
  final String? createdAt;
  final String? lastActivityAt;
  final bool answered;

  factory ForumPost.fromJson(Map<String, dynamic> json) => ForumPost(
    id: json['id'] as String,
    slug: json['slug'] as String? ?? json['id'] as String,
    title: json['title'] as String? ?? '',
    excerpt: _str(json['excerpt']),
    category: _str(_map(json['subcategory'])['name']) ?? _str(_map(json['category'])['name']),
    replyCount: _int(json['replyCount']) ?? 0,
    viewCount: _int(json['viewCount']) ?? 0,
    createdAt: _str(json['createdAt']),
    lastActivityAt: _str(json['lastActivityAt']),
    answered: json['hasAcceptedAnswer'] == true,
  );
}

// --- companies -------------------------------------------------------------------------------------------------

/// A company the person is a member of (`MyCompanyDto`).
class MyCompany {
  const MyCompany({
    required this.companyId,
    required this.name,
    required this.role,
    this.logoUrl,
    this.branchName,
    this.active = false,
    this.hasSupplierListing = false,
    this.city,
    this.state,
    this.industry,
    this.verified = false,
    this.joinedAt,
    this.memberCount = 1,
    this.soleAdmin = false,
    this.pendingJoinRequests,
  });

  final String companyId;
  final String name;
  final String role;
  final String? logoUrl;
  final String? branchName;

  /// The company the person is acting for now.
  final bool active;
  final bool hasSupplierListing;
  final String? city;
  final String? state;
  final String? industry;
  final bool verified;
  final String? joinedAt;
  final int memberCount;

  /// The person is its only admin: the API refuses Leave.
  final bool soleAdmin;
  final int? pendingJoinRequests;

  factory MyCompany.fromJson(Map<String, dynamic> json) => MyCompany(
    companyId: json['companyId'] as String,
    name: json['name'] as String? ?? '',
    role: json['role'] as String? ?? 'PROFESSIONAL',
    logoUrl: _str(json['logoUrl']),
    branchName: _str(json['branchName']),
    active: json['active'] == true,
    hasSupplierListing: json['hasSupplierListing'] == true,
    city: _str(json['city']),
    state: _str(json['state']),
    industry: _str(json['industry']),
    verified: json['verified'] == true,
    joinedAt: _str(json['joinedAt']),
    memberCount: _int(json['memberCount']) ?? 1,
    soleAdmin: json['soleAdmin'] == true,
    pendingJoinRequests: _int(json['pendingJoinRequests']),
  );
}

/// A request to join a company, waiting for its admins (`MyJoinRequestDto`).
class JoinRequest {
  const JoinRequest({
    required this.companyId,
    required this.name,
    required this.role,
    this.logoUrl,
    this.note,
    this.requestedAt,
  });

  final String companyId;
  final String name;
  final String role;
  final String? logoUrl;
  final String? note;
  final String? requestedAt;

  factory JoinRequest.fromJson(Map<String, dynamic> json) => JoinRequest(
    companyId: json['companyId'] as String,
    name: json['name'] as String? ?? '',
    role: json['role'] as String? ?? 'PROFESSIONAL',
    logoUrl: _str(json['logoUrl']),
    note: _str(json['note']),
    requestedAt: _str(json['requestedAt']),
  );
}

/// A place an admin added the person to, waiting for their answer (`MyInvitationDto`): nothing about their access
/// changes until they accept.
class CompanyInvitation {
  const CompanyInvitation({
    required this.companyId,
    required this.name,
    required this.role,
    this.logoUrl,
    this.branchName,
    this.invitedBy,
    this.invitedAt,
    this.learningRoles = const [],
  });

  final String companyId;
  final String name;
  final String role;
  final String? logoUrl;
  final String? branchName;

  /// The admin who added the person, "First Last", when still on ICR.
  final String? invitedBy;
  final String? invitedAt;
  final List<String> learningRoles;

  factory CompanyInvitation.fromJson(Map<String, dynamic> json) => CompanyInvitation(
    companyId: json['companyId'] as String,
    name: json['name'] as String? ?? '',
    role: json['role'] as String? ?? 'PROFESSIONAL',
    logoUrl: _str(json['logoUrl']),
    branchName: _str(json['branchName']),
    invitedBy: _str(json['invitedBy']),
    invitedAt: _str(json['invitedAt']),
    learningRoles: [
      for (final r in (json['learningRoles'] as List? ?? const []))
        if (r is String) r,
    ],
  );
}

/// `GET /me/companies`.
class MyCompanies {
  const MyCompanies({
    required this.personalRole,
    this.canJoinCompanies = true,
    this.companies = const [],
    this.requests = const [],
    this.invitations = const [],
  });

  final String personalRole;

  /// False for ICR staff, whose accounts are personal.
  final bool canJoinCompanies;
  final List<MyCompany> companies;
  final List<JoinRequest> requests;

  /// Companies whose admin added the person, newest first, waiting for them to accept or decline.
  final List<CompanyInvitation> invitations;

  /// The company being acted for, or null for the personal account.
  MyCompany? get active {
    for (final c in companies) {
      if (c.active) return c;
    }
    return null;
  }

  factory MyCompanies.fromJson(Map<String, dynamic> json) => MyCompanies(
    personalRole: json['personalRole'] as String? ?? 'PROFESSIONAL',
    canJoinCompanies: json['canJoinCompanies'] != false,
    companies: [
      for (final c in (json['companies'] as List? ?? const []))
        if (c is Map) MyCompany.fromJson(c.cast<String, dynamic>()),
    ],
    requests: [
      for (final r in (json['requests'] as List? ?? const []))
        if (r is Map) JoinRequest.fromJson(r.cast<String, dynamic>()),
    ],
    invitations: [
      for (final r in (json['invitations'] as List? ?? const []))
        if (r is Map) CompanyInvitation.fromJson(r.cast<String, dynamic>()),
    ],
  );

  MyCompanies copyWith({
    List<MyCompany>? companies,
    List<JoinRequest>? requests,
    List<CompanyInvitation>? invitations,
  }) => MyCompanies(
    personalRole: personalRole,
    canJoinCompanies: canJoinCompanies,
    companies: companies ?? this.companies,
    requests: requests ?? this.requests,
    invitations: invitations ?? this.invitations,
  );
}

/// A fresh token pair the API handed back (switch, create, leave), with the person as they now are.
class SessionTokens {
  const SessionTokens({required this.accessToken, required this.refreshToken, this.user});

  final String accessToken;
  final String refreshToken;
  final Map<String, dynamic>? user;

  factory SessionTokens.fromJson(Map<String, dynamic> json) => SessionTokens(
    accessToken: json['accessToken'] as String,
    refreshToken: json['refreshToken'] as String,
    user: json['user'] is Map ? _map(json['user']) : null,
  );
}

/// The one-screen "Create a company page" form (`CreateMyCompanyDto`).
class CompanyDraft {
  const CompanyDraft({
    required this.name,
    required this.industry,
    required this.size,
    required this.legalStructure,
    required this.city,
    this.state,
    this.legalName,
    this.website,
    this.description,
    this.logoUrl,
  });

  final String name;
  final String industry;
  final String size;
  final String legalStructure;
  final String city;
  final String? state;
  final String? legalName;
  final String? website;

  /// The tagline.
  final String? description;
  final String? logoUrl;

  static String? _t(String? v) => v == null || v.trim().isEmpty ? null : v.trim();

  /// The body: optional keys left out when blank, never `""` (`@IsUrl` and `@IsIn` refuse it).
  Map<String, dynamic> toJson() => {
    'name': name.trim(),
    'legalName': ?_t(legalName),
    'website': ?_t(website),
    'industry': industry,
    'size': size,
    'legalStructure': legalStructure,
    'city': city,
    'state': ?_t(state),
    'description': ?_t(description),
    'logoUrl': ?_t(logoUrl),
  };
}

/// A company already on ICR that looks like the one being created (`CompanyLookalikeDto`).
class CompanyLookalike {
  const CompanyLookalike({
    required this.id,
    required this.name,
    this.logoUrl,
    this.city,
    this.state,
    this.industry,
    this.reason,
  });

  final String id;
  final String name;
  final String? logoUrl;
  final String? city;
  final String? state;
  final String? industry;

  /// `name`, `website` or `colleagues`.
  final String? reason;

  String get reasonLabel => switch (reason) {
    'website' => 'Same website',
    'colleagues' => 'People from your email domain work here',
    _ => 'Similar name',
  };

  factory CompanyLookalike.fromJson(Map<String, dynamic> json) => CompanyLookalike(
    id: json['id'] as String,
    name: json['name'] as String? ?? '',
    logoUrl: _str(json['logoUrl']),
    city: _str(json['city']),
    state: _str(json['state']),
    industry: _str(json['industry']),
    reason: _str(json['reason']),
  );
}

// --- settings --------------------------------------------------------------------------------------------------

/// One row of the notification preferences (`GET /notifications/preferences`).
class NotificationPreference {
  const NotificationPreference({required this.category, required this.inApp, required this.email, this.locked = false});

  final String category;
  final bool inApp;
  final bool email;

  /// Always sent (payments, support, security): the switches are drawn on and disabled.
  final bool locked;

  factory NotificationPreference.fromJson(Map<String, dynamic> json) => NotificationPreference(
    category: json['category'] as String,
    inApp: json['inApp'] != false,
    email: json['email'] != false,
    locked: json['locked'] == true,
  );

  NotificationPreference copyWith({bool? inApp, bool? email}) => NotificationPreference(
    category: category,
    inApp: inApp ?? this.inApp,
    email: email ?? this.email,
    locked: locked,
  );
}

/// A member the viewer blocked (`GET /members/me/blocked`), as Settings → Blocked Members lists them.
class BlockedMember {
  const BlockedMember({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.profileSlug,
    this.avatarUrl,
    this.headline,
    this.blockedAt,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String? profileSlug;
  final String? avatarUrl;
  final String? headline;
  final DateTime? blockedAt;

  String get name {
    final n = '$firstName $lastName'.trim();
    return n.isEmpty ? 'ICR member' : n;
  }

  factory BlockedMember.fromJson(Map<String, dynamic> j) => BlockedMember(
    id: j['id'] as String,
    firstName: (j['firstName'] as String?) ?? '',
    lastName: (j['lastName'] as String?) ?? '',
    profileSlug: j['profileSlug'] as String?,
    avatarUrl: j['avatarUrl'] as String?,
    headline: (j['designation'] as String?)?.trim().isEmpty ?? true ? null : (j['designation'] as String).trim(),
    blockedAt: DateTime.tryParse((j['blockedAt'] as String?) ?? ''),
  );
}

// --- the résumé library, job preferences, the declaration and the side cards (P07) ----------------------------

/// A résumé in the person's library (`GET /users/me/resumes`, the default first). A row with no file is the
/// résumé ICR writes from sign-up and the profile editor: the card does not list it, but it counts toward the five.
class ResumeSummary {
  const ResumeSummary({
    required this.id,
    required this.title,
    this.fileUrl,
    this.isDefault = false,
    this.applicationCount = 0,
    this.updatedAt,
  });

  final String id;
  final String title;

  /// The uploaded file, a private `/uploads/...` path; null for the résumé written from the profile.
  final String? fileUrl;
  final bool isDefault;

  /// How many applications carry it; one that is carried cannot be deleted.
  final int applicationCount;
  final DateTime? updatedAt;

  bool get hasFile => fileUrl != null;

  factory ResumeSummary.fromJson(Map<String, dynamic> json) => ResumeSummary(
    id: '${json['id'] ?? ''}',
    title: _str(json['title']) ?? 'Résumé',
    fileUrl: _str(json['fileUrl']),
    isDefault: json['isDefault'] == true,
    applicationCount: _int(json['applicationCount']) ?? 0,
    updatedAt: json['updatedAt'] is String ? DateTime.tryParse(json['updatedAt'] as String)?.toLocal() : null,
  );

  ResumeSummary copyWith({
    String? title,
    String? fileUrl,
    bool? isDefault,
    int? applicationCount,
    DateTime? updatedAt,
  }) => ResumeSummary(
    id: id,
    title: title ?? this.title,
    fileUrl: fileUrl ?? this.fileUrl,
    isDefault: isDefault ?? this.isDefault,
    applicationCount: applicationCount ?? this.applicationCount,
    updatedAt: updatedAt ?? this.updatedAt,
  );
}

/// What the person wants next and whether they are "Ready for my next role" (the default résumé's
/// `nextRole*` and `desired*` fields on `GET /users/me/profile`). Nothing set is [JobPreferences.none].
class JobPreferences {
  const JobPreferences({
    this.status,
    this.visibility = 'RECRUITERS',
    this.since,
    this.roles = const [],
    this.locations = const [],
    this.relocate = false,
    this.workModes = const [],
    this.employmentTypes = const [],
    this.industries = const [],
    this.functions = const [],
    this.shift,
    this.noticePeriodDays,
    this.lastWorkingDay,
    this.expectedSalary,
    this.showExpectedSalary = true,
  });

  static const none = JobPreferences();

  /// `READY_NOW` or `OPEN_TO_OFFERS`; null is not looking.
  final String? status;

  /// `RECRUITERS` (hiring companies, never their own) or `EVERYONE`.
  final String visibility;

  /// When the status was switched on (ISO).
  final String? since;
  final List<String> roles;
  final List<String> locations;
  final bool relocate;

  /// `ONSITE`, `REMOTE`, `HYBRID`.
  final List<String> workModes;

  /// `FULL_TIME` and the rest.
  final List<String> employmentTypes;

  /// `JOB_INDUSTRIES` keys, five at most.
  final List<String> industries;

  /// `JOB_FUNCTIONS` keys, three at most.
  final List<String> functions;

  /// `DAY`, `NIGHT`, `ROTATIONAL`, `FLEXIBLE`.
  final String? shift;

  /// 0, 15, 30, 60 or 90: when they can start.
  final int? noticePeriodDays;

  /// Serving notice: their last day, 'YYYY-MM-DD'.
  final String? lastWorkingDay;

  /// The expected salary a year, in rupees.
  final int? expectedSalary;
  final bool showExpectedSalary;

  bool get looking => status != null;

  /// The green NEXT ROLE band on the photo: only while looking and shown to everyone.
  bool get ringShown => looking && visibility == 'EVERYONE';

  /// Nothing was ever set: the card offers "Get Started".
  bool get isEmpty =>
      !looking &&
      roles.isEmpty &&
      locations.isEmpty &&
      !relocate &&
      workModes.isEmpty &&
      employmentTypes.isEmpty &&
      industries.isEmpty &&
      functions.isEmpty &&
      shift == null &&
      noticePeriodDays == null &&
      lastWorkingDay == null &&
      expectedSalary == null;

  /// From the `resume` of `GET /users/me/profile`; every key may be missing.
  factory JobPreferences.fromJson(Map<String, dynamic>? resume) {
    final r = resume ?? const <String, dynamic>{};
    final salary = r['desiredSalaryMin'];
    return JobPreferences(
      status: _str(r['nextRoleStatus']),
      visibility: _str(r['nextRoleVisibility']) ?? 'RECRUITERS',
      since: _str(r['nextRoleSince']),
      roles: _strings(r['desiredRoles']),
      locations: _strings(r['desiredLocations']),
      relocate: r['willingToRelocate'] == true,
      workModes: _strings(r['desiredWorkModes']),
      employmentTypes: _strings(r['desiredEmploymentTypes']),
      industries: _strings(r['desiredIndustries']),
      functions: _strings(r['desiredFunctions']),
      shift: _str(r['preferredShift']),
      noticePeriodDays: _int(r['noticePeriodDays']),
      lastWorkingDay: _str(r['lastWorkingDay']),
      expectedSalary: salary is num ? salary.round() : (salary is String ? num.tryParse(salary)?.round() : null),
      showExpectedSalary: r['showExpectedSalary'] != false,
    );
  }

  /// The body of `PATCH /users/me/resume`, as the website's dialog sends it: serving notice sends the day (the API
  /// sets the period from it); anything else clears the day and sends the period.
  Map<String, Object?> toPatch() => {
    'nextRoleStatus': status,
    'nextRoleVisibility': visibility,
    'desiredRoles': roles,
    'desiredLocations': locations,
    'willingToRelocate': relocate,
    'desiredWorkModes': workModes,
    'desiredEmploymentTypes': employmentTypes,
    'desiredIndustries': industries,
    'desiredFunctions': functions,
    'preferredShift': shift,
    if (lastWorkingDay != null)
      'lastWorkingDay': lastWorkingDay
    else ...{
      'lastWorkingDay': null,
      'noticePeriodDays': noticePeriodDays,
    },
    'desiredSalaryMin': expectedSalary,
    'showExpectedSalary': showExpectedSalary,
  };

  /// These preferences with [patch] (a `PATCH /users/me/resume` body) written over them, as the API writes it:
  /// switching the status on stamps [since]; a last working day sets the period to the bucket it falls in.
  JobPreferences applyPatch(Map<String, Object?> patch, {DateTime? now}) {
    final at = now ?? DateTime.now();
    List<String> list(String key, List<String> current) =>
        patch.containsKey(key) ? [for (final s in (patch[key] as List? ?? const [])) '$s'] : current;
    T? keep<T>(String key, T? current) => patch.containsKey(key) ? patch[key] as T? : current;
    final nextStatus = keep<String>('nextRoleStatus', status);
    var day = keep<String>('lastWorkingDay', lastWorkingDay);
    var notice = keep<int>('noticePeriodDays', noticePeriodDays);
    if (day != null && patch.containsKey('lastWorkingDay')) {
      final d = DateTime.tryParse(day);
      if (d != null) {
        final today = DateTime(at.year, at.month, at.day);
        final days = DateTime(d.year, d.month, d.day).difference(today).inDays;
        notice = const [0, 15, 30, 60, 90].firstWhere((b) => b >= days, orElse: () => 90);
      } else {
        day = null;
      }
    }
    final salary = patch['desiredSalaryMin'];
    return JobPreferences(
      status: nextStatus,
      visibility: keep<String>('nextRoleVisibility', visibility) ?? 'RECRUITERS',
      since: nextStatus == null ? null : (status == null ? at.toUtc().toIso8601String() : since),
      roles: list('desiredRoles', roles),
      locations: list('desiredLocations', locations),
      relocate: keep<bool>('willingToRelocate', relocate) ?? false,
      workModes: list('desiredWorkModes', workModes),
      employmentTypes: list('desiredEmploymentTypes', employmentTypes),
      industries: list('desiredIndustries', industries),
      functions: list('desiredFunctions', functions),
      shift: keep<String>('preferredShift', shift),
      noticePeriodDays: notice,
      lastWorkingDay: day,
      expectedSalary: patch.containsKey('desiredSalaryMin') ? (salary is num ? salary.round() : null) : expectedSalary,
      showExpectedSalary: keep<bool>('showExpectedSalary', showExpectedSalary) ?? true,
    );
  }

  JobPreferences copyWith({
    Object? status = _keep,
    String? visibility,
    List<String>? roles,
    List<String>? locations,
    bool? relocate,
    List<String>? workModes,
    List<String>? employmentTypes,
    List<String>? industries,
    List<String>? functions,
    Object? shift = _keep,
    Object? noticePeriodDays = _keep,
    Object? lastWorkingDay = _keep,
    Object? expectedSalary = _keep,
    bool? showExpectedSalary,
  }) => JobPreferences(
    status: identical(status, _keep) ? this.status : status as String?,
    visibility: visibility ?? this.visibility,
    since: since,
    roles: roles ?? this.roles,
    locations: locations ?? this.locations,
    relocate: relocate ?? this.relocate,
    workModes: workModes ?? this.workModes,
    employmentTypes: employmentTypes ?? this.employmentTypes,
    industries: industries ?? this.industries,
    functions: functions ?? this.functions,
    shift: identical(shift, _keep) ? this.shift : shift as String?,
    noticePeriodDays: identical(noticePeriodDays, _keep) ? this.noticePeriodDays : noticePeriodDays as int?,
    lastWorkingDay: identical(lastWorkingDay, _keep) ? this.lastWorkingDay : lastWorkingDay as String?,
    expectedSalary: identical(expectedSalary, _keep) ? this.expectedSalary : expectedSalary as int?,
    showExpectedSalary: showExpectedSalary ?? this.showExpectedSalary,
  );
}

/// The genders a posting can be restricted to. Once one of them is on file only ICR support changes it.
const lockableGenders = {'WOMAN', 'MAN', 'NON_BINARY'};

/// The private diversity declaration (`User.gender` and `User.diversityIdentities`), never shown to employers.
class DiversityDeclaration {
  const DiversityDeclaration({this.gender, this.groups = const [], this.genderDeclaredAt, this.groupsDeclaredAt});

  static const none = DiversityDeclaration();

  /// `WOMAN`, `MAN`, `NON_BINARY`, `PREFER_NOT_TO_SAY`; null is not stated.
  final String? gender;

  /// `WOMEN`, `WOMEN_RETURNING`, `EX_DEFENCE`, `DIFFERENTLY_ABLED`, `LGBTQ`.
  final List<String> groups;
  final String? genderDeclaredAt;
  final String? groupsDeclaredAt;

  bool get isEmpty => gender == null && groups.isEmpty;

  /// A gender a posting can match is locked once set.
  bool get genderLocked => lockableGenders.contains(gender);

  /// "Last confirmed": the newer of the two stamps.
  DateTime? get confirmedAt {
    final stamps = [
      for (final s in [genderDeclaredAt, groupsDeclaredAt])
        if (s != null) DateTime.tryParse(s),
    ].whereType<DateTime>().toList()..sort();
    return stamps.isEmpty ? null : stamps.last.toLocal();
  }

  factory DiversityDeclaration.fromJson(Map<String, dynamic> user) => DiversityDeclaration(
    gender: _str(user['gender']),
    groups: _strings(user['diversityIdentities']),
    genderDeclaredAt: _str(user['genderDeclaredAt']),
    groupsDeclaredAt: _str(user['diversityDeclaredAt']),
  );
}

/// Profile views and search appearances (`GET /users/me/profile-performance`), private to the person.
class ProfileStats {
  const ProfileStats({
    this.profileViews30d = 0,
    this.searchAppearances30d = 0,
    this.profileViewsTotal = 0,
    this.searchAppearancesTotal = 0,
  });

  final int profileViews30d;
  final int searchAppearances30d;
  final int profileViewsTotal;
  final int searchAppearancesTotal;

  factory ProfileStats.fromJson(Map<String, dynamic> json) => ProfileStats(
    profileViews30d: _int(json['profileViews30d']) ?? 0,
    searchAppearances30d: _int(json['searchAppearances30d']) ?? 0,
    profileViewsTotal: _int(json['profileViewsTotal']) ?? 0,
    searchAppearancesTotal: _int(json['searchAppearancesTotal']) ?? 0,
  );
}

/// The AI résumé score and its tips (`GET /users/me/resume/insights`, Career Pro).
class ResumeTips {
  const ResumeTips({required this.score, this.tips = const []});

  final int score;
  final List<String> tips;

  factory ResumeTips.fromJson(Map<String, dynamic> json) =>
      ResumeTips(score: _int(json['score']) ?? 0, tips: _strings(json['tips']));
}

/// A mentor on the profile's "Recommended Mentors" card (a `MentorCardDto`, read for what the card shows).
class ProfileMentor {
  const ProfileMentor({
    required this.id,
    required this.firstName,
    required this.lastName,
    this.avatarUrl,
    this.headline,
    this.yearsExperience,
    this.city,
    this.rating = 0,
    this.sessionsCompleted = 0,
    this.competencies = const [],
  });

  final String id;
  final String firstName;
  final String lastName;
  final String? avatarUrl;
  final String? headline;
  final int? yearsExperience;
  final String? city;
  final double rating;
  final int sessionsCompleted;
  final List<String> competencies;

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final f = firstName.isNotEmpty ? firstName[0] : '';
    final l = lastName.isNotEmpty ? lastName[0] : '';
    final both = '$f$l'.toUpperCase();
    return both.isEmpty ? '?' : both;
  }

  factory ProfileMentor.fromJson(Map<String, dynamic> json) {
    final user = _map(json['user']);
    final rating = json['rating'];
    return ProfileMentor(
      id: '${json['id'] ?? ''}',
      firstName: user['firstName'] as String? ?? '',
      lastName: user['lastName'] as String? ?? '',
      avatarUrl: _str(user['avatarUrl']),
      headline: _str(json['headline']),
      yearsExperience: _int(json['yearsExperience']),
      city: _str(json['city']),
      rating: rating is num ? rating.toDouble() : 0,
      sessionsCompleted: _int(json['sessionsCompleted']) ?? 0,
      competencies: _strings(json['competencies']),
    );
  }
}

/// The industries and job functions Master Data offers (`GET /masters`), as key and name.
class PreferenceMasters {
  const PreferenceMasters({required this.industries, required this.jobFunctions});

  final List<(String, String)> industries;
  final List<(String, String)> jobFunctions;

  /// [fallbackIndustries] and [fallbackFunctions] stand in for a list the API sent empty.
  factory PreferenceMasters.fromJson(
    Map<String, dynamic> json, {
    required List<(String, String)> fallbackIndustries,
    required List<(String, String)> fallbackFunctions,
  }) {
    List<(String, String)> read(Object? raw) => [
      for (final o in raw is List ? raw : const [])
        if (o is Map && o['key'] != null && o['active'] != false) ('${o['key']}', '${o['name'] ?? o['key']}'),
    ];
    final industries = read(json['industries']);
    final functions = read(json['jobFunctions']);
    return PreferenceMasters(
      industries: industries.isEmpty ? fallbackIndustries : industries,
      jobFunctions: functions.isEmpty ? fallbackFunctions : functions,
    );
  }

  /// The name of [key] in [list], else the key as sent.
  static String nameOf(List<(String, String)> list, String key) {
    for (final (k, name) in list) {
      if (k == key) return name;
    }
    return key;
  }
}
