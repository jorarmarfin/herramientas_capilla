import '../../../core/storage/json_document_store.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/ids.dart' as ids;
import '../../../core/utils/money.dart';
import '../../../core/utils/text_utils.dart';

class ContributionError implements Exception {
  const ContributionError(this.message);
  final String message;
  @override
  String toString() => message;
}

class Payment {
  const Payment({
    required this.id,
    required this.amountCents,
    required this.date,
    this.note,
  });

  final String id;
  final int amountCents;
  final DateTime date;
  final String? note;

  Map<String, dynamic> toJson() => {
    'id': id,
    'amountCents': amountCents,
    'date': date.millisecondsSinceEpoch,
    'note': note,
  };

  factory Payment.fromJson(Map<String, dynamic> j) {
    final amount = j['amountCents'] as int;
    if (amount <= 0) throw const FormatException('Abono no positivo');
    return Payment(
      id: j['id'] as String,
      amountCents: amount,
      date: DateTime.fromMillisecondsSinceEpoch(j['date'] as int),
      note: j['note'] as String?,
    );
  }
}

class Share {
  const Share({
    required this.participantId,
    required this.name,
    required this.assignedCents,
    this.payments = const [],
  });

  final String participantId;
  final String name;
  final int assignedCents;
  final List<Payment> payments;

  int get paidCents => payments.fold(0, (s, p) => s + p.amountCents);

  /// Lo que falta pagar (nunca negativo).
  int get pendingCents {
    final p = assignedCents - paidCents;
    return p < 0 ? 0 : p;
  }

  /// Saldo a favor, mostrado aparte del pendiente.
  int get surplusCents {
    final s = paidCents - assignedCents;
    return s < 0 ? 0 : s;
  }

  Share copyWith({String? name, int? assignedCents, List<Payment>? payments}) =>
      Share(
        participantId: participantId,
        name: name ?? this.name,
        assignedCents: assignedCents ?? this.assignedCents,
        payments: payments ?? this.payments,
      );

  Map<String, dynamic> toJson() => {
    'participantId': participantId,
    'name': name,
    'assignedCents': assignedCents,
    'payments': payments.map((p) => p.toJson()).toList(),
  };

  factory Share.fromJson(Map<String, dynamic> j) => Share(
    participantId: j['participantId'] as String,
    name: j['name'] as String,
    assignedCents: j['assignedCents'] as int,
    payments: (j['payments'] as List)
        .map((e) => Payment.fromJson(e as Map<String, dynamic>))
        .toList(),
  );
}

class ContributionPlan {
  const ContributionPlan({
    required this.id,
    required this.title,
    required this.targetCents,
    required this.shares,
  });

  final String id;
  final String title;
  final int targetCents;
  final List<Share> shares;

  int get receivedCents => shares.fold(0, (s, x) => s + x.paidCents);

  /// Suma de pendientes individuales: no compensa con excedentes ajenos.
  int get pendingCents => shares.fold(0, (s, x) => s + x.pendingCents);
  int get surplusCents => shares.fold(0, (s, x) => s + x.surplusCents);

  Share share(String participantId) =>
      shares.firstWhere((s) => s.participantId == participantId);

  ContributionPlan copyWith({
    String? title,
    int? targetCents,
    List<Share>? shares,
  }) => ContributionPlan(
    id: id,
    title: title ?? this.title,
    targetCents: targetCents ?? this.targetCents,
    shares: shares ?? this.shares,
  );

  Map<String, dynamic> toJson() => {
    'v': 1,
    'id': id,
    'title': title,
    'targetCents': targetCents,
    'shares': shares.map((s) => s.toJson()).toList(),
  };

