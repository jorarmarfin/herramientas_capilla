import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';

const kDistributionTable = 'number_distribution_state';

/// Borrador de la distribución. El resultado no se guarda: se recalcula al
/// restaurar si [calculated] es verdadero (SPEC §9).
class DistributionDraft {
  const DistributionDraft({
    this.start = '1',
    this.end = '1000',
    this.names = const ['Grupo 1', 'Grupo 2', 'Grupo 3', 'Grupo 4', 'Grupo 5'],
    this.calculated = false,
  });

  final String start;
  final String end;
  final List<String> names;
  final bool calculated;

  Map<String, dynamic> toJson() => {
    'v': 1,
    'start': start,
    'end': end,
    'names': names,
    'calculated': calculated,
  };

  factory DistributionDraft.fromJson(Map<String, dynamic> json) {
    checkDocumentVersion(json, 1);
    return DistributionDraft(
      start: json['start'] as String,
      end: json['end'] as String,
      names: (json['names'] as List).cast<String>(),
      calculated: json['calculated'] as bool,
    );
  }
}

Future<void> createDistributionSchema(DatabaseExecutor db) =>
    db.execute(JsonDocumentStore.createTableSql(kDistributionTable));

class DistributionRepository {
  DistributionRepository(Database db)
    : _store = JsonDocumentStore(
        db: db,
        table: kDistributionTable,
        decode: DistributionDraft.fromJson,
        encode: (d) => d.toJson(),
      );

  final JsonDocumentStore<DistributionDraft> _store;
  static const _id = 'current';

  Future<DocumentLoad<DistributionDraft>> load() => _store.load(_id);
  Future<void> save(DistributionDraft draft) => _store.save(_id, draft);
  Future<void> reset() => _store.delete(_id);
}

final distributionRepositoryProvider = FutureProvider<DistributionRepository>(
  (ref) async =>
      DistributionRepository((await ref.watch(appDatabaseProvider.future)).db),
);
