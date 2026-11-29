import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/tool_registry.dart';
import '../../../../core/widgets/entrance.dart';
import '../providers/favorites_provider.dart';
import 'tool_card.dart';

/// Cuadrícula adaptable: dos columnas si el ancho lo permite, una en
/// pantallas estrechas o con fuente muy ampliada. Las filas toman la altura
/// de su contenido para evitar desbordes (SPEC G02).
class ToolGrid extends ConsumerWidget {
  const ToolGrid({super.key, required this.tools});

  final List<ToolDescriptor> tools;

  static int columnsFor(double width, double textScale) {
    final effective = width / textScale.clamp(1.0, 3.0);
    if (effective >= 900) return 3;
    if (effective >= 340) return 2;
    return 1;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final favorites = ref.watch(favoritesProvider).value ?? const <String>{};
    final textScale = MediaQuery.textScalerOf(context).scale(14) / 14;

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = columnsFor(constraints.maxWidth, textScale);
        final cardWidth = (constraints.maxWidth - 12 * (columns - 1)) / columns;
        final wide = cardWidth / textScale.clamp(1.0, 3.0) >= 230;
        final rows = <Widget>[];
        for (var i = 0; i < tools.length; i += columns) {
          final rowTools = tools.skip(i).take(columns).toList();
          rows.add(
            IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var c = 0; c < columns; c++) ...[
                    if (c > 0) const SizedBox(width: 12),
                    Expanded(
                      child: c < rowTools.length
                          ? Entrance(
                              index: i + c,
                              child: ToolCard(
                                tool: rowTools[c],
                                isFavorite: favorites.contains(rowTools[c].id),
                                wide: wide,
                                onToggleFavorite: () => ref
                                    .read(favoritesProvider.notifier)
                                    .toggle(rowTools[c].id),
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                  ],
                ],
              ),
            ),
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var r = 0; r < rows.length; r++) ...[
              if (r > 0) const SizedBox(height: 12),
              rows[r],
            ],
          ],
        );
      },
    );
  }
}
