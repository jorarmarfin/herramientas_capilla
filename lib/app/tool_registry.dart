import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../features/activity_calendar/presentation/screens/activity_calendar_screen.dart';
import '../features/attendance/presentation/screens/attendance_list_screen.dart';
import '../features/attendance/presentation/screens/attendance_session_screen.dart';
import '../features/attendance/presentation/widgets/attendance_history.dart';
import '../features/chapel_groups/presentation/screens/chapel_groups_screen.dart';
import '../features/checklist/presentation/screens/checklist_list_screen.dart';
import '../features/checklist/presentation/screens/checklist_screen.dart';
import '../features/checklist/presentation/widgets/checklist_history.dart';
import '../features/collection_calculator/presentation/screens/collection_list_screen.dart';
import '../features/commissions/presentation/screens/commission_list_screen.dart';
import '../features/commissions/presentation/screens/commission_screen.dart';
import '../features/commissions/presentation/widgets/commission_history.dart';
import '../features/collection_calculator/presentation/screens/collection_screen.dart';
import '../features/collection_calculator/presentation/widgets/collection_history.dart';
import '../features/contribution_calculator/presentation/screens/contribution_list_screen.dart';
import '../features/contribution_calculator/presentation/screens/contribution_screen.dart';
import '../features/contribution_calculator/presentation/widgets/contribution_history.dart';
import '../features/letter_counter/presentation/screens/letter_counter_screen.dart';
import '../features/number_distribution/presentation/screens/number_distribution_screen.dart';
import '../features/raffle/presentation/screens/raffle_list_screen.dart';
import '../features/raffle/presentation/screens/raffle_screen.dart';
import '../features/raffle/presentation/widgets/raffle_history.dart';
import '../features/rosary_counter/presentation/screens/rosary_campaign_screen.dart';
import '../features/rosary_counter/presentation/screens/rosary_list_screen.dart';
import '../features/rosary_counter/presentation/widgets/rosary_history.dart';
import '../features/service_shifts/presentation/screens/shift_plan_screen.dart';
import '../features/service_shifts/presentation/screens/shift_plans_screen.dart';
import '../features/service_shifts/presentation/widgets/shift_history.dart';
import '../features/stopwatch/presentation/screens/stopwatch_screen.dart';

/// Grupos del catálogo (SPEC §4).
enum ToolCategory {
  organization('Organización', Icons.layers_outlined),
  calculations('Cálculos', Icons.calculate_outlined),
  celebration('Celebración', Icons.auto_awesome_outlined);

  const ToolCategory(this.label, this.icon);
  final String label;
  final IconData icon;
}

/// Descriptor de una herramienta (SPEC §3.1). El catálogo y las rutas se
/// generan a partir de [toolRegistry].
@immutable
class ToolDescriptor {
  const ToolDescriptor({
    required this.id,
    required this.title,
    required this.description,
    required this.icon,
    required this.route,
    required this.order,
    required this.category,
    this.builder,
    this.subRoutes = const [],
    this.historyBuilder,
  });

  /// Identificador estable y único (nombre del módulo en `lib/features/`).
  final String id;
  final String title;
  final String description;
  final IconData icon;

  /// Ruta absoluta de go_router, p. ej. `/herramientas/sorteo`.
  final String route;
  final int order;
  final ToolCategory category;

  /// Pantalla de la herramienta. `null` mientras el módulo no está
  /// implementado: se muestra una pantalla «en desarrollo».
  final WidgetBuilder? builder;

  /// Rutas hijas relativas (p. ej. `:id` para el detalle de un registro).
  final List<RouteBase> subRoutes;

  /// Sección del módulo en la pestaña Historial (registros guardados).
  final WidgetBuilder? historyBuilder;

  bool get isAvailable => builder != null;
}

/// Ruta hija `:id` para el detalle de un registro del módulo.
GoRoute _detail(Widget Function(String id) build) => GoRoute(
  path: ':id',
  builder: (context, state) => build(state.pathParameters['id']!),
);

