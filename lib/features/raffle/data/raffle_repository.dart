import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';
import '../domain/raffle.dart';

const kRaffleTable = 'raffle_sessions';

/// v2: tabla de documentos (en v1.0 guardaba una sola sesión con id
/// `current`).
Future<void> createRaffleSchema(DatabaseExecutor db) =>
    db.execute(JsonDocumentStore.createTableSql(kRaffleTable));

/// v11: varios sorteos. La sesión antigua `current` pasa a guardarse con su
/// propio id para aparecer en la lista. Si estaba dañada se conserva como
/// está (la lista la muestra como dañada y permite borrarla).
Future<void> migrateRaffleToMultiple(DatabaseExecutor db) async {
  final rows = await db.query(
    kRaffleTable,
    where: 'id = ?',
    whereArgs: ['current'],
  );
  if (rows.isEmpty) return;
  try {
    final json = jsonDecode(rows.first['json'] as String);
    final id = (json as Map<String, dynamic>)['id'] as String;
    await db.update(
      kRaffleTable,
      {'id': id},
      where: 'id = ?',
      whereArgs: ['current'],
    );
  } catch (_) {
    // Documento ilegible: se deja para restablecimiento explícito.
  }
}

/// Sorteos guardados en el teléfono, cada uno como un documento completo
/// (snapshot) escrito en una sola sentencia atómica.
class RaffleRepository {
  RaffleRepository(Database db)
    : _store = JsonDocumentStore(
        db: db,
        table: kRaffleTable,
        decode: RaffleSession.fromJson,
        encode: (s) => s.toJson(),
      );

  final JsonDocumentStore<RaffleSession> _store;

  /// Más recientes primero.
  Future<List<DocumentLoad<RaffleSession>>> list() => _store.loadAll();
  Future<DocumentLoad<RaffleSession>> load(String id) => _store.load(id);
  Future<void> save(RaffleSession s) => _store.save(s.id, s);
  Future<void> delete(String id) => _store.delete(id);

  /// Solo para pruebas de corrupción.
  Future<void> saveRaw(String id, String raw) => _store.saveRaw(id, raw);
}

final raffleRepositoryProvider = FutureProvider<RaffleRepository>(
  (ref) async =>
      RaffleRepository((await ref.watch(appDatabaseProvider.future)).db),
);
