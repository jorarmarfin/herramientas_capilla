import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';

enum DenominationKind { coin, bill }

class Denomination {
  const Denomination(this.cents, this.kind);
  final int cents;
  final DenominationKind kind;

  String get label => formatCents(cents);

  Map<String, Object> toJson() => {'cents': cents, 'kind': kind.name};
  factory Denomination.fromJson(Map<String, dynamic> j) => Denomination(
    j['cents'] as int,
    DenominationKind.values.byName(j['kind'] as String),
  );

  @override
  bool operator ==(Object other) =>
      other is Denomination && other.cents == cents && other.kind == kind;
  @override
  int get hashCode => Object.hash(cents, kind);
}

/// Denominaciones PEN predeterminadas (SPEC §8.3).
const kDefaultDenominations = [
  Denomination(10, DenominationKind.coin),
  Denomination(20, DenominationKind.coin),
  Denomination(50, DenominationKind.coin),
  Denomination(100, DenominationKind.coin),
  Denomination(200, DenominationKind.coin),
  Denomination(500, DenominationKind.coin),
  Denomination(1000, DenominationKind.bill),
  Denomination(2000, DenominationKind.bill),
  Denomination(5000, DenominationKind.bill),
  Denomination(10000, DenominationKind.bill),
  Denomination(20000, DenominationKind.bill),
];

const int kMaxQuantity = 1000000;

enum CollectionStatus { draft, finished }

class CollectionSession {
  const CollectionSession({
    required this.id,
    required this.title,
    required this.date,
    required this.status,
    required this.counts,
    this.transferCents = 0,
  });

  final String id;
  final String title;
  final DateTime date;
  final CollectionStatus status;

  /// Denominación (guardada históricamente) → cantidad.
  final Map<Denomination, int> counts;
  final int transferCents;

  int quantityOf(Denomination d) => counts[d] ?? 0;

  int _sum(DenominationKind kind) => counts.entries
      .where((e) => e.key.kind == kind)
      .fold(0, (s, e) => s + e.key.cents * e.value);

  int get coinsCents => _sum(DenominationKind.coin);
  int get billsCents => _sum(DenominationKind.bill);
  int get cashCents => coinsCents + billsCents;
  int get grandTotalCents => cashCents + transferCents;

  /// Filas a mostrar: configuración actual ∪ denominaciones ya registradas
  /// (para no perder datos si cambió la configuración).
  List<Denomination> rows(List<Denomination> configured) {
    final all = {...configured, ...counts.keys}.toList();
    all.sort((a, b) {
      final byKind = a.kind.index.compareTo(b.kind.index);
      return byKind != 0 ? byKind : a.cents.compareTo(b.cents);
    });
    return all;
  }
}

class CollectionSummary {
  const CollectionSummary({
    required this.id,
    required this.title,
    required this.date,
    required this.status,
    required this.grandTotalCents,
  });

  final String id;
  final String title;
  final DateTime date;
  final CollectionStatus status;
  final int grandTotalCents;
}

/// Cantidad entera no negativa. `null` si es inválida.
int? parseQuantity(String text) {
  final t = text.trim();
  if (t.isEmpty) return 0;
  if (!RegExp(r'^\d+$').hasMatch(t)) return null;
  final v = int.tryParse(t);
  if (v == null || v > kMaxQuantity) return null;
  return v;
}

String collectionSummaryText(CollectionSession s, List<Denomination> rows) => [
  'Colecta — ${s.title}',
  formatDate(s.date),
  '',
  for (final d in rows)
    if (s.quantityOf(d) > 0)
      '${d.kind == DenominationKind.coin ? 'Moneda' : 'Billete'} ${d.label} × '
          '${s.quantityOf(d)} = ${formatCents(d.cents * s.quantityOf(d))}',
  '',
  'Monedas: ${formatCents(s.coinsCents)}',
  'Billetes: ${formatCents(s.billsCents)}',
  'Total efectivo: ${formatCents(s.cashCents)}',
  if (s.transferCents > 0) ...[
    'Transferencias: ${formatCents(s.transferCents)}',
    'Total general: ${formatCents(s.grandTotalCents)}',
  ],
].join('\n');
