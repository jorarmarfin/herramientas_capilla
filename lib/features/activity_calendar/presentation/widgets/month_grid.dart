import 'package:flutter/material.dart';

import '../../../../core/utils/dates.dart';
import '../../domain/activity.dart';

/// Calendario mensual (lunes a domingo) con puntos en los días que tienen
/// actividades. Hecho a mano para no sumar dependencias.
class MonthGrid extends StatelessWidget {
  const MonthGrid({
    super.key,
    required this.year,
    required this.month,
    required this.activities,
    required this.selected,
    required this.today,
    required this.onSelect,
    required this.onPrev,
    required this.onNext,
  });

  final int year;
  final int month;
  final List<Activity> activities;
  final DateTime? selected;
  final DateTime today;
  final ValueChanged<DateTime> onSelect;
  final VoidCallback onPrev;
  final VoidCallback onNext;

  static const _weekdayInitials = ['L', 'M', 'M', 'J', 'V', 'S', 'D'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final first = DateTime(year, month);
    final daysInMonth = DateTime(year, month + 1, 0).day;
    final leading = first.weekday - 1; // lunes = 0
    final cells = leading + daysInMonth;
    final rows = (cells / 7).ceil();

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 12),
        child: Column(
          children: [
            Row(
              children: [
                IconButton(
                  tooltip: 'Mes anterior',
                  icon: const Icon(Icons.chevron_left_rounded),
                  onPressed: onPrev,
                ),
                Expanded(
                  child: Text(
                    monthTitle(year, month),
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Mes siguiente',
                  icon: const Icon(Icons.chevron_right_rounded),
                  onPressed: onNext,
                ),
              ],
            ),
            Row(
              children: [
                for (final w in _weekdayInitials)
                  Expanded(
                    child: Center(
                      child: Text(
                        w,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                        textScaler: TextScaler.noScaling,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            for (var r = 0; r < rows; r++)
              Row(
                children: [
                  for (var c = 0; c < 7; c++)
                    Expanded(child: _cell(context, r * 7 + c - leading + 1)),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _cell(BuildContext context, int day) {
    final scheme = Theme.of(context).colorScheme;
    final daysInMonth = DateTime(year, month + 1, 0).day;
    if (day < 1 || day > daysInMonth) return const SizedBox(height: 44);
    final date = DateTime(year, month, day);
    final isSelected = selected != null && dayKey(selected!) == dayKey(date);
    final isToday = dayKey(today) == dayKey(date);
    final count = _count(day);
    return Semantics(
      button: true,
      selected: isSelected,
      label:
          '${formatLongDate(date)}'
          '${count == 0 ? '' : ', $count actividades'}',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () => onSelect(date),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          height: 44,
          margin: const EdgeInsets.all(2),
          decoration: BoxDecoration(
            color: isSelected ? scheme.primary : null,
            borderRadius: BorderRadius.circular(12),
            border: isToday && !isSelected
                ? Border.all(color: scheme.secondary, width: 1.5)
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              FittedBox(
                child: Text(
                  '$day',
                  style: TextStyle(
                    fontWeight: isToday || count > 0
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: isSelected ? scheme.onPrimary : scheme.onSurface,
                  ),
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < count.clamp(0, 3); i++)
                    Container(
                      width: 5,
                      height: 5,
                      margin: const EdgeInsets.symmetric(horizontal: 1),
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: isSelected ? scheme.onPrimary : scheme.secondary,
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  int _count(int day) {
    var n = 0;
    for (final a in activities) {
      if (a.date.year == year && a.date.month == month && a.date.day == day) {
        n++;
      }
    }
    return n;
  }
}
