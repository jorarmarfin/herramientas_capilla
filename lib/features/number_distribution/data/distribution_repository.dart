import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';
import '../domain/envelope_distribution.dart';

const kDistributionTable = 'number_distribution_state';

/// Borrador de la distribución. El resultado no se guarda: se recalcula al
/// restaurar si [calculated] es verdadero (SPEC §9).
///
/// v2: qué se reparte ([item], texto libre) y si va con numeración o solo
/// por cantidad ([mode]). En modo cantidad, [end] guarda la cantidad total
/// y [start] no se usa.
class DistributionDraft {
  const DistributionDraft({
    this.item = kDefaultDistributionItem,
    this.mode = DistributionMode.numbered,
    this.start = '1',
    this.end = '1000',
    this.names = const ['Grupo 1', 'Grupo 2', 'Grupo 3', 'Grupo 4', 'Grupo 5'],
    this.calculated = false,
  });

  final String item;
  final DistributionMode mode;
  final String start;
  final String end;
  final List<String> names;
  final bool calculated;

  Map<String, dynamic> toJson() => {
    'v': 2,
    'item': item,
    'mode': mode.name,
    'start': start,
    'end': end,
    'names': names,
    'calculated': calculated,
  };

  factory DistributionDraft.fromJson(Map<String, dynamic> json) {
    checkDocumentVersion(json, 2);
    return DistributionDraft(
      // v1 solo repartía sobres numerados.
      item: json['item'] as String? ?? kDefaultDistributionItem,
      mode: DistributionMode.values.byName(
        json['mode'] as String? ?? DistributionMode.numbered.name,
      ),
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
