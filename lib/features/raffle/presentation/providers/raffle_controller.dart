import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/ids.dart';
import '../../data/raffle_repository.dart';
import '../../domain/raffle.dart';

final raffleEngineProvider = Provider<RaffleEngine>((ref) => RaffleEngine());

/// Todos los sorteos guardados (más recientes primero).
final raffleListProvider = FutureProvider<List<DocumentLoad<RaffleSession>>>(
  (ref) async => (await ref.watch(raffleRepositoryProvider.future)).list(),
);

typedef CreateRaffle = Future<String> Function(
  String title, {
  RaffleKind kind,
  List<String> participants,
});

/// Crea un sorteo en borrador con nombre (y, si es de grupos, con los
/// grupos elegidos como participantes) y devuelve su id.
final createRaffleProvider = Provider<CreateRaffle>(
  (ref) => (title, {kind = RaffleKind.free, participants = const []}) async {
    final error = validateRaffleTitle(title);
    if (error != null) throw ArgumentError(error);
    final now = ref.read(clockProvider)();
    var session = RaffleSession.empty(newId(), now, title: title, kind: kind);
    if (participants.isNotEmpty) {
      session = ref
          .read(raffleEngineProvider)
          .addParticipants(session, participants, now)
          .session;
    }
    await (await ref.read(raffleRepositoryProvider.future)).save(session);
    ref.invalidate(raffleListProvider);
    return session.id;
  },
);

class RaffleViewState {
  const RaffleViewState({this.session, this.corrupt = false});
  final RaffleSession? session;
  final bool corrupt;

  /// El sorteo no existe (p. ej. se borró).
  bool get missing => session == null && !corrupt;
}

/// Estado de un sorteo. Toda operación persiste el snapshot completo ANTES
/// de publicar el nuevo estado; si el guardado falla, se conserva el estado
/// anterior y la excepción llega a la UI para ofrecer reintento.
class RaffleController extends AsyncNotifier<RaffleViewState> {
  RaffleController(this.raffleId);

  final String raffleId;
  bool _busy = false;

  /// Hay una operación en curso (evita extracciones concurrentes).
  bool get isBusy => _busy;

  RaffleEngine get _engine => ref.read(raffleEngineProvider);
  DateTime _now() => ref.read(clockProvider)();

  @override
  Future<RaffleViewState> build() async {
    final repo = await ref.watch(raffleRepositoryProvider.future);
    return switch (await repo.load(raffleId)) {
      DocumentLoaded(:final value) => RaffleViewState(session: value),
      DocumentCorrupt() => const RaffleViewState(corrupt: true),
      DocumentMissing() => const RaffleViewState(),
    };
  }

  RaffleSession get _current {
    final s = state.value?.session;
    if (s == null) throw StateError('Sorteo no disponible');
    return s;
  }

  /// Serializa operaciones: si hay otra en curso, se ignora la nueva.
  Future<T?> _serialized<T>(Future<T> Function() op) async {
    if (_busy) return null;
    _busy = true;
    try {
      return await op();
    } finally {
      _busy = false;
    }
  }

  Future<void> _commit(RaffleSession next) async {
    final repo = await ref.read(raffleRepositoryProvider.future);
    await repo.save(next);
    state = AsyncData(RaffleViewState(session: next));
    ref.invalidate(raffleListProvider);
  }

  /// Cambia el nombre. Lanza [ArgumentError] si queda vacío.
  Future<void> rename(String title) async {
    final error = validateRaffleTitle(title);
    if (error != null) throw ArgumentError(error);
    await _commit(_engine.setTitle(_current, title, _now()));
  }

  Future<AddParticipantsResult> addParticipants(List<String> names) async {
    final result = _engine.addParticipants(_current, names, _now());
    if (result.added > 0) await _commit(result.session);
    return result;
  }

  Future<void> renameParticipant(String id, String name) =>
      _commit(_engine.renameParticipant(_current, id, name, _now()));

  Future<void> removeParticipant(String id) =>
      _commit(_engine.removeParticipant(_current, id, _now()));

  Future<void> restoreParticipants(RaffleSession previous) =>
      _commit(previous.copyWith(updatedAt: _now()));

  Future<void> start() =>
      _serialized(() => _commit(_engine.start(_current, _now())));

  /// Extrae el siguiente participante y devuelve el sorteado (si quedaba uno
  /// solo después, también se guarda como último). Devuelve `null` si había
  /// otra extracción en curso o no quedan pendientes.
  Future<RaffleDraw?> drawNext() => _serialized<RaffleDraw?>(() async {
    final current = _current;
    if (!current.canDraw) return null;
    final next = _engine.drawNext(current, _now());
    await _commit(next); // persistir antes de revelar
    return next.draws[current.draws.length];
  });

  Future<void> reset() =>
      _serialized(() => _commit(_engine.reset(_current, _now())));

  /// Borra este sorteo (solo tras confirmación del usuario). También sirve
  /// para descartar un sorteo dañado.
  Future<void> delete() async {
    final repo = await ref.read(raffleRepositoryProvider.future);
    await repo.delete(raffleId);
    state = const AsyncData(RaffleViewState());
    ref.invalidate(raffleListProvider);
  }
}

final raffleControllerProvider =
    AsyncNotifierProvider.family<RaffleController, RaffleViewState, String>(
      RaffleController.new,
    );
