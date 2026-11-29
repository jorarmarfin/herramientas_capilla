import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/corrupt_data_view.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/text_prompt.dart';
import '../../../chapel_groups/presentation/widgets/group_picker.dart';
import '../../data/shift_plan_repository.dart';
import '../../domain/service_shifts.dart';
import '../providers/shift_providers.dart';
import '../widgets/shift_dialogs.dart';
import 'shift_plans_screen.dart';

class ShiftPlanScreen extends ConsumerWidget {
  const ShiftPlanScreen({super.key, required this.planId});
  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(shiftPlanProvider(planId));
    final controller = ref.read(shiftPlanProvider(planId).notifier);
    final plan = switch (async.value) {
      DocumentLoaded(:final value) => value,
      _ => null,
    };

    Future<void> run(Future<void> Function() op) async {
      try {
        await op();
      } on AssignmentError catch (e) {
        if (context.mounted) showMessage(context, e.message);
      } catch (_) {
        if (context.mounted) showMessage(context, 'No se pudo guardar');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(plan?.title ?? 'Plan de turnos'),
        actions: [
          if (plan != null) ...[
            IconButton(
              tooltip: 'Copiar cronograma',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () => copyToClipboard(context, scheduleText(plan)),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => _onMenu(context, ref, v, plan, run),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'recurring',
                  child: Text('Generar turnos recurrentes'),
                ),
                PopupMenuItem(value: 'rename', child: Text('Cambiar nombre')),
                PopupMenuItem(value: 'duplicate', child: Text('Duplicar plan')),
                PopupMenuItem(value: 'delete', child: Text('Eliminar plan')),
              ],
            ),
          ],
        ],
      ),
      floatingActionButton: plan == null
          ? null
          : FloatingActionButton.extended(
              onPressed: () async {
                final s = await showShiftDialog(context, plan: plan);
                if (s != null) await run(() => controller.upsertShift(s));
              },
              icon: const Icon(Icons.add_rounded),
              label: const Text('Turno'),
            ),
      body: switch (async) {
        AsyncData(value: DocumentLoaded(:final value)) => _PlanBody(
          plan: value,
          run: run,
          controller: controller,
        ),
        AsyncData(value: DocumentCorrupt()) => CorruptDataView(
          what: 'este plan',
          onReset: () async {
            await (await ref.read(shiftPlanRepositoryProvider.future))
                .delete(planId);
            ref.invalidate(shiftPlanListProvider);
            if (context.mounted) context.pop();
          },
        ),
        AsyncData(value: DocumentMissing()) => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'El plan ya no existe',
        ),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar el plan',
        ),
        _ => const Center(child: AppLoader()),
      },
    );
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
    ShiftPlan plan,
    Future<void> Function(Future<void> Function()) run,
  ) async {
    final controller = ref.read(shiftPlanProvider(planId).notifier);
    switch (value) {
      case 'recurring':
        final shifts = await showRecurringDialog(context);
        if (shifts != null) await run(() => controller.addShifts(shifts));
      case 'rename':
        final t = await askText(
          context,
          title: 'Nombre del plan',
          label: 'Nombre',
          initial: plan.title,
        );
        if (t != null) await run(() => controller.rename(t));
      case 'duplicate':
        final copy = duplicatePlan(plan);
        await run(() async {
          await (await ref.read(shiftPlanRepositoryProvider.future)).save(copy);
          ref.invalidate(shiftPlanListProvider);
        });
        if (context.mounted) {
          context.pushReplacement('$kShiftsRoute/${copy.id}');
        }
      case 'delete':
        if (await confirmDestructive(
          context,
          title: '¿Eliminar el plan?',
          message: '«${plan.title}» y todos sus turnos se eliminarán.',
        )) {
          await run(() async {
            await (await ref.read(shiftPlanRepositoryProvider.future))
                .delete(plan.id);
            ref.invalidate(shiftPlanListProvider);
          });
          if (context.mounted) context.pop();
        }
    }
  }
}

class _PlanBody extends StatelessWidget {
  const _PlanBody({
    required this.plan,
    required this.run,
    required this.controller,
  });

