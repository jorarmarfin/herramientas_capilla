# Decisiones técnicas y estado — v0.1.0

Fecha: 2026-11-28. Referencia: `SPEC_Herramientas_Capilla_v1.1.md`.

## Decisiones

| Tema | Decisión | Motivo |
|---|---|---|
| Identidad | Paleta y tipografía de la guía de marca (`#0D3B66`, `#C89B3C`, `#F8F4E6`, Montserrat/Roboto), no la del SPEC §4 | La guía es posterior y más específica |
| Navegación | Barra inferior Inicio/Favoritos/Historial/Ajustes | Pedido expreso (la guía la muestra; el SPEC decía «sin barra») |
| Fuentes | TTF empaquetadas en `assets/fonts` (sin `google_fonts`) | La app no tiene INTERNET; google_fonts descarga en tiempo de ejecución |
| NFC | Paquete `unorm_dart` + `characters` para grafemas | Dependencia probada; pruebas L03 con tilde combinante |
| Emojis | Cuentan como **signos** (Unicode `So` / `Extended_Pictographic`); solo con «Incluir signos» | SPEC §5 regla 3 pide documentarlo |
| Letras | Agrupación: mayúscula. `ß` no se convierte en `SS` (no altera piezas) | Cada aparición = una pieza |
| Persistencia | SQLite con migraciones v1–v10 (una por módulo). Relacional para registros con operaciones frecuentes; documento JSON versionado para agregados (sorteo, turnos, aportes, sobres, cronómetro) | Escritura atómica por operación, validación de invariantes al leer |
| Corrupción | `DocumentCorrupt` → aviso + «Restablecer» con confirmación | SPEC §9 / G03: nunca borrar en silencio |
| Sorteo | `Random.secure()` inyectable; operaciones serializadas; se guarda antes de revelar | S05/S06 |
| Varios sorteos | Cambio sobre el SPEC (que pedía una sola sesión): página «Sorteos» con varios sorteos con **nombre obligatorio**, guardados en el teléfono, borrables con confirmación. Migración v11 convierte el sorteo único anterior sin perderlo | Pedido del usuario |
| Compartir | `shareViaWhatsApp`: abre WhatsApp (`whatsapp://`, luego `wa.me`); si no está, hoja de compartir del sistema. Mensaje con formato de WhatsApp (*negrita*). Sin permiso INTERNET | Pedido del usuario |
| Asistencia | Operaciones en transacción con delta efectivo (nunca < 0) y cola en el controlador | Doble toque suma dos; deshacer exacto |
| Turnos | Asignación: menor carga acumulada, desempate por orden rotativo desde cursor; cumplidos/bloqueados se conservan y cuentan | Cumple 7 turnos/5 grupos → 2,2,1,1,1 |
| Conflictos de turno | Solo misma fecha **y** misma hora; sin hora no hay conflicto | «No asumir duración» |
| Dinero | Céntimos `int`; entrada acepta coma o punto, máx. 2 decimales, sin separadores de miles | Sin `double` |
| Aportes | Cambiar meta/integrantes = reparto igualitario nuevo con vista previa obligatoria; no se puede retirar a alguien con abonos | No cambiar cuotas en silencio |
| Cronómetro | Reloj monotónico en ejecución + referencia de pared persistida; al volver del segundo plano se re-sincroniza; reloj que retrocede → pausa + aviso | SPEC §8.5 |
| Aviso de temporizador | `SystemSound` + `HapticFeedback` (sin permisos), una vez, solo con app activa | Sin permisos innecesarios |
| Backup | `allowBackup=false` + `data_extraction_rules` excluyendo todo | Datos solo en el dispositivo |
| Actualizaciones | `in_app_update`: al abrir (forzado) y al volver a la app (máx. 1/h); inmediata si Play lo permite, si no flexible; solo Android release; sin Play/sin red se ignora | Actualizar apenas se publica; no añade permiso INTERNET (verificado en el APK) |
| Splash | Splash nativo (azul + capilla) → splash Flutter de marca (degradado, silueta de capilla, ola dorada/crema) mínimo 1.4 s mientras abre la base. Bloque central escalable para fuente grande | Diseño de marca; G02 |
| Inicio | Encabezado curvo con trazo dorado, buscador tipo píldora, categorías con línea dorada, tarjetas con sombra suave. Tarjeta angosta o fuente grande → icono arriba (no parte palabras) | Diseño del diseñador, adaptado a 360–400 dp |
| Menú | Barra con muesca: Inicio en botón central; Favoritos/Buscar a la izquierda, Historial/Ajustes a la derecha. Activo = color + negrita + subrayado dorado | Preferencia del usuario (patrón medi_casa) + diseño |
| Comisiones (nueva) | Tarea principal dividida en áreas, cada una asignada a un grupo de «Mis grupos». «Asignar en orden» (cíclico si hay más áreas que grupos, respeta áreas hechas), «Rotar grupos» (cada área recibe el grupo del área anterior; reinicia avance), duplicar para otra fecha (con o sin rotar), compartir por WhatsApp. Migraciones v12 (grupos) y v13 (comisiones) | Pedido del usuario; complementa Turnos (rotación por fechas) |
| Mis grupos (nuevo) | Catálogo de grupos de la capilla para **toda la app**: tarjeta propia en el Inicio (Organización) y en Ajustes. Selector reutilizable `pickChapelGroups` usado en Sorteos, Comisiones, Turnos, Distribución y Aportes. Los grupos se copian por nombre al usarse (renombrar o borrar un grupo no altera sorteos o repartos ya hechos); en Comisiones se referencian por id | SPEC §13 lo preveía como futuro; adelantado por pedido |
| Tipo de sorteo | Al crear: **Libre** (se escriben nombres) o **De mis grupos** (se marcan grupos). Se guarda en el JSON (`kind`); sorteos anteriores se leen como libres. En sorteos libres también se puede «Traer de mis grupos» | Pedido del usuario |
| Plantillas checklist | Fijas en código como punto de partida; la lista creada es totalmente editable | «Editables y opcionales», sin imponer procedimientos |

