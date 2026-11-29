import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/attendance_repository.dart';
import '../../domain/attendance.dart';

final attendanceListProvider = FutureProvider<List<AttendanceSummary>>(
  (ref) async => (await ref.watch(attendanceRepositoryProvider.future)).list(),
);

/// Sesión abierta. Las operaciones se encadenan en orden (no se pierden
/// toques rápidos) y el estado se publica tras confirmar la escritura.
class AttendanceSessionController extends AsyncNotifier<AttendanceSession?> {
  AttendanceSessionController(this.sessionId);

  final String sessionId;
  Future<void> _queue = Future.value();

  @override
  Future<AttendanceSession?> build() async =>
      (await ref.watch(attendanceRepositoryProvider.future)).load(sessionId);

  Future<AttendanceRepository> get _repo =>
      ref.read(attendanceRepositoryProvider.future);

  Future<void> _enqueue(
    Future<AttendanceSession?> Function(AttendanceRepository r) op,
  ) {
    final next = _queue.then((_) async {
      final updated = await op(await _repo);
      state = AsyncData(updated);
      ref.invalidate(attendanceListProvider);
    });
    // La cola sigue viva aunque una operación falle.
    _queue = next.catchError((_) {});
    return next;
  }

  Future<void> add(String categoryId, int delta) =>
      _enqueue((r) => r.applyDelta(sessionId, categoryId, delta));

  Future<void> undo() => _enqueue((r) => r.undoLast(sessionId));

  Future<void> setStatus(AttendanceStatus status) =>
      _enqueue((r) => r.setStatus(sessionId, status));

  Future<void> reset() => _enqueue((r) => r.reset(sessionId));

  Future<void> updateInfo(String title, DateTime date) =>
      _enqueue((r) => r.updateInfo(sessionId, title: title, date: date));

  Future<void> delete() => _enqueue((r) async {
    await r.delete(sessionId);
    return null;
  });
}

final attendanceSessionProvider =
    AsyncNotifierProvider.family<
      AttendanceSessionController,
      AttendanceSession?,
      String
    >(AttendanceSessionController.new);
