import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/history_section.dart';
import '../providers/commission_providers.dart';
import '../screens/commission_list_screen.dart';

class CommissionHistory extends ConsumerWidget {
  const CommissionHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(commissionListProvider).value ?? const [];
    return HistorySection(
      title: 'Comisiones',
      icon: Icons.cleaning_services_outlined,
      route: kCommissionsRoute,
      children: [
        for (final item in items.take(5))
          if (item case DocumentLoaded(value: final c))
            HistoryTile(
              title: c.title,
              subtitle:
                  '${c.date == null ? '' : '${formatDate(c.date!)} · '}'
                  '${c.doneCount}/${c.areas.length} áreas hechas',
              route: '$kCommissionsRoute/${c.id}',
            ),
      ],
    );
  }
}
