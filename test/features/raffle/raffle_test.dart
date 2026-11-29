import 'dart:convert';
import 'dart:math';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/providers/clock_provider.dart';
import 'package:herramientas_capilla/core/providers/storage_providers.dart';
import 'package:herramientas_capilla/core/storage/json_document_store.dart';
import 'package:herramientas_capilla/features/raffle/data/raffle_repository.dart';
import 'package:herramientas_capilla/features/raffle/domain/raffle.dart';
import 'package:herramientas_capilla/features/raffle/presentation/providers/raffle_controller.dart';

import '../../helpers/test_app.dart';

final t0 = DateTime(2026, 11, 28, 10);

RaffleEngine engine([int seed = 1]) {
  var n = 0;
  return RaffleEngine(random: Random(seed), newId: () => 'p${n++}');
}

RaffleSession withPeople(RaffleEngine e, List<String> names) =>
    e.addParticipants(RaffleSession.empty('s', t0), names, t0).session;

void main() {
  test('S01: cinco participantes → cinco extracciones únicas y fin', () {
    final e = engine();
    var s = e.start(withPeople(e, ['A', 'B', 'C', 'D', 'E']), t0);
    var spins = 0;
    while (s.canDraw) {
      s = e.drawNext(s, t0);
      spins++;
      expect(s.invariantViolation(), isNull);
    }
    expect(s.draws.map((d) => d.participantId).toSet().length, 5);
    expect(spins, 4); // el último no se sortea
    expect(s.status, RaffleStatus.completed);
    expect(s.draws.map((d) => d.position), [1, 2, 3, 4, 5]);
    expect(() => e.drawNext(s, t0), throwsStateError);
  });

  test('S02: un participante sale en la primera extracción', () {
    final e = engine();
    var s = e.start(withPeople(e, ['Único']), t0);
    s = e.drawNext(s, t0);
    expect(s.participant(s.draws.single.participantId).name, 'Único');
    expect(s.status, RaffleStatus.completed);
  });

  test('cuando queda uno solo, sale último sin sortear', () {
    final e = engine();
    var s = e.start(withPeople(e, ['A', 'B', 'C']), t0);
    s = e.drawNext(s, t0);
    expect(s.draws.length, 1);
    expect(s.remainingIds.length, 2);
    s = e.drawNext(s, t0);
    expect(s.draws.map((d) => d.position), [1, 2, 3]);
    expect(s.remainingIds, isEmpty);
    expect(s.status, RaffleStatus.completed);
    expect(s.invariantViolation(), isNull);
  });

  test('S03: duplicados (mayúsculas/espacios) y lista vacía', () {
    final e = engine();
    final r = e.addParticipants(RaffleSession.empty('s', t0), [
      'Juan',
      ' juan ',
      'Juan P.',
      '',
    ], t0);
    expect(r.added, 2);
    expect(r.rejected.keys, ['juan']);
    expect(validateParticipantName('JUAN', r.session.participants), isNotNull);
    expect(() => e.start(RaffleSession.empty('s', t0), t0), throwsStateError);
  });

  test('no se puede editar la lista tras iniciar', () {
    final e = engine();
    final s = e.start(withPeople(e, ['A']), t0);
    expect(() => e.addParticipants(s, ['B'], t0), throwsStateError);
    expect(() => e.removeParticipant(s, 'p0', t0), throwsStateError);
  });

  test('reinicio vuelve a borrador con los mismos participantes', () {
    final e = engine();
    var s = e.start(withPeople(e, ['A', 'B']), t0);
    s = e.drawNext(s, t0);
    s = e.reset(s, t0);
    expect(s.status, RaffleStatus.draft);
    expect(s.participants.length, 2);
    expect(s.draws, isEmpty);
  });

  test('propiedad: nadie repetido ni perdido en muchas secuencias', () {
    for (var seed = 0; seed < 200; seed++) {
      final e = engine(seed);
      final n = 1 + seed % 30;
      var s = e.start(withPeople(e, [for (var i = 0; i < n; i++) 'P$i']), t0);
      while (s.canDraw) {
        s = e.drawNext(s, t0);
      }
      final ids = s.draws.map((d) => d.participantId).toList();
      expect(ids.toSet().length, n);
      expect(ids.toSet(), s.participants.map((p) => p.id).toSet());
      expect(s.invariantViolation(), isNull);
    }
  });

  test('JSON: ida y vuelta; invariantes rotas → FormatException', () {
    final e = engine();
    var s = e.start(withPeople(e, ['A', 'B', 'C']), t0);
    s = e.drawNext(s, t0);
    final back = RaffleSession.fromJson(
      jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
    );
    expect(back.draws.single.participantId, s.draws.single.participantId);
    expect(back.remainingIds, s.remainingIds);

    final broken = s.toJson()..['remainingIds'] = ['p0', 'p1', 'p2'];
    expect(() => RaffleSession.fromJson(broken), throwsFormatException);
    final future = s.toJson()..['v'] = 99;
    expect(() => RaffleSession.fromJson(future), throwsFormatException);
  });

  test('nombre obligatorio y texto para WhatsApp', () {
    expect(validateRaffleTitle('  '), isNotNull);
    expect(validateRaffleTitle('x' * (kMaxRaffleTitleLength + 1)), isNotNull);
    expect(validateRaffleTitle('Colecta'), isNull);

    final e = engine();
    var s = e.start(
      e.addParticipants(RaffleSession.empty('s', t0, title: 'Colecta'), [
        'Ana',
        'Beto',
        'Carla',
      ], t0).session,
      t0,
    );
    s = e.drawNext(s, t0);
    final text = raffleShareText(s);
    expect(text, startsWith('*🎲 Sorteo: Colecta*'));
    expect(text, contains('1.º '));
    expect(text, contains('*Pendientes:*'));
    expect(RaffleSession.empty('x', t0).displayTitle, 'Sorteo sin nombre');
  });

  test('tipo de sorteo: se guarda; los antiguos se leen como libres', () {
    final s = RaffleSession.empty(
      'g',
      t0,
      title: 'Lecturas',
      kind: RaffleKind.groups,
    );
    final back = RaffleSession.fromJson(
      jsonDecode(jsonEncode(s.toJson())) as Map<String, dynamic>,
    );
    expect(back.kind, RaffleKind.groups);
    final legacy = s.toJson()..remove('kind');
    expect(RaffleSession.fromJson(legacy).kind, RaffleKind.free);
    expect(raffleShareText(back), contains('grupos participantes'));
  });

  group('varios sorteos con persistencia', () {
    late ProviderContainer container;

    setUp(() {
      final parent = createTestContainer();
      addTearDown(parent.dispose);
      container = ProviderContainer(
        parent: parent,
        overrides: [
          raffleEngineProvider.overrideWithValue(engine()),
          clockProvider.overrideWithValue(() => t0),
        ],
      );
      addTearDown(container.dispose);
    });

    Future<(String, RaffleController)> create([String name = 'Sorteo']) async {
      final id = await container.read(createRaffleProvider)(name);
      await container.read(raffleControllerProvider(id).future);
      return (id, container.read(raffleControllerProvider(id).notifier));
    }

    RaffleSession sessionOf(String id) =>
        container.read(raffleControllerProvider(id)).value!.session!;

    test('crea, lista y borra varios sorteos independientes', () async {
      final (a, ca) = await create('Colecta');
      final (b, cb) = await create('Lecturas');
      await ca.addParticipants(['Ana', 'Beto']);
      await cb.addParticipants(['Carla']);
      final list = await container.read(raffleListProvider.future);
      final names = list
          .whereType<DocumentLoaded<RaffleSession>>()
          .map((d) => d.value.title)
          .toSet();
      expect(names, {'Colecta', 'Lecturas'});
      expect(sessionOf(a).participants.length, 2);
      expect(sessionOf(b).participants.length, 1);

      await ca.delete();
      final after = await container.read(raffleListProvider.future);
      expect(after.length, 1);
      expect(
        container.read(raffleControllerProvider(a)).value!.missing,
        isTrue,
      );
      expect(
        () => container.read(createRaffleProvider)('  '),
        throwsArgumentError,
      );
    });

    test('S04: cerrar y reabrir tras dos extracciones conserva todo', () async {
      final (id, c) = await create();
      await c.addParticipants(['A', 'B', 'C', 'D']);
      await c.start();
      await c.drawNext();
      await c.drawNext();
      final before = sessionOf(id);

      // «Reabrir»: nueva instancia del controlador sobre la misma base.
      container.invalidate(raffleControllerProvider(id));
      final after = (await container.read(raffleControllerProvider(id).future))
          .session!;
      expect(
        after.draws.map((d) => d.participantId),
        before.draws.map((d) => d.participantId),
      );
      expect(after.remainingIds, before.remainingIds);
      expect(after.draws.length, 2); // no repite extracción al restaurar
    });

    test('S05: doble toque rápido → una sola extracción', () async {
      final (id, c) = await create();
      await c.addParticipants(['A', 'B', 'C']);
      await c.start();
      final results = await Future.wait([c.drawNext(), c.drawNext()]);
      expect(results.whereType<RaffleDraw>().length, 1);
      expect(sessionOf(id).draws.length, 1);
    });

    test('S06: fallo de persistencia no revela resultado', () async {
      final (id, c) = await create();
      await c.addParticipants(['A', 'B']);
      await c.start();
      final appDb = await container.read(appDatabaseProvider.future);
      await appDb.db.execute('DROP TABLE $kRaffleTable');
      await expectLater(c.drawNext(), throwsA(anything));
      final s = sessionOf(id);
      expect(s.draws, isEmpty);
      expect(s.remainingIds.length, 2);
    });

    test('S07: reinicio confirmado restablece la lista', () async {
      final (id, c) = await create();
      await c.addParticipants(['A', 'B']);
      await c.start();
      await c.drawNext();
      await c.reset();
      final s = sessionOf(id);
      expect(s.status, RaffleStatus.draft);
      expect(s.participants.length, 2);
    });

    test(
      'sorteo de grupos se crea con los grupos como participantes',
      () async {
        final id = await container.read(createRaffleProvider)(
          'Lecturas',
          kind: RaffleKind.groups,
          participants: ['Grupo 1', 'Grupo 2', 'grupo 1'],
        );
        final s = (await container.read(raffleControllerProvider(id).future))
            .session!;
        expect(s.kind, RaffleKind.groups);
        expect(s.participants.map((p) => p.name), ['Grupo 1', 'Grupo 2']);
      },
    );

    test('renombrar exige nombre', () async {
      final (id, c) = await create('Viejo');
      await c.rename('Nuevo');
      expect(sessionOf(id).title, 'Nuevo');
      await expectLater(c.rename(''), throwsArgumentError);
    });

    test('G03: JSON corrupto → aviso, sin borrar hasta confirmar', () async {
      final repo = await container.read(raffleRepositoryProvider.future);
      await repo.saveRaw('roto', '{no es json');
      final v = await container.read(raffleControllerProvider('roto').future);
      expect(v.corrupt, isTrue);
      expect(await repo.load('roto'), isA<DocumentCorrupt<RaffleSession>>());
      final list = await container.read(raffleListProvider.future);
      expect(list.whereType<DocumentCorrupt<RaffleSession>>().length, 1);
      await container.read(raffleControllerProvider('roto').notifier).delete();
      expect(await repo.load('roto'), isA<DocumentMissing<RaffleSession>>());
    });
  });

  test('migración v11: el sorteo «current» de v1.0 pasa a la lista', () async {
    final db = await openTestDatabase();
    final e = engine();
    final old = e.addParticipants(
      RaffleSession.empty('abc', t0, title: 'Antiguo'),
      ['Ana'],
      t0,
    ).session;
    // Simula los datos de la versión anterior (una sola sesión «current»).
    await db.insert(kRaffleTable, {
      'id': 'current',
      'json': jsonEncode(old.toJson()),
      'updated_at': 0,
    });
    await migrateRaffleToMultiple(db);
    final repo = RaffleRepository(db);
    final loaded = await repo.load('abc');
    expect(loaded, isA<DocumentLoaded<RaffleSession>>());
    expect(await repo.load('current'), isA<DocumentMissing<RaffleSession>>());
  });
}
