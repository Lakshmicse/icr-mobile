import 'package:flutter/foundation.dart';

import '../../core/api/api_error.dart';
import '../work_email/work_email_controller.dart';
import '../work_email/work_email_repository.dart';
import 'rfq_checklist.dart' show RequirementDetails;
import 'rfq_format.dart';
import 'rfq_links.dart' show PickedRfqFile, RfqClock;
import 'rfq_models.dart';
import 'rfq_repository.dart';
import 'rfq_rules.dart';

/// The supplier a quote request goes to, from a supplier's page.
class QuoteTarget {
  const QuoteTarget({required this.vendorId, this.companyId, this.supplierName, this.categoryKey, this.item});

  final String vendorId;

  /// Kept for the caller; the API needs only the listing.
  final String? companyId;
  final String? supplierName;

  /// The service's taxonomy key, when the request came from one.
  final String? categoryKey;

  /// The product, as the request's one line item.
  final RfqItem? item;
}

/// A file on its way up: chosen, being sent, or refused (with the reason, and the file kept so it can be sent again).
class PendingUpload {
  PendingUpload(this.file, {this.error});

  final PickedRfqFile file;
  String? error;

  String get name => file.name;
}

/// Posting a requirement, editing one, or asking one supplier for a quote.
///
/// The full composer keeps one [RequirementDraft] for both kinds, so switching
/// between an enquiry and an RFQ keeps what was typed. A quote request is a
/// private enquiry that goes out at once ([QuoteRequestDraft]); when the API
/// asks for the sender's mobile (`PHONE_NEEDED`) the form asks for it and the
/// next send carries it. A refused send keeps every value and shows the API's
/// own sentence.
///
/// Someone acting for no company proves a work email before their requirement goes out ([needsWorkEmail]): the API
/// refuses it otherwise, and puts that address on it as the one suppliers reply to.
class PostRfqController extends ChangeNotifier {
  PostRfqController({
    required this.repository,
    this.target,
    this.editingId,
    this.copyFromId,
    this.workEmail,
    RfqKind? initialKind,
    String? subject,
  }) {
    if (initialKind != null) draft.kind = initialKind;
    if (target != null) {
      quote.title = subject ?? target!.item?.name ?? '';
      quote.category = target!.categoryKey ?? '';
      quote.quantity = '${target!.item?.quantity ?? 1}';
    } else if (subject != null) {
      draft.title = subject;
      _titleEdited = true;
    }
  }

  final RfqRepository repository;
  final QuoteTarget? target;
  final String? editingId;

  /// The work email on file and its proof. Without it the form asks for none, and the API decides.
  final WorkEmailRepository? workEmail;

  bool _disposed = false;

  /// The pickers' lists load in the background, so a person who leaves the form meanwhile (the notice for an
  /// account with no company shows at once) must not have the answer land on a disposed controller.
  @override
  void dispose() {
    _disposed = true;
    _email?.dispose();
    super.dispose();
  }

  @override
  void notifyListeners() {
    if (!_disposed) super.notifyListeners();
  }

  final String? copyFromId;

  final RequirementDraft draft = RequirementDraft();
  final QuoteRequestDraft quote = QuoteRequestDraft();

  Poster? _poster;
  Requirement? _source;
  List<CategoryNode> _categories = const [];
  List<CategoryNode> _specialisations = const [];
  bool _loading = false;
  String? _loadError;
  bool _sending = false;
  String? _error;
  Map<String, String> _problems = const {};
  bool _askPhone = false;
  bool _titleEdited = false;
  bool _started = false;
  WorkEmailController? _email;
  bool _workEmailRefused = false;

  /// The service taxonomy is on its way (true from the start until the first answer or refusal), so the picker says
  /// "loading" rather than "could not load" while it waits.
  bool _categoriesLoading = true;
  PostResult? _result;
  final List<PendingUpload> _uploads = [];
  int _uploading = 0;
  String? _uploadNotice;

  Poster? get poster => _poster;

  /// The requirement being edited or copied.
  Requirement? get source => _source;
  List<CategoryNode> get categories => _categories;
  List<CategoryNode> get specialisations => _specialisations;
  bool get loading => _loading;
  String? get loadError => _loadError;
  bool get sending => _sending;

