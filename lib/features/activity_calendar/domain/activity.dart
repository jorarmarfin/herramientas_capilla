import 'dart:convert';

import '../../../core/utils/dates.dart';

const int kMaxActivityTitle = 100;

/// Actividad del calendario / POA (plan operativo anual) de la capilla.
///
/// Las horas son «flotantes» (hora local, sin zona): una misa a las 19:00
/// es a las 19:00 donde esté la capilla. Sin hora = todo el día.
class Activity {
  const Activity({
    required this.id,
    required this.title,
    required this.date,
    this.startMinutes,
    this.endMinutes,
    this.place,
    this.responsible,
    this.notes,
    this.done = false,
  });

  final String id;
  final String title;

  /// Día de la actividad (solo fecha).
  final DateTime date;

  /// Minutos desde medianoche; `null` = todo el día.
  final int? startMinutes;

  /// Minutos desde medianoche; opcional, posterior al inicio.
  final int? endMinutes;
  final String? place;

  /// Grupo o persona responsable (texto; puede venir de «Mis grupos»).
  final String? responsible;
  final String? notes;
  final bool done;

  bool get allDay => startMinutes == null;

  /// `19:00–21:00`, `19:00` o `Todo el día`.
  String get timeLabel {
    final s = startMinutes;
    if (s == null) return 'Todo el día';
    final e = endMinutes;
    return e == null
        ? formatMinutes(s)
        : '${formatMinutes(s)}–${formatMinutes(e)}';
  }

  Activity copyWith({bool? done}) => Activity(
    id: id,
    title: title,
    date: date,
    startMinutes: startMinutes,
    endMinutes: endMinutes,
    place: place,
    responsible: responsible,
    notes: notes,
    done: done ?? this.done,
  );
}

