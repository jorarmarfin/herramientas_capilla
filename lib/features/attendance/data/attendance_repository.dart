import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/utils/ids.dart';
import '../domain/attendance.dart';

Future<void> createAttendanceSchema(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE attendance_sessions (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      date INTEGER NOT NULL,
      status TEXT NOT NULL,
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )''');
  await db.execute('''
    CREATE TABLE attendance_categories (
      id TEXT PRIMARY KEY,
      session_id TEXT NOT NULL
        REFERENCES attendance_sessions(id) ON DELETE CASCADE,
      name TEXT NOT NULL,
      position INTEGER NOT NULL,
      count INTEGER NOT NULL DEFAULT 0 CHECK (count >= 0)
    )''');
  await db.execute('''
    CREATE TABLE attendance_operations (
      id INTEGER PRIMARY KEY AUTOINCREMENT,
      session_id TEXT NOT NULL
        REFERENCES attendance_sessions(id) ON DELETE CASCADE,
      category_id TEXT NOT NULL
        REFERENCES attendance_categories(id) ON DELETE CASCADE,
      delta INTEGER NOT NULL,
      created_at INTEGER NOT NULL
    )''');
  await db.execute(
    'CREATE INDEX attendance_ops_session ON attendance_operations(session_id)',
  );
}

class AttendanceRepository {
  AttendanceRepository(this._db, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final Database _db;
  final DateTime Function() _clock;

  int get _now => _clock().millisecondsSinceEpoch;

  Future<String> create({
    required String title,
    required DateTime date,
    List<String> categoryNames = const [],
  }) async {
    final id = newId();
    final names = normalizeCategoryNames(categoryNames);
    await _db.transaction((txn) async {
      await txn.insert('attendance_sessions', {
        'id': id,
        'title': title.trim(),
        'date': date.millisecondsSinceEpoch,
        'status': AttendanceStatus.active.name,
        'created_at': _now,
        'updated_at': _now,
      });
      final list = names.isEmpty ? [kGeneralCategory] : names;
      for (var i = 0; i < list.length; i++) {
        await txn.insert('attendance_categories', {
          'id': newId(),
          'session_id': id,
          'name': list[i],
          'position': i,
          'count': 0,
        });
      }
    });
    return id;
  }

  Future<List<AttendanceSummary>> list() async {
    final rows = await _db.rawQuery('''
      SELECT s.id, s.title, s.date, s.status,
             COALESCE(SUM(c.count), 0) AS total
      FROM attendance_sessions s
      LEFT JOIN attendance_categories c ON c.session_id = s.id
      GROUP BY s.id
      ORDER BY s.date DESC''');
    return [
      for (final r in rows)
        AttendanceSummary(
          id: r['id'] as String,
          title: r['title'] as String,
          date: DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
          status: _status(r['status']),
          total: r['total'] as int,
        ),
    ];
  }

  static AttendanceStatus _status(Object? raw) => AttendanceStatus.values
      .firstWhere((s) => s.name == raw, orElse: () => AttendanceStatus.paused);

  Future<AttendanceSession?> load(String id, [DatabaseExecutor? exec]) async {
    final db = exec ?? _db;
    final rows = await db.query(
      'attendance_sessions',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    final cats = await db.query(
      'attendance_categories',
      where: 'session_id = ?',
      whereArgs: [id],
      orderBy: 'position',
    );
    final ops = Sqflite.firstIntValue(
      await db.rawQuery(
        'SELECT COUNT(*) FROM attendance_operations WHERE session_id = ?',
        [id],
      ),
    );
    return AttendanceSession(
      id: id,
      title: r['title'] as String,
      date: DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
      status: _status(r['status']),
      operationCount: ops ?? 0,
      categories: [
        for (final c in cats)
          AttendanceCategory(
            id: c['id'] as String,
            name: c['name'] as String,
            count: c['count'] as int,
          ),
      ],
    );
  }

  Future<void> _touch(DatabaseExecutor txn, String id) => txn.update(
    'attendance_sessions',
    {'updated_at': _now},
    where: 'id = ?',
    whereArgs: [id],
  );

  /// Suma [delta] a una categoría en transacción, sin bajar de cero.
  /// Registra la operación efectiva para poder deshacerla.
  Future<AttendanceSession> applyDelta(
    String sessionId,
    String categoryId,
    int delta,
  ) async {
    return _db.transaction((txn) async {
      final rows = await txn.query(
        'attendance_categories',
        columns: ['count'],
        where: 'id = ? AND session_id = ?',
        whereArgs: [categoryId, sessionId],
      );
      if (rows.isEmpty) throw StateError('Categoría inexistente');
      final current = rows.first['count'] as int;
      final eff = effectiveDelta(current, delta);
      if (eff != 0) {
        await txn.update(
          'attendance_categories',
          {'count': current + eff},
          where: 'id = ?',
          whereArgs: [categoryId],
        );
        await txn.insert('attendance_operations', {
          'session_id': sessionId,
          'category_id': categoryId,
          'delta': eff,
          'created_at': _now,
        });
        await _touch(txn, sessionId);
      }
      return (await load(sessionId, txn))!;
    });
  }

  /// Revierte la última operación registrada.
  Future<AttendanceSession> undoLast(String sessionId) async {
    return _db.transaction((txn) async {
      final ops = await txn.query(
        'attendance_operations',
        where: 'session_id = ?',
        whereArgs: [sessionId],
        orderBy: 'id DESC',
        limit: 1,
      );
      if (ops.isNotEmpty) {
        final op = ops.first;
        await txn.rawUpdate(
          'UPDATE attendance_categories SET count = MAX(0, count - ?) '
          'WHERE id = ?',
          [op['delta'], op['category_id']],
        );
        await txn.delete(
          'attendance_operations',
          where: 'id = ?',
          whereArgs: [op['id']],
        );
        await _touch(txn, sessionId);
      }
      return (await load(sessionId, txn))!;
    });
  }

  Future<AttendanceSession> setStatus(
    String id,
    AttendanceStatus status,
  ) async {
    await _db.update(
      'attendance_sessions',
      {'status': status.name, 'updated_at': _now},
      where: 'id = ?',
      whereArgs: [id],
    );
    return (await load(id))!;
  }

  Future<AttendanceSession> updateInfo(
    String id, {
    required String title,
    required DateTime date,
  }) async {
    await _db.update(
      'attendance_sessions',
      {
        'title': title.trim(),
        'date': date.millisecondsSinceEpoch,
        'updated_at': _now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    return (await load(id))!;
  }

  /// Pone todos los contadores en cero y borra el historial de operaciones.
  Future<AttendanceSession> reset(String id) async {
    return _db.transaction((txn) async {
      await txn.update(
        'attendance_categories',
        {'count': 0},
        where: 'session_id = ?',
        whereArgs: [id],
      );
      await txn.delete(
        'attendance_operations',
        where: 'session_id = ?',
        whereArgs: [id],
      );
      await _touch(txn, id);
      return (await load(id, txn))!;
    });
  }

  Future<void> delete(String id) =>
      _db.delete('attendance_sessions', where: 'id = ?', whereArgs: [id]);
}

final attendanceRepositoryProvider = FutureProvider<AttendanceRepository>(
  (ref) async =>
      AttendanceRepository((await ref.watch(appDatabaseProvider.future)).db),
);
