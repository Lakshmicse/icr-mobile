import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:provider/provider.dart';

import '../../../core/theme/app_colors.dart';
import '../../rfq/rfq_format.dart' show pickedDay;
import '../../rfq/widgets/composer_parts.dart' show pickDay;
import '../../rfq/widgets/rfq_widgets.dart' show pickOne;
import '../../work_email/work_email_field.dart';
import '../../work_email/work_email_scope.dart';
import '../catalog_models.dart';
import '../marketplace_controller.dart';
import '../marketplace_models.dart';
import '../marketplace_navigation.dart';
import '../marketplace_styles.dart';
import '../quote_controller.dart';
import '../quote_models.dart';
import 'market_sheets.dart';

/// "Request a Quote": the website's two quote forms, as a sheet. Both create the same private requirement, addressed
/// to this supplier only (`POST /rfq`), and land on a confirmation with the way to the requirement.
///
/// - The **card** (the profile's `SupplierQuoteCard`): the Enquiry and Quick RFQ Desk tabs, with who to call. It
///   opens on [mode], else on Enquiry when [enquiryAbout] names a product, else on the RFQ tab ("Request for Quote
///   (RFQ)" and a service's Get Quote, as the website's `askForQuote`).
/// - The **item** form (a product's `RequestQuoteDialog`): opened with a [product], or with [items] or [alsoTo], and
///   no [mode]. The RFQ list sends one request to several suppliers ([alsoTo], after [supplier]) for several products
///   ([items], each with its quantity, shown as they are).
///
/// [service] or [product] is what the request is about (a row's Get Quote); [services] are the supplier's services
/// when the profile already has them.
Future<void> showRequestQuoteSheet(
  BuildContext context,
  Supplier supplier, {
  CatalogService? service,
  CatalogProduct? product,
  List<CatalogService>? services,
  QuoteMode? mode,
  String? enquiryAbout,
  List<QuoteItem> items = const [],
  List<QuoteRecipient> alsoTo = const [],
}) async {
  final itemShape = mode == null && (product != null || items.isNotEmpty || alsoTo.isNotEmpty);
  final controller = QuoteController(
    repository: context.read<MarketplaceController>().repository,
    supplier: supplier,
    service: service,
    product: product,
    services: services,
    workEmail: workEmailRepositoryOf(context),
    mode: mode,
    enquiryAbout: enquiryAbout,
    itemShape: itemShape,
    items: items,
    alsoTo: alsoTo,
  )..load();
  await showMartSheet<void>(
    context,
    builder: (_) => ChangeNotifierProvider<QuoteController>.value(value: controller, child: const RequestQuoteSheet()),
  );
  controller.dispose();
}

class RequestQuoteSheet extends StatelessWidget {
  const RequestQuoteSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QuoteController>();
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: q.sent == null ? 0.92 : 0.5,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) {
        if (q.sent != null) return _Sent(sent: q.sent!);
        if (q.itemShape) return q.ownListing ? _Note(scroll: scroll, tabs: false) : _ItemForm(scroll: scroll);
        return q.viewer == QuoteViewer.buyer ? _CardForm(scroll: scroll) : _Note(scroll: scroll, tabs: true);
      },
    );
  }
}

/// The heading every shape opens with, and who it goes to.
class _Heading extends StatelessWidget {
  const _Heading();

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QuoteController>();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text('Request a Quote', style: MartText.sheetTitle),
        const SizedBox(height: 4),
        if (q.itemShape) ...[
          Text(
            q.recipients.length == 1
                ? 'Sent privately to 1 company:'
                : 'Sent privately to ${q.recipients.length} companies:',
            style: MartText.sheetRowMuted,
          ),
          const SizedBox(height: 6),
          Wrap(
            key: const ValueKey('quote-to'),
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final r in q.recipients)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(color: MartColors.cardFill, borderRadius: BorderRadius.circular(999)),
                  child: Text(r.name, style: MartText.sheetRow.copyWith(fontSize: 12)),
                ),
            ],
          ),
        ] else
          Row(
            children: [
              const Icon(LucideIcons.lock, size: 12, color: AppColors.outline),
              const SizedBox(width: 5),
              Expanded(child: Text('Sent privately to ${q.supplier.name}.', style: MartText.sheetRowMuted)),
            ],
          ),
      ],
    );
  }
}

