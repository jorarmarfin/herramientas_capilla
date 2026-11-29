import '../core/storage/app_database.dart';
import '../features/activity_calendar/data/activity_repository.dart';
import '../features/attendance/data/attendance_repository.dart';
import '../features/chapel_groups/data/chapel_groups_repository.dart';
import '../features/checklist/data/checklist_repository.dart';
import '../features/commissions/data/commission_repository.dart';
import '../features/collection_calculator/data/collection_repository.dart';
import '../features/contribution_calculator/data/contribution_repository.dart';
import '../features/number_distribution/data/distribution_repository.dart';
import '../features/raffle/data/raffle_repository.dart';
import '../features/rosary_counter/data/rosary_repository.dart';
import '../features/service_shifts/data/shift_plan_repository.dart';
import '../features/stopwatch/data/timer_repository.dart';

/// Migraciones de la app. Cada versión crea las tablas de un módulo.
/// Nunca editar ni reordenar una existente: solo agregar al final.
final Map<int, Migration> appMigrations = {
  ...AppDatabase.coreMigrations, // 1
  2: createRaffleSchema,
  3: createDistributionSchema,
  4: createAttendanceSchema,
  5: createShiftPlansSchema,
  6: createCollectionSchema,
  7: createChecklistSchema,
  8: createTimerSchema,
  9: createContributionSchema,
  10: createRosarySchema,
  11: migrateRaffleToMultiple,
  12: createChapelGroupsSchema,
  13: createCommissionSchema,
  14: migrateDistributionToMultiple,
  15: createActivityCalendarSchema,
};
