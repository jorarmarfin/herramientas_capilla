import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/activity_calendar/data/activity_repository.dart';
import 'package:herramientas_capilla/features/activity_calendar/domain/activity.dart';
import 'package:herramientas_capilla/features/attendance/data/attendance_repository.dart';
import 'package:herramientas_capilla/features/chapel_groups/data/chapel_groups_repository.dart';
import 'package:herramientas_capilla/features/collection_calculator/data/collection_repository.dart';
import 'package:herramientas_capilla/features/collection_calculator/domain/collection.dart';
import 'package:herramientas_capilla/features/commissions/data/commission_repository.dart';
import 'package:herramientas_capilla/features/commissions/domain/commissions.dart';
import 'package:herramientas_capilla/features/data_export/data/export_collector.dart';
import 'package:herramientas_capilla/features/data_export/domain/export_builders.dart';
import 'package:herramientas_capilla/features/data_export/domain/xlsx_writer.dart';
import 'package:herramientas_capilla/features/number_distribution/data/distribution_repository.dart';
import 'package:herramientas_capilla/features/raffle/data/raffle_repository.dart';
import 'package:herramientas_capilla/features/raffle/domain/raffle.dart';
import 'package:herramientas_capilla/features/rosary_counter/data/rosary_repository.dart';
import 'package:xml/xml.dart';

import '../../helpers/test_app.dart';

void main() {
  test('exporta todas las herramientas con datos a un Excel válido', () async {
    final db = await openTestDatabase();
    final t0 = DateTime(2026, 11, 28, 10);

    final groups = ChapelGroupsRepository(db);
    final coroId = await groups.create('Coro');
    await groups.create('Jóvenes', description: 'Sábados');

    await ActivityRepository(db).save(
      Activity(
        id: 'a1',
        title: 'Misa de aniversario',
        date: DateTime(2026, 12, 5),
        startMinutes: 19 * 60,
        place: 'Capilla',
        responsible: 'Coro',
      ),
    );

    final engine = RaffleEngine();
    var raffle = engine.addParticipants(
      RaffleSession.empty('r1', t0, title: 'Lectores'),
      ['Ana', 'Beto', 'Carla'],
      t0,
    ).session;
    raffle = engine.drawNext(engine.start(raffle, t0), t0);
    await RaffleRepository(db).save(raffle);
    // Un documento dañado: se omite y se informa.
    await RaffleRepository(db).saveRaw('roto', '{no es json');

    await DistributionRepository(db).save(
      DistributionDraft.create(
        title: 'Sobres Navidad',
        now: t0,
      ).copyWith(end: '12', calculated: true),
    );

    final att = AttendanceRepository(db);
    final attId = await att.create(title: 'Misa dominical', date: t0);
    final session = (await att.load(attId))!;
    await att.applyDelta(attId, session.categories.first.id, 42);

    final col = CollectionRepository(db);
    final colId = await col.create('Colecta domingo', t0);
    await col.setQuantity(colId, kDefaultDenominations.first, 3);

    await CommissionRepository(db).save(
      Commission(
        id: 'c1',
        title: 'Limpieza',
        date: t0,
        areas: [
          CommissionArea(id: 'x', name: 'Cocina', groupId: coroId),
          const CommissionArea(id: 'y', name: 'Patio'),
        ],
      ),
    );

    final ros = RosaryRepository(db);
    final rosId = await ros.create(
      title: 'Octubre',
      target: 100,
      startDate: t0,
    );
    await ros.addEntry(rosId, date: t0, groupName: 'Coro', quantity: 12);

    final data = await collectExportData(db);
    expect(data.skippedCorrupt, 1);
    final sheets = buildExportSheets(data, now: t0);
    expect(sheets.map((s) => s.name), [
      'Resumen',
      'Mis grupos',
      'Calendario POA',
      'Sorteos',
      'Distribuciones',
      'Asistencia',
      'Comisiones',
      'Colectas',
      'Rosarios',
    ]);

    final sorteos = sheets.firstWhere((s) => s.name == 'Sorteos');
    expect(sorteos.rows, hasLength(3));
    expect(sorteos.rows.first[4], 1); // el primero en salir va primero
    expect(sorteos.rows.where((r) => r[6] == 'Pendiente'), hasLength(2));

    final distrib = sheets.firstWhere((s) => s.name == 'Distribuciones');
    expect(distrib.rows.map((r) => r[7]), [3, 3, 2, 2, 2]);

    final comisiones = sheets.firstWhere((s) => s.name == 'Comisiones');
    expect(comisiones.rows.map((r) => r[3]), ['Coro', 'Sin asignar']);

    final colectas = sheets.firstWhere((s) => s.name == 'Colectas');
    expect(colectas.rows.last[3], 'TOTAL');
    expect(colectas.rows.last[6], kDefaultDenominations.first.cents * 3);

    final resumen = sheets.first;
    expect(
      resumen.rows.any(
        (r) => r.isNotEmpty && r.first == 'Registros dañados omitidos',
      ),
      isTrue,
    );

    final bytes = buildXlsx(sheets);
    final archive = ZipDecoder().decodeBytes(bytes);
    for (final f in archive.files.where((f) => f.isFile)) {
      XmlDocument.parse(utf8.decode(f.content as List<int>));
    }
    // Para revisar a mano: XLSX_OUT=/ruta/archivo.xlsx flutter test …
    final out = Platform.environment['XLSX_OUT'];
    if (out != null) File(out).writeAsBytesSync(bytes);
  });
}
