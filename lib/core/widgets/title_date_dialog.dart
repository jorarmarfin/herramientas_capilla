import 'package:flutter/material.dart';

import 'date_picker_field.dart';

/// Diálogo con nombre obligatorio y fecha. Devuelve `null` si se cancela.
Future<(String, DateTime)?> showTitleDateDialog(
  BuildContext context, {
  required String title,
  required String label,
  String? hint,
  String initialTitle = '',
  DateTime? initialDate,
  String dateLabel = 'Fecha',
  bool withTime = false,
  String confirm = 'Guardar',
}) {
  return showDialog<(String, DateTime)>(
    context: context,
    builder: (_) => _TitleDateDialog(
      title: title,
      label: label,
      hint: hint,
      initialTitle: initialTitle,
      initialDate: initialDate ?? DateTime.now(),
      dateLabel: dateLabel,
      withTime: withTime,
      confirm: confirm,
    ),
  );
}

class _TitleDateDialog extends StatefulWidget {
  const _TitleDateDialog({
    required this.title,
    required this.label,
    required this.hint,
    required this.initialTitle,
    required this.initialDate,
    required this.dateLabel,
    required this.withTime,
    required this.confirm,
  });

  final String title;
  final String label;
  final String? hint;
  final String initialTitle;
  final DateTime initialDate;
  final String dateLabel;
  final bool withTime;
  final String confirm;

  @override
  State<_TitleDateDialog> createState() => _TitleDateDialogState();
}

class _TitleDateDialogState extends State<_TitleDateDialog> {
  late final _text = TextEditingController(text: widget.initialTitle);
  late DateTime _date = widget.initialDate;
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _submit() {
    if (_text.text.trim().isEmpty) {
      setState(() => _error = 'Este campo es obligatorio');
      return;
    }
    Navigator.pop(context, (_text.text.trim(), _date));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          TextField(
            controller: _text,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: widget.label,
              hintText: widget.hint,
              errorText: _error,
            ),
          ),
          const SizedBox(height: 12),
          DatePickerField(
            label: widget.dateLabel,
            value: _date,
            withTime: widget.withTime,
            onChanged: (d) => setState(() => _date = d),
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: Text(widget.confirm)),
      ],
    );
  }
}
