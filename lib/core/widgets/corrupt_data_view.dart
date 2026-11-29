import 'package:flutter/material.dart';

import 'confirm_dialog.dart';

/// Aviso de datos locales dañados con restablecimiento explícito (G03).
class CorruptDataView extends StatelessWidget {
  const CorruptDataView({super.key, required this.what, required this.onReset});

  final String what;
  final Future<void> Function() onReset;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.report_problem_outlined,
              size: 56,
              color: theme.colorScheme.error,
            ),
            const SizedBox(height: 16),
            Text(
              'No se pudo leer $what',
              textAlign: TextAlign.center,
              style: theme.textTheme.titleMedium,
            ),
            const SizedBox(height: 8),
            const Text(
              'Los datos guardados están dañados o son de una versión '
              'desconocida. Puedes restablecerlos para seguir usando la '
              'herramienta.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            OutlinedButton(
              onPressed: () async {
                final ok = await confirmDestructive(
                  context,
                  title: '¿Restablecer $what?',
                  message: 'Se eliminarán los datos dañados.',
                  confirmLabel: 'Restablecer',
                );
                if (ok) await onReset();
              },
              child: const Text('Restablecer'),
            ),
          ],
        ),
      ),
    );
  }
}
