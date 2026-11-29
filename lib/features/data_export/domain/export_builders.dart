import '../../activity_calendar/domain/activity.dart';
import '../../attendance/domain/attendance.dart';
import '../../chapel_groups/domain/chapel_group.dart';
import '../../checklist/domain/checklist.dart';
import '../../collection_calculator/domain/collection.dart';
import '../../commissions/domain/commissions.dart';
import '../../contribution_calculator/domain/contributions.dart';
import '../../number_distribution/data/distribution_repository.dart';
import '../../number_distribution/domain/envelope_distribution.dart';
import '../../raffle/domain/raffle.dart';
import '../../rosary_counter/domain/rosary.dart';
import '../../service_shifts/domain/service_shifts.dart';
import 'export_sheet.dart';

/// Todo lo que se exporta, ya cargado de la base local.
class ExportData {
  const ExportData({
    this.groups = const [],
    this.activities = const [],
    this.raffles = const [],
    this.distributions = const [],
    this.attendance = const [],
    this.shifts = const [],
    this.commissions = const [],
    this.checklists = const [],
    this.collections = const [],
    this.contributions = const [],
    this.rosaries = const [],
    this.skippedCorrupt = 0,
  });

  final List<ChapelGroup> groups;
  final List<Activity> activities;
  final List<RaffleSession> raffles;
  final List<DistributionDraft> distributions;
  final List<AttendanceSession> attendance;
  final List<ShiftPlan> shifts;
  final List<Commission> commissions;
  final List<Checklist> checklists;
  final List<CollectionSession> collections;
  final List<ContributionPlan> contributions;
  final List<RosaryCampaign> rosaries;

  /// Registros dañados que no se pudieron leer (se informan en el resumen).
  final int skippedCorrupt;
}

const _t = ColumnKind.text;
const _i = ColumnKind.integer;
const _m = ColumnKind.money;
const _d = ColumnKind.date;
const _dt = ColumnKind.dateTime;
const _b = ColumnKind.boolean;

ExportColumn _c(String title, [ColumnKind kind = _t]) =>
    ExportColumn(title, kind);

/// Construye el libro: una hoja de resumen y una por herramienta con datos.
List<ExportSheet> buildExportSheets(ExportData data, {required DateTime now}) {
  final sheets = <ExportSheet>[
    _groups(data.groups),
    buildActivitiesSheet(data.activities),
    _raffles(data.raffles),
    _distributions(data.distributions),
    _attendance(data.attendance),
    _shifts(data.shifts),
    _commissions(data.commissions, data.groups),
    _checklists(data.checklists),
    _collections(data.collections),
    ..._contributions(data.contributions),
    _rosaries(data.rosaries),
  ];
  final counts = <String, int>{
    'Mis grupos': data.groups.length,
    'Calendario POA (actividades)': data.activities.length,
    'Sorteos': data.raffles.length,
    'Distribuciones': data.distributions.length,
    'Asistencia (sesiones)': data.attendance.length,
    'Turnos (planes)': data.shifts.length,
    'Comisiones': data.commissions.length,
    'Checklist (listas)': data.checklists.length,
    'Colectas': data.collections.length,
    'Aportes (planes)': data.contributions.length,
    'Rosarios (campañas)': data.rosaries.length,
  };
  final summary = ExportSheet(
    name: 'Resumen',
    columns: [_c('Herramienta'), _c('Registros', _i)],
    rows: [
      for (final e in counts.entries) [e.key, e.value],
      [],
      ['Exportado el ${_stamp(now)}', null],
      if (data.skippedCorrupt > 0)
        ['Registros dañados omitidos', data.skippedCorrupt],
      ['Herramientas Capilla · datos guardados solo en este teléfono', null],
    ],
  );
  return [summary, ...sheets.where((s) => !s.isEmpty)];
}

String _two(int v) => v.toString().padLeft(2, '0');

String _stamp(DateTime d) =>
    '${_two(d.day)}/${_two(d.month)}/${d.year} ${_two(d.hour)}:${_two(d.minute)}';

ExportSheet _groups(List<ChapelGroup> groups) => ExportSheet(
  name: 'Mis grupos',
  columns: [_c('N.º', _i), _c('Grupo'), _c('Descripción')],
  rows: [
    for (final (i, g) in groups.indexed) [i + 1, g.name, g.description],
  ],
);