  final ShiftPlan plan;
  final Future<void> Function(Future<void> Function()) run;
  final ShiftPlanController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final conflicts = findConflicts(plan);
    final loads = plan.loads;
    final hasAssignments = plan.shifts.any(
      (s) => !s.isFixed && s.assignments.isNotEmpty,
    );

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        SectionHeader(
          'Participantes (${plan.participants.length})',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Agregar de mis grupos',
                icon: const Icon(Icons.diversity_3_outlined),
                onPressed: () async {
                  final groups = await pickChapelGroups(
                    context,
                    title: 'Agregar de mis grupos',
                    alreadyUsed: plan.participants.map((p) => p.name),
                  );
                  if (groups == null || groups.isEmpty) return;
                  await run(
                    () => controller.addParticipants(
                      groups.map((g) => g.name).toList(),
                    ),
                  );
                },
              ),
              IconButton(
                tooltip: 'Agregar participante',
                icon: const Icon(Icons.person_add_alt_1_outlined),
                onPressed: () => _addParticipant(context),
              ),
            ],
          ),
        ),
        if (plan.participants.isEmpty)
          const Text('Agrega personas o grupos en el orden de rotación.')
        else
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (i, p) in plan.participants.indexed)
                InputChip(
                  avatar: CircleAvatar(child: Text('${i + 1}')),
                  label: Text('${p.name} · ${loads[p.id]}'),
                  tooltip: '${p.name}: ${loads[p.id]} turnos',
                  onDeleted: () =>
                      run(() => controller.removeParticipant(p.id)),
                  deleteButtonTooltipMessage: 'Quitar ${p.name}',
                ),
            ],
          ),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: plan.shifts.isEmpty || plan.participants.isEmpty
              ? null
              : () async {
                  final ok =
                      !hasAssignments ||
                      await confirmDestructive(
                        context,
                        title: '¿Regenerar asignaciones?',
                        message:
                            'Se reasignarán los turnos pendientes no '
                            'bloqueados. Los cumplidos y bloqueados se '
                            'conservan.',
                        confirmLabel: 'Regenerar',
                      );
                  if (ok) await run(controller.regenerate);
                },
          icon: const Icon(Icons.autorenew_rounded),
          label: Text(
            hasAssignments
                ? 'Regenerar asignaciones'
                : 'Asignar automáticamente',
          ),
        ),
        SectionHeader('Turnos (${plan.shifts.length})'),
        if (plan.shifts.isEmpty)
          const EmptyState(
            icon: Icons.event_note_outlined,
            title: 'Sin turnos',
            message:
                'Agrega turnos con el botón «Turno» o genera fechas '
                'recurrentes desde el menú.',
          ),
        for (final s in plan.sortedShifts)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Column(
                children: [
                  ListTile(
                    title: Text(
                      s.task,
                      style: s.completed
                          ? const TextStyle(
                              decoration: TextDecoration.lineThrough,
                            )
                          : null,
                    ),
                    subtitle: Text(
                      '${formatShortDate(s.date)}${s.time == null ? '' : ' · ${s.time}'}\n'
                      '${s.assignments.isEmpty ? 'Sin asignar' : s.assignments.map(plan.nameOf).join(', ')}'
                      '${s.freeSlots > 0 ? ' · ${s.freeSlots} plaza(s) libre(s)' : ''}',
                    ),
                    isThreeLine: true,
                    onTap: () async {
                      final edited = await showShiftDialog(
                        context,
                        plan: plan,
                        shift: s,
                      );
                      if (edited != null) {
                        await run(() => controller.upsertShift(edited));
                      }
                    },
                  ),
                  if (conflicts[s.id] != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            size: 18,
                            color: theme.colorScheme.error,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'Coincidencia de horario: ${conflicts[s.id]!.join(', ')}',
                              style: TextStyle(color: theme.colorScheme.error),
                            ),
                          ),
                        ],
                      ),
                    ),
                  Row(
                    children: [
                      const SizedBox(width: 4),
                      Checkbox(
                        value: s.completed,
                        onChanged: (v) => run(
                          () =>
                              controller.upsertShift(s.copyWith(completed: v)),
                        ),
                      ),
                      const Text('Cumplido'),
                      const Spacer(),
                      IconButton(
                        tooltip: s.locked
                            ? 'Desbloquear asignación'
                            : 'Bloquear asignación',
                        icon: Icon(
                          s.locked
                              ? Icons.lock_rounded
                              : Icons.lock_open_rounded,
                        ),
                        onPressed: () => run(
                          () => controller.upsertShift(
                            s.copyWith(locked: !s.locked),
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Eliminar turno',
                        icon: const Icon(Icons.delete_outline_rounded),
                        onPressed: () async {
                          if (await confirmDestructive(
                            context,
                            title: '¿Eliminar turno?',
                            message: '${s.task} · ${formatDate(s.date)}',
                          )) {
                            await run(() => controller.removeShift(s.id));
                          }
                        },
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _addParticipant(BuildContext context) async {
    final name = await askText(
      context,
      title: 'Agregar participante',
      label: 'Persona o grupo',
      confirm: 'Agregar',
    );
    if (name == null) return;
    final error = validateShiftParticipantName(name, plan.participants);
    if (error != null) {
      if (context.mounted) showMessage(context, error);
      return;
    }
    await run(() => controller.addParticipant(name));
  }
}