/// The card's two tabs, underlined as the app's other tabs are. Switching keeps what was typed.
class _Tabs extends StatelessWidget {
  const _Tabs();

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QuoteController>();
    Widget tab(QuoteMode mode, String label) {
      final on = q.mode == mode;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            key: ValueKey(mode == QuoteMode.enquiry ? 'quote-tab-enquiry' : 'quote-tab-rfq'),
            onTap: q.sending ? null : () => q.pickMode(mode),
            child: Container(
              height: 42,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: on ? AppColors.primary : Colors.transparent, width: 2)),
              ),
              child: Text(
                label,
                style: MartText.sheetRow.copyWith(
                  fontWeight: FontWeight.w700,
                  color: on ? AppColors.primary : AppColors.onSurfaceVariant,
                ),
              ),
            ),
          ),
        ),
      );
    }

    return DecoratedBox(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: MartColors.rule)),
      ),
      child: Row(children: [tab(QuoteMode.enquiry, 'Enquiry'), tab(QuoteMode.rfq, 'Quick RFQ Desk')]),
    );
  }
}

/// The note in place of the form: the company's own listing, or a member whose role does not send quote requests.
class _Note extends StatelessWidget {
  const _Note({required this.scroll, required this.tabs});

  final ScrollController scroll;
  final bool tabs;

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QuoteController>();
    final own = q.ownListing;
    return ListView(
      controller: scroll,
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      children: [
        const _Heading(),
        if (tabs) ...[const SizedBox(height: 10), const _Tabs()],
        const SizedBox(height: 14),
        Text(
          own ? ownListingNote : quoteIneligibleNote,
          key: ValueKey(own ? 'quote-own-listing' : 'quote-ineligible'),
          style: MartText.sheetRow,
        ),
        const SizedBox(height: 16),
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Close')),
      ],
    );
  }
}

/// Brings a refused field into view after a send (the card is taller than a phone's screen, and a refusal for a field
/// near the top would otherwise go unseen from the button): each field the controller can name carries an anchor.
mixin _RevealsRefusals<T extends StatefulWidget> on State<T> {
  final _anchors = <String, GlobalKey>{};

  ScrollController get scroll;

  /// The anchor of a field [QuoteController.firstProblem] can name.
  GlobalKey anchor(String field) => _anchors.putIfAbsent(field, () => GlobalKey(debugLabel: 'quote-$field'));

  /// Sends; when refused, scrolls to the first field that says why (else to the API's line above the button).
  Future<void> send() async {
    final q = context.read<QuoteController>();
    FocusScope.of(context).unfocus();
    if (await q.submit() || !mounted) return;
    final field = q.firstProblem;
    if (field != null) await _reveal(field);
  }

  Future<void> _reveal(String field) async {
    // The refusal is drawn first, so the field (one the refusal brought, such as the work email) exists and is
    // measured with its sentence.
    await WidgetsBinding.instance.endOfFrame;
    final key = _anchors[field];
    if (!mounted || key == null) return;
    var target = key.currentContext;
    if (target == null && scroll.hasClients) {
      // The list builds only what is near the screen: walk down from the top a screen at a time until it is built.
      final position = scroll.position;
      var offset = 0.0;
      while (target == null && mounted) {
        position.jumpTo(offset.clamp(0.0, position.maxScrollExtent));
        await WidgetsBinding.instance.endOfFrame;
        target = key.currentContext;
        if (offset >= position.maxScrollExtent) break;
        offset += position.viewportDimension;
      }
    }
    if (!mounted || target == null || !target.mounted) return;
    await Scrollable.ensureVisible(target, duration: const Duration(milliseconds: 250), alignment: 0.05);
  }
}

/// The profile's card: who to call, the service, and on the RFQ tab the scope and the timeline.
class _CardForm extends StatefulWidget {
  const _CardForm({required this.scroll});

  final ScrollController scroll;

  @override
  State<_CardForm> createState() => _CardFormState();
}

