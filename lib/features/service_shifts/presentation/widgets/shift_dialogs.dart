import 'package:flutter/material.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/utils/ids.dart';
import '../../../../core/widgets/date_picker_field.dart';
import '../../domain/service_shifts.dart';

String? _formatTime(TimeOfDay? t) => t == null
    ? null
    : '${t.hour.toString().padLeft(2, '0')}:${t.minute.toString().padLeft(2, '0')}';

TimeOfDay? _parseTime(String? s) {
  if (s == null) return null;
  final parts = s.split(':');
  return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
}

class _TimeField extends StatelessWidget {
  const _TimeField({required this.value, required this.onChanged});
  final String? value;
  final ValueChanged<String?> onChanged;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final t = await showTimePicker(
          context: context,
          initialTime: _parseTime(value) ?? const TimeOfDay(hour: 8, minute: 0),
        );
        if (t != null) onChanged(_formatTime(t));
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: 'Hora (opcional)',
          suffixIcon: value == null
              ? const Icon(Icons.schedule_rounded)
              : IconButton(
                  tooltip: 'Quitar hora',
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () => onChanged(null),
                ),
        ),
        child: Text(value ?? 'Sin hora'),
      ),
    );
  }
}

class _SlotsField extends StatelessWidget {
  const _SlotsField({required this.value, required this.onChanged, this.max});
  final int value;
  final int? max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Expanded(child: Text('Responsables')),
        IconButton(
          tooltip: 'Quitar responsable',
          onPressed: value > 1 ? () => onChanged(value - 1) : null,
          icon: const Icon(Icons.remove_circle_outline),
        ),
        Text('$value', style: Theme.of(context).textTheme.titleMedium),
        IconButton(
          tooltip: 'Agregar responsable',
          onPressed: max == null || value < max!
              ? () => onChanged(value + 1)
              : null,
          icon: const Icon(Icons.add_circle_outline),
        ),
      ],
    );
  }
}

/// Crea o edita un turno, incluidas sus asignaciones manuales.
Future<Shift?> showShiftDialog(
  BuildContext context, {
  required ShiftPlan plan,
  Shift? shift,
}) {
  return showDialog<Shift>(
    context: context,
    builder: (_) => _ShiftDialog(plan: plan, shift: shift),
  );
}

class _ShiftDialog extends StatefulWidget {
  const _ShiftDialog({required this.plan, this.shift});
  final ShiftPlan plan;
  final Shift? shift;

  @override
  State<_ShiftDialog> createState() => _ShiftDialogState();
}

class _ShiftDialogState extends State<_ShiftDialog> {
  late final _task = TextEditingController(text: widget.shift?.task ?? '');
  late DateTime _date = widget.shift?.date ?? dateOnly(DateTime.now());
  late String? _time = widget.shift?.time;
  late int _slots = widget.shift?.slots ?? 1;
  late List<String?> _assign = _padded(widget.shift?.assignments ?? const []);
  String? _error;

  List<String?> _padded(List<String> a) => [
    for (var i = 0; i < _slotsInit; i++) i < a.length ? a[i] : null,
  ];
  int get _slotsInit => widget.shift?.slots ?? 1;

  @override
  void dispose() {
    _task.dispose();
    super.dispose();
  }

  void _setSlots(int n) {
    setState(() {
      _slots = n;
      _assign = [
        for (var i = 0; i < n; i++) i < _assign.length ? _assign[i] : null,
      ];
    });
  }

