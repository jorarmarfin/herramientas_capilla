import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/corrupt_data_view.dart';
import '../../../../core/widgets/section_header.dart';
import '../../domain/timer_engine.dart';
import '../providers/timer_controller.dart';

class StopwatchScreen extends ConsumerWidget {
  const StopwatchScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.listen(timerControllerProvider, (prev, next) {
      final p = prev?.value;
      final n = next.value;
      if (p != null && n != null && n.alertSeq > p.alertSeq && n.alertEnabled) {
        // Aviso sujeto a la configuración del dispositivo; sin permisos.
        SystemSound.play(SystemSoundType.alert);
        HapticFeedback.heavyImpact();
      }
    });
    final async = ref.watch(timerControllerProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cronómetro'),
        actions: [
          if (async.value case final v? when !v.corrupt)
            IconButton(
              tooltip: v.alertEnabled
                  ? 'Desactivar sonido y vibración'
                  : 'Activar sonido y vibración',
              icon: Icon(
                v.alertEnabled
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
              ),
              onPressed: () => ref
                  .read(timerControllerProvider.notifier)
                  .setAlertEnabled(!v.alertEnabled),
            ),
        ],
      ),
      body: switch (async) {
        AsyncData(:final value) when value.corrupt => CorruptDataView(
          what: 'el cronómetro guardado',
          onReset: () =>
              ref.read(timerControllerProvider.notifier).discardCorrupt(),
        ),
        AsyncData(:final value) => _TimerBody(state: value),
        AsyncError() => const Center(child: Text('No se pudo cargar')),
        _ => const Center(child: AppLoader()),
      },
    );
  }
}

