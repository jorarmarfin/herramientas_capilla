import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/clock_provider.dart';
import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/json_document_store.dart';
import '../../activity_calendar/data/activity_repository.dart';
import '../../attendance/data/attendance_repository.dart';
import '../../attendance/domain/attendance.dart';
import '../../chapel_groups/data/chapel_groups_repository.dart';
import '../../checklist/data/checklist_repository.dart';
import '../../checklist/domain/checklist.dart';
import '../../collection_calculator/data/collection_repository.dart';
import '../../collection_calculator/domain/collection.dart';
import '../../commissions/data/commission_repository.dart';
import '../../contribution_calculator/data/contribution_repository.dart';
import '../../number_distribution/data/distribution_repository.dart';
import '../../raffle/data/raffle_repository.dart';
import '../../rosary_counter/data/rosary_repository.dart';
import '../../rosary_counter/domain/rosary.dart';
import '../../service_shifts/data/shift_plan_repository.dart';
import '../domain/export_builders.dart';
import '../domain/xlsx_writer.dart';

/// Lee todos los datos de la base local para exportarlos. Los documentos
/// dañados se omiten y se cuentan (nunca se modifican).
Future<ExportData> collectExportData(Database db) async {
  var corrupt = 0;
  List<T> loaded<T>(List<DocumentLoad<T>> items) {
    final out = <T>[];
    for (final item in items) {
      switch (item) {
        case DocumentLoaded(:final value):
          out.add(value);
        case DocumentCorrupt():
          corrupt++;
        case DocumentMissing():
          break;
      }
    }
    return out;
  }

  Future<List<T>> each<S, T>(
    Future<List<S>> Function() list,
    String Function(S) idOf,
    Future<T?> Function(String) load,
  ) async {
    final out = <T>[];
    for (final s in await list()) {
      final v = await load(idOf(s));
      if (v != null) out.add(v);
    }
    return out;
  }

  final attendanceRepo = AttendanceRepository(db);
  final checklistRepo = ChecklistRepository(db);
  final collectionRepo = CollectionRepository(db);
  final rosaryRepo = RosaryRepository(db);

  return ExportData(
    groups: await ChapelGroupsRepository(db).list(),
    activities: await ActivityRepository(db).list(),
    raffles: loaded(await RaffleRepository(db).list()),
    distributions: loaded(await DistributionRepository(db).list()),
    attendance: await each<AttendanceSummary, AttendanceSession>(
      attendanceRepo.list,
      (s) => s.id,
      attendanceRepo.load,
    ),
    shifts: loaded(await ShiftPlanRepository(db).list()),
    commissions: loaded(await CommissionRepository(db).list()),
    checklists: await each<ChecklistSummary, Checklist>(
      checklistRepo.list,
      (s) => s.id,
      checklistRepo.load,
    ),
    collections: await each<CollectionSummary, CollectionSession>(
      collectionRepo.list,
      (s) => s.id,
      collectionRepo.load,
    ),
    contributions: loaded(await ContributionRepository(db).list()),
    rosaries: await each<CampaignSummary, RosaryCampaign>(
      rosaryRepo.list,
      (s) => s.id,
      rosaryRepo.load,
    ),
    skippedCorrupt: corrupt,
  );
}

/// Resultado de una exportación: el archivo y su nombre sugerido.
class ExportFile {
  const ExportFile(this.fileName, this.bytes);
  final String fileName;
  final Uint8List bytes;
}

String _two(int v) => v.toString().padLeft(2, '0');

/// Genera el Excel con todos los datos del teléfono.
final exportAllToExcelProvider = Provider<Future<ExportFile> Function()>(
  (ref) => () async {
    final db = (await ref.read(appDatabaseProvider.future)).db;
    final now = ref.read(clockProvider)();
    final data = await collectExportData(db);
    final bytes = buildXlsx(buildExportSheets(data, now: now));
    final name =
        'herramientas-capilla-${now.year}-${_two(now.month)}-${_two(now.day)}.xlsx';
    return ExportFile(name, bytes);
  },
);
