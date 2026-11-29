# SPEC — Herramientas Capilla

**Versión:** 1.1 · **Estado:** MVP propuesto · **Plataforma inicial:** Android (Flutter)

## 1. Visión

Aplicación móvil de utilidades para la organización de actividades de una capilla. Centraliza pequeñas tareas manuales en herramientas rápidas, independientes y disponibles sin Internet. El proyecto debe admitir nuevas herramientas sin reestructurar las existentes.

## 2. Alcance del MVP

- Contador de letras para preparar carteles y recortar caracteres.
- Distribuidor de sobres numerados entre grupos.
- Sorteo de personas o grupos sin repetición.
- Contador de asistentes, organizador de turnos, calculadora de colectas, checklist, cronómetro, calculadora de aportes y contador de rosarios.
- Pantalla principal con catálogo de herramientas y almacenamiento local de borradores y resultados.

Fuera del alcance: cuentas, autenticación, servidores, API, sincronización, publicidad, analítica remota, notificaciones push y gestión parroquial integral. No solicitar permisos innecesarios.

## 3. Stack y arquitectura

- Flutter y Dart, canal estable disponible al iniciar el desarrollo, con null safety.
- Material 3, diseño adaptable, idioma español (es-PE).
- Riverpod para estado e inyección de dependencias; `go_router` para navegación.
- Persistencia local: SQLite mediante `sqflite` para sesiones, historiales, listas y registros; `shared_preferences` para preferencias simples. Repositorios abstractos, migraciones versionadas y transacciones para operaciones críticas. Preferir `SharedPreferencesAsync` si es compatible.
- `characters` para segmentación por grafemas; normalización Unicode NFC mediante una dependencia compatible y probada o implementación acotada debidamente testeada. No eliminar tildes implícitamente.
- `flutter_test` para pruebas unitarias y de widgets; `integration_test` para flujos críticos.
- No fijar versiones arbitrarias de paquetes: resolver versiones compatibles y conservar `pubspec.lock`.
- Separar lógica de dominio pura en Dart de widgets, almacenamiento y navegación. No introducir capas o generadores innecesarios.

```text
lib/
  main.dart
  app/
    app.dart
    router.dart
    theme.dart
    tool_registry.dart
  core/
    storage/
    widgets/
    utils/
  features/
    home/
      presentation/
    letter_counter/
      domain/
      data/
      presentation/
    number_distribution/
      domain/
      data/
      presentation/
    raffle/
      domain/
      data/
      presentation/
    attendance/
    service_shifts/
    collection_calculator/
    checklist/
    stopwatch/
    contribution_calculator/
    rosary_counter/
test/
  features/
integration_test/
```

### 3.1 Registro modular

Cada herramienta tendrá un descriptor con `id`, `title`, `description`, `icon`, `route` y `order`. El catálogo se genera a partir del registro. Añadir una herramienta implica crear su módulo, registrar su descriptor y ruta, e incorporar sus pruebas; no alterar los otros módulos. Los identificadores son estables y únicos. Evitar descubrimiento dinámico, plugins remotos o un sistema de extensiones complejo.

## 4. Experiencia de usuario

Inicio con título **Herramientas Capilla**, subtítulo «Pequeñas herramientas para grandes servicios» y tarjetas con icono, nombre y descripción. Usar cuadrícula adaptable (dos columnas si el ancho lo permite; una en pantallas estrechas). Cada tarjeta abre una pantalla independiente con botón de regreso. Sin drawer ni barra inferior innecesaria en el MVP.

Identidad visual propuesta: azul profundo `#233B5D`, fondo claro `#F7F6F2`, acento dorado moderado `#B58A42`. Modo claro y oscuro según sistema; contraste accesible, objetivos táctiles de al menos 48 dp, soporte de tamaño de letra del sistema. Usar iconos diferenciados para las diez herramientas. Agrupar el catálogo en Organización, Cálculos y Celebración; permitir favoritos locales y búsqueda por nombre. No depender del color para indicar estados.

Todas las herramientas deberán tener validación en línea, estados vacíos útiles, resultados legibles y acciones de copiar al portapapeles cuando corresponda. Confirmar únicamente acciones destructivas. El botón atrás no debe provocar pérdida de un borrador.

## 5. Herramienta 1 — Contador de letras