## Resultados verificados (2026-11-28)

- `dart format`: sin cambios pendientes.
- `flutter analyze`: **sin problemas**.
- `flutter test`: **142 pruebas, todas pasan** (L01–L06, D01–D06, S01–S07,
  G02 en todas las pantallas a 320 dp y fuente ×2, G03, aceptación de las
  herramientas 4–10, propiedades de distribución y sorteo).
- `./run.sh apk`: APK release ofuscado, firmado con `herramientas_capilla.jks`
  (SHA-256 `E9:14:D9:A3:…:53:9B`), **sin permiso INTERNET**, `allowBackup=false`.

## Exportar todo a Excel (`data_export`)

- «Ajustes → Exportar todo a Excel»: un .xlsx con hoja «Resumen» (registros
  por herramienta, fecha de exportación, dañados omitidos) y una hoja por
  herramienta con datos: Mis grupos, Calendario POA, Sorteos, Distribuciones,
  Asistencia, Turnos, Comisiones, Checklist, Colectas, Aportes, Pagos de
  aportes, Rosarios. Contador de letras y Cronómetro no se exportan (no
  guardan registros útiles).
- Escritor .xlsx propio en Dart puro (`xlsx_writer.dart`, zip con
  `archive`): el paquete `excel` exige `archive` 3 y choca con
  `flutter_native_splash` (archive 4). Texto `inlineStr`, encabezado con el
  azul de la marca, fila inmovilizada, autofiltro, fechas como número de
  serie de Excel, montos en soles con 2 decimales (de céntimos, sin
  `double`).
- Verificado abriendo el archivo en LibreOffice (las 9 hojas, fechas,
  montos y tildes). Los documentos dañados se omiten y se cuentan; nunca se
  modifican.
- Se comparte con la hoja de Android (archivo temporal; sin permisos de
  almacenamiento ni INTERNET). La política de privacidad web lo menciona.

## Calendario POA (`activity_calendar`)

- Actividades en tabla relacional `activity_calendar_events` (migración
  v15): título, día (`yyyy-MM-dd`), hora de inicio/fin opcionales (minutos
  desde medianoche; sin inicio = todo el día), lugar, responsable (texto;
  chips de «Mis grupos» para elegir rápido), notas y «realizada».