class _CardFormState extends State<_CardForm> with _RevealsRefusals {
  @override
  ScrollController get scroll => widget.scroll;

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QuoteController>();
    final options = q.options;
    final rfq = q.mode == QuoteMode.rfq;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: scroll,
            padding: EdgeInsets.fromLTRB(20, 0, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
            children: [
              const _Heading(),
              const SizedBox(height: 10),
              const _Tabs(),
              const SizedBox(height: 16),
              _Field(
                key: anchor('name'),
                label: 'Name',
                child: _Input(
                  fieldKey: 'quote-name',
                  controller: q.name,
                  enabled: !q.sending,
                  maxLength: QuoteLimits.contactName,
                  error: q.nameProblem,
                ),
              ),
              const SizedBox(height: 12),
              _Field(
                key: anchor('contactPhone'),
                label: 'Contact No.',
                child: _Input(
                  fieldKey: 'quote-phone',
                  controller: q.contactPhone,
                  enabled: !q.sending,
                  keyboardType: TextInputType.phone,
                  maxLength: 30,
                  hint: '+91 98765 43210',
                  error: q.contactPhoneProblem,
                ),
              ),
              const SizedBox(height: 12),
              _Field(
                key: anchor('company'),
                label: 'Requested for Company',
                child: _Input(
                  fieldKey: 'quote-company',
                  controller: q.company,
                  enabled: !q.sending,
                  maxLength: QuoteLimits.companyName,
                  error: q.companyProblem,
                ),
              ),
              if (q.workEmailField != null) ...[const SizedBox(height: 12), _WorkEmail(key: anchor('email'), q: q)],
              if (options == null)
                const Padding(
                  padding: EdgeInsets.only(top: 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                  ),
                )
              else if (options.isNotEmpty || q.service != null) ...[
                const SizedBox(height: 12),
                _Field(
                  label: 'Required Service',
                  child: InputDecorator(
                    decoration: _decoration(),
                    child: DropdownButtonHideUnderline(
                      child: DropdownButton<String>(
                        key: const ValueKey('quote-service'),
                        isExpanded: true,
                        isDense: true,
                        value: q.service?.id,
                        style: MartText.sheetRow.copyWith(fontSize: 14),
                        items: [
                          for (final s in _optionsWith(options, q.service))
                            DropdownMenuItem<String>(
                              value: s.id,
                              child: Text(
                                s.name,
                                overflow: TextOverflow.ellipsis,
                                style: MartText.sheetRow.copyWith(fontSize: 14),
                              ),
                            ),
                        ],
                        onChanged: q.sending
                            ? null
                            : (id) => q.pickService(_optionsWith(options, q.service).firstWhere((s) => s.id == id)),
                      ),
                    ),
                  ),
                ),
              ],
              if (rfq) ...[
                const SizedBox(height: 12),
                _Field(
                  label: 'Project Scope or Area',
                  child: _Input(
                    fieldKey: 'quote-scope',
                    controller: q.scope,
                    enabled: !q.sending,
                    maxLength: QuoteLimits.scope,
                    showCounter: true,
                    hint: 'e.g. 50,000 sq.ft across two floors',
                  ),
                ),
                const SizedBox(height: 4),
                _Field(
                  label: 'Target Timeline',
                  child: _TwoByTwo(
                    children: [
                      for (final t in QuoteTimeline.values)
                        _Choice(
                          key: ValueKey('timeline-${t.name}'),
                          label: t.chip,
                          on: q.timeline == t,
                          onTap: q.sending ? null : () => q.pickTimeline(t),
                        ),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: 12),
              _Field(
                key: anchor('notes'),
                label: 'Brief Requirement',
                child: _Input(
                  fieldKey: 'quote-notes',
                  controller: q.notes,
                  enabled: !q.sending,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: QuoteLimits.notes,
                  showCounter: true,
                  hint: 'Add specific requirements, building height, access constraints…',
                  error: q.notesProblem,
                ),
              ),
              if (q.error != null) ...[
                const SizedBox(height: 8),
                KeyedSubtree(key: anchor('error'), child: _ErrorBox(q.error!)),
              ],
            ],
          ),
        ),
        _SendBar(label: 'Submit', onSend: send),
      ],
    );
  }
}

/// A product's form (the website's `RequestQuoteDialog`): what is needed, its category, city, budget and reply-by day.
class _ItemForm extends StatefulWidget {
  const _ItemForm({required this.scroll});

  final ScrollController scroll;

  @override
  State<_ItemForm> createState() => _ItemFormState();
}

class _ItemFormState extends State<_ItemForm> with _RevealsRefusals {
  @override
  ScrollController get scroll => widget.scroll;

  Future<void> _pickCategory(BuildContext context, QuoteController q) async {
    final options = q.categories ?? const <CategoryNode>[];
    final picked = await pickOne<CategoryNode>(
      context,
      title: 'Service Category',
      options: options,
      labelOf: (n) => n.name,
      selected: options.where((n) => n.key == q.category).firstOrNull,
      clearLabel: 'Any / Not Sure',
    );
    if (picked != null) q.pickCategory(picked.value?.key);
  }

