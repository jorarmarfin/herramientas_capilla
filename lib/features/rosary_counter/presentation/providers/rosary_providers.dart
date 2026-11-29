import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/rosary_repository.dart';
import '../../domain/rosary.dart';

final rosaryListProvider = FutureProvider<List<CampaignSummary>>(
  (ref) async => (await ref.watch(rosaryRepositoryProvider.future)).list(),
);

class RosaryCampaignController extends AsyncNotifier<RosaryCampaign?> {
  RosaryCampaignController(this.campaignId);
  final String campaignId;
  Future<void> _queue = Future.value();

  @override
  Future<RosaryCampaign?> build() async =>
      (await ref.watch(rosaryRepositoryProvider.future)).load(campaignId);

  Future<void> run(Future<RosaryCampaign?> Function(RosaryRepository r) op) {
    final next = _queue.then((_) async {
      final repo = await ref.read(rosaryRepositoryProvider.future);
      state = AsyncData(await op(repo));
      ref.invalidate(rosaryListProvider);
    });
    _queue = next.catchError((_) {});
    return next;
  }

  Future<void> add(int quantity, {DateTime? date, String? group}) => run(
    (r) => r.addEntry(
      campaignId,
      date: date ?? DateTime.now(),
      groupName: group,
      quantity: quantity,
    ),
  );

  Future<void> delete() => run((r) async {
    await r.delete(campaignId);
    return null;
  });
}

final rosaryCampaignProvider =
    AsyncNotifierProvider.family<
      RosaryCampaignController,
      RosaryCampaign?,
      String
    >(RosaryCampaignController.new);
