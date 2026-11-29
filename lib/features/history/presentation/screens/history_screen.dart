import 'package:flutter/material.dart';

import '../../../../app/tool_registry.dart';

/// Historial local: cada módulo aporta su sección (registro modular).
class HistoryScreen extends StatelessWidget {
  const HistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final sources = toolRegistry.where((t) => t.historyBuilder != null);
    return Scaffold(
      appBar: AppBar(title: const Text('Historial')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
        children: [
          Text(
            'Registros guardados en este dispositivo. Si una sección no '
            'aparece, aún no tiene registros.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          for (final t in sources) Builder(builder: t.historyBuilder!),
        ],
      ),
    );
  }
}
