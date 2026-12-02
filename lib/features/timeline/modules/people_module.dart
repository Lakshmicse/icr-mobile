import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/util/links.dart' show showMessage;
import '../../forum/widgets/forum_sheets.dart' show confirm;
import '../data/timeline_models.dart';
import '../look/li_icons.dart';
import '../look/li_look.dart';
import '../timeline_controller.dart';
import '../timeline_nav.dart';
import 'module_look.dart';
import 'people_you_may_know_screen.dart';

/// "People you may know" between the timeline's posts (after the third, HOME_TIMELINE.md §1.7): LinkedIn's module
/// (spec §4.2) with the first three of the controller's suggestions; its title row and "Show all" open the whole list
/// ([openPeopleYouMayKnow]).
class PeopleModule extends StatelessWidget {
  const PeopleModule({super.key});

  /// LinkedIn's module shows three people.
  static const shown = 3;

  @override
  Widget build(BuildContext context) {
    final people = context.select<TimelineController, List<PersonSuggestion>>((c) => c.people);
    if (people.isEmpty) return const SizedBox.shrink();
    return ModuleCard(
      kind: TimelineModuleKind.people.name,
      title: 'People you may know',
      onShowAll: () => openPeopleYouMayKnow(context),
      rows: [for (final person in people.take(shown)) PersonRow(person: person, kind: TimelineModuleKind.people.name)],
    );
  }
}

/// One suggested person (spec §4.2): their 48 dp photo, their name (16 sp 600), their headline (14 sp, two lines at
/// most), 4 dp, the reason worded as the website words it (`PersonSuggestion.reasonLine`), and the Connect pill level
/// with the photo. Connect sends an invitation and reads "Pending" at once; Pending offers to withdraw it. The row
/// opens their profile. Used by the module and by the whole list, whose rows read the same.
class PersonRow extends StatelessWidget {
  const PersonRow({super.key, required this.person, required this.kind, this.state, this.onStateChanged});

  final PersonSuggestion person;

  /// The keys' module name (`module-row:<kind>:<id>`, `module-action:<kind>:<id>`).
  final String kind;

  /// Where the reader's invitation stands when the list knows better than [person] (the whole list keeps its own).
  final ConnectState? state;

  /// Told when Connect or a withdrawal settled (the whole list keeps its own record of who is pending).
  final ValueChanged<ConnectState>? onStateChanged;

  @override
  Widget build(BuildContext context) {
    final p = person.person;
    final reason = person.reasonLine;
    final subtitle = person.subtitle?.trim();
    return ModuleRow(
      key: ValueKey('module-row:$kind:${person.id}'),
      semanticLabel: [p.name, if (subtitle != null && subtitle.isNotEmpty) subtitle].join(', '),
      onTap: () => context.read<TimelineNav>().openProfile(context, person.id),
      picture: ModulePicture(picture: p.photo, name: p.name, round: true),
      lines: [
        LiTextBox(p.name, style: LiType.moduleName, firstLine: ModuleLook.nameLine),
        if (subtitle != null && subtitle.isNotEmpty)
          LiTextBox(
            subtitle,
            style: LiType.moduleDescription,
            firstLine: ModuleLook.descriptionLine,
            pitch: ModuleLook.descriptionPitch,
            maxLines: 2,
          ),
        if (reason != null) ...[
          const SizedBox(height: ModuleLook.peopleReasonGap),
          LiReasonLine(
            reason,
            face: person.mutuals.isEmpty ? null : person.mutuals.first,
            glyph: person.reason.signal == SuggestionSignal.active ? LiGlyph.clock : null,
          ),
        ],
      ],
      action: ConnectPill(person: person, kind: kind, state: state ?? person.state, onChanged: onStateChanged),
    );
  }
}

/// The row's pill: "Connect" (an invitation goes, "Pending" shows at once), "Pending" (asks before withdrawing the
/// invitation, the website's dialog) or "Connected" (they had invited the reader; nothing more to do here).
class ConnectPill extends StatelessWidget {
  const ConnectPill({super.key, required this.person, required this.kind, required this.state, this.onChanged});

  final PersonSuggestion person;
  final String kind;
  final ConnectState state;

  /// Told the new state once the controller has answered (the whole list keeps its own record).
  final ValueChanged<ConnectState>? onChanged;

  /// How long a withdrawn invitation keeps the reader from asking again (`NETWORK_LIMITS`, the website's dialog).
  static const reinviteDays = 21;

  Future<void> _connect(BuildContext context) async {
    final controller = context.read<TimelineController>();
    final error = await controller.connect(person.id);
    if (!context.mounted) return;
    if (error != null) {
      showMessage(context, error);
      return;
    }
    final relation = controller.relationOf(person.id);
    _changed(context, relation?.isConnected == true ? ConnectState.connected : ConnectState.pending);
  }

  Future<void> _withdraw(BuildContext context) async {
    final controller = context.read<TimelineController>();
    final sure = await confirm(
      context,
      title: 'Withdraw invitation?',
      body:
          'If you withdraw your invitation to ${person.person.name}, you cannot invite them again for '
          '$reinviteDays days.',
      action: 'Withdraw',
    );
    if (!sure || !context.mounted) return;
    final error = await controller.withdraw(person.id);
    if (!context.mounted) return;
    if (error != null) {
      showMessage(context, error);
      return;
    }
    _changed(context, ConnectState.none);
  }

  void _changed(BuildContext context, ConnectState next) => onChanged?.call(next);

  @override
  Widget build(BuildContext context) {
    final key = ValueKey('module-action:$kind:${person.id}');
    final name = person.person.name;
    return switch (state) {
      ConnectState.none => LiPill(
        key: key,
        label: 'Connect',
        semanticLabel: 'Invite $name to connect',
        onTap: () => _connect(context),
      ),
      ConnectState.pending => LiPill(
        key: key,
        label: 'Pending',
        glyph: LiGlyph.clock,
        grey: true,
        semanticLabel: 'Invitation to $name pending. Withdraw it',
        onTap: () => _withdraw(context),
      ),
      ConnectState.connected => LiPill(
        key: key,
        label: 'Connected',
        glyph: LiGlyph.check,
        grey: true,
        semanticLabel: 'Connected with $name',
      ),
    };
  }
}
