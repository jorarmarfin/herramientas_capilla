import 'package:flutter/material.dart';
import 'package:herramientas_capilla/app/main_shell.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/app/tool_registry.dart';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:herramientas_capilla/features/attendance/data/attendance_repository.dart';
import 'package:herramientas_capilla/features/attendance/presentation/screens/attendance_list_screen.dart';
import 'package:herramientas_capilla/features/checklist/data/checklist_repository.dart';
import 'package:herramientas_capilla/features/checklist/domain/checklist.dart';
import 'package:herramientas_capilla/features/checklist/presentation/screens/checklist_list_screen.dart';
import 'package:herramientas_capilla/features/collection_calculator/data/collection_repository.dart';
import 'package:herramientas_capilla/features/collection_calculator/domain/collection.dart';
import 'package:herramientas_capilla/features/collection_calculator/presentation/screens/collection_list_screen.dart';
import 'package:herramientas_capilla/features/contribution_calculator/data/contribution_repository.dart';
import 'package:herramientas_capilla/features/contribution_calculator/domain/contributions.dart';
import 'package:herramientas_capilla/features/contribution_calculator/presentation/screens/contribution_list_screen.dart';
import 'package:herramientas_capilla/features/rosary_counter/data/rosary_repository.dart';
import 'package:herramientas_capilla/features/rosary_counter/presentation/screens/rosary_list_screen.dart';
import 'package:herramientas_capilla/features/service_shifts/data/shift_plan_repository.dart';
import 'package:herramientas_capilla/features/service_shifts/domain/service_shifts.dart';
import 'package:herramientas_capilla/features/service_shifts/presentation/screens/shift_plans_screen.dart';

import 'package:herramientas_capilla/core/storage/json_document_store.dart';
import 'package:herramientas_capilla/features/raffle/data/raffle_repository.dart';
import 'package:herramientas_capilla/features/raffle/domain/raffle.dart';
import 'package:herramientas_capilla/features/raffle/presentation/providers/raffle_controller.dart';
import 'package:herramientas_capilla/features/raffle/presentation/screens/raffle_list_screen.dart';

import 'package:herramientas_capilla/features/chapel_groups/data/chapel_groups_repository.dart';
import 'package:herramientas_capilla/features/commissions/data/commission_repository.dart';
import 'package:herramientas_capilla/features/commissions/domain/commissions.dart';
import 'package:herramientas_capilla/features/commissions/presentation/screens/commission_list_screen.dart';

import 'package:herramientas_capilla/core/providers/storage_providers.dart';

import '../helpers/test_app.dart';

/// G02: pantalla estrecha (320 dp) y fuente ampliada ×2 en cada herramienta.
void main() {
  detailTests();
  for (final tool in toolRegistry) {
    testWidgets('G02 sin desbordes: ${tool.title}', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      await pumpTestApp(tester, initialLocation: tool.route);
      await settleReal(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(AppBar), findsOneWidget);
    });
  }

  testWidgets('G02 sin desbordes: Mis grupos', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final container = await pumpTestApp(
      tester,
      initialLocation: '/herramientas/grupos',
    );
    await tester.runAsync(() async {
      final db = (await container.read(appDatabaseProvider.future)).db;
      await ChapelGroupsRepository(db)
          .create('Catequistas de confirmación', description: 'Sábados');
    });
    container.invalidate(chapelGroupsProvider);
    await settleReal(tester);
    expect(tester.takeException(), isNull);
    expect(find.text('Catequistas de confirmación'), findsOneWidget);
  });

  testWidgets('G02 sin desbordes: Historial y Ajustes', (tester) async {
    tester.view.physicalSize = const Size(320 * 3, 640 * 3);
    tester.view.devicePixelRatio = 3;
    tester.platformDispatcher.textScaleFactorTestValue = 2.0;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await pumpTestApp(tester, initialLocation: '/historial');
    await settleReal(tester);
    expect(tester.takeException(), isNull);
    await tapReal(tester, find.text('Ajustes'));
    expect(tester.takeException(), isNull);
  });
}

/// Detalles con datos reales, también en 320 dp y fuente ×2.
Future<String> Function(ProviderContainer c) _seed(
  Future<String> Function(ProviderContainer c) f,
) => f;

