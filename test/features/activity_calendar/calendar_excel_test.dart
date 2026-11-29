import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/activity_calendar/domain/activity.dart';
import 'package:herramientas_capilla/features/activity_calendar/presentation/widgets/calendar_excel_sheet.dart';
import 'package:herramientas_capilla/features/data_export/domain/export_builders.dart';
import 'package:herramientas_capilla/features/data_export/domain/xlsx_writer.dart';

Activity act(String id, DateTime d) => Activity(id: id, title: id, date: d);

void main() {
  final all = [
    act('a', DateTime(2026, 11, 29)),
    act('b', DateTime(2026, 11, 5)),
    act('c', DateTime(2026, 12, 8)),
    act('d', DateTime(2026, 11, 29)),
  ];

  test('descarga POA: todo, solo el mes o solo el día', () {
    final everything = calendarExcelSelection(
      all,
      CalendarExcelScope.all,
      year: 2026,
      month: 11,
    );
    expect(everything.items.length, 4);
    expect(everything.file, 'calendario-poa');

    final month = calendarExcelSelection(
      all,
      CalendarExcelScope.month,
      year: 2026,
      month: 11,
    );
    expect(month.items.map((a) => a.id), ['b', 'a', 'd']);
    expect(month.file, 'calendario-poa-2026-11');
    expect(month.sheet, 'POA Noviembre 2026');

    final day = calendarExcelSelection(
      all,
      CalendarExcelScope.day,
      year: 2026,
      month: 11,
      day: DateTime(2026, 11, 29),
    );
    expect(day.items.map((a) => a.id).toSet(), {'a', 'd'});
    expect(day.file, 'calendario-poa-2026-11-29');
    expect(day.sheet, isNot(contains('/')));

    final bytes = buildXlsx([buildActivitiesSheet(day.items, name: day.sheet)]);
    expect(bytes.take(2), [0x50, 0x4B]); // zip

    final ics = buildIcs(
      day.items,
      now: DateTime(2026, 11, 29),
      calendarName: day.subject,
    );
    expect('BEGIN:VEVENT'.allMatches(ics).length, 2);
    expect(CalendarFileFormat.ics.extension, '.ics');
  });
}
