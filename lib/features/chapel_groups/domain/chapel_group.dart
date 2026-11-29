import '../../../core/utils/text_utils.dart';

const int kMaxGroupNameLength = 60;

/// Grupo que pertenece a la capilla (catálogo compartido entre herramientas;
/// hoy lo usa Comisiones).
class ChapelGroup {
  const ChapelGroup({
    required this.id,
    required this.name,
    this.description,
    required this.position,
  });

  final String id;
  final String name;

  /// Opcional: responsable, horario de reunión, etc.
  final String? description;
  final int position;
}

/// Nombre obligatorio y único (sin distinguir mayúsculas ni tildes).
String? validateGroupName(
  String name,
  List<ChapelGroup> existing, {
  String? editingId,
}) {
  final t = name.trim();
  if (t.isEmpty) return 'Escribe el nombre del grupo';
  if (t.length > kMaxGroupNameLength) {
    return 'Máximo $kMaxGroupNameLength caracteres';
  }
  final key = foldForSearch(t);
  for (final g in existing) {
    if (g.id != editingId && foldForSearch(g.name) == key) {
      return '«$t» ya existe';
    }
  }
  return null;
}
