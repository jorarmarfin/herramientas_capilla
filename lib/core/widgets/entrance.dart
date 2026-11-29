import 'package:animate_do/animate_do.dart';
import 'package:flutter/material.dart';

/// Tipos de entrada disponibles (animate_do).
enum EntranceKind { fadeUp, fadeDown, fadeIn, zoom, slideLeft, bounce }

/// Animación de entrada estándar de la app, basada en animate_do.
///
/// - [index] escalona la aparición en listas (40 ms por elemento, máx. 10).
/// - Respeta «Quitar animaciones» del sistema: sin animación, muestra el
///   hijo tal cual.
class Entrance extends StatelessWidget {
  const Entrance({
    super.key,
    required this.child,
    this.index = 0,
    this.kind = EntranceKind.fadeUp,
    this.delay = Duration.zero,
  });

  final Widget child;
  final int index;
  final EntranceKind kind;
  final Duration delay;

  static const _step = Duration(milliseconds: 40);

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return child;
    final d = delay + _step * index.clamp(0, 10);
    const duration = Duration(milliseconds: 420);
    return switch (kind) {
      EntranceKind.fadeUp => FadeInUp(
        from: 24,
        delay: d,
        duration: duration,
        child: child,
      ),
      EntranceKind.fadeDown => FadeInDown(
        from: 24,
        delay: d,
        duration: duration,
        child: child,
      ),
      EntranceKind.fadeIn => FadeIn(delay: d, duration: duration, child: child),
      EntranceKind.zoom => ZoomIn(delay: d, duration: duration, child: child),
      EntranceKind.slideLeft => FadeInLeft(
        from: 32,
        delay: d,
        duration: duration,
        child: child,
      ),
      EntranceKind.bounce => BounceInDown(
        delay: d,
        duration: const Duration(milliseconds: 700),
        child: child,
      ),
    };
  }
}