class _TimerBody extends ConsumerWidget {
  const _TimerBody({required this.state});
  final TimerViewState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = Theme.of(context);
    final c = ref.read(timerControllerProvider.notifier);
    final s = state.session;
    final countdown = s.mode == TimerMode.countdown;
    final finished = s.status == TimerStatus.completed;
    final running = s.status == TimerStatus.running;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        if (state.warning == RestoreWarning.clockInconsistent)
          Card(
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: const Icon(Icons.warning_amber_rounded),
              title: const Text('El reloj del dispositivo cambió'),
              subtitle: const Text(
                'No se pudo estimar el tiempo transcurrido mientras la app '
                'estaba cerrada. Revisa el valor o restablécelo.',
              ),
              trailing: IconButton(
                tooltip: 'Cerrar aviso',
                icon: const Icon(Icons.close_rounded),
                onPressed: c.dismissWarning,
              ),
            ),
          ),
        SegmentedButton<TimerMode>(
          segments: const [
            ButtonSegment(
              value: TimerMode.stopwatch,
              icon: Icon(Icons.timer_outlined),
              label: Text('Cronómetro'),
            ),
            ButtonSegment(
              value: TimerMode.countdown,
              icon: Icon(Icons.hourglass_bottom_rounded),
              label: Text('Regresiva'),
            ),
          ],
          selected: {s.mode},
          onSelectionChanged: (m) => c.setMode(m.first),
        ),
        const SizedBox(height: 24),
        AnimatedContainer(
          duration: MediaQuery.of(context).disableAnimations
              ? Duration.zero
              : const Duration(milliseconds: 300),
          padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 12),
          decoration: BoxDecoration(
            color: finished
                ? theme.colorScheme.secondary.withValues(alpha: 0.3)
                : theme.colorScheme.surfaceContainerLowest,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: finished
                  ? theme.colorScheme.secondary
                  : theme.colorScheme.outlineVariant,
              width: finished ? 3 : 1,
            ),
          ),
          child: Column(
            children: [
              if (countdown)
                Text(
                  finished ? '¡Tiempo cumplido!' : 'Tiempo restante',
                  style: theme.textTheme.titleMedium,
                ),
              if (finished) const Icon(Icons.alarm_on_rounded, size: 36),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Semantics(
                  liveRegion: finished,
                  child: Text(
                    formatDuration(state.displayMs, showTenths: !countdown),
                    style: theme.textTheme.displayLarge?.copyWith(
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
              if (countdown)
                Text(
                  'de ${formatDuration(s.durationMs)}',
                  style: theme.textTheme.bodyMedium,
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        if (countdown && s.status == TimerStatus.idle)
          _DurationPicker(
            durationMs: s.durationMs,
            onChanged: (ms) => c.setDuration(ms),
          ),
        const SizedBox(height: 12),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            if (running)
              FilledButton.icon(
                onPressed: c.pause,
                icon: const Icon(Icons.pause_rounded),
                label: const Text('Pausar'),
              )
            else if (!finished)
              FilledButton.icon(
                onPressed: c.start,
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  s.status == TimerStatus.paused ? 'Reanudar' : 'Iniciar',
                ),
              ),
            if (!countdown)
              OutlinedButton.icon(
                onPressed: running ? c.lap : null,
                icon: const Icon(Icons.flag_outlined),
                label: const Text('Vuelta'),
              ),
            OutlinedButton.icon(
              onPressed: s.status == TimerStatus.idle ? null : c.reset,
              icon: const Icon(Icons.restart_alt_rounded),
              label: const Text('Reiniciar'),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          'Los avisos funcionan con la app abierta. No se garantizan alarmas '
          'con la app cerrada, suspendida o el teléfono apagado.',
          textAlign: TextAlign.center,
          style: theme.textTheme.bodySmall,
        ),
        if (!countdown && s.laps.isNotEmpty) ...[
          SectionHeader(
            'Vueltas (${s.laps.length})',
            trailing: IconButton(
              tooltip: 'Copiar vueltas',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () => copyToClipboard(context, _lapsText(s.laps)),
            ),
          ),
          for (var i = s.laps.length - 1; i >= 0; i--)
            ListTile(
              dense: true,
              leading: Text('${i + 1}', style: theme.textTheme.titleMedium),
              title: Text(formatDuration(s.laps[i], showTenths: true)),
              trailing: Text(
                '+${formatDuration(s.laps[i] - (i == 0 ? 0 : s.laps[i - 1]), showTenths: true)}',
              ),
            ),
        ],
      ],
    );
  }

  static String _lapsText(List<int> laps) => [
    'Vueltas',
    for (var i = 0; i < laps.length; i++)
      '${i + 1}. ${formatDuration(laps[i], showTenths: true)} '
          '(+${formatDuration(laps[i] - (i == 0 ? 0 : laps[i - 1]), showTenths: true)})',
  ].join('\n');
}

class _DurationPicker extends StatelessWidget {
  const _DurationPicker({required this.durationMs, required this.onChanged});
  final int durationMs;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    final total = durationMs ~/ 1000;
    final h = total ~/ 3600;
    final m = (total % 3600) ~/ 60;
    final s = total % 60;
    void set(int hh, int mm, int ss) {
      final ms = ((hh * 3600) + (mm * 60) + ss) * 1000;
      if (ms >= 1000) onChanged(ms);
    }

    Widget unit(String label, int value, int max, void Function(int) on) =>
        Column(
          children: [
            IconButton(
              tooltip: 'Aumentar $label',
              onPressed: () => on((value + 1) % (max + 1)),
              icon: const Icon(Icons.keyboard_arrow_up_rounded),
            ),
            Text(
              value.toString().padLeft(2, '0'),
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            Text(label),
            IconButton(
              tooltip: 'Disminuir $label',
              onPressed: () => on(value == 0 ? max : value - 1),
              icon: const Icon(Icons.keyboard_arrow_down_rounded),
            ),
          ],
        );

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            unit('horas', h, 23, (v) => set(v, m, s)),
            const SizedBox(width: 16),
            unit('min', m, 59, (v) => set(h, v, s)),
            const SizedBox(width: 16),
            unit('seg', s, 59, (v) => set(h, m, v)),
          ],
        ),
        Wrap(
          spacing: 8,
          alignment: WrapAlignment.center,
          children: [
            for (final preset in const [1, 3, 5, 10, 15, 30])
              ActionChip(
                label: Text('$preset min'),
                onPressed: () => onChanged(preset * 60 * 1000),
              ),
          ],
        ),
      ],
    );
  }
}
