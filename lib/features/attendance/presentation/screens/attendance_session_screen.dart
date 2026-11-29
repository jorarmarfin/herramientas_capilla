import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/confirm_dialog.dart';
import '../../../../core/widgets/date_picker_field.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../domain/attendance.dart';
import '../providers/attendance_providers.dart';

class AttendanceSessionScreen extends ConsumerWidget {
  const AttendanceSessionScreen({super.key, required this.sessionId});

  final String sessionId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(attendanceSessionProvider(sessionId));
    final session = async.value;
    final controller = ref.read(attendanceSessionProvider(sessionId).notifier);

    Future<void> run(Future<void> Function() op) async {
      try {
        await op();
      } catch (_) {
        if (context.mounted) showMessage(context, 'No se pudo guardar');
      }
    }

    return Scaffold(
      appBar: AppBar(
        title: Text(session?.title ?? 'Asistencia'),
        actions: [
          if (session != null) ...[
            IconButton(
              tooltip: 'Copiar resumen',
              icon: const Icon(Icons.copy_rounded),
              onPressed: () =>
                  copyToClipboard(context, attendanceSummaryText(session)),
            ),
            PopupMenuButton<String>(
              onSelected: (v) async {
                switch (v) {
                  case 'edit':
                    final r = await _editInfo(context, session);
                    if (r != null) {
                      await run(() => controller.updateInfo(r.$1, r.$2));
                    }
                  case 'reset':
                    if (await confirmDestructive(
                      context,
                      title: '¿Reiniciar el conteo?',
                      message: 'Todos los contadores volverán a cero.',
                      confirmLabel: 'Reiniciar',
                    )) {
                      await run(controller.reset);
                    }
                  case 'delete':
                    if (await confirmDestructive(
                      context,
                      title: '¿Eliminar la sesión?',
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
                PopupMenuItem(value: 'reset', child: Text('Reiniciar conteo')),
                PopupMenuItem(value: 'delete', child: Text('Eliminar sesión')),
              ],
            ),
          ],
        ],
      ),
      body: switch (async) {
        AsyncData(value: null) => const EmptyState(
          icon: Icons.search_off_rounded,
          title: 'La sesión ya no existe',
        ),
        AsyncData(value: final s?) => _SessionBody(
          session: s,
          onAdd: (cat, d) => run(() => controller.add(cat, d)),
          onUndo: () => run(controller.undo),
          onStatus: (st) => run(() => controller.setStatus(st)),
        ),
        AsyncError() => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar la sesión',
        ),
        _ => const Center(child: AppLoader()),
      },
    );
  }

  Future<(String, DateTime)?> _editInfo(
    BuildContext context,
    AttendanceSession s,
  ) {
    final title = TextEditingController(text: s.title);
    var date = s.date;
    return showDialog<(String, DateTime)>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Editar sesión'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: title,
                decoration: const InputDecoration(labelText: 'Actividad'),
              ),
              const SizedBox(height: 12),
              DatePickerField(
                label: 'Fecha y hora',
                value: date,
                withTime: true,
                onChanged: (d) => setLocal(() => date = d),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancelar'),
            ),
            FilledButton(
              onPressed: title.text.trim().isEmpty
                  ? null
                  : () => Navigator.pop(context, (title.text, date)),
              child: const Text('Guardar'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SessionBody extends StatelessWidget {
  const _SessionBody({
    required this.session,
    required this.onAdd,
    required this.onUndo,
    required this.onStatus,
  });

  final AttendanceSession session;
  final void Function(String categoryId, int delta) onAdd;
  final VoidCallback onUndo;
  final ValueChanged<AttendanceStatus> onStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = session;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(formatLongDate(s.date), style: theme.textTheme.bodyMedium),
        const SizedBox(height: 8),
        Center(
          child: Semantics(
            label: 'Total de asistentes: ${s.total}',
            excludeSemantics: true,
            child: Column(
              children: [
                Text('Total', style: theme.textTheme.titleMedium),
                Text(
                  '${s.total}',
                  style: theme.textTheme.displayLarge?.copyWith(
                    color: theme.colorScheme.primary,
                  ),
                ),
                Chip(
                  avatar: Icon(switch (s.status) {
                    AttendanceStatus.active => Icons.play_circle_outline,
                    AttendanceStatus.paused => Icons.pause_circle_outline,
                    AttendanceStatus.finished => Icons.check_circle_outline,
                  }, size: 18),
                  label: Text(s.status.label),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        if (!s.canCount)
          Card(
            child: ListTile(
              leading: const Icon(Icons.lock_outline_rounded),
              title: Text(
                s.status == AttendanceStatus.paused
                    ? 'Conteo en pausa'
                    : 'Sesión finalizada',
              ),
              subtitle: const Text('Reanuda para seguir contando.'),
            ),
          ),
        for (final c in s.categories)
          _CategoryCounter(
            category: c,
            showName: s.usesCategories,
            enabled: s.canCount,
            onAdd: (d) => onAdd(c.id, d),
          ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          alignment: WrapAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: s.canUndo ? onUndo : null,
              icon: const Icon(Icons.undo_rounded),
              label: const Text('Deshacer'),
            ),
            if (s.status == AttendanceStatus.active) ...[
              OutlinedButton.icon(
                onPressed: () => onStatus(AttendanceStatus.paused),
                icon: const Icon(Icons.pause_rounded),
                label: const Text('Pausar'),
              ),
              FilledButton.icon(
                onPressed: () => onStatus(AttendanceStatus.finished),
                icon: const Icon(Icons.check_rounded),
                label: const Text('Finalizar'),
              ),
            ] else
              FilledButton.icon(
                onPressed: () => onStatus(AttendanceStatus.active),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  s.status == AttendanceStatus.paused ? 'Reanudar' : 'Reabrir',
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CategoryCounter extends StatelessWidget {
  const _CategoryCounter({
    required this.category,
    required this.showName,
    required this.enabled,
    required this.onAdd,
  });

  final AttendanceCategory category;
  final bool showName;
  final bool enabled;
  final ValueChanged<int> onAdd;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    Widget btn(int d) {
      final label = d > 0 ? '+$d' : '−${d.abs()}';
      final button = d == 1
          ? FilledButton(
              onPressed: enabled ? () => onAdd(d) : null,
              child: Text(label),
            )
          : OutlinedButton(
              onPressed: enabled && (d > 0 || category.count > 0)
                  ? () => onAdd(d)
                  : null,
              child: Text(label),
            );
      return Semantics(
        button: true,
        label: d > 0
            ? 'Sumar $d${showName ? ' a ${category.name}' : ''}'
            : 'Restar ${d.abs()}${showName ? ' a ${category.name}' : ''}',
        excludeSemantics: true,
        child: button,
      );
    }

    return Card(
      margin: const EdgeInsets.only(top: 8),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            if (showName)
              Row(
                children: [
                  Expanded(
                    child: Text(
                      category.name,
                      style: theme.textTheme.titleMedium,
                    ),
                  ),
                  Text(
                    '${category.count}',
                    style: theme.textTheme.headlineSmall,
                  ),
                ],
              ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [btn(-1), btn(1), btn(5), btn(10)],
            ),
          ],
        ),
      ),
    );
  }
}
