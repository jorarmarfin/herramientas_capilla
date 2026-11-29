import 'package:flutter/material.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/share.dart';
import '../../domain/activity.dart';

/// Qué parte del calendario compartir.
enum ShareScope { month, year, all }

/// Abre la hoja para compartir el calendario por WhatsApp (texto) o como
/// archivo .ics para Google Calendar.
Future<void> showCalendarShareSheet(
  BuildContext context, {
  required List<Activity> activities,
  required int year,
  required int month,
  required DateTime now,
}) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  showDragHandle: true,
  builder: (_) => _CalendarShareSheet(
    activities: activities,
    year: year,
    month: month,
    now: now,
  ),
);

class _CalendarShareSheet extends StatefulWidget {
  const _CalendarShareSheet({
    required this.activities,
    required this.year,
    required this.month,
    required this.now,
  });

  final List<Activity> activities;
  final int year;
  final int month;
  final DateTime now;

  @override
  State<_CalendarShareSheet> createState() => _CalendarShareSheetState();
}

class _CalendarShareSheetState extends State<_CalendarShareSheet> {
  ShareScope _scope = ShareScope.month;
  bool _busy = false;

  List<Activity> get _selected => switch (_scope) {
    ShareScope.month => activitiesInMonth(
      widget.activities,
      widget.year,
      widget.month,
    ),
    ShareScope.year => sortActivities(
      widget.activities.where((a) => a.date.year == widget.year),
    ),
    ShareScope.all => sortActivities(widget.activities),
  };

  String get _heading => switch (_scope) {
    ShareScope.month =>
      'Actividades de ${monthTitle(widget.year, widget.month).toLowerCase()}',
    ShareScope.year => 'Plan anual de actividades ${widget.year}',
    ShareScope.all => 'Calendario de actividades',
  };

  String get _fileName => switch (_scope) {
    ShareScope.month =>
      'calendario-capilla-${widget.year}-'
          '${widget.month.toString().padLeft(2, '0')}.ics',
    ShareScope.year => 'poa-capilla-${widget.year}.ics',
    ShareScope.all => 'calendario-capilla.ics',
  };

  Future<void> _shareIcs(List<Activity> items) async {
    setState(() => _busy = true);
    try {
      await shareTextFile(
        fileName: _fileName,
        content: buildIcs(items, now: widget.now, calendarName: _heading),
        mimeType: 'text/calendar',
        subject: _heading,
      );
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo crear el archivo');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final items = _selected;
    final empty = items.isEmpty;
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Compartir calendario', style: theme.textTheme.titleLarge),
          const SizedBox(height: 12),
          SegmentedButton<ShareScope>(
            segments: [
              const ButtonSegment(
                value: ShareScope.month,
                label: Text('Este mes'),
              ),
              ButtonSegment(
                value: ShareScope.year,
                label: Text('Año ${widget.year}'),
              ),
              const ButtonSegment(value: ShareScope.all, label: Text('Todo')),
            ],
            selected: {_scope},
            onSelectionChanged: (v) => setState(() => _scope = v.first),
          ),
          const SizedBox(height: 8),
          Text(
            empty
                ? 'No hay actividades en este período.'
                : items.length == 1
                ? '1 actividad'
                : '${items.length} actividades',
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: empty || _busy
                ? null
                : () => shareViaWhatsApp(
                    activitiesShareText(items, heading: _heading),
                    subject: _heading,
                  ),
            icon: const Icon(Icons.chat_outlined),
            label: const Text('Enviar por WhatsApp'),
          ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: empty || _busy ? null : () => _shareIcs(items),
            icon: const Icon(Icons.event_available_outlined),
            label: const Text('Archivo para Google Calendar (.ics)'),
          ),
          const SizedBox(height: 16),
          Card(
            color: theme.colorScheme.surfaceContainerHighest,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Cómo importar el .ics en Google Calendar: guarda o envíate el '
                'archivo, abre calendar.google.com en una computadora y ve a '
                'Configuración → Importar y exportar → Importar. Las '
                'actividades quedan en tu calendario y se ven también en el '
                'celular. Otras apps de calendario también pueden abrir el '
                'archivo directamente.',
                style: theme.textTheme.bodySmall,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
