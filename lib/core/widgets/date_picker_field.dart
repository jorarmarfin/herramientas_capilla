import 'package:flutter/material.dart';

import '../utils/dates.dart';

/// Elige fecha (y opcionalmente hora) con los selectores de Material.
Future<DateTime?> pickDate(
  BuildContext context,
  DateTime initial, {
  bool withTime = false,
}) async {
  final date = await showDatePicker(
    context: context,
    initialDate: initial,
    firstDate: DateTime(2000),
    lastDate: DateTime(2100),
  );
  if (date == null) return null;
  if (!withTime || !context.mounted) {
    return DateTime(
      date.year,
      date.month,
      date.day,
      initial.hour,
      initial.minute,
    );
  }
  final time = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(initial),
  );
  final t = time ?? TimeOfDay.fromDateTime(initial);
  return DateTime(date.year, date.month, date.day, t.hour, t.minute);
}

/// Campo de solo lectura que abre el selector de fecha.
class DatePickerField extends StatelessWidget {
  const DatePickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    this.withTime = false,
  });

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final bool withTime;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () async {
        final picked = await pickDate(context, value, withTime: withTime);
        if (picked != null) onChanged(picked);
      },
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          suffixIcon: const Icon(Icons.calendar_today_outlined),
        ),
        child: Text(withTime ? formatDateTime(value) : formatDate(value)),
      ),
    );
  }
}
