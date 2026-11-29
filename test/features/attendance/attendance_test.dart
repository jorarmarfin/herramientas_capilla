import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/attendance/data/attendance_repository.dart';
import 'package:herramientas_capilla/features/attendance/domain/attendance.dart';

import '../../helpers/test_app.dart';

void main() {
  late AttendanceRepository repo;
  final date = DateTime(2026, 11, 29, 9);

  setUp(() async => repo = AttendanceRepository(await openTestDatabase()));

  test('effectiveDelta nunca baja de cero', () {
    expect(effectiveDelta(0, -1), 0);
    expect(effectiveDelta(3, -5), -3);
    expect(effectiveDelta(3, 10), 10);
  });

  test('+10, +1, −1 da 10', () async {
    final id = await repo.create(title: 'Misa', date: date);
    final cat = (await repo.load(id))!.categories.single.id;
    await repo.applyDelta(id, cat, 10);
    await repo.applyDelta(id, cat, 1);
    final s = await repo.applyDelta(id, cat, -1);
    expect(s.total, 10);
    expect(s.usesCategories, isFalse);
  });

  test('restar en cero no modifica nada ni registra operación', () async {
    final id = await repo.create(title: 'Misa', date: date);
    final cat = (await repo.load(id))!.categories.single.id;
    final s = await repo.applyDelta(id, cat, -1);
    expect(s.total, 0);
    expect(s.operationCount, 0);
  });

  test('categorías 20 y 15 dan 35', () async {
    final id = await repo.create(
      title: 'Catequesis',
      date: date,
      categoryNames: ['Adultos', 'Niños', 'adultos', ' '],
    );
    final s0 = (await repo.load(id))!;
    expect(s0.categories.map((c) => c.name), ['Adultos', 'Niños']);
    await repo.applyDelta(id, s0.categories[0].id, 20);
    final s = await repo.applyDelta(id, s0.categories[1].id, 15);
    expect(s.total, 35);
    expect(s.usesCategories, isTrue);
  });

  test('deshacer última operación y reinicio', () async {
    final id = await repo.create(title: 'Reunión', date: date);
    final cat = (await repo.load(id))!.categories.single.id;
    await repo.applyDelta(id, cat, 5);
    await repo.applyDelta(id, cat, 1);
    var s = await repo.undoLast(id);
    expect(s.total, 5);
    s = await repo.reset(id);
    expect(s.total, 0);
    expect(s.operationCount, 0);
  });

  test('toques rápidos concurrentes no se pierden', () async {
    final id = await repo.create(title: 'Misa', date: date);
    final cat = (await repo.load(id))!.categories.single.id;
    await Future.wait([
      for (var i = 0; i < 20; i++) repo.applyDelta(id, cat, 1),
    ]);
    expect((await repo.load(id))!.total, 20);
  });

  test('al reabrir permanece el total; historial y borrado', () async {
    final db = await openTestDatabase();
    final r1 = AttendanceRepository(db);
    final id = await r1.create(title: 'Misa', date: date);
    final cat = (await r1.load(id))!.categories.single.id;
    await r1.applyDelta(id, cat, 7);
    final r2 = AttendanceRepository(db); // nueva instancia = reapertura
    expect((await r2.load(id))!.total, 7);
    expect((await r2.list()).single.total, 7);
    await r2.setStatus(id, AttendanceStatus.finished);
    expect((await r2.load(id))!.canCount, isFalse);
    await r2.delete(id);
    expect(await r2.list(), isEmpty);
  });

  test('resumen copiable', () async {
    final id = await repo.create(
      title: 'Misa',
      date: date,
      categoryNames: ['Adultos'],
    );
    final s0 = (await repo.load(id))!;
    final s = await repo.applyDelta(id, s0.categories.single.id, 3);
    final text = attendanceSummaryText(s);
    expect(text, contains('Adultos: 3'));
    expect(text, contains('Total: 3'));
  });
}
