import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/money.dart';
import '../../../../core/utils/text_utils.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../chapel_groups/presentation/widgets/group_picker.dart';
import '../../data/contribution_repository.dart';
import '../../domain/contributions.dart';
import '../providers/contribution_providers.dart';

const kContributionsRoute = '/herramientas/aportes';

class ContributionListScreen extends ConsumerWidget {
  const ContributionListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(contributionListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Aportes')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          final plan = await showDialog<ContributionPlan>(
            context: context,
            builder: (_) => const _NewPlanDialog(),
          );
          if (plan == null) return;
          await (await ref.read(contributionRepositoryProvider.future))
              .save(plan);
          ref.invalidate(contributionListProvider);
          if (context.mounted) context.push('$kContributionsRoute/${plan.id}');
        },
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo cálculo'),
      ),
      body: list.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar los cálculos',
        ),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.calculate_outlined,
                title: 'Sin cálculos de aportes',
                message:
                    'Reparte un gasto o una meta entre grupos o personas y '
                    'controla cuánto falta recaudar.',
              )
            : ContributionPlanList(items: items),
      ),
    );
  }
}

class ContributionPlanList extends ConsumerWidget {
  const ContributionPlanList({
    super.key,
    required this.items,
    this.shrinkWrap = false,
  });

  final List<DocumentLoad<ContributionPlan>> items;
  final bool shrinkWrap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      shrinkWrap: shrinkWrap,
      physics: shrinkWrap ? const NeverScrollableScrollPhysics() : null,
      padding: shrinkWrap
          ? EdgeInsets.zero
          : const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        for (final item in items)
          switch (item) {
            DocumentLoaded(:final value) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(value.title),
                subtitle: Text(
                  'Meta ${formatCents(value.targetCents)} · '
                  'Recibido ${formatCents(value.receivedCents)}\n'
                  'Pendiente ${formatCents(value.pendingCents)}',
                ),
                isThreeLine: true,
                onTap: () => context.push('$kContributionsRoute/${value.id}'),
              ),
            ),
            DocumentCorrupt(:final id) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                leading: const Icon(Icons.report_problem_outlined),
                title: const Text('Cálculo dañado'),
                subtitle: const Text('No se puede leer. Puedes eliminarlo.'),
                trailing: IconButton(
                  tooltip: 'Eliminar cálculo dañado',
                  icon: const Icon(Icons.delete_outline_rounded),
                  onPressed: () async {
                    if (await confirmDestructive(
                      context,
                      title: '¿Eliminar cálculo dañado?',
                      message: 'Sus datos no se pueden recuperar.',
                    )) {
                      await (await ref.read(
                        contributionRepositoryProvider.future,
                      )).delete(id);
                      ref.invalidate(contributionListProvider);
                    }
                  },
                ),
              ),
            ),
            DocumentMissing() => const SizedBox.shrink(),
          },
      ],
    );
  }
}

class _NewPlanDialog extends StatefulWidget {
  const _NewPlanDialog();

  @override
  State<_NewPlanDialog> createState() => _NewPlanDialogState();
}

class _NewPlanDialogState extends State<_NewPlanDialog> {
  final _title = TextEditingController();
  final _amount = TextEditingController();
  final _names = TextEditingController();
  String? _titleError;
  String? _amountError;
  String? _namesError;

  @override
  void dispose() {
    _title.dispose();
    _amount.dispose();
    _names.dispose();
    super.dispose();
  }

  void _submit() {
    final cents = parseMoneyToCents(_amount.text);
    final names = parseNameLines(_names.text);
    setState(() {
      _titleError = _title.text.trim().isEmpty ? 'Escribe el concepto' : null;
      _amountError = cents == null || cents <= 0
          ? 'Monto inválido (máx. 2 decimales)'
          : null;
      _namesError = validateParticipantNames(names);
    });
    if (_titleError != null || _amountError != null || _namesError != null) {
      return;
    }
    Navigator.pop(
      context,
      createContributionPlan(
        title: _title.text,
        targetCents: cents!,
        names: names,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final cents = parseMoneyToCents(_amount.text);
    final names = parseNameLines(_names.text);
    final preview = cents != null && cents > 0 && names.isNotEmpty
        ? splitCentsEvenly(cents, names.length)
        : null;
    return AlertDialog(
      title: const Text('Nuevo cálculo'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: _title,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Concepto',
                hintText: 'Ej. Flores para la fiesta patronal',
                errorText: _titleError,
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _amount,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Monto total (S/)',
                errorText: _amountError,
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _names,
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(
                labelText: 'Participantes (uno por línea)',
                errorText: _namesError,
                errorMaxLines: 2,
              ),
              onChanged: (_) => setState(() {}),
            ),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () async {
                  final groups = await pickChapelGroups(
                    context,
                    title: 'Repartir entre mis grupos',
                    alreadyUsed: parseNameLines(_names.text),
                  );
                  if (groups == null || groups.isEmpty) return;
                  final all = [
                    ...parseNameLines(_names.text),
                    ...groups.map((g) => g.name),
                  ];
                  setState(() => _names.text = all.join('\n'));
                },
                icon: const Icon(Icons.diversity_3_outlined),
                label: const Text('Usar mis grupos'),
              ),
            ),
            if (preview != null) ...[
              const SizedBox(height: 8),
              Text(
                'Reparto igualitario: '
                '${[for (final c in preview.toSet()) formatCents(c)].join(' / ')}',
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancelar'),
        ),
        FilledButton(onPressed: _submit, child: const Text('Crear')),
      ],
    );
  }
}