  Future<void> _pickDue(BuildContext context, QuoteController q) async {
    final picked = await pickDay(context, current: q.dueDate, help: 'Replies Needed By');
    if (picked != null) q.pickDueDate(picked);
  }

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QuoteController>();
    final product = q.product;
    final due = q.dueDate;
    return Column(
      children: [
        Expanded(
          child: ListView(
            controller: scroll,
            padding: EdgeInsets.fromLTRB(20, 0, 20, 12 + MediaQuery.viewInsetsOf(context).bottom),
            children: [
              const _Heading(),
              const SizedBox(height: 16),
              if (product != null) ...[
                _ProductSummary(product: product),
                const SizedBox(height: 12),
                _Field(
                  key: anchor('quantity'),
                  label: 'Quantity',
                  child: TextField(
                    key: const ValueKey('quote-quantity'),
                    controller: q.quantity,
                    enabled: !q.sending,
                    keyboardType: TextInputType.number,
                    style: MartText.sheetRow.copyWith(fontSize: 14),
                    decoration: _decoration(hint: '1', error: q.quantityProblem, suffix: product.unit),
                  ),
                ),
                const SizedBox(height: 12),
              ] else if (q.items.isNotEmpty) ...[
                _ItemsList(items: q.items),
                const SizedBox(height: 12),
              ],
              _Field(
                key: anchor('title'),
                label: 'What Do You Need?',
                child: _Input(
                  fieldKey: 'quote-title',
                  controller: q.title,
                  enabled: !q.sending,
                  maxLength: QuoteLimits.title,
                  hint: 'e.g. Daily housekeeping for a 3-floor office',
                  error: q.titleProblem,
                ),
              ),
              const SizedBox(height: 12),
              _Field(
                label: 'Service Category',
                child: InkWell(
                  key: const ValueKey('quote-category'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: q.sending || q.categories == null ? null : () => _pickCategory(context, q),
                  child: InputDecorator(
                    decoration: _decoration(),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            q.categoryName ?? 'Any / Not Sure',
                            style: MartText.sheetRow.copyWith(fontSize: 14),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const Icon(LucideIcons.chevronDown, size: 16, color: AppColors.outline),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _Field(
                label: 'City',
                child: _Input(
                  fieldKey: 'quote-city',
                  controller: q.city,
                  enabled: !q.sending,
                  maxLength: QuoteLimits.city,
                ),
              ),
              const SizedBox(height: 12),
              _Field(
                key: anchor('budget'),
                label: 'Budget (₹)',
                child: _Input(
                  fieldKey: 'quote-budget',
                  controller: q.budget,
                  enabled: !q.sending,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
                  error: q.budgetProblem,
                ),
              ),
              const SizedBox(height: 12),
              _Field(
                key: anchor('due'),
                label: 'Replies Needed By',
                child: InkWell(
                  key: const ValueKey('quote-due'),
                  borderRadius: BorderRadius.circular(10),
                  onTap: q.sending ? null : () => _pickDue(context, q),
                  child: InputDecorator(
                    decoration: _decoration(
                      error: q.dueProblem,
                      helper: q.dueProblem == null ? 'Suppliers can respond until the end of this day' : null,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            due == null ? 'Select a date' : pickedDay(due),
                            style: due == null
                                ? MartText.sheetRowMuted.copyWith(fontSize: 14)
                                : MartText.sheetRow.copyWith(fontSize: 14),
                          ),
                        ),
                        if (due != null)
                          InkWell(
                            key: const ValueKey('quote-due-clear'),
                            onTap: q.sending ? null : () => q.pickDueDate(null),
                            child: const Icon(LucideIcons.x, size: 16, color: AppColors.outline),
                          )
                        else
                          const Icon(LucideIcons.calendar, size: 16, color: AppColors.outline),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              _Field(
                label: 'Describe the Requirement',
                child: _Input(
                  fieldKey: 'quote-description',
                  controller: q.description,
                  enabled: !q.sending,
                  minLines: 3,
                  maxLines: 8,
                  maxLength: QuoteLimits.description,
                  hint: 'Scope, site size, frequency, any specifics…',
                ),
              ),
              if (q.needsPhone) ...[
                const SizedBox(height: 12),
                _Field(
                  key: anchor('phone'),
                  label: 'Mobile Number',
                  child: _Input(
                    fieldKey: 'quote-phone',
                    controller: q.phone,
                    enabled: !q.sending,
                    keyboardType: TextInputType.phone,
                    hint: '+91 98765 43210',
                    error: q.phoneProblem,
                    helper:
                        '${q.supplier.name} may reply by phone. It is saved to your profile and not shown on the request.',
                  ),
                ),
              ],
              // Acting for no company (or not known to act for one): the API asks the company it is for.
              if (q.asksCompany) ...[
                const SizedBox(height: 12),
                _Field(
                  key: anchor('company'),
                  label: 'Requested for Company',
                  child: _Input(
                    fieldKey: 'quote-company',
                    controller: q.company,
                    enabled: !q.sending,
                    maxLength: QuoteLimits.companyName,
                    error: q.companyProblem,
                  ),
                ),
              ],
              if (q.workEmailField != null) ...[const SizedBox(height: 12), _WorkEmail(key: anchor('email'), q: q)],
              if (q.error != null) ...[
                const SizedBox(height: 8),
                KeyedSubtree(key: anchor('error'), child: _ErrorBox(q.error!)),
              ],
            ],
          ),
        ),
        _SendBar(label: 'Send Request', onSend: send),
      ],
    );
  }
}

/// The button pinned under the form.
class _SendBar extends StatelessWidget {
  const _SendBar({required this.label, required this.onSend});

  final String label;

  /// The form's send, which brings a refused field into view.
  final Future<void> Function() onSend;

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QuoteController>();
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
        child: SizedBox(
          width: double.infinity,
          height: 46,
          child: FilledButton.icon(
            key: const ValueKey('quote-send'),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            onPressed: q.sending ? null : onSend,
            icon: q.sending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(LucideIcons.send, size: 16),
            label: Text(q.sending ? 'Sending…' : label, style: MartText.sheetButton),
          ),
        ),
      ),
    );
  }
}

/// The API's refusal, above the button.
class _ErrorBox extends StatelessWidget {
  const _ErrorBox(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Container(
    key: const ValueKey('quote-error'),
    padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(
      color: AppColors.errorContainer.withValues(alpha: 0.5),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(message, style: MartText.sheetRow.copyWith(color: AppColors.onErrorContainer, fontSize: 13)),
  );
}

/// The supplier's services, with the one the request names added when the
/// supplier's own list does not hold it.
List<CatalogService> _optionsWith(List<CatalogService> options, CatalogService? chosen) => [
  ...options,
  if (chosen != null && !options.any((s) => s.id == chosen.id)) chosen,
];

InputDecoration _decoration({String? hint, String? error, String? helper, String? suffix}) => InputDecoration(
  hintText: hint,
  hintStyle: MartText.sheetRowMuted.copyWith(fontSize: 14),
  errorText: error,
  errorMaxLines: 3,
  helperText: helper,
  helperMaxLines: 3,
  suffixText: suffix,
  isDense: true,
  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
  border: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: AppColors.outlineVariant),
  ),
  enabledBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: AppColors.outlineVariant),
  ),
  focusedBorder: OutlineInputBorder(
    borderRadius: BorderRadius.circular(10),
    borderSide: const BorderSide(color: AppColors.primary, width: 1.5),
  ),
);

