import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/corrupt_data_view.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/raffle.dart';
import '../providers/raffle_controller.dart';
import '../widgets/raffle_draft_view.dart';
import 'raffle_list_screen.dart';

class RaffleScreen extends ConsumerWidget {
  const RaffleScreen({super.key, required this.raffleId});

  final String raffleId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = raffleControllerProvider(raffleId);
    final async = ref.watch(provider);
    final session = async.value?.session;
    return Scaffold(
      appBar: AppBar(
        title: Text(session?.displayTitle ?? 'Sorteo'),
        actions: [
          if (session != null) ...[
            IconButton(
              tooltip: 'Compartir por WhatsApp',
              icon: const Icon(Icons.share_rounded),
              onPressed: () => shareViaWhatsApp(
                raffleShareText(session),
                subject: session.displayTitle,
              ),
            ),
            PopupMenuButton<String>(
              onSelected: (v) => _onMenu(context, ref, v, session),
              itemBuilder: (_) => [
                const PopupMenuItem(
                  value: 'rename',
                  child: Text('Cambiar nombre'),
                ),
                const PopupMenuItem(
                  value: 'copy',
                  child: Text('Copiar resultados'),
                ),
                if (session.status != RaffleStatus.draft)
                  const PopupMenuItem(
                    value: 'reset',
                    child: Text('Reiniciar con los mismos participantes'),
                  ),
                const PopupMenuItem(
                  value: 'delete',
                  child: Text('Borrar sorteo'),
                ),
              ],
            ),
          ],
        ],
      ),
      body: switch (async) {
        AsyncData(:final value) when value.corrupt => CorruptDataView(
          what: 'este sorteo',
          onReset: () async {
            await ref.read(provider.notifier).delete();
            if (context.mounted) context.pop();
          },
        ),
        AsyncData(:final value) when value.missing => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'Este sorteo ya no existe',
        ),
        AsyncData(:final value) =>
          value.session!.status == RaffleStatus.draft
              ? RaffleDraftView(raffleId: raffleId, session: value.session!)
              : _ActiveRaffleView(raffleId: raffleId, session: value.session!),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar el sorteo',
        ),
        _ => const Center(child: AppLoader()),
      },
    );
  }

  Future<void> _onMenu(
    BuildContext context,
    WidgetRef ref,
    String value,
    RaffleSession session,
  ) async {
    final controller = ref.read(raffleControllerProvider(raffleId).notifier);
    switch (value) {
      case 'rename':
        final name = await askRaffleName(
          context,
          title: 'Cambiar nombre',
          initial: session.title,
        );
        if (name != null && context.mounted) {
          await _guard(context, () => controller.rename(name));
        }
      case 'copy':
        await copyToClipboard(context, raffleSummary(session));
      case 'reset':
        final ok = await confirmDestructive(
          context,
          title: '¿Reiniciar el sorteo?',
          message:
              'Se borrará el orden de salida y todos los participantes '
              'volverán a estar pendientes.',
          confirmLabel: 'Reiniciar',
        );
        if (ok && context.mounted) await _guard(context, controller.reset);
      case 'delete':
        final ok = await confirmDestructive(
          context,
          title: '¿Borrar el sorteo?',
          message:
              '«${session.displayTitle}» y sus resultados se eliminarán de '
              'este teléfono.',
          confirmLabel: 'Borrar',
        );
        if (ok && context.mounted) {
          await _guard(context, controller.delete);
          if (context.mounted) context.pop();
        }
    }
  }
}

Future<void> _guard(BuildContext context, Future<void> Function() op) async {
  try {
    await op();
  } catch (_) {
    if (context.mounted) {
      showMessage(context, 'No se pudo guardar. Inténtalo de nuevo.');
    }
  }
}

class _ActiveRaffleView extends ConsumerStatefulWidget {
  const _ActiveRaffleView({required this.raffleId, required this.session});
  final String raffleId;
  final RaffleSession session;

  @override
  ConsumerState<_ActiveRaffleView> createState() => _ActiveRaffleViewState();
}

class _ActiveRaffleViewState extends ConsumerState<_ActiveRaffleView> {
  bool _drawing = false;
  RaffleDraw? _revealed;

  Future<void> _draw() async {
    if (_drawing) return;
    setState(() => _drawing = true);
    final controller = ref.read(
      raffleControllerProvider(widget.raffleId).notifier,
    );
    try {
      final draw = await controller.drawNext();
      if (!mounted || draw == null) return;
      setState(() => _revealed = draw);
      final reduceMotion = MediaQuery.of(context).disableAnimations;
      if (!reduceMotion) {
        await Future<void>.delayed(const Duration(milliseconds: 650));
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: const Text(
              'No se pudo guardar la extracción. No se reveló ningún resultado.',
            ),
            action: SnackBarAction(label: 'Reintentar', onPressed: _draw),
          ),
        );
    } finally {
      if (mounted) setState(() => _drawing = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final theme = Theme.of(context);
    final completed = s.status == RaffleStatus.completed;
    final last = s.draws.isEmpty ? null : s.draws.last;
    final shown = _revealed?.participantId == last?.participantId
        ? _revealed
        : last;
    final reduceMotion = MediaQuery.of(context).disableAnimations;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(s.displayTitle, style: theme.textTheme.titleLarge),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(label: Text('Inicial: ${s.participants.length}')),
            Chip(label: Text('Pendientes: ${s.remainingIds.length}')),
            Chip(label: Text('Sorteados: ${s.draws.length}')),
          ],
        ),
        const SizedBox(height: 16),
        AnimatedSwitcher(
          duration: reduceMotion
              ? Duration.zero
              : const Duration(milliseconds: 450),
          transitionBuilder: (child, anim) => ScaleTransition(
            scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
            child: FadeTransition(opacity: anim, child: child),
          ),
          child: shown == null
              ? Card(
                  key: const ValueKey('none'),
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text(
                      'Toca «Sortear siguiente» para la primera extracción.',
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                )
              : Container(
                  key: ValueKey(shown.position),
                  padding: const EdgeInsets.all(24),
                  decoration: BoxDecoration(
                    color: theme.colorScheme.secondary.withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: theme.colorScheme.secondary),
                  ),
                  child: Semantics(
                    liveRegion: true,
                    child: Column(
                      children: [
                        Text(
                          '${shown.position}.º en salir',
                          style: theme.textTheme.titleSmall,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          s.participant(shown.participantId).name,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineMedium,
                        ),
                      ],
                    ),
                  ),
                ),
        ),
        const SizedBox(height: 16),
        if (completed)
          Card(
            child: ListTile(
              leading: const Icon(Icons.flag_rounded),
              title: const Text('Sorteo finalizado'),
              subtitle: Text('Salieron los ${s.draws.length} participantes.'),
            ),
          )
        else
          FilledButton.icon(
            onPressed: _drawing || !s.canDraw ? null : _draw,
            icon: _drawing
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.shuffle_rounded),
            label: const Text('Sortear siguiente'),
          ),
        SectionHeader('Orden de salida (${s.draws.length})'),
        if (s.draws.isEmpty)
          const Text('Aún no hay extracciones.')
        else
          for (final d in s.draws.reversed)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: CircleAvatar(child: Text('${d.position}')),
              title: Text(s.participant(d.participantId).name),
              subtitle: Text('${d.position}.º'),
            ),
        if (s.remainingIds.isNotEmpty) ...[
          SectionHeader('Pendientes (${s.remainingIds.length})'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final p in s.remaining) Chip(label: Text(p.name))],
          ),
        ],
      ],
    );
  }
}
