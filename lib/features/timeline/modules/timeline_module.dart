import 'package:flutter/widgets.dart';

import '../timeline_controller.dart';
import 'groups_module.dart';
import 'people_module.dart';
import 'rail_module.dart';

/// The row between posts that [entry] names (HOME_TIMELINE.md §1.7): a rail of records, People you may know or Groups
/// you may like. The controller places one only where it has something in it (`timelineModuleSlots`).
class TimelineModule extends StatelessWidget {
  const TimelineModule({super.key, required this.entry});

  final TimelineModuleEntry entry;

  @override
  Widget build(BuildContext context) {
    final rail = entry.rail;
    return switch (entry.kind) {
      TimelineModuleKind.people => const PeopleModule(),
      TimelineModuleKind.groups => const GroupsModule(),
      _ => rail == null ? const SizedBox.shrink() : RailModule(kind: entry.kind, row: rail),
    };
  }
}