  /// The API's refusal of the last send.
  String? get error => _error;
  Map<String, String> get problems => _problems;
  bool get askPhone => _askPhone;
  bool get started => _started;
  PostResult? get result => _result;

  /// Files still going up, or refused and waiting for a retry or a dismissal.
  List<PendingUpload> get uploads => List.unmodifiable(_uploads);

  /// A file is being sent: the post waits for it (a post sent mid-upload goes without the file).
  bool get uploading => _uploading > 0;

  /// Why the last files chosen were not all taken (a wrong type, too big, too many).
  String? get uploadNotice => _uploadNotice;

  bool get direct => target != null;
  bool get editing => editingId != null;

  /// The service list is still being fetched.
  bool get categoriesLoading => _categoriesLoading;

  /// A member of a company whose role does not post or run requirements (an office admin, a recruiter, a hiring
  /// manager): the API would refuse the post with "Insufficient role permissions", so the form says so first.
  bool get roleCannotPost => _poster?.roleCannotPost ?? false;

  /// What to tell that account ([roleCannotPost]).
  String get roleCannotPostMessage => roleCannotPost ? _poster!.cannotPostMessage : '';

  /// Acting for no company (ICR staff aside). Such a person may send an enquiry, naming who it is for ([posting]),
  /// but an RFQ is a registered company's: the website's composer, and the API, which refuses an RFQ from them with
  /// its own sentence. Editing a requirement one already owns is not held to it.
  bool get personal {
    final p = _poster;
    return !direct && !editing && p != null && p.companyId == null && p.role != 'SUPER_ADMIN';
  }

  /// An RFQ chosen by someone acting for no company: the form says why and does not send it (the website's
  /// `rfqNeedsCompany`); an enquiry needs no company.
  bool get rfqNeedsCompany => personal && draft.isRfq;

  /// Acting for no company (ICR staff aside), editing included: the API takes such a person's requirement only with a
  /// proven work email, which it puts on the requirement as the address suppliers reply to (the website's
  /// `needsWorkEmail`). The form then asks for it in place of the account's address.
  bool get needsWorkEmail {
    final p = _poster;
    return workEmail != null && !direct && p != null && p.companyId == null && p.role != 'SUPER_ADMIN';
  }

  /// The work email field's state, while [needsWorkEmail].
  WorkEmailController? get workEmailField => _email;

  /// The work email is proven, so the requirement can go out.
  bool get workEmailVerified => _email?.verified ?? false;

  /// The last send was refused for want of a proven work email: the field says so with the API's sentence.
  bool get workEmailRefused => _workEmailRefused;

  PostingOptions _posting = const PostingOptions();
  String? _postingFor;

  /// What "Posting for" offers someone acting for no company: employers to name, companies to switch to.
  PostingOptions get posting => _posting;

  /// The employer the enquiry names, of [posting]'s names; null when there is none, and the form asks for a name.
  String? get postingFor => _postingFor;

  void setPostingFor(String name) {
    if (!_posting.names.contains(name) || name == _postingFor) return;
    _postingFor = name;
    _revalidate();
    notifyListeners();
  }

  /// The company the requirement will belong to, named once at the top.
  String? get companyFromAccount => _poster?.companyId == null ? (personal ? _postingFor : null) : _poster?.companyName;

  /// The form asks the company's name: ICR staff, who post with no company of their own, and someone acting for no
  /// company whose profile names no employer to post for.
  bool get askCompany =>
      !direct &&
      _poster != null &&
      _poster!.companyId == null &&
      !editing &&
      (_poster!.role == 'SUPER_ADMIN' || _postingFor == null);

  /// Whether the title follows the suggestion ([suggestedTitle]) or what was typed.
  bool get titleEdited => _titleEdited;

