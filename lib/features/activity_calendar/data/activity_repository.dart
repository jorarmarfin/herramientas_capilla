import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/utils/dates.dart';
import '../domain/activity.dart';

const kActivityTable = 'activity_calendar_events';

/// v15: actividades del calendario / POA.
Future<void> createActivityCalendarSchema(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE $kActivityTable (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      day TEXT NOT NULL,
      start_min INTEGER,
      end_min INTEGER,
      place TEXT,
      responsible TEXT,
      notes TEXT,
      done INTEGER NOT NULL DEFAULT 0,
      updated_at INTEGER NOT NULL
    )''');
  await db.execute(
    'CREATE INDEX ${kActivityTable}_day ON $kActivityTable(day)',
  );
}

class ActivityRepository {
  ActivityRepository(this._db);
  final Database _db;

  static String? _clean(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  static Activity _fromRow(Map<String, Object?> r) {
    final parts = (r['day'] as String).split('-').map(int.parse).toList();
    return Activity(
      id: r['id'] as String,
      title: r['title'] as String,
      date: DateTime(parts[0], parts[1], parts[2]),
      startMinutes: r['start_min'] as int?,
      endMinutes: r['end_min'] as int?,
      place: r['place'] as String?,
      responsible: r['responsible'] as String?,
      notes: r['notes'] as String?,
      done: (r['done'] as int) == 1,
    );
  }

  /// Todas las actividades, en orden cronológico.
  Future<List<Activity>> list() async {
    final rows = await _db.query(kActivityTable);
    return sortActivities(rows.map(_fromRow));
  }

  Future<Activity?> find(String id) async {
    final rows = await _db.query(
      kActivityTable,
      where: 'id = ?',
      whereArgs: [id],
    );
    return rows.isEmpty ? null : _fromRow(rows.first);
  }

  /// Crea o reemplaza. Lanza [ArgumentError] si no es válida.
  Future<void> save(Activity a) async {
    final errors = validateActivity(
      title: a.title,
      startMinutes: a.startMinutes,
      endMinutes: a.endMinutes,
    );
    if (!errors.isValid) {
      throw ArgumentError(errors.title ?? errors.end);
    }
    await _db.insert(kActivityTable, {
      'id': a.id,
      'title': a.title.trim(),
      'day': dayKey(a.date),
      'start_min': a.startMinutes,
      'end_min': a.startMinutes == null ? null : a.endMinutes,
      'place': _clean(a.place),
      'responsible': _clean(a.responsible),
      'notes': _clean(a.notes),
      'done': a.done ? 1 : 0,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> setDone(String id, bool done) => _db.update(
    kActivityTable,
    {'done': done ? 1 : 0, 'updated_at': DateTime.now().millisecondsSinceEpoch},
    where: 'id = ?',
    whereArgs: [id],
  );

  Future<void> delete(String id) =>
      _db.delete(kActivityTable, where: 'id = ?', whereArgs: [id]);
}

final activityRepositoryProvider = FutureProvider<ActivityRepository>(
  (ref) async =>
      ActivityRepository((await ref.watch(appDatabaseProvider.future)).db),
);

/// Todas las actividades (son pocas: se cargan completas).
final activitiesProvider = FutureProvider<List<Activity>>(
  (ref) async => (await ref.watch(activityRepositoryProvider.future)).list(),
);
