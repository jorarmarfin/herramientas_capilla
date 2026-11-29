import 'package:flutter/material.dart';

import '../../app/tool_registry.dart';
import 'empty_state.dart';

/// Pantalla temporal para herramientas aún no implementadas.
class ToolPlaceholderScreen extends StatelessWidget {
  const ToolPlaceholderScreen({super.key, required this.tool});

  final ToolDescriptor tool;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(tool.title)),
      body: EmptyState(
        icon: tool.icon,
        title: 'En desarrollo',
        message:
            '«${tool.title}» estará disponible en una próxima versión.\n'
            '${tool.description}.',
      ),
    );
  }
}
