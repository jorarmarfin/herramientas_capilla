import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';
import '../../../core/storage/preferences_store.dart';
import '../domain/timer_engine.dart';

const kTimerTable = 'stopwatch_state';

Future<void> createTimerSchema(DatabaseExecutor db) =>
    db.execute(JsonDocumentStore.createTableSql(kTimerTable));

class TimerRepository {
  TimerRepository(Database db, this._prefs)
    : _store = JsonDocumentStore(
        db: db,
        table: kTimerTable,
        decode: TimerSession.fromJson,
        encode: (s) => s.toJson(),
      );

  final JsonDocumentStore<TimerSession> _store;
  final PreferencesStore _prefs;
  static const _id = 'current';
  static const _soundKey = 'stopwatch.alert_sound';

  Future<DocumentLoad<TimerSession>> load() => _store.load(_id);
  Future<void> save(TimerSession s) => _store.save(_id, s);
  Future<void> reset() => _store.delete(_id);

  Future<bool> alertEnabled() async => await _prefs.getBool(_soundKey) ?? true;
  Future<void> setAlertEnabled(bool v) => _prefs.setBool(_soundKey, v);
}

final timerRepositoryProvider = FutureProvider<TimerRepository>(
  (ref) async => TimerRepository(
    (await ref.watch(appDatabaseProvider.future)).db,
    ref.watch(preferencesStoreProvider),
  ),
);

final timeSourceProvider = Provider<TimeSource>((ref) => SystemTimeSource());