  Future<void> start() async {
    _started = true;
    _loading = true;
    try {
      final poster = await repository.me();
      _poster = poster;
      if (!direct) {
        final id = editingId ?? copyFromId;
        if (id != null) {
          final r = await repository.requirement(id);
          _source = r;
          final copy = RequirementDraft.from(r, copy: editingId == null);
          _adopt(copy);
          _titleEdited = editingId != null;
        } else {
          draft.contactName = poster.name;
          draft.email = poster.email;
          draft.contactPhone = poster.phone ?? '';
          draft.companyName = poster.companyName ?? '';
        }
        if (draft.email.isEmpty) draft.email = poster.email;
      }
      if (needsWorkEmail) await _readWorkEmail();
      if (personal) {
        try {
          _posting = await repository.postingOptions();
        } catch (_) {
          _posting = const PostingOptions();
        }
        final names = _posting.names;
        if (_postingFor == null || !names.contains(_postingFor)) _postingFor = names.isEmpty ? null : names.first;
      }
      _askPhone = direct && !poster.hasPhone;
      _loadError = null;
    } catch (e) {
      _loadError = ApiError.from(e).message;
    } finally {
      _loading = false;
      notifyListeners();
    }
    // The pickers' lists, in the background.
    await _loadCategories();
    final sub = _subcategoryNode;
    if (sub != null) await _loadSpecialisations(sub.id);
  }

  /// The work email on file: the field shows it, and the requirement carries it once it is proven (never the account's
  /// address). A profile that cannot be read leaves the box open for the person to type one.
  Future<void> _readWorkEmail() async {
    SenderProfile? sender;
    try {
      sender = await workEmail!.sender();
    } catch (_) {
      sender = null;
    }
    final field = _email;
    if (field == null) {
      _email = WorkEmailController(
        repository: workEmail!,
        saved: sender?.workEmail,
        verified: sender?.workEmailVerified ?? false,
        onVerified: workEmailConfirmed,
      )..addListener(notifyListeners);
    } else if (sender != null) {
      field.adopt(saved: sender.workEmail, verified: sender.workEmailVerified);
    }
    draft.email = workEmailVerified ? _email!.saved : '';
  }

  /// A code proved [address]: it is the one the requirement carries.
  void workEmailConfirmed(String address) {
    draft.email = address;
    _workEmailRefused = false;
    _revalidate();
    notifyListeners();
  }

  /// The address the requirement carries: the proven work email for someone who needs one, else the account's.
  String get _contactEmail => needsWorkEmail ? (workEmailVerified ? _email!.saved : '') : (_poster?.email ?? '');

  Future<void> retry() async {
    _loadError = null;
    notifyListeners();
    await start();
  }

  void _adopt(RequirementDraft from) {
    draft
      ..kind = from.kind
      ..title = from.title
      ..companyName = from.companyName
      ..contactName = from.contactName.isEmpty ? (_poster?.name ?? '') : from.contactName
      ..contactPhone = from.contactPhone.isEmpty ? (_poster?.phone ?? '') : from.contactPhone
      ..email = from.email.isEmpty ? (_poster?.email ?? '') : from.email
      ..facilityType = from.facilityType
      ..places = from.places
      ..category = from.category
      ..subcategory = from.subcategory
      ..service = from.service
      ..details = from.details
      ..text = from.text
      ..budget = from.budget
      ..items = from.items
      ..attachments = from.attachments
      ..audience = from.audience
      ..minYears = from.minYears
      ..minEmployees = from.minEmployees
      ..minAnnualTurnover = from.minAnnualTurnover
      ..minLast3YrTurnover = from.minLast3YrTurnover
      ..presence = from.presence
      ..compliance = from.compliance
      ..preQualEndDate = from.preQualEndDate
      ..dueDate = from.dueDate;
  }

  Future<void> _loadCategories() async {
    if (!_categoriesLoading) {
      _categoriesLoading = true;
      notifyListeners();
    }
    try {
      _categories = await repository.categories();
    } catch (_) {
      // The picker says the list could not load and offers to try again.
    } finally {
      _categoriesLoading = false;
      notifyListeners();
    }
  }

  Future<void> reloadCategories() => _loadCategories();

  Future<void> _loadSpecialisations(String parentId) async {
    try {
      _specialisations = await repository.specialisations(parentId);
    } catch (_) {
      _specialisations = const [];
    }
    notifyListeners();
  }

  // ---- The taxonomy, by key ----------------------------------------------------------

  CategoryNode? get _categoryNode => _categories.where((c) => c.key == draft.category).firstOrNull;

