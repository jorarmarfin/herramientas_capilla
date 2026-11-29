import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/corrupt_data_view.dart';
import '../../../../core/widgets/date_picker_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/contribution_repository.dart';
import '../../domain/contributions.dart';
import '../providers/contribution_providers.dart';

class ContributionScreen extends ConsumerWidget {
  const ContributionScreen({super.key, required this.planId});
  final String planId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(contributionProvider(planId));
    final controller = ref.read(contributionProvider(planId).notifier);
    final plan = switch (async.value) {
      DocumentLoaded(:final value) => value,
      _ => null,
    };

    Future<void> run(Future<void> Function() op) async {
      try {
        await op();
      } on ContributionError catch (e) {
        if (context.mounted) showMessage(context, e.message);
      } catch (_) {
        if (context.mounted) showMessage(context, 'No se pudo guardar');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(plan?.title ?? 'Aportes'),
        actions: [
          if (plan != null) ...[
            IconButton(
              tooltip: 'Copiar resumen',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () =>
                  copyToClipboard(context, contributionSummaryText(plan)),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'members':
                    final preview = await showDialog<ChangePreview>(
                      context: context,
                      builder: (_) => _EditPlanDialog(plan: plan),
                    );
                    if (preview != null) {
                      await run(() => controller.save(preview.plan));
                    }
                  case 'manual':
                    final shares = await showDialog<Map<String, int>>(
                      context: context,
                      builder: (_) => _ManualSharesDialog(plan: plan),
                    );
                    if (shares != null) {
                      await run(
                        () =>
                            controller.apply((p) => setManualShares(p, shares)),
                      );
                    }
                  case 'delete':
                    if (await confirmDestructive(
                      context,
                      title: '¿Eliminar el cálculo?',
                      message: '«${plan.title}» y sus abonos se eliminarán.',
                    )) {
                      await run(() async {
                        await (await ref.read(
                          contributionRepositoryProvider.future,
                        )).delete(plan.id);
                        ref.invalidate(contributionListProvider);
                      });
                      if (context.mounted) context.pop();
                    }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'members',
                  child: Text('Cambiar meta o integrantes'),
                ),
                PopupMenuItem(
                  value: 'manual',
                  child: Text('Ajustar cuotas manualmente'),
                ),
                PopupMenuItem(value: 'delete', child: Text('Eliminar cálculo')),
              ],
            ),
          ],
        ],
      ),
      body: switch (async) {
        AsyncData(value: DocumentLoaded(:final value)) => _PlanBody(
          plan: value,
          run: run,
          controller: controller,
        ),
        AsyncData(value: DocumentCorrupt()) => CorruptDataView(
          what: 'este cálculo',
          onReset: () async {
            await (await ref.read(contributionRepositoryProvider.future))
                .delete(planId);
            ref.invalidate(contributionListProvider);
            if (context.mounted) context.pop();
          },
        ),
        AsyncData(value: DocumentMissing()) => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'El cálculo ya no existe',
        ),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar el cálculo',
        ),
        _ => const Center(child: AppLoader()),
      },
    );
  }
}

class _PlanBody extends StatelessWidget {
  const _PlanBody({
    required this.plan,
    required this.run,
    required this.controller,
  });

