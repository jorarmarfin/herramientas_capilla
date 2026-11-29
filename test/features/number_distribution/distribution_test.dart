import 'dart:convert';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/storage/json_document_store.dart';
import 'package:herramientas_capilla/features/number_distribution/data/distribution_repository.dart';
import 'package:herramientas_capilla/features/number_distribution/domain/envelope_distribution.dart';

import '../../helpers/test_app.dart';

List<Group> groups(int n) => [
  for (var i = 1; i <= n; i++) Group(id: 'g$i', name: 'Grupo $i'),
];

void main() {
  test('D01: 1–1000 en 5 grupos → rangos de 200 sin huecos', () {
    final r = distributeEnvelopes(1, 1000, groups(5));
    expect(r.map((a) => (a.from, a.to)), [
      (1, 200),
      (201, 400),
      (401, 600),
      (601, 800),
      (801, 1000),
    ]);
  });

  test('D02: 1–12 en 5 grupos → 3,3,2,2,2', () {
    final r = distributeEnvelopes(1, 12, groups(5));
    expect(r.map((a) => a.count), [3, 3, 2, 2, 2]);
    expect(r.map((a) => a.rangeText), ['1–3', '4–6', '7–8', '9–10', '11–12']);
  });

  test('D03: 51–51 con 1 grupo', () {
    final r = distributeEnvelopes(51, 51, groups(1));
    expect(r.single.from, 51);
    expect(r.single.to, 51);
    expect(r.single.count, 1);
  });

  test('D04: validaciones', () {
    DistributionErrors v(int? s, int? e, int? g) => validateDistribution(
      start: s,
      end: e,
      groupCount: g,
      names: [for (var i = 0; i < (g ?? 0).clamp(0, 5); i++) 'G$i'],
    );
    expect(v(10, 5, 1).end, isNotNull); // inicio > fin
    expect(v(1, 10, 0).groupCount, isNotNull); // grupos = 0
    expect(v(1, 3, 5).groupCount, isNotNull); // más grupos que sobres
    expect(v(0, 10, 1).start, isNotNull); // no positivo
    expect(v(1, kMaxEnvelopeNumber + 1, 1).end, isNotNull);
    expect(v(1, 10, 1001).groupCount, isNotNull);
    expect(v(1, 1000, 5).isValid, isTrue);
    expect(() => distributeEnvelopes(10, 5, groups(1)), throwsArgumentError);
    expect(() => distributeEnvelopes(1, 3, groups(5)), throwsArgumentError);
  });

  test('nombres vacíos o repetidos (sin distinguir mayúsculas)', () {
    final e = validateDistribution(
      start: 1,
      end: 10,
      groupCount: 3,
      names: ['Ana', 'ana ', ''],
    );
    expect(e.names.keys, {1, 2});
  });

  test('D05: búsqueda 200, 201, 1001', () {
    final r = distributeEnvelopes(1, 1000, groups(5));
    expect(findGroup(200, r)?.groupName, 'Grupo 1');
    expect(findGroup(201, r)?.groupName, 'Grupo 2');
    expect(findGroup(450, r)?.rangeText, '401–600');
    expect(findGroup(1001, r), isNull);
    expect(findGroup(0, r), isNull);
  });

  test('rangos enormes sin materializar números', () {
    final r = distributeEnvelopes(1, kMaxEnvelopeNumber, groups(1000));
    expect(r.fold<int>(0, (s, a) => s + a.count), kMaxEnvelopeNumber);
  });

  test('propiedades: suma, contigüidad, extremos y diferencia ≤ 1', () {
    final rnd = Random(42);
    for (var k = 0; k < 500; k++) {
      final start = 1 + rnd.nextInt(100000);
      final total = 1 + rnd.nextInt(5000);
      final end = start + total - 1;
      final n = 1 + rnd.nextInt(min(total, kMaxGroups));
      final r = distributeEnvelopes(start, end, groups(n));
      expect(r.length, n);
      expect(r.first.from, start);
      expect(r.last.to, end);
      expect(r.fold<int>(0, (s, a) => s + a.count), total);
      for (var i = 1; i < r.length; i++) {
        expect(r[i].from, r[i - 1].to + 1);
      }
      final counts = r.map((a) => a.count);
      expect(counts.reduce(max) - counts.reduce(min), lessThanOrEqualTo(1));
      // Sobrantes en los primeros grupos: cantidades no crecientes.
      for (var i = 1; i < r.length; i++) {
        expect(r[i].count, lessThanOrEqualTo(r[i - 1].count));
      }
    }
  });

  test('resumen copiable', () {
    final s = allocationsSummary(distributeEnvelopes(1, 12, groups(5)));
    expect(s, contains('Grupo 1: 1 al 3 (3 sobres)'));
  });

  test('resumen solo por cantidad con lo que se reparte', () {
    final s = allocationsSummary(
      distributeEnvelopes(1, 12, groups(5)),
      item: 'panes',
      mode: DistributionMode.quantity,
    );
    expect(s, startsWith('Distribución de panes'));
    expect(s, contains('12 panes · 5 grupos'));
    expect(s, contains('Grupo 1: 3 panes'));
    expect(s, isNot(contains(' al ')));
  });

  test('el aviso de más grupos usa el nombre de lo que se reparte', () {
    final e = validateDistribution(
      start: 1,
      end: 3,
      groupCount: 5,
      names: List.generate(5, (i) => 'G$i'),
      item: 'velas',
    );
    expect(e.groupCount, contains('que velas'));
  });

  test('borrador v1 (solo sobres numerados) se sigue leyendo', () {
    final d = DistributionDraft.fromJson({
      'v': 1,
      'start': '1',
      'end': '50',
      'names': ['A', 'B'],
      'calculated': true,
    });
    expect(d.item, 'sobres');
    expect(d.mode, DistributionMode.numbered);
    final again = DistributionDraft.fromJson(
      DistributionDraft(
        id: 'x',
        title: 'Rifas',
        createdAt: DateTime(2026, 11, 28),
        item: 'rifas',
        mode: DistributionMode.quantity,
        end: '30',
        names: const ['A'],
      ).toJson(),
    );
    expect(again.item, 'rifas');
    expect(again.mode, DistributionMode.quantity);
  });

  test(
    'migración v14: la distribución única pasa a «Mi distribución»',
    () async {
      final db = await openTestDatabase();
      await db.insert(kDistributionTable, {
        'id': 'current',
        'json': jsonEncode({
          'v': 2,
          'item': 'panes',
          'mode': 'quantity',
          'start': '1',
          'end': '12',
          'names': ['A', 'B'],
          'calculated': true,
        }),
        'updated_at': 1000,
      });
      await migrateDistributionToMultiple(db);
      final repo = DistributionRepository(db);
      final all = await repo.list();
      expect(all, hasLength(1));
      final d = (all.single as DocumentLoaded<DistributionDraft>).value;
      expect(d.id, isNot('current'));
      expect(d.title, kDefaultDistributionTitle);
      expect(d.item, 'panes');
      expect(d.mode, DistributionMode.quantity);
      expect(d.result()!.map((a) => a.count), [6, 6]);
      expect(
        await repo.load('current'),
        isA<DocumentMissing<DistributionDraft>>(),
      );
    },
  );

  test('repositorio guarda varias y la última usada va primero', () async {
    final db = await openTestDatabase();
    final repo = DistributionRepository(db);
    final a = DistributionDraft.create(title: 'A', now: DateTime(2026));
    final b = DistributionDraft.create(title: 'B', now: DateTime(2026));
    await repo.save(a);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.save(b);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await repo.save(a.copyWith(item: 'rifas'));
    final titles = [
      for (final l in await repo.list())
        (l as DocumentLoaded<DistributionDraft>).value.title,
    ];
    expect(titles, ['A', 'B']);
    await repo.delete(a.id);
    expect(await repo.list(), hasLength(1));
  });
}
