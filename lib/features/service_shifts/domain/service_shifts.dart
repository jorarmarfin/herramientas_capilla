import '../../../core/storage/json_document_store.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/ids.dart' as ids;
import '../../../core/utils/text_utils.dart';

const int kMaxGeneratedShifts = 366;

class ShiftParticipant {
  const ShiftParticipant({required this.id, required this.name});
  final String id;
  final String name;

  Map<String, dynamic> toJson() => {'id': id, 'name': name};
  factory ShiftParticipant.fromJson(Map<String, dynamic> j) =>
      ShiftParticipant(id: j['id'] as String, name: j['name'] as String);
}

class Shift {
  const Shift({
    required this.id,
    required this.date,
    this.time,
    required this.task,
    this.slots = 1,
    this.assignments = const [],
    this.completed = false,
    this.locked = false,
  });

  final String id;

  /// Solo fecha (medianoche local).
  final DateTime date;

  /// Hora opcional `HH:mm`. Sin hora no se asume duración ni horario.
  final String? time;
  final String task;

  /// Cantidad de responsables.
  final int slots;

  /// IDs de participantes asignados (máximo [slots], sin repetir).
  final List<String> assignments;
  final bool completed;

  /// Asignación bloqueada: se conserva al regenerar.
  final bool locked;

  /// Se conserva al regenerar (cumplido o bloqueado).
  bool get isFixed => completed || locked;

  int get freeSlots => slots - assignments.length;

  Shift copyWith({
    String? id,
    DateTime? date,
    String? Function()? time,
    String? task,
    int? slots,
    List<String>? assignments,
    bool? completed,
    bool? locked,
  }) => Shift(
    id: id ?? this.id,
    date: date ?? this.date,
    time: time != null ? time() : this.time,
    task: task ?? this.task,
    slots: slots ?? this.slots,
    assignments: assignments ?? this.assignments,
    completed: completed ?? this.completed,
    locked: locked ?? this.locked,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'date': dayKey(date),
    'time': time,
    'task': task,
    'slots': slots,
    'assignments': assignments,
    'completed': completed,
    'locked': locked,
  };

  factory Shift.fromJson(Map<String, dynamic> j) {
    final slots = j['slots'] as int;
    final assignments = (j['assignments'] as List).cast<String>();
    if (slots < 1 || assignments.length > slots) {
      throw const FormatException('Turno con plazas inválidas');
    }
    return Shift(
      id: j['id'] as String,
      date: DateTime.parse(j['date'] as String),
      time: j['time'] as String?,
      task: j['task'] as String,
      slots: slots,
      assignments: assignments,
      completed: j['completed'] as bool,
      locked: j['locked'] as bool,
    );
  }
}

class ShiftPlan {
  const ShiftPlan({
    required this.id,
    required this.title,
    required this.participants,
    required this.shifts,
  });

  final String id;
  final String title;
  final List<ShiftParticipant> participants;
  final List<Shift> shifts;

  ShiftParticipant? participant(String id) {
    for (final p in participants) {
      if (p.id == id) return p;
    }
    return null;
  }

  String nameOf(String id) => participant(id)?.name ?? '(eliminado)';

  ShiftPlan copyWith({
    String? title,
    List<ShiftParticipant>? participants,
    List<Shift>? shifts,
  }) => ShiftPlan(
    id: id,
    title: title ?? this.title,
    participants: participants ?? this.participants,
    shifts: shifts ?? this.shifts,
  );