/// Hoja del Calendario POA; también la usa la descarga propia del
/// calendario (todo, un mes o un día).
ExportSheet buildActivitiesSheet(
  List<Activity> items, {
  String name = 'Calendario POA',
}) => ExportSheet(
  name: name,
  columns: [
    _c('Fecha', _d),
    _c('Día'),
    _c('Inicio'),
    _c('Fin'),
    _c('Actividad'),
    _c('Lugar'),
    _c('Responsable'),
    _c('Notas'),
    _c('Realizada', _b),
  ],
  rows: [
    for (final a in sortActivities(items))
      [
        a.date,
        _weekday(a.date),
        a.startMinutes == null ? 'Todo el día' : formatMinutes(a.startMinutes!),
        a.endMinutes == null ? null : formatMinutes(a.endMinutes!),
        a.title,
        a.place,
        a.responsible,
        a.notes,
        a.done,
      ],
  ],
);

const _weekdays = [
  'lunes',
  'martes',
  'miércoles',
  'jueves',
  'viernes',
  'sábado',
  'domingo',
];

String _weekday(DateTime d) => _weekdays[d.weekday - 1];

ExportSheet _raffles(List<RaffleSession> raffles) {
  final rows = <List<Object?>>[];
  for (final s in raffles) {
    final drawn = {for (final d in s.draws) d.participantId: d};
    final ordered = [
      ...s.draws.map((d) => s.participant(d.participantId)),
      ...s.participants.where((p) => !drawn.containsKey(p.id)),
    ];
    for (final p in ordered) {
      final d = drawn[p.id];
      rows.add([
        s.displayTitle,
        s.kind.label,
        raffleStatusLabel(s.status),
        s.createdAt,
        d?.position,
        p.name,
        d == null ? 'Pendiente' : 'Salió',
        d?.drawnAt,
      ]);
    }
  }
  return ExportSheet(
    name: 'Sorteos',
    columns: [
      _c('Sorteo'),
      _c('Tipo'),
      _c('Estado'),
      _c('Creado', _dt),
      _c('Orden de salida', _i),
      _c('Participante'),
      _c('Resultado'),
      _c('Salió el', _dt),
    ],
    rows: rows,
  );
}

ExportSheet _distributions(List<DistributionDraft> items) {
  final rows = <List<Object?>>[];
  for (final d in items) {
    final item = distributionItemOrDefault(d.item);
    final result = d.result();
    final numbered = d.mode == DistributionMode.numbered;
    if (result == null) {
      for (final name in d.names) {
        rows.add([
          d.title,
          item,
          d.mode.label,
          'Sin distribuir',
          name,
          null,
          null,
          null,
        ]);
      }
      continue;
    }
    for (final a in result) {
      rows.add([
        d.title,
        item,
        d.mode.label,
        'Distribuida',
        a.groupName,
        numbered ? a.from : null,
        numbered ? a.to : null,
        a.count,
      ]);
    }
  }
  return ExportSheet(
    name: 'Distribuciones',
    columns: [
      _c('Distribución'),
      _c('Qué se reparte'),
      _c('Modo'),
      _c('Estado'),
      _c('Grupo'),
      _c('Desde', _i),
      _c('Hasta', _i),
      _c('Cantidad', _i),
    ],
    rows: rows,
  );
}

ExportSheet _attendance(List<AttendanceSession> sessions) => ExportSheet(
  name: 'Asistencia',
  columns: [
    _c('Actividad'),
    _c('Fecha', _dt),
    _c('Estado'),
    _c('Categoría'),
    _c('Cantidad', _i),
    _c('Total de la actividad', _i),
  ],
  rows: [
    for (final s in sessions)
      for (final c in s.categories)
        [s.title, s.date, s.status.label, c.name, c.count, s.total],
  ],
);

ExportSheet _shifts(List<ShiftPlan> plans) {
  final rows = <List<Object?>>[];
  for (final p in plans) {
    final names = {for (final x in p.participants) x.id: x.name};
    for (final s in p.sortedShifts) {
      rows.add([
        p.title,
        s.date,
        s.time,
        s.task,
        s.slots,
        s.assignments.map((id) => names[id] ?? '?').join(', '),
        s.completed,
      ]);
    }
  }
  return ExportSheet(
    name: 'Turnos',
    columns: [
      _c('Plan'),
      _c('Fecha', _d),
      _c('Hora'),
      _c('Tarea'),
      _c('Cupos', _i),
      _c('Responsables'),
      _c('Cumplido', _b),
    ],
    rows: rows,
  );
}

