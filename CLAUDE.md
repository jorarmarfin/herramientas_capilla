# CLAUDE.md

Guia para Claude Code al trabajar en **Herramientas Capilla**
(`com.luisitomayta.herramientas_capilla`). Fuente de verdad funcional:
`SPEC_Herramientas_Capilla_v1.1.md`. Plan por fases en el SPEC §11.

## Stack

- State management: Riverpod 3 (sin codegen)
- Navegacion: go_router (StatefulShellRoute con barra inferior Inicio/Favoritos/Historial/Ajustes)
- Loading: loading_animation_widget (ThreeArchedCircle) via `core/widgets/app_loader.dart`
- Almacenamiento: SQLite (sqflite, migraciones versionadas) + SharedPreferencesAsync
- Theming: Material 3, fromSeed(AppColors.brand) + colores de la guia de marca
  (`Guía de marca Herramientas Capilla.png`). Fuentes Montserrat/Roboto empaquetadas
  en assets (NO google_fonts: la app no tiene INTERNET).

## Reglas del proyecto

- 100% offline: no agregar permiso INTERNET, Firebase, analitica ni SDK remotos.
- Logica de calculo/sorteo en Dart puro (`features/<id>/domain/`), nunca en widgets.
- Dinero en centimos (int), nunca double.
- Persistir antes de publicar estado (transacciones para operaciones criticas).
- Confirmar solo acciones destructivas (`core/widgets/confirm_dialog.dart`).
- Nueva herramienta: ver README «Cómo añadir una herramienta». Registro en
  `lib/app/tool_registry.dart`; rutas y catalogo se generan de ahi.
- Tests de widgets: usar `test/helpers/test_app.dart` (`pumpTestApp`), que usa
  SQLite ffi en memoria y espera el bootstrap con E/S real.
- Nunca hardcodear colores: `AppColors` / `Theme.of(context).colorScheme`.

## Comandos

```bash
./run.sh            # correr en escritorio Linux (./run.sh android para el telefono)
./run.sh test       # formato + analyze + tests
./run.sh apk|aab    # release ofuscado (usa scripts/build_release.sh)
flutter test integration_test          # requiere dispositivo
```

## Patrones del proyecto

- Repos por modulo en `features/<id>/data/`, schema `create<X>Schema` registrado
  en `lib/app/database_migrations.dart` (nunca editar versiones existentes).
- Agregados complejos como documento JSON versionado (`JsonDocumentStore`,
  campo `v`); corrupto -> `DocumentCorrupt` -> `CorruptDataView` (restablecer
  solo con confirmacion).
- Controladores Riverpod 3: `AsyncNotifier(.family)` con cola de operaciones
  (`_queue`) para no perder toques rapidos; publicar estado DESPUES de guardar.
- Dialogos con `TextEditingController` local: NO llamar `dispose()` tras
  `showDialog` (la animacion de cierre aun lo usa).
- Pruebas: `openTestDatabase()` (SQLite ffi en memoria) para repos;
  `pumpTestApp` + `settleReal`/`tapReal` en widgets (E/S real via runAsync).
  `test/features/narrow_screens_test.dart` cubre G02 (320 dp, fuente x2).

## Release

- Firma: `android/key.properties` (gitignored) -> keystore en `/home/lmayta/herramientas_capilla.jks`.
- Ofuscacion Dart obligatoria: usar `./scripts/build_release.sh`. Respaldar `symbols/<version>/`.
