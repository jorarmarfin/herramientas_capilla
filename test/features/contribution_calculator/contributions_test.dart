import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/storage/json_document_store.dart';
import 'package:herramientas_capilla/core/utils/money.dart';
import 'package:herramientas_capilla/features/contribution_calculator/data/contribution_repository.dart';
import 'package:herramientas_capilla/features/contribution_calculator/domain/contributions.dart';

import '../../helpers/test_app.dart';

ContributionPlan hundredByThree() {
  var n = 0;
  return createContributionPlan(
    title: 'Flores',
    targetCents: 10000,
    names: ['Ana', 'Beto', 'Carla'],
    newId: () => 'id${n++}',
  );
}

void main() {
  final day = DateTime(2026, 11, 28);

  test('S/ 100 entre 3 = 33.34, 33.33 y 33.33', () {
    final p = hundredByThree();
    expect(p.shares.map((s) => formatCents(s.assignedCents)), [
      'S/ 33.34',
      'S/ 33.33',
      'S/ 33.33',
    ]);
    expect(p.pendingCents, 10000);
  });

  test('abono de S/ 10 al primero deja S/ 23.34 pendientes', () {
    var p = hundredByThree();
    final first = p.shares.first.participantId;
    p = addPayment(p, first, amountCents: 1000, date: day);
    expect(formatCents(p.share(first).pendingCents), 'S/ 23.34');
    expect(p.receivedCents, 1000);
    expect(p.pendingCents, 9000);
  });

  test('rechaza abonos no positivos', () {
    final p = hundredByThree();
    expect(
      () => addPayment(
        p,
        p.shares.first.participantId,
        amountCents: 0,
        date: day,
      ),
      throwsA(isA<ContributionError>()),
    );
  });

  test('excedente: se advierte y va aparte; no compensa deudas ajenas', () {
    var p = hundredByThree();
    final a = p.shares[0];
    expect(paymentExceedsPending(a, 4000), isTrue);
    p = addPayment(p, a.participantId, amountCents: 4000, date: day);
    expect(p.share(a.participantId).surplusCents, 666);
    expect(p.share(a.participantId).pendingCents, 0);
    expect(p.surplusCents, 666);
    // Pendiente global = suma de pendientes individuales.
    expect(p.pendingCents, 6666);
  });

  test('corregir y eliminar abonos', () {
    var p = hundredByThree();
    final id = p.shares.first.participantId;
    p = addPayment(p, id, amountCents: 1000, date: day, newId: () => 'pay');
    p = editPayment(p, id, Payment(id: 'pay', amountCents: 500, date: day));
    expect(p.share(id).paidCents, 500);
    p = deletePayment(p, id, 'pay');
    expect(p.share(id).paidCents, 0);
  });

  test('cuotas manuales deben sumar la meta', () {
    final p = hundredByThree();
    final ids = p.shares.map((s) => s.participantId).toList();
    expect(
      () => setManualShares(p, {ids[0]: 5000, ids[1]: 2500, ids[2]: 2000}),
      throwsA(isA<ContributionError>()),
    );
    final ok = setManualShares(p, {ids[0]: 5000, ids[1]: 2500, ids[2]: 2500});
    expect(ok.shares.first.assignedCents, 5000);
  });

  test('cambiar integrantes: vista previa y bloqueo con abonos', () {
    var p = hundredByThree();
    final ids = p.shares.map((s) => s.participantId).toList();
    p = addPayment(p, ids[2], amountCents: 100, date: day);
    expect(
      () => previewPlanChange(
        p,
        targetCents: 10000,
        members: [(ids[0], 'Ana'), (ids[1], 'Beto')],
      ),
      throwsA(isA<ContributionError>()),
    );
    final preview = previewPlanChange(
      p,
      targetCents: 12000,
      members: [
        (ids[0], 'Ana'),
        (ids[1], 'Beto'),
        (ids[2], 'Carla'),
        (null, 'Dora'),
      ],
    );
    expect(preview.plan.shares.map((s) => s.assignedCents), [
      3000,
      3000,
      3000,
      3000,
    ]);
    expect(preview.changes.length, 4);
    expect(
      preview.changes.firstWhere((c) => c.name == 'Carla').hasPayments,
      isTrue,
    );
    // Los abonos se conservan.
    expect(preview.plan.share(ids[2]).paidCents, 100);
    // La vista previa no modifica el plan original.
    expect(p.targetCents, 10000);
  });

  test('nombres únicos y al menos uno', () {
    expect(validateParticipantNames([]), isNotNull);
    expect(validateParticipantNames(['Ana', 'ana']), isNotNull);
    expect(validateParticipantNames(['Ana']), isNull);
  });

  test('persistencia de varios cálculos', () async {
    final repo = ContributionRepository(await openTestDatabase());
    final p = hundredByThree();
    await repo.save(
      addPayment(p, p.shares.first.participantId, amountCents: 1000, date: day),
    );
    final loaded = await repo.load(p.id) as DocumentLoaded<ContributionPlan>;
    expect(loaded.value.receivedCents, 1000);
    await repo.save(
      createContributionPlan(title: 'Otro', targetCents: 500, names: ['X']),
    );
    expect((await repo.list()).length, 2);
  });

  test('resumen copiable', () {
    final text = contributionSummaryText(hundredByThree());
    expect(text, contains('Meta: S/ 100.00'));
    expect(text, contains('Ana: cuota S/ 33.34'));
  });
}