/// `HH:mm` para minutos desde medianoche.
String formatMinutes(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:'
    '${(minutes % 60).toString().padLeft(2, '0')}';

/// Errores del formulario. Vacío = válido.
class ActivityErrors {
  const ActivityErrors({this.title, this.end});
  final String? title;
  final String? end;
  bool get isValid => title == null && end == null;
}

ActivityErrors validateActivity({
  required String title,
  int? startMinutes,
  int? endMinutes,
}) {
  final t = title.trim();
  String? titleError;
  if (t.isEmpty) {
    titleError = 'Escribe el nombre de la actividad';
  } else if (t.length > kMaxActivityTitle) {
    titleError = 'Máximo $kMaxActivityTitle caracteres';
  }
  String? endError;
  if (endMinutes != null) {
    if (startMinutes == null) {
      endError = 'Primero elige la hora de inicio';
    } else if (endMinutes <= startMinutes) {
      endError = 'Debe terminar después de empezar';
    }
  }
  return ActivityErrors(title: titleError, end: endError);
}

/// Orden cronológico: por día; en el mismo día, primero las de todo el día
/// y luego por hora de inicio y nombre.
List<Activity> sortActivities(Iterable<Activity> items) {
  final list = [...items];
  list.sort((a, b) {
    final byDay = a.date.compareTo(b.date);
    if (byDay != 0) return byDay;
    final sa = a.startMinutes ?? -1;
    final sb = b.startMinutes ?? -1;
    if (sa != sb) return sa.compareTo(sb);
    return a.title.toLowerCase().compareTo(b.title.toLowerCase());
  });
  return list;
}

/// Actividades de un mes, en orden.
List<Activity> activitiesInMonth(Iterable<Activity> items, int year, int m) =>
    sortActivities(
      items.where((a) => a.date.year == year && a.date.month == m),
    );

const monthNames = [
  'enero',
  'febrero',
  'marzo',
  'abril',
  'mayo',
  'junio',
  'julio',
  'agosto',
  'septiembre',
  'octubre',
  'noviembre',
  'diciembre',
];

/// `Diciembre 2026`
String monthTitle(int year, int month) {
  final m = monthNames[month - 1];
  return '${m[0].toUpperCase()}${m.substring(1)} $year';
}

/// Texto para WhatsApp, agrupado por día (formato *negrita* de WhatsApp).
String activitiesShareText(List<Activity> items, {required String heading}) {
  final sorted = sortActivities(items);
  final lines = <String>['*$heading*'];
  String? lastDay;
  for (final a in sorted) {
    final key = dayKey(a.date);
    if (key != lastDay) {
      lastDay = key;
      final d = formatShortDate(a.date);
      lines
        ..add('')
        ..add('*${d[0].toUpperCase()}${d.substring(1)}*');
    }
    final extra = [
      if (a.place != null) '📍 ${a.place}',
      if (a.responsible != null) '👥 ${a.responsible}',
    ];
    lines.add(
      '• ${a.allDay ? '' : '${a.timeLabel} '}${a.title}'
      '${extra.isEmpty ? '' : ' — ${extra.join(' · ')}'}',
    );
  }
  if (sorted.isEmpty) lines.add('Sin actividades.');
  return lines.join('\n');
}

// ---------------------------------------------------------------------------
// iCalendar (.ics, RFC 5545) para importar en Google Calendar y otros.
// ---------------------------------------------------------------------------

String _two(int v) => v.toString().padLeft(2, '0');

String _icsDate(DateTime d) => '${d.year}${_two(d.month)}${_two(d.day)}';

String _icsDateTime(DateTime d, int minutes) =>
    '${_icsDate(d)}T${_two(minutes ~/ 60)}${_two(minutes % 60)}00';

String _icsUtc(DateTime d) {
  final u = d.toUtc();
  return '${_icsDate(u)}T${_two(u.hour)}${_two(u.minute)}${_two(u.second)}Z';
}

/// Escapa texto según RFC 5545 §3.3.11.
String icsEscape(String text) => text
    .replaceAll('\\', '\\\\')
    .replaceAll(';', '\\;')
    .replaceAll(',', '\\,')
    .replaceAll('\r\n', '\\n')
    .replaceAll('\n', '\\n');

/// Pliega una línea a 75 octetos (UTF-8) sin partir caracteres.
String icsFold(String line) {
  final bytes = utf8.encode(line);
  if (bytes.length <= 75) return line;
  final out = StringBuffer();
  var count = 0;
  var limit = 75;
  for (final rune in line.runes) {
    final ch = String.fromCharCode(rune);
    final size = utf8.encode(ch).length;
    if (count + size > limit) {
      out.write('\r\n ');
      count = 0;
      limit = 74; // el espacio inicial cuenta
    }
    out.write(ch);
    count += size;
  }
  return out.toString();
}

/// Genera el archivo .ics con las actividades. [now] se usa en DTSTAMP.
String buildIcs(
  List<Activity> items, {
  required DateTime now,
  String calendarName = 'Calendario de la capilla',
}) {
  final lines = <String>[
    'BEGIN:VCALENDAR',
    'VERSION:2.0',
    'PRODID:-//Herramientas Capilla//Calendario POA//ES',
    'CALSCALE:GREGORIAN',
    'METHOD:PUBLISH',
    'X-WR-CALNAME:${icsEscape(calendarName)}',
  ];
  final stamp = _icsUtc(now);
  for (final a in sortActivities(items)) {
    lines
      ..add('BEGIN:VEVENT')
      ..add('UID:${a.id}@herramientas-capilla')
      ..add('DTSTAMP:$stamp')
      ..add('SUMMARY:${icsEscape(a.title)}');
    final s = a.startMinutes;
    if (s == null) {
      final next = DateTime(a.date.year, a.date.month, a.date.day + 1);
      lines
        ..add('DTSTART;VALUE=DATE:${_icsDate(a.date)}')
        ..add('DTEND;VALUE=DATE:${_icsDate(next)}');
    } else {
      final e = a.endMinutes ?? (s + 60).clamp(0, 24 * 60 - 1);
      lines
        ..add('DTSTART:${_icsDateTime(a.date, s)}')
        ..add('DTEND:${_icsDateTime(a.date, e)}');
    }
    if (a.place != null) lines.add('LOCATION:${icsEscape(a.place!)}');
    final description = [
      if (a.responsible != null) 'Responsable: ${a.responsible}',
      if (a.notes != null) a.notes!,
    ].join('\n');
    if (description.isNotEmpty) {
      lines.add('DESCRIPTION:${icsEscape(description)}');
    }
    lines.add('END:VEVENT');
  }
  lines.add('END:VCALENDAR');
  return '${lines.map(icsFold).join('\r\n')}\r\n';
}
