import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';
import '../domain/contributions.dart';

const kContributionTable = 'contribution_plans';

Future<void> createContributionSchema(DatabaseExecutor db) =>
    db.execute(JsonDocumentStore.createTableSql(kContributionTable));

/// Cada plan es un documento; cada abono reescribe el plan en una sola
/// sentencia (atómica).
class ContributionRepository {
  ContributionRepository(Database db)
    : store = JsonDocumentStore(
        db: db,
        table: kContributionTable,
        decode: ContributionPlan.fromJson,
        encode: (p) => p.toJson(),
      );

  final JsonDocumentStore<ContributionPlan> store;

  Future<List<DocumentLoad<ContributionPlan>>> list() => store.loadAll();
  Future<DocumentLoad<ContributionPlan>> load(String id) => store.load(id);
  Future<void> save(ContributionPlan p) => store.save(p.id, p);
  Future<void> delete(String id) => store.delete(id);
}

final contributionRepositoryProvider = FutureProvider<ContributionRepository>(
  (ref) async =>
      ContributionRepository((await ref.watch(appDatabaseProvider.future)).db),
);
