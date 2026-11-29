import '../../../core/utils/dates.dart';

enum CampaignStatus { active, finished }

class RosaryEntry {
  const RosaryEntry({
    required this.id,
    required this.campaignId,
    required this.date,
    this.groupName,
    required this.quantity,
  });

  final String id;
  final String campaignId;
  final DateTime date;

  /// Grupo opcional. No se registran nombres personales por defecto.
  final String? groupName;

  /// Rosarios completos (no decenas). Siempre positivo.
  final int quantity;
}

class RosaryCampaign {
  const RosaryCampaign({
    required this.id,
    required this.title,
    this.intention,
    this.target,
    required this.startDate,
    required this.status,
    this.entries = const [],
  });

  final String id;
  final String title;
  final String? intention;

  /// Meta opcional de rosarios.
  final int? target;
  final DateTime startDate;
  final CampaignStatus status;
  final List<RosaryEntry> entries;

  int get total => entries.fold(0, (s, e) => s + e.quantity);

  RosaryProgress get progress => RosaryProgress(total, target);

  /// Registros agrupados por día, más recientes primero.
  List<(DateTime, List<RosaryEntry>)> get entriesByDay {
    final map = <String, List<RosaryEntry>>{};
    for (final e in entries) {
      map.putIfAbsent(dayKey(e.date), () => []).add(e);
    }
    final keys = map.keys.toList()..sort((a, b) => b.compareTo(a));
    return [for (final k in keys) (dateOnly(map[k]!.first.date), map[k]!)];
  }

  /// Total por grupo (sin grupo → «Sin grupo»).
  Map<String, int> get totalsByGroup {
    final map = <String, int>{};
    for (final e in entries) {
      final g = e.groupName ?? 'Sin grupo';
      map[g] = (map[g] ?? 0) + e.quantity;
    }
    return map;
  }
}

class RosaryProgress {
  const RosaryProgress(this.total, this.target);
  final int total;
  final int? target;

  /// Restante limitado a cero; `null` si no hay meta.
  int? get remaining {
    if (target == null) return null;
    final r = target! - total;
    return r < 0 ? 0 : r;
  }

  double? get fraction =>
      target == null || target == 0 ? null : (total / target!).clamp(0.0, 1.0);

  bool get reached => target != null && total >= target!;

  @override
  String toString() => target == null ? '$total' : '$total/$target';
}

class CampaignSummary {
  const CampaignSummary({
    required this.id,
    required this.title,
    required this.status,
    required this.startDate,
    required this.progress,
  });

  final String id;
  final String title;
  final CampaignStatus status;
  final DateTime startDate;
  final RosaryProgress progress;
}

/// Entero positivo para cantidades y metas; `null` si es inválido.
int? parsePositiveInt(String text, {int max = 1000000}) {
  final t = text.trim();
  if (!RegExp(r'^\d+$').hasMatch(t)) return null;
  final v = int.tryParse(t);
  if (v == null || v <= 0 || v > max) return null;
  return v;
}

String campaignSummaryText(RosaryCampaign c) {
  final p = c.progress;
  return [
    'Campaña de rosarios — ${c.title}',
    if (c.intention != null) 'Intención: ${c.intention}',
    'Desde ${formatDate(c.startDate)}',
    'Rosarios rezados: ${c.total}${c.target == null ? '' : ' de ${c.target}'}',
    if (p.remaining != null) 'Restantes: ${p.remaining}',
    if (c.totalsByGroup.length > 1 ||
        (c.totalsByGroup.isNotEmpty &&
            !c.totalsByGroup.containsKey('Sin grupo'))) ...[
      '',
      for (final e in c.totalsByGroup.entries) '${e.key}: ${e.value}',
    ],
  ].join('\n');
}
