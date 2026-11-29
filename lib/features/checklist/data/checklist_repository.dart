import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/utils/ids.dart';
import '../domain/checklist.dart';

Future<void> createChecklistSchema(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE checklists (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      date INTEGER,
      archived INTEGER NOT NULL DEFAULT 0,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )''');
  await db.execute('''
    CREATE TABLE checklist_items (
      id TEXT PRIMARY KEY,
      checklist_id TEXT NOT NULL REFERENCES checklists(id) ON DELETE CASCADE,
      text TEXT NOT NULL,
      notes TEXT,
      position INTEGER NOT NULL,
      done INTEGER NOT NULL DEFAULT 0
    )''');
  await db.execute(
    'CREATE INDEX checklist_items_list ON checklist_items(checklist_id)',
  );
}

class ChecklistRepository {
  ChecklistRepository(this._db, {String Function()? newIdFn})
    : _newId = newIdFn ?? newId;

  final Database _db;
  final String Function() _newId;
  int get _now => DateTime.now().millisecondsSinceEpoch;

  Future<String> create(
    String title, {
    DateTime? date,
    List<String> items = const [],
  }) async {
    final id = _newId();
    await _db.transaction((txn) async {
      await txn.insert('checklists', {
        'id': id,
        'title': title.trim(),
        'date': date?.millisecondsSinceEpoch,
        'archived': 0,
        'created_at': _now,
        'updated_at': _now,
      });
      for (var i = 0; i < items.length; i++) {
        await txn.insert('checklist_items', {
          'id': _newId(),
          'checklist_id': id,
          'text': items[i],
          'position': i,
          'done': 0,
        });
      }
    });
    return id;
  }

  Future<List<ChecklistSummary>> list() async {
    final rows = await _db.rawQuery('''
      SELECT c.id, c.title, c.date, c.archived,
             COUNT(i.id) AS total, COALESCE(SUM(i.done), 0) AS done
      FROM checklists c
      LEFT JOIN checklist_items i ON i.checklist_id = c.id
      GROUP BY c.id
      ORDER BY c.archived, c.updated_at DESC''');
    return [
      for (final r in rows)
        ChecklistSummary(
          id: r['id'] as String,
          title: r['title'] as String,
          date: r['date'] == null
              ? null
              : DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
          archived: r['archived'] == 1,
          progress: ChecklistProgress(r['done'] as int, r['total'] as int),
        ),
    ];
  }

  Future<Checklist?> load(String id, [DatabaseExecutor? exec]) async {
    final db = exec ?? _db;
    final rows = await db.query('checklists', where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return null;
    final r = rows.first;
    final items = await db.query(
      'checklist_items',
      where: 'checklist_id = ?',
      whereArgs: [id],
      orderBy: 'position',
    );
    return Checklist(
      id: id,
      title: r['title'] as String,
      date: r['date'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
      archived: r['archived'] == 1,
      items: [
        for (final i in items)
          ChecklistItem(
            id: i['id'] as String,
            text: i['text'] as String,
            notes: i['notes'] as String?,
            order: i['position'] as int,
            done: i['done'] == 1,
          ),
      ],
    );
  }

  Future<Checklist> _write(
    String id,
    Future<void> Function(Transaction txn) op,
  ) => _db.transaction((txn) async {
    await op(txn);
    await txn.update(
      'checklists',
      {'updated_at': _now},
      where: 'id = ?',
      whereArgs: [id],
    );
    return (await load(id, txn))!;
  });

  Future<Checklist> addItem(String listId, String text, {String? notes}) =>
      _write(listId, (txn) async {
        final max = Sqflite.firstIntValue(
          await txn.rawQuery(
            'SELECT COALESCE(MAX(position), -1) FROM checklist_items '
            'WHERE checklist_id = ?',
            [listId],
          ),
        )!;
        await txn.insert('checklist_items', {
          'id': _newId(),
          'checklist_id': listId,
          'text': text.trim(),
          'notes': notes,
          'position': max + 1,
          'done': 0,
        });
      });

  Future<Checklist> updateItem(String listId, ChecklistItem item) =>
      _write(listId, (txn) async {
        await txn.update(
          'checklist_items',
          {
            'text': item.text.trim(),
            'notes': (item.notes?.trim().isEmpty ?? true)
                ? null
                : item.notes!.trim(),
            'done': item.done ? 1 : 0,
          },
          where: 'id = ? AND checklist_id = ?',
          whereArgs: [item.id, listId],
        );
      });

  Future<Checklist> deleteItem(String listId, String itemId) =>
      _write(listId, (txn) async {
        await txn.delete(
          'checklist_items',
          where: 'id = ? AND checklist_id = ?',
          whereArgs: [itemId, listId],
        );
      });

  /// Reinserta una tarea borrada (deshacer) en su posición original.
  Future<Checklist> restoreItem(String listId, ChecklistItem item) =>
      _write(listId, (txn) async {
        await txn.rawUpdate(
          'UPDATE checklist_items SET position = position + 1 '
          'WHERE checklist_id = ? AND position >= ?',
          [listId, item.order],
        );
        await txn.insert('checklist_items', {
          'id': item.id,
          'checklist_id': listId,
          'text': item.text,
          'notes': item.notes,
          'position': item.order,
          'done': item.done ? 1 : 0,
        });
      });

  /// Guarda un nuevo orden completo de tareas.
  Future<Checklist> reorder(String listId, List<String> orderedIds) =>
      _write(listId, (txn) async {
        for (var i = 0; i < orderedIds.length; i++) {
          await txn.update(
            'checklist_items',
            {'position': i},
            where: 'id = ? AND checklist_id = ?',
            whereArgs: [orderedIds[i], listId],
          );
        }
      });

  Future<Checklist> updateInfo(
    String id, {
    String? title,
    DateTime? Function()? date,
    bool? archived,
  }) => _write(id, (txn) async {
    await txn.update(
      'checklists',
      {
        'title': ?title?.trim(),
        if (date != null) 'date': date()?.millisecondsSinceEpoch,
        if (archived != null) 'archived': archived ? 1 : 0,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
  });

  /// Copia como plantilla: IDs nuevos y todas las tareas pendientes.
  Future<String> duplicate(String id) async {
    final source = (await load(id))!;
    return create(
      '${source.title} (copia)',
      date: source.date,
      items: const [],
    ).then((newListId) async {
      await _db.transaction((txn) async {
        for (final i in source.items) {
          await txn.insert('checklist_items', {
            'id': _newId(),
            'checklist_id': newListId,
            'text': i.text,
            'notes': i.notes,
            'position': i.order,
            'done': 0,
          });
        }
      });
      return newListId;
    });
  }

  Future<void> delete(String id) =>
      _db.delete('checklists', where: 'id = ?', whereArgs: [id]);
}

final checklistRepositoryProvider = FutureProvider<ChecklistRepository>(
  (ref) async =>
      ChecklistRepository((await ref.watch(appDatabaseProvider.future)).db),
);
