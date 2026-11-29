import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/checklist_repository.dart';
import '../../domain/checklist.dart';

final checklistListProvider = FutureProvider<List<ChecklistSummary>>(
  (ref) async => (await ref.watch(checklistRepositoryProvider.future)).list(),
);

class ChecklistController extends AsyncNotifier<Checklist?> {
  ChecklistController(this.listId);
  final String listId;
  Future<void> _queue = Future.value();

  @override
  Future<Checklist?> build() async =>
      (await ref.watch(checklistRepositoryProvider.future)).load(listId);

  Future<void> _enqueue(Future<Checklist?> Function(ChecklistRepository r) op) {
    final next = _queue.then((_) async {
      final repo = await ref.read(checklistRepositoryProvider.future);
      state = AsyncData(await op(repo));
      ref.invalidate(checklistListProvider);
    });
    _queue = next.catchError((_) {});
    return next;
  }

  Future<void> addItem(String text, {String? notes}) =>
      _enqueue((r) => r.addItem(listId, text, notes: notes));

  Future<void> updateItem(ChecklistItem item) =>
      _enqueue((r) => r.updateItem(listId, item));

  Future<void> toggle(ChecklistItem item) =>
      updateItem(item.copyWith(done: !item.done));

  Future<void> deleteItem(String id) {
    // Retiro inmediato de la vista (requerido por Dismissible); la base
    // confirma después y publica el estado definitivo.
    final current = state.value;
    if (current != null) {
      state = AsyncData(
        Checklist(
          id: current.id,
          title: current.title,
          date: current.date,
          archived: current.archived,
          items: current.items.where((i) => i.id != id).toList(),
        ),
      );
    }
    return _enqueue((r) => r.deleteItem(listId, id));
  }

  Future<void> restoreItem(ChecklistItem item) =>
      _enqueue((r) => r.restoreItem(listId, item));

  /// [newIndex] ya está ajustado tras retirar el elemento (onReorderItem).
  Future<void> reorder(int oldIndex, int newIndex) {
    final items = [...?state.value?.items];
    final moved = items.removeAt(oldIndex);
    items.insert(newIndex, moved);
    // Vista inmediata; la transacción confirma el orden definitivo.
    final current = state.value;
    if (current != null) {
      state = AsyncData(
        Checklist(
          id: current.id,
          title: current.title,
          date: current.date,
          archived: current.archived,
          items: [for (final (i, it) in items.indexed) it.copyWith(order: i)],
        ),
      );
    }
    return _enqueue((r) => r.reorder(listId, items.map((i) => i.id).toList()));
  }

  Future<void> updateInfo({
    String? title,
    DateTime? Function()? date,
    bool? archived,
  }) => _enqueue(
    (r) => r.updateInfo(listId, title: title, date: date, archived: archived),
  );

  Future<void> delete() => _enqueue((r) async {
    await r.delete(listId);
    return null;
  });
}

final checklistProvider =
    AsyncNotifierProvider.family<ChecklistController, Checklist?, String>(
      ChecklistController.new,
    );