  factory ContributionPlan.fromJson(Map<String, dynamic> j) {
    checkDocumentVersion(j, 1);
    final plan = ContributionPlan(
      id: j['id'] as String,
      title: j['title'] as String,
      targetCents: j['targetCents'] as int,
      shares: (j['shares'] as List)
          .map((e) => Share.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
    final sum = plan.shares.fold(0, (s, x) => s + x.assignedCents);
    if (plan.shares.isEmpty || sum != plan.targetCents) {
      throw const FormatException('Cuotas inconsistentes con la meta');
    }
    return plan;
  }
}

/// Valida nombres: al menos uno, no vacíos, únicos.
String? validateParticipantNames(List<String> names) {
  final clean = names.map((n) => n.trim()).toList();
  if (clean.isEmpty) return 'Agrega al menos un participante';
  if (clean.any((n) => n.isEmpty)) return 'Hay nombres vacíos';
  final seen = <String>{};
  for (final n in clean) {
    if (!seen.add(foldForSearch(n))) return '«$n» está repetido';
  }
  return null;
}

ContributionPlan createContributionPlan({
  required String title,
  required int targetCents,
  required List<String> names,
  String Function()? newId,
}) {
  final makeId = newId ?? ids.newId;
  final error = validateParticipantNames(names);
  if (error != null) throw ContributionError(error);
  if (targetCents <= 0) {
    throw const ContributionError('La meta debe ser mayor a cero');
  }
  final split = splitCentsEvenly(targetCents, names.length);
  return ContributionPlan(
    id: makeId(),
    title: title.trim(),
    targetCents: targetCents,
    shares: [
      for (var i = 0; i < names.length; i++)
        Share(
          participantId: makeId(),
          name: names[i].trim(),
          assignedCents: split[i],
        ),
    ],
  );
}

/// Cuotas manuales: su suma debe coincidir con la meta.
ContributionPlan setManualShares(
  ContributionPlan plan,
  Map<String, int> assigned,
) {
  if (assigned.values.any((v) => v < 0)) {
    throw const ContributionError('Las cuotas no pueden ser negativas');
  }
  final sum = plan.shares.fold(
    0,
    (s, x) => s + (assigned[x.participantId] ?? x.assignedCents),
  );
  if (sum != plan.targetCents) {
    throw ContributionError(
      'Las cuotas suman ${formatCents(sum)} y la meta es '
      '${formatCents(plan.targetCents)}',
    );
  }
  return plan.copyWith(
    shares: [
      for (final s in plan.shares)
        s.copyWith(assignedCents: assigned[s.participantId] ?? s.assignedCents),
    ],
  );
}

class ShareChange {
  const ShareChange(this.name, this.oldCents, this.newCents, this.hasPayments);
  final String name;

  /// `null` si es nuevo participante.
  final int? oldCents;

  /// `null` si se retira.
  final int? newCents;
  final bool hasPayments;
}

class ChangePreview {
  const ChangePreview(this.plan, this.changes);
  final ContributionPlan plan;
  final List<ShareChange> changes;
}

/// Vista previa de cambio de meta o integrantes (SPEC §8.6). Reparte la nueva
/// meta en partes iguales entre los integrantes resultantes; no aplica nada
/// hasta que el usuario confirme. [members] son pares (id existente o
/// `null` si es nuevo, nombre).
ChangePreview previewPlanChange(
  ContributionPlan plan, {
  required int targetCents,
  required List<(String?, String)> members,
  String Function()? newId,
}) {
  final makeId = newId ?? ids.newId;
  if (targetCents <= 0) {
    throw const ContributionError('La meta debe ser mayor a cero');
  }
  final error = validateParticipantNames(members.map((m) => m.$2).toList());
  if (error != null) throw ContributionError(error);
  final keptIds = members.map((m) => m.$1).whereType<String>().toSet();
  for (final s in plan.shares) {
    if (!keptIds.contains(s.participantId) && s.payments.isNotEmpty) {
      throw ContributionError(
        '${s.name} tiene abonos registrados. Corrígelos o elimínalos antes '
        'de retirarlo.',
      );
    }
  }
  final split = splitCentsEvenly(targetCents, members.length);
  final newShares = <Share>[];
  final changes = <ShareChange>[];
  for (var i = 0; i < members.length; i++) {
    final (id, name) = members[i];
    final old = id == null ? null : plan.share(id);
    newShares.add(
      old == null
          ? Share(
              participantId: makeId(),
              name: name.trim(),
              assignedCents: split[i],
            )
          : old.copyWith(name: name.trim(), assignedCents: split[i]),
    );
    if (old == null || old.assignedCents != split[i]) {
      changes.add(
        ShareChange(
          name.trim(),
          old?.assignedCents,
          split[i],
          old?.payments.isNotEmpty ?? false,
        ),
      );
    }
  }
  for (final s in plan.shares) {
    if (!keptIds.contains(s.participantId)) {
      changes.add(ShareChange(s.name, s.assignedCents, null, false));
    }
  }
  return ChangePreview(
    plan.copyWith(targetCents: targetCents, shares: newShares),
    changes,
  );
}

/// `true` si el abono deja saldo a favor (requiere confirmación).
bool paymentExceedsPending(
  Share share,
  int amountCents, {
  String? replacingId,
}) {
  final paidWithout = share.payments
      .where((p) => p.id != replacingId)
      .fold(0, (s, p) => s + p.amountCents);
  return paidWithout + amountCents > share.assignedCents;
}

ContributionPlan addPayment(
  ContributionPlan plan,
  String participantId, {
  required int amountCents,
  required DateTime date,
  String? note,
  String Function()? newId,
}) {
  if (amountCents <= 0) {
    throw const ContributionError('El abono debe ser mayor a cero');
  }
  final payment = Payment(
    id: (newId ?? ids.newId)(),
    amountCents: amountCents,
    date: date,
    note: (note?.trim().isEmpty ?? true) ? null : note!.trim(),
  );
  return _mapShare(
    plan,
    participantId,
    (s) => s.copyWith(payments: [...s.payments, payment]),
  );
}

ContributionPlan editPayment(
  ContributionPlan plan,
  String participantId,
  Payment payment,
) {
  if (payment.amountCents <= 0) {
    throw const ContributionError('El abono debe ser mayor a cero');
  }
  return _mapShare(
    plan,
    participantId,
    (s) => s.copyWith(
      payments: [for (final p in s.payments) p.id == payment.id ? payment : p],
    ),
  );
}

ContributionPlan deletePayment(
  ContributionPlan plan,
  String participantId,
  String paymentId,
) => _mapShare(
  plan,
  participantId,
  (s) =>
      s.copyWith(payments: s.payments.where((p) => p.id != paymentId).toList()),
);

ContributionPlan _mapShare(
  ContributionPlan plan,
  String participantId,
  Share Function(Share s) fn,
) => plan.copyWith(
  shares: [
    for (final s in plan.shares) s.participantId == participantId ? fn(s) : s,
  ],
);

String contributionSummaryText(ContributionPlan p) => [
  'Aportes — ${p.title}',
  'Meta: ${formatCents(p.targetCents)}',
  'Recibido: ${formatCents(p.receivedCents)}',
  'Pendiente: ${formatCents(p.pendingCents)}',
  if (p.surplusCents > 0) 'Excedente: ${formatCents(p.surplusCents)}',
  '',
  for (final s in p.shares)
    '${s.name}: cuota ${formatCents(s.assignedCents)}, pagado '
        '${formatCents(s.paidCents)}, pendiente ${formatCents(s.pendingCents)}'
        '${s.surplusCents > 0 ? ', a favor ${formatCents(s.surplusCents)}' : ''}',
  '',
  'Actualizado: ${formatDate(DateTime.now())}',
].join('\n');
