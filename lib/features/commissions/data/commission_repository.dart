import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';
import '../domain/commissions.dart';

const kCommissionTable = 'commission_plans';

Future<void> createCommissionSchema(DatabaseExecutor db) =>
    db.execute(JsonDocumentStore.createTableSql(kCommissionTable));

class CommissionRepository {
  CommissionRepository(Database db)
    : store = JsonDocumentStore(
        db: db,
        table: kCommissionTable,
        decode: Commission.fromJson,
        encode: (c) => c.toJson(),
      );

  final JsonDocumentStore<Commission> store;

  Future<List<DocumentLoad<Commission>>> list() => store.loadAll();
  Future<DocumentLoad<Commission>> load(String id) => store.load(id);
  Future<void> save(Commission c) => store.save(c.id, c);
  Future<void> delete(String id) => store.delete(id);
}

final commissionRepositoryProvider = FutureProvider<CommissionRepository>(
  (ref) async =>
      CommissionRepository((await ref.watch(appDatabaseProvider.future)).db),
);