### Objetivo

Determinar cuántas piezas de cada carácter deben recortarse para confeccionar títulos, carteles o frases.

### Pantalla

- Campo multilínea «Escribe o pega tu texto».
- Selector de tratamiento: agrupar mayúsculas y minúsculas (predeterminado) o distinguirlas.
- Opción «Unificar letras con tilde» (desactivada por defecto); al activarla, Á→A, É→E, Í→I, Ó→O, Ú→U, Ü→U; Ñ se mantiene independiente de N.
- Opciones «Incluir números» e «Incluir signos» (desactivadas por defecto).
- Orden alfabético predeterminado, con opción de ordenar por cantidad descendente.
- Resumen con total de piezas y caracteres distintos; cuadrícula de letras grandes con su cantidad.
- Acciones: copiar resumen, limpiar texto y editar. Actualizar resultados automáticamente al escribir.

### Reglas

1. Normalizar texto a NFC y segmentar por grafemas, no por unidades UTF-16.
2. Ignorar espacios, tabulaciones y saltos de línea siempre.
3. Aceptar letras Unicode; aplicar las opciones de agrupación y tildes. Contar dígitos decimales y signos de puntuación/símbolos únicamente si las opciones respectivas están habilitadas (documentar el tratamiento de emojis como símbolos).
4. No eliminar letras repetidas. Cada aparición equivale a una pieza.
5. Mostrar total como suma de frecuencias; distinguir caracteres únicos del total.
6. Texto vacío o sin caracteres admitidos: mostrar estado vacío, no error.
7. Límite inicial propuesto: 50 000 grafemas; informar al usuario si se supera sin truncar silenciosamente.

### Ejemplo

Entrada: `El Salmo`, con agrupación de mayúsculas habilitada.

| Letra | Cantidad |
|---|---:|
| A | 1 |
| E | 1 |
| L | 2 |
| M | 1 |
| O | 1 |
| S | 1 |

Total: **7 piezas**, 6 letras distintas. La L aparece dos veces.

Para `Mamá, año 2026!`, con valores predeterminados: M=2, A=2, Á=1, Ñ=1, O=1. Total 7. Con unificación de tildes: A=3, M=2, Ñ=1, O=1. Total 7.

### Contrato de dominio

```dart
class LetterCountResult {
  final Map<String, int> counts;
  final int total;
  // Constructor y métodos de ordenamiento.
}
// countLetters(String text, LetterCountOptions options)
```

## 6. Herramienta 2 — Distribuidor de sobres

### Objetivo

Repartir una serie de sobres de la diócesis en rangos consecutivos, equilibrados, sin superposición ni omisiones.

### Pantalla

- Número inicial (predeterminado 1).
- Número final (predeterminado 1000), ambos inclusive.
- Cantidad de grupos (predeterminado 5).
- Nombres editables: Grupo 1, Grupo 2, etc. Permitir pegar una lista de nombres, uno por línea; al importar, ajustar la cantidad de grupos.
- Botón «Distribuir sobres».
- Resultados por grupo: desde, hasta y cantidad; resumen del total distribuido.
- Campo «Buscar número de sobre» para identificar rápidamente su grupo y rango, una vez calculada la distribución.
- Acciones: copiar toda la distribución, copiar un rango y nueva distribución.

### Algoritmo

```text
total = fin - inicio + 1
base = total ~/ grupos
resto = total % grupos
cursor = inicio
para i desde 0 hasta grupos - 1:
    cantidad = base + (i < resto ? 1 : 0)
    desde = cursor
    hasta = cursor + cantidad - 1
    registrar rango inclusivo
    cursor = hasta + 1
```

Asignar los sobres sobrantes a los primeros grupos, en el orden mostrado. Diferencia máxima de un sobre entre grupos. No materializar todos los números individuales; almacenar únicamente rangos.

### Ejemplo: sobres 1–1000, cinco grupos

| Grupo | Desde | Hasta | Cantidad |
|---|---:|---:|---:|
| Grupo 1 | 1 | 200 | 200 |
| Grupo 2 | 201 | 400 | 200 |
| Grupo 3 | 401 | 600 | 200 |
| Grupo 4 | 601 | 800 | 200 |
| Grupo 5 | 801 | 1000 | 200 |

