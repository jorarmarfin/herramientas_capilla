import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/storage/preferences_store.dart';
import 'package:herramientas_capilla/core/utils/money.dart';
import 'package:herramientas_capilla/features/collection_calculator/data/collection_repository.dart';
import 'package:herramientas_capilla/features/collection_calculator/domain/collection.dart';

import '../../helpers/test_app.dart';

const coin50 = Denomination(50, DenominationKind.coin);
const bill20 = Denomination(2000, DenominationKind.bill);

void main() {
  group('dinero en céntimos', () {
    test('parseMoneyToCents acepta coma o punto, máx. 2 decimales', () {
      expect(parseMoneyToCents('41.5'), 4150);
      expect(parseMoneyToCents('41,50'), 4150);
      expect(parseMoneyToCents('0.05'), 5);
      expect(parseMoneyToCents('10'), 1000);
      expect(parseMoneyToCents('S/ 10'), 1000);
      expect(parseMoneyToCents('1.000,50'), isNull);
      expect(parseMoneyToCents('1,000.50'), isNull);
      expect(parseMoneyToCents('1.234'), isNull);
      expect(parseMoneyToCents('-5'), isNull);
      expect(parseMoneyToCents(''), isNull);
    });

    test('formatCents', () {
      expect(formatCents(4150), 'S/ 41.50');
      expect(formatCents(5), 'S/ 0.05');
      expect(formatCents(123456789), 'S/ 1 234 567.89');
    });

    test('cantidades: enteros no negativos', () {
      expect(parseQuantity('3'), 3);
      expect(parseQuantity(''), 0);
      expect(parseQuantity('-1'), isNull);
      expect(parseQuantity('1.5'), isNull);
    });
  });

  test('3 monedas de S/ 0.50 + 2 billetes de S/ 20 = S/ 41.50; '
      'transferencia S/ 10 → total general S/ 51.50', () async {
    final repo = CollectionRepository(await openTestDatabase());
    final id = await repo.create('Misa', DateTime(2026, 11, 29));
    await repo.setQuantity(id, coin50, 3);
    var s = await repo.setQuantity(id, bill20, 2);
    expect(s.coinsCents, 150);
    expect(s.billsCents, 4000);
    expect(s.cashCents, 4150);
    expect(formatCents(s.cashCents), 'S/ 41.50');
    s = await repo.update(id, transferCents: parseMoneyToCents('10'));
    expect(s.transferCents, 1000);
    expect(formatCents(s.grandTotalCents), 'S/ 51.50');
    expect((await repo.list()).single.grandTotalCents, 5150);
  });

  test('cantidades negativas se rechazan', () async {
    final repo = CollectionRepository(await openTestDatabase());
    final id = await repo.create('Misa', DateTime(2026, 11, 29));
    expect(() => repo.setQuantity(id, coin50, -1), throwsArgumentError);
    expect(() => repo.update(id, transferCents: -1), throwsArgumentError);
  });

  test('la denominación se guarda históricamente', () async {
    final repo = CollectionRepository(await openTestDatabase());
    final id = await repo.create('Misa', DateTime(2026, 11, 29));
    const custom = Denomination(5, DenominationKind.coin);
    await repo.setQuantity(id, custom, 4);
    final s = (await repo.load(id))!;
    // Aunque la configuración actual no la incluya, sigue visible.
    expect(s.rows(kDefaultDenominations), contains(custom));
    expect(s.cashCents, 20);
  });

  test('finalizar, reabrir y eliminar', () async {
    final repo = CollectionRepository(await openTestDatabase());
    final id = await repo.create('Misa', DateTime(2026, 11, 29));
    var s = await repo.update(id, status: CollectionStatus.finished);
    expect(s.status, CollectionStatus.finished);
    s = await repo.update(id, status: CollectionStatus.draft);
    expect(s.status, CollectionStatus.draft);
    await repo.delete(id);
    expect(await repo.load(id), isNull);
  });

  test('denominaciones adicionales en preferencias', () async {
    final config = DenominationConfig(InMemoryPreferencesStore());
    await config.saveExtras([const Denomination(5, DenominationKind.coin)]);
    final all = await config.all();
    expect(all.length, kDefaultDenominations.length + 1);
  });

  test('resumen copiable', () {
    final s = CollectionSession(
      id: 'x',
      title: 'Misa',
      date: DateTime(2026, 11, 29),
      status: CollectionStatus.draft,
      counts: {coin50: 3, bill20: 2},
      transferCents: 1000,
    );
    final text = collectionSummaryText(s, s.rows(kDefaultDenominations));
    expect(text, contains('Total efectivo: S/ 41.50'));
    expect(text, contains('Total general: S/ 51.50'));
  });
}