- Cuadrícula mensual hecha a mano (`MonthGrid`, lunes a domingo) para no
  sumar dependencias; tocar un día filtra la lista.
- Compartir: texto para WhatsApp agrupado por día, o archivo **.ics**
  (RFC 5545) generado en Dart puro y enviado con la hoja de compartir
  (archivo temporal; sin permisos de almacenamiento ni INTERNET). Horas
  «flotantes» (sin zona): Google Calendar las toma en la zona del
  calendario donde se importan. UID estable por actividad. Líneas plegadas a
  75 octetos y texto escapado.
- Google Calendar en Android no importa .ics por sí solo: la importación se
  hace en calendar.google.com (Configuración → Importar y exportar). La hoja
  de compartir lo explica.

### Deuda técnica: integración directa con Google Calendar

Sincronizar sin pasar por el archivo exigiría Google Sign-In + Calendar
API (OAuth, permiso `INTERNET`, verificación de la app en Google Cloud,
política de privacidad ampliada y manejo de tokens). Rompe la regla
«100% offline», así que queda para una versión futura y opcional
(p. ej. un botón «Conectar con Google Calendar» desactivado por defecto).

## Distribución (antes «Distribuir sobres»)

- La pantalla abre directo la **última distribución usada** (no una lista
  previa). «Mis distribuciones» (hoja inferior) guarda varias con nombre:
  abrir, compartir por WhatsApp o borrar; «Nueva distribución» pide nombre
  y deja la anterior guardada. Migración v14: la única que existía pasa a
  «Mi distribución» (JSON v3 con `id`, `title`, `createdAt`).
- En cada una el usuario escribe qué se
  reparte (texto libre en plural; vacío = «sobres») y elige el modo:
  **con numeración** (rangos consecutivos, búsqueda por número) o **solo
  cantidad** (cuántos tocan a cada grupo; se reparte la serie 1..total con
  el mismo algoritmo, sin mostrar números).
- Borrador JSON v2 con `item` y `mode`; los v1 se leen como sobres
  numerados (sin migración de BD). Ruta nueva `/herramientas/distribucion`.
- Cambiar el nombre de lo que se reparte no invalida el resultado; cambiar
  modo, cantidades o grupos sí (D06).

## Animaciones y ruleta del sorteo

- Entradas con animate_do centralizadas en `Entrance`
  (`lib/core/widgets/entrance.dart`): tarjetas del inicio escalonadas,
  categorías, listas, estados vacíos. Respetan «Quitar animaciones» del
  sistema (sin animación, se muestra el contenido tal cual).
- Sorteo con ruleta (`raffle_wheel.dart`): el resultado lo decide y GUARDA
  el motor antes de girar; la ruleta solo escenifica y frena en la porción
  ya elegida (5–6 vueltas, frenado largo, focos, rebote de la flecha y
  vibración leve por porción). Mientras gira, el resultado no aparece en
  chips, orden de salida ni pendientes. Tras el giro queda el ganador
  resaltado y la tarjeta entra con `ElasticIn` + confeti (`ConfettiBurst`).
- Con más de 36 participantes la ruleta no dibuja nombres (no caben); el
  nombre bajo la flecha se muestra debajo de la rueda.
- Sin animaciones del sistema: la ruleta salta directo al resultado.

## Pendientes reales

- `flutter test integration_test` **no ejecutado**: no hay dispositivo ni
  emulador Android en esta máquina (`flutter emulators` vacío). G01 (modo
  avión) queda por verificar en dispositivo.
- Prueba manual en teléfono real (gestos, sonido del temporizador, back físico).
- Logo extraído de la guía de marca (≈275 px, reescalado). Conviene un PNG/SVG
  en alta resolución para icono y splash.
- APK universal ≈ 62 MB (todas las ABI). Para Play Store usar `./run.sh aab`;
  para compartir directo, considerar `--split-per-abi`.
- Respaldar `symbols/<versión>/` fuera del repo en cada release.
- Recordatorios/alarmas con la app cerrada: fuera del MVP (SPEC §8.5).
