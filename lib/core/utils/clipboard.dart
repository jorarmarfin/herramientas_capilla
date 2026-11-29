import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Copia al portapapeles (solo por acción expresa del usuario) y avisa.
Future<void> copyToClipboard(
  BuildContext context,
  String text, {
  String message = 'Copiado al portapapeles',
}) async {
  await Clipboard.setData(ClipboardData(text: text));
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

void showMessage(BuildContext context, String message) {
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}
