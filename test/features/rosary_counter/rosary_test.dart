import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/rosary_counter/data/rosary_repository.dart';
import 'package:herramientas_capilla/features/rosary_counter/domain/rosary.dart';

import '../../helpers/test_app.dart';

void main() {
  late RosaryRepository repo;
  final start = DateTime(2026, 11, 1);
  setUp(() async => repo = RosaryRepository(await openTestDatabase()));

  test('meta 100, registros 12 y 8 → 20/100 y 80 restantes; '
      'eliminar 8 devuelve 12', () async {
    final id = await repo.create(
      title: 'Por las familias',
      target: 100,
      startDate: start,
    );
    await repo.addEntry(id, date: DateTime(2026, 11, 2), quantity: 12);
    final c = await repo.addEntry(id, date: DateTime(2026, 11, 3), quantity: 8);
    expect(c.progress.toString(), '20/100');
    expect(c.progress.remaining, 80);
    final eight = c.entries.firstWhere((e) => e.quantity == 8);
    final after = await repo.deleteEntry(id, eight.id);
    expect(after.total, 12);
  });

  test('superar la meta mantiene total real y restante cero', () async {
    final id = await repo.create(title: 'X', target: 10, startDate: start);
    final c = await repo.addEntry(id, date: start, quantity: 15);
    expect(c.total, 15);
    expect(c.progress.remaining, 0);
    expect(c.progress.reached, isTrue);
    expect(c.progress.fraction, 1.0);
  });

  test('sin meta no hay restante', () async {
    final id = await repo.create(title: 'X', startDate: start);
    final c = await repo.addEntry(id, date: start, quantity: 3);
    expect(c.progress.remaining, isNull);
    expect(c.progress.toString(), '3');
  });

  test('varios registros por día, por grupo, corregir y finalizar', () async {
    final id = await repo.create(title: 'X', startDate: start);
    await repo.addEntry(
      id,
      date: DateTime(2026, 11, 5, 8),
      quantity: 1,
      groupName: 'Legión',
    );
    await repo.addEntry(
      id,
      date: DateTime(2026, 11, 5, 19),
      quantity: 2,
      groupName: 'Legión',
    );
    var c = await repo.addEntry(id, date: DateTime(2026, 11, 6), quantity: 4);
    expect(c.entriesByDay.length, 2);
    expect(c.entriesByDay.first.$1, DateTime(2026, 11, 6));
    expect(c.totalsByGroup, {'Legión': 3, 'Sin grupo': 4});
    final e = c.entries.firstWhere((e) => e.quantity == 4);
    c = await repo.updateEntry(
      RosaryEntry(
        id: e.id,
        campaignId: id,
        date: e.date,
        quantity: 5,
        groupName: 'Jóvenes',
      ),
    );
    expect(c.total, 8);
    c = await repo.update(id, status: CampaignStatus.finished);
    expect(c.status, CampaignStatus.finished);
    expect((await repo.list()).single.progress.total, 8);
  });

  test('cantidades no positivas se rechazan', () async {
    final id = await repo.create(title: 'X', startDate: start);
    expect(
      () => repo.addEntry(id, date: start, quantity: 0),
      throwsArgumentError,
    );
    expect(parsePositiveInt('0'), isNull);
    expect(parsePositiveInt('-2'), isNull);
    expect(parsePositiveInt('5'), 5);
  });

  test('eliminar campaña borra sus registros (cascada)', () async {
    final id = await repo.create(title: 'X', startDate: start);
    await repo.addEntry(id, date: start, quantity: 1);
    await repo.delete(id);
    expect(await repo.load(id), isNull);
    expect(await repo.list(), isEmpty);
  });

  test('resumen copiable', () async {
    final id = await repo.create(
      title: 'Adviento',
      intention: 'Paz',
      target: 50,
      startDate: start,
    );
    final c = await repo.addEntry(id, date: start, quantity: 5);
    final text = campaignSummaryText(c);
    expect(text, contains('Intención: Paz'));
    expect(text, contains('Restantes: 45'));
  });
}
