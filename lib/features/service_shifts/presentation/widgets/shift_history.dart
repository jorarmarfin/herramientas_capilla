import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/widgets/history_section.dart';
import '../providers/shift_providers.dart';
import '../screens/shift_plans_screen.dart';

class ShiftHistory extends ConsumerWidget {
  const ShiftHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(shiftPlanListProvider).value ?? const [];
    return HistorySection(
      title: 'Turnos',
      icon: Icons.event_note_outlined,
      route: kShiftsRoute,
      children: [
        for (final item in items.take(5))
          if (item case DocumentLoaded(:final value))
            HistoryTile(
              title: value.title,
              subtitle:
                  '${value.shifts.length} turnos · '
                  '${value.shifts.where((s) => s.completed).length} cumplidos',
              route: '$kShiftsRoute/${value.id}',
            ),
      ],
    );
  }
}
