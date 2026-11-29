import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/storage/json_document_store.dart';
import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../chapel_groups/presentation/widgets/group_picker.dart';
import '../../data/raffle_repository.dart';
import '../../domain/raffle.dart';
import '../providers/raffle_controller.dart';

const kRaffleRoute = '/herramientas/sorteo';

/// Página de sorteos guardados: crear, abrir, compartir y borrar.
class RaffleListScreen extends ConsumerWidget {
  const RaffleListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final list = ref.watch(raffleListProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Sorteos')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => newRaffle(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nuevo sorteo'),
      ),
      body: list.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudieron cargar los sorteos',
        ),
        data: (items) => items.isEmpty
            ? const EmptyState(
                icon: Icons.shuffle_rounded,
                title: 'Aún no tienes sorteos',
                message:
                    'Crea un sorteo con nombre (ej. «Responsables de la '
                    'colecta»). Quedará guardado en este teléfono para '
                    'consultarlo o compartirlo cuando quieras.',
              )
            : RaffleList(items: items),
      ),
    );
  }
}

/// Pide nombre y tipo; si es de grupos, elige los grupos. Crea y abre.
Future<void> newRaffle(BuildContext context, WidgetRef ref) async {
  final result = await showDialog<(String, RaffleKind)>(
    context: context,
    builder: (_) => const _RaffleNameDialog(
      title: 'Nuevo sorteo',
      initial: '',
      askKind: true,
    ),
  );
  if (result == null || !context.mounted) return;
  final (title, kind) = result;
  var names = const <String>[];
  if (kind == RaffleKind.groups) {
    final groups = await pickChapelGroups(
      context,
      title: '¿Qué grupos participan?',
    );
    if (groups == null || !context.mounted) return;
    names = groups.map((g) => g.name).toList();
  }
  try {
    final id = await ref.read(createRaffleProvider)(
      title,
      kind: kind,
      participants: names,
    );
    if (context.mounted) context.push('$kRaffleRoute/$id');
  } catch (_) {
    if (context.mounted) showMessage(context, 'No se pudo crear el sorteo');
  }
}

/// Diálogo de nombre del sorteo (obligatorio).
Future<String?> askRaffleName(
  BuildContext context, {
  required String title,
  String initial = '',
}) async {
  final r = await showDialog<(String, RaffleKind)>(
    context: context,
    builder: (_) => _RaffleNameDialog(title: title, initial: initial),
  );
  return r?.$1;
}

class _RaffleNameDialog extends StatefulWidget {
  const _RaffleNameDialog({
    required this.title,
    required this.initial,
    this.askKind = false,
  });
  final String title;
  final String initial;

  /// Mostrar el selector Libre / De mis grupos (solo al crear).
  final bool askKind;

  @override
  State<_RaffleNameDialog> createState() => _RaffleNameDialogState();
}

class _RaffleNameDialogState extends State<_RaffleNameDialog> {
  late final _controller = TextEditingController(text: widget.initial);
  RaffleKind _kind = RaffleKind.free;
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit() {
    final error = validateRaffleTitle(_controller.text);
    if (error != null) {
      setState(() => _error = error);
      return;
    }
    Navigator.pop(context, (_controller.text.trim(), _kind));
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _controller,
              autofocus: true,
              maxLength: kMaxRaffleTitleLength,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Nombre del sorteo',
                hintText: 'Ej. Responsables de la colecta',
                errorText: _error,
              ),
              onSubmitted: (_) => _submit(),
            ),
            if (widget.askKind) ...[
              const SizedBox(height: 8),
              Text(
                'Tipo de sorteo',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 4),
              RadioGroup<RaffleKind>(
                groupValue: _kind,
                onChanged: (k) => setState(() => _kind = k ?? _kind),
                child: Column(
                  children: [
                    for (final k in RaffleKind.values)
                      RadioListTile<RaffleKind>(
                        value: k,
                        contentPadding: EdgeInsets.zero,
                        title: Text(k.label),
                        subtitle: Text(k.hint),
                        secondary: Icon(
                          k == RaffleKind.free
                              ? Icons.edit_note_rounded
                              : Icons.diversity_3_outlined,
                        ),
                      ),
                  ],
                ),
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
        FilledButton(
          onPressed: _submit,
          child: Text(
            widget.askKind && _kind == RaffleKind.groups
                ? 'Elegir grupos'
                : 'Guardar',
          ),
        ),
      ],
    );
  }
}

class RaffleList extends ConsumerWidget {
  const RaffleList({super.key, required this.items});
  final List<DocumentLoad<RaffleSession>> items;

  Future<void> _delete(
    BuildContext context,
    WidgetRef ref,
    String id,
    String name,
  ) async {
    final ok = await confirmDestructive(
      context,
      title: '¿Borrar el sorteo?',
      message: '«$name» y sus resultados se eliminarán de este teléfono.',
      confirmLabel: 'Borrar',
    );
    if (!ok) return;
    await (await ref.read(raffleRepositoryProvider.future)).delete(id);
    ref.invalidate(raffleListProvider);
    if (context.mounted) showMessage(context, 'Sorteo borrado');
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        for (final (i, item) in items.indexed)
          Entrance(
            index: i,
            child: switch (item) {
              DocumentLoaded(value: final s) => _RaffleTile(
                session: s,
                onDelete: () => _delete(context, ref, s.id, s.displayTitle),
              ),
              DocumentCorrupt(:final id) => Card(
                margin: const EdgeInsets.only(bottom: 8),
                child: ListTile(
                  leading: const Icon(Icons.report_problem_outlined),
                  title: const Text('Sorteo dañado'),
                  subtitle: const Text('No se puede leer. Puedes borrarlo.'),
                  trailing: IconButton(
                    tooltip: 'Borrar sorteo dañado',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: () => _delete(context, ref, id, 'Sorteo dañado'),
                  ),
                ),
              ),
              DocumentMissing() => const SizedBox.shrink(),
            },
          ),
      ],
    );
  }
}

class _RaffleTile extends StatelessWidget {
  const _RaffleTile({required this.session, required this.onDelete});
  final RaffleSession session;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final s = session;
    final theme = Theme.of(context);
    final icon = s.kind == RaffleKind.groups && s.status == RaffleStatus.draft
        ? Icons.diversity_3_outlined
        : switch (s.status) {
            RaffleStatus.draft => Icons.edit_note_rounded,
            RaffleStatus.active => Icons.play_circle_outline_rounded,
            RaffleStatus.completed => Icons.emoji_events_outlined,
          };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () => context.push('$kRaffleRoute/${s.id}'),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 4, 8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(icon, color: theme.colorScheme.secondary),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          s.displayTitle,
                          style: theme.textTheme.titleMedium,
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${raffleStatusLabel(s.status)} · '
                          '${s.kind == RaffleKind.groups ? '${s.participants.length} grupos' : '${s.participants.length} participantes'} · '
                          '${s.draws.length} sorteados',
                          style: theme.textTheme.bodySmall,
                        ),
                        Text(
                          formatDateTime(s.updatedAt),
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton.icon(
                    onPressed: () => shareViaWhatsApp(
                      raffleShareText(s),
                      subject: s.displayTitle,
                    ),
                    icon: const Icon(Icons.share_rounded, size: 20),
                    label: const Text('WhatsApp'),
                  ),
                  IconButton(
                    tooltip: 'Borrar ${s.displayTitle}',
                    icon: const Icon(Icons.delete_outline_rounded),
                    onPressed: onDelete,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