  CategoryNode? get _subcategoryNode => _categoryNode?.children.where((c) => c.key == draft.subcategory).firstOrNull;

  /// The sub-categories of the chosen category.
  List<CategoryNode> get subcategories => _categoryNode?.children ?? const [];

  /// A taxonomy key's name: from the tree, else the repository's, else the key in words.
  String nameOf(String key) {
    if (key.isEmpty) return '';
    for (final c in _categories) {
      if (c.key == key) return c.name;
      for (final s in c.children) {
        if (s.key == key) return s.name;
      }
    }
    for (final s in _specialisations) {
      if (s.key == key) return s.name;
    }
    return repository.categoryName(key) ?? prettyKey(key);
  }

  /// The most specific service chosen, as words.
  String get serviceLabel {
    final key = draft.service.isNotEmpty
        ? draft.service
        : (draft.subcategory.isNotEmpty ? draft.subcategory : draft.category);
    return nameOf(key);
  }

  /// "Category › Sub-category › Specialisation".
  String get servicePath =>
      [draft.category, draft.subcategory, draft.service].where((k) => k.isNotEmpty).map(nameOf).join(' › ');

  String get suggestedTitle => draft.suggestedTitle(serviceLabel: serviceLabel, company: companyFromAccount);

  /// The title that will be sent.
  String get effectiveTitle => _titleEdited && draft.title.trim().isNotEmpty ? draft.title : suggestedTitle;

  // ---- Editing the draft -------------------------------------------------------------------

  void update(void Function(RequirementDraft d) change) {
    change(draft);
    _revalidate();
    notifyListeners();
  }

  void updateQuote(void Function(QuoteRequestDraft q) change) {
    change(quote);
    _revalidate();
    notifyListeners();
  }

  /// One Key Requirement Detail answered (or cleared).
  void updateDetails(RequirementDetails details) => update((d) => d.details = details);

  void setTitle(String title) {
    draft.title = title;
    _titleEdited = title.trim().isNotEmpty;
    _revalidate();
    notifyListeners();
  }

  void setKind(RfqKind kind) {
    if (kind == draft.kind || editing) return;
    draft.kind = kind;
    // Inviting named suppliers is for an enquiry (a staged RFQ screens suppliers itself).
    if (kind == RfqKind.rfq) draft.audience = Audience.open;
    _problems = const {};
    notifyListeners();
  }

  // ---- Places ------------------------------------------------------------------------------

  /// Places matching what was typed: ICR's cities first, then the world.
  Future<List<RfqPlace>> searchPlaces(String query) => repository.searchPlaces(query);

  /// Whether another place may be added.
  bool get canAddPlace => draft.places.length < RfqLimits.maxLocations;

  /// Adds a place (once; a repeat of the same name is ignored). False when the list is full.
  bool addPlace(RfqPlace place) {
    if (place.label.trim().isEmpty) return false;
    if (draft.places.contains(place)) return true;
    if (!canAddPlace) return false;
    update((d) => d.places = [...d.places, place]);
    return true;
  }

  void removePlace(RfqPlace place) => update((d) => d.places = [...d.places]..remove(place));

  // ---- The service -------------------------------------------------------------------------

  void setCategory(String key) {
    if (key == draft.category) return;
    draft
      ..category = key
      ..subcategory = ''
      ..service = '';
    _specialisations = const [];
    _revalidate();
    notifyListeners();
  }

  Future<void> setSubcategory(String key) async {
    if (key == draft.subcategory) return;
    draft
      ..subcategory = key
      ..service = '';
    _specialisations = const [];
    _revalidate();
    notifyListeners();
    final node = _subcategoryNode;
    if (node != null) await _loadSpecialisations(node.id);
  }

  void setService(String key) => update((d) => d.service = key);

  // ---- Line items, audience, criteria ---------------------------------------------------------

  void addItem(RfqItem item) => update((d) => d.items = [...d.items, item]);

  void replaceItem(int index, RfqItem item) => update((d) => d.items = [...d.items]..[index] = item);

  void removeItem(int index) => update((d) => d.items = [...d.items]..removeAt(index));

  void setAudience(Audience audience) => update((d) => d.audience = audience);

