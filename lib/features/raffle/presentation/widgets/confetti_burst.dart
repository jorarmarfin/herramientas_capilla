import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_colors.dart';

/// Lluvia de papelitos de una sola vez (no se repite). Pensada para ir
/// encima del resultado del sorteo, sin capturar toques.
class ConfettiBurst extends StatefulWidget {
  const ConfettiBurst({super.key, this.seed = 0, this.pieces = 70});

  final int seed;
  final int pieces;

  @override
  State<ConfettiBurst> createState() => _ConfettiBurstState();
}

class _ConfettiBurstState extends State<ConfettiBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 2200),
  )..forward();

  late final List<_Piece> _pieces = () {
    final rnd = Random(widget.seed);
    const colors = [
      AppColors.gold,
      AppColors.brand,
      Color(0xFF3E7CB1),
      Color(0xFFE9C46A),
      Color(0xFFE76F51),
      Color(0xFF2A9D8F),
    ];
    return List.generate(widget.pieces, (_) {
      final angle = -pi / 2 + (rnd.nextDouble() - 0.5) * pi * 0.9;
      final speed = 0.55 + rnd.nextDouble() * 0.75;
      return _Piece(
        vx: cos(angle) * speed,
        vy: sin(angle) * speed,
        spin: (rnd.nextDouble() - 0.5) * 14,
        size: 5 + rnd.nextDouble() * 6,
        color: colors[rnd.nextInt(colors.length)],
        round: rnd.nextBool(),
      );
    });
  }();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      return const SizedBox.shrink();
    }
    return IgnorePointer(
      child: RepaintBoundary(
        child: CustomPaint(
          painter: _ConfettiPainter(_c, _pieces),
          size: Size.infinite,
        ),
      ),
    );
  }
}

class _Piece {
  const _Piece({
    required this.vx,
    required this.vy,
    required this.spin,
    required this.size,
    required this.color,
    required this.round,
  });
  final double vx;
  final double vy;
  final double spin;
  final double size;
  final Color color;
  final bool round;
}

class _ConfettiPainter extends CustomPainter {
  _ConfettiPainter(this.anim, this.pieces) : super(repaint: anim);

  final Animation<double> anim;
  final List<_Piece> pieces;

  @override
  void paint(Canvas canvas, Size size) {
    final t = anim.value;
    if (t == 0 || t == 1) return;
    final origin = Offset(size.width / 2, size.height * 0.55);
    final scale = max(size.width, 240.0);
    final opacity = t < 0.75 ? 1.0 : (1 - t) / 0.25;
    for (final p in pieces) {
      // Tiro parabólico: impulso inicial + gravedad.
      final x = origin.dx + p.vx * scale * t;
      final y = origin.dy + p.vy * scale * t + 0.9 * scale * t * t;
      final paint = Paint()..color = p.color.withValues(alpha: opacity);
      canvas
        ..save()
        ..translate(x, y)
        ..rotate(p.spin * t);
      if (p.round) {
        canvas.drawCircle(Offset.zero, p.size / 2.4, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(
            center: Offset.zero,
            width: p.size,
            height: p.size * 0.45,
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter old) => false;
}
