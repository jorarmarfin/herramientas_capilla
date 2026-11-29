import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../theme/app_colors.dart';
import 'app_loader.dart';

/// Pantalla de carga de marca: degradado azul, silueta tenue de capilla,
/// logo, nombre, lema y ola dorada/crema al pie.
class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key});

  @override
  Widget build(BuildContext context) {
    final reduceMotion =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: AppColors.brand,
        child: Stack(
          fit: StackFit.expand,
          children: [
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0xFF1E5482),
                    AppColors.brand,
                    Color(0xFF0A2F52),
                  ],
                  stops: [0, 0.55, 1],
                ),
              ),
            ),
            const CustomPaint(painter: _ChapelBackdropPainter()),
            const Align(
              alignment: Alignment.bottomCenter,
              child: SizedBox(
                height: 150,
                width: double.infinity,
                child: CustomPaint(painter: _BottomWavePainter()),
              ),
            ),
            SafeArea(
              child: LayoutBuilder(
                builder: (context, c) {
                  final logo = math.min(c.maxWidth * 0.5, 220.0);
                  final theme = Theme.of(context);
                  // Bloque central escalable: nunca desborda, ni con fuente
                  // grande ni en pantallas bajas.
                  final content = SizedBox(
                    width: c.maxWidth,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _FadedLogo(size: logo, animate: !reduceMotion),
                        const SizedBox(height: 12),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: Text(
                            'Herramientas\nCapilla',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.displaySmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w800,
                              height: 1.1,
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 40),
                          child: Text(
                            'Pequeñas herramientas\npara grandes servicios.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: Colors.white.withValues(alpha: 0.9),
                              fontWeight: FontWeight.w400,
                              height: 1.35,
                            ),
                          ),
                        ),
                        const SizedBox(height: 40),
                        AppLoader(
                          size: 34,
                          color: Colors.white.withValues(alpha: 0.85),
                        ),
                      ],
                    ),
                  );
                  return Padding(
                    padding: EdgeInsets.only(
                      top: c.maxHeight * 0.12,
                      bottom: math.min(130, c.maxHeight * 0.2),
                    ),
                    child: Center(
                      child: FittedBox(fit: BoxFit.scaleDown, child: content),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Capilla del logo sin el cuadro de fondo (assets/images/logo_mark.png).
class _FadedLogo extends StatelessWidget {
  const _FadedLogo({required this.size, required this.animate});
  final double size;
  final bool animate;

  @override
  Widget build(BuildContext context) {
    final image = Image.asset(
      'assets/images/logo_mark.png',
      width: size,
      height: size,
      semanticLabel: 'Logo de Herramientas Capilla',
    );
    if (!animate) return image;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.85, end: 1),
      duration: const Duration(milliseconds: 700),
      curve: Curves.easeOutBack,
      builder: (context, v, child) => Opacity(
        opacity: ((v - 0.85) / 0.15).clamp(0, 1),
        child: Transform.scale(scale: v, child: child),
      ),
      child: image,
    );
  }
}

/// Colina y capilla en silueta muy tenue en la parte superior.
class _ChapelBackdropPainter extends CustomPainter {
  const _ChapelBackdropPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final hill = Paint()..color = Colors.white.withValues(alpha: 0.05);
    final chapel = Paint()..color = Colors.white.withValues(alpha: 0.07);

    // Colina.
    final hillPath = Path()
      ..moveTo(0, h * 0.27)
      ..quadraticBezierTo(w * 0.35, h * 0.17, w * 0.62, h * 0.19)
      ..quadraticBezierTo(w * 0.85, h * 0.2, w, h * 0.16)
      ..lineTo(w, h * 0.34)
      ..quadraticBezierTo(w * 0.5, h * 0.28, 0, h * 0.32)
      ..close();
    canvas.drawPath(hillPath, hill);

    // Nave de la capilla (tejado a dos aguas) y torre con cruz.
    final baseY = h * 0.2;
    final nave = Path()
      ..moveTo(w * 0.18, baseY)
      ..lineTo(w * 0.18, h * 0.135)
      ..lineTo(w * 0.42, h * 0.085)
      ..lineTo(w * 0.66, h * 0.135)
      ..lineTo(w * 0.66, baseY)
      ..close();
    canvas.drawPath(nave, chapel);

    final tower = Path()
      ..moveTo(w * 0.62, baseY)
      ..lineTo(w * 0.62, h * 0.11)
      ..lineTo(w * 0.72, h * 0.07)
      ..lineTo(w * 0.82, h * 0.11)
      ..lineTo(w * 0.82, baseY)
      ..close();
    canvas.drawPath(tower, chapel);

    final cx = w * 0.72;
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(cx, h * 0.045),
        width: w * 0.012,
        height: h * 0.04,
      ),
      chapel,
    );
    canvas.drawRect(
      Rect.fromCenter(
        center: Offset(cx, h * 0.04),
        width: w * 0.045,
        height: h * 0.008,
      ),
      chapel,
    );

    // Ventana en arco de la torre (recorte más oscuro).
    final window = Paint()..color = AppColors.brand.withValues(alpha: 0.35);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(w * 0.695, h * 0.12, w * 0.05, h * 0.04),
        topLeft: Radius.circular(w * 0.025),
        topRight: Radius.circular(w * 0.025),
      ),
      window,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Ola inferior: franja dorada sobre fondo crema.
class _BottomWavePainter extends CustomPainter {
  const _BottomWavePainter();

  Path _wave(Size s, double top) => Path()
    ..moveTo(0, s.height * (top + 0.42))
    ..cubicTo(
      s.width * 0.3,
      s.height * (top + 0.62),
      s.width * 0.62,
      s.height * (top + 0.05),
      s.width,
      s.height * top,
    )
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.drawPath(
      _wave(size, 0.18),
      Paint()
        ..shader = const LinearGradient(
          colors: [Color(0xFFB8862F), AppColors.gold, Color(0xFFE2BE6A)],
        ).createShader(rect),
    );
    canvas.drawPath(
      _wave(size, 0.3),
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFFFFBF1), AppColors.cream],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
