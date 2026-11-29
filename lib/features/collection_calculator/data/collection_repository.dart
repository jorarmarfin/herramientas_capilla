import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:sqflite/sqflite.dart';

import '../../../core/providers/storage_providers.dart';
import '../../../core/storage/preferences_store.dart';
import '../../../core/utils/ids.dart';
import '../domain/collection.dart';

Future<void> createCollectionSchema(DatabaseExecutor db) async {
  await db.execute('''
    CREATE TABLE collection_sessions (
      id TEXT PRIMARY KEY,
      title TEXT NOT NULL,
      date INTEGER NOT NULL,
      status TEXT NOT NULL,
      transfer_cents INTEGER NOT NULL DEFAULT 0 CHECK (transfer_cents >= 0),
      created_at INTEGER NOT NULL,
      updated_at INTEGER NOT NULL
    )''');
  await db.execute('''
    CREATE TABLE collection_counts (
      session_id TEXT NOT NULL
        REFERENCES collection_sessions(id) ON DELETE CASCADE,
      denomination_cents INTEGER NOT NULL CHECK (denomination_cents > 0),
      kind TEXT NOT NULL,
      quantity INTEGER NOT NULL CHECK (quantity >= 0),
      PRIMARY KEY (session_id, denomination_cents, kind)
    )''');
}

class CollectionRepository {
  CollectionRepository(this._db);
  final Database _db;

  int get _now => DateTime.now().millisecondsSinceEpoch;

  Future<String> create(String title, DateTime date) async {
    final id = newId();
    await _db.insert('collection_sessions', {
      'id': id,
      'title': title.trim(),
      'date': date.millisecondsSinceEpoch,
      'status': CollectionStatus.draft.name,
      'transfer_cents': 0,
      'created_at': _now,
      'updated_at': _now,
    });
    return id;
  }

  Future<List<CollectionSummary>> list() async {
    final rows = await _db.rawQuery('''
      SELECT s.id, s.title, s.date, s.status, s.transfer_cents,
             COALESCE(SUM(c.denomination_cents * c.quantity), 0) AS cash
      FROM collection_sessions s
      LEFT JOIN collection_counts c ON c.session_id = s.id
      GROUP BY s.id
      ORDER BY s.date DESC''');
    return [
      for (final r in rows)
        CollectionSummary(
          id: r['id'] as String,
          title: r['title'] as String,
          date: DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
          status: _status(r['status']),
          grandTotalCents: (r['cash'] as int) + (r['transfer_cents'] as int),
        ),
    ];
  }

  static CollectionStatus _status(Object? raw) => CollectionStatus.values
      .firstWhere((s) => s.name == raw, orElse: () => CollectionStatus.draft);

  Future<CollectionSession?> load(String id, [DatabaseExecutor? exec]) async {
    final db = exec ?? _db;
    final rows = await db.query(
      'collection_sessions',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) return null;
    final r = rows.first;
    final counts = await db.query(
      'collection_counts',
      where: 'session_id = ?',
      whereArgs: [id],
    );
    return CollectionSession(
      id: id,
      title: r['title'] as String,
      date: DateTime.fromMillisecondsSinceEpoch(r['date'] as int),
      status: _status(r['status']),
      transferCents: r['transfer_cents'] as int,
      counts: {
        for (final c in counts)
          Denomination(
            c['denomination_cents'] as int,
            DenominationKind.values.byName(c['kind'] as String),
          ): c['quantity'] as int,
      },
    );
  }

  /// Guarda la cantidad de una denominación en transacción.
  Future<CollectionSession> setQuantity(
    String id,
    Denomination d,
    int quantity,
  ) {
    if (quantity < 0 || quantity > kMaxQuantity) {
      throw ArgumentError.value(quantity, 'quantity');
    }
    return _db.transaction((txn) async {
      if (quantity == 0) {
        await txn.delete(
          'collection_counts',
          where: 'session_id = ? AND denomination_cents = ? AND kind = ?',
          whereArgs: [id, d.cents, d.kind.name],
        );
      } else {
        await txn.insert('collection_counts', {
          'session_id': id,
          'denomination_cents': d.cents,
          'kind': d.kind.name,
          'quantity': quantity,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await txn.update(
        'collection_sessions',
        {'updated_at': _now},
        where: 'id = ?',
        whereArgs: [id],
      );
      return (await load(id, txn))!;
    });
  }

  Future<CollectionSession> update(
    String id, {
    String? title,
    DateTime? date,
    CollectionStatus? status,
    int? transferCents,
  }) async {
    if (transferCents != null && transferCents < 0) {
      throw ArgumentError.value(transferCents, 'transferCents');
    }
    await _db.update(
      'collection_sessions',
      {
        'title': ?title?.trim(),
        'date': ?date?.millisecondsSinceEpoch,
        'status': ?status?.name,
        'transfer_cents': ?transferCents,
        'updated_at': _now,
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    return (await load(id))!;
  }

  Future<void> delete(String id) =>
      _db.delete('collection_sessions', where: 'id = ?', whereArgs: [id]);
}

/// Denominaciones adicionales configuradas (preferencias).
class DenominationConfig {
  DenominationConfig(this._prefs);
  final PreferencesStore _prefs;
  static const _key = 'collection.extra_denominations';

  Future<List<Denomination>> extras() async {
    final raw = await _prefs.getString(_key);
    if (raw == null) return const [];
    try {
      return (jsonDecode(raw) as List)
          .map((e) => Denomination.fromJson(e as Map<String, dynamic>))
          .where((d) => d.cents > 0)
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> saveExtras(List<Denomination> list) =>
      _prefs.setString(_key, jsonEncode(list.map((d) => d.toJson()).toList()));

  Future<List<Denomination>> all() async =>
      {...kDefaultDenominations, ...await extras()}.toList();
}

final collectionRepositoryProvider = FutureProvider<CollectionRepository>(
  (ref) async =>
      CollectionRepository((await ref.watch(appDatabaseProvider.future)).db),
);

final denominationConfigProvider = Provider<DenominationConfig>(
  (ref) => DenominationConfig(ref.watch(preferencesStoreProvider)),
);
