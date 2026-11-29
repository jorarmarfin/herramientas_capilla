import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/storage/json_document_store.dart';
import 'package:herramientas_capilla/features/chapel_groups/data/chapel_groups_repository.dart';
import 'package:herramientas_capilla/features/chapel_groups/domain/chapel_group.dart';
import 'package:herramientas_capilla/features/commissions/data/commission_repository.dart';
import 'package:herramientas_capilla/features/commissions/domain/commissions.dart';

import '../../helpers/test_app.dart';

List<CommissionArea> areas(List<String> names) => [
  for (final (i, n) in names.indexed) CommissionArea(id: 'a$i', name: n),
];

void main() {
  test('asignar en orden: Capilla→G1, Cocina→G2, Patio→G3', () {
    final r = assignInOrder(areas(['Capilla', 'Cocina', 'Patio']), [
      'g1',
      'g2',
      'g3',
    ]);
    expect(r.map((a) => a.groupId), ['g1', 'g2', 'g3']);
  });

  test('más áreas que grupos: se reparte cíclicamente', () {
    final r = assignInOrder(areas(['A', 'B', 'C', 'D', 'E']), ['g1', 'g2']);
    expect(r.map((a) => a.groupId), ['g1', 'g2', 'g1', 'g2', 'g1']);
  });

  test('asignar en orden no toca áreas hechas', () {
    final base = areas(['A', 'B', 'C']);
    final withDone = [
      base[0].copyWith(groupId: () => 'gX', done: true),
      base[1],
      base[2],
    ];
    final r = assignInOrder(withDone, ['g1', 'g2']);
    expect(r.map((a) => a.groupId), ['gX', 'g1', 'g2']);
  });

  test(
    'rotar: cada área recibe el grupo del área anterior y reinicia avance',
    () {
      final assigned = [
        for (final a in assignInOrder(areas(['Capilla', 'Cocina', 'Patio']), [
          'g1',
          'g2',
          'g3',
        ]))
          a.copyWith(done: true),
      ];
      final r = rotateGroups(assigned);
      expect(r.map((a) => a.groupId), ['g3', 'g1', 'g2']);
      expect(r.every((a) => !a.done), isTrue);
      // Tres rotaciones vuelven al inicio.
      expect(rotateGroups(rotateGroups(r)).map((a) => a.groupId), [
        'g1',
        'g2',
        'g3',
      ]);
    },
  );

  test('nombres de área únicos', () {
    final list = areas(['Cocina']);
    expect(validateAreaName(' cocina ', list), isNotNull);
    expect(validateAreaName('', list), isNotNull);
    expect(validateAreaName('Patio', list), isNull);
  });

  test('mensaje de WhatsApp con grupos y avance', () {
    final c = Commission(
      id: 'c',
      title: 'Limpieza de la capilla',
      areas: [
        const CommissionArea(
          id: 'a',
          name: 'Capilla',
          groupId: 'g1',
          done: true,
        ),
        const CommissionArea(id: 'b', name: 'Cocina', groupId: 'borrado'),
        const CommissionArea(id: 'd', name: 'Patio'),
      ],
    );
    final text = commissionShareText(c, (id) => id == 'g1' ? 'Grupo 1' : null);
    expect(text, contains('*🧹 Limpieza de la capilla*'));
    expect(text, contains('✅ *Capilla:* Grupo 1'));
    expect(text, contains('*Cocina:* Grupo eliminado'));
    expect(text, contains('*Patio:* Sin asignar'));
    expect(text, contains('Avance: 1/3'));
  });

  test('grupos: crear, validar únicos, ordenar, editar y borrar', () async {
    final repo = ChapelGroupsRepository(await openTestDatabase());
    final g1 = await repo.create('Grupo 1');
    await repo.create('Grupo 2', description: 'Sábados');
    await expectLater(repo.create(' grupo 1 '), throwsArgumentError);
    await expectLater(repo.create(''), throwsArgumentError);
    var list = await repo.list();
    expect(list.map((g) => g.name), ['Grupo 1', 'Grupo 2']);
    await repo.reorder(list.reversed.map((g) => g.id).toList());
    list = await repo.list();
    expect(list.map((g) => g.name), ['Grupo 2', 'Grupo 1']);
    await repo.update(g1, 'Legión de María');
    await expectLater(repo.update(g1, 'grupo 2'), throwsArgumentError);
    await repo.delete(g1);
    expect((await repo.list()).single.name, 'Grupo 2');
    expect(validateGroupName('x' * 61, const []), isNotNull);
  });

  test('comisiones: persistencia y JSON dañado', () async {
    final repo = CommissionRepository(await openTestDatabase());
    final c = Commission(
      id: 'c1',
      title: 'Limpieza',
      date: DateTime(2026, 12, 5),
      areas: areas(['Capilla', 'Cocina']),
    );
    await repo.save(c);
    final loaded = await repo.load('c1') as DocumentLoaded<Commission>;
    expect(loaded.value.areas.map((a) => a.name), ['Capilla', 'Cocina']);
    expect(loaded.value.date, DateTime(2026, 12, 5));
    await repo.store.saveRaw('bad', '{"v":9}');
    expect(
      (await repo.list()).whereType<DocumentCorrupt<Commission>>().length,
      1,
    );
  });
}