  void toggleInvited(SupplierRef s) {
    final list = List.of(draft.invited);
    final i = list.indexWhere((x) => x.vendorId == s.vendorId);
    if (i >= 0) {
      list.removeAt(i);
    } else {
      list.add(s);
    }
    update((d) => d.invited = list);
  }

  void toggleCompliance(String key) {
    final set = {...draft.compliance};
    if (!set.remove(key)) set.add(key);
    update((d) => d.compliance = set);
  }

  // ---- Files -------------------------------------------------------------------------------

  /// Takes the files the person chose: each is checked (accepted type, ten megabytes at most, room left),
  /// then sent one at a time as a `rfq-attachment` upload and added with a title to start from. What was
  /// not taken is said in [uploadNotice]; a file the API refused stays in [uploads] with its sentence.
  Future<void> addFiles(List<PickedRfqFile> picked) async {
    if (picked.isEmpty) return;
    final problems = <String>[];
    final room = RfqLimits.maxAttachments - draft.attachments.length - _uploads.length;
    final accepted = <PendingUpload>[];
    for (final file in picked) {
      if (accepted.length >= room) {
        problems.add(
          room <= 0
              ? 'You have attached the maximum of ${RfqLimits.maxAttachments} files.'
              : 'Only $room more file${room == 1 ? '' : 's'} fit.',
        );
        break;
      }
      if (mimeTypeFor(file.name) == null) {
        problems.add('${file.name} is not a PDF, Office, text, zip or image file.');
      } else if (file.size > RfqLimits.maxUploadBytes) {
        problems.add('${file.name} is over 10 MB.');
      } else {
        accepted.add(PendingUpload(file));
      }
    }
    _uploadNotice = problems.isEmpty ? null : problems.join(' ');
    _uploads.addAll(accepted);
    notifyListeners();
    for (final upload in accepted) {
      await _send(upload);
    }
  }

  Future<void> retryUpload(PendingUpload upload) => _send(upload);

  void dismissUpload(PendingUpload upload) {
    _uploads.remove(upload);
    notifyListeners();
  }

  void dismissUploadNotice() {
    _uploadNotice = null;
    notifyListeners();
  }

  Future<void> _send(PendingUpload upload) async {
    upload.error = null;
    _uploading++;
    notifyListeners();
    try {
      final stored = await repository.uploadFile(upload.file, purpose: 'rfq-attachment');
      _uploads.remove(upload);
      draft.attachments = [...draft.attachments, stored];
    } catch (e) {
      upload.error = ApiError.from(e).message;
    } finally {
      _uploading--;
      _revalidate();
      notifyListeners();
    }
  }

  void setAttachmentTitle(int index, String title) {
    update((d) => d.attachments = [...d.attachments]..[index] = _retitled(d.attachments[index], title));
  }

  RfqFile _retitled(RfqFile f, String title) => RfqFile(
    id: f.id,
    title: title.length > RfqLimits.attachmentTitle ? title.substring(0, RfqLimits.attachmentTitle) : title,
    url: f.url,
    name: f.name,
    mimeType: f.mimeType,
    size: f.size,
  );

  void removeAttachment(int index) => update((d) => d.attachments = [...d.attachments]..removeAt(index));

  /// The files differ from what the requirement has stored: an edit then sends the whole list.
  bool get attachmentsChanged {
    final stored = _source?.files ?? const <RfqFile>[];
    final now = draft.attachments;
    if (stored.length != now.length) return true;
    for (var i = 0; i < now.length; i++) {
      if (stored[i].url != now[i].url || stored[i].title.trim() != now[i].title.trim()) return true;
    }
    return false;
  }

  // ---- Checking and sending -----------------------------------------------------------------

  /// Once a send has said what is wrong, the list follows what is typed.
  void _revalidate() {
    if (_problems.isEmpty) return;
    _problems = direct ? _quoteProblems() : _draftProblems(goingLive: _lastGoingLive);
  }

  bool _lastGoingLive = true;