Ejemplo con sobrantes: 1–12 entre 5 grupos → 1–3, 4–6, 7–8, 9–10, 11–12.

Buscar el sobre 450 en el primer ejemplo devuelve Grupo 3 (401–600).

### Validaciones

- Solo enteros positivos, inicio ≤ fin.
- Grupos entre 1 y 1000; no permitir más grupos que sobres (evita grupos vacíos).
- Número final máximo inicial propuesto: 999 999 999.
- Nombres no vacíos, únicos sin distinguir mayúsculas; conservar orden original.
- Búsqueda fuera del intervalo: «Este sobre no pertenece a la serie distribuida».
- Si se edita algún dato, invalidar el resultado anterior hasta recalcular. Evitar mostrar un resultado desactualizado.

### Contrato de dominio

```dart
class EnvelopeAllocation {
  final String groupId;
  final String groupName;
  final int from;
  final int to;
  int get count => to - from + 1;
}
// distributeEnvelopes(int start, int end, List<Group> groups)
// findGroup(int number, List<EnvelopeAllocation> allocations)
```

## 7. Herramienta 3 — Sorteo sin repetición

### Objetivo

Sortear grupos o personas individualmente para asignar turnos, responsabilidades u otras causas, excluyendo a quienes ya salieron en la misma sesión.

### Configuración

- Nombre del sorteo o motivo, opcional (ej. «Responsables de la colecta»).
- Lista de participantes con agregar, editar y eliminar.
- Entrada individual o pegado masivo, un nombre por línea.
- Permitir desde un participante hasta 1000. Con uno, sale automáticamente al ejecutar la primera extracción.
- Evitar nombres duplicados ignorando mayúsculas y espacios exteriores; si dos personas tienen el mismo nombre, pedir un identificador adicional (ej. Juan P. y Juan R.).
- Botón «Iniciar sorteo». Una vez iniciado, bloquear la edición de participantes para preservar la coherencia del resultado.

### Ejecución

- Mostrar motivo, cantidad inicial, participantes pendientes y participantes sorteados.
- Botón «Sortear siguiente» selecciona exactamente un participante pendiente.
- Mostrar el resultado destacado, con posición de salida y animación breve opcional (respetar reducción de movimiento).
- Historial visible y ordenado por salida (1.º, 2.º, etc.).
- Deshabilitar botón mientras se procesa o anima la extracción, evitando doble toque.
- Al agotarse la lista, mostrar «Sorteo finalizado» y deshabilitar extracción.
- Permitir copiar resultados, reiniciar con los mismos participantes (confirmación) o crear otro sorteo (confirmación si existe uno activo).

### Algoritmo y consistencia

Usar `Random.secure()` de Dart en producción. Seleccionar un índice uniforme entre 0 y `remaining.length - 1`, retirar ese participante y añadirlo al historial. Inyectar la fuente aleatoria en el dominio para pruebas deterministas. No seleccionar de la lista original en cada extracción ni usar tiempos como fuente aleatoria.

```text
si remaining está vacío: no extraer
index = random.nextInt(remaining.length)
selected = remaining.removeAt(index)
history.add(selected)
persistir snapshot completo
publicar resultado
```

Persistir el nuevo estado antes de revelar el ganador; si falla el guardado, mantener el estado anterior y ofrecer reintento. Serializar las operaciones para evitar extracciones concurrentes. La animación no determina el resultado. No prometer certificación de sorteo ni resistencia a manipulación del dispositivo.

### Estados

`draft → active → completed`. Reinicio explícito vuelve a `draft` con los participantes originales. Reabrir la app recupera la sesión activa, el orden de salida y los pendientes. Nunca repetir automáticamente una extracción al restaurar estado.

### Modelo local

```text
RaffleSession
  id, title, status, createdAt, updatedAt
  participants: [{id, name}]
  remainingIds: [id]
  draws: [{participantId, position, drawnAt}]
```

Invariantes: pendientes y sorteados son disjuntos; su unión contiene todos los participantes; IDs únicos; posiciones consecutivas. El MVP mantiene una sesión actual, no un archivo histórico de múltiples sorteos.

## 8. Herramientas adicionales del MVP

Las siete herramientas siguientes son parte del alcance obligatorio, no propuestas futuras. Cada una tendrá su propio módulo, ruta, repositorio cuando corresponda y pruebas. No requieren cuentas ni conexión.

