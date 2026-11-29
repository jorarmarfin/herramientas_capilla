import 'dart:async';

import 'package:animate_do/animate_do.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/share.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/corrupt_data_view.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/raffle.dart';
import '../providers/raffle_controller.dart';
import '../widgets/confetti_burst.dart';
import '../widgets/raffle_draft_view.dart';
import '../widgets/raffle_wheel.dart';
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
  final _wheelKey = GlobalKey<RaffleWheelState>();
  bool _drawing = false;

  /// Porciones que muestra la ruleta: se congelan durante el giro (el
  /// resultado ya está guardado) y tras él, para resaltar al ganador.
  List<Participant>? _wheelPool;

  /// Cantidad de extracciones cuando se congeló [_wheelPool].
  int _poolDraws = -1;

  /// Extracción guardada que la ruleta aún no reveló.
  RaffleDraw? _pending;

  /// Ganador resaltado en la ruleta.
  String? _winnerId;

  Future<void> _draw() async {
    if (_drawing || !widget.session.canDraw) return;
    final pool = widget.session.remaining;
    setState(() {
      _drawing = true;
      _wheelPool = pool;
      _poolDraws = widget.session.draws.length;
      _winnerId = null;
    });
    final controller = ref.read(
      raffleControllerProvider(widget.raffleId).notifier,
    );
    try {
      // Primero se guarda; la ruleta solo escenifica el resultado.
      final draw = await controller.drawNext();
      if (!mounted || draw == null) return;
      setState(() => _pending = draw);
      // Con un solo pendiente no hay nada que sortear: se acepta sin girar.
      if (pool.length > 1) {
        final index = pool.indexWhere((p) => p.id == draw.participantId);
        await _wheelKey.currentState?.spinTo(
          index,
          animate: !MediaQuery.disableAnimationsOf(context),
        );
      }
      if (!mounted) return;
      unawaited(HapticFeedback.heavyImpact());
      // Si quedaba uno solo tras el giro, ya se guardó como último: la
      // ruleta se conserva con el ganador del giro resaltado.
      final saved = ref
          .read(raffleControllerProvider(widget.raffleId))
          .value
          ?.session;
      setState(() {
        _pending = null;
        _winnerId = draw.participantId;
        _poolDraws = saved?.draws.length ?? draw.position;
      });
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
      if (mounted) {
        setState(() {
          _drawing = false;
          _pending = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.session;
    final theme = Theme.of(context);
    final pending = _pending;

    // Mientras gira, el resultado ya guardado no se muestra en ninguna parte.
    final draws = pending == null
        ? s.draws
        : s.draws.where((d) => d.position < pending.position).toList();
    final remaining = pending == null ? s.remaining : _wheelPool!;
    final completed = s.status == RaffleStatus.completed && pending == null;
    // La tarjeta muestra al que salió en la ruleta (no al último aceptado
    // automáticamente, que se anuncia aparte).
    final shown = draws.isEmpty
        ? null
        : draws.firstWhere(
            (d) => d.participantId == _winnerId,
            orElse: () => draws.last,
          );
    final autoLast = completed && s.draws.length > 1 ? s.draws.last : null;
    final onlyOne = s.remainingIds.length == 1 ? s.remaining.single : null;

    // La ruleta conserva el último giro (con el ganador resaltado) hasta el
    // siguiente; si el sorteo cambió por fuera (p. ej. reiniciar), se usa
    // la lista actual.
    final pool = _wheelPool != null && _poolDraws == s.draws.length
        ? _wheelPool!
        : (pending != null ? _wheelPool! : s.remaining);
    final winner = pending == null && _winnerId != null
        ? pool.indexWhere((p) => p.id == _winnerId)
        : -1;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Entrance(
          kind: EntranceKind.fadeDown,
          child: Text(s.displayTitle, style: theme.textTheme.titleLarge),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            Chip(label: Text('Inicial: ${s.participants.length}')),
            Chip(label: Text('Pendientes: ${remaining.length}')),
            Chip(label: Text('Sorteados: ${draws.length}')),
          ],
        ),
        const SizedBox(height: 20),
        if (pool.isNotEmpty)
          Entrance(
            kind: EntranceKind.zoom,
            child: RaffleWheel(
              key: _wheelKey,
              names: [for (final p in pool) p.name],
              highlightIndex: winner < 0 ? null : winner,
              onTap: _drawing || !s.canDraw ? null : _draw,
            ),
          ),
        const SizedBox(height: 16),
        _ResultCard(session: s, shown: shown, spinning: pending != null),
        const SizedBox(height: 16),
        if (completed)
          Entrance(
            kind: EntranceKind.bounce,
            child: Card(
              child: ListTile(
                leading: const Icon(Icons.flag_rounded),
                title: const Text('Sorteo finalizado'),
                subtitle: Text(
                  autoLast == null
                      ? 'Salieron los ${s.draws.length} participantes.'
                      : 'Salieron los ${s.draws.length} participantes. '
                            '${s.participant(autoLast.participantId).name} '
                            'quedó último (${autoLast.position}.º) sin '
                            'necesidad de sortear.',
                ),
              ),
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
                : Icon(
                    onlyOne == null
                        ? Icons.casino_outlined
                        : Icons.check_circle_outline_rounded,
                  ),
            label: Text(
              onlyOne == null
                  ? 'Sortear siguiente'
                  : 'Aceptar a ${onlyOne.name} (único pendiente)',
            ),
          ),
        SectionHeader('Orden de salida (${draws.length})'),
        if (draws.isEmpty)
          const Text('Aún no hay extracciones.')
        else
          for (final d in draws.reversed)
            Entrance(
              key: ValueKey('draw-${d.position}'),
              kind: EntranceKind.slideLeft,
              child: ListTile(
                contentPadding: EdgeInsets.zero,
                leading: CircleAvatar(child: Text('${d.position}')),
                title: Text(s.participant(d.participantId).name),
                subtitle: Text('${d.position}.º'),
              ),
            ),
        if (remaining.isNotEmpty) ...[
          SectionHeader('Pendientes (${remaining.length})'),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [for (final p in remaining) Chip(label: Text(p.name))],
          ),
        ],
      ],
    );
  }
}

