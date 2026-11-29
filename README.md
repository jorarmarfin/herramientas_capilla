# Herramientas Capilla

> Pequeñas herramientas para grandes servicios.

App Android (Flutter) **100% offline** con utilidades para organizar las
actividades de una capilla: sorteos, turnos, comisiones por grupos,
colectas, aportes, asistencia, checklist, cronómetro y campañas de rosarios.
Sin cuentas, sin Internet, sin publicidad: todos los datos quedan en el
teléfono.

- Application ID: `com.luisitomayta.herramientas_capilla`
- Nombre visible: «Herramientas Capilla»
- Política de privacidad:
  <https://luisitomayta.com/apps/herramientas-capilla/politica-de-privacidad>
- Especificación funcional:
  [`SPEC_Herramientas_Capilla_v1.1.md`](SPEC_Herramientas_Capilla_v1.1.md)

## Qué hace cada herramienta

### Organización

| Herramienta | Para qué sirve | Módulo |
|---|---|---|
| **Mis grupos** | Lista de grupos de la capilla (catequesis, coro, jóvenes…). Se crean una vez y se usan en toda la app. | `chapel_groups` |
| **Distribución** | Reparte lo que escribas (sobres, rifas, panes, cancioneros…) entre grupos en partes iguales: **con numeración** (rangos 1–200, 201–400…) o **solo cantidad** (cuántos le tocan a cada uno). Se guardan varias con nombre («Mis distribuciones») y se comparten por WhatsApp. | `number_distribution` |
| **Sorteos** | Sorteos sin repetición, con nombre, escenificados con una **ruleta animada** (luces, vibración y confeti). Pueden ser **libres** (escribes o pegas nombres) o **de mis grupos**. Se guardan en una lista y se comparten por WhatsApp. | `raffle` |
| **Asistencia** | Contador rápido de asistentes por actividad y fecha. | `attendance` |
| **Turnos** | Reparte turnos de servicio (lectores, monitores…) entre participantes. | `service_shifts` |
| **Comisiones** | Una tarea principal (ej. «Limpieza de la capilla») dividida en áreas (capilla, cocina, patio) y cada área asignada a un grupo. Asignar en orden, rotar grupos, duplicar para otra fecha y compartir por WhatsApp. | `commissions` |
| **Calendario POA** | Plan de actividades (misas, retiros, reuniones, fiestas) en un calendario mensual: fecha, hora, lugar, responsable (de mis grupos) y notas. Se comparte por WhatsApp (mes, año o todo) o como archivo **.ics** para importar en Google Calendar. | `activity_calendar` |
| **Checklist** | Listas de cosas por preparar, reutilizables. | `checklist` |

### Cálculos

| Herramienta | Para qué sirve | Módulo |
|---|---|---|
| **Contador de letras** | Cuenta letras, palabras y caracteres (ej. para pancartas o letras recortadas). | `letter_counter` |
| **Colectas** | Cuenta billetes y monedas en soles (PEN) y da el total exacto. | `collection_calculator` |
| **Aportes** | Divide un gasto entre participantes y registra quién ya pagó. | `contribution_calculator` |

### Celebración

| Herramienta | Para qué sirve | Módulo |
|---|---|---|
| **Cronómetro** | Cronómetro y cuenta regresiva para dinámicas y celebraciones. | `stopwatch` |
| **Rosarios** | Campañas de rosarios por una intención: meta opcional, registros por día y grupo, progreso y resumen para compartir. | `rosary_counter` |

Además: favoritos, búsqueda, historial por herramienta, **«Ajustes →
Exportar todo a Excel»** (un .xlsx con una hoja por herramienta) y «Ajustes →
Borrar datos locales».

## Privacidad

- Sin permiso `INTERNET`, sin Firebase, analítica, anuncios ni cuentas.
- Datos solo en SQLite local; backup en la nube de Android desactivado
  (`allowBackup=false`, `data_extraction_rules.xml`).
- Lo único que sale del teléfono es lo que el usuario decide compartir
  (WhatsApp, copiar texto, Excel o .ics del calendario) con la hoja de
  compartir de Android.
- Actualizaciones con `in_app_update` (servicio de Google Play, solo release).

## Requisitos

- Flutter estable (probado con 3.47 / Dart 3.13).
- Android SDK.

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

## Publicar en Google Play

1. Subir `version:` en `pubspec.yaml` (nombre + código, ej. `0.1.0+1` →
   `0.1.1+2`) y `AppConstants.appVersion`.
2. Crear `android/key.properties` (gitignored) si no existe:

   ```properties
   storePassword=...
   keyPassword=...
   keyAlias=herramientas_capilla
   storeFile=/home/lmayta/herramientas_capilla.jks
   ```

   Sin ese archivo, el release se firma con la clave debug (Play lo rechaza).
3. Generar el bundle ofuscado:

   ```bash
   ./run.sh aab   # → build/app/outputs/bundle/release/app-release.aab
   ```

4. Respaldar `symbols/<versión>/` fuera del repo (sirve para leer los
   stack traces ofuscados de Play Console).
5. En Play Console:
   - **Política de privacidad**: la URL de arriba.
   - **Seguridad de los datos**: «No recopila datos» y «No comparte datos»
     (la app no tiene acceso a Internet).
   - **Anuncios**: no contiene anuncios.
   - **Público objetivo**: adultos (no dirigida a niños).

## Almacenamiento

- **SQLite** (`sqflite`; FFI en escritorio) —
  `lib/core/storage/app_database.dart`. Esquema versionado en
  `lib/app/database_migrations.dart` (v1 base, v2–v10 un módulo cada una,
  v11 sorteos múltiples, v12 Mis grupos, v13 Comisiones, v14 distribuciones múltiples, v15 calendario POA). Nunca se editan
  migraciones existentes, solo se agregan. Claves foráneas activas.
- Cada módulo usa tablas propias con prefijo de su id: relacionales
  (asistencia, colectas, checklist, rosarios, grupos) o documentos JSON
  versionados (`JsonDocumentStore`: sorteos, sobres, turnos, aportes,
  cronómetro, comisiones). Un JSON dañado muestra un aviso con opción de
  restablecer; nunca se borra solo.
- **Preferencias** (`SharedPreferencesAsync`) —
  `lib/core/storage/preferences_store.dart` (favoritos, opciones simples).
- Dinero siempre en céntimos (`int`).

## Estructura

```
lib/
  main.dart
  app/            app.dart, router.dart, main_shell.dart, tool_registry.dart
  core/           theme/, storage/, providers/, services/, widgets/, utils/, constants/
  features/
    home/ favorites/ history/ settings/
    <herramienta>/ domain/ data/ presentation/{screens,widgets,providers}
test/  integration_test/  docs/  scripts/
```

Stack: Riverpod 3, animate_do (entradas vía `core/widgets/entrance.dart`), go_router (`StatefulShellRoute` con barra inferior con
hueco central), Material 3 con la guía de marca, fuentes Montserrat/Roboto
empaquetadas.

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
4. Si usa grupos, reutilizar `pickChapelGroups` (no crear otro selector).
5. Agregar pruebas en `test/features/<id>/` (dominio, repositorio con
   `openTestDatabase()` y widgets con `pumpTestApp`).

Decisiones técnicas, resultados de pruebas y pendientes:
[`docs/decisiones.md`](docs/decisiones.md).

## Autor

Luis Fernando Mayta Campos — [luisitomayta.com](https://luisitomayta.com)
