import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/storage/app_database.dart';
import 'package:path/path.dart' as p;
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

void main() {
  sqfliteFfiInit();
  final factory = databaseFactoryFfiNoIsolate;

  test('crea el esquema en la versión actual con claves foráneas', () async {
    final db = await AppDatabase.open(factory, path: inMemoryDatabasePath);
    expect(
      await db.db.getVersion(),
      AppDatabase.versionOf(AppDatabase.coreMigrations),
    );
    final fk = await db.db.rawQuery('PRAGMA foreign_keys');
    expect(fk.first.values.first, 1);
    final tables = await db.db.rawQuery(
      "SELECT name FROM sqlite_master WHERE type='table' AND name='app_meta'",
    );
    expect(tables, hasLength(1));
    await db.close();
  });

  test('las migraciones son consecutivas desde 1', () {
    final versions = AppDatabase.coreMigrations.keys.toList()..sort();
    expect(versions, List.generate(versions.length, (i) => i + 1));
  });

  test('persiste tras cerrar y reabrir; deleteAll borra el archivo', () async {
    final dir = await Directory.systemTemp.createTemp('hc_db_');
    final path = p.join(dir.path, AppDatabase.fileName);

    var db = await AppDatabase.open(factory, path: path);
    await db.db.insert('app_meta', {'key': 'k', 'value': 'v'});
    await db.close();
    await db.close(); // cerrar dos veces no falla

    db = await AppDatabase.open(factory, path: path);
    expect(await db.db.query('app_meta'), [
      {'key': 'k', 'value': 'v'},
    ]);

    await db.deleteAll();
    expect(File(path).existsSync(), isFalse);
    await dir.delete(recursive: true);
  });

  test('una base más nueva que la app no se abre silenciosamente', () async {
    final dir = await Directory.systemTemp.createTemp('hc_db_');
    final path = p.join(dir.path, AppDatabase.fileName);
    final raw = await factory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: AppDatabase.versionOf(AppDatabase.coreMigrations) + 5,
      ),
    );
    await raw.close();

    await expectLater(AppDatabase.open(factory, path: path), throwsA(anything));
    await dir.delete(recursive: true);
  });
}
