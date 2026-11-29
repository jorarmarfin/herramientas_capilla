import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/text_prompt.dart';
import '../../data/checklist_repository.dart';
import '../../domain/checklist.dart';
import '../providers/checklist_providers.dart';
import 'checklist_list_screen.dart';

class ChecklistScreen extends ConsumerStatefulWidget {
  const ChecklistScreen({super.key, required this.listId});
  final String listId;

  @override
  ConsumerState<ChecklistScreen> createState() => _ChecklistScreenState();
}

class _ChecklistScreenState extends ConsumerState<ChecklistScreen> {
  final _newItem = TextEditingController();
  final _newItemFocus = FocusNode();
  ChecklistFilter _filter = ChecklistFilter.all;

  ChecklistController get _controller =>
      ref.read(checklistProvider(widget.listId).notifier);

  @override
  void dispose() {
    _newItem.dispose();
    _newItemFocus.dispose();
    super.dispose();
  }

  Future<void> _run(Future<void> Function() op) async {
    try {
      await op();
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo guardar');
    }
  }

  Future<void> _add() async {
    final text = _newItem.text.trim();
    if (text.isEmpty) return;
    _newItem.clear();
    await _run(() => _controller.addItem(text));
    _newItemFocus.requestFocus();
  }

  Future<void> _edit(ChecklistItem item) async {
    final text = TextEditingController(text: item.text);
    final notes = TextEditingController(text: item.notes ?? '');
    final result = await showDialog<ChecklistItem>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Editar tarea'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: text,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Tarea'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: notes,
              minLines: 2,
              maxLines: 5,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Notas (opcional)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () {
              if (text.text.trim().isEmpty) return;
              Navigator.pop(
                context,
                item.copyWith(text: text.text, notes: () => notes.text),
              );
            },
            child: const Text('Guardar'),
          ),
        ],
      ),
    );
    if (result != null) await _run(() => _controller.updateItem(result));
  }

  Future<void> _delete(ChecklistItem item) async {
    await _run(() => _controller.deleteItem(item.id));
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('Tarea «${item.text}» eliminada'),
          action: SnackBarAction(
            label: 'Deshacer',
            onPressed: () => _run(() => _controller.restoreItem(item)),
          ),
        ),
      );
  }

  Future<void> _onMenu(String value, Checklist list) async {
    switch (value) {
      case 'rename':
        final t = await askText(
          context,
          title: 'Título de la lista',
          label: 'Título',
          initial: list.title,
        );
        if (t != null) await _run(() => _controller.updateInfo(title: t));
      case 'duplicate':
        final repo = await ref.read(checklistRepositoryProvider.future);
        final id = await repo.duplicate(list.id);
        ref.invalidate(checklistListProvider);
        if (mounted) context.pushReplacement('$kChecklistRoute/$id');
      case 'archive':
        await _run(() => _controller.updateInfo(archived: !list.archived));
      case 'delete':
        if (await confirmDestructive(
          context,
          title: '¿Eliminar la lista?',
          message: '«${list.title}» y sus tareas se eliminarán.',
        )) {
          await _run(_controller.delete);
          if (mounted) context.pop();
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(checklistProvider(widget.listId));
    final list = async.value;
    return Scaffold(
      appBar: AppBar(
        title: Text(list?.title ?? 'Checklist'),
        actions: [
          if (list != null) ...[
            IconButton(
              tooltip: 'Copiar resumen',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () =>
                  copyToClipboard(context, checklistSummaryText(list)),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => _onMenu(v, list),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'rename',
                  child: Text('Cambiar título'),
                ),
                const PopupMenuItem(
                  value: 'duplicate',
                  child: Text('Duplicar como plantilla'),
                ),
                PopupMenuItem(
                  value: 'archive',
                  child: Text(list.archived ? 'Desarchivar' : 'Archivar'),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Eliminar lista'),
                ),
              ],
            ),
          ],
        ],
      ),
      body: switch (async) {
        AsyncData(value: null) => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'La lista ya no existe',
        ),
        AsyncData(value: final l?) => _body(context, l),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar la lista',
        ),
        _ => const Center(child: AppLoader()),
      },
    );
  }

  Widget _body(BuildContext context, Checklist list) {
    final theme = Theme.of(context);
    final p = list.progress;
    final items = filterItems(list.items, _filter);
    final canReorder = _filter == ChecklistFilter.all;

    final header = Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (list.date != null) Text(formatLongDate(list.date!)),
          if (list.archived)
            const Text(
              'Lista archivada',
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
          const SizedBox(height: 4),
          Row(
            children: [
              Expanded(
                child: Text(
                  '$p completadas',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              Text('${p.percent} %', style: theme.textTheme.titleLarge),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(
            value: p.fraction,
            minHeight: 8,
            borderRadius: BorderRadius.circular(4),
            semanticsLabel: 'Progreso',
            semanticsValue: '${p.percent} %',
          ),
          const SizedBox(height: 12),
          SegmentedButton<ChecklistFilter>(
            segments: const [
              ButtonSegment(value: ChecklistFilter.all, label: Text('Todas')),
              ButtonSegment(
                value: ChecklistFilter.pending,
                label: Text('Pendientes'),
              ),
              ButtonSegment(value: ChecklistFilter.done, label: Text('Hechas')),
            ],
            selected: {_filter},
            onSelectionChanged: (s) => setState(() => _filter = s.first),
          ),
        ],
      ),
    );

    Widget tile(ChecklistItem item) => Dismissible(
      key: ValueKey(item.id),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 24),
        color: theme.colorScheme.errorContainer,
        child: const Icon(Icons.delete_outline_rounded),
      ),
      onDismissed: (_) => _delete(item),
      child: CheckboxListTile(
        value: item.done,
        controlAffinity: ListTileControlAffinity.leading,
        onChanged: (_) => _run(() => _controller.toggle(item)),
        title: Text(
          item.text,
          style: item.done
              ? const TextStyle(decoration: TextDecoration.lineThrough)
              : null,
        ),
        subtitle: item.notes == null ? null : Text(item.notes!),
        secondary: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconButton(
              tooltip: 'Editar ${item.text}',
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _edit(item),
            ),
            IconButton(
              tooltip: 'Eliminar ${item.text}',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: () => _delete(item),
            ),
          ],
        ),
      ),
    );

    return Column(
      children: [
        Expanded(
          child: items.isEmpty
              ? ListView(
                  children: [
                    header,
                    EmptyState(
                      icon: Icons.checklist_rounded,
                      title: list.items.isEmpty
                          ? 'La lista está vacía'
                          : 'No hay tareas en este filtro',
                      message: list.items.isEmpty
                          ? 'Agrega la primera tarea abajo.'
                          : null,
                    ),
                  ],
                )
              : canReorder
              ? ReorderableListView(
                  header: header,
                  buildDefaultDragHandles: true,
                  padding: const EdgeInsets.only(bottom: 16),
                  onReorderItem: (o, n) =>
                      _run(() => _controller.reorder(o, n)),
                  children: [for (final i in items) tile(i)],
                )
              : ListView(
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [header, for (final i in items) tile(i)],
                ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 8, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newItem,
                    focusNode: _newItemFocus,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      hintText: 'Nueva tarea',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _add(),
                  ),
                ),
                IconButton.filled(
                  tooltip: 'Agregar tarea',
                  onPressed: _add,
                  icon: const Icon(Icons.add_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
