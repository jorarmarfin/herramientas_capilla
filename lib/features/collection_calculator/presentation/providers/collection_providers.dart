import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/collection_repository.dart';
import '../../domain/collection.dart';

final collectionListProvider = FutureProvider<List<CollectionSummary>>(
  (ref) async => (await ref.watch(collectionRepositoryProvider.future)).list(),
);

final denominationsProvider = FutureProvider<List<Denomination>>(
  (ref) => ref.watch(denominationConfigProvider).all(),
);

class CollectionController extends AsyncNotifier<CollectionSession?> {
  CollectionController(this.sessionId);
  final String sessionId;
  Future<void> _queue = Future.value();

  @override
  Future<CollectionSession?> build() async =>
      (await ref.watch(collectionRepositoryProvider.future)).load(sessionId);

  Future<void> _enqueue(
    Future<CollectionSession?> Function(CollectionRepository r) op,
  ) {
    final next = _queue.then((_) async {
      final repo = await ref.read(collectionRepositoryProvider.future);
      state = AsyncData(await op(repo));
      ref.invalidate(collectionListProvider);
    });
    _queue = next.catchError((_) {});
    return next;
  }

  Future<void> setQuantity(Denomination d, int q) =>
      _enqueue((r) => r.setQuantity(sessionId, d, q));

  Future<void> setTransfer(int cents) =>
      _enqueue((r) => r.update(sessionId, transferCents: cents));

  Future<void> setStatus(CollectionStatus s) =>
      _enqueue((r) => r.update(sessionId, status: s));

  Future<void> updateInfo(String title, DateTime date) =>
      _enqueue((r) => r.update(sessionId, title: title, date: date));

  Future<void> delete() => _enqueue((r) async {
    await r.delete(sessionId);
    return null;
  });
}

final collectionProvider =
    AsyncNotifierProvider.family<
      CollectionController,
      CollectionSession?,
      String
    >(CollectionController.new);
