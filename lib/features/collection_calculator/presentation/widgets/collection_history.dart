import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/history_section.dart';
import '../providers/collection_providers.dart';
import '../screens/collection_list_screen.dart';

class CollectionHistory extends ConsumerWidget {
  const CollectionHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(collectionListProvider).value ?? const [];
    return HistorySection(
      title: 'Colectas',
      icon: Icons.savings_outlined,
      route: kCollectionsRoute,
      children: [
        for (final s in items.take(5))
          HistoryTile(
            title: s.title,
            subtitle: formatDate(s.date),
            trailing: formatCents(s.grandTotalCents),
            route: '$kCollectionsRoute/${s.id}',
          ),
      ],
    );
  }
}
