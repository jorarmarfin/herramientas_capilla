import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/tool_registry.dart';

/// Tarjeta de herramienta: icono en recuadro dorado suave, nombre,
/// descripción y estrella de favorito (diseño de marca).
class ToolCard extends StatelessWidget {
  const ToolCard({
    super.key,
    required this.tool,
    required this.isFavorite,
    required this.onToggleFavorite,
    this.wide = true,
  });

  /// `true`: icono a la izquierda (diseño de marca). `false` (tarjeta
  /// angosta o fuente grande): icono arriba y texto a todo el ancho, para no
  /// partir palabras.
  final bool wide;

  final ToolDescriptor tool;
  final bool isFavorite;
  final VoidCallback onToggleFavorite;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final radius = BorderRadius.circular(18);
    return DecoratedBox(
      decoration: BoxDecoration(
        color: dark ? scheme.surfaceContainerHigh : Colors.white,
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF0D3B66).withValues(alpha: dark ? 0 : 0.08),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          borderRadius: radius,
          onTap: () => context.push(tool.route),
          child: Builder(
            builder: (context) {
              final iconBox = _IconBox(icon: tool.icon, dark: dark);
              final texts = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tool.title,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                      color: dark ? scheme.onSurface : const Color(0xFF14243A),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    tool.description,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.25,
                    ),
                  ),
                ],
              );
              final star = IconButton(
                tooltip: isFavorite
                    ? 'Quitar de favoritos'
                    : 'Agregar a favoritos',
                visualDensity: VisualDensity.compact,
                onPressed: onToggleFavorite,
                icon: Icon(
                  isFavorite ? Icons.star_rounded : Icons.star_border_rounded,
                  color: isFavorite ? scheme.secondary : scheme.outline,
                ),
              );
              if (wide) {
                return Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 0, 12),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      iconBox,
                      const SizedBox(width: 12),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: texts,
                        ),
                      ),
                      star,
                    ],
                  ),
                );
              }
              return Padding(
                padding: const EdgeInsets.fromLTRB(12, 12, 4, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [iconBox, const Spacer(), star],
                    ),
                    const SizedBox(height: 10),
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: texts,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

class _IconBox extends StatelessWidget {
  const _IconBox({required this.icon, required this.dark});
  final IconData icon;
  final bool dark;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFFF4DF).withValues(alpha: dark ? 0.15 : 1),
            const Color(0xFFF6E3BC).withValues(alpha: dark ? 0.25 : 1),
          ],
        ),
      ),
      child: Icon(
        icon,
        color: Theme.of(context).colorScheme.secondary,
        size: 26,
      ),
    );
  }
}
