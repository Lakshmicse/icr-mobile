import '../../core/api/api_error.dart';
import '../company/company_rules.dart' show isPublicEmailDomain, workEmailMessage;
import 'work_email_repository.dart';

/// The design's sample sender, for a demo build: a buyer at a company, with a verified work email. Codes are never
/// mailed: [sendCode] answers the code, and only that code verifies.
class DemoWorkEmailRepository implements WorkEmailRepository {
  DemoWorkEmailRepository([SenderProfile? sender]) : _sender = sender ?? demoSender;

  static const demoSender = SenderProfile(
    role: 'BUYER',
    companyId: 'co-demo',
    companyName: 'Bharat Facilities',
    firstName: 'Aarav',
    lastName: 'Khanna',
    phone: '+919876543210',
    workEmail: 'aarav@bharatfacilities.in',
    workEmailVerified: true,
  );

  /// The one code that verifies.
  static const code = '123456';

  SenderProfile _sender;

  @override
  Future<SenderProfile> sender() async => _sender;

  @override
  Future<String?> sendCode(String email) async {
    if (isPublicEmailDomain(email)) throw ApiError(workEmailMessage, statusCode: 400);
    return code;
  }

  @override
  Future<String> verifyCode(String email, String code) async {
    if (code != DemoWorkEmailRepository.code) {
      throw ApiError('The OTP is incorrect. Please check your email and try again.', statusCode: 401);
    }
    final saved = email.trim().toLowerCase();
    _sender = _sender.withWorkEmail(saved);
    return saved;
  }
}