ExportSheet _commissions(List<Commission> items, List<ChapelGroup> groups) {
  final names = {for (final g in groups) g.id: g.name};
  return ExportSheet(
    name: 'Comisiones',
    columns: [
      _c('Tarea principal'),
      _c('Fecha', _d),
      _c('Área'),
      _c('Grupo'),
      _c('Hecha', _b),
    ],
    rows: [
      for (final c in items)
        for (final a in c.areas)
          [
            c.title,
            c.date,
            a.name,
            a.groupId == null
                ? 'Sin asignar'
                : (names[a.groupId] ?? 'Grupo borrado'),
            a.done,
          ],
    ],
  );
}

ExportSheet _checklists(List<Checklist> lists) => ExportSheet(
  name: 'Checklist',
  columns: [
    _c('Lista'),
    _c('Fecha', _d),
    _c('Archivada', _b),
    _c('Tarea'),
    _c('Notas'),
    _c('Hecha', _b),
  ],
  rows: [
    for (final l in lists)
      for (final item in [...l.items]..sort((a, b) => a.order - b.order))
        [l.title, l.date, l.archived, item.text, item.notes, item.done],
  ],
);

ExportSheet _collections(List<CollectionSession> sessions) {
  final rows = <List<Object?>>[];
  for (final s in sessions) {
    final status = s.status == CollectionStatus.finished
        ? 'Cerrada'
        : 'Borrador';
    final entries = s.counts.entries.where((e) => e.value > 0).toList()
      ..sort((a, b) => b.key.cents.compareTo(a.key.cents));
    for (final e in entries) {
      rows.add([
        s.title,
        s.date,
        status,
        e.key.kind == DenominationKind.bill ? 'Billete' : 'Moneda',
        e.key.cents,
        e.value,
        e.key.cents * e.value,
      ]);
    }
    if (s.transferCents > 0) {
      rows.add([
        s.title,
        s.date,
        status,
        'Transferencias / Yape',
        null,
        null,
        s.transferCents,
      ]);
    }
    rows.add([s.title, s.date, status, 'TOTAL', null, null, s.grandTotalCents]);
  }
  return ExportSheet(
    name: 'Colectas',
    columns: [
      _c('Colecta'),
      _c('Fecha', _d),
      _c('Estado'),
      _c('Concepto'),
      _c('Denominación', _m),
      _c('Cantidad', _i),
      _c('Subtotal', _m),
    ],
    rows: rows,
  );
}

List<ExportSheet> _contributions(List<ContributionPlan> plans) => [
  ExportSheet(
    name: 'Aportes',
    columns: [
      _c('Plan'),
      _c('Meta', _m),
      _c('Participante'),
      _c('Le toca', _m),
      _c('Pagado', _m),
      _c('Pendiente', _m),
      _c('Excedente', _m),
    ],
    rows: [
      for (final p in plans)
        for (final s in p.shares)
          [
            p.title,
            p.targetCents,
            s.name,
            s.assignedCents,
            s.paidCents,
            s.pendingCents,
            s.surplusCents,
          ],
    ],
  ),
  ExportSheet(
    name: 'Pagos de aportes',
    columns: [
      _c('Plan'),
      _c('Participante'),
      _c('Fecha', _dt),
      _c('Monto', _m),
      _c('Nota'),
    ],
    rows: [
      for (final p in plans)
        for (final s in p.shares)
          for (final pay in s.payments)
            [p.title, s.name, pay.date, pay.amountCents, pay.note],
    ],
  ),
];

ExportSheet _rosaries(List<RosaryCampaign> campaigns) => ExportSheet(
  name: 'Rosarios',
  columns: [
    _c('Campaña'),
    _c('Intención'),
    _c('Meta', _i),
    _c('Total de la campaña', _i),
    _c('Fecha', _d),
    _c('Grupo'),
    _c('Rosarios', _i),
  ],
  rows: [
    for (final c in campaigns)
      for (final e in [...c.entries]..sort((a, b) => a.date.compareTo(b.date)))
        [
          c.title,
          c.intention,
          c.target,
          c.total,
          e.date,
          e.groupName ?? 'Sin grupo',
          e.quantity,
        ],
  ],
);
