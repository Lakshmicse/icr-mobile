/// The work-email proof (`/users/me/work-email/*` on the API): a code mailed to an address on a company's own domain.
/// Matching it saves the address on the profile as verified (`UserDto.workEmailVerified`).
///
/// An enquiry sent by someone acting for no company needs it (the API's `RfqService.create`, owner's call of
/// 3 Nov 2026): suppliers reply to that address, and it shows them where the sender works. The website's
/// `features/profile/workEmail.ts` and `WorkEmailField.tsx`.
library;

/// Who is sending a quote request or posting a requirement, as far as those forms need to know: the role and company
/// the account acts for, the name and number to fill in, and the work email on file.
class SenderProfile {
  const SenderProfile({
    this.role,
    this.companyId,
    this.companyName,
    this.firstName = '',
    this.lastName = '',
    this.phone,
    this.workEmail,
    this.workEmailVerified = false,
  });

  /// The account's role while it acts as it does now (`UserRole`), null when it is not known.
  final String? role;

  /// The company the account acts for; null when it acts as itself.
  final String? companyId;

  /// That company's name (`/me/companies`), when it could be read.
  final String? companyName;
  final String firstName;
  final String lastName;
  final String? phone;

  /// The work email on the profile, verified or not.
  final String? workEmail;
  final bool workEmailVerified;

  /// "Aarav Khanna".
  String get name => '$firstName $lastName'.trim();

  /// Whether an enquiry from this account needs a verified work email: anyone acting for no company (ICR staff post
  /// for ICR). The website's `needsWorkEmail`; the API holds the same rule.
  bool get needsWorkEmail => companyId == null && role != 'SUPER_ADMIN';

  /// The same person once [email] is proven.
  SenderProfile withWorkEmail(String email) => SenderProfile(
    role: role,
    companyId: companyId,
    companyName: companyName,
    firstName: firstName,
    lastName: lastName,
    phone: phone,
    workEmail: email,
    workEmailVerified: true,
  );
}

/// Where the forms read the sender and prove a work email.
abstract class WorkEmailRepository {
  /// The signed-in account (`GET /auth/me`), with its active company's name (`GET /me/companies`) when it acts for one.
  Future<SenderProfile> sender();

  /// Mails a 6-digit code to [email] (`POST /users/me/work-email/send-code`). The code itself comes back only from an
  /// API that shows codes on screen (any server but production); null otherwise.
  Future<String?> sendCode(String email);

  /// Matches [code] (`POST /users/me/work-email/verify-code`); the address saved on the profile as verified.
  Future<String> verifyCode(String email, String code);
}
