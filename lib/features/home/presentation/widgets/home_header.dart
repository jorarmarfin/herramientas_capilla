import 'package:flutter/material.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/theme/app_colors.dart';

/// Encabezado azul con borde inferior curvo y trazo dorado (diseño de marca).
class HomeHeader extends StatelessWidget {
  const HomeHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final top = MediaQuery.paddingOf(context).top;
    final theme = Theme.of(context);
    return CustomPaint(
      painter: const _HeaderPainter(),
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, top + 18, 20, 44),
        child: Row(
          children: [
            const SizedBox(
              width: 52,
              height: 56,
              child: CustomPaint(painter: ChurchLinePainter()),
            ),
            Container(
              width: 1.5,
              height: 48,
              margin: const EdgeInsets.symmetric(horizontal: 14),
              color: AppColors.gold,
            ),
            Expanded(
              child: Semantics(
                header: true,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      AppConstants.appName,
                      style: theme.textTheme.titleLarge?.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      AppConstants.tagline,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: Colors.white.withValues(alpha: 0.9),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderPainter extends CustomPainter {
  const _HeaderPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    // Fondo azul con borde inferior ondulado (más bajo a la izquierda).
    final bg = Path()
      ..lineTo(w, 0)
      ..lineTo(w, h - 34)
      ..cubicTo(w * 0.7, h - 30, w * 0.35, h - 18, 0, h)
      ..close();
    canvas.drawPath(
      bg,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0B3258), AppColors.brand, Color(0xFF16497A)],
        ).createShader(Offset.zero & size),
    );
    // Trazo dorado que sube hacia la derecha y se desvanece.
    final swoosh = Path()
      ..moveTo(w * 0.62, h - 26)
      ..quadraticBezierTo(w * 0.86, h - 40, w, h * 0.42);
    canvas.drawPath(
      swoosh,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..shader = LinearGradient(
          colors: [
            AppColors.gold.withValues(alpha: 0),
            AppColors.gold,
            const Color(0xFFE6C77A),
          ],
        ).createShader(Rect.fromLTWH(w * 0.62, 0, w * 0.38, h)),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Capilla en trazo dorado: cruz, tejado a dos aguas, muros y puerta en arco.
class ChurchLinePainter extends CustomPainter {
  const ChurchLinePainter({this.color = AppColors.gold});
  final Color color;

  @override
  void paint(Canvas canvas, Size s) {
    final p = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = s.width * 0.065
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = s.width;
    final h = s.height;
    // Cruz.
    canvas.drawLine(Offset(w * 0.5, 0), Offset(w * 0.5, h * 0.26), p);
    canvas.drawLine(Offset(w * 0.38, h * 0.09), Offset(w * 0.62, h * 0.09), p);
    // Tejado.
    final roof = Path()
      ..moveTo(w * 0.06, h * 0.56)
      ..lineTo(w * 0.5, h * 0.26)
      ..lineTo(w * 0.94, h * 0.56);
    canvas.drawPath(roof, p);
    // Muros.
    canvas.drawLine(Offset(w * 0.18, h * 0.5), Offset(w * 0.18, h * 0.94), p);
    canvas.drawLine(Offset(w * 0.82, h * 0.5), Offset(w * 0.82, h * 0.94), p);
    // Base.
    canvas.drawLine(Offset(0, h * 0.97), Offset(w, h * 0.97), p);
    // Puerta en arco.
    final door = Path()
      ..moveTo(w * 0.38, h * 0.94)
      ..lineTo(w * 0.38, h * 0.74)
      ..arcToPoint(
        Offset(w * 0.62, h * 0.74),
        radius: Radius.circular(w * 0.12),
      )
      ..lineTo(w * 0.62, h * 0.94);
    canvas.drawPath(door, p);
  }

  @override
  bool shouldRepaint(covariant ChurchLinePainter old) => old.color != color;
}
