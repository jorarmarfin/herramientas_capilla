import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'dart:io' show Platform;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart'
    show databaseFactoryFfi, sqfliteFfiInit;

import '../../app/database_migrations.dart';
import '../storage/app_database.dart';
import '../storage/preferences_store.dart';

/// Fábrica de SQLite: nativa en Android/iOS; FFI (libsqlite3 del sistema) en
/// escritorio Linux/Windows/macOS, usado para probar en el PC.
/// En pruebas se sobrescribe con `databaseFactoryFfiNoIsolate`.
bool get _isDesktop =>
    !kIsWeb && (Platform.isLinux || Platform.isWindows || Platform.isMacOS);

final databaseFactoryProvider = Provider<DatabaseFactory>((ref) {
  if (_isDesktop) {
    sqfliteFfiInit();
    return databaseFactoryFfi;
  }
  return databaseFactory;
});

/// Ruta de la base; `null` = ruta por defecto. En pruebas: memoria.
final databasePathProvider = Provider<String?>((ref) => null);

/// Ruta efectiva de la base. En escritorio usa el directorio de datos de la
/// app (p. ej. ~/.local/share/com.luisitomayta.herramientas_capilla) en vez
/// de la ruta relativa por defecto de sqflite FFI.
Future<String?> resolveDatabasePath(String? override) async {
  if (override != null) return override;
  if (!_isDesktop) return null;
  final dir = await getApplicationSupportDirectory();
  await dir.create(recursive: true);
  return p.join(dir.path, AppDatabase.fileName);
}

final appDatabaseProvider = FutureProvider<AppDatabase>((ref) async {
  final db = await AppDatabase.open(
    ref.watch(databaseFactoryProvider),
    path: await resolveDatabasePath(ref.watch(databasePathProvider)),
    migrations: appMigrations,
  );
  ref.onDispose(db.close);
  return db;
});

final preferencesStoreProvider = Provider<PreferencesStore>(
  (ref) => SharedPreferencesStore(),
);

/// Tiempo mínimo de la pantalla de carga de marca (0 en pruebas).
final splashMinDurationProvider = Provider<Duration>(
  (ref) => const Duration(milliseconds: 1400),
);

/// Recursos que deben estar listos antes de mostrar la app.
final bootstrapProvider = FutureProvider<void>((ref) async {
  final minDuration = ref.read(splashMinDurationProvider);
  await Future.wait([
    ref.watch(appDatabaseProvider.future),
    if (minDuration > Duration.zero) Future<void>.delayed(minDuration),
  ]);
});
