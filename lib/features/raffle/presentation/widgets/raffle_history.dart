import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/widgets/history_section.dart';
import '../../domain/raffle.dart';
import '../providers/raffle_controller.dart';
import '../screens/raffle_list_screen.dart';

class RaffleHistory extends ConsumerWidget {
  const RaffleHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(raffleListProvider).value ?? const [];
    return HistorySection(
      title: 'Sorteos',
      icon: Icons.shuffle_rounded,
      route: kRaffleRoute,
      children: [
        for (final item in items.take(5))
          if (item case DocumentLoaded(value: final s))
            HistoryTile(
              title: s.displayTitle,
              subtitle:
                  '${raffleStatusLabel(s.status)} · '
                  '${s.draws.length} de ${s.participants.length} sorteados',
              route: '$kRaffleRoute/${s.id}',
            ),
      ],
    );
  }
}
