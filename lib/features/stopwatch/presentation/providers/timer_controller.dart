import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../data/timer_repository.dart';
import '../../domain/timer_engine.dart';

class TimerViewState {
  const TimerViewState({
    required this.session,
    required this.displayMs,
    this.warning,
    this.corrupt = false,
    this.alertEnabled = true,
    this.alertSeq = 0,
  });

  final TimerSession session;
  final int displayMs;
  final RestoreWarning? warning;
  final bool corrupt;
  final bool alertEnabled;

  /// Se incrementa cada vez que la cuenta regresiva llega a cero en primer
  /// plano; la UI emite el aviso al ver un cambio.
  final int alertSeq;

  TimerViewState copyWith({
    TimerSession? session,
    int? displayMs,
    RestoreWarning? Function()? warning,
    bool? alertEnabled,
    int? alertSeq,
  }) => TimerViewState(
    session: session ?? this.session,
    displayMs: displayMs ?? this.displayMs,
    warning: warning != null ? warning() : this.warning,
    corrupt: corrupt,
    alertEnabled: alertEnabled ?? this.alertEnabled,
    alertSeq: alertSeq ?? this.alertSeq,
  );
}

/// Controlador global (sobrevive a la navegación). Refresca la UI con un
/// temporizador visual, pero el tiempo siempre lo calcula [TimerEngine].
class TimerController extends AsyncNotifier<TimerViewState> {
  late TimerEngine _engine;
  Timer? _ticker;
  AppLifecycleListener? _lifecycle;

  @override
  Future<TimerViewState> build() async {
    final repo = await ref.watch(timerRepositoryProvider.future);
    final time = ref.watch(timeSourceProvider);
    ref.onDispose(() {
      _ticker?.cancel();
      _lifecycle?.dispose();
      _lifecycle = null;
    });
    _lifecycle ??= AppLifecycleListener(
      onHide: _persist,
      onPause: _persist,
      onResume: _resync,
    );
    final alert = await repo.alertEnabled();
    switch (await repo.load()) {
      case DocumentCorrupt():
        _engine = TimerEngine(time);
        return TimerViewState(
          session: _engine.session,
          displayMs: 0,
          corrupt: true,
          alertEnabled: alert,
        );
      case DocumentLoaded(:final value):
        final (engine, warning) = TimerEngine.restore(time, value);
        _engine = engine;
        _syncTicker();
        if (warning != null) await repo.save(engine.session);
        return TimerViewState(
          session: engine.session,
          displayMs: engine.displayMs,
          warning: warning,
          alertEnabled: alert,
        );
      case DocumentMissing():
        _engine = TimerEngine(time);
        return TimerViewState(
          session: _engine.session,
          displayMs: _engine.displayMs,
          alertEnabled: alert,
        );
    }
  }

  TimerViewState get _state => state.requireValue;

  void _publish({bool alert = false}) {
    state = AsyncData(
      _state.copyWith(
        session: _engine.session,
        displayMs: _engine.displayMs,
        alertSeq: alert ? _state.alertSeq + 1 : null,
      ),
    );
  }

  void _syncTicker() {
    _ticker?.cancel();
    if (_engine.isRunning) {
      _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
        final finished = _engine.tick();
        _publish(alert: finished);
        if (finished) {
          _syncTicker();
          _persist();
        }
      });
    }
  }

  Future<void> _persist() async {
    if (!state.hasValue || _state.corrupt) return;
    final repo = await ref.read(timerRepositoryProvider.future);
    await repo.save(_engine.snapshot());
  }

  /// Al volver al primer plano se re-sincroniza con el reloj de pared, por
  /// si el reloj monotónico se detuvo durante la suspensión.
  Future<void> _resync() async {
    if (!state.hasValue || !_engine.isRunning) return;
    final saved = _engine.snapshot();
    final time = ref.read(timeSourceProvider);
    final (engine, warning) = TimerEngine.restore(time, saved);
    _engine = engine;
    _syncTicker();
    state = AsyncData(
      _state.copyWith(
        session: engine.session,
        displayMs: engine.displayMs,
        warning: () => warning,
      ),
    );
  }

  Future<void> _apply(void Function(TimerEngine e) op) async {
    op(_engine);
    _syncTicker();
    _publish();
    await _persist();
  }

  Future<void> start() => _apply((e) => e.start());
  Future<void> pause() => _apply((e) => e.pause());
  Future<void> reset() => _apply((e) => e.reset());
  Future<void> lap() => _apply((e) => e.lap());
  Future<void> setMode(TimerMode m) => _apply((e) => e.setMode(m));
  Future<void> setDuration(int ms) => _apply((e) => e.setDuration(ms));

  void dismissWarning() =>
      state = AsyncData(_state.copyWith(warning: () => null));

  Future<void> setAlertEnabled(bool v) async {
    final repo = await ref.read(timerRepositoryProvider.future);
    await repo.setAlertEnabled(v);
    state = AsyncData(_state.copyWith(alertEnabled: v));
  }

  Future<void> discardCorrupt() async {
    final repo = await ref.read(timerRepositoryProvider.future);
    await repo.reset();
    ref.invalidateSelf();
  }
}

final timerControllerProvider =
    AsyncNotifierProvider<TimerController, TimerViewState>(TimerController.new);
