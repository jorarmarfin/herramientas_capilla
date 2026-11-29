import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/service_shifts/data/shift_plan_repository.dart';
import 'package:herramientas_capilla/core/storage/json_document_store.dart';
import 'package:herramientas_capilla/features/service_shifts/domain/service_shifts.dart';

import '../../helpers/test_app.dart';

ShiftPlan plan({int people = 5, List<Shift>? shifts}) => ShiftPlan(
  id: 'plan',
  title: 'Limpieza',
  participants: [
    for (var i = 0; i < people; i++)
      ShiftParticipant(id: 'p$i', name: 'Grupo ${i + 1}'),
  ],
  shifts:
      shifts ??
      [
        for (var d = 1; d <= 7; d++)
          Shift(id: 's$d', date: DateTime(2026, 12, d), task: 'Limpieza'),
      ],
);

void main() {
  test('7 turnos de una plaza y 5 grupos → cargas 2,2,1,1,1', () {
    final p = autoAssign(plan());
    expect(p.loads.values.toList(), [2, 2, 1, 1, 1]);
    expect(p.sortedShifts.map((s) => s.assignments.single), [
      'p0', 'p1', 'p2', 'p3', 'p4', 'p0', 'p1', //
    ]);
  });

  test('no repite participante dentro de un turno', () {
    final p = autoAssign(
      plan(
        people: 3,
        shifts: [
          Shift(
            id: 'a',
            date: DateTime(2026, 12, 1),
            task: 'Acogida',
            slots: 3,
          ),
        ],
      ),
    );
    expect(p.shifts.single.assignments.toSet().length, 3);
  });

  test('rechaza turnos con más plazas que participantes', () {
    expect(
      () => autoAssign(
        plan(
          people: 2,
          shifts: [
            Shift(id: 'a', date: DateTime(2026, 12, 1), task: 'X', slots: 3),
          ],
        ),
      ),
      throwsA(isA<AssignmentError>()),
    );
  });

  test('bloqueados y cumplidos sobreviven a la regeneración y cuentan', () {
    final base = plan(
      shifts: [
        Shift(
          id: 'locked',
          date: DateTime(2026, 12, 1),
          task: 'X',
          assignments: const ['p4'],
          locked: true,
        ),
        Shift(
          id: 'done',
          date: DateTime(2026, 12, 2),
          task: 'X',
          assignments: const ['p4'],
          completed: true,
        ),
        for (var d = 3; d <= 7; d++)
          Shift(id: 's$d', date: DateTime(2026, 12, d), task: 'X'),
      ],
    );
    final p = autoAssign(base);
    expect(p.shifts.firstWhere((s) => s.id == 'locked').assignments, ['p4']);
    expect(p.shifts.firstWhere((s) => s.id == 'done').assignments, ['p4']);
    // p4 ya tiene 2: los 5 libres van a p0..p3 y luego al de menor carga.
    expect(p.loads['p4'], 2);
    expect(p.loads.values.reduce((a, b) => a + b), 7);
    expect(p.loads.values.every((l) => l >= 1 && l <= 2), isTrue);
  });

  test('advierte coincidencias de horario (misma fecha y hora)', () {
    final p = plan(
      shifts: [
        Shift(
          id: 'a',
          date: DateTime(2026, 12, 6),
          time: '10:00',
          task: 'Acogida',
          assignments: const ['p0'],
        ),
        Shift(
          id: 'b',
          date: DateTime(2026, 12, 6),
          time: '10:00',
          task: 'Colecta',
          assignments: const ['p0', 'p1'],
        ),
        Shift(
          id: 'c',
          date: DateTime(2026, 12, 6),
          task: 'Sin hora',
          assignments: const ['p0'],
        ),
        Shift(
          id: 'd',
          date: DateTime(2026, 12, 6),
          time: '12:00',
          task: 'Otra',
          assignments: const ['p0'],
        ),
      ],
    );
    final c = findConflicts(p);
    expect(c.keys.toSet(), {'a', 'b'});
    expect(c['a'], ['Grupo 1']);
  });

  test('generación recurrente semanal con vista previa', () {
    var n = 0;
    final shifts = generateRecurringShifts(
      from: DateTime(2026, 12, 1), // martes
      to: DateTime(2026, 12, 31),
      recurrence: Recurrence.weekly,
      weekdays: {DateTime.sunday},
      time: '08:00',
      task: 'Monaguillos',
      newId: () => 'x${n++}',
    );
    expect(shifts.map((s) => s.date.day), [6, 13, 20, 27]);
    expect(shifts.every((s) => s.time == '08:00'), isTrue);
    final daily = generateRecurringShifts(
      from: DateTime(2026, 12, 1),
      to: DateTime(2026, 12, 3),
      recurrence: Recurrence.daily,
      task: 'X',
    );
    expect(daily.length, 3);
    expect(
      () => generateRecurringShifts(
        from: DateTime(2026, 12, 5),
        to: DateTime(2026, 12, 1),
        recurrence: Recurrence.daily,
        task: 'X',
      ),
      throwsA(isA<AssignmentError>()),
    );
  });

  test('duplicar crea IDs nuevos y turnos sin cumplir', () {
    final original = autoAssign(plan()).copyWith(
      shifts: [
        for (final s in autoAssign(plan()).shifts) s.copyWith(completed: true),
      ],
    );
    final copy = duplicatePlan(original);
    expect(copy.id, isNot(original.id));
    expect(copy.shifts.every((s) => !s.completed), isTrue);
    final oldIds = original.participants.map((p) => p.id).toSet();
    expect(copy.participants.any((p) => oldIds.contains(p.id)), isFalse);
    expect(copy.loads.values.toList(), [2, 2, 1, 1, 1]);
  });

  test('persistencia: guardar, listar y detectar JSON dañado', () async {
    final repo = ShiftPlanRepository(await openTestDatabase());
    await repo.save(autoAssign(plan()));
    final loaded = await repo.load('plan');
    expect(loaded, isA<DocumentLoaded<ShiftPlan>>());
    expect((loaded as DocumentLoaded<ShiftPlan>).value.loads.values.toList(), [
      2,
      2,
      1,
      1,
      1,
    ]);
    await repo.store.saveRaw('bad', '{"v":1}');
    final all = await repo.list();
    expect(all.whereType<DocumentCorrupt<ShiftPlan>>().length, 1);
  });

  test('cronograma copiable', () {
    final text = scheduleText(autoAssign(plan()));
    expect(text, contains('Turnos — Limpieza'));
    expect(text, contains('Grupo 1'));
  });
}