/// Tarjeta del último en salir, con entrada elástica y confeti.
class _ResultCard extends StatelessWidget {
  const _ResultCard({
    required this.session,
    required this.shown,
    required this.spinning,
  });

  final RaffleSession session;
  final RaffleDraw? shown;
  final bool spinning;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final d = shown;
    if (spinning) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Girando… ¿quién saldrá?',
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium,
          ),
        ),
      );
    }
    if (d == null) {
      return Card(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Toca «Sortear siguiente» o la ruleta para la primera extracción.',
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyLarge,
          ),
        ),
      );
    }
    final reduceMotion = MediaQuery.disableAnimationsOf(context);
    final card = Container(
      padding: const EdgeInsets.all(24),
      width: double.infinity,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            theme.colorScheme.secondary.withValues(alpha: 0.28),
            theme.colorScheme.secondary.withValues(alpha: 0.1),
          ],
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: theme.colorScheme.secondary, width: 1.5),
      ),
      child: Semantics(
        liveRegion: true,
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(
                  Icons.emoji_events_rounded,
                  color: theme.colorScheme.secondary,
                ),
                const SizedBox(width: 6),
                Text(
                  '${d.position}.º en salir',
                  style: theme.textTheme.titleSmall,
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              session.participant(d.participantId).name,
              textAlign: TextAlign.center,
              style: theme.textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
    if (reduceMotion) return card;
    return Stack(
      key: ValueKey('result-${d.position}'),
      clipBehavior: Clip.none,
      children: [
        ElasticIn(duration: const Duration(milliseconds: 900), child: card),
        Positioned(
          left: 0,
          right: 0,
          top: -140,
          bottom: -40,
          child: ConfettiBurst(seed: d.position),
        ),
      ],
    );
  }
}
