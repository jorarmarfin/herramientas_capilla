import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/date_picker_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/checklist_repository.dart';
import '../../domain/checklist.dart';
import '../providers/checklist_providers.dart';

const kChecklistRoute = '/herramientas/checklist';

class ChecklistListScreen extends ConsumerStatefulWidget {
  const ChecklistListScreen({super.key});

  @override
  ConsumerState<ChecklistListScreen> createState() =>
      _ChecklistListScreenState();
}

class _ChecklistListScreenState extends ConsumerState<ChecklistListScreen> {
  bool _archived = false;

  @override
  Widget build(BuildContext context) {
    final list = ref.watch(checklistListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Checklist')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _create,
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva lista'),
      ),
      body: list.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar las listas',
        ),
        data: (items) {
          final visible = items.where((c) => c.archived == _archived).toList();
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
            children: [
              SegmentedButton<bool>(
                segments: const [
                  ButtonSegment(value: false, label: Text('Activas')),
                  ButtonSegment(value: true, label: Text('Archivadas')),
                ],
                selected: {_archived},
                onSelectionChanged: (s) => setState(() => _archived = s.first),
              ),
              const SizedBox(height: 8),
              if (visible.isEmpty)
                EmptyState(
                  icon: Icons.checklist_rounded,
                  title: _archived
                      ? 'Sin listas archivadas'
                      : 'Sin listas activas',
                  message: _archived
                      ? null
                      : 'Crea una lista vacía o desde una plantilla para '
                            'preparar celebraciones y actividades.',
                )
              else
                ChecklistSummaryList(items: visible),
            ],
          );
        },
      ),
    );
  }

  Future<void> _create() async {
    final input = await showDialog<(String, DateTime?, ChecklistTemplate?)>(
      context: context,
      builder: (_) => const _NewChecklistDialog(),
    );
    if (input == null) return;
    final repo = await ref.read(checklistRepositoryProvider.future);
    final id = await repo.create(
      input.$1,
      date: input.$2,
      items: input.$3?.items ?? const [],
    );
    ref.invalidate(checklistListProvider);
    if (mounted) context.push('$kChecklistRoute/$id');
  }
}

class ChecklistSummaryList extends StatelessWidget {
  const ChecklistSummaryList({super.key, required this.items});
  final List<ChecklistSummary> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final c in items)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ListTile(
              title: Text(c.title),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${c.date == null ? '' : '${formatDate(c.date!)} · '}'
                    '${c.progress} completadas (${c.progress.percent} %)',
                  ),
                  const SizedBox(height: 6),
                  LinearProgressIndicator(
                    value: c.progress.fraction,
                    semanticsLabel: 'Progreso',
                    semanticsValue: '${c.progress.percent} %',
                  ),
                ],
              ),
              onTap: () => context.push('$kChecklistRoute/${c.id}'),
            ),
          ),
      ],
    );
  }
}

class _NewChecklistDialog extends StatefulWidget {
  const _NewChecklistDialog();

  @override
  State<_NewChecklistDialog> createState() => _NewChecklistDialogState();
}

class _NewChecklistDialogState extends State<_NewChecklistDialog> {
  final _title = TextEditingController();
  DateTime? _date;
  ChecklistTemplate? _template;
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nueva lista'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            DropdownButtonFormField<ChecklistTemplate?>(
              initialValue: _template,
              isExpanded: true,
              decoration: const InputDecoration(labelText: 'Plantilla'),
              items: [
                const DropdownMenuItem(value: null, child: Text('Lista vacía')),
                for (final t in kChecklistTemplates)
                  DropdownMenuItem(value: t, child: Text(t.name)),
              ],
              onChanged: (t) => setState(() {
                _template = t;
                if (t != null && _title.text.trim().isEmpty) {
                  _title.text = t.name;
                }
              }),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _title,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Título',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 12),
            if (_date == null)
              OutlinedButton.icon(
                onPressed: () async {
                  final d = await pickDate(context, DateTime.now());
                  if (d != null) setState(() => _date = d);
                },
                icon: const Icon(Icons.event_outlined),
                label: const Text('Agregar fecha (opcional)'),
              )
            else
              Row(
                children: [
                  Expanded(
                    child: DatePickerField(
                      label: 'Fecha',
                      value: _date!,
                      onChanged: (d) => setState(() => _date = d),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quitar fecha',
                    onPressed: () => setState(() => _date = null),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            if (_title.text.trim().isEmpty) {
              setState(() => _error = 'Escribe un título');
              return;
            }
            Navigator.pop(context, (_title.text.trim(), _date, _template));
          },
          child: const Text('Crear'),
        ),
      ],
    );
  }
}
