import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';
import '../../../core/utils/ids.dart';
import '../domain/envelope_distribution.dart';

const kDistributionTable = 'number_distribution_state';

/// Nombre de una distribución sin nombre propio (la primera, o la que
/// existía antes de admitir varias).
const kDefaultDistributionTitle = 'Mi distribución';

/// Una distribución guardada. El resultado no se guarda: se recalcula al
/// abrirla si [calculated] es verdadero (SPEC §9).
///
/// - v2: qué se reparte ([item], texto libre) y el [mode]. En modo
///   cantidad, [end] guarda la cantidad total y [start] no se usa.
/// - v3: varias distribuciones con [id], [title] y [createdAt].
class DistributionDraft {
  const DistributionDraft({
    required this.id,
    required this.title,
    required this.createdAt,
    this.item = kDefaultDistributionItem,
    this.mode = DistributionMode.numbered,
    this.start = '1',
    this.end = '1000',
    this.names = const ['Grupo 1', 'Grupo 2', 'Grupo 3', 'Grupo 4', 'Grupo 5'],
    this.calculated = false,
  });

  /// Distribución nueva con valores iniciales.
  factory DistributionDraft.create({
    required String title,
    required DateTime now,
    String? id,
  }) => DistributionDraft(id: id ?? newId(), title: title, createdAt: now);

  final String id;
  final String title;
  final DateTime createdAt;
  final String item;
  final DistributionMode mode;
  final String start;
  final String end;
  final List<String> names;
  final bool calculated;

  DistributionDraft copyWith({
    String? title,
    String? item,
    DistributionMode? mode,
    String? start,
    String? end,
    List<String>? names,
    bool? calculated,
  }) => DistributionDraft(
    id: id,
    title: title ?? this.title,
    createdAt: createdAt,
    item: item ?? this.item,
    mode: mode ?? this.mode,
    start: start ?? this.start,
    end: end ?? this.end,
    names: names ?? this.names,
    calculated: calculated ?? this.calculated,
  );

  /// Valores iniciales conservando id, nombre y fecha.
  DistributionDraft resetValues() =>
      DistributionDraft(id: id, title: title, createdAt: createdAt);

  /// Resultado recalculado (o `null` si no se calculó o ya no es válido).
  List<EnvelopeAllocation>? result() {
    if (!calculated) return null;
    final numbered = mode == DistributionMode.numbered;
    final s = numbered ? int.tryParse(start.trim()) : 1;
    final e = int.tryParse(end.trim());
    final errors = validateDistribution(
      start: s,
      end: e,
      groupCount: names.length,
      names: names,
    );
    if (!errors.isValid) return null;
    return distributeEnvelopes(s!, e!, [
      for (var i = 0; i < names.length; i++)
        Group(id: 'g${i + 1}', name: names[i]),
    ]);
  }

  Map<String, dynamic> toJson() => {
    'v': 3,
    'id': id,
    'title': title,
    'createdAt': createdAt.toIso8601String(),
    'item': item,
    'mode': mode.name,
    'start': start,
    'end': end,
    'names': names,
    'calculated': calculated,
  };

  factory DistributionDraft.fromJson(Map<String, dynamic> json) {
    checkDocumentVersion(json, 3);
    return DistributionDraft(
      // Antes de v3 había una sola, guardada con id `current`.
      id: json['id'] as String? ?? 'current',
      title: json['title'] as String? ?? kDefaultDistributionTitle,
      createdAt: json['createdAt'] == null
          ? DateTime.fromMillisecondsSinceEpoch(0)
          : DateTime.parse(json['createdAt'] as String),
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

/// Valida el nombre de una distribución. `null` si es válido.
String? validateDistributionTitle(String title) {
  final t = title.trim();
  if (t.isEmpty) return 'Ponle un nombre a la distribución';
  if (t.length > 80) return 'Máximo 80 caracteres';
  return null;
}

Future<void> createDistributionSchema(DatabaseExecutor db) =>
    db.execute(JsonDocumentStore.createTableSql(kDistributionTable));

/// v14: varias distribuciones. La única que existía (id `current`) pasa a
/// guardarse con id propio y nombre [kDefaultDistributionTitle]. Si estaba
/// dañada se deja como está (se ofrece borrarla).
Future<void> migrateDistributionToMultiple(DatabaseExecutor db) async {
  final rows = await db.query(
    kDistributionTable,
    where: 'id = ?',
    whereArgs: ['current'],
  );
  if (rows.isEmpty) return;
  try {
    final json = jsonDecode(rows.first['json'] as String);
    if (json is! Map<String, dynamic>) return;
    final id = newId();
    final updatedAt = rows.first['updated_at'] as int;
    final migrated = DistributionDraft.fromJson({
      ...json,
      'id': id,
      'title': kDefaultDistributionTitle,
      'createdAt': DateTime.fromMillisecondsSinceEpoch(updatedAt)
          .toIso8601String(),
    });
    await db.update(
      kDistributionTable,
      {'id': id, 'json': jsonEncode(migrated.toJson())},
      where: 'id = ?',
      whereArgs: ['current'],
    );
  } catch (_) {
    // Documento ilegible: se deja para restablecimiento explícito.
  }
}

/// Distribuciones guardadas en el teléfono, una por documento.
class DistributionRepository {
  DistributionRepository(Database db)
    : _store = JsonDocumentStore(
        db: db,
        table: kDistributionTable,
        decode: DistributionDraft.fromJson,
        encode: (d) => d.toJson(),
      );

  final JsonDocumentStore<DistributionDraft> _store;

  /// Más recientes (últimas usadas) primero.
  Future<List<DocumentLoad<DistributionDraft>>> list() => _store.loadAll();
  Future<DocumentLoad<DistributionDraft>> load(String id) => _store.load(id);
  Future<void> save(DistributionDraft d) => _store.save(d.id, d);
  Future<void> delete(String id) => _store.delete(id);

  /// Solo para pruebas.
  Future<void> saveRaw(String id, String raw) => _store.saveRaw(id, raw);
}

final distributionRepositoryProvider = FutureProvider<DistributionRepository>(
  (ref) async =>
      DistributionRepository((await ref.watch(appDatabaseProvider.future)).db),
);
