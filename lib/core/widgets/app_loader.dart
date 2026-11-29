import 'package:flutter/material.dart';
import 'package:loading_animation_widget/loading_animation_widget.dart';

/// Indicador de carga estándar de la app (ThreeArchedCircle).
class AppLoader extends StatelessWidget {
  const AppLoader({super.key, this.size = 40, this.color});

  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Cargando',
      child: LoadingAnimationWidget.threeArchedCircle(
        color: color ?? Theme.of(context).colorScheme.secondary,
        size: size,
      ),
    );
  }
}
