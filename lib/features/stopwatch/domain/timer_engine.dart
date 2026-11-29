import '../../../core/storage/json_document_store.dart';

enum TimerMode { stopwatch, countdown }

enum TimerStatus { idle, running, paused, completed }

/// Fuente de tiempo inyectable: monotónica para medir en ejecución y de
/// pared para recuperar tras un cierre de la app.
abstract interface class TimeSource {
  int monotonicMs();
  DateTime now();
}

class SystemTimeSource implements TimeSource {
  SystemTimeSource() : _sw = Stopwatch()..start();
  final Stopwatch _sw;
  @override
  int monotonicMs() => _sw.elapsedMilliseconds;
  @override
  DateTime now() => DateTime.now();
}

/// Estado persistible (SPEC §8.5).
class TimerSession {
  const TimerSession({
    this.mode = TimerMode.stopwatch,
    this.durationMs = 5 * 60 * 1000,
    this.elapsedMs = 0,
    this.status = TimerStatus.idle,
    this.startedAt,
    this.laps = const [],
  });

  final TimerMode mode;

  /// Duración de la cuenta regresiva.
  final int durationMs;

  /// Tiempo activo acumulado hasta [startedAt] (o total si no corre).
  final int elapsedMs;
  final TimerStatus status;

  /// Referencia de pared del tramo en curso (solo si corre).
  final DateTime? startedAt;

  /// Tiempo acumulado en cada vuelta.
  final List<int> laps;

  TimerSession copyWith({
    TimerMode? mode,
    int? durationMs,
    int? elapsedMs,
    TimerStatus? status,
    DateTime? Function()? startedAt,
    List<int>? laps,
  }) => TimerSession(
    mode: mode ?? this.mode,
    durationMs: durationMs ?? this.durationMs,
    elapsedMs: elapsedMs ?? this.elapsedMs,
    status: status ?? this.status,
    startedAt: startedAt != null ? startedAt() : this.startedAt,
    laps: laps ?? this.laps,
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'mode': mode.name,
    'durationMs': durationMs,
    'elapsedMs': elapsedMs,
    'status': status.name,
    'startedAt': startedAt?.millisecondsSinceEpoch,
    'laps': laps,
  };

  factory TimerSession.fromJson(Map<String, dynamic> j) {
    checkDocumentVersion(j, 1);
    final session = TimerSession(
      mode: TimerMode.values.byName(j['mode'] as String),
      durationMs: j['durationMs'] as int,
      elapsedMs: j['elapsedMs'] as int,
      status: TimerStatus.values.byName(j['status'] as String),
      startedAt: j['startedAt'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(j['startedAt'] as int),
      laps: (j['laps'] as List).cast<int>(),
    );
    if (session.durationMs < 1000 || session.elapsedMs < 0) {
      throw const FormatException('Temporizador inválido');
    }
    if (session.status == TimerStatus.running && session.startedAt == null) {
      throw const FormatException('Temporizador sin referencia temporal');
    }
    return session;
  }
}

enum RestoreWarning { clockInconsistent }

/// Lógica del cronómetro/temporizador. Nunca cuenta ticks de UI: el tiempo
/// sale del reloj monotónico mientras corre.
class TimerEngine {
  TimerEngine(this._time, [TimerSession initial = const TimerSession()])
    : _session = initial {
    if (initial.status == TimerStatus.running) {
      _anchor = _time.monotonicMs();
    }
  }

  final TimeSource _time;
  TimerSession _session;
  int? _anchor;

  TimerSession get session => _session;
  TimerStatus get status => _session.status;
  bool get isRunning => status == TimerStatus.running;

  /// Restaura tras un cierre: estima el avance desde [TimerSession.startedAt]
  /// con el reloj de pared. Si el reloj retrocedió, pausa y avisa.
  static (TimerEngine, RestoreWarning?) restore(
    TimeSource time,
    TimerSession saved,
  ) {
    if (saved.status != TimerStatus.running) {
      return (TimerEngine(time, saved), null);
    }
    final delta = time.now().difference(saved.startedAt!).inMilliseconds;
    if (delta < 0) {
      final paused = saved.copyWith(
        status: TimerStatus.paused,
        startedAt: () => null,
      );
      return (TimerEngine(time, paused), RestoreWarning.clockInconsistent);
    }
    final engine = TimerEngine(
      time,
      saved.copyWith(
        elapsedMs: saved.elapsedMs + delta,
        startedAt: () => time.now(),
      ),
    );
    engine._clampCountdown();
    return (engine, null);
  }

  int get elapsedMs {
    if (!isRunning) return _session.elapsedMs;
    final run = _time.monotonicMs() - _anchor!;
    final total = _session.elapsedMs + (run < 0 ? 0 : run);
    if (_session.mode == TimerMode.countdown && total > _session.durationMs) {
      return _session.durationMs;
    }
    return total;
  }

  /// Tiempo restante de la cuenta regresiva (nunca negativo).
  int get remainingMs {
    final r = _session.durationMs - elapsedMs;
    return r < 0 ? 0 : r;
  }

  /// Valor a mostrar según el modo.
  int get displayMs =>
      _session.mode == TimerMode.countdown ? remainingMs : elapsedMs;

  void setMode(TimerMode mode) {
    if (status != TimerStatus.idle) reset();
    _session = _session.copyWith(mode: mode, laps: const []);
  }

  /// Duración mínima de un segundo.
  void setDuration(int ms) {
    if (ms < 1000) throw ArgumentError('Mínimo un segundo');
    if (status != TimerStatus.idle) reset();
    _session = _session.copyWith(durationMs: ms);
  }

  void start() {
    if (isRunning || status == TimerStatus.completed) return;
    _anchor = _time.monotonicMs();
    _session = _session.copyWith(
      status: TimerStatus.running,
      startedAt: () => _time.now(),
    );
  }

  void pause() {
    if (!isRunning) return;
    _session = _session.copyWith(
      elapsedMs: elapsedMs,
      status: TimerStatus.paused,
      startedAt: () => null,
    );
    _anchor = null;
  }

  void reset() {
    _anchor = null;
    _session = _session.copyWith(
      elapsedMs: 0,
      status: TimerStatus.idle,
      startedAt: () => null,
      laps: const [],
    );
  }

  void lap() {
    if (!isRunning || _session.mode != TimerMode.stopwatch) return;
    _session = _session.copyWith(laps: [..._session.laps, elapsedMs]);
  }

  /// Revisa la cuenta regresiva. Devuelve `true` solo en el instante en que
  /// llega a cero (para emitir el aviso una única vez).
  bool tick() {
    if (!isRunning || _session.mode != TimerMode.countdown) return false;
    if (elapsedMs < _session.durationMs) return false;
    _clampCountdown();
    return true;
  }

  void _clampCountdown() {
    if (_session.mode != TimerMode.countdown) return;
    final total = isRunning
        ? _session.elapsedMs +
              (_anchor == null ? 0 : _time.monotonicMs() - _anchor!)
        : _session.elapsedMs;
    if (total >= _session.durationMs) {
      _anchor = null;
      _session = _session.copyWith(
        elapsedMs: _session.durationMs,
        status: TimerStatus.completed,
        startedAt: () => null,
      );
    }
  }

  /// Estado a persistir: consolida el tramo en curso con referencia «ahora».
  TimerSession snapshot() {
    if (!isRunning) return _session;
    final now = _time.now();
    _session = _session.copyWith(elapsedMs: elapsedMs, startedAt: () => now);
    _anchor = _time.monotonicMs();
    return _session;
  }
}
