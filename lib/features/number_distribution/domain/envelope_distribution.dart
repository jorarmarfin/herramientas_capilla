import '../../../core/utils/text_utils.dart';

const int kMaxEnvelopeNumber = 999999999;
const int kMaxGroups = 1000;

/// Lo que se reparte si el usuario no escribe otra cosa.
const kDefaultDistributionItem = 'sobres';

/// Cómo se reparte.
enum DistributionMode {
  /// Rangos de números consecutivos (sobres o rifas numeradas).
  numbered('Con numeración'),

  /// Solo cuántos le tocan a cada grupo (panes, cancioneros, velas…).
  quantity('Solo cantidad');

  const DistributionMode(this.label);
  final String label;
}

/// Nombre de lo que se reparte, en plural y en minúsculas; si está vacío,
/// [kDefaultDistributionItem].
String distributionItemOrDefault(String item) {
  final t = item.trim();
  return t.isEmpty ? kDefaultDistributionItem : t;
}

class Group {
  const Group({required this.id, required this.name});
  final String id;
  final String name;
}

class EnvelopeAllocation {
  const EnvelopeAllocation({
    required this.groupId,
    required this.groupName,
    required this.from,
    required this.to,
  });

  final String groupId;
  final String groupName;
  final int from;
  final int to;

  int get count => to - from + 1;

  String get rangeText => '$from–$to';

  @override
  String toString() => '$groupName: $from–$to ($count)';
}

/// Errores de validación por campo. Vacío = válido.
class DistributionErrors {
  const DistributionErrors({
    this.start,
    this.end,
    this.groupCount,
    this.names = const {},
  });

  final String? start;
  final String? end;
  final String? groupCount;

  /// Índice del grupo → mensaje.
  final Map<int, String> names;

  bool get isValid =>
      start == null && end == null && groupCount == null && names.isEmpty;
}

/// Valida la entrada (SPEC §6). [start]/[end]/[groupCount] son `null` si el
/// texto no es un entero.
DistributionErrors validateDistribution({
  required int? start,
  required int? end,
  required int? groupCount,
  required List<String> names,
  String item = kDefaultDistributionItem,
}) {
  String? startError;
  String? endError;
  String? groupsError;
  if (start == null || start < 1) {
    startError = 'Ingresa un entero positivo';
  } else if (start > kMaxEnvelopeNumber) {
    startError = 'Máximo $kMaxEnvelopeNumber';
  }
  if (end == null || end < 1) {
    endError = 'Ingresa un entero positivo';
  } else if (end > kMaxEnvelopeNumber) {
    endError = 'Máximo $kMaxEnvelopeNumber';
  } else if (start != null && startError == null && start > end) {
    endError = 'Debe ser mayor o igual al número inicial';
  }
  if (groupCount == null || groupCount < 1 || groupCount > kMaxGroups) {
    groupsError = 'Entre 1 y $kMaxGroups grupos';
  } else if (startError == null &&
      endError == null &&
      groupCount > end! - start! + 1) {
    groupsError =
        'No puede haber más grupos ($groupCount) que $item '
        '(${end - start + 1})';
  }

  final nameErrors = <int, String>{};
  final seen = <String, int>{};
  for (var i = 0; i < names.length; i++) {
    final name = names[i].trim();
    if (name.isEmpty) {
      nameErrors[i] = 'El nombre no puede estar vacío';
      continue;
    }
    final key = foldForSearch(name);
    final previous = seen[key];
    if (previous != null) {
      nameErrors[i] = 'Repetido con el grupo ${previous + 1}';
    } else {
      seen[key] = i;
    }
  }
  return DistributionErrors(
    start: startError,
    end: endError,
    groupCount: groupsError,
    names: nameErrors,
  );
}

/// Reparte el intervalo inclusivo [start]..[end] en rangos consecutivos
/// equilibrados. Los sobrantes van a los primeros grupos (SPEC §6).
/// No materializa los números: solo calcula rangos.
List<EnvelopeAllocation> distributeEnvelopes(
  int start,
  int end,
  List<Group> groups,
) {
  if (start < 1 || end < start) {
    throw ArgumentError('Intervalo inválido: $start–$end');
  }
  if (groups.isEmpty || groups.length > kMaxGroups) {
    throw ArgumentError('Cantidad de grupos inválida: ${groups.length}');
  }
  final total = end - start + 1;
  if (groups.length > total) {
    throw ArgumentError('Más grupos que sobres');
  }
  final base = total ~/ groups.length;
  final rest = total % groups.length;
  var cursor = start;
  final result = <EnvelopeAllocation>[];
  for (var i = 0; i < groups.length; i++) {
    final quantity = base + (i < rest ? 1 : 0);
    final from = cursor;
    final to = cursor + quantity - 1;
    result.add(
      EnvelopeAllocation(
        groupId: groups[i].id,
        groupName: groups[i].name.trim(),
        from: from,
        to: to,
      ),
    );
    cursor = to + 1;
  }
  return result;
}

/// Busca el grupo de un sobre (búsqueda binaria sobre rangos ordenados).
EnvelopeAllocation? findGroup(
  int number,
  List<EnvelopeAllocation> allocations,
) {
  var lo = 0;
  var hi = allocations.length - 1;
  while (lo <= hi) {
    final mid = (lo + hi) >> 1;
    final a = allocations[mid];
    if (number < a.from) {
      hi = mid - 1;
    } else if (number > a.to) {
      lo = mid + 1;
    } else {
      return a;
    }
  }
  return null;
}

/// Texto para copiar o compartir. Con numeración lista los rangos; solo
/// cantidad lista cuántos tocan a cada grupo.
String allocationsSummary(
  List<EnvelopeAllocation> allocations, {
  String item = kDefaultDistributionItem,
  DistributionMode mode = DistributionMode.numbered,
}) {
  final total = allocations.fold<int>(0, (s, a) => s + a.count);
  final numbered = mode == DistributionMode.numbered;
  return [
    'Distribución de $item',
    if (allocations.isNotEmpty)
      numbered
          ? 'Serie ${allocations.first.from}–${allocations.last.to} · '
                '$total $item · ${allocations.length} grupos'
          : '$total $item · ${allocations.length} grupos',
    '',
    for (final a in allocations)
      numbered
          ? '${a.groupName}: ${a.from} al ${a.to} (${a.count} $item)'
          : '${a.groupName}: ${a.count} $item',
  ].join('\n');
}
