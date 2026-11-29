import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/providers/clock_provider.dart';
import '../../../../core/utils/clipboard.dart';
import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/app_loader.dart';
import '../../../../core/widgets/empty_state.dart';
import '../../../../core/widgets/entrance.dart';
import '../../../../core/widgets/section_header.dart';
import '../../data/activity_repository.dart';
import '../../domain/activity.dart';
import '../widgets/calendar_excel_sheet.dart';
import '../widgets/calendar_share_sheet.dart';
import '../widgets/month_grid.dart';
import 'activity_editor_screen.dart';

const kActivityCalendarRoute = '/herramientas/calendario';

/// Calendario / POA: actividades del mes con su cuadrícula, para compartir
/// por WhatsApp o exportar a Google Calendar (.ics).
class ActivityCalendarScreen extends ConsumerStatefulWidget {
  const ActivityCalendarScreen({super.key});

  @override
  ConsumerState<ActivityCalendarScreen> createState() =>
      _ActivityCalendarScreenState();
}

class _ActivityCalendarScreenState
    extends ConsumerState<ActivityCalendarScreen> {
  late DateTime _today = dateOnly(ref.read(clockProvider)());
  late int _year = _today.year;
  late int _month = _today.month;

  /// Día elegido en la cuadrícula; `null` = todo el mes.
  DateTime? _day;

  void _shiftMonth(int delta) => setState(() {
    final d = DateTime(_year, _month + delta);
    _year = d.year;
    _month = d.month;
    _day = null;
  });

  void _goToday() => setState(() {
    _today = dateOnly(ref.read(clockProvider)());
    _year = _today.year;
    _month = _today.month;
    _day = _today;
  });

  Future<void> _edit({Activity? activity}) async {
    final initial =
        _day ??
        (_year == _today.year && _month == _today.month
            ? _today
            : DateTime(_year, _month));
    await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            ActivityEditorScreen(activity: activity, initialDate: initial),
      ),
    );
  }

  Future<void> _toggleDone(Activity a) async {
    try {
      await (await ref.read(activityRepositoryProvider.future))
          .setDone(a.id, !a.done);
      ref.invalidate(activitiesProvider);
    } catch (_) {
      if (mounted) showMessage(context, 'No se pudo guardar');
    }
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(activitiesProvider);
    final all = async.value ?? const <Activity>[];
    return Scaffold(
      appBar: AppBar(
        title: const Text('Calendario POA'),
        actions: [
          IconButton(
            tooltip: 'Ir a hoy',
            icon: const Icon(Icons.today_rounded),
            onPressed: _goToday,
          ),
          IconButton(
            tooltip: 'Descargar calendario',
            icon: const Icon(Icons.download_rounded),
            onPressed: all.isEmpty
                ? null
                : () => showCalendarExcelSheet(
                    context,
                    activities: all,
                    year: _year,
                    month: _month,
                    day: _day,
                    now: ref.read(clockProvider)(),
                  ),
          ),
          IconButton(
            tooltip: 'Compartir calendario',
            icon: const Icon(Icons.share_rounded),
            onPressed: all.isEmpty
                ? null
                : () => showCalendarShareSheet(
                    context,
                    activities: all,
                    year: _year,
                    month: _month,
                    now: ref.read(clockProvider)(),
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Nueva actividad'),
      ),
      body: async.when(
        loading: () => const Center(child: AppLoader()),
        error: (_, _) => const EmptyState(
          icon: Icons.error_outline_rounded,
          title: 'No se pudo cargar el calendario',
        ),
        data: (_) => _body(context, all),
      ),
    );
  }

  Widget _body(BuildContext context, List<Activity> all) {
    final theme = Theme.of(context);
    final month = activitiesInMonth(all, _year, _month);
    final day = _day;
    final shown = day == null
        ? month
        : month.where((a) => dayKey(a.date) == dayKey(day)).toList();
    final heading = day == null
        ? 'Actividades de ${monthTitle(_year, _month).toLowerCase()}'
        : formatLongDate(day);

    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 96),
      children: [
        Entrance(
          kind: EntranceKind.fadeDown,
          child: MonthGrid(
            year: _year,
            month: _month,
            activities: all,
            selected: _day,
            today: _today,
            onSelect: (d) => setState(
              () =>
                  _day = _day != null && dayKey(_day!) == dayKey(d) ? null : d,
            ),
            onPrev: () => _shiftMonth(-1),
            onNext: () => _shiftMonth(1),
          ),
        ),
        SectionHeader(
          '${heading[0].toUpperCase()}${heading.substring(1)}',
          trailing: day == null
              ? null
              : TextButton(
                  onPressed: () => setState(() => _day = null),
                  child: const Text('Ver todo el mes'),
                ),
        ),
        if (all.isEmpty)
          const EmptyState(
            icon: Icons.event_note_outlined,
            title: 'Arma el plan de actividades',
            message:
                'Agrega misas, retiros, reuniones y fiestas. Luego compártelo '
                'por WhatsApp o pásalo a Google Calendar.',
          )
        else if (shown.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 16),
            child: Text(
              day == null
                  ? 'Sin actividades este mes.'
                  : 'Sin actividades este día.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          )
        else
          for (final (i, a) in shown.indexed)
            Entrance(
              key: ValueKey(a.id),
              index: i,
              child: _ActivityTile(
                activity: a,
                onTap: () => _edit(activity: a),
                onToggleDone: () => _toggleDone(a),
              ),
            ),
      ],
    );
  }
}

class _ActivityTile extends StatelessWidget {
  const _ActivityTile({
    required this.activity,
    required this.onTap,
    required this.onToggleDone,
  });

  final Activity activity;
  final VoidCallback onTap;
  final VoidCallback onToggleDone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final a = activity;
    final details = [
      if (a.place != null) a.place!,
      if (a.responsible != null) a.responsible!,
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
          child: Row(
            children: [
              Container(
                width: 52,
                padding: const EdgeInsets.symmetric(vertical: 6),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primary.withValues(alpha: 0.08),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  children: [
                    Text(
                      '${a.date.day}',
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.primary,
                      ),
                    ),
                    Text(
                      weekdayName(a.date.weekday).substring(0, 3),
                      style: theme.textTheme.labelSmall,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      a.title,
                      style: theme.textTheme.titleMedium?.copyWith(
                        decoration: a.done ? TextDecoration.lineThrough : null,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      a.timeLabel,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.secondary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (details.isNotEmpty)
                      Text(details, style: theme.textTheme.bodySmall),
                  ],
                ),
              ),
              IconButton(
                tooltip: a.done
                    ? 'Marcar «${a.title}» como pendiente'
                    : 'Marcar «${a.title}» como realizada',
                icon: Icon(
                  a.done
                      ? Icons.check_circle_rounded
                      : Icons.radio_button_unchecked_rounded,
                  color: a.done ? theme.colorScheme.secondary : null,
                ),
                onPressed: onToggleDone,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