/// Registro estático de herramientas. Para añadir una herramienta: crear su
/// módulo en `lib/features/<id>/`, registrar aquí su descriptor (con
/// `builder`) y agregar sus pruebas. No tocar los demás módulos.
final List<ToolDescriptor> toolRegistry = List.unmodifiable(
  <ToolDescriptor>[
    ToolDescriptor(
      id: 'letter_counter',
      title: 'Contador de letras',
      description: 'Cuántas letras recortar para un cartel',
      icon: Icons.text_fields_rounded,
      route: '/herramientas/contador-letras',
      order: 10,
      category: ToolCategory.calculations,
      builder: (_) => const LetterCounterScreen(),
    ),
    ToolDescriptor(
      id: 'chapel_groups',
      title: 'Mis grupos',
      description: 'Los grupos de tu capilla, para usar en toda la app',
      icon: Icons.diversity_3_outlined,
      route: kChapelGroupsRoute,
      order: 15,
      category: ToolCategory.organization,
      builder: (_) => const ChapelGroupsScreen(),
    ),
    ToolDescriptor(
      id: 'number_distribution',
      title: 'Distribución',
      description: 'Reparte sobres, rifas o lo que sea entre grupos',
      icon: Icons.mail_outline_rounded,
      route: '/herramientas/distribucion',
      order: 20,
      category: ToolCategory.organization,
      builder: (_) => const NumberDistributionScreen(),
    ),
    ToolDescriptor(
      id: 'raffle',
      title: 'Sorteos',
      description: 'Sorteos con nombre, guardados y para compartir',
      icon: Icons.shuffle_rounded,
      route: kRaffleRoute,
      order: 30,
      category: ToolCategory.organization,
      builder: (_) => const RaffleListScreen(),
      subRoutes: [_detail((id) => RaffleScreen(raffleId: id))],
      historyBuilder: (_) => const RaffleHistory(),
    ),
    ToolDescriptor(
      id: 'attendance',
      title: 'Asistencia',
      description: 'Cuenta asistentes a una actividad',
      icon: Icons.groups_outlined,
      route: kAttendanceRoute,
      order: 40,
      category: ToolCategory.organization,
      builder: (_) => const AttendanceListScreen(),
      subRoutes: [_detail((id) => AttendanceSessionScreen(sessionId: id))],
      historyBuilder: (_) => const AttendanceHistory(),
    ),
    ToolDescriptor(
      id: 'service_shifts',
      title: 'Turnos',
      description: 'Organiza turnos y responsabilidades',
      icon: Icons.event_note_outlined,
      route: kShiftsRoute,
      order: 50,
      category: ToolCategory.organization,
      builder: (_) => const ShiftPlansScreen(),
      subRoutes: [_detail((id) => ShiftPlanScreen(planId: id))],
      historyBuilder: (_) => const ShiftHistory(),
    ),
    ToolDescriptor(
      id: 'commissions',
      title: 'Comisiones',
      description: 'Reparte las áreas de una tarea entre tus grupos',
      icon: Icons.cleaning_services_outlined,
      route: kCommissionsRoute,
      order: 55,
      category: ToolCategory.organization,
      builder: (_) => const CommissionListScreen(),
      subRoutes: [_detail((id) => CommissionScreen(commissionId: id))],
      historyBuilder: (_) => const CommissionHistory(),
    ),
    ToolDescriptor(
      id: 'activity_calendar',
      title: 'Calendario POA',
      description:
          'Plan de actividades para compartir y pasar a Google Calendar',
      icon: Icons.calendar_month_outlined,
      route: kActivityCalendarRoute,
      order: 58,
      category: ToolCategory.organization,
      builder: (_) => const ActivityCalendarScreen(),
    ),
    ToolDescriptor(
      id: 'checklist',
      title: 'Checklist',
      description: 'Que nada quede pendiente',
      icon: Icons.checklist_rounded,
      route: kChecklistRoute,
      order: 60,
      category: ToolCategory.organization,
      builder: (_) => const ChecklistListScreen(),
      subRoutes: [_detail((id) => ChecklistScreen(listId: id))],
      historyBuilder: (_) => const ChecklistHistory(),
    ),
    ToolDescriptor(
      id: 'collection_calculator',
      title: 'Colectas',
      description: 'Cuenta el efectivo por denominación',
      icon: Icons.savings_outlined,
      route: kCollectionsRoute,
      order: 70,
      category: ToolCategory.calculations,
      builder: (_) => const CollectionListScreen(),
      subRoutes: [_detail((id) => CollectionScreen(sessionId: id))],
      historyBuilder: (_) => const CollectionHistory(),
    ),
    ToolDescriptor(
      id: 'contribution_calculator',
      title: 'Aportes',
      description: 'Reparte gastos y controla lo recaudado',
      icon: Icons.calculate_outlined,
      route: kContributionsRoute,
      order: 80,
      category: ToolCategory.calculations,
      builder: (_) => const ContributionListScreen(),
      subRoutes: [_detail((id) => ContributionScreen(planId: id))],
      historyBuilder: (_) => const ContributionHistory(),
    ),
    ToolDescriptor(
      id: 'stopwatch',
      title: 'Cronómetro',
      description: 'Cronómetro y cuenta regresiva',
      icon: Icons.timer_outlined,
      route: '/herramientas/cronometro',
      order: 90,
      category: ToolCategory.celebration,
      builder: (_) => const StopwatchScreen(),
    ),
    ToolDescriptor(
      id: 'rosary_counter',
      title: 'Rosarios',
      description: 'Campañas de rosarios comunitarios',
      icon: Icons.volunteer_activism_outlined,
      route: kRosaryRoute,
      order: 100,
      category: ToolCategory.celebration,
      builder: (_) => const RosaryListScreen(),
      subRoutes: [_detail((id) => RosaryCampaignScreen(campaignId: id))],
      historyBuilder: (_) => const RosaryHistory(),
    ),
  ]..sort((a, b) => a.order.compareTo(b.order)),
);

ToolDescriptor? toolById(String id) {
  for (final tool in toolRegistry) {
    if (tool.id == id) return tool;
  }
  return null;
}
