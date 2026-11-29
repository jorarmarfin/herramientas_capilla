import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/ids.dart';
import '../../data/shift_plan_repository.dart';
import '../../domain/service_shifts.dart';

final shiftPlanListProvider = FutureProvider<List<DocumentLoad<ShiftPlan>>>(
  (ref) async => (await ref.watch(shiftPlanRepositoryProvider.future)).list(),
);

/// Plan abierto: cada cambio se guarda y luego se publica.
class ShiftPlanController extends AsyncNotifier<DocumentLoad<ShiftPlan>> {
  ShiftPlanController(this.planId);
  final String planId;

  @override
  Future<DocumentLoad<ShiftPlan>> build() async =>
      (await ref.watch(shiftPlanRepositoryProvider.future)).load(planId);

  ShiftPlan get plan => switch (state.value) {
    DocumentLoaded(:final value) => value,
    _ => throw StateError('Plan no disponible'),
  };

  Future<void> save(ShiftPlan next) async {
    final repo = await ref.read(shiftPlanRepositoryProvider.future);
    await repo.save(next);
    state = AsyncData(DocumentLoaded(next));
    ref.invalidate(shiftPlanListProvider);
  }

  Future<void> change(ShiftPlan Function(ShiftPlan p) fn) => save(fn(plan));

  Future<void> addParticipant(String name) => change(
    (p) => p.copyWith(
      participants: [
        ...p.participants,
        ShiftParticipant(id: newId(), name: name.trim()),
      ],
    ),
  );

  /// Agrega varios participantes (omite nombres repetidos).
  Future<int> addParticipants(List<String> names) async {
    var added = 0;
    await change((p) {
      final list = [...p.participants];
      for (final n in names) {
        if (validateShiftParticipantName(n, list) == null) {
          list.add(ShiftParticipant(id: newId(), name: n.trim()));
          added++;
        }
      }
      return p.copyWith(participants: list);
    });
    return added;
  }

  /// Quita al participante de turnos no cumplidos ni bloqueados. Lanza
  /// [AssignmentError] si figura en turnos cumplidos o bloqueados.
  Future<void> removeParticipant(String id) => change((p) {
    final fixed = p.shifts.where(
      (s) => s.isFixed && s.assignments.contains(id),
    );
    if (fixed.isNotEmpty) {
      throw const AssignmentError(
        'Tiene turnos cumplidos o bloqueados. Edítalos primero.',
      );
    }
    return p.copyWith(
      participants: p.participants.where((x) => x.id != id).toList(),
      shifts: [
        for (final s in p.shifts)
          s.copyWith(assignments: s.assignments.where((a) => a != id).toList()),
      ],
    );
  });

  Future<void> upsertShift(Shift shift) => change((p) {
    final exists = p.shifts.any((s) => s.id == shift.id);
    return p.copyWith(
      shifts: exists
          ? [for (final s in p.shifts) s.id == shift.id ? shift : s]
          : [...p.shifts, shift],
    );
  });

  Future<void> addShifts(List<Shift> shifts) =>
      change((p) => p.copyWith(shifts: [...p.shifts, ...shifts]));

  Future<void> removeShift(String id) => change(
    (p) => p.copyWith(shifts: p.shifts.where((s) => s.id != id).toList()),
  );

  Future<void> regenerate() => change(autoAssign);

  Future<void> rename(String title) =>
      change((p) => p.copyWith(title: title.trim()));
}

final shiftPlanProvider =
    AsyncNotifierProvider.family<
      ShiftPlanController,
      DocumentLoad<ShiftPlan>,
      String
    >(ShiftPlanController.new);
