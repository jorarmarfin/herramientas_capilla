import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../data/contribution_repository.dart';
import '../../domain/contributions.dart';

final contributionListProvider =
    FutureProvider<List<DocumentLoad<ContributionPlan>>>(
      (ref) async =>
          (await ref.watch(contributionRepositoryProvider.future)).list(),
    );

class ContributionController
    extends AsyncNotifier<DocumentLoad<ContributionPlan>> {
  ContributionController(this.planId);
  final String planId;

  @override
  Future<DocumentLoad<ContributionPlan>> build() async =>
      (await ref.watch(contributionRepositoryProvider.future)).load(planId);

  ContributionPlan get plan => switch (state.value) {
    DocumentLoaded(:final value) => value,
    _ => throw StateError('Plan no disponible'),
  };

  /// Guarda y luego publica.
  Future<void> save(ContributionPlan next) async {
    final repo = await ref.read(contributionRepositoryProvider.future);
    await repo.save(next);
    state = AsyncData(DocumentLoaded(next));
    ref.invalidate(contributionListProvider);
  }

  Future<void> apply(ContributionPlan Function(ContributionPlan p) fn) =>
      save(fn(plan));
}

final contributionProvider =
    AsyncNotifierProvider.family<
      ContributionController,
      DocumentLoad<ContributionPlan>,
      String
    >(ContributionController.new);
