import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/app/app.dart';
import 'package:herramientas_capilla/app/database_migrations.dart';
import 'package:herramientas_capilla/core/storage/app_database.dart';
import 'package:herramientas_capilla/core/providers/storage_providers.dart';
import 'package:herramientas_capilla/core/storage/preferences_store.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

bool _ffiReady = false;

void ensureFfi() {
  if (_ffiReady) return;
  sqfliteFfiInit();
  _ffiReady = true;
}

/// Contenedor con SQLite en memoria (ffi) y preferencias en memoria.
ProviderContainer createTestContainer({PreferencesStore? prefs}) {
  ensureFfi();
  return ProviderContainer(
    retry: (_, _) => null,
    overrides: [
      databaseFactoryProvider.overrideWithValue(databaseFactoryFfiNoIsolate),
      databasePathProvider.overrideWithValue(inMemoryDatabasePath),
      splashMinDurationProvider.overrideWithValue(Duration.zero),
      preferencesStoreProvider.overrideWithValue(
        prefs ?? InMemoryPreferencesStore(),
      ),
    ],
  );
}

/// Monta la app completa y espera a que la base local esté lista.
Future<ProviderContainer> pumpTestApp(
  WidgetTester tester, {
  PreferencesStore? prefs,
  String initialLocation = '/inicio',
}) async {
  final container = createTestContainer(prefs: prefs);
  addTearDown(container.dispose);
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: HerramientasCapillaApp(initialLocation: initialLocation),
    ),
  );
  await settleBootstrap(tester, container);
  return container;
}

/// Espera (con E/S real) a que el bootstrap termine y estabiliza la UI.
Future<void> settleBootstrap(
  WidgetTester tester,
  ProviderContainer container,
) async {
  await tester.runAsync(() => container.read(bootstrapProvider.future));
  await tester.pumpAndSettle();
}

/// Ejecuta tiempo real hasta que [condition] se cumpla (máx. ~3 s).
Future<void> waitReal(
  WidgetTester tester,
  Future<bool> Function() condition,
) async {
  await tester.runAsync(() async {
    for (var i = 0; i < 60; i++) {
      if (await condition()) return;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
  });
}

/// Scrollable principal de la pantalla visible (evita el del TextField).
Finder mainScrollable() => find
    .descendant(of: find.byType(ListView), matching: find.byType(Scrollable))
    .first;

/// Base SQLite en memoria con todas las migraciones de la app.
Future<Database> openTestDatabase() async {
  ensureFfi();
  final db = await AppDatabase.open(
    databaseFactoryFfiNoIsolate,
    path: inMemoryDatabasePath,
    migrations: appMigrations,
  );
  addTearDown(db.close);
  return db.db;
}

/// Deja correr E/S real (SQLite ffi) y luego estabiliza la UI.
Future<void> settleReal(WidgetTester tester, {int rounds = 4}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 30)),
    );
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

/// Toca y espera E/S real.
Future<void> tapReal(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(finder, 200, scrollable: mainScrollable());
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await settleReal(tester);
}
