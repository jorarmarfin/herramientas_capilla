import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/history_section.dart';
import '../../domain/rosary.dart';
import '../providers/rosary_providers.dart';
import '../screens/rosary_list_screen.dart';

class RosaryHistory extends ConsumerWidget {
  const RosaryHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(rosaryListProvider).value ?? const [];
    return HistorySection(
      title: 'Rosarios',
      icon: Icons.volunteer_activism_outlined,
      route: kRosaryRoute,
      children: [
        for (final c in items.take(5))
          HistoryTile(
            title: c.title,
            subtitle:
                'Desde ${formatDate(c.startDate)}'
                '${c.status == CampaignStatus.finished ? ' · finalizada' : ''}',
            trailing: c.progress.toString(),
            route: '$kRosaryRoute/${c.id}',
          ),
      ],
    );
  }
}