  Map<String, String> _draftProblems({required bool goingLive}) {
    // On the clock the date picker uses (RfqClock), so a day the picker offered is never already past.
    final out = draft.problems(
      goingLive: goingLive,
      askCompany: askCompany,
      effectiveTitle: effectiveTitle,
      editing: editing,
      needsVerifiedEmail: needsWorkEmail,
      now: RfqClock.now(),
    );
    // A new requirement is held only to what its form asks (see [_newRequirement]).
    if (!editing) {
      for (final key in ['budget', 'items', 'invited']) {
        out.remove(key);
      }
      if (!draft.isRfq) out.remove('dueDate');
    }
    return out;
  }

  Map<String, String> _quoteProblems() => quote.problems(hasItem: target?.item != null, askPhone: _askPhone);

  /// Checks the form as a send would, without sending; true when it is ready.
  bool review({required bool publish}) {
    _lastGoingLive = publish;
    _problems = direct ? _quoteProblems() : _draftProblems(goingLive: publish);
    _error = null;
    notifyListeners();
    return _problems.isEmpty;
  }

  /// Sends it: a new requirement as a draft or live, an edit, or a quote
  /// request. False when the form has problems or the API refused; the values
  /// stay as typed either way.
  Future<bool> submit({required bool publish}) async {
    if (_sending || uploading || rfqNeedsCompany) return false;
    if (!review(publish: publish)) return false;
    _sending = true;
    _error = null;
    _workEmailRefused = false;
    notifyListeners();
    try {
      if (direct) {
        final t = target!;
        _result = await repository.create(quote.toCreate(vendorId: t.vendorId, item: t.item, sendPhone: _askPhone));
      } else if (editing) {
        await repository.update(
          editingId!,
          draft.toUpdate(
            effectiveTitle: effectiveTitle,
            companyFromAccount: companyFromAccount,
            sendAttachments: attachmentsChanged,
          ),
        );
        final publishing = publish && _source?.status == RfqStatus.draft;
        if (publishing) await repository.act(editingId!, RfqAction.publish);
        _result = PostResult(
          id: editingId!,
          kind: draft.kind,
          status: publishing ? RfqStatus.published : (_source?.status ?? RfqStatus.draft),
        );
      } else {
        _result = await repository.create(_newRequirement(publish: publish));
      }
      return true;
    } catch (e) {
      final failure = ApiError.from(e);
      final message = failure.message;
      final field = _email;
      if (failure.code == 'WORK_EMAIL_NEEDED' && field != null) {
        // The API holds the address unproven: the field comes back with its sentence, and nothing else is said.
        _workEmailRefused = true;
        field.markUnverified(message);
        draft.email = '';
      } else {
        _error = message;
      }
      if (direct && !_askPhone && isPhoneRefusal(message)) _askPhone = true;
      return false;
    } finally {
      _sending = false;
      notifyListeners();
    }
  }

  /// The fields the website's composer asks of a new requirement, and only those. It asks no budget, line items,
  /// invitations or reply-by day, so none goes out unseen (from a copy, or a date picked before the kind changed): a
  /// new requirement is open to every matching supplier, and an enquiry runs until its poster closes it.
  Map<String, dynamic> _newRequirement({required bool publish}) {
    final body = draft.toCreate(
      status: publish ? RfqStatus.published : RfqStatus.draft,
      effectiveTitle: effectiveTitle,
      companyFromAccount: companyFromAccount,
    );
    for (final key in _notAskedOnCreate) {
      body.remove(key);
    }
    body['visibility'] = RfqVisibility.public.wire;
    if (!draft.isRfq) body.remove('dueDate');
    return body;
  }

  static const _notAskedOnCreate = ['budget', 'items', 'vendorIds'];

  /// "Post another": a blank form after a post.
  void reset() {
    _result = null;
    _error = null;
    _problems = const {};
    _titleEdited = false;
    _uploads.clear();
    _uploadNotice = null;
    final poster = _poster;
    final kind = draft.kind;
    _adopt(RequirementDraft()..kind = kind);
    draft
      ..title = ''
      ..items = []
      ..invited = []
      ..attachments = []
      ..audience = Audience.open
      ..contactName = poster?.name ?? ''
      ..email = _contactEmail
      ..contactPhone = poster?.phone ?? ''
      ..companyName = poster?.companyName ?? '';
    notifyListeners();
  }

  // ---- Inviting at create -----------------------------------------------------------------

  Future<List<SupplierHit>> findSuppliers(String query) => repository.findSuppliers(query);
}
