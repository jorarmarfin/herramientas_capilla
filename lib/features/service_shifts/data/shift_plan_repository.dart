import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';
import '../domain/service_shifts.dart';

const kShiftPlansTable = 'service_shift_plans';

Future<void> createShiftPlansSchema(DatabaseExecutor db) =>
    db.execute(JsonDocumentStore.createTableSql(kShiftPlansTable));

class ShiftPlanRepository {
  ShiftPlanRepository(Database db)
    : store = JsonDocumentStore(
        db: db,
        table: kShiftPlansTable,
        decode: ShiftPlan.fromJson,
        encode: (p) => p.toJson(),
      );

  final JsonDocumentStore<ShiftPlan> store;

  Future<List<DocumentLoad<ShiftPlan>>> list() => store.loadAll();
  Future<DocumentLoad<ShiftPlan>> load(String id) => store.load(id);
  Future<void> save(ShiftPlan plan) => store.save(plan.id, plan);
  Future<void> delete(String id) => store.delete(id);
}

final shiftPlanRepositoryProvider = FutureProvider<ShiftPlanRepository>(
  (ref) async =>
      ShiftPlanRepository((await ref.watch(appDatabaseProvider.future)).db),
);