final _details = <String, (String, Future<String> Function(ProviderContainer))>{
  'Comisiones': (
    kCommissionsRoute,
    _seed((c) async {
      final db = (await c.read(appDatabaseProvider.future)).db;
      final g = await ChapelGroupsRepository(db)
          .create('Hermandad del Señor de los Milagros');
      final com = Commission(
        id: 'com',
        title: 'Limpieza general de la capilla y ambientes',
        date: DateTime(2026, 12, 5),
        areas: [
          CommissionArea(id: 'a', name: 'Altar y presbiterio', groupId: g),
          const CommissionArea(id: 'b', name: 'Cocina'),
        ],
      );
      await CommissionRepository(db).save(com);
      return com.id;
    }),
  ),
  'Sorteo': (
    kRaffleRoute,
    _seed((c) async {
      final id = await c.read(createRaffleProvider)(
        'Responsables de la colecta dominical de diciembre',
      );
      final r = await c.read(raffleRepositoryProvider.future);
      final e = RaffleEngine();
      final loaded = await r.load(id) as DocumentLoaded<RaffleSession>;
      var s = e.addParticipants(loaded.value, [
        'Hermandad del Señor de los Milagros',
        'Catequesis de confirmación',
      ], DateTime(2026, 11, 28)).session;
      s = e.drawNext(
        e.start(s, DateTime(2026, 11, 28)),
        DateTime(2026, 11, 28),
      );
      await r.save(s);
      return id;
    }),
  ),
  'Asistencia': (
    kAttendanceRoute,
    _seed((c) async {
      final r = await c.read(attendanceRepositoryProvider.future);
      return r.create(
        title: 'Misa dominical de las familias',
        date: DateTime(2026, 11, 29),
        categoryNames: ['Adultos mayores', 'Niños'],
      );
    }),
  ),
  'Turnos': (
    kShiftsRoute,
    _seed((c) async {
      final r = await c.read(shiftPlanRepositoryProvider.future);
      final plan = autoAssign(
        ShiftPlan(
          id: 'p',
          title: 'Limpieza del templo',
          participants: [
            for (var i = 0; i < 3; i++)
              ShiftParticipant(id: 'x$i', name: 'Grupo parroquial $i'),
          ],
          shifts: [
            Shift(
              id: 's',
              date: DateTime(2026, 12, 6),
              time: '10:00',
              task: 'Limpieza general del templo',
              slots: 2,
            ),
          ],
        ),
      );
      await r.save(plan);
      return plan.id;
    }),
  ),
  'Colectas': (
    kCollectionsRoute,
    _seed((c) async {
      final r = await c.read(collectionRepositoryProvider.future);
      final id = await r.create('Misa', DateTime(2026, 11, 29));
      await r.setQuantity(
        id,
        const Denomination(20000, DenominationKind.bill),
        999,
      );
      return id;
    }),
  ),
  'Checklist': (
    kChecklistRoute,
    _seed((c) async {
      final r = await c.read(checklistRepositoryProvider.future);
      return r.create(
        'Preparación de misa',
        date: DateTime(2026, 12, 8),
        items: kChecklistTemplates.first.items,
      );
    }),
  ),
  'Aportes': (
    kContributionsRoute,
    _seed((c) async {
      final r = await c.read(contributionRepositoryProvider.future);
      final p = createContributionPlan(
        title: 'Flores para la fiesta patronal',
        targetCents: 12345678,
        names: ['Hermandad del Señor', 'Catequesis'],
      );
      await r.save(p);
      return p.id;
    }),
  ),
  'Rosarios': (
    kRosaryRoute,
    _seed((c) async {
      final r = await c.read(rosaryRepositoryProvider.future);
      final id = await r.create(
        title: 'Rosario por las familias',
        intention: 'Por la paz',
        target: 1000,
        startDate: DateTime(2026, 11, 1),
      );
      await r.addEntry(
        id,
        date: DateTime(2026, 11, 2),
        quantity: 12,
        groupName: 'Legión de María',
      );
      return id;
    }),
  ),
};

void detailTests() {
  for (final e in _details.entries) {
    testWidgets('G02 detalle sin desbordes: ${e.key}', (tester) async {
      tester.view.physicalSize = const Size(320 * 3, 640 * 3);
      tester.view.devicePixelRatio = 3;
      tester.platformDispatcher.textScaleFactorTestValue = 2.0;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final container = await pumpTestApp(tester, initialLocation: '/inicio');
      final id = await tester.runAsync(() => e.value.$2(container));
      GoRouter.of(tester.element(find.byType(AppBottomNav)))
          .push('${e.value.$1}/$id');
      await settleReal(tester);
      expect(tester.takeException(), isNull);
      expect(find.byType(BackButton), findsOneWidget);
    });
  }
}
