import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/ids.dart';
import '../../data/commission_repository.dart';
import '../../domain/commissions.dart';

final commissionListProvider = FutureProvider<List<DocumentLoad<Commission>>>(
  (ref) async => (await ref.watch(commissionRepositoryProvider.future)).list(),
);

/// Comisión abierta: cada cambio se guarda y luego se publica.
class CommissionController extends AsyncNotifier<DocumentLoad<Commission>> {
  CommissionController(this.commissionId);
  final String commissionId;

  @override
  Future<DocumentLoad<Commission>> build() async =>
      (await ref.watch(commissionRepositoryProvider.future)).load(commissionId);

  Commission get commission => switch (state.value) {
    DocumentLoaded(:final value) => value,
    _ => throw StateError('Comisión no disponible'),
  };

  Future<void> save(Commission next) async {
    final repo = await ref.read(commissionRepositoryProvider.future);
    await repo.save(next);
    state = AsyncData(DocumentLoaded(next));
    ref.invalidate(commissionListProvider);
  }

  Future<void> change(Commission Function(Commission c) fn) =>
      save(fn(commission));

  Future<void> addArea(String name) => change(
    (c) => c.copyWith(
      areas: [
        ...c.areas,
        CommissionArea(id: newId(), name: name.trim()),
      ],
    ),
  );

  Future<void> updateArea(CommissionArea area) => change(
    (c) => c.copyWith(
      areas: [for (final a in c.areas) a.id == area.id ? area : a],
    ),
  );

  Future<void> removeArea(String id) => change(
    (c) => c.copyWith(areas: c.areas.where((a) => a.id != id).toList()),
  );

  Future<void> restoreArea(CommissionArea area, int index) => change((c) {
    final list = [...c.areas]..insert(index.clamp(0, c.areas.length), area);
    return c.copyWith(areas: list);
  });

  Future<void> assignInOrderWith(List<String> groupIds) =>
      change((c) => c.copyWith(areas: assignInOrder(c.areas, groupIds)));

  Future<void> rotate() =>
      change((c) => c.copyWith(areas: rotateGroups(c.areas)));

  Future<void> resetProgress() => change(
    (c) =>
        c.copyWith(areas: [for (final a in c.areas) a.copyWith(done: false)]),
  );

  Future<void> delete() async {
    final repo = await ref.read(commissionRepositoryProvider.future);
    await repo.delete(commissionId);
    state = const AsyncData(DocumentMissing());
    ref.invalidate(commissionListProvider);
  }
}

final commissionProvider =
    AsyncNotifierProvider.family<
      CommissionController,
      DocumentLoad<Commission>,
      String
    >(CommissionController.new);
