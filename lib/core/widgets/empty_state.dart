import 'package:flutter/material.dart';

import 'entrance.dart';

/// Estado vacío útil: icono, título, explicación y acción opcional.
class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.icon,
    required this.title,
    this.message,
    this.action,
  });

  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Entrance(
              kind: EntranceKind.zoom,
              child: Icon(icon, size: 56, color: theme.colorScheme.secondary),
            ),
            const SizedBox(height: 16),
            Entrance(
              index: 1,
              child: Text(
                title,
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
            ),
            if (message != null) ...[
              const SizedBox(height: 8),
              Entrance(
                index: 2,
                child: Text(
                  message!,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              ),
            ],
            if (action != null) ...[
              const SizedBox(height: 20),
              Entrance(index: 3, kind: EntranceKind.zoom, child: action!),
            ],
          ],
        ),
      ),
    );
  }
}