### 8.1 Herramienta 4 — Contador de asistentes (`attendance`)

**Objetivo:** registrar asistencia a misas, reuniones, catequesis y actividades sin identificar individualmente a los asistentes.

- Crear sesión con nombre de actividad y fecha/hora local editable; iniciar en cero.
- Mostrar contador total grande, botones +1 y −1, incrementos opcionales +5 y +10, y deshacer última operación. Nunca bajar de cero.
- Permitir categorías opcionales configurables (p. ej. adultos, niños); si se usan, el total es la suma de categorías, sin contabilizar dos veces. Sin categorías, usar un único contador general.
- Pausar/finalizar, consultar historial por fecha, copiar resumen y eliminar con confirmación. Reiniciar requiere confirmación. No registrar nombres de menores.
- Guardar cada operación y recuperar sesión al reabrir. El doble toque intencional suma dos; no perder operaciones rápidas.
- Modelo: `AttendanceSession(id, title, date, status, categories, counts)` y operaciones con delta y categoría para deshacer. Actualizar en transacción.
- Aceptación: +10, +1, −1 da 10; restar en cero no modifica nada; categorías 20 y 15 dan 35; al reabrir permanece el total.

### 8.2 Herramienta 5 — Organizador de turnos (`service_shifts`)

**Objetivo:** distribuir responsabilidades como limpieza, acogida, colecta o preparación de celebraciones entre grupos o personas.

- Crear plan con nombre, lista ordenada de participantes y lista de turnos (fecha, hora opcional, tarea y cantidad de responsables, inicialmente uno).
- Agregar turnos manualmente o generar fechas recurrentes diarias/semanales dentro de un intervalo, con vista previa antes de guardar.
- Asignación manual o automática rotativa: recorrer participantes en orden, avanzando un cursor por cada plaza asignada. Para plazas del mismo turno no repetir participante. Rechazar turnos con más plazas que participantes disponibles.
- Permitir editar asignaciones, marcar cumplimiento, copiar cronograma, duplicar y guardar planes locales. Advertir si una persona tiene dos turnos en el mismo horario; no asumir duración cuando no se ha indicado.
- Regenerar requiere confirmación y no modifica turnos cumplidos ni asignaciones bloqueadas; conservarlas y contabilizarlas para equilibrar nuevas asignaciones. Para plazas libres, elegir al participante elegible con menos asignaciones acumuladas, desempatar por orden rotativo.
- Modelo: `ShiftPlan`, `Participant`, `Shift(id, date, time, task, slots, assignments, completed, locked)`.
- Aceptación: 7 turnos de una plaza y 5 grupos, inicialmente sin restricciones, producen cargas 2,2,1,1,1; las asignaciones bloqueadas sobreviven a regeneración; advertir coincidencias de horario.

### 8.3 Herramienta 6 — Calculadora de colectas (`collection_calculator`)

**Objetivo:** contar efectivo de una colecta mediante cantidades por denominación, con moneda peruana (PEN).

- Nombre y fecha de colecta. Filas con denominación, cantidad y subtotal; botones +/− y entrada numérica. Monedas: S/ 0.10, 0.20, 0.50, 1, 2, 5; billetes: S/ 10, 20, 50, 100, 200. Admitir denominaciones adicionales configuradas (por ejemplo, S/ 0.05 si corresponde).
- Mostrar subtotales de monedas y billetes y total de efectivo. Opcional: monto de transferencias registrado manualmente, mostrado separado, y total general. No conectar con bancos ni Yape.
- Usar enteros en céntimos: subtotal = denominación × cantidad; sumar sin `double`. Validar cantidades enteras no negativas y montos con máximo dos decimales; aceptar coma o punto decimal sin separadores ambiguos.
- Guardar borrador, finalizar, consultar historial, copiar resumen y eliminar con confirmación. No almacenar datos bancarios ni nombres de donantes.
- Modelo: `CollectionSession(id, title, date, status, denominationCounts, transferCents)`; guardar denominación y cantidad de forma histórica aunque cambie la configuración.
- Aceptación: 3 monedas de S/ 0.50 y 2 billetes de S/ 20 dan S/ 41.50; transferencia de S/ 10 da total general S/ 51.50; cantidades negativas se rechazan.