  final ContributionPlan plan;
  final Future<void> Function(Future<void> Function()) run;
  final ContributionController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        LayoutBuilder(
          builder: (context, c) {
            final w = c.maxWidth >= 480
                ? (c.maxWidth - 24) / 4
                : (c.maxWidth - 8) / 2;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                SizedBox(
                  width: w,
                  child: StatTile(
                    label: 'Meta',
                    value: formatCents(plan.targetCents),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: StatTile(
                    label: 'Recibido',
                    value: formatCents(plan.receivedCents),
                  ),
                ),
                SizedBox(
                  width: w,
                  child: StatTile(
                    label: 'Pendiente',
                    value: formatCents(plan.pendingCents),
                    emphasized: true,
                  ),
                ),
                SizedBox(
                  width: w,
                  child: StatTile(
                    label: 'Excedente',
                    value: formatCents(plan.surplusCents),
                  ),
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 8),
        LinearProgressIndicator(
          value: plan.targetCents == 0
              ? 0
              : ((plan.targetCents - plan.pendingCents) / plan.targetCents)
                    .clamp(0, 1),
          minHeight: 8,
          borderRadius: BorderRadius.circular(4),
          semanticsLabel: 'Avance de la meta',
        ),
        SectionHeader('Participantes (${plan.shares.length})'),
        for (final s in plan.shares)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: ExpansionTile(
              shape: const Border(),
              title: Text(s.name, style: theme.textTheme.titleMedium),
              subtitle: Text(
                'Cuota ${formatCents(s.assignedCents)} · '
                'Pagado ${formatCents(s.paidCents)}\n'
                '${s.pendingCents == 0 ? 'Al día' : 'Pendiente ${formatCents(s.pendingCents)}'}'
                '${s.surplusCents > 0 ? ' · A favor ${formatCents(s.surplusCents)}' : ''}',
              ),
              trailing: s.pendingCents == 0
                  ? const Icon(
                      Icons.check_circle_outline_rounded,
                      semanticLabel: 'Al día',
                    )
                  : null,
              children: [
                for (final p in s.payments)
                  ListTile(
                    dense: true,
                    title: Text(formatCents(p.amountCents)),
                    subtitle: Text(
                      '${formatDate(p.date)}${p.note == null ? '' : ' · ${p.note}'}',
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          tooltip: 'Corregir abono',
                          icon: const Icon(Icons.edit_outlined),
                          onPressed: () => _payment(context, s, existing: p),
                        ),
                        IconButton(
                          tooltip: 'Eliminar abono',
                          icon: const Icon(Icons.delete_outline_rounded),
                          onPressed: () async {
                            if (await confirmDestructive(
                              context,
                              title: '¿Eliminar abono?',
                              message:
                                  '${formatCents(p.amountCents)} de ${s.name}',
                            )) {
                              await run(
                                () => controller.apply(
                                  (pl) =>
                                      deletePayment(pl, s.participantId, p.id),
                                ),
                              );
                            }
                          },
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: FilledButton.icon(
                      onPressed: () => _payment(context, s),
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Registrar abono'),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Future<void> _payment(
    BuildContext context,
    Share share, {
    Payment? existing,
  }) async {
    final result = await showDialog<(int, DateTime, String?)>(
      context: context,
      builder: (_) => _PaymentDialog(share: share, existing: existing),
    );
    if (result == null || !context.mounted) return;
    final (amount, date, note) = result;
    if (paymentExceedsPending(share, amount, replacingId: existing?.id)) {
      final ok = await confirmDestructive(
        context,
        title: 'El abono supera la cuota',
        message:
            '${share.name} quedará con saldo a favor. Se mostrará aparte del '
            'pendiente. ¿Registrar de todos modos?',
        confirmLabel: 'Registrar',
      );
      if (!ok) return;
    }
    await run(
      () => controller.apply(
        (p) => existing == null
            ? addPayment(
                p,
                share.participantId,
                amountCents: amount,
                date: date,
                note: note,
              )
            : editPayment(
                p,
                share.participantId,
                Payment(
                  id: existing.id,
                  amountCents: amount,
                  date: date,
                  note: note,
                ),
              ),
      ),
    );
  }
}

class _PaymentDialog extends StatefulWidget {
  const _PaymentDialog({required this.share, this.existing});
  final Share share;
  final Payment? existing;

  @override
  State<_PaymentDialog> createState() => _PaymentDialogState();
}

class _PaymentDialogState extends State<_PaymentDialog> {
  late final _amount = TextEditingController(
    text: widget.existing == null
        ? ''
        : formatCentsPlain(widget.existing!.amountCents),
  );
  late final _note = TextEditingController(text: widget.existing?.note ?? '');
  late DateTime _date = widget.existing?.date ?? DateTime.now();
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(
        widget.existing == null
            ? 'Abono de ${widget.share.name}'
            : 'Corregir abono',
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Pendiente: ${formatCents(widget.share.pendingCents)}'),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Monto (S/)',
                errorText: _error,
              ),
            ),
            const SizedBox(height: 12),
            DatePickerField(
              label: 'Fecha',
              value: _date,
              onChanged: (d) => setState(() => _date = d),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _note,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(labelText: 'Nota (opcional)'),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: () {
            final c = parseMoneyToCents(_amount.text);
            if (c == null || c <= 0) {
              setState(
                () => _error = 'Ingresa un monto positivo (máx. 2 decimales)',
              );
              return;
            }
            Navigator.pop(context, (c, _date, _note.text));
          },
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

class _ManualSharesDialog extends StatefulWidget {
  const _ManualSharesDialog({required this.plan});
  final ContributionPlan plan;

  @override
  State<_ManualSharesDialog> createState() => _ManualSharesDialogState();
}

class _ManualSharesDialogState extends State<_ManualSharesDialog> {
  late final _controllers = {
    for (final s in widget.plan.shares)
      s.participantId: TextEditingController(
        text: formatCentsPlain(s.assignedCents),
      ),
  };

  @override
  void dispose() {
    for (final c in _controllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Map<String, int?> get _values => {
    for (final e in _controllers.entries)
      e.key: parseMoneyToCents(e.value.text),
  };

  @override
  Widget build(BuildContext context) {
    final values = _values;
    final valid = values.values.every((v) => v != null);
    final sum = valid ? values.values.fold<int>(0, (s, v) => s + v!) : null;
    final ok = sum == widget.plan.targetCents;
    return AlertDialog(
      title: const Text('Cuotas manuales'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final s in widget.plan.shares)
              TextField(
                controller: _controllers[s.participantId],
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: InputDecoration(
                  labelText: '${s.name} (S/)',
                  errorText: values[s.participantId] == null
                      ? 'Monto inválido'
                      : null,
                ),
                onChanged: (_) => setState(() {}),
              ),
            const SizedBox(height: 12),
            Text(
              sum == null
                  ? 'Corrige los montos inválidos'
                  : 'Suma ${formatCents(sum)} de ${formatCents(widget.plan.targetCents)}'
                        '${ok ? ' ✓' : ' — debe coincidir con la meta'}',
              style: TextStyle(
                color: ok ? null : Theme.of(context).colorScheme.error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: ok
              ? () => Navigator.pop(context, {
                  for (final e in values.entries) e.key: e.value!,
                })
              : null,
          child: const Text('Guardar'),
        ),
      ],
    );
  }
}

/// Cambiar meta o integrantes con vista previa obligatoria.
class _EditPlanDialog extends StatefulWidget {
  const _EditPlanDialog({required this.plan});
  final ContributionPlan plan;

  @override
  State<_EditPlanDialog> createState() => _EditPlanDialogState();
}

class _EditPlanDialogState extends State<_EditPlanDialog> {
  late final _amount = TextEditingController(
    text: formatCentsPlain(widget.plan.targetCents),
  );
  late final List<(String?, TextEditingController)> _members = [
    for (final s in widget.plan.shares)
      (s.participantId, TextEditingController(text: s.name)),
  ];
  ChangePreview? _preview;
  String? _error;

  @override
  void dispose() {
    _amount.dispose();
    for (final m in _members) {
      m.$2.dispose();
    }
    super.dispose();
  }

  void _computePreview() {
    final cents = parseMoneyToCents(_amount.text);
    if (cents == null || cents <= 0) {
      setState(() => _error = 'Meta inválida');
      return;
    }
    try {
      final preview = previewPlanChange(
        widget.plan,
        targetCents: cents,
        members: [for (final m in _members) (m.$1, m.$2.text)],
      );
      setState(() {
        _preview = preview;
        _error = null;
      });
    } on ContributionError catch (e) {
      setState(() => _error = e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final preview = _preview;
    if (preview != null) {
      return AlertDialog(
        title: const Text('Vista previa de cambios'),
        content: SizedBox(
          width: double.maxFinite,
          child: ListView(
            shrinkWrap: true,
            children: [
              Text('Nueva meta: ${formatCents(preview.plan.targetCents)}'),
              const SizedBox(height: 8),
              if (preview.changes.isEmpty)
                const Text('Las cuotas no cambian.')
              else
                for (final c in preview.changes)
                  ListTile(
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    title: Text(c.name),
                    subtitle: Text(
                      c.newCents == null
                          ? 'Se retira (cuota ${formatCents(c.oldCents!)})'
                          : c.oldCents == null
                          ? 'Nuevo: ${formatCents(c.newCents!)}'
                          : '${formatCents(c.oldCents!)} → ${formatCents(c.newCents!)}'
                                '${c.hasPayments ? ' · tiene abonos' : ''}',
                    ),
                  ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => setState(() => _preview = null),
            child: const Text('Volver'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, preview),
            child: const Text('Confirmar cambios'),
          ),
        ],
      );
    }
    return AlertDialog(
      title: const Text('Meta e integrantes'),
      content: SizedBox(
        width: double.maxFinite,
        child: ListView(
          shrinkWrap: true,
          children: [
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(labelText: 'Meta (S/)'),
            ),
            const SizedBox(height: 8),
            for (final (i, m) in _members.indexed)
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: m.$2,
                      decoration: InputDecoration(
                        labelText: 'Participante ${i + 1}',
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quitar',
                    onPressed: _members.length <= 1
                        ? null
                        : () => setState(() => _members.removeAt(i)),
                    icon: const Icon(Icons.remove_circle_outline),
                  ),
                ],
              ),
            TextButton.icon(
              onPressed: () =>
                  setState(() => _members.add((null, TextEditingController()))),
              icon: const Icon(Icons.person_add_alt_1_outlined),
              label: const Text('Agregar participante'),
            ),
            if (_error != null)
              Text(
                _error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            const Text(
              'La nueva meta se repartirá en partes iguales. Revisa la vista '
              'previa antes de confirmar.',
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(
          onPressed: _computePreview,
          child: const Text('Vista previa'),
        ),
      ],
    );
  }
}
