import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/ids.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/corrupt_data_view.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/title_date_dialog.dart';
import '../../../chapel_groups/data/chapel_groups_repository.dart';
import '../../../chapel_groups/domain/chapel_group.dart';
import '../../../chapel_groups/presentation/screens/chapel_groups_screen.dart';
import '../../data/commission_repository.dart';
import '../../domain/commissions.dart';
import '../providers/commission_providers.dart';
import 'commission_list_screen.dart';

class CommissionScreen extends ConsumerWidget {
  const CommissionScreen({super.key, required this.commissionId});
  final String commissionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = commissionProvider(commissionId);
    final async = ref.watch(provider);
    final groups = ref.watch(chapelGroupsProvider).value ?? const [];
    final controller = ref.read(provider.notifier);
    final c = switch (async.value) {
      DocumentLoaded(:final value) => value,
      _ => null,
    };
    String? groupName(String id) {
      for (final g in groups) {
        if (g.id == id) return g.name;
      }
      return null;
    }

    Future<void> run(Future<void> Function() op) async {
      try {
        await op();
      } catch (_) {
        if (context.mounted) showMessage(context, 'No se pudo guardar');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(c?.title ?? 'Comisión'),
        actions: [
          if (c != null) ...[
            IconButton(
              tooltip: 'Compartir por WhatsApp',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => shareViaWhatsApp(
                commissionShareText(c, groupName),
                subject: c.title,
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => _onMenu(context, ref, v, c, groupName, run),
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Text('Editar tarea y fecha'),
                ),
                PopupMenuItem(value: 'groups', child: Text('Mis grupos')),
                PopupMenuItem(value: 'copy', child: Text('Copiar')),
                PopupMenuItem(
                  value: 'duplicate',
                  child: Text('Duplicar para otra fecha'),
                ),
                PopupMenuItem(value: 'reset', child: Text('Reiniciar avance')),
                PopupMenuItem(value: 'delete', child: Text('Borrar comisión')),
              ],
            ),
          ],
        ],
      ),
      body: switch (async) {
        AsyncData(value: DocumentLoaded(:final value)) => _Body(
          commission: value,
          groups: groups,
          controller: controller,
          run: run,
        ),
        AsyncData(value: DocumentCorrupt()) => CorruptDataView(
          what: 'esta comisión',
          onReset: () async {
            await controller.delete();
            if (context.mounted) context.pop();
          },
        ),
        AsyncData(value: DocumentMissing()) => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Esta comisión ya no existe',
        ),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar la comisión',
        ),
        _ => const Center(child: AppLoader()),
      },
    );
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
    Commission c,
    String? Function(String) groupName,
    Future<void> Function(Future<void> Function()) run,
  ) async {
    final controller = ref.read(commissionProvider(commissionId).notifier);
    switch (value) {
      case 'edit':
        final r = await showTitleDateDialog(
          context,
          title: 'Editar comisión',
          label: 'Tarea principal',
          initialTitle: c.title,
          initialDate: c.date,
        );
        if (r != null) {
          await run(
            () => controller.change(
              (x) => x.copyWith(title: r.$1, date: () => r.$2),
            ),
          );
        }
      case 'groups':
        await context.push(kChapelGroupsRoute);
      case 'copy':
        await copyToClipboard(context, commissionShareText(c, groupName));
      case 'duplicate':
        final r = await showTitleDateDialog(
          context,
          title: 'Duplicar comisión',
          label: 'Tarea principal',
          initialTitle: c.title,
          initialDate: (c.date ?? DateTime.now()).add(const Duration(days: 7)),
          confirm: 'Duplicar',
        );
        if (r == null || !context.mounted) return;
        final rotate = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('¿Rotar los grupos?'),
            content: const Text(
              'Puedes mantener las mismas asignaciones o rotarlas: cada área '
              'pasa al grupo del área anterior.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Mantener'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Rotar'),
              ),
            ],
          ),
        );
        if (rotate == null) return;
        final fresh = [
          for (final a in c.areas)
            CommissionArea(id: newId(), name: a.name, groupId: a.groupId),
        ];
        final copy = Commission(
          id: newId(),
          title: r.$1,
          date: r.$2,
          areas: rotate ? rotateGroups(fresh) : fresh,
        );
        await run(() async {
          await (await ref.read(commissionRepositoryProvider.future))
              .save(copy);
          ref.invalidate(commissionListProvider);
        });
        if (context.mounted) {
          context.pushReplacement('$kCommissionsRoute/${copy.id}');
        }
      case 'reset':
        if (await confirmDestructive(
          context,
          title: '¿Reiniciar avance?',
          message: 'Todas las áreas quedarán pendientes.',
          confirmLabel: 'Reiniciar',
        )) {
          await run(controller.resetProgress);
        }
      case 'delete':
        if (await confirmDestructive(
          context,
          title: '¿Borrar la comisión?',
          message: '«${c.title}» se eliminará de este teléfono.',
          confirmLabel: 'Borrar',
        )) {
          await run(controller.delete);
          if (context.mounted) context.pop();
        }
    }
  }
}

class _Body extends StatefulWidget {
  const _Body({
    required this.commission,
    required this.groups,
    required this.controller,
    required this.run,
  });

  final Commission commission;
  final List<ChapelGroup> groups;
  final CommissionController controller;
  final Future<void> Function(Future<void> Function()) run;

  @override
  State<_Body> createState() => _BodyState();
}

class _BodyState extends State<_Body> {
  final _area = TextEditingController();
  String? _areaError;

