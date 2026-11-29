import '../../../core/utils/dates.dart';

class ChecklistItem {
  const ChecklistItem({
    required this.id,
    required this.text,
    this.notes,
    required this.order,
    this.done = false,
  });

  final String id;
  final String text;
  final String? notes;
  final int order;
  final bool done;

  ChecklistItem copyWith({
    String? text,
    String? Function()? notes,
    int? order,
    bool? done,
  }) => ChecklistItem(
    id: id,
    text: text ?? this.text,
    notes: notes != null ? notes() : this.notes,
    order: order ?? this.order,
    done: done ?? this.done,
  );
}

class Checklist {
  const Checklist({
    required this.id,
    required this.title,
    this.date,
    this.archived = false,
    this.items = const [],
  });

  final String id;
  final String title;
  final DateTime? date;
  final bool archived;
  final List<ChecklistItem> items;

  ChecklistProgress get progress =>
      ChecklistProgress(items.where((i) => i.done).length, items.length);
}

class ChecklistProgress {
  const ChecklistProgress(this.done, this.total);
  final int done;
  final int total;

  /// Porcentaje entero; una lista vacía es 0 % (sin división por cero).
  int get percent => total == 0 ? 0 : (done * 100 / total).round();
  double get fraction => total == 0 ? 0 : done / total;
  bool get isComplete => total > 0 && done == total;

  @override
  String toString() => '$done/$total';
}

class ChecklistSummary {
  const ChecklistSummary({
    required this.id,
    required this.title,
    required this.date,
    required this.archived,
    required this.progress,
  });

  final String id;
  final String title;
  final DateTime? date;
  final bool archived;
  final ChecklistProgress progress;
}

enum ChecklistFilter { all, pending, done }

List<ChecklistItem> filterItems(List<ChecklistItem> items, ChecklistFilter f) =>
    switch (f) {
      ChecklistFilter.all => items,
      ChecklistFilter.pending => items.where((i) => !i.done).toList(),
      ChecklistFilter.done => items.where((i) => i.done).toList(),
    };

class ChecklistTemplate {
  const ChecklistTemplate(this.name, this.items);
  final String name;
  final List<String> items;
}

/// Plantillas iniciales opcionales y editables una vez creada la lista.
/// Son sugerencias, no procedimientos obligatorios.
const kChecklistTemplates = [
  ChecklistTemplate('Preparación de misa', [
    'Coordinar con los responsables',
    'Revisar materiales',
    'Probar el sonido',
    'Preparar las moniciones',
  ]),
  ChecklistTemplate('Reunión', [
    'Definir agenda',
    'Convocar a los participantes',
    'Preparar el lugar',
    'Designar quién toma notas',
  ]),
  ChecklistTemplate('Actividad comunitaria', [
    'Definir responsables',
    'Confirmar lugar y horario',
    'Difundir la actividad',
    'Preparar materiales',
    'Organizar la limpieza final',
  ]),
];

String checklistSummaryText(Checklist c) {
  final p = c.progress;
  return [
    c.title,
    if (c.date != null) formatDate(c.date!),
    'Progreso: $p (${p.percent} %)',
    '',
    for (final i in c.items) ...[
      '${i.done ? '[x]' : '[ ]'} ${i.text}',
      if (i.notes != null && i.notes!.isNotEmpty) '    ${i.notes}',
    ],
  ].join('\n');
}
