# Herramientas Capilla

Pequeñas herramientas para grandes servicios. App Android (Flutter) offline
con utilidades para organizar actividades de una capilla. Especificación:
[`SPEC_Herramientas_Capilla_v1.1.md`](SPEC_Herramientas_Capilla_v1.1.md).

- Application ID: `com.luisitomayta.herramientas_capilla`
- Nombre visible: «Herramientas Capilla»

## Requisitos

- Flutter estable (probado con 3.47 / Dart 3.13).
- Android SDK. Sin Firebase, backend ni permiso INTERNET.

## Herramientas

| Grupo | Herramienta | Módulo |
|---|---|---|
| Organización | Mis grupos (catálogo compartido) | `chapel_groups` |
| Organización | Distribuir sobres | `number_distribution` |
| Organización | Sorteos sin repetición | `raffle` |
| Organización | Asistencia | `attendance` |
| Organización | Turnos | `service_shifts` |
| Organización | Comisiones (áreas de una tarea → grupos) | `commissions` |
| Organización | Checklist | `checklist` |
| Cálculos | Contador de letras | `letter_counter` |
| Cálculos | Colectas (PEN, en céntimos) | `collection_calculator` |
| Cálculos | Aportes | `contribution_calculator` |
| Celebración | Cronómetro / cuenta regresiva | `stopwatch` |
| Celebración | Rosarios | `rosary_counter` |

## Ejecutar

```bash
./run.sh                # corre en escritorio Linux (prueba en el PC)
./run.sh android        # corre en el teléfono/emulador Android conectado
./run.sh -d <id>        # dispositivo concreto (flutter devices)
./run.sh emulator       # abre un emulador y corre la app
./run.sh test           # formato + flutter analyze + flutter test
./run.sh integration    # pruebas de integración (requiere dispositivo)
./run.sh release        # corre la versión release firmada
./run.sh apk | aab      # build release ofuscado
```

## Release firmado

La firma se lee de `android/key.properties` (gitignored):

```properties
storePassword=...
keyPassword=...
keyAlias=herramientas_capilla
storeFile=/ruta/absoluta/herramientas_capilla.jks
```

Sin ese archivo, el build release se firma con la clave debug.

```bash
./scripts/build_release.sh appbundle   # .aab ofuscado (Play Store)
./scripts/build_release.sh apk         # .apk ofuscado
```

Respaldar `symbols/<versión>/` fuera del repo: sirve para leer stack traces.

## Almacenamiento

- **SQLite** (`sqflite`) — `lib/core/storage/app_database.dart`. Esquema
  versionado: cada versión tiene su migración en
  `lib/app/database_migrations.dart` (v1 base, v2–v10 una por módulo);
  nunca se editan migraciones existentes, solo se agregan. Claves foráneas
  activas. Cada módulo usa tablas propias con prefijo de su id:
  relacionales (asistencia, colectas, checklist, rosarios) o documentos JSON
  versionados (`JsonDocumentStore`: sorteo, sobres, turnos, aportes,
  cronómetro). Un JSON dañado o de versión desconocida muestra un aviso con
  opción de restablecer; nunca se borra solo.
- **Preferencias** (`SharedPreferencesAsync`) —
  `lib/core/storage/preferences_store.dart` (favoritos, opciones simples).
- Backup en la nube y transferencia entre dispositivos desactivados
  (`allowBackup=false`, `data_extraction_rules.xml`).
- «Mis grupos» (`chapel_groups`, también en Ajustes): catálogo de grupos de la capilla para toda la app; selector `pickChapelGroups` en Sorteos, Comisiones, Turnos, Sobres y Aportes.
- «Ajustes → Borrar datos locales» elimina todo con confirmación.

## Estructura

```
lib/
  main.dart
  app/            app.dart, router.dart, main_shell.dart, tool_registry.dart
  core/           theme/, storage/, providers/, widgets/, utils/, constants/
  features/
    home/ favorites/ history/ settings/
    <herramienta>/ domain/ data/ presentation/{screens,widgets,providers}
test/  integration_test/
```

## Cómo añadir una herramienta

1. Crear `lib/features/<id>/` con `domain/` (lógica pura Dart),
   `data/` (repositorio) y `presentation/`.
2. Si persiste datos: exponer `create<Modulo>Schema(db)` en `data/` y
   agregarlo como siguiente versión en `lib/app/database_migrations.dart`
   (tablas `<id>_*`).
3. Registrar su `ToolDescriptor` en `lib/app/tool_registry.dart` con
   `builder`, `subRoutes` (detalle `:id`) e `historyBuilder` si tiene
   registros. Ruta, tarjeta del catálogo y sección de Historial se generan
   solas.
4. Agregar pruebas en `test/features/<id>/` (dominio, repositorio con
   `openTestDatabase()` y widgets con `pumpTestApp`).

No modificar los demás módulos.

Decisiones técnicas, resultados de pruebas y pendientes:
[`docs/decisiones.md`](docs/decisiones.md).