### 8.4 Herramienta 7 — Checklist de actividades (`checklist`)

**Objetivo:** preparar celebraciones, reuniones y actividades verificando que nada quede pendiente.

- Crear listas con título, fecha opcional y tareas. Agregar, editar, reordenar, eliminar y marcar/desmarcar tareas; permitir notas por tarea.
- Mostrar progreso completadas/total y porcentaje; una lista vacía muestra 0/0 sin división por cero. Filtros: todas, pendientes, completadas.
- Guardar automáticamente; duplicar lista como plantilla reiniciando los estados, copiar resumen y archivar listas terminadas. Confirmar eliminación de listas y permitir deshacer borrado de una tarea mientras permanezca la pantalla.
- Incluir plantillas iniciales editables y opcionales: preparación de misa (coordinar con responsables, revisar materiales, sonido y moniciones), reunión y actividad comunitaria. No imponer procedimientos litúrgicos como obligaciones universales.
- Modelo: `Checklist(id, title, date, archived, items)` y `ChecklistItem(id, text, notes, order, done)`.
- Aceptación: marcar 3 de 5 muestra 60%; reabrir conserva estados; duplicar crea IDs nuevos y cero completadas.

### 8.5 Herramienta 8 — Cronómetro y temporizador (`stopwatch`)

**Objetivo:** controlar tiempos de exposiciones, reuniones y actividades.

- Dos modos: cronómetro ascendente y cuenta regresiva configurable (horas, minutos, segundos; mínimo un segundo).
- Iniciar, pausar, reanudar, reiniciar y registrar vueltas en modo cronómetro. Mostrar tiempo grande y, en cuenta regresiva, tiempo restante y aviso visual al llegar a cero.
- Sonido/vibración opcionales, sujetos a configuración del dispositivo; no solicitar permisos innecesarios. MVP no garantiza alarmas con app cerrada, suspendida o dispositivo apagado.
- No calcular tiempo por cantidad de ticks de UI. Usar reloj monotónico durante ejecución y persistir tiempo acumulado, estado y referencia temporal de pared para recuperación tras cierre. Al restaurar, estimar avance desde la referencia guardada; si el reloj retrocede o presenta incoherencias, mostrar aviso y pedir revisar/restablecer. No contar dos veces un intervalo pausado.
- Modelo: `TimerSession(mode, durationMs, elapsedMs, status, startedAt, laps)`; estado `idle/running/paused/completed`. La cuenta regresiva se limita a cero y el aviso se emite una vez mientras la app está activa.
- Aceptación: pausar conserva tiempo; reanudar suma solo tiempo activo; temporizador de 5 segundos termina en cero; restauración tras cierre refleja tiempo estimado transcurrido.

### 8.6 Herramienta 9 — Calculadora de aportes (`contribution_calculator`)

**Objetivo:** repartir gastos o una meta económica entre grupos/personas y controlar cuánto falta recaudar.

- Crear cálculo con concepto, monto total en PEN y participantes (nombres únicos, al menos uno). Reparto igualitario como modo inicial; permitir ajustar cuotas manualmente si su suma coincide con la meta.
- Repartir en céntimos usando cociente y resto: los primeros participantes reciben un céntimo adicional hasta agotar el resto. Mostrar monto asignado, pagado y pendiente por participante.
- Registrar abonos parciales, con fecha y nota opcional; permitir corregir/eliminar abonos con confirmación. Rechazar abonos negativos; advertir y pedir confirmación para excedentes, mostrando saldo a favor separado del pendiente.
- No cambiar silenciosamente cuotas de participantes con abonos. Si se modifica la meta o los integrantes, mostrar vista previa y requerir confirmación; no permitir eliminar a alguien con abonos sin corregirlos previamente.
- Guardar varios cálculos, copiar resumen e indicar totales de meta, recibido, pendiente y excedente. El pendiente global es la suma de pendientes individuales, no compensar deudas con excedentes ajenos.
- Modelo: `ContributionPlan(id, title, targetCents, shares)`; `Share(participantId, assignedCents, payments)`; `Payment(id, amountCents, date, note)`.
- Aceptación: S/ 100 entre 3 = 33.34, 33.33 y 33.33; un abono de S/ 10 al primero deja S/ 23.34 pendientes para ese participante.

