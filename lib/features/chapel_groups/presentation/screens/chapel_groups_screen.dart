import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/chapel_groups_repository.dart';
import '../../domain/chapel_group.dart';

const kChapelGroupsRoute = '/herramientas/grupos';

/// «Mis grupos»: los grupos que pertenecen a la capilla, reutilizables en
/// toda la app (sorteos, comisiones, turnos, sobres, aportes).
class ChapelGroupsScreen extends ConsumerWidget {
  const ChapelGroupsScreen({super.key});

  Future<void> _refresh(WidgetRef ref) async =>
      ref.invalidate(chapelGroupsProvider);

  Future<void> _edit(
    BuildContext context,
    WidgetRef ref,
    List<ChapelGroup> groups, {
    ChapelGroup? group,
  }) async {
    final result = await showDialog<(String, String)>(
      context: context,
      builder: (_) => _GroupDialog(groups: groups, group: group),
    );
    if (result == null) return;
    final repo = await ref.read(chapelGroupsRepositoryProvider.future);
    try {
      if (group == null) {
        await repo.create(result.$1, description: result.$2);
      } else {
        await repo.update(group.id, result.$1, description: result.$2);
      }
      await _refresh(ref);
    } on ArgumentError catch (e) {
      if (context.mounted) showMessage(context, '${e.message}');
    }
  }

  Future<void> _paste(BuildContext context, WidgetRef ref) async {
    final controller = TextEditingController();
    final text = await showDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Pegar grupos'),
        content: TextField(
          controller: controller,
          autofocus: true,
          minLines: 4,
          maxLines: 10,
          decoration: const InputDecoration(hintText: 'Un grupo por línea'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: const Text('Agregar'),
          ),
        ],
      ),
    );
    if (text == null) return;
    final repo = await ref.read(chapelGroupsRepositoryProvider.future);
    var added = 0;
    final skipped = <String>[];
    for (final name in parseNameLines(text)) {
      try {
        await repo.create(name);
        added++;
      } on ArgumentError {
        skipped.add(name);
      }
    }
    await _refresh(ref);
    if (context.mounted) {
      showMessage(
        context,
        'Se agregaron $added grupos'
        '${skipped.isEmpty ? '' : ' · omitidos (repetidos): ${skipped.join(', ')}'}',
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(chapelGroupsProvider);
    final groups = async.value ?? const <ChapelGroup>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Mis grupos'),
        actions: [
          IconButton(
            tooltip: 'Pegar lista de grupos',
            icon: const Icon(Icons.content_paste_rounded),
            onPressed: () => _paste(context, ref),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(context, ref, groups),
        icon: const Icon(Icons.group_add_outlined),
        label: const Text('Nuevo grupo'),
      ),
      body: async.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar los grupos',
        ),
        data: (groups) => groups.isEmpty
            ? const EmptyState(
                icon: Icons.diversity_3_outlined,
                title: 'Aún no tienes grupos',
                message:
                    'Crea los grupos de tu capilla (ej. Grupo 1, Legión de '
                    'María, Catequistas). Los usarás en sorteos, comisiones, '
                    'turnos, sobres y aportes.',
              )
            : ReorderableListView(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
                header: const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Mantén presionado un grupo para cambiar el orden. El '
                    'orden se usa al asignar áreas automáticamente.',
                  ),
                ),
                onReorderItem: (oldIndex, newIndex) async {
                  final list = [...groups];
                  final moved = list.removeAt(oldIndex);
                  list.insert(newIndex, moved);
                  await (await ref.read(chapelGroupsRepositoryProvider.future))
                      .reorder(list.map((g) => g.id).toList());
                  await _refresh(ref);
                },
                children: [
                  for (final (i, g) in groups.indexed)
                    Card(
                      key: ValueKey(g.id),
                      margin: const EdgeInsets.only(bottom: 8),
                      child: ListTile(
                        leading: CircleAvatar(child: Text('${i + 1}')),
                        title: Text(g.name),
                        subtitle: g.description == null
                            ? null
                            : Text(g.description!),
                        onTap: () => _edit(context, ref, groups, group: g),
                        trailing: IconButton(
                          tooltip: 'Borrar ${g.name}',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            final ok = await confirmDestructive(
                              context,
                              title: '¿Borrar «${g.name}»?',
                              message:
                                  'Las áreas de comisiones asignadas a este '
                                  'grupo quedarán «sin asignar».',
                              confirmLabel: 'Borrar',
                            );
                            if (!ok) return;
                            await (await ref.read(
                              chapelGroupsRepositoryProvider.future,
                            )).delete(g.id);
                            await _refresh(ref);
                          },
                        ),
                      ),
                    ),
                ],
              ),
      ),
    );
  }
}

class _GroupDialog extends StatefulWidget {
  const _GroupDialog({required this.groups, this.group});
  final List<ChapelGroup> groups;
  final ChapelGroup? group;

  @override
  State<_GroupDialog> createState() => _GroupDialogState();
}

class _GroupDialogState extends State<_GroupDialog> {
  late final _name = TextEditingController(text: widget.group?.name ?? '');
  late final _description = TextEditingController(
    text: widget.group?.description ?? '',
  );
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _submit() {
    final error = validateGroupName(
      _name.text,
      widget.groups,
      editingId: widget.group?.id,
    );
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, (_name.text.trim(), _description.text));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.group == null ? 'Nuevo grupo' : 'Editar grupo'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _name,
            autofocus: true,
            maxLength: kMaxGroupNameLength,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: 'Nombre del grupo',
              hintText: 'Ej. Grupo 1, Legión de María',
              errorText: _error,
            ),
            onSubmitted: (_) => _submit(),
          ),
          TextField(
            controller: _description,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Descripción (opcional)',
              hintText: 'Ej. Se reúne los sábados',
            ),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Guardar')),
      ],
    );
  }
}
