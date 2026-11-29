import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/title_date_dialog.dart';
import '../../data/collection_repository.dart';
import '../../domain/collection.dart';
import '../providers/collection_providers.dart';

const kCollectionsRoute = '/herramientas/colectas';

class CollectionListScreen extends ConsumerWidget {
  const CollectionListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(collectionListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Colectas')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final r = await showTitleDateDialog(
            context,
            title: 'Nueva colecta',
            label: 'Nombre',
            hint: 'Ej. Misa de 10 a. m.',
            confirm: 'Crear',
          );
          if (r == null) return;
          final repo = await ref.read(collectionRepositoryProvider.future);
          final id = await repo.create(r.$1, r.$2);
          ref.invalidate(collectionListProvider);
          if (context.mounted) context.push('$kCollectionsRoute/$id');
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva colecta'),
      ),
      body: list.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar el historial',
        ),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.savings_outlined,
                title: 'Sin colectas registradas',
                message:
                    'Cuenta el efectivo por denominación. No se guardan '
                    'nombres de donantes ni datos bancarios.',
              )
            : CollectionHistoryList(items: items),
      ),
    );
  }
}

class CollectionHistoryList extends StatelessWidget {
  const CollectionHistoryList({
    super.key,
    required this.items,
    this.shrinkWrap = false,
  });

  final List<CollectionSummary> items;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: shrinkWrap
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        for (final s in items)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(s.title),
              subtitle: Text(
                '${formatDate(s.date)} · '
                '${s.status == CollectionStatus.finished ? 'Finalizada' : 'Borrador'}',
              ),
              trailing: Text(
                formatCents(s.grandTotalCents),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              onTap: () => context.push('$kCollectionsRoute/${s.id}'),
            ),
          ),
      ],
    );
  }
}
