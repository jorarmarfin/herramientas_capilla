import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

/// Bloque de la pestaña Historial para un módulo.
class HistorySection extends StatelessWidget {
  const HistorySection({
    super.key,
    required this.title,
    required this.icon,
    required this.route,
    required this.children,
  });

  final String title;
  final IconData icon;
  final String route;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(icon, color: theme.colorScheme.secondary),
              const SizedBox(width: 8),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(title, style: theme.textTheme.titleMedium),
                ),
              ),
              TextButton(
                onPressed: () => context.push(route),
                child: const Text('Ver todo'),
              ),
            ],
          ),
          ...children,
        ],
      ),
    );
  }
}

/// Fila compacta de historial.
class HistoryTile extends StatelessWidget {
  const HistoryTile({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
    required this.route,
  });

  final String title;
  final String subtitle;
  final String? trailing;
  final String route;

  @override
  Widget build(BuildContext context) {
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: trailing == null
            ? null
            : Text(trailing!, style: Theme.of(context).textTheme.titleSmall),
        onTap: () => context.push(route),
      ),
    );
  }
}
