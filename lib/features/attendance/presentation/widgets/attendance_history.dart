import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/utils/dates.dart';
import '../../../../core/widgets/history_section.dart';
import '../../domain/attendance.dart';
import '../providers/attendance_providers.dart';
import '../screens/attendance_list_screen.dart';

class AttendanceHistory extends ConsumerWidget {
  const AttendanceHistory({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final items = ref.watch(attendanceListProvider).value ?? const [];
    return HistorySection(
      title: 'Asistencia',
      icon: Icons.groups_outlined,
      route: kAttendanceRoute,
      children: [
        for (final s in items.take(5))
          HistoryTile(
            title: s.title,
            subtitle: '${formatDateTime(s.date)} · ${s.status.label}',
            trailing: '${s.total}',
            route: '$kAttendanceRoute/${s.id}',
          ),
      ],
    );
  }
}
