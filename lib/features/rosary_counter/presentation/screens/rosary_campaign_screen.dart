import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/date_picker_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/rosary.dart';
import '../providers/rosary_providers.dart';
import 'rosary_list_screen.dart';

class RosaryCampaignScreen extends ConsumerWidget {
  const RosaryCampaignScreen({super.key, required this.campaignId});
  final String campaignId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(rosaryCampaignProvider(campaignId));
    final controller = ref.read(rosaryCampaignProvider(campaignId).notifier);
    final c = async.value;

    Future<void> run(Future<void> Function() op) async {
      try {
        await op();
      } catch (_) {
        if (context.mounted) showMessage(context, 'No se pudo guardar');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(c?.title ?? 'Rosarios'),
        actions: [
          if (c != null) ...[
            IconButton(
              tooltip: 'Copiar resumen',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () => copyToClipboard(context, campaignSummaryText(c)),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'edit':
                    final d = await showCampaignDialog(context, initial: c);
                    if (d != null) {
                      await run(
                        () => controller.run(
                          (r) => r.update(
                            c.id,
                            title: d.title,
                            intention: () => d.intention,
                            target: () => d.target,
                            startDate: d.startDate,
                          ),
                        ),
                      );
                    }
                  case 'status':
                    await run(
                      () => controller.run(
                        (r) => r.update(
                          c.id,
                          status: c.status == CampaignStatus.active
                              ? CampaignStatus.finished
                              : CampaignStatus.active,
                        ),
                      ),
                    );
                  case 'delete':
                    if (await confirmDestructive(
                      context,
                      title: '¿Eliminar la campaña?',
                      message:
                          '«${c.title}» y todos sus registros se eliminarán.',
                    )) {
                      await run(controller.delete);
                      if (context.mounted) context.pop();
                    }
                }
              },
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Text('Editar campaña'),
                ),
                PopupMenuItem(
                  value: 'status',
                  child: Text(
                    c.status == CampaignStatus.active
                        ? 'Finalizar campaña'
                        : 'Reabrir campaña',
                  ),
                ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Eliminar campaña'),
                ),
              ],
            ),
          ],
        ],
      ),
      body: switch (async) {
        AsyncData(value: null) => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'La campaña ya no existe',
        ),
        AsyncData(value: final campaign?) => _Body(
          campaign: campaign,
          run: run,
          controller: controller,
        ),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar la campaña',
        ),
        _ => const Center(child: AppLoader()),
      },
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.campaign,
    required this.run,
    required this.controller,
  });

  final RosaryCampaign campaign;
  final Future<void> Function(Future<void> Function()) run;
  final RosaryCampaignController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final c = campaign;
    final p = c.progress;
    final active = c.status == CampaignStatus.active;
    final groups = c.totalsByGroup;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (c.intention != null)
          Text('Intención: ${c.intention}', style: theme.textTheme.bodyLarge),
        Text('Desde ${formatLongDate(c.startDate)}'),
        if (!active)
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: Text(
              'Campaña finalizada',
              style: TextStyle(fontStyle: FontStyle.italic),
            ),
          ),
        const SizedBox(height: 16),
        Center(
          child: Semantics(
            label: c.target == null
                ? '${c.total} rosarios rezados'
                : '${c.total} de ${c.target} rosarios',
            excludeSemantics: true,
            child: Column(
              children: [
                Text(
                  p.toString(),
                  style: theme.textTheme.displayMedium?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                Text('rosarios completos', style: theme.textTheme.titleSmall),
              ],
            ),
          ),
        ),
        if (p.fraction != null) ...[
          const SizedBox(height: 12),
          LinearProgressIndicator(
            value: p.fraction,
            minHeight: 10,
            borderRadius: BorderRadius.circular(5),
          ),
          const SizedBox(height: 6),
          Text(
            p.reached
                ? 'Meta alcanzada · 0 restantes'
                : '${p.remaining} restantes para la meta',
            textAlign: TextAlign.center,
          ),
        ],
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            FilledButton.icon(
              onPressed: active ? () => run(() => controller.add(1)) : null,
              icon: const Icon(Icons.add_rounded),
              label: const Text('+1 rosario'),
            ),
            OutlinedButton.icon(
              onPressed: active ? () => _entryDialog(context) : null,
              icon: const Icon(Icons.edit_note_rounded),
              label: const Text('Registrar varios'),
            ),
          ],
        ),
        if (groups.length > 1 ||
            (groups.isNotEmpty && !groups.containsKey('Sin grupo'))) ...[
          const SectionHeader('Por grupo'),
          for (final g in groups.entries)
            ListTile(
              dense: true,
              contentPadding: EdgeInsets.zero,
              title: Text(g.key),
              trailing: Text('${g.value}', style: theme.textTheme.titleMedium),
            ),
        ],
        SectionHeader('Registros (${c.entries.length})'),
        if (c.entries.isEmpty)
          const Text('Aún no hay rosarios registrados.')
        else
          for (final (day, entries) in c.entriesByDay) ...[
            Padding(
              padding: const EdgeInsets.only(top: 8, bottom: 4),
              child: Text(
                '${formatLongDate(day)} · ${entries.fold(0, (s, e) => s + e.quantity)}',
                style: theme.textTheme.labelLarge,
              ),
            ),
            for (final e in entries)
              Card(
                margin: const EdgeInsets.only(bottom: 6),
                child: ListTile(
                  title: Text(
                    '${e.quantity} ${e.quantity == 1 ? 'rosario' : 'rosarios'}',
                  ),
                  subtitle: e.groupName == null ? null : Text(e.groupName!),
                  onTap: () => _entryDialog(context, existing: e),
                  trailing: IconButton(
                    tooltip: 'Eliminar registro',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () async {
                      if (await confirmDestructive(
                        context,
                        title: '¿Eliminar registro?',
                        message:
                            '${e.quantity} rosario(s) del ${formatDate(e.date)}',
                      )) {
                        await run(
                          () =>
                              controller.run((r) => r.deleteEntry(c.id, e.id)),
                        );
                      }
                    },
                  ),
                ),
              ),
          ],
        const SizedBox(height: 16),
        Text(
          'Registro comunitario de rosarios completos. No es una medida de '
          'mérito personal.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }

  Future<void> _entryDialog(
    BuildContext context, {
    RosaryEntry? existing,
  }) async {
    final qty = TextEditingController(
      text: existing?.quantity.toString() ?? '',
    );
    final group = TextEditingController(text: existing?.groupName ?? '');
    var date = existing?.date ?? DateTime.now();
    String? error;
    final result = await showDialog<(int, DateTime, String)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: Text(
            existing == null ? 'Registrar rosarios' : 'Corregir registro',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: qty,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'Cantidad de rosarios completos',
                    errorText: error,
                  ),
                ),
                const SizedBox(height: 12),
                DatePickerField(
                  label: 'Fecha',
                  value: date,
                  onChanged: (d) => setLocal(() => date = d),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: group,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Grupo (opcional)',
                    hintText: 'Ej. Legión de María',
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
              onPressed: () {
                final q = parsePositiveInt(qty.text);
                if (q == null) {
                  setLocal(() => error = 'Ingresa un entero positivo');
                  return;
                }
                Navigator.pop(context, (q, date, group.text));
              },
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    final (q, d, g) = result;
    if (existing == null) {
      await run(() => controller.add(q, date: d, group: g));
    } else {
      await run(
        () => controller.run(
          (r) => r.updateEntry(
            RosaryEntry(
              id: existing.id,
              campaignId: existing.campaignId,
              date: d,
              groupName: g,
              quantity: q,
            ),
          ),
        ),
      );
    }
  }
}
