import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/ids.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/text_prompt.dart';
import '../../data/shift_plan_repository.dart';
import '../../domain/service_shifts.dart';
import '../providers/shift_providers.dart';

const kShiftsRoute = '/herramientas/turnos';

class ShiftPlansScreen extends ConsumerWidget {
  const ShiftPlansScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(shiftPlanListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Turnos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo plan'),
      ),
      body: list.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar los planes',
        ),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.event_note_outlined,
                title: 'Sin planes de turnos',
                message:
                    'Crea un plan para repartir limpieza, acogida, colecta u '
                    'otras responsabilidades.',
              )
            : ShiftPlanList(items: items),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final title = await askText(
      context,
      title: 'Nuevo plan',
      label: 'Nombre del plan',
      hint: 'Ej. Limpieza de diciembre',
    );
    if (title == null) return;
    final plan = ShiftPlan(
      id: newId(),
      title: title,
      participants: const [],
      shifts: const [],
    );
    await (await ref.read(shiftPlanRepositoryProvider.future)).save(plan);
    ref.invalidate(shiftPlanListProvider);
    if (context.mounted) context.push('$kShiftsRoute/${plan.id}');
  }
}

class ShiftPlanList extends ConsumerWidget {
  const ShiftPlanList({
    super.key,
    required this.items,
    this.shrinkWrap = false,
  });

  final List<DocumentLoad<ShiftPlan>> items;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: shrinkWrap
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        for (final item in items)
          switch (item) {
            DocumentLoaded(:final value) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(value.title),
                subtitle: Text(
                  '${value.participants.length} participantes · '
                  '${value.shifts.length} turnos · '
                  '${value.shifts.where((s) => s.completed).length} cumplidos',
                ),
                trailing: const Icon(Icons.chevron_right_rounded),
                onTap: () => context.push('$kShiftsRoute/${value.id}'),
              ),
            ),
            DocumentCorrupt(:final id) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.report_problem_outlined),
                title: const Text('Plan dañado'),
                subtitle: const Text('No se puede leer. Puedes eliminarlo.'),
                trailing: IconButton(
                  tooltip: 'Eliminar plan dañado',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () async {
                    if (await confirmDestructive(
                      context,
                      title: '¿Eliminar plan dañado?',
                      message: 'Sus datos no se pueden recuperar.',
                    )) {
                      await (await ref.read(shiftPlanRepositoryProvider.future))
                          .delete(id);
                      ref.invalidate(shiftPlanListProvider);
                    }
                  },
                ),
              ),
            ),
            DocumentMissing() => const SizedBox.shrink(),
          },
      ],
    );
  }
}
