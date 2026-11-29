import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/stopwatch/domain/timer_engine.dart';

/// Reloj controlable: monotónico y de pared avanzan juntos salvo que la
/// prueba los desincronice.
class FakeTime implements TimeSource {
  int mono = 0;
  DateTime wall = DateTime(2026, 11, 28, 10);

  void advance(int ms) {
    mono += ms;
    wall = wall.add(Duration(milliseconds: ms));
  }

  @override
  int monotonicMs() => mono;
  @override
  DateTime now() => wall;
}

void main() {
  late FakeTime t;
  setUp(() => t = FakeTime());

  test('pausar conserva el tiempo; reanudar suma solo tiempo activo', () {
    final e = TimerEngine(t)..start();
    t.advance(3000);
    e.pause();
    expect(e.elapsedMs, 3000);
    t.advance(10000); // en pausa: no cuenta
    expect(e.elapsedMs, 3000);
    e.start();
    t.advance(2000);
    expect(e.elapsedMs, 5000);
  });

  test('vueltas en modo cronómetro', () {
    final e = TimerEngine(t)..start();
    t.advance(1500);
    e.lap();
    t.advance(1000);
    e.lap();
    expect(e.session.laps, [1500, 2500]);
  });

  test('temporizador de 5 segundos termina en cero y avisa una vez', () {
    final e = TimerEngine(t)
      ..setMode(TimerMode.countdown)
      ..setDuration(5000)
      ..start();
    t.advance(4900);
    expect(e.tick(), isFalse);
    expect(e.remainingMs, 100);
    t.advance(300);
    expect(e.remainingMs, 0); // limitado a cero
    expect(e.tick(), isTrue);
    expect(e.status, TimerStatus.completed);
    t.advance(1000);
    expect(e.tick(), isFalse); // el aviso no se repite
    expect(e.remainingMs, 0);
  });

  test('duración mínima de un segundo', () {
    final e = TimerEngine(t);
    expect(() => e.setDuration(999), throwsArgumentError);
  });

  test('restauración tras cierre estima el tiempo transcurrido', () {
    final e = TimerEngine(t)..start();
    t.advance(2000);
    final saved = TimerSession.fromJson(
      jsonDecode(jsonEncode(e.snapshot().toJson())) as Map<String, dynamic>,
    );
    // App cerrada 60 s: el monotónico de un nuevo proceso empieza de cero.
    t.wall = t.wall.add(const Duration(seconds: 60));
    t.mono = 0;
    final (restored, warning) = TimerEngine.restore(t, saved);
    expect(warning, isNull);
    expect(restored.elapsedMs, 62000);
    expect(restored.isRunning, isTrue);
    t.advance(1000);
    expect(restored.elapsedMs, 63000);
  });

  test('un intervalo en pausa no se cuenta dos veces al restaurar', () {
    final e = TimerEngine(t)..start();
    t.advance(2000);
    e.pause();
    final saved = e.snapshot();
    t.wall = t.wall.add(const Duration(hours: 1));
    final (restored, _) = TimerEngine.restore(t, saved);
    expect(restored.elapsedMs, 2000);
    expect(restored.status, TimerStatus.paused);
  });

  test('reloj que retrocede: avisa y pausa sin inventar tiempo', () {
    final e = TimerEngine(t)..start();
    t.advance(5000);
    final saved = e.snapshot();
    t.wall = t.wall.subtract(const Duration(minutes: 10));
    final (restored, warning) = TimerEngine.restore(t, saved);
    expect(warning, RestoreWarning.clockInconsistent);
    expect(restored.status, TimerStatus.paused);
    expect(restored.elapsedMs, 5000);
  });

  test('cuenta regresiva vencida mientras la app estaba cerrada', () {
    final e = TimerEngine(t)
      ..setMode(TimerMode.countdown)
      ..setDuration(10000)
      ..start();
    t.advance(1000);
    final saved = e.snapshot();
    t.wall = t.wall.add(const Duration(minutes: 5));
    final (restored, _) = TimerEngine.restore(t, saved);
    expect(restored.status, TimerStatus.completed);
    expect(restored.remainingMs, 0);
  });

  test('JSON inválido → FormatException', () {
    expect(
      () => TimerSession.fromJson({'v': 1, 'mode': 'stopwatch'}),
      throwsA(anything),
    );
    expect(
      () => TimerSession.fromJson({...const TimerSession().toJson(), 'v': 7}),
      throwsFormatException,
    );
  });
}
