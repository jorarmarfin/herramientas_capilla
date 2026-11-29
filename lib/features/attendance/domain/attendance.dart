import '../../../core/utils/dates.dart';

enum AttendanceStatus { active, paused, finished }

extension AttendanceStatusLabel on AttendanceStatus {
  String get label => switch (this) {
    AttendanceStatus.active => 'En curso',
    AttendanceStatus.paused => 'En pausa',
    AttendanceStatus.finished => 'Finalizada',
  };
}

/// Nombre del contador único cuando no se configuran categorías.
const kGeneralCategory = 'General';

class AttendanceCategory {
  const AttendanceCategory({
    required this.id,
    required this.name,
    required this.count,
  });

  final String id;
  final String name;
  final int count;
}

class AttendanceSession {
  const AttendanceSession({
    required this.id,
    required this.title,
    required this.date,
    required this.status,
    required this.categories,
    this.operationCount = 0,
  });

  final String id;
  final String title;
  final DateTime date;
  final AttendanceStatus status;
  final List<AttendanceCategory> categories;

  /// Operaciones registradas que se pueden deshacer.
  final int operationCount;

  /// Total = suma de categorías (nunca se cuenta dos veces).
  int get total => categories.fold(0, (s, c) => s + c.count);

  bool get usesCategories =>
      categories.length > 1 ||
      (categories.length == 1 && categories.first.name != kGeneralCategory);

  bool get canCount => status == AttendanceStatus.active;
  bool get canUndo => operationCount > 0 && status == AttendanceStatus.active;
}

class AttendanceSummary {
  const AttendanceSummary({
    required this.id,
    required this.title,
    required this.date,
    required this.status,
    required this.total,
  });

  final String id;
  final String title;
  final DateTime date;
  final AttendanceStatus status;
  final int total;
}

/// Delta efectivo para no bajar de cero: `effectiveDelta(0, -1) == 0`.
int effectiveDelta(int current, int delta) {
  final next = current + delta;
  return (next < 0 ? 0 : next) - current;
}

/// Normaliza nombres de categorías: recorta, quita vacíos y repetidos.
List<String> normalizeCategoryNames(List<String> names) {
  final seen = <String>{};
  final result = <String>[];
  for (final raw in names) {
    final name = raw.trim();
    if (name.isEmpty || !seen.add(name.toLowerCase())) continue;
    result.add(name);
  }
  return result;
}

String attendanceSummaryText(AttendanceSession s) => [
  'Asistencia — ${s.title}',
  formatDateTime(s.date),
  if (s.usesCategories)
    for (final c in s.categories) '${c.name}: ${c.count}',
  'Total: ${s.total}',
].join('\n');
