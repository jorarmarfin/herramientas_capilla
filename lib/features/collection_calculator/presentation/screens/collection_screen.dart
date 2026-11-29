import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../../../core/widgets/title_date_dialog.dart';
import '../../data/collection_repository.dart';
import '../../domain/collection.dart';
import '../providers/collection_providers.dart';

class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({super.key, required this.sessionId});
  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(collectionProvider(sessionId));
    final denoms =
        ref.watch(denominationsProvider).value ?? kDefaultDenominations;
    final controller = ref.read(collectionProvider(sessionId).notifier);
    final session = async.value;

    Future<void> run(Future<void> Function() op) async {
      try {
        await op();
      } catch (_) {
        if (context.mounted) showMessage(context, 'No se pudo guardar');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(session?.title ?? 'Colecta'),
        actions: [
          if (session != null) ...[
            IconButton(
              tooltip: 'Copiar resumen',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () => copyToClipboard(
                context,
                collectionSummaryText(session, session.rows(denoms)),
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'edit':
                    final r = await showTitleDateDialog(
                      context,
                      title: 'Editar colecta',
                      label: 'Nombre',
                      initialTitle: session.title,
                      initialDate: session.date,
                    );
                    if (r != null) {
                      await run(() => controller.updateInfo(r.$1, r.$2));
                    }
                  case 'denoms':
                    await _editDenominations(context, ref);
                  case 'delete':
                    if (await confirmDestructive(
                      context,
                      title: '¿Eliminar la colecta?',
                      message: '«${session.title}» se eliminará del historial.',
                    )) {
                      await run(controller.delete);
                      if (context.mounted) context.pop();
                    }
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(
                  value: 'edit',
                  child: Text('Editar nombre y fecha'),
                ),
                PopupMenuItem(
                  value: 'denoms',
                  child: Text('Denominaciones adicionales'),
                ),
                PopupMenuItem(value: 'delete', child: Text('Eliminar colecta')),
              ],
            ),
          ],
        ],
      ),
      body: switch (async) {
        AsyncData(value: null) => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'La colecta ya no existe',
        ),
        AsyncData(value: final s?) => _CollectionBody(
          session: s,
          rows: s.rows(denoms),
          run: run,
          controller: controller,
        ),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar la colecta',
        ),
        _ => const Center(child: AppLoader()),
      },
    );
  }

  Future<void> _editDenominations(BuildContext context, WidgetRef ref) async {
    final config = ref.read(denominationConfigProvider);
    final extras = [...await config.extras()];
    if (!context.mounted) return;
    final amount = TextEditingController();
    var kind = DenominationKind.coin;
    String? error;
    final result = await showDialog<List<Denomination>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Denominaciones adicionales'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (extras.isEmpty)
                  const Text('Ninguna. Ejemplo: moneda de S/ 0.05.'),
                for (final d in extras)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text(d.label),
                    subtitle: Text(
                      d.kind == DenominationKind.coin ? 'Moneda' : 'Billete',
                    ),
                    trailing: IconButton(
                      tooltip: 'Quitar ${d.label}',
                      icon: const Icon(Icons.delete_outline_rounded),
                      onPressed: () => setLocal(() => extras.remove(d)),
                    ),
                  ),
                const Divider(),
                TextField(
                  controller: amount,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: 'Valor (S/)',
                    hintText: '0.05',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 8),
                SegmentedButton<DenominationKind>(
                  segments: const [
                    ButtonSegment(
                      value: DenominationKind.coin,
                      label: Text('Moneda'),
                    ),
                    ButtonSegment(
                      value: DenominationKind.bill,
                      label: Text('Billete'),
                    ),
                  ],
                  selected: {kind},
                  onSelectionChanged: (s) => setLocal(() => kind = s.first),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () {
                    final cents = parseMoneyToCents(amount.text);
                    final d = cents == null ? null : Denomination(cents, kind);
                    if (cents == null || cents <= 0) {
                      setLocal(
                        () => error = 'Monto inválido (máx. 2 decimales)',
                      );
                    } else if (kDefaultDenominations.contains(d) ||
                        extras.contains(d)) {
                      setLocal(() => error = 'Ya existe');
                    } else {
                      setLocal(() {
                        extras.add(d!);
                        error = null;
                        amount.clear();
                      });
                    }
                  },
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Agregar'),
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
              onPressed: () => Navigator.pop(context, extras),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    await config.saveExtras(result);
    ref.invalidate(denominationsProvider);
  }
}

class _CollectionBody extends StatelessWidget {
  const _CollectionBody({
    required this.session,
    required this.rows,
    required this.run,
    required this.controller,
  });