### 8.7 Herramienta 10 — Contador de rosarios (`rosary_counter`)

**Objetivo:** registrar rosarios rezados en una campaña comunitaria, por ejemplo por una intención o meta pastoral.

- Crear campaña con nombre, intención opcional, fecha inicial y meta opcional de rosarios. Mostrar total, progreso hacia meta (si existe) y cantidad restante, limitada a cero.
- Registrar uno o varios rosarios mediante +1 o ingreso de cantidad positiva; fecha editable y grupo opcional. Permitir varios registros por día. Eliminar o corregir registros con confirmación y recalcular total.
- Historial por fecha y grupo, campañas activas/finalizadas, copiar resumen y recuperar datos localmente. No registrar nombres personales por defecto; no confundir rosarios completos con decenas ni presentar el contador como medida de mérito espiritual.
- Modelo: `RosaryCampaign(id, title, intention, target, startDate, status)` y `RosaryEntry(id, campaignId, date, groupName, quantity)`.
- Aceptación: meta 100, registros 12 y 8 muestran 20/100 y 80 restantes; superar meta mantiene total real y restante cero; eliminar 8 devuelve total 12.

## 9. Persistencia local y privacidad

- Preferencias simples y opciones del contador en SharedPreferences; datos de negocio en SQLite con esquema versionado, claves foráneas y migraciones no destructivas.
- Persistir entradas con debounce cuando corresponda; guardar al salir de pantalla y en transiciones críticas. Recalcular resultados derivados al restaurar; conservar el orden exacto de sorteos y registros.
- Usar transacciones para cada extracción, abono, modificación de colecta o conteo. Publicar el estado nuevo solo después de confirmar la operación de base de datos; manejar errores sin perder el último estado confirmado.
- Mantener cada módulo aislado mediante repositorios y tablas propias; sin sincronización remota. Probar migraciones, reinicio de proceso y fallos de escritura.
- Manejar JSON corrupto o versiones desconocidas sin cerrar la aplicación; mostrar aviso y permitir restablecer datos explícitamente. No borrar silenciosamente una sesión dañada.
- Ajuste «Borrar datos locales» con confirmación. Sin datos enviados fuera del dispositivo. El portapapeles se usa solo por acción expresa.
- No añadir permiso INTERNET al manifiesto de release ni SDK remotos. Revisar el manifiesto combinado y la política de backup de Android; deshabilitar backups en nube si se requiere que la información permanezca exclusivamente en el dispositivo (recomendado para este MVP).

## 10. Pruebas y criterios de aceptación

| ID | Caso | Resultado esperado |
|---|---|---|
| L01 | `El Salmo` | 7 piezas; L=2 |
| L02 | `Aa` con/sin agrupación | A=2 / A=1, a=1 |
| L03 | Á y A + tilde combinante | Misma letra normalizada |
| L04 | `Ñ N Á A` unificando tildes | Ñ=1, N=1, A=2 |
| L05 | Espacios, signos, números y emojis | Respeta filtros; espacios nunca cuentan |
| L06 | Texto vacío | Sin resultados y sin excepciones |
| D01 | 1–1000, 5 grupos | Rangos de 200, sin huecos |
| D02 | 1–12, 5 grupos | Cantidades 3,3,2,2,2 |
| D03 | 51–51, 1 grupo | Rango 51–51, cantidad 1 |
| D04 | Inicio mayor al fin, grupos=0 o exceso de grupos | Validación, no distribución |
| D05 | Búsqueda 200, 201, 1001 | Grupo 1, Grupo 2, fuera del rango (D01) |
| D06 | Edición de parámetros tras calcular | Invalida resultado anterior |
| S01 | Sorteo de cinco participantes | Cinco extracciones únicas y finalización |
| S02 | Un participante | Una extracción y finalización |
| S03 | Duplicados / lista vacía | Validación |
| S04 | Cerrar y reabrir después de dos extracciones | Conserva historial y pendientes |
| S05 | Doble toque rápido | Solo una extracción por operación activa |
| S06 | Fallo de persistencia | No revela resultado no guardado |
| S07 | Reinicio cancelado / confirmado | Conserva sesión / restablece lista |
| G01 | Modo avión desde primer inicio | Todas las funciones operativas |
| G02 | Pantalla estrecha y fuente ampliada | Sin desbordamientos; controles accesibles |
| G03 | JSON local inválido | Recuperación controlada sin crash |