/// A text box of the form, with its limit held and (only where asked) shown.
class _Input extends StatelessWidget {
  const _Input({
    required this.fieldKey,
    required this.controller,
    required this.enabled,
    this.maxLength,
    this.showCounter = false,
    this.keyboardType,
    this.minLines,
    this.maxLines = 1,
    this.hint,
    this.error,
    this.helper,
  });

  final String fieldKey;
  final TextEditingController controller;
  final bool enabled;
  final int? maxLength;
  final bool showCounter;
  final TextInputType? keyboardType;
  final int? minLines;
  final int maxLines;
  final String? hint;
  final String? error;
  final String? helper;

  @override
  Widget build(BuildContext context) => TextField(
    key: ValueKey(fieldKey),
    controller: controller,
    enabled: enabled,
    keyboardType: keyboardType,
    minLines: minLines,
    maxLines: maxLines,
    maxLength: maxLength,
    maxLengthEnforcement: MaxLengthEnforcement.enforced,
    buildCounter: showCounter ? null : (context, {required currentLength, required isFocused, maxLength}) => null,
    style: MartText.sheetRow.copyWith(fontSize: 14),
    decoration: _decoration(hint: hint, error: error, helper: helper),
  );
}

class _Field extends StatelessWidget {
  const _Field({super.key, required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text(label, style: MartText.sheetSection),
      ),
      child,
    ],
  );
}