  final CollectionSession session;
  final List<Denomination> rows;
  final Future<void> Function(Future<void> Function()) run;
  final CollectionController controller;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final editable = s.status == CollectionStatus.draft;
    final coins = rows.where((d) => d.kind == DenominationKind.coin);
    final bills = rows.where((d) => d.kind == DenominationKind.bill);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
      children: [
        Text(formatLongDate(s.date)),
        if (!editable)
          const Card(
            child: ListTile(
              leading: Icon(Icons.lock_outline_rounded),
              title: Text('Colecta finalizada'),
              subtitle: Text('Reábrela para corregir cantidades.'),
            ),
          ),
        const SectionHeader('Monedas'),
        for (final d in coins)
          _DenominationRow(
            key: ValueKey('${s.id}-${d.kind.name}-${d.cents}'),
            denomination: d,
            quantity: s.quantityOf(d),
            enabled: editable,
            onChanged: (q) => run(() => controller.setQuantity(d, q)),
          ),
        const SectionHeader('Billetes'),
        for (final d in bills)
          _DenominationRow(
            key: ValueKey('${s.id}-${d.kind.name}-${d.cents}'),
            denomination: d,
            quantity: s.quantityOf(d),
            enabled: editable,
            onChanged: (q) => run(() => controller.setQuantity(d, q)),
          ),
        const SectionHeader('Transferencias (opcional)'),
        _TransferField(
          key: ValueKey('${s.id}-transfer'),
          cents: s.transferCents,
          enabled: editable,
          onChanged: (c) => run(() => controller.setTransfer(c)),
        ),
        const SectionHeader('Totales'),
        _Totals(session: s),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: () => run(
            () => controller.setStatus(
              editable ? CollectionStatus.finished : CollectionStatus.draft,
            ),
          ),
          icon: Icon(editable ? Icons.check_rounded : Icons.edit_outlined),
          label: Text(editable ? 'Finalizar colecta' : 'Reabrir para corregir'),
        ),
      ],
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.session});
  final CollectionSession session;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final theme = Theme.of(context);
    Widget line(String label, int cents, {bool bold = false}) => Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: bold ? theme.textTheme.titleMedium : null,
            ),
          ),
          Text(
            formatCents(cents),
            style: bold
                ? theme.textTheme.titleLarge
                : theme.textTheme.titleSmall,
          ),
        ],
      ),
    );
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            line('Monedas', s.coinsCents),
            line('Billetes', s.billsCents),
            const Divider(),
            line('Total efectivo', s.cashCents, bold: true),
            if (s.transferCents > 0) ...[
              line('Transferencias', s.transferCents),
              const Divider(),
              line('Total general', s.grandTotalCents, bold: true),
            ],
          ],
        ),
      ),
    );
  }
}

class _DenominationRow extends StatefulWidget {
  const _DenominationRow({
    super.key,
    required this.denomination,
    required this.quantity,
    required this.enabled,
    required this.onChanged,
  });

  final Denomination denomination;
  final int quantity;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  State<_DenominationRow> createState() => _DenominationRowState();
}

class _DenominationRowState extends State<_DenominationRow> {
  late final _controller = TextEditingController(
    text: widget.quantity == 0 ? '' : '${widget.quantity}',
  );
  String? _error;

  @override
  void didUpdateWidget(_DenominationRow old) {
    super.didUpdateWidget(old);
    final current = parseQuantity(_controller.text);
    if (current != widget.quantity && _error == null) {
      _controller.text = widget.quantity == 0 ? '' : '${widget.quantity}';
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _set(int q) {
    _controller.text = q == 0 ? '' : '$q';
    setState(() => _error = null);
    widget.onChanged(q);
  }

  @override
  Widget build(BuildContext context) {
    final d = widget.denomination;
    final q = widget.quantity;
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        alignment: WrapAlignment.spaceBetween,
        runSpacing: 4,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 72),
            child: Text(d.label, style: theme.textTheme.titleSmall),
          ),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                tooltip: 'Restar ${d.label}',
                onPressed: widget.enabled && q > 0 ? () => _set(q - 1) : null,
                icon: const Icon(Icons.remove_circle_outline),
              ),
              SizedBox(
                width: 88,
                child: TextField(
                  controller: _controller,
                  enabled: widget.enabled,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9-]')),
                  ],
                  decoration: InputDecoration(
                    hintText: '0',
                    isDense: true,
                    errorText: _error,
                    errorMaxLines: 2,
                  ),
                  onChanged: (t) {
                    final v = parseQuantity(t);
                    if (v == null) {
                      setState(() => _error = 'Entero ≥ 0');
                    } else {
                      setState(() => _error = null);
                      widget.onChanged(v);
                    }
                  },
                ),
              ),
              IconButton(
                tooltip: 'Sumar ${d.label}',
                onPressed: widget.enabled && q < kMaxQuantity
                    ? () => _set(q + 1)
                    : null,
                icon: const Icon(Icons.add_circle_outline),
              ),
            ],
          ),
          ConstrainedBox(
            constraints: const BoxConstraints(minWidth: 96),
            child: Text(
              '= ${formatCents(d.cents * q)}',
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyLarge,
            ),
          ),
        ],
      ),
    );
  }
}

class _TransferField extends StatefulWidget {
  const _TransferField({
    super.key,
    required this.cents,
    required this.enabled,
    required this.onChanged,
  });

  final int cents;
  final bool enabled;
  final ValueChanged<int> onChanged;

  @override
  State<_TransferField> createState() => _TransferFieldState();
}

class _TransferFieldState extends State<_TransferField> {
  late final _controller = TextEditingController(
    text: widget.cents == 0 ? '' : formatCentsPlain(widget.cents),
  );
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _controller,
      enabled: widget.enabled,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        labelText: 'Monto de transferencias (S/)',
        helperText: 'Registro manual. No se conecta con bancos ni Yape.',
        errorText: _error,
      ),
      onChanged: (t) {
        final c = t.trim().isEmpty ? 0 : parseMoneyToCents(t);
        if (c == null) {
          setState(
            () => _error =
                'Monto inválido (máx. 2 decimales, sin separador de miles)',
          );
        } else {
          setState(() => _error = null);
          widget.onChanged(c);
        }
      },
    );
  }
}
