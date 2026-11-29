import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/widgets/history_section.dart';
import '../providers/checklist_providers.dart';
import '../screens/checklist_list_screen.dart';

class ChecklistHistory extends ConsumerWidget {
  const ChecklistHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(checklistListProvider).value ?? const [];
    return HistorySection(
      title: 'Checklist',
      icon: Icons.checklist_rounded,
      route: kChecklistRoute,
      children: [
        for (final c in items.take(5))
          HistoryTile(
            title: c.title,
            subtitle:
                '${c.progress} completadas'
                '${c.archived ? ' · archivada' : ''}',
            trailing: '${c.progress.percent} %',
            route: '$kChecklistRoute/${c.id}',
          ),
      ],
    );
  }
}