class _Choice extends StatelessWidget {
  const _Choice({super.key, required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide(color: on ? AppColors.primary : AppColors.outlineVariant),
    );
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? AppColors.primary : Colors.white,
        shape: shape,
        child: InkWell(
          customBorder: shape,
          onTap: onTap,
          child: ConstrainedBox(
            // As tall as the old grid's cells at the usual size; taller when large type wraps the words.
            constraints: const BoxConstraints(minHeight: 36),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Center(
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: MartText.sheetRow.copyWith(
                    color: on ? Colors.white : AppColors.onSurface,
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Choices two to a row, each row as tall as its tallest, so a choice grows with its words (large type) rather than
/// keeping a fixed shape (the website's two-column grid).
class _TwoByTwo extends StatelessWidget {
  const _TwoByTwo({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (var i = 0; i < children.length; i += 2) ...[
        if (i > 0) const SizedBox(height: 8),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: children[i]),
              const SizedBox(width: 8),
              Expanded(child: i + 1 < children.length ? children[i + 1] : const SizedBox.shrink()),
            ],
          ),
        ),
      ],
    ],
  );
}

/// The work email in the sheet's own look: its label and boxes as the fields around it.
class _WorkEmail extends StatelessWidget {
  const _WorkEmail({super.key, required this.q});

  final QuoteController q;

  @override
  Widget build(BuildContext context) => WorkEmailField(
    controller: q.workEmailField!,
    error: q.emailProblem,
    enabled: !q.sending,
    labelStyle: MartText.sheetSection,
    inputStyle: MartText.sheetRow.copyWith(fontSize: 14),
    decoration: ({hint, error}) => _decoration(hint: hint, error: error),
  );
}

/// The RFQ list's products, as they will be sent (the website's read-only list): name, and quantity with its unit.
class _ItemsList extends StatelessWidget {
  const _ItemsList({required this.items});

  final List<QuoteItem> items;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: const ValueKey('quote-items'),
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: MartColors.rule),
          bottom: BorderSide(color: MartColors.rule),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(items.length == 1 ? '1 Product' : '${items.length} Products', style: MartText.sheetRowMuted),
          for (final item in items) ...[
            const SizedBox(height: 4),
            Row(
              children: [
                Expanded(
                  child: Text(
                    item.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: MartText.sheetRow.copyWith(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Text(quoteItemQuantity(item), style: MartText.sheetRowMuted.copyWith(fontSize: 13)),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _ProductSummary extends StatelessWidget {
  const _ProductSummary({required this.product});

  final CatalogProduct product;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10),
      decoration: const BoxDecoration(
        border: Border(
          top: BorderSide(color: MartColors.rule),
          bottom: BorderSide(color: MartColors.rule),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Product', style: MartText.sheetRowMuted),
                const SizedBox(height: 2),
                Text(
                  product.name,
                  style: MartText.sheetRow.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          if (product.priceLabel != null) Text(product.priceLabel!, style: MartText.sheetRow),
        ],
      ),
    );
  }
}

class _Sent extends StatelessWidget {
  const _Sent({required this.sent});

  final QuoteSent sent;

  @override
  Widget build(BuildContext context) {
    final q = context.watch<QuoteController>();
    final nav = MarketplaceScope.navigationOf(context);
    final links = MarketplaceScope.linksOf(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 4, 24, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: const BoxDecoration(color: AppColors.successTint, shape: BoxShape.circle),
            child: const Icon(LucideIcons.check, size: 28, color: AppColors.successInk),
          ),
          const SizedBox(height: 14),
          Text('Request Sent', key: const ValueKey('quote-sent'), style: MartText.sheetTitle),
          const SizedBox(height: 6),
          Text(
            '${q.supplier.name} has received your request. You will be notified when a quote arrives.',
            textAlign: TextAlign.center,
            style: MartText.sheetRowMuted.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 18),
          SizedBox(
            width: double.infinity,
            height: 44,
            child: FilledButton(
              key: const ValueKey('quote-view'),
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              ),
              onPressed: () {
                Navigator.pop(context);
                nav.openRfq(context, links, sent.id);
              },
              child: Text('View My Request', style: MartText.sheetButton),
            ),
          ),
          TextButton(
            key: const ValueKey('quote-done'),
            onPressed: () => Navigator.pop(context),
            child: Text('Done', style: MartText.sheetLink),
          ),
        ],
      ),
    );
  }
}
