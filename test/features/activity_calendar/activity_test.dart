import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/activity_calendar/data/activity_repository.dart';
import 'package:herramientas_capilla/features/activity_calendar/domain/activity.dart';

import '../../helpers/test_app.dart';

void main() {
  final now = DateTime.utc(2026, 11, 28, 15, 30);

  Activity act(
    String id,
    String title,
    DateTime date, {
    int? start,
    int? end,
    String? place,
    String? responsible,
    String? notes,
  }) => Activity(
    id: id,
    title: title,
    date: date,
    startMinutes: start,
    endMinutes: end,
    place: place,
    responsible: responsible,
    notes: notes,
  );

  group('validación', () {
    test('nombre obligatorio y fin después del inicio', () {
      expect(validateActivity(title: '  ').title, isNotNull);
      expect(validateActivity(title: 'x' * 101).title, isNotNull);
      expect(validateActivity(title: 'Misa', endMinutes: 600).end, isNotNull);
      expect(
        validateActivity(title: 'Misa', startMinutes: 600, endMinutes: 600).end,
        isNotNull,
      );
      expect(
        validateActivity(
          title: 'Misa',
          startMinutes: 600,
          endMinutes: 660,
        ).isValid,
        isTrue,
      );
    });
  });

  test('orden: por día, primero las de todo el día, luego por hora', () {
    final d = DateTime(2026, 12, 5);
    final sorted = sortActivities([
      act('3', 'Noche', d, start: 20 * 60),
      act('1', 'Otro día', DateTime(2026, 12, 1)),
      act('2', 'Todo el día', d),
      act('4', 'Mañana', d, start: 8 * 60),
    ]);
    expect(sorted.map((a) => a.id), ['1', '2', '4', '3']);
  });

  test('texto para WhatsApp agrupado por día', () {
    final text = activitiesShareText([
      act(
        'a',
        'Misa de aniversario',
        DateTime(2026, 12, 5),
        start: 19 * 60,
        end: 21 * 60,
        place: 'Capilla',
        responsible: 'Coro',
      ),
      act('b', 'Limpieza general', DateTime(2026, 12, 5)),
    ], heading: 'Actividades de diciembre 2026');
    expect(text, startsWith('*Actividades de diciembre 2026*'));
    expect(text, contains('*Sáb 05/12*'));
    expect(text, contains('• Limpieza general'));
    expect(
      text,
      contains('• 19:00–21:00 Misa de aniversario — 📍 Capilla · 👥 Coro'),
    );
    // Una sola cabecera para el día.
    expect('*Sáb 05/12*'.allMatches(text), hasLength(1));
  });

  group('archivo .ics', () {
    test('evento con hora (flotante) y evento de todo el día', () {
      final ics = buildIcs([
        act('a', 'Misa', DateTime(2026, 12, 5), start: 19 * 60, end: 21 * 60),
        act('b', 'Retiro', DateTime(2026, 12, 31)),
        act('c', 'Ensayo', DateTime(2026, 12, 6), start: 18 * 60),
      ], now: now);
      expect(ics, startsWith('BEGIN:VCALENDAR\r\nVERSION:2.0\r\n'));
      expect(ics, endsWith('END:VCALENDAR\r\n'));
      expect(ics, contains('DTSTART:20261205T190000\r\n'));
      expect(ics, contains('DTEND:20261205T210000\r\n'));
      // Todo el día: DTEND es el día siguiente (exclusivo), incluso fin de año.
      expect(ics, contains('DTSTART;VALUE=DATE:20261231\r\n'));
      expect(ics, contains('DTEND;VALUE=DATE:20270101\r\n'));
      // Sin hora de fin: dura una hora.
      expect(ics, contains('DTEND:20261206T190000\r\n'));
      expect(ics, contains('UID:a@herramientas-capilla\r\n'));
      expect(ics, contains('DTSTAMP:20261128T153000Z\r\n'));
      expect('BEGIN:VEVENT'.allMatches(ics), hasLength(3));
      // Cada línea termina en CRLF (sin LF sueltos).
      expect(ics.replaceAll('\r\n', ''), isNot(contains('\n')));
    });

    test('escapa comas, punto y coma y saltos de línea', () {
      final ics = buildIcs([
        act(
          'a',
          'Kermés; venta, rifas',
          DateTime(2026, 12, 5),
          place: 'Patio, capilla',
          responsible: 'Jóvenes',
          notes: 'Traer mesas\nY sillas',
        ),
      ], now: now);
      expect(ics, contains(r'SUMMARY:Kermés\; venta\, rifas'));
      expect(ics, contains(r'LOCATION:Patio\, capilla'));
      expect(
        ics,
        contains(r'DESCRIPTION:Responsable: Jóvenes\nTraer mesas\nY sillas'),
      );
    });

    test('pliega líneas largas a 75 octetos sin partir tildes', () {
      final long = 'Peregrinación ñandú áéíóú ' * 8;
      final ics = buildIcs([act('a', long, DateTime(2026, 12, 5))], now: now);
      for (final line in ics.split('\r\n')) {
        expect(utf8.encode(line).length, lessThanOrEqualTo(75));
      }
      // Al desplegar se recupera el texto original.
      final unfolded = ics.replaceAll('\r\n ', '');
      expect(unfolded, contains('SUMMARY:${icsEscape(long)}'));
    });
  });

  test(
    'repositorio: guardar, listar en orden, marcar hecha y borrar',
    () async {
      final db = await openTestDatabase();
      final repo = ActivityRepository(db);
      await repo.save(
        act('b', 'Navidad', DateTime(2026, 12, 24), start: 22 * 60, place: ' '),
      );
      await repo.save(act('a', 'Adviento', DateTime(2026, 11, 29)));
      var all = await repo.list();
      expect(all.map((a) => a.id), ['a', 'b']);
      expect(all.last.place, isNull); // vacío se guarda como null
      expect(all.last.date, DateTime(2026, 12, 24));
      expect(all.last.startMinutes, 22 * 60);

      await repo.setDone('a', true);
      expect((await repo.find('a'))!.done, isTrue);

      await repo.delete('a');
      all = await repo.list();
      expect(all.map((a) => a.id), ['b']);

      expect(
        () => repo.save(act('c', ' ', DateTime(2026))),
        throwsArgumentError,
      );
    },
  );
}
