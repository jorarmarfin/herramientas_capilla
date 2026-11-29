import '../../../core/storage/json_document_store.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/text_utils.dart';

/// Área de una comisión (ej. Capilla, Cocina, Patio) y el grupo a cargo.
class CommissionArea {
  const CommissionArea({
    required this.id,
    required this.name,
    this.groupId,
    this.done = false,
  });

  final String id;
  final String name;

  /// Grupo de «Mis grupos»; `null` = sin asignar.
  final String? groupId;
  final bool done;

  CommissionArea copyWith({
    String? name,
    String? Function()? groupId,
    bool? done,
  }) => CommissionArea(
    id: id,
    name: name ?? this.name,
    groupId: groupId != null ? groupId() : this.groupId,
    done: done ?? this.done,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'groupId': groupId,
    'done': done,
  };

  factory CommissionArea.fromJson(Map<String, dynamic> j) => CommissionArea(
    id: j['id'] as String,
    name: j['name'] as String,
    groupId: j['groupId'] as String?,
    done: j['done'] as bool,
  );
}

/// Comisión: una tarea principal repartida en áreas asignadas a grupos.
class Commission {
  const Commission({
    required this.id,
    required this.title,
    this.date,
    this.areas = const [],
  });

  final String id;

  /// Tarea principal (ej. «Limpieza de la capilla»).
  final String title;
  final DateTime? date;
  final List<CommissionArea> areas;

  int get doneCount => areas.where((a) => a.done).length;
  int get assignedCount => areas.where((a) => a.groupId != null).length;

  Commission copyWith({
    String? title,
    DateTime? Function()? date,
    List<CommissionArea>? areas,
  }) => Commission(
    id: id,
    title: title ?? this.title,
    date: date != null ? date() : this.date,
    areas: areas ?? this.areas,
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'id': id,
    'title': title,
    'date': date?.millisecondsSinceEpoch,
    'areas': areas.map((a) => a.toJson()).toList(),
  };

  factory Commission.fromJson(Map<String, dynamic> j) {
    checkDocumentVersion(j, 1);
    final areas = (j['areas'] as List)
        .map((e) => CommissionArea.fromJson(e as Map<String, dynamic>))
        .toList();
    if (areas.map((a) => a.id).toSet().length != areas.length) {
      throw const FormatException('Áreas con id repetido');
    }
    return Commission(
      id: j['id'] as String,
      title: j['title'] as String,
      date: j['date'] == null
          ? null
          : DateTime.fromMillisecondsSinceEpoch(j['date'] as int),
      areas: areas,
    );
  }
}

/// Sugerencias rápidas de áreas (editables y opcionales).
const kSuggestedAreas = [
  'Capilla',
  'Altar y presbiterio',
  'Sacristía',
  'Cocina',
  'Patio',
  'Baños',
  'Jardín',
  'Salón parroquial',
];

String? validateAreaName(
  String name,
  List<CommissionArea> existing, {
  String? editingId,
}) {
  final t = name.trim();
  if (t.isEmpty) return 'Escribe el nombre del área';
  final key = foldForSearch(t);
  for (final a in existing) {
    if (a.id != editingId && foldForSearch(a.name) == key) {
      return '«$t» ya está en la comisión';
    }
  }
  return null;
}

/// Asigna los grupos en orden: área 1 → grupo 1, área 2 → grupo 2…
/// Si hay más áreas que grupos, se vuelve a empezar (un grupo puede tener
/// varias áreas). Las áreas marcadas como hechas no cambian.
List<CommissionArea> assignInOrder(
  List<CommissionArea> areas,
  List<String> groupIds,
) {
  if (groupIds.isEmpty) return areas;
  var k = 0;
  return [
    for (final a in areas)
      a.done ? a : a.copyWith(groupId: () => groupIds[k++ % groupIds.length]),
  ];
}

/// Rota las asignaciones para la siguiente vez: cada área recibe el grupo
/// que tenía el área anterior (la primera recibe el de la última). Reinicia
/// el avance (nadie ha hecho aún su nueva área).
List<CommissionArea> rotateGroups(List<CommissionArea> areas) {
  if (areas.length < 2) {
    return [for (final a in areas) a.copyWith(done: false)];
  }
  final n = areas.length;
  return [
    for (var i = 0; i < n; i++)
      areas[i].copyWith(
        groupId: () => areas[(i - 1 + n) % n].groupId,
        done: false,
      ),
  ];
}

/// Mensaje para WhatsApp. [groupName] resuelve el nombre de cada grupo.
String commissionShareText(
  Commission c,
  String? Function(String id) groupName,
) {
  String who(CommissionArea a) {
    if (a.groupId == null) return 'Sin asignar';
    return groupName(a.groupId!) ?? 'Grupo eliminado';
  }

  return [
    '*🧹 ${c.title}*',
    if (c.date != null) '📅 ${formatLongDate(c.date!)}',
    '',
    for (final a in c.areas) '${a.done ? '✅' : '▫️'} *${a.name}:* ${who(a)}',
    '',
    'Avance: ${c.doneCount}/${c.areas.length}',
    '_Enviado desde Herramientas Capilla_',
  ].join('\n');
}
