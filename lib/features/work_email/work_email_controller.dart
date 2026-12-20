import 'package:flutter/widgets.dart';

import '../../core/api/api_error.dart';
import '../company/company_rules.dart' show isPublicEmailDomain, workEmailMessage;
import 'work_email_repository.dart';

final _emailShape = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$');

/// The work email field's state and rules (the website's `WorkEmailField`): the address on file and whether it is
/// proven, the box being edited, the code that went out, and what went wrong. The field draws it and holds no rule.
///
/// It saves itself: a code confirmed saves the address on the profile as verified, and [onVerified] is told.
class WorkEmailController extends ChangeNotifier {
  WorkEmailController({required this.repository, String? saved, bool verified = false, this.onVerified})
    : _saved = (saved ?? '').trim() {
    _verified = verified && _saved.isNotEmpty;
    _editing = _saved.isEmpty;
    email.text = _saved;
  }

  final WorkEmailRepository repository;

  /// Told the saved address once a code proves it.
  ValueChanged<String>? onVerified;

  final email = TextEditingController();
  final code = TextEditingController();

  String _saved;
  late bool _verified;
  late bool _editing;
  String? _sentTo;
  String? _devCode;
  bool _busy = false;
  String? _problem;
  String? _refusal;
  bool _disposed = false;

  /// The address on the profile ('' when none).
  String get saved => _saved;

  /// Whether [saved] is proven.
  bool get verified => _verified;

  /// The box is open (no address on file, or Change was tapped).
  bool get editing => _editing;

  /// Where the last code went, while it waits to be typed.
  String? get sentTo => _sentTo;

  /// The code itself, from an API that shows codes on screen.
  String? get devCode => _devCode;
  bool get busy => _busy;

  /// What went wrong with the last send or check.
  String? get problem => _problem;

  /// The API's refusal of the request for want of a proven address (`WORK_EMAIL_NEEDED`), shown under the field.
  String? get refusal => _refusal;

  /// The address as typed, as it will be sent.
  String get typed => email.text.trim().toLowerCase();

  /// What is wrong with the typed address before anything is sent: its shape, or a public provider.
  String? get shapeError {
    final t = typed;
    if (t.isEmpty) return null;
    if (!_emailShape.hasMatch(t)) return 'Enter a valid email address';
    return isPublicEmailDomain(t) ? workEmailMessage : null;
  }

  bool get canSend => !_busy && typed.isNotEmpty && shapeError == null;

  /// Six digits typed, and a code out.
  bool get canVerify => !_busy && _sentTo != null && RegExp(r'^\d{6}$').hasMatch(code.text);

  @override
  void dispose() {
    _disposed = true;
    email.dispose();
    code.dispose();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  /// The address on file, once the profile is read (what was typed is kept while the box is open).
  void adopt({String? saved, bool verified = false}) {
    _saved = (saved ?? '').trim();
    _verified = verified && _saved.isNotEmpty;
    if (_saved.isNotEmpty && email.text.trim().isEmpty) {
      email.text = _saved;
      _editing = false;
    } else if (_saved.isEmpty) {
      _editing = true;
    }
    _notify();
  }

  /// The address was edited: a code sent to the old one no longer counts.
  void typedChanged() {
    _sentTo = null;
    _devCode = null;
    _problem = null;
    _notify();
  }

  void codeChanged() => _notify();

  /// Mails a code to [to], else to the typed address.
  Future<void> send([String? to]) async {
    final target = (to ?? typed).trim().toLowerCase();
    if (target.isEmpty || (to == null && shapeError != null)) {
      _problem = shapeError ?? 'Enter your work email';
      _notify();
      return;
    }
    await _run(() async {
      final c = await repository.sendCode(target);
      _sentTo = target;
      code.clear();
      _devCode = c;
    }, 'Could not send the code. Please try again.');
  }

  /// Checks [value], else the typed code, against the address the code went to.
  Future<void> verify([String? value]) async {
    final v = (value ?? code.text).trim();
    final to = _sentTo;
    if (to == null || !RegExp(r'^\d{6}$').hasMatch(v)) {
      _problem = 'Enter the 6-digit code from the email';
      _notify();
      return;
    }
    await _run(() async {
      final saved = await repository.verifyCode(to, v);
      _saved = saved;
      _verified = true;
      _editing = false;
      _sentTo = null;
      _devCode = null;
      _refusal = null;
      email.text = saved;
      code.clear();
      onVerified?.call(saved);
    }, 'Could not check the code. Please try again.');
  }

  /// Opens the box on the address on file.
  void change() {
    _editing = true;
    _problem = null;
    _notify();
  }

  /// Back to the address on file.
  void cancel() {
    _editing = false;
    email.text = _saved;
    _sentTo = null;
    _devCode = null;
    _problem = null;
    _notify();
  }

  /// The API refused the request for want of a proven address: whatever this side believed, it is not proven, and
  /// the API's [sentence] says what to do.
  void markUnverified(String sentence) {
    _verified = false;
    _refusal = sentence;
    if (_saved.isEmpty) _editing = true;
    _notify();
  }

  Future<void> _run(Future<void> Function() work, String fallback) async {
    _busy = true;
    _problem = null;
    _notify();
    try {
      await work();
    } catch (e) {
      final failure = ApiError.from(e);
      // The API's own sentence wins; a failure it did not word (offline, say) gets the field's.
      _problem = failure.statusCode != null && failure.message.trim().isNotEmpty ? failure.message : fallback;
    } finally {
      _busy = false;
      _notify();
    }
  }
}
