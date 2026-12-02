import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../../../core/api/api_error.dart';
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_scope.dart';
import 'module_look.dart';
import 'people_module.dart';

/// "People you may know" in full: the module's "Show all" and its title row (HOME_TIMELINE.md §1.7). A white page
/// under the timeline's controller and nav ([TimelineScope.push]), so a Connect here is the module's too.
Future<void> openPeopleYouMayKnow(BuildContext context) =>
    TimelineScope.push<void>(context, (_) => const PeopleYouMayKnowScreen());

/// The reader's suggestions a page at a time (`GET /network/suggestions?limit=&page=`), each row as the module draws
/// it: photo, name, headline, why, and Connect. The LinkedIn pass pages them (up to [maxPages], the website's
/// `SUGGESTION_PAGES_MAX`); portal `main` ignores `page` and answers the first page again, which adds nobody, so the
/// list ends there.
class PeopleYouMayKnowScreen extends StatefulWidget {
  const PeopleYouMayKnowScreen({super.key});

  /// The most the API gives at once (`limit` 1..24); 20 fills a phone screen twice.
  static const pageSize = 20;

  /// The website never pages "Suggestions for you" past ten pages.
  static const maxPages = 10;

  /// The keys' module name for this list's rows (`module-row:people-list:<id>`), apart from the module's under it.
  static const kind = 'people-list';

  @override
  State<PeopleYouMayKnowScreen> createState() => _PeopleYouMayKnowScreenState();
}

class _PeopleYouMayKnowScreenState extends State<PeopleYouMayKnowScreen> {
  final _scroll = ScrollController();
  final _people = <PersonSuggestion>[];

  /// Who the reader invited, or stopped inviting, from this list (the module's people keep theirs in the controller).
  final _states = <String, ConnectState>{};
  int _page = 0;
  bool _loading = false;
  bool _done = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    // The module's people first, as the reader just saw them; the pages add whoever is not there yet.
    _people.addAll(context.read<TimelineController>().people);
    _scroll.addListener(_nearEnd);
    _load();
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _nearEnd() {
    if (_scroll.hasClients && _scroll.position.extentAfter < 600) _load();
  }

  Future<void> _load() async {
    if (_loading || _done) return;
    final repository = context.read<TimelineController>().repository;
    setState(() {
      _loading = true;
      _error = null;
    });
    final next = _page + 1;
    try {
      final batch = await repository.suggestions(limit: PeopleYouMayKnowScreen.pageSize, page: next);
      if (!mounted) return;
      final known = {for (final p in _people) p.id};
      final fresh = [
        for (final p in batch)
          if (known.add(p.id)) p,
      ];
      setState(() {
        _people.addAll(fresh);
        _page = next;
        _loading = false;
        _done =
            batch.length < PeopleYouMayKnowScreen.pageSize || fresh.isEmpty || next >= PeopleYouMayKnowScreen.maxPages;
      });
      // A short first page leaves nothing to scroll: ask for the next while there is room.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _nearEnd();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = ApiError.from(e).message;
      });
    }
  }

  /// A person's invitation as the reader left it: the controller's for the module's people, this list's otherwise.
  ConnectState _stateOf(PersonSuggestion person, List<PersonSuggestion> module) {
    for (final p in module) {
      if (p.id == person.id) return p.state;
    }
    return _states[person.id] ?? person.state;
  }

  @override
  Widget build(BuildContext context) {
    final module = context.select<TimelineController, List<PersonSuggestion>>((c) => c.people);
    final padding = MediaQuery.paddingOf(context);
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark.copyWith(statusBarColor: LiLook.white),
      child: Scaffold(
        backgroundColor: LiLook.white,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(height: padding.top),
            const _PageBar(title: 'People you may know'),
            const ModuleDivider(inset: false),
            Expanded(child: _list(module, padding.bottom)),
          ],
        ),
      ),
    );
  }

  Widget _list(List<PersonSuggestion> module, double bottom) {
    if (_people.isEmpty) {
      if (_loading) return const Center(child: _Spinner());
      return _Notice(
        text: _error ?? 'No one to suggest right now. Check back later.',
        action: _error == null ? null : 'Try again',
        onAction: _load,
      );
    }
    final tail = _loading || _error != null;
    return ListView.builder(
      key: const ValueKey('people-list'),
      controller: _scroll,
      padding: EdgeInsets.only(bottom: bottom + LiLook.side),
      itemCount: _people.length + (tail ? 1 : 0),
      itemBuilder: (context, i) {
        if (i == _people.length) {
          return _error != null
              ? _Notice(text: _error!, action: 'Try again', onAction: _load)
              : const Padding(
                  padding: EdgeInsets.symmetric(vertical: 16),
                  child: Center(child: _Spinner()),
                );
        }
        final person = _people[i];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (i > 0) const ModuleDivider(),
            PersonRow(
              person: person,
              kind: PeopleYouMayKnowScreen.kind,
              state: _stateOf(person, module),
              onStateChanged: (state) => setState(() => _states[person.id] = state),
            ),
          ],
        );
      },
    );
  }
}

/// The page's bar: LinkedIn's 44.2 dp of white, the back arrow where the Home bar's buttons sit their glyphs, then the
/// title (16 sp 600, the module row's name role).
class _PageBar extends StatelessWidget {
  const _PageBar({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: LiLook.topBar,
      child: Row(
        children: [
          Semantics(
            button: true,
            label: 'Back',
            excludeSemantics: true,
            child: InkResponse(
              key: const ValueKey('people-back'),
              radius: 20,
              onTap: () => Navigator.of(context).maybePop(),
              child: const SizedBox.square(
                dimension: LiLook.barButton,
                child: Stack(
                  children: [
                    Positioned(
                      left: LiLook.barGlyphInset,
                      top: LiLook.barGlyphInset,
                      child: LiIcon(LiGlyph.back, size: LiLook.barGlyph, color: LiLook.icon),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: LiType.moduleName, maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
          ),
          const SizedBox(width: LiLook.side),
        ],
      ),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) =>
      const SizedBox.square(dimension: 22, child: CircularProgressIndicator(strokeWidth: 2, color: LiLook.blue));
}

class _Notice extends StatelessWidget {
  const _Notice({required this.text, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            text,
            textAlign: TextAlign.center,
            style: LiType.body.copyWith(color: LiLook.secondary),
            textHeightBehavior: liParagraph,
          ),
          if (action != null) ...[
            const SizedBox(height: LiLook.side),
            LiPill(key: const ValueKey('people-retry'), label: action!, onTap: onAction),
          ],
        ],
      ),
    );
  }
}