  @override
  void dispose() {
    _area.dispose();
    super.dispose();
  }

  Future<void> _addArea(String name) async {
    final error = validateAreaName(name, widget.commission.areas);
    if (error != null) {
      setState(() => _areaError = error);
      return;
    }
    setState(() => _areaError = null);
    _area.clear();
    await widget.run(() => widget.controller.addArea(name));
  }

  Future<void> _removeArea(CommissionArea area) async {
    final index = widget.commission.areas.indexOf(area);
    await widget.run(() => widget.controller.removeArea(area.id));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Área «${area.name}» quitada'),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () =>
                widget.run(() => widget.controller.restoreArea(area, index)),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = widget.commission;
    final groups = widget.groups;
    final groupIds = groups.map((g) => g.id).toSet();
    final existingNames = c.areas.map((a) => a.name.toLowerCase()).toSet();
    final suggestions = kSuggestedAreas
        .where((s) => !existingNames.contains(s.toLowerCase()))
        .toList();

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
      children: [
        if (c.date != null) Text(formatLongDate(c.date!)),
        if (c.areas.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(
            '${c.doneCount} de ${c.areas.length} áreas hechas',
            style: theme.textTheme.titleMedium,
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: c.doneCount / c.areas.length,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            semanticsLabel: 'Avance',
          ),
        ],
        if (groups.isEmpty)
          Card(
            margin: const EdgeInsets.only(top: 12),
            child: ListTile(
              leading: const Icon(Icons.diversity_3_outlined),
              title: const Text('Primero crea tus grupos'),
              subtitle: const Text(
                'Los grupos de tu capilla se crean una sola vez y se usan '
                'en todas las comisiones.',
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => context.push(kChapelGroupsRoute),
            ),
          ),
        SectionHeader('Áreas (${c.areas.length})'),
        if (c.areas.isEmpty)
          const Text(
            'Agrega las áreas en que se divide la tarea, por ejemplo '
            'Capilla, Cocina y Patio.',
          ),
        for (final a in c.areas)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
              child: Column(
                children: [
                  CheckboxListTile(
                    value: a.done,
                    controlAffinity: ListTileControlAffinity.leading,
                    title: Text(
                      a.name,
                      style: theme.textTheme.titleMedium?.copyWith(
                        decoration: a.done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    subtitle: Text(a.done ? 'Hecho' : 'Pendiente'),
                    onChanged: (v) => widget.run(
                      () => widget.controller.updateArea(
                        a.copyWith(done: v ?? false),
                      ),
                    ),
                    secondary: IconButton(
                      tooltip: 'Quitar ${a.name}',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => _removeArea(a),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: DropdownButtonFormField<String?>(
                      key: ValueKey('${a.id}-${a.groupId}-${groups.length}'),
                      initialValue:
                          a.groupId != null && groupIds.contains(a.groupId)
                          ? a.groupId
                          : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Grupo a cargo',
                        helperText:
                            a.groupId != null && !groupIds.contains(a.groupId)
                            ? 'El grupo asignado fue borrado'
                            : null,
                        prefixIcon: const Icon(Icons.groups_2_outlined),
                      ),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('Sin asignar'),
                        ),
                        for (final g in groups)
                          DropdownMenuItem(value: g.id, child: Text(g.name)),
                      ],
                      onChanged: (v) => widget.run(
                        () => widget.controller.updateArea(
                          a.copyWith(groupId: () => v),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 4),
        TextField(
          controller: _area,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Nueva área',
            hintText: 'Ej. Cocina',
            errorText: _areaError,
            suffixIcon: IconButton(
              tooltip: 'Agregar área',
              icon: const Icon(Icons.add_rounded),
              onPressed: () => _addArea(_area.text),
            ),
          ),
          onSubmitted: _addArea,
        ),
        if (suggestions.isNotEmpty) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final s in suggestions)
                ActionChip(
                  avatar: const Icon(Icons.add, size: 16),
                  label: Text(s),
                  onPressed: () => _addArea(s),
                ),
            ],
          ),
        ],
        if (c.areas.isNotEmpty && groups.isNotEmpty) ...[
          const SectionHeader('Asignación'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              FilledButton.icon(
                onPressed: () async {
                  final hasAssignments = c.areas.any(
                    (a) => !a.done && a.groupId != null,
                  );
                  final ok =
                      !hasAssignments ||
                      await confirmDestructive(
                        context,
                        title: '¿Asignar en orden?',
                        message:
                            'Se reemplazarán los grupos de las áreas '
                            'pendientes siguiendo el orden de «Mis grupos».',
                        confirmLabel: 'Asignar',
                      );
                  if (ok) {
                    await widget.run(
                      () => widget.controller.assignInOrderWith(
                        groups.map((g) => g.id).toList(),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.auto_fix_high_rounded),
                label: const Text('Asignar en orden'),
              ),
              OutlinedButton.icon(
                onPressed: c.areas.length < 2
                    ? null
                    : () async {
                        if (await confirmDestructive(
                          context,
                          title: '¿Rotar grupos?',
                          message:
                              'Cada área pasa al grupo del área anterior y el '
                              'avance se reinicia.',
                          confirmLabel: 'Rotar',
                        )) {
                          await widget.run(widget.controller.rotate);
                        }
                      },
                icon: const Icon(Icons.sync_rounded),
                label: const Text('Rotar grupos'),
              ),
            ],
          ),
        ],
      ],
    );
  }
}
