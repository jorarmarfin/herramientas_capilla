import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/ids.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/date_picker_field.dart';
import '../../../chapel_groups/data/chapel_groups_repository.dart';
import '../../data/activity_repository.dart';
import '../../domain/activity.dart';

/// Crear o editar una actividad. Devuelve `true` si se guardó o borró.
class ActivityEditorScreen extends ConsumerStatefulWidget {
  const ActivityEditorScreen({super.key, this.activity, this.initialDate});

  final Activity? activity;
  final DateTime? initialDate;

  @override
  ConsumerState<ActivityEditorScreen> createState() =>
      _ActivityEditorScreenState();
}

class _ActivityEditorScreenState extends ConsumerState<ActivityEditorScreen> {
  late final _title = TextEditingController(text: widget.activity?.title);
  late final _place = TextEditingController(text: widget.activity?.place);
  late final _responsible = TextEditingController(
    text: widget.activity?.responsible,
  );
  late final _notes = TextEditingController(text: widget.activity?.notes);
  late DateTime _date = dateOnly(
    widget.activity?.date ?? widget.initialDate ?? DateTime.now(),
  );
  late int? _start = widget.activity?.startMinutes;
  late int? _end = widget.activity?.endMinutes;
  ActivityErrors _errors = const ActivityErrors();
  bool _saving = false;

  bool get _editing => widget.activity != null;

  @override
  void dispose() {
    for (final c in [_title, _place, _responsible, _notes]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<int?> _pickTime(int? current, int fallback) async {
    final m = current ?? fallback;
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: m ~/ 60, minute: m % 60),
    );
    return t == null ? null : t.hour * 60 + t.minute;
  }

  Future<void> _save() async {
    final errors = validateActivity(
      title: _title.text,
      startMinutes: _start,
      endMinutes: _end,
    );
    setState(() => _errors = errors);
    if (!errors.isValid || _saving) return;
    setState(() => _saving = true);
    final activity = Activity(
      id: widget.activity?.id ?? newId(),
      title: _title.text.trim(),
      date: _date,
      startMinutes: _start,
      endMinutes: _start == null ? null : _end,
      place: _place.text,
      responsible: _responsible.text,
      notes: _notes.text,
      done: widget.activity?.done ?? false,
    );
    try {
      await (await ref.read(activityRepositoryProvider.future)).save(activity);
      ref.invalidate(activitiesProvider);
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showMessage(context, 'No se pudo guardar. Inténtalo de nuevo.');
      }
    }
  }

  Future<void> _delete() async {
    final a = widget.activity;
    if (a == null) return;
    final ok = await confirmDestructive(
      context,
      title: '¿Borrar «${a.title}»?',
      message: 'Se quitará del calendario. No se puede deshacer.',
      confirmLabel: 'Borrar',
    );
    if (!ok) return;
    await (await ref.read(activityRepositoryProvider.future)).delete(a.id);
    ref.invalidate(activitiesProvider);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final groups = ref.watch(chapelGroupsProvider).value ?? const [];
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Editar actividad' : 'Nueva actividad'),
        actions: [
          if (_editing)
            IconButton(
              tooltip: 'Borrar actividad',
              icon: const Icon(Icons.delete_outline_rounded),
              onPressed: _delete,
            ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          TextField(
            controller: _title,
            autofocus: !_editing,
            textCapitalization: TextCapitalization.sentences,
            maxLength: kMaxActivityTitle,
            decoration: InputDecoration(
              labelText: 'Actividad',
              hintText: 'Ej. Misa de aniversario, retiro de jóvenes',
              errorText: _errors.title,
            ),
          ),
          const SizedBox(height: 8),
          DatePickerField(
            label: 'Fecha',
            value: _date,
            onChanged: (d) => setState(() => _date = dateOnly(d)),
          ),
          const SizedBox(height: 8),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Todo el día'),
            value: _start == null,
            onChanged: (allDay) => setState(() {
              if (allDay) {
                _start = null;
                _end = null;
              } else {
                _start = 19 * 60;
              }
            }),
          ),
          if (_start != null)
            Row(
              children: [
                Expanded(
                  child: _TimeField(
                    label: 'Empieza',
                    value: _start,
                    onTap: () async {
                      final t = await _pickTime(_start, 19 * 60);
                      if (t != null) setState(() => _start = t);
                    },
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _TimeField(
                    label: 'Termina (opcional)',
                    value: _end,
                    error: _errors.end,
                    onTap: () async {
                      final t = await _pickTime(_end, (_start ?? 0) + 60);
                      if (t != null) setState(() => _end = t);
                    },
                    onClear: _end == null
                        ? null
                        : () => setState(() => _end = null),
                  ),
                ),
              ],
            ),
          const SizedBox(height: 16),
          TextField(
            controller: _place,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Lugar (opcional)',
              prefixIcon: Icon(Icons.place_outlined),
            ),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _responsible,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Responsable (opcional)',
              hintText: 'Grupo o persona',
              prefixIcon: Icon(Icons.diversity_3_outlined),
            ),
            onChanged: (_) => setState(() {}),
          ),
          if (groups.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text('De mis grupos', style: theme.textTheme.labelMedium),
            const SizedBox(height: 4),
            Wrap(
              spacing: 8,
              runSpacing: 4,
              children: [
                for (final g in groups)
                  ChoiceChip(
                    label: Text(g.name),
                    selected: _responsible.text.trim() == g.name,
                    onSelected: (on) =>
                        setState(() => _responsible.text = on ? g.name : ''),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 16),
          TextField(
            controller: _notes,
            minLines: 2,
            maxLines: 5,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Notas (opcional)',
              alignLabelWithHint: true,
            ),
          ),
          const SizedBox(height: 24),
          FilledButton.icon(
            onPressed: _saving ? null : _save,
            icon: const Icon(Icons.check_rounded),
            label: const Text('Guardar actividad'),
          ),
        ],
      ),
    );
  }
}

class _TimeField extends StatelessWidget {
  const _TimeField({
    required this.label,
    required this.value,
    required this.onTap,
    this.error,
    this.onClear,
  });

  final String label;
  final int? value;
  final String? error;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          errorText: error,
          errorMaxLines: 2,
          prefixIcon: const Icon(Icons.schedule_rounded),
          suffixIcon: onClear == null
              ? null
              : IconButton(
                  tooltip: 'Quitar hora de fin',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: onClear,
                ),
        ),
        child: Text(value == null ? '—' : formatMinutes(value!)),
      ),
    );
  }
}