Añadir pruebas de propiedades para distribución: suma de cantidades igual al total, rangos contiguos, extremos correctos y diferencia máxima de uno. Para sorteo: ningún participante repetido ni perdido en varias secuencias con RNG de prueba.

### Cobertura adicional obligatoria

Implementar pruebas unitarias y de widgets para todos los casos de aceptación de las herramientas 4–10, incluyendo persistencia tras cierre, estados vacíos, validaciones, edición, eliminación y cálculo de importes exactos. Inyectar reloj y almacenamiento para pruebas de temporizador; probar conflictos de turnos y repartos con restos. Ejecutar una prueba de integración por herramienta en modo avión.

## 11. Plan de implementación

1. Inicializar proyecto, tema, router, registro de herramientas y repositorios locales.
2. Implementar contador de letras, pruebas de Unicode y pantalla.
3. Implementar distribución, búsqueda y pruebas de invariantes.
4. Implementar sorteo, persistencia, control de concurrencia y pruebas de restauración.
5. Implementar contador de asistentes, turnos y checklist.
6. Implementar colectas y aportes con aritmética en céntimos.
7. Implementar cronómetro/temporizador y campañas de rosarios.
8. Integrar historial local por módulo, ajustes, favoritos, búsqueda, portapapeles, accesibilidad y estados de error.
9. Ejecutar análisis estático, pruebas y prueba manual offline en Android; generar APK release.

```bash
flutter pub get
dart format lib test integration_test
flutter analyze
flutter test
# Con dispositivo o emulador disponible:
flutter test integration_test
flutter build apk --release
```

## 12. Definición de terminado

- Las diez herramientas funcionan offline desde el primer inicio.
- Las pruebas de aceptación pasan y `flutter analyze` no informa errores ni advertencias pendientes.
- Los cálculos y sorteos se implementan en Dart puro, no dentro de widgets.
- La app restaura borradores y sorteos activos, y permite copiar resultados.
- El README documenta instalación, ejecución, almacenamiento y cómo añadir una nueva herramienta.
- APK de release generado; configurar firma definitiva antes de distribuir públicamente.

## 13. Evolución futura (no implementar en MVP)

Evaluar conversión de medidas, exportación de resultados a PDF o CSV, historial de múltiples sorteos y catálogo compartido de grupos cuando exista necesidad real. No implementar estas propuestas en la versión 1.1. Mantener enfoque local-first.

## 14. Instrucciones para el agente de desarrollo

Implementar las diez herramientas del MVP siguiendo este documento. Las siete incorporadas en v1.1 son obligatorias; se pueden desarrollar por fases, pero no se consideran opcionales. Antes de codificar, revisar el repositorio existente y no sobrescribir trabajo previo. Si el proyecto está vacío, crear un proyecto Flutter llamado `herramientas_capilla`; usar nombre visible «Herramientas Capilla». Identificador Android provisional: `pe.herramientascapilla.app`, sujeto a confirmación antes de publicar. No incorporar Firebase, backend, APIs ni funciones fuera de alcance. Priorizar corrección de algoritmos, interfaz simple y extensibilidad. Entregar código, pruebas, README y reporte breve de decisiones técnicas, resultados de pruebas y pendientes reales. No afirmar que un comando pasó si no fue ejecutado.

## 15. Decisiones propuestas pendientes de confirmación

Android como primera plataforma; agrupación de mayúsculas por defecto, tildes conservadas, sobrantes asignados a los primeros grupos, persistencia de una sesión actual, límites iniciales y stack de paquetes. Estas decisiones son valores iniciales razonables y modificables. El diseño gráfico y el identificador de paquete son provisionales. Este documento es una especificación, no una aplicación implementada ni una validación de compilación.


### Registro de cambios v1.1

Se incorporan siete herramientas al MVP, se adopta SQLite para registros e historiales, se mantiene SharedPreferences para ajustes y se añade búsqueda y favoritos. Las reglas de reparto, plantillas, límites y comportamiento del temporizador son decisiones propuestas para revisión. No se ha implementado ni compilado el código Flutter.
