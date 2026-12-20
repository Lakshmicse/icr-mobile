/// A work-email source for tests: the sender it answers, the codes it mailed and the checks it was asked, with failures
/// to set. Personas are made up.
library;

import 'dart:async';

import 'package:icr_mobile/core/api/api_error.dart';
import 'package:icr_mobile/features/company/company_rules.dart' show isPublicEmailDomain, workEmailMessage;
import 'package:icr_mobile/features/work_email/work_email_repository.dart';

/// A buyer at a company, with a verified work email.
const companyBuyer = SenderProfile(
  role: 'BUYER',
  companyId: 'co-mine',
  companyName: 'Acme Facilities',
  firstName: 'Priya',
  lastName: 'Buyer',
  phone: '9876543210',
  workEmail: 'priya@acmefacilities.in',
  workEmailVerified: true,
);

/// Someone acting as themselves, with no work email on file.
const personalSender = SenderProfile(
  role: 'PROFESSIONAL',
  firstName: 'Pooja',
  lastName: 'Professional',
  phone: '+919800000001',
);

/// Someone acting as themselves whose work email is on file but not proven.
const personalUnverified = SenderProfile(
  role: 'PROFESSIONAL',
  firstName: 'Pooja',
  lastName: 'Professional',
  phone: '+919800000001',
  workEmail: 'pooja@zenithhospitals.in',
);

/// Someone acting as themselves whose work email is proven.
const personalVerified = SenderProfile(
  role: 'PROFESSIONAL',
  firstName: 'Pooja',
  lastName: 'Professional',
  phone: '+919800000001',
  workEmail: 'pooja@zenithhospitals.in',
  workEmailVerified: true,
);

/// A recruiter at a company: a role that does not send quote requests.
const companyRecruiter = SenderProfile(
  role: 'RECRUITER',
  companyId: 'co-mine',
  companyName: 'Acme Facilities',
  firstName: 'Rahul',
  lastName: 'Recruiter',
  phone: '9876500000',
);

class FakeWorkEmailRepository implements WorkEmailRepository {
  FakeWorkEmailRepository([this.current = companyBuyer]);

  /// What [sender] answers; a verified code updates it.
  SenderProfile current;

  /// The code [sendCode] answers and [verifyCode] accepts; null mails without showing it.
  String? code = '123456';

  /// Every address a code went to, and every check asked.
  final sent = <String>[];
  final checked = <({String email, String code})>[];
  int senderReads = 0;

  /// Makes the next call of that kind throw.
  Object? failSender;
  Object? failSend;
  Object? failVerify;

  /// While set, [sendCode] waits for it.
  Completer<void>? sendGate;

  @override
  Future<SenderProfile> sender() async {
    senderReads++;
    final failure = failSender;
    if (failure != null) throw failure;
    return current;
  }

  @override
  Future<String?> sendCode(String email) async {
    await sendGate?.future;
    final failure = failSend;
    if (failure != null) {
      failSend = null;
      throw failure;
    }
    if (isPublicEmailDomain(email)) throw ApiError(workEmailMessage, statusCode: 400);
    sent.add(email);
    return code;
  }

  @override
  Future<String> verifyCode(String email, String code) async {
    checked.add((email: email, code: code));
    final failure = failVerify;
    if (failure != null) {
      failVerify = null;
      throw failure;
    }
    if (code != (this.code ?? '123456')) {
      throw ApiError('The OTP is incorrect. Please check your email and try again.', statusCode: 401);
    }
    current = current.withWorkEmail(email);
    return email;
  }
}
