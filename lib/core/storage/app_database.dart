import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

/// Una migración versionada. Recibe la transacción de `onCreate`/`onUpgrade`.
typedef Migration = Future<void> Function(DatabaseExecutor db);

/// Acceso a la base SQLite local (SPEC §9).
///
/// - Esquema versionado: cada versión N tiene su migración en [migrations],
///   que se aplican en orden y nunca se reescriben (no destructivas).
/// - Claves foráneas activadas en cada conexión.
/// - Cada módulo crea sus propias tablas, con prefijo de su id
///   (p. ej. `raffle_sessions`), agregando una migración al final.
class AppDatabase {
  AppDatabase._(this.db, this._factory, this.path);

  static const fileName = 'herramientas_capilla.db';

  /// Migración base (v1). Las de cada módulo se registran en
  /// `lib/app/database_migrations.dart`.
  static final Map<int, Migration> coreMigrations = {
    1: (db) async {
      await db.execute('''
        CREATE TABLE app_meta (
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        )
      ''');
    },
  };

  static int versionOf(Map<int, Migration> migrations) =>
      migrations.keys.reduce((a, b) => a > b ? a : b);

  final Database db;
  final DatabaseFactory _factory;
  final String path;

  /// Abre (o crea) la base. [path] permite usar `inMemoryDatabasePath` en
  /// pruebas; por defecto usa el directorio de bases de datos de la app.
  static Future<AppDatabase> open(
    DatabaseFactory factory, {
    String? path,
    Map<int, Migration>? migrations,
  }) async {
    final all = migrations ?? coreMigrations;
    final schemaVersion = versionOf(all);
    final dbPath = path ?? p.join(await factory.getDatabasesPath(), fileName);
    final db = await factory.openDatabase(
      dbPath,
      options: OpenDatabaseOptions(
        version: schemaVersion,
        // Cada base en memoria (pruebas) debe ser independiente.
        singleInstance: dbPath != inMemoryDatabasePath,
        onConfigure: (db) => db.execute('PRAGMA foreign_keys = ON'),
        onCreate: (db, version) => _migrate(all, db, 0, version),
        onUpgrade: (db, from, to) => _migrate(all, db, from, to),
        onDowngrade: (db, from, to) => throw UnsupportedError(
          'La base local (v$from) es más nueva que la app (v$to).',
        ),
      ),
    );
    return AppDatabase._(db, factory, dbPath);
  }

  static Future<void> _migrate(
    Map<int, Migration> migrations,
    Database db,
    int from,
    int to,
  ) async {
    await db.transaction((txn) async {
      for (var v = from + 1; v <= to; v++) {
        final migration = migrations[v];
        if (migration == null) {
          throw StateError('Falta la migración a la versión $v');
        }
        await migration(txn);
      }
    });
  }

  Future<void> close() async {
    if (db.isOpen) await db.close();
  }

  /// Borra la base por completo («Borrar datos locales»). Tras llamarlo,
  /// esta instancia queda inutilizable: hay que volver a [open].
  Future<void> deleteAll() async {
    await close();
    if (path != inMemoryDatabasePath) {
      await _factory.deleteDatabase(path);
    }
  }
}
