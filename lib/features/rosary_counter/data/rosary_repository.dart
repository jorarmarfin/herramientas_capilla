import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/utils/ids.dart';
import '../domain/rosary.dart';

Future<void> createRosarySchema(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE rosary_campaigns (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      intention TEXT,
      target INTEGER CHECK (target IS NULL OR target > 0),
      start_date INTEGER NOT NULL,
      status TEXT NOT NULL,
      created_at INTEGER NOT NULL
    )''');
  await db.execute('''
    CREATE TABLE rosary_entries (
      id TEXT PRIMARY KEY,
      campaign_id TEXT NOT NULL
        REFERENCES rosary_campaigns(id) ON DELETE CASCADE,
      date INTEGER NOT NULL,
      group_name TEXT,
      quantity INTEGER NOT NULL CHECK (quantity > 0),
      created_at INTEGER NOT NULL
    )''');
  await db.execute(
    'CREATE INDEX rosary_entries_campaign ON rosary_entries(campaign_id)',
  );
}

class RosaryRepository {
  RosaryRepository(this._db);
  final Database _db;
  int get _now => DateTime.now().millisecondsSinceEpoch;

  static String? _clean(String? s) =>
      (s == null || s.trim().isEmpty) ? null : s.trim();

  Future<String> create({
    required String title,
    String? intention,
    int? target,
    required DateTime startDate,
  }) async {
    final id = newId();
    await _db.insert('rosary_campaigns', {
      'id': id,
      'title': title.trim(),
      'intention': _clean(intention),
      'target': target,
      'start_date': startDate.millisecondsSinceEpoch,
      'status': CampaignStatus.active.name,
      'created_at': _now,
    });
    return id;
  }

  Future<List<CampaignSummary>> list() async {
    final rows = await _db.rawQuery('''
      SELECT c.id, c.title, c.status, c.start_date, c.target,
             COALESCE(SUM(e.quantity), 0) AS total
      FROM rosary_campaigns c
      LEFT JOIN rosary_entries e ON e.campaign_id = c.id
      GROUP BY c.id
      ORDER BY c.start_date DESC''');
    return [
      for (final r in rows)
        CampaignSummary(
          id: r['id'] as String,
          title: r['title'] as String,
          status: _status(r['status']),
          startDate: DateTime.fromMillisecondsSinceEpoch(
            r['start_date'] as int,
          ),
          progress: RosaryProgress(r['total'] as int, r['target'] as int?),
        ),
    ];
  }

  static CampaignStatus _status(Object? raw) => CampaignStatus.values
      .firstWhere((s) => s.name == raw, orElse: () => CampaignStatus.active);

  Future<RosaryCampaign?> load(String id, [DatabaseExecutor? exec]) async {
    final db = exec ?? _db;
    final rows = await db.query(
      'rosary_campaigns',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    final entries = await db.query(
      'rosary_entries',
      where: 'campaign_id = ?',
      whereArgs: [id],
      orderBy: 'date DESC, created_at DESC',
    );
    return RosaryCampaign(
      id: id,
      title: r['title'] as String,
      intention: r['intention'] as String?,
      target: r['target'] as int?,
      startDate: DateTime.fromMillisecondsSinceEpoch(r['start_date'] as int),
      status: _status(r['status']),
      entries: [
        for (final e in entries)
          RosaryEntry(
            id: e['id'] as String,
            campaignId: id,
            date: DateTime.fromMillisecondsSinceEpoch(e['date'] as int),
            groupName: e['group_name'] as String?,
            quantity: e['quantity'] as int,
          ),
      ],
    );
  }

  Future<RosaryCampaign> addEntry(
    String campaignId, {
    required DateTime date,
    String? groupName,
    required int quantity,
  }) {
    if (quantity <= 0) throw ArgumentError.value(quantity, 'quantity');
    return _db.transaction((txn) async {
      await txn.insert('rosary_entries', {
        'id': newId(),
        'campaign_id': campaignId,
        'date': date.millisecondsSinceEpoch,
        'group_name': _clean(groupName),
        'quantity': quantity,
        'created_at': _now,
      });
      return (await load(campaignId, txn))!;
    });
  }

  Future<RosaryCampaign> updateEntry(RosaryEntry entry) {
    if (entry.quantity <= 0) throw ArgumentError.value(entry.quantity);
    return _db.transaction((txn) async {
      await txn.update(
        'rosary_entries',
        {
          'date': entry.date.millisecondsSinceEpoch,
          'group_name': _clean(entry.groupName),
          'quantity': entry.quantity,
        },
        where: 'id = ?',
        whereArgs: [entry.id],
      );
      return (await load(entry.campaignId, txn))!;
    });
  }

  Future<RosaryCampaign> deleteEntry(String campaignId, String entryId) =>
      _db.transaction((txn) async {
        await txn.delete(
          'rosary_entries',
          where: 'id = ?',
          whereArgs: [entryId],
        );
        return (await load(campaignId, txn))!;
      });

  Future<RosaryCampaign> update(
    String id, {
    String? title,
    String? Function()? intention,
    int? Function()? target,
    DateTime? startDate,
    CampaignStatus? status,
  }) async {
    await _db.update(
      'rosary_campaigns',
      {
        'title': ?title?.trim(),
        if (intention != null) 'intention': _clean(intention()),
        if (target != null) 'target': target(),
        'start_date': ?startDate?.millisecondsSinceEpoch,
        'status': ?status?.name,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    return (await load(id))!;
  }

  Future<void> delete(String id) =>
      _db.delete('rosary_campaigns', where: 'id = ?', whereArgs: [id]);
}

final rosaryRepositoryProvider = FutureProvider<RosaryRepository>(
  (ref) async =>
      RosaryRepository((await ref.watch(appDatabaseProvider.future)).db),
);
