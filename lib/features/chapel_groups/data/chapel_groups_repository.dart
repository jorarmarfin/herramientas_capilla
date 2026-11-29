import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/utils/ids.dart';
import '../domain/chapel_group.dart';

Future<void> createChapelGroupsSchema(DatabaseExecutor db) => db.execute('''
  CREATE TABLE chapel_groups (
    id TEXT PRIMARY KEY,
    name TEXT NOT NULL,
    description TEXT,
    position INTEGER NOT NULL,
    created_at INTEGER NOT NULL
  )''');

class ChapelGroupsRepository {
  ChapelGroupsRepository(this._db);
  final Database _db;

  static String? _clean(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  Future<List<ChapelGroup>> list() => _listIn(_db);

  /// Crea el grupo. Lanza [ArgumentError] si el nombre no es válido.
  Future<String> create(String name, {String? description}) async {
    return _db.transaction((txn) async {
      final existing = await _listIn(txn);
      final error = validateGroupName(name, existing);
      if (error != null) throw ArgumentError(error);
      final id = newId();
      final pos = existing.isEmpty
          ? 0
          : existing.map((g) => g.position).reduce((a, b) => a > b ? a : b) + 1;
      await txn.insert('chapel_groups', {
        'id': id,
        'name': name.trim(),
        'description': _clean(description),
        'position': pos,
        'created_at': DateTime.now().millisecondsSinceEpoch,
      });
      return id;
    });
  }

  Future<List<ChapelGroup>> _listIn(DatabaseExecutor db) async {
    final rows = await db.query('chapel_groups', orderBy: 'position, name');
    return [
      for (final r in rows)
        ChapelGroup(
          id: r['id'] as String,
          name: r['name'] as String,
          description: r['description'] as String?,
          position: r['position'] as int,
        ),
    ];
  }

  Future<void> update(String id, String name, {String? description}) async {
    await _db.transaction((txn) async {
      final error = validateGroupName(name, await _listIn(txn), editingId: id);
      if (error != null) throw ArgumentError(error);
      await txn.update(
        'chapel_groups',
        {'name': name.trim(), 'description': _clean(description)},
        where: 'id = ?',
        whereArgs: [id],
      );
    });
  }

  /// Guarda un nuevo orden completo.
  Future<void> reorder(List<String> orderedIds) => _db.transaction((txn) async {
    for (var i = 0; i < orderedIds.length; i++) {
      await txn.update(
        'chapel_groups',
        {'position': i},
        where: 'id = ?',
        whereArgs: [orderedIds[i]],
      );
    }
  });

  Future<void> delete(String id) =>
      _db.delete('chapel_groups', where: 'id = ?', whereArgs: [id]);
}

final chapelGroupsRepositoryProvider = FutureProvider<ChapelGroupsRepository>(
  (ref) async =>
      ChapelGroupsRepository((await ref.watch(appDatabaseProvider.future)).db),
);

/// Grupos de la capilla en su orden.
final chapelGroupsProvider = FutureProvider<List<ChapelGroup>>(
  (ref) async =>
      (await ref.watch(chapelGroupsRepositoryProvider.future)).list(),
);
