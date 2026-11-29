import 'package:flutter/material.dart';

/// Diálogo de texto de una línea. Devuelve `null` si se cancela.
Future<String?> askText(
  BuildContext context, {
  required String title,
  required String label,
  String? hint,
  String initial = '',
  String confirm = 'Guardar',
}) async {
  // No se desecha al cerrar: la animación de salida aún usa el controlador
  // (el recolector lo libera). Igual en los demás diálogos con controladores
  // locales.
  final controller = TextEditingController(text: initial);
  String? error;
  final result = await showDialog<String>(
    context: context,
    builder: (context) => StatefulBuilder(
      builder: (context, setLocal) {
        void submit() {
          if (controller.text.trim().isEmpty) {
            setLocal(() => error = 'Este campo es obligatorio');
          } else {
            Navigator.pop(context, controller.text.trim());
          }
        }

        return AlertDialog(
          title: Text(title),
          content: TextField(
            controller: controller,
            autofocus: true,
            textCapitalization: TextCapitalization.sentences,
            decoration: InputDecoration(
              labelText: label,
              hintText: hint,
              errorText: error,
            ),
            onSubmitted: (_) => submit(),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(onPressed: submit, child: Text(confirm)),
          ],
        );
      },
    ),
  );
  return result;
}
