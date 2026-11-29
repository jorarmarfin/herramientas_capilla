import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/storage/preferences_store.dart';

import 'package:herramientas_capilla/features/rosary_counter/data/rosary_repository.dart';
import 'package:herramientas_capilla/features/rosary_counter/presentation/providers/rosary_providers.dart';

import 'package:herramientas_capilla/features/chapel_groups/data/chapel_groups_repository.dart';

import 'package:herramientas_capilla/core/providers/storage_providers.dart';

import '../helpers/test_app.dart';

Future<void> open(
  WidgetTester tester,
  String route, {
  PreferencesStore? prefs,
}) async {
  await pumpTestApp(tester, initialLocation: route, prefs: prefs);
  await settleReal(tester);
}

Future<void> enter(WidgetTester tester, String label, String text) async {
  await tester.enterText(find.widgetWithText(TextField, label), text);
  await tester.pump();
}

void main() {
  testWidgets('Contador de letras: estado vacío, conteo y persistencia', (
    tester,
  ) async {
    final prefs = InMemoryPreferencesStore();
    await open(tester, '/herramientas/contador-letras', prefs: prefs);
    expect(find.text('Aún no hay letras para contar'), findsOneWidget);

    await enter(tester, 'Escribe o pega tu texto', 'El Salmo');
    await tester.pumpAndSettle();
    expect(find.text('Σ Total de piezas: 7'), findsOneWidget);
    expect(find.text('6 distintos'), findsOneWidget);
    expect(find.text('×2'), findsOneWidget);

    // El borrador se guarda (debounce).
    await tester.pump(const Duration(milliseconds: 600));
    await settleReal(tester);
    expect(await prefs.getString('letter_counter.text'), 'El Salmo');
  });

  testWidgets('Distribución numerada: distribuye, busca e invalida al editar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, '/herramientas/distribucion');
    await tapReal(tester, find.byIcon(Icons.call_split_rounded));
    expect(find.text('Desde 401 hasta 600 · 200 sobres'), findsOneWidget);

    await enter(tester, 'Buscar un número', '450');
    await tester.pumpAndSettle();
    expect(find.text('N.º 450 → Grupo 3'), findsOneWidget);
    await enter(tester, 'Buscar un número', '1001');
    await tester.pumpAndSettle();
    expect(
      find.text('Este número no pertenece a la serie distribuida'),
      findsOneWidget,
    );

    // D06: editar invalida el resultado.
    await enter(tester, 'Número final', '12');
    await tester.pumpAndSettle();
    expect(find.text('Resultado'), findsNothing);

    // D04: validación.
    await enter(tester, 'Número final', '3');
    await tapReal(tester, find.byIcon(Icons.call_split_rounded));
    expect(find.textContaining('No puede haber más grupos'), findsOneWidget);
    expect(find.text('Resultado'), findsNothing);
  });

  testWidgets('Distribución solo por cantidad, con nombre libre', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, '/herramientas/distribucion');
    await enter(tester, '¿Qué se reparte?', 'panes');
    await tapReal(tester, find.text('Solo cantidad'));
    expect(find.text('Número inicial'), findsNothing);
    await enter(tester, 'Cantidad total de panes', '12');
    await tapReal(tester, find.byIcon(Icons.call_split_rounded));
    expect(
      find.text('Total distribuido: 12 panes en 5 grupos'),
      findsOneWidget,
    );
    expect(find.text('3 panes'), findsNWidgets(2));
    expect(find.text('2 panes'), findsNWidgets(3));
    expect(find.text('Buscar un número'), findsNothing);
  });

  testWidgets('Distribución: varias guardadas, crear y cambiar entre ellas', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, '/herramientas/distribucion');
    expect(find.text('Mi distribución'), findsOneWidget);
    await enter(tester, '¿Qué se reparte?', 'rifas');
    await tester.pump(const Duration(milliseconds: 500));
    await settleReal(tester);

    // Nueva: la anterior queda guardada.
    await tapReal(tester, find.byTooltip('Mis distribuciones'));
    await tapReal(tester, find.text('Nueva'));
    await enter(tester, 'Nombre de la distribución', 'Panes del compartir');
    await tapReal(tester, find.text('Crear'));
    expect(find.text('Panes del compartir'), findsOneWidget);
    expect(find.text('rifas'), findsNothing);

    await tapReal(tester, find.byTooltip('Mis distribuciones'));
    expect(find.text('Mi distribución'), findsOneWidget);
    expect(find.text('Panes del compartir'), findsWidgets);
    await tapReal(tester, find.text('Mi distribución'));
    expect(find.text('rifas'), findsOneWidget);

    // Borrar la que no está abierta desde la lista.
    await tapReal(tester, find.byTooltip('Mis distribuciones'));
    await tapReal(tester, find.byTooltip('Borrar Panes del compartir'));
    await tapReal(tester, find.text('Borrar'));
    expect(find.text('Panes del compartir'), findsNothing);
  });

  testWidgets('Calendario POA: crea actividad, la marca y comparte', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 2400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await open(tester, '/herramientas/calendario');
    expect(find.text('Arma el plan de actividades'), findsOneWidget);

    await tapReal(tester, find.text('Nueva actividad'));
    await tapReal(tester, find.text('Guardar actividad'));
    expect(find.text('Escribe el nombre de la actividad'), findsOneWidget);
    await enter(tester, 'Actividad', 'Misa de aniversario');
    await tapReal(tester, find.text('Todo el día')); // pasa a 19:00
    expect(find.text('19:00'), findsOneWidget);
    await enter(tester, 'Lugar (opcional)', 'Capilla');
    await tapReal(tester, find.text('Guardar actividad'));

    expect(find.text('Misa de aniversario'), findsOneWidget);
    expect(find.text('19:00'), findsOneWidget);
    expect(find.text('Capilla'), findsOneWidget);

    await tapReal(
      tester,
      find.byTooltip('Marcar «Misa de aniversario» como realizada'),
    );
    expect(
      find.byTooltip('Marcar «Misa de aniversario» como pendiente'),
      findsOneWidget,
    );

    await tapReal(tester, find.byTooltip('Compartir calendario'));
    expect(find.text('Compartir calendario'), findsWidgets);
    expect(find.text('1 actividad'), findsOneWidget);
    expect(find.text('Enviar por WhatsApp'), findsOneWidget);
    expect(find.text('Archivo para Google Calendar (.ics)'), findsOneWidget);
  });

  testWidgets('Sorteo: crea con nombre, agrega, inicia, sortea y finaliza', (
    tester,
  ) async {
    await open(tester, '/herramientas/sorteo');
    expect(find.text('Aún no tienes sorteos'), findsOneWidget);
    await tapReal(tester, find.text('Nuevo sorteo'));
    await tapReal(tester, find.text('Guardar'));
    expect(find.text('Ponle un nombre al sorteo'), findsOneWidget);
    await enter(tester, 'Nombre del sorteo', 'Lecturas del domingo');
    await tapReal(tester, find.text('Guardar'));
    await settleReal(tester);
    expect(find.text('Lecturas del domingo'), findsOneWidget);
    await enter(tester, 'Nombre de persona o grupo', 'Ana');
    await tapReal(tester, find.byTooltip('Agregar participante'));
    await enter(tester, 'Nombre de persona o grupo', ' ana ');
    await tapReal(tester, find.byTooltip('Agregar participante'));
    expect(find.textContaining('ya está en la lista'), findsOneWidget);
    await enter(tester, 'Nombre de persona o grupo', 'Beto');
    await tapReal(tester, find.byTooltip('Agregar participante'));
    expect(find.text('Participantes (2)'), findsOneWidget);

    await tapReal(tester, find.text('Iniciar sorteo'));
    expect(find.text('Pendientes: 2'), findsOneWidget);

    // Con dos participantes basta un giro: el otro queda último solo.
    await tapReal(tester, find.text('Sortear siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await settleReal(tester);
    expect(find.text('1.º en salir'), findsOneWidget);
    expect(find.text('Sorteo finalizado'), findsOneWidget);
    expect(find.textContaining('sin necesidad de sortear'), findsOneWidget);
    expect(find.text('Sortear siguiente'), findsNothing);

    // Vuelve a la lista: el sorteo quedó guardado y se puede borrar.
    await tapReal(tester, find.byType(BackButton));
    expect(find.text('Lecturas del domingo'), findsOneWidget);
    expect(find.text('WhatsApp'), findsOneWidget);
    await tapReal(tester, find.byTooltip('Borrar Lecturas del domingo'));
    await tapReal(tester, find.text('Borrar'));
    expect(find.text('Aún no tienes sorteos'), findsOneWidget);
  });

  testWidgets('Sorteo de mis grupos: elige grupos y sortea', (tester) async {
    final container = await pumpTestApp(
      tester,
      initialLocation: '/herramientas/sorteo',
    );
    await tester.runAsync(() async {
      final db = (await container.read(appDatabaseProvider.future)).db;
      final repo = ChapelGroupsRepository(db);
      for (final g in ['Grupo 1', 'Grupo 2', 'Grupo 3']) {
        await repo.create(g);
      }
    });
    container.invalidate(chapelGroupsProvider);
    await settleReal(tester);

    await tapReal(tester, find.text('Nuevo sorteo'));
    await enter(tester, 'Nombre del sorteo', 'Monitores de diciembre');
    await tapReal(tester, find.text('De mis grupos'));
    await tapReal(tester, find.text('Elegir grupos'));
    expect(find.text('¿Qué grupos participan?'), findsOneWidget);
    await tapReal(tester, find.text('Grupo 2')); // desmarca uno
    await tapReal(tester, find.text('Usar 2 grupos'));
    await settleReal(tester);

    expect(find.text('Grupos participantes (2)'), findsOneWidget);
    expect(find.text('Grupo 1'), findsOneWidget);
    expect(find.text('Grupo 3'), findsOneWidget);
    expect(find.text('Agregar de mis grupos'), findsOneWidget);
    expect(find.text('Nombre de persona o grupo'), findsNothing);

    await tapReal(tester, find.text('Iniciar sorteo'));
    await tapReal(tester, find.text('Sortear siguiente'));
    await tester.pump(const Duration(seconds: 1));
    await settleReal(tester);
    expect(find.text('1.º en salir'), findsOneWidget);
  });

  testWidgets('Asistencia: +10, +1, −1 da 10', (tester) async {
    await open(tester, '/herramientas/asistencia');
    expect(find.text('Sin sesiones de asistencia'), findsOneWidget);
    await tapReal(tester, find.text('Nueva sesión'));
    await enter(tester, 'Actividad', 'Misa dominical');
    await tapReal(tester, find.text('Crear'));
    await settleReal(tester);

    await tapReal(tester, find.bySemanticsLabel('Sumar 10'));
    await tapReal(tester, find.bySemanticsLabel('Sumar 1'));
    await tapReal(tester, find.bySemanticsLabel('Restar 1'));
    expect(find.bySemanticsLabel('Total de asistentes: 10'), findsOneWidget);

    await tapReal(tester, find.text('Deshacer'));
    expect(find.bySemanticsLabel('Total de asistentes: 11'), findsOneWidget);
  });

  testWidgets('Turnos: crea plan y muestra estado vacío', (tester) async {
    await open(tester, '/herramientas/turnos');
    expect(find.text('Sin planes de turnos'), findsOneWidget);
    await tapReal(tester, find.text('Nuevo plan'));
    await enter(tester, 'Nombre del plan', 'Limpieza');
    await tapReal(tester, find.text('Guardar'));
    await settleReal(tester);
    expect(find.text('Sin turnos'), findsOneWidget);
    expect(find.text('Participantes (0)'), findsOneWidget);
  });

  testWidgets('Colectas: suma por denominación en céntimos', (tester) async {
    await open(tester, '/herramientas/colectas');
    await tapReal(tester, find.text('Nueva colecta'));
    await enter(tester, 'Nombre', 'Misa 10 a. m.');
    await tapReal(tester, find.text('Crear'));
    await settleReal(tester);

    for (var i = 0; i < 3; i++) {
      await tapReal(tester, find.byTooltip('Sumar S/ 0.50'));
    }
    await tapReal(tester, find.byTooltip('Sumar S/ 20.00'));
    await tapReal(tester, find.byTooltip('Sumar S/ 20.00'));
    expect(find.text('= S/ 40.00'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Total efectivo'),
      200,
      scrollable: mainScrollable(),
    );
    expect(find.text('S/ 1.50'), findsOneWidget); // monedas
    expect(find.text('S/ 41.50'), findsOneWidget); // total efectivo
  });

  testWidgets('Checklist: plantilla, marcar y progreso', (tester) async {
    await open(tester, '/herramientas/checklist');
    await tapReal(tester, find.text('Nueva lista'));
    await tapReal(tester, find.text('Lista vacía'));
    await tapReal(tester, find.text('Preparación de misa').last);
    await tapReal(tester, find.text('Crear'));
    await settleReal(tester);
    expect(find.text('0/4 completadas'), findsOneWidget);

    await tapReal(tester, find.text('Revisar materiales'));
    expect(find.text('1/4 completadas'), findsOneWidget);
    expect(find.text('25 %'), findsOneWidget);
  });

  testWidgets('Cronómetro: modos y pausa', (tester) async {
    await open(tester, '/herramientas/cronometro');
    expect(find.text('00:00.0'), findsOneWidget);
    await tapReal(tester, find.text('Regresiva'));
    expect(find.text('Tiempo restante'), findsOneWidget);
    expect(find.text('05:00'), findsOneWidget);
    await tapReal(tester, find.text('Cronómetro').last);
    await tapReal(tester, find.text('Iniciar'));
    await tapReal(tester, find.text('Pausar'));
    expect(find.text('Reanudar'), findsOneWidget);
  });

  testWidgets('Aportes: reparto 100 entre 3', (tester) async {
    await open(tester, '/herramientas/aportes');
    await tapReal(tester, find.text('Nuevo cálculo'));
    await enter(tester, 'Concepto', 'Flores');
    await enter(tester, 'Monto total (S/)', '100');
    await enter(tester, 'Participantes (uno por línea)', 'Ana\nBeto\nCarla');
    await tapReal(tester, find.text('Crear'));
    await settleReal(tester);
    expect(find.textContaining('Cuota S/ 33.34'), findsOneWidget);
    expect(find.textContaining('Cuota S/ 33.33'), findsNWidgets(2));
  });

  testWidgets('Rosarios: campaña con meta y +1', (tester) async {
    await open(tester, '/herramientas/rosarios');
    await tapReal(tester, find.text('Nueva campaña'));
    await enter(tester, 'Nombre de la campaña', 'Adviento');
    await enter(tester, 'Meta de rosarios (opcional)', '100');
    await tapReal(tester, find.text('Guardar'));
    await settleReal(tester);
    await tapReal(tester, find.text('+1 rosario'));
    expect(find.text('1/100'), findsOneWidget);
    expect(find.text('99 restantes para la meta'), findsOneWidget);
  });

  testWidgets('Comisiones: grupos, áreas, asignar en orden y rotar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(800, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final container = await pumpTestApp(
      tester,
      initialLocation: '/herramientas/comisiones',
    );
    await tester.runAsync(() async {
      final repo = await container.read(chapelGroupsRepositoryProvider.future);
      for (final g in ['Grupo 1', 'Grupo 2', 'Grupo 3']) {
        await repo.create(g);
      }
    });
    container.invalidate(chapelGroupsProvider);
    await settleReal(tester);
    expect(find.text('Sin comisiones'), findsOneWidget);

    await tapReal(tester, find.text('Nueva comisión'));
    await enter(tester, 'Tarea principal', 'Limpieza de la capilla');
    await tapReal(tester, find.text('Crear'));
    await settleReal(tester);

    for (final area in ['Capilla', 'Cocina', 'Patio']) {
      await tapReal(tester, find.widgetWithText(ActionChip, area));
    }
    expect(find.text('Áreas (3)'), findsOneWidget);
    await tapReal(tester, find.text('Asignar en orden'));
    expect(find.text('Grupo 1'), findsOneWidget);
    expect(find.text('Grupo 3'), findsOneWidget);

    await tapReal(tester, find.text('Rotar grupos'));
    await tapReal(tester, find.text('Rotar'));
    // Capilla ahora tiene el grupo que tenía Patio (Grupo 3).
    final capillaCard = find.ancestor(
      of: find.text('Capilla'),
      matching: find.byType(Card),
    );
    expect(
      find.descendant(of: capillaCard, matching: find.text('Grupo 3')),
      findsOneWidget,
    );

    await tapReal(tester, find.text('Capilla'));
    expect(find.text('1 de 3 áreas hechas'), findsOneWidget);
  });

  testWidgets('Historial muestra registros de los módulos', (tester) async {
    final container = await pumpTestApp(tester, initialLocation: '/historial');
    await tester.runAsync(() async {
      final repo = await container.read(rosaryRepositoryProvider.future);
      await repo.create(title: 'Mes de María', startDate: DateTime(2026, 5, 1));
    });
    container.invalidate(rosaryListProvider);
    await settleReal(tester);
    expect(find.text('Mes de María'), findsOneWidget);
    await tapReal(tester, find.text('Mes de María'));
    expect(find.text('rosarios completos'), findsOneWidget);
  });
}
