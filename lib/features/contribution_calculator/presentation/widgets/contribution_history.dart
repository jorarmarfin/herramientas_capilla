import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/history_section.dart';
import '../providers/contribution_providers.dart';
import '../screens/contribution_list_screen.dart';

class ContributionHistory extends ConsumerWidget {
  const ContributionHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(contributionListProvider).value ?? const [];
    return HistorySection(
      title: 'Aportes',
      icon: Icons.calculate_outlined,
      route: kContributionsRoute,
      children: [
        for (final item in items.take(5))
          if (item case DocumentLoaded(:final value))
            HistoryTile(
              title: value.title,
              subtitle:
                  'Recibido ${formatCents(value.receivedCents)} de '
                  '${formatCents(value.targetCents)}',
              trailing: 'Falta ${formatCents(value.pendingCents)}',
              route: '$kContributionsRoute/${value.id}',
            ),
      ],
    );
  }
}
