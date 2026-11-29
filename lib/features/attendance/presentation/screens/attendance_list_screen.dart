import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/date_picker_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../data/attendance_repository.dart';
import '../../domain/attendance.dart';
import '../providers/attendance_providers.dart';

const kAttendanceRoute = '/herramientas/asistencia';

class AttendanceListScreen extends ConsumerWidget {
  const AttendanceListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(attendanceListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Asistencia')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _create(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva sesión'),
      ),
      body: list.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar el historial',
        ),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.groups_outlined,
                title: 'Sin sesiones de asistencia',
                message:
                    'Crea una sesión para contar asistentes a una misa, '
                    'reunión o actividad. No se registran nombres.',
              )
            : AttendanceHistoryList(items: items),
      ),
    );
  }

  Future<void> _create(BuildContext context, WidgetRef ref) async {
    final input = await showDialog<_NewSession>(
      context: context,
      builder: (_) => const _NewSessionDialog(),
    );
    if (input == null) return;
    final repo = await ref.read(attendanceRepositoryProvider.future);
    final id = await repo.create(
      title: input.title,
      date: input.date,
      categoryNames: input.categories,
    );
    ref.invalidate(attendanceListProvider);
    if (context.mounted) context.push('$kAttendanceRoute/$id');
  }
}

/// Lista por fecha (también usada en la pestaña Historial).
class AttendanceHistoryList extends StatelessWidget {
  const AttendanceHistoryList({
    super.key,
    required this.items,
    this.shrinkWrap = false,
  });

  final List<AttendanceSummary> items;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context) {
    return ListView.builder(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: shrinkWrap
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 8, 16, 96),
      itemCount: items.length,
      itemBuilder: (context, i) {
        final s = items[i];
        return Card(
          margin: const EdgeInsets.only(bottom: 8),
          child: ListTile(
            title: Text(s.title),
            subtitle: Text('${formatDateTime(s.date)} · ${s.status.label}'),
            trailing: Text(
              '${s.total}',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            onTap: () => context.push('$kAttendanceRoute/${s.id}'),
          ),
        );
      },
    );
  }
}

class _NewSession {
  const _NewSession(this.title, this.date, this.categories);
  final String title;
  final DateTime date;
  final List<String> categories;
}

class _NewSessionDialog extends StatefulWidget {
  const _NewSessionDialog();

  @override
  State<_NewSessionDialog> createState() => _NewSessionDialogState();
}

class _NewSessionDialogState extends State<_NewSessionDialog> {
  final _title = TextEditingController();
  final _category = TextEditingController();
  DateTime _date = DateTime.now();
  final List<String> _categories = [];
  String? _error;

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    super.dispose();
  }

  void _addCategory(String name) {
    final list = normalizeCategoryNames([..._categories, name]);
    setState(() {
      _categories
        ..clear()
        ..addAll(list);
      _category.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Nueva sesión'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Actividad',
                hintText: 'Ej. Misa dominical',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 12),
            DatePickerField(
              label: 'Fecha y hora',
              value: _date,
              withTime: true,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 16),
            Text(
              'Categorías (opcional)',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 4),
            Wrap(
              spacing: 6,
              children: [
                for (final c in _categories)
                  InputChip(
                    label: Text(c),
                    onDeleted: () => setState(() => _categories.remove(c)),
                  ),
                for (final s in const ['Adultos', 'Niños', 'Jóvenes'])
                  if (!_categories.contains(s))
                    ActionChip(
                      avatar: const Icon(Icons.add, size: 16),
                      label: Text(s),
                      onPressed: () => _addCategory(s),
                    ),
              ],
            ),
            TextField(
              controller: _category,
              decoration: InputDecoration(
                labelText: 'Otra categoría',
                suffixIcon: IconButton(
                  tooltip: 'Agregar categoría',
                  icon: const Icon(Icons.add_rounded),
                  onPressed: () => _addCategory(_category.text),
                ),
              ),
              onSubmitted: _addCategory,
            ),
            const SizedBox(height: 8),
            Text(
              _categories.isEmpty
                  ? 'Sin categorías se usa un único contador general.'
                  : 'El total será la suma de las categorías.',
              style: Theme.of(context).textTheme.bodySmall,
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
              setState(() => _error = 'Escribe el nombre de la actividad');
              return;
            }
            Navigator.pop(
              context,
              _NewSession(_title.text, _date, [..._categories]),
            );
          },
          child: const Text('Crear'),
        ),
      ],
    );
  }
}
