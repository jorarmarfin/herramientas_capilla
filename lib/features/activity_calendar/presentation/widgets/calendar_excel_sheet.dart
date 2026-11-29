import 'package:flutter/material.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/share.dart';
import '../../../data_export/domain/export_builders.dart';
import '../../../data_export/domain/xlsx_writer.dart';
import '../../domain/activity.dart';

const _xlsxMime =
    'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';

/// Formato del archivo descargado.
enum CalendarFileFormat {
  excel('Excel', '.xlsx'),
  ics('Google Calendar', '.ics');

  const CalendarFileFormat(this.label, this.extension);
  final String label;
  final String extension;
}

/// Qué parte del calendario descargar.
enum CalendarExcelScope { all, month, day }

String _two(int v) => v.toString().padLeft(2, '0');

/// Actividades, nombre de hoja y nombre de archivo (sin extensión) de cada
/// alcance.
({List<Activity> items, String sheet, String file, String subject})
calendarExcelSelection(
  List<Activity> all,
  CalendarExcelScope scope, {
  required int year,
  required int month,
  DateTime? day,
}) => switch (scope) {
  CalendarExcelScope.all => (
    items: sortActivities(all),
    sheet: 'Calendario POA',
    file: 'calendario-poa',
    subject: 'Calendario POA',
  ),
  CalendarExcelScope.month => (
    items: activitiesInMonth(all, year, month),
    sheet: 'POA ${monthTitle(year, month)}',
    file: 'calendario-poa-$year-${_two(month)}',
    subject: 'Calendario POA · ${monthTitle(year, month)}',
  ),
  CalendarExcelScope.day => (
    items: sortActivities(all.where((a) => dayKey(a.date) == dayKey(day!))),
    sheet: 'POA ${_two(day!.day)}-${_two(day.month)}-${day.year}',
    file: 'calendario-poa-${day.year}-${_two(day.month)}-${_two(day.day)}',
    subject: 'Calendario POA · ${formatLongDate(day)}',
  ),
};

/// Hoja para descargar el calendario en Excel o como .ics para importar en
/// Google Calendar: todo, el mes visible o el día elegido en la cuadrícula.
Future<void> showCalendarExcelSheet(
  BuildContext context, {
  required List<Activity> activities,
  required int year,
  required int month,
  DateTime? day,
  required DateTime now,
}) => showModalBottomSheet<void>(
  context: context,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _CalendarExcelSheet(
    activities: activities,
    year: year,
    month: month,
    day: day,
    now: now,
  ),
);

class _CalendarExcelSheet extends StatefulWidget {
  const _CalendarExcelSheet({
    required this.activities,
    required this.year,
    required this.month,
    this.day,
    required this.now,
  });

  final List<Activity> activities;
  final int year;
  final int month;
  final DateTime? day;
  final DateTime now;

  @override
  State<_CalendarExcelSheet> createState() => _CalendarExcelSheetState();
}

class _CalendarExcelSheetState extends State<_CalendarExcelSheet> {
  CalendarExcelScope? _busy;
  CalendarFileFormat _format = CalendarFileFormat.excel;

  ({List<Activity> items, String sheet, String file, String subject}) _sel(
    CalendarExcelScope scope,
  ) => calendarExcelSelection(
    widget.activities,
    scope,
    year: widget.year,
    month: widget.month,
    day: widget.day,
  );

  Future<void> _download(CalendarExcelScope scope) async {
    if (_busy != null) return;
    setState(() => _busy = scope);
    final sel = _sel(scope);
    try {
      final fileName = '${sel.file}${_format.extension}';
      switch (_format) {
        case CalendarFileFormat.excel:
          await shareBytesFile(
            fileName: fileName,
            bytes: buildXlsx([
              buildActivitiesSheet(sel.items, name: sel.sheet),
            ]),
            mimeType: _xlsxMime,
            subject: sel.subject,
          );
        case CalendarFileFormat.ics:
          await shareTextFile(
            fileName: fileName,
            content: buildIcs(
              sel.items,
              now: widget.now,
              calendarName: sel.subject,
            ),
            mimeType: 'text/calendar',
            subject: sel.subject,
          );
      }
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo crear el archivo');
    } finally {
      if (mounted) setState(() => _busy = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = widget.day;
    Widget option(CalendarExcelScope scope, IconData icon, String title) {
      final count = _sel(scope).items.length;
      return ListTile(
        leading: _busy == scope
            ? const SizedBox(
                width: 24,
                height: 24,
                child: CircularProgressIndicator(strokeWidth: 2.5),
              )
            : Icon(icon),
        title: Text(title),
        subtitle: Text(
          count == 0
              ? 'Sin actividades'
              : count == 1
              ? '1 actividad'
              : '$count actividades',
        ),
        enabled: count > 0 && _busy == null,
        onTap: () => _download(scope),
      );
    }

    final longDay = day == null ? '' : formatLongDate(day);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: Text(
              'Descargar calendario',
              style: theme.textTheme.titleLarge,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
            child: SegmentedButton<CalendarFileFormat>(
              segments: const [
                ButtonSegment(
                  value: CalendarFileFormat.excel,
                  icon: Icon(Icons.table_view_outlined),
                  label: Text('Excel'),
                ),
                ButtonSegment(
                  value: CalendarFileFormat.ics,
                  icon: Icon(Icons.event_available_outlined),
                  label: Text('Google Calendar'),
                ),
              ],
              selected: {_format},
              onSelectionChanged: _busy != null
                  ? null
                  : (v) => setState(() => _format = v.first),
            ),
          ),
          option(
            CalendarExcelScope.all,
            Icons.calendar_view_month_rounded,
            'Todo el calendario',
          ),
          option(
            CalendarExcelScope.month,
            Icons.date_range_rounded,
            'Solo ${monthTitle(widget.year, widget.month).toLowerCase()}',
          ),
          if (day != null)
            option(
              CalendarExcelScope.day,
              Icons.today_rounded,
              'Solo el ${longDay[0].toLowerCase()}${longDay.substring(1)}',
            )
          else
            ListTile(
              leading: const Icon(Icons.today_rounded),
              title: const Text('Solo un día'),
              subtitle: const Text('Toca un día en el calendario primero'),
              enabled: false,
            ),
          if (_format == CalendarFileFormat.ics)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
              child: Text(
                'Para importarlo en Google Calendar: abre calendar.google.com '
                'en una computadora → Configuración → Importar y exportar → '
                'Importar. Otras apps de calendario lo abren directamente.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      ),
    );
  }
}
