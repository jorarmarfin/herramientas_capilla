import 'package:flutter/material.dart';

/// Letra grande con su cantidad de piezas.
class LetterTile extends StatelessWidget {
  const LetterTile({super.key, required this.character, required this.count});

  final String character;
  final int count;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      label: '$character: $count ${count == 1 ? 'pieza' : 'piezas'}',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 68),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: theme.colorScheme.surfaceContainerLowest,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: theme.colorScheme.outlineVariant),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              character,
              style: theme.textTheme.headlineMedium?.copyWith(
                color: theme.colorScheme.primary,
              ),
            ),
            Text('×$count', style: theme.textTheme.titleSmall),
          ],
        ),
      ),
    );
  }
}
