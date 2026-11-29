/// Formatos de fecha en español (es-PE) sin depender de datos de locale.
library;

const _weekdays = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

const _months = [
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

String _two(int v) => v.toString().padLeft(2, '0');

/// `28/11/2026`
String formatDate(DateTime d) => '${_two(d.day)}/${_two(d.month)}/${d.year}';

/// `28/11/2026 15:04`
String formatDateTime(DateTime d) => '${formatDate(d)} ${formatTime(d)}';

/// `15:04`
String formatTime(DateTime d) => '${_two(d.hour)}:${_two(d.minute)}';

/// `sábado 28 de noviembre de 2026`
String formatLongDate(DateTime d) =>
    '${_weekdays[d.weekday - 1]} ${d.day} de ${_months[d.month - 1]} de ${d.year}';

/// `sáb 28/11`
String formatShortDate(DateTime d) =>
    '${_weekdays[d.weekday - 1].substring(0, 3)} ${_two(d.day)}/${_two(d.month)}';

String weekdayName(int weekday) => _weekdays[weekday - 1];

/// Solo la fecha (medianoche local).
DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

/// Clave ordenable `yyyy-MM-dd` para agrupar por día.
String dayKey(DateTime d) => '${d.year}-${_two(d.month)}-${_two(d.day)}';

/// Duración `hh:mm:ss` o `mm:ss.d` según [showTenths].
String formatDuration(int ms, {bool showTenths = false}) {
  final clamped = ms < 0 ? 0 : ms;
  final totalSeconds = clamped ~/ 1000;
  final h = totalSeconds ~/ 3600;
  final m = (totalSeconds % 3600) ~/ 60;
  final s = totalSeconds % 60;
  final base = h > 0
      ? '${_two(h)}:${_two(m)}:${_two(s)}'
      : '${_two(m)}:${_two(s)}';
  if (!showTenths) return base;
  return '$base.${(clamped % 1000) ~/ 100}';
}