  /// Turnos ordenados por fecha, hora (sin hora primero) y orden original.
  List<Shift> get sortedShifts {
    final indexed = shifts.indexed.toList();
    indexed.sort((a, b) {
      final byDate = a.$2.date.compareTo(b.$2.date);
      if (byDate != 0) return byDate;
      final ta = a.$2.time ?? '';
      final tb = b.$2.time ?? '';
      final byTime = ta.compareTo(tb);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
    return indexed.map((e) => e.$2).toList();
  }

  /// Asignaciones acumuladas por participante.
  Map<String, int> get loads {
    final loads = {for (final p in participants) p.id: 0};
    for (final s in shifts) {
      for (final a in s.assignments) {
        if (loads.containsKey(a)) loads[a] = loads[a]! + 1;
      }
    }
    return loads;
  }

  Map<String, dynamic> toJson() => {
    'v': 1,
    'id': id,
    'title': title,
    'participants': participants.map((p) => p.toJson()).toList(),
    'shifts': shifts.map((s) => s.toJson()).toList(),
  };

  factory ShiftPlan.fromJson(Map<String, dynamic> j) {
    checkDocumentVersion(j, 1);
    return ShiftPlan(
      id: j['id'] as String,
      title: j['title'] as String,
      participants: (j['participants'] as List)
          .map((e) => ShiftParticipant.fromJson(e as Map<String, dynamic>))
          .toList(),
      shifts: (j['shifts'] as List)
          .map((e) => Shift.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class AssignmentError implements Exception {
  const AssignmentError(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Asignación automática rotativa y equilibrada (SPEC §8.2).
///
/// - Turnos cumplidos o bloqueados se conservan y cuentan para la carga.
/// - Los demás se vacían y se llenan en orden cronológico: para cada plaza
///   se elige al participante elegible (no repetido en el turno) con menos
///   asignaciones acumuladas; empate → el siguiente en orden rotativo desde
///   el cursor, que avanza tras cada plaza asignada.
/// - Lanza [AssignmentError] si un turno tiene más plazas que participantes.
ShiftPlan autoAssign(ShiftPlan plan) {
  final people = plan.participants;
  final n = people.length;
  final pending = plan.shifts.where((s) => !s.isFixed).toList();
  if (pending.isNotEmpty && n == 0) {
    throw const AssignmentError('Agrega participantes antes de asignar');
  }
  for (final s in pending) {
    if (s.slots > n) {
      throw AssignmentError(
        '«${s.task}» del ${formatDate(s.date)} requiere ${s.slots} '
        'responsables y solo hay $n participantes',
      );
    }
  }

  final index = {for (var i = 0; i < n; i++) people[i].id: i};
  final loads = {for (final p in people) p.id: 0};
  for (final s in plan.shifts.where((s) => s.isFixed)) {
    for (final a in s.assignments) {
      if (loads.containsKey(a)) loads[a] = loads[a]! + 1;
    }
  }

  var cursor = 0;
  final assigned = <String, List<String>>{};
  for (final shift in plan.sortedShifts.where((s) => !s.isFixed)) {
    final chosen = <String>[];
    for (var slot = 0; slot < shift.slots; slot++) {
      String? best;
      var bestLoad = 0;
      var bestDistance = 0;
      for (final p in people) {
        if (chosen.contains(p.id)) continue;
        final load = loads[p.id]!;
        final distance = (index[p.id]! - cursor) % n;
        if (best == null ||
            load < bestLoad ||
            (load == bestLoad && distance < bestDistance)) {
          best = p.id;
          bestLoad = load;
          bestDistance = distance;
        }
      }
      chosen.add(best!);
      loads[best] = loads[best]! + 1;
      cursor = (index[best]! + 1) % n;
    }
    assigned[shift.id] = chosen;
  }

  return plan.copyWith(
    shifts: [
      for (final s in plan.shifts)
        s.isFixed ? s : s.copyWith(assignments: assigned[s.id]),
    ],
  );
}

/// Turno → nombres con otro turno en la misma fecha y hora exacta.
/// Sin hora no se asume horario, así que no hay conflicto.
Map<String, List<String>> findConflicts(ShiftPlan plan) {
  final bySlot = <String, List<Shift>>{};
  for (final s in plan.shifts) {
    if (s.time == null) continue;
    bySlot.putIfAbsent('${dayKey(s.date)} ${s.time}', () => []).add(s);
  }
  final result = <String, List<String>>{};
  for (final group in bySlot.values.where((g) => g.length > 1)) {
    for (final s in group) {
      final others = group
          .where((o) => o.id != s.id)
          .expand((o) => o.assignments)
          .toSet();
      final clash = s.assignments.where(others.contains).toSet();
      if (clash.isNotEmpty) {
        result[s.id] = clash.map(plan.nameOf).toList();
      }
    }
  }
  return result;
}

enum Recurrence { daily, weekly }

/// Genera turnos recurrentes entre [from] y [to] (inclusive). Para
/// [Recurrence.weekly] se usan los días de [weekdays] (1 = lunes).
List<Shift> generateRecurringShifts({
  required DateTime from,
  required DateTime to,
  required Recurrence recurrence,
  Set<int> weekdays = const {},
  String? time,
  required String task,
  int slots = 1,
  String Function()? newId,
}) {
  final start = dateOnly(from);
  final end = dateOnly(to);
  if (end.isBefore(start)) {
    throw const AssignmentError('La fecha final es anterior a la inicial');
  }
  if (recurrence == Recurrence.weekly && weekdays.isEmpty) {
    throw const AssignmentError('Elige al menos un día de la semana');
  }
  final makeId = newId ?? ids.newId;
  final result = <Shift>[];
  for (
    var d = start;
    !d.isAfter(end);
    d = DateTime(d.year, d.month, d.day + 1)
  ) {
    if (recurrence == Recurrence.weekly && !weekdays.contains(d.weekday)) {
      continue;
    }
    if (result.length >= kMaxGeneratedShifts) {
      throw const AssignmentError(
        'Demasiados turnos (máximo $kMaxGeneratedShifts por generación)',
      );
    }
    result.add(
      Shift(id: makeId(), date: d, time: time, task: task.trim(), slots: slots),
    );
  }
  return result;
}

/// Copia el plan con IDs nuevos y turnos sin cumplir.
ShiftPlan duplicatePlan(ShiftPlan plan, {String Function()? newId}) {
  final makeId = newId ?? ids.newId;
  final idMap = {for (final p in plan.participants) p.id: makeId()};
  return ShiftPlan(
    id: makeId(),
    title: '${plan.title} (copia)',
    participants: [
      for (final p in plan.participants)
        ShiftParticipant(id: idMap[p.id]!, name: p.name),
    ],
    shifts: [
      for (final s in plan.shifts)
        s.copyWith(
          id: makeId(),
          completed: false,
          assignments: [for (final a in s.assignments) ?idMap[a]],
        ),
    ],
  );
}

String? validateShiftParticipantName(
  String name,
  List<ShiftParticipant> existing, {
  String? editingId,
}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return 'Escribe un nombre';
  final key = foldForSearch(trimmed);
  for (final p in existing) {
    if (p.id != editingId && foldForSearch(p.name) == key) {
      return '«$trimmed» ya está en la lista';
    }
  }
  return null;
}

String scheduleText(ShiftPlan plan) => [
  'Turnos — ${plan.title}',
  '',
  for (final s in plan.sortedShifts)
    '${formatShortDate(s.date)}${s.time != null ? ' ${s.time}' : ''} · '
        '${s.task}: '
        '${s.assignments.isEmpty ? 'sin asignar' : s.assignments.map(plan.nameOf).join(', ')}'
        '${s.freeSlots > 0 && s.assignments.isNotEmpty ? ' (+${s.freeSlots} libre)' : ''}'
        '${s.completed ? ' ✓' : ''}',
].join('\n');
