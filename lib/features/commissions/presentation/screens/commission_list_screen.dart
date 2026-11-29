import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/ids.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/title_date_dialog.dart';
import '../../../chapel_groups/presentation/screens/chapel_groups_screen.dart';
import '../../data/commission_repository.dart';
import '../../domain/commissions.dart';
import '../providers/commission_providers.dart';

const kCommissionsRoute = '/herramientas/comisiones';

class CommissionListScreen extends ConsumerWidget {
  const CommissionListScreen({super.key});

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final r = await showTitleDateDialog(
      context,
      title: 'Nueva comisión',
      label: 'Tarea principal',
      hint: 'Ej. Limpieza de la capilla',
      confirm: 'Crear',
    );
    if (r == null) return;
    final c = Commission(id: newId(), title: r.$1, date: r.$2);
    try {
      await (await ref.read(commissionRepositoryProvider.future)).save(c);
      ref.invalidate(commissionListProvider);
      if (context.mounted) context.push('$kCommissionsRoute/${c.id}');
    } catch (_) {
      if (context.mounted) showMessage(context, 'No se pudo crear');
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(commissionListProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Comisiones'),
        actions: [
          IconButton(
            tooltip: 'Mis grupos',
            icon: const Icon(Icons.diversity_3_outlined),
            onPressed: () => context.push(kChapelGroupsRoute),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva comisión'),
      ),
      body: list.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar las comisiones',
        ),
        data: (items) => items.isEmpty
            ? EmptyState(
                icon: Icons.cleaning_services_outlined,
                title: 'Sin comisiones',
                message:
                    'Crea una tarea principal (ej. «Limpieza de la capilla»), '
                    'divídela en áreas (Capilla, Cocina, Patio…) y asigna '
                    'cada área a uno de tus grupos.',
                action: OutlinedButton.icon(
                  onPressed: () => context.push(kChapelGroupsRoute),
                  icon: const Icon(Icons.diversity_3_outlined),
                  label: const Text('Crear mis grupos'),
                ),
              )
            : ListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                children: [
                  for (final (i, item) in items.indexed)
                    Entrance(index: i, child: _tile(context, ref, item)),
                ],
              ),
      ),
    );
  }

  Widget _tile(
    BuildContext context,
    WidgetRef ref,
    DocumentLoad<Commission> item,
  ) => switch (item) {
    DocumentLoaded(value: final c) => Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: Icon(
          c.areas.isNotEmpty && c.doneCount == c.areas.length
              ? Icons.task_alt_rounded
              : Icons.cleaning_services_outlined,
          color: Theme.of(context).colorScheme.secondary,
        ),
        title: Text(c.title),
        subtitle: Text(
          '${c.date == null ? '' : '${formatDate(c.date!)} · '}'
          '${c.areas.length} áreas · ${c.doneCount} hechas',
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.push('$kCommissionsRoute/${c.id}'),
      ),
    ),
    DocumentCorrupt(:final id) => Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: ListTile(
        leading: const Icon(Icons.report_problem_outlined),
        title: const Text('Comisión dañada'),
        subtitle: const Text('No se puede leer. Puedes borrarla.'),
        trailing: IconButton(
          tooltip: 'Borrar comisión dañada',
          icon: const Icon(Icons.delete_outline_rounded),
          onPressed: () async {
            if (await confirmDestructive(
              context,
              title: '¿Borrar comisión dañada?',
              message: 'Sus datos no se pueden recuperar.',
              confirmLabel: 'Borrar',
            )) {
              await (await ref.read(commissionRepositoryProvider.future))
                  .delete(id);
              ref.invalidate(commissionListProvider);
            }
          },
        ),
      ),
    ),
    DocumentMissing() => const SizedBox.shrink(),
  };
}