  void _submit() {
    if (_task.text.trim().isEmpty) {
      setState(() => _error = 'Describe la tarea');
      return;
    }
    final chosen = _assign.whereType<String>().toList();
    if (chosen.toSet().length != chosen.length) {
      setState(() => _error = 'Un participante no puede repetirse en el turno');
      return;
    }
    final base = widget.shift ?? Shift(id: newId(), date: _date, task: '');
    Navigator.pop(
      context,
      base.copyWith(
        date: dateOnly(_date),
        time: () => _time,
        task: _task.text.trim(),
        slots: _slots,
        assignments: chosen,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final people = widget.plan.participants;
    return AlertDialog(
      title: Text(widget.shift == null ? 'Nuevo turno' : 'Editar turno'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _task,
              autofocus: widget.shift == null,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Tarea',
                hintText: 'Ej. Limpieza del templo',
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 12),
            DatePickerField(
              label: 'Fecha',
              value: _date,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 12),
            _TimeField(
              value: _time,
              onChanged: (t) => setState(() => _time = t),
            ),
            const SizedBox(height: 8),
            _SlotsField(
              value: _slots,
              max: people.isEmpty ? null : people.length,
              onChanged: _setSlots,
            ),
            if (people.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text('Asignación', style: Theme.of(context).textTheme.titleSmall),
              for (var i = 0; i < _slots; i++)
                DropdownButtonFormField<String?>(
                  initialValue: _assign[i],
                  isExpanded: true,
                  decoration: InputDecoration(labelText: 'Plaza ${i + 1}'),
                  items: [
                    const DropdownMenuItem(value: null, child: Text('Libre')),
                    for (final p in people)
                      DropdownMenuItem(value: p.id, child: Text(p.name)),
                  ],
                  onChanged: (v) => setState(() => _assign[i] = v),
                ),
            ],
          ],
        ),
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

/// Genera turnos recurrentes con vista previa antes de guardar.
Future<List<Shift>?> showRecurringDialog(BuildContext context) {
  return showDialog<List<Shift>>(
    context: context,
    builder: (_) => const _RecurringDialog(),
  );
}

class _RecurringDialog extends StatefulWidget {
  const _RecurringDialog();

  @override
  State<_RecurringDialog> createState() => _RecurringDialogState();
}

class _RecurringDialogState extends State<_RecurringDialog> {
  final _task = TextEditingController();
  DateTime _from = dateOnly(DateTime.now());
  DateTime _to = dateOnly(DateTime.now()).add(const Duration(days: 28));
  Recurrence _recurrence = Recurrence.weekly;
  final Set<int> _weekdays = {DateTime.sunday};
  String? _time;
  int _slots = 1;
  List<Shift>? _preview;
  String? _error;

  @override
  void dispose() {
    _task.dispose();
    super.dispose();
  }

  void _generate() {
    if (_task.text.trim().isEmpty) {
      setState(() => _error = 'Describe la tarea');
      return;
    }
    try {
      final shifts = generateRecurringShifts(
        from: _from,
        to: _to,
        recurrence: _recurrence,
        weekdays: _weekdays,
        time: _time,
        task: _task.text,
        slots: _slots,
      );
      setState(() {
        _preview = shifts;
        _error = shifts.isEmpty ? 'No hay fechas en ese intervalo' : null;
      });
    } on AssignmentError catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    if (preview != null && preview.isNotEmpty) {
      return AlertDialog(
        title: Text('Vista previa: ${preview.length} turnos'),
        content: SizedBox(
          width: double.maxFinite,
          height: 320,
          child: ListView(
            children: [
              for (final s in preview)
                ListTile(
                  dense: true,
                  title: Text(s.task),
                  subtitle: Text(
                    '${formatShortDate(s.date)}${s.time == null ? '' : ' · ${s.time}'}'
                    ' · ${s.slots} resp.',
                  ),
                ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => _preview = null),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, preview),
            child: const Text('Agregar turnos'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Text('Turnos recurrentes'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _task,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Tarea',
                errorText: _error,
                errorMaxLines: 3,
              ),
            ),
            const SizedBox(height: 12),
            SegmentedButton<Recurrence>(
              segments: const [
                ButtonSegment(value: Recurrence.daily, label: Text('Diaria')),
                ButtonSegment(value: Recurrence.weekly, label: Text('Semanal')),
              ],
              selected: {_recurrence},
              onSelectionChanged: (s) => setState(() => _recurrence = s.first),
            ),
            if (_recurrence == Recurrence.weekly) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 4,
                children: [
                  for (var d = 1; d <= 7; d++)
                    FilterChip(
                      label: Text(weekdayName(d).substring(0, 3)),
                      selected: _weekdays.contains(d),
                      onSelected: (v) => setState(
                        () => v ? _weekdays.add(d) : _weekdays.remove(d),
                      ),
                    ),
                ],
              ),
            ],
            const SizedBox(height: 12),
            DatePickerField(
              label: 'Desde',
              value: _from,
              onChanged: (d) => setState(() => _from = d),
            ),
            const SizedBox(height: 12),
            DatePickerField(
              label: 'Hasta',
              value: _to,
              onChanged: (d) => setState(() => _to = d),
            ),
            const SizedBox(height: 12),
            _TimeField(
              value: _time,
              onChanged: (t) => setState(() => _time = t),
            ),
            _SlotsField(
              value: _slots,
              onChanged: (v) => setState(() => _slots = v),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _generate, child: const Text('Vista previa')),
      ],
    );
  }
}
