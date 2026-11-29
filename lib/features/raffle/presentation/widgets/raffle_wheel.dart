import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/theme/app_colors.dart';

/// Ruleta de feria para el sorteo.
///
/// El resultado lo decide SIEMPRE el motor del sorteo (y se guarda antes de
/// girar); la ruleta solo escenifica: gira varias vueltas y frena justo en
/// la porción del participante ya elegido ([RaffleWheelState.spinTo]).
class RaffleWheel extends StatefulWidget {
  const RaffleWheel({
    super.key,
    required this.names,
    this.highlightIndex,
    this.onTap,
  });

  /// Porciones de la ruleta, en orden.
  final List<String> names;

  /// Porción ganadora a resaltar (las demás se atenúan).
  final int? highlightIndex;

  /// Tocar la ruleta (p. ej. para sortear).
  final VoidCallback? onTap;

  @override
  State<RaffleWheel> createState() => RaffleWheelState();
}

class RaffleWheelState extends State<RaffleWheel>
    with TickerProviderStateMixin {
  static const spinDuration = Duration(milliseconds: 4600);

  late final AnimationController _spin = AnimationController(
    vsync: this,
    duration: spinDuration,
  )..addListener(_onSpinTick);

  /// Rebote de la flecha cada vez que pasa una porción.
  late final AnimationController _kick = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 140),
  );

  final _random = Random();
  final _pointerName = ValueNotifier<String?>(null);
  double _angle = 0;
  double _from = 0;
  double _to = 0;
  int _lastIndex = -1;

  bool get isSpinning => _spin.isAnimating;

  double get _slice => 2 * pi / max(widget.names.length, 1);

  /// Porción bajo la flecha (arriba) para un giro [angle] horario.
  int _indexAt(double angle) {
    final n = widget.names.length;
    if (n == 0) return -1;
    final p = (-angle) % (2 * pi);
    return (p / _slice).floor() % n;
  }

  void _onSpinTick() {
    final t = const _SpinCurve().transform(_spin.value);
    setState(() => _angle = _from + (_to - _from) * t);
    final i = _indexAt(_angle);
    if (i != _lastIndex && i >= 0) {
      _lastIndex = i;
      _pointerName.value = widget.names[i];
      _kick.forward(from: 0);
      HapticFeedback.selectionClick();
    }
  }

  /// Gira y se detiene en la porción [index]. Con [animate] en `false`
  /// (accesibilidad: «quitar animaciones») salta directo al resultado.
  Future<void> spinTo(int index, {bool animate = true}) async {
    final n = widget.names.length;
    if (n == 0 || index < 0 || index >= n) return;
    // Punto de parada dentro de la porción, sin rozar los bordes.
    final jitter = (_random.nextDouble() - 0.5) * _slice * 0.6;
    final stopAt = (index + 0.5) * _slice + jitter;
    final desired = (2 * pi - stopAt) % (2 * pi);
    final base = _angle;
    var target = base - (base % (2 * pi)) + desired;
    final turns = 5 + _random.nextInt(2);
    while (target < base + 2 * pi * turns) {
      target += 2 * pi;
    }
    if (!animate) {
      setState(() => _angle = target);
      _pointerName.value = widget.names[index];
      return;
    }
    _from = base;
    _to = target;
    _lastIndex = _indexAt(base);
    await _spin.forward(from: 0).orCancel.catchError((_) {});
    if (mounted) setState(() => _angle = _to);
  }

  @override
  void didUpdateWidget(covariant RaffleWheel oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!isSpinning && oldWidget.names.length != widget.names.length) {
      _pointerName.value = null;
    }
  }

  @override
  void dispose() {
    _spin.dispose();
    _kick.dispose();
    _pointerName.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final labelStyle = (theme.textTheme.labelLarge ?? const TextStyle())
        .copyWith(fontWeight: FontWeight.w700);
    return Column(
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final size = min(c.maxWidth, 340.0);
            final rim = size * 0.065;
            return Semantics(
              label: 'Ruleta con ${widget.names.length} participantes',
              button: widget.onTap != null,
              onTap: widget.onTap,
              child: ExcludeSemantics(
                child: GestureDetector(
                  onTap: widget.onTap,
                  child: SizedBox.square(
                    dimension: size,
                    child: Stack(
                      alignment: Alignment.center,
                      clipBehavior: Clip.none,
                      children: [
                        // Aro dorado con focos.
                        Positioned.fill(
                          child: CustomPaint(
                            painter: _RimPainter(
                              rim: rim,
                              tick: isSpinning
                                  ? (_spin.value * 60).floor()
                                  : -1,
                            ),
                          ),
                        ),
                        // Rueda que gira.
                        Padding(
                          padding: EdgeInsets.all(rim),
                          child: Transform.rotate(
                            angle: _angle,
                            child: RepaintBoundary(
                              child: CustomPaint(
                                size: Size.square(size - rim * 2),
                                painter: _WheelPainter(
                                  names: widget.names,
                                  labelStyle: labelStyle,
                                  highlight: isSpinning
                                      ? null
                                      : widget.highlightIndex,
                                ),
                              ),
                            ),
                          ),
                        ),
                        // Centro con el logo.
                        _Hub(size: size * 0.24),
                        // Flecha.
                        Positioned(
                          top: -size * 0.02,
                          child: AnimatedBuilder(
                            animation: _kick,
                            builder: (context, child) => Transform.rotate(
                              alignment: Alignment.topCenter,
                              angle:
                                  -0.32 *
                                  sin(_kick.value * pi) *
                                  (isSpinning ? 1 : 0),
                              child: child,
                            ),
                            child: CustomPaint(
                              size: Size(size * 0.11, size * 0.14),
                              painter: _PointerPainter(),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
        const SizedBox(height: 12),
        // Nombre que va pasando bajo la flecha.
        ValueListenableBuilder<String?>(
          valueListenable: _pointerName,
          builder: (context, name, _) => AnimatedDefaultTextStyle(
            duration: const Duration(milliseconds: 200),
            style: (theme.textTheme.titleLarge ?? const TextStyle()).copyWith(
              color: isSpinning
                  ? theme.colorScheme.onSurfaceVariant
                  : theme.colorScheme.primary,
              fontWeight: FontWeight.w700,
            ),
            child: Text(
              name ?? '¡Toca la ruleta para sortear!',
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ),
      ],
    );
  }
}

/// Arranque rápido y frenado largo con suspenso al final.
class _SpinCurve extends Curve {
  const _SpinCurve();

  @override
  double transformInternal(double t) => 1 - pow(1 - t, 4).toDouble();
}

const _sliceColors = <(Color, Color)>[
  (AppColors.brand, Colors.white),
  (AppColors.gold, AppColors.brandDark),
  (Color(0xFF3E7CB1), Colors.white),
  (AppColors.cream, AppColors.brand),
];

(Color, Color) _colorsFor(int i, int n) {
  final len = _sliceColors.length;
  // Evita que la última porción tenga el mismo color que la primera.
  if (n > 1 && i == n - 1 && i % len == 0) return _sliceColors[2];
  return _sliceColors[i % len];
}

class _WheelPainter extends CustomPainter {
  _WheelPainter({
    required this.names,
    required this.labelStyle,
    required this.highlight,
  });

  final List<String> names;
  final TextStyle labelStyle;
  final int? highlight;

  @override
  void paint(Canvas canvas, Size size) {
    final n = names.length;
    final r = size.width / 2;
    final center = Offset(r, r);
    final rect = Rect.fromCircle(center: center, radius: r);
    if (n == 0) {
      canvas.drawCircle(center, r, Paint()..color = AppColors.lightBlue);
      return;
    }
    final slice = 2 * pi / n;
    final divider = Paint()
      ..color = Colors.white.withValues(alpha: 0.7)
      ..strokeWidth = n > 40 ? 0.5 : 1.5;

    for (var i = 0; i < n; i++) {
      final (fill, _) = _colorsFor(i, n);
      final start = -pi / 2 + i * slice;
      canvas.drawArc(rect, start, slice, true, Paint()..color = fill);
      if (highlight != null && highlight != i) {
        canvas.drawArc(
          rect,
          start,
          slice,
          true,
          Paint()..color = Colors.black.withValues(alpha: 0.38),
        );
      }
      if (n > 1) {
        canvas.drawLine(
          center,
          center + Offset(cos(start), sin(start)) * r,
          divider,
        );
      }
    }

    // Volumen: sombra suave hacia el borde.
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = RadialGradient(
          colors: [Colors.transparent, Colors.black.withValues(alpha: 0.18)],
          stops: const [0.7, 1],
        ).createShader(rect),
    );

    // Nombres (solo si caben).
    if (n > 36) return;
    final fontSize =
        (n <= 6
            ? 16.0
            : n <= 12
            ? 13.0
            : n <= 24
            ? 10.5
            : 8.5) *
        (size.width / 300);
    final inner = r * 0.28;
    final maxWidth = r * 0.94 - inner;
    for (var i = 0; i < n; i++) {
      final (_, textColor) = _colorsFor(i, n);
      final dim = highlight != null && highlight != i;
      final tp = TextPainter(
        text: TextSpan(
          text: names[i],
          style: labelStyle.copyWith(
            fontSize: fontSize,
            color: dim ? textColor.withValues(alpha: 0.6) : textColor,
          ),
        ),
        textDirection: TextDirection.ltr,
        maxLines: 1,
        ellipsis: '…',
        textScaler: TextScaler.noScaling,
      )..layout(maxWidth: maxWidth);
      canvas
        ..save()
        ..translate(center.dx, center.dy)
        ..rotate(-pi / 2 + (i + 0.5) * slice)
        ..translate(inner + (maxWidth - tp.width), -tp.height / 2);
      tp.paint(canvas, Offset.zero);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _WheelPainter old) =>
      old.highlight != highlight ||
      old.labelStyle != labelStyle ||
      !_sameNames(old.names, names);

  static bool _sameNames(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }
}

class _RimPainter extends CustomPainter {
  _RimPainter({required this.rim, required this.tick});

  final double rim;

  /// Paso de la secuencia de luces; -1 = en reposo.
  final int tick;

  static const _bulbs = 20;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final center = Offset(r, r);
    // Sombra de la ruleta.
    canvas.drawCircle(
      center + const Offset(0, 6),
      r,
      Paint()
        ..color = Colors.black.withValues(alpha: 0.25)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
    );
    // Aro dorado.
    canvas.drawCircle(
      center,
      r,
      Paint()
        ..shader = const SweepGradient(
          colors: [
            Color(0xFFE9C46A),
            AppColors.gold,
            Color(0xFF8C6A22),
            AppColors.gold,
            Color(0xFFE9C46A),
          ],
        ).createShader(Rect.fromCircle(center: center, radius: r)),
    );
    canvas.drawCircle(
      center,
      r - rim,
      Paint()
        ..color = const Color(0xFF6B4F16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
    // Focos.
    final bulbR = rim * 0.24;
    for (var i = 0; i < _bulbs; i++) {
      final a = -pi / 2 + i * 2 * pi / _bulbs;
      final p = center + Offset(cos(a), sin(a)) * (r - rim / 2);
      final lit = tick < 0 ? true : (i + tick) % 2 == 0;
      if (lit) {
        canvas.drawCircle(
          p,
          bulbR * 2,
          Paint()
            ..color = const Color(0xFFFFF3C4).withValues(alpha: 0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 4),
        );
      }
      canvas.drawCircle(
        p,
        bulbR,
        Paint()
          ..color = lit ? const Color(0xFFFFFBEA) : const Color(0xFF9C7A2E),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _RimPainter old) =>
      old.tick != tick || old.rim != rim;
}

class _PointerPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final path = Path()
      ..moveTo(0, 0)
      ..quadraticBezierTo(w / 2, -h * 0.12, w, 0)
      ..lineTo(w / 2, h)
      ..close();
    canvas.drawShadow(path, Colors.black, 4, false);
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [AppColors.brand, AppColors.brandDark],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = AppColors.gold
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _Hub extends StatelessWidget {
  const _Hub({required this.size});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.14),
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: AppColors.cream,
        border: Border.all(color: AppColors.gold, width: 3),
        boxShadow: const [
          BoxShadow(color: Colors.black26, blurRadius: 8, offset: Offset(0, 3)),
        ],
      ),
      child: Image.asset('assets/images/logo_mark.png', fit: BoxFit.contain),
    );
  }
}
