import 'dart:convert';

import 'package:sqflite/sqflite.dart';

/// Resultado de leer un documento JSON persistido.
sealed class DocumentLoad<T> {
  const DocumentLoad();
}

class DocumentMissing<T> extends DocumentLoad<T> {
  const DocumentMissing();
}

class DocumentLoaded<T> extends DocumentLoad<T> {
  const DocumentLoaded(this.value);
  final T value;
}

/// Documento ilegible (JSON corrupto o versión desconocida). Nunca se borra
/// solo: la UI avisa y permite restablecerlo explícitamente (SPEC §9).
class DocumentCorrupt<T> extends DocumentLoad<T> {
  const DocumentCorrupt(this.id, this.error);
  final String id;
  final Object error;
}

/// Tabla `id → json` propia de un módulo, para agregados que se guardan
/// como una unidad (sesión de sorteo, plan de turnos, etc.). Cada escritura
/// es una sola sentencia y, por tanto, atómica.
class JsonDocumentStore<T> {
  JsonDocumentStore({
    required this.db,
    required this.table,
    required this.decode,
    required this.encode,
  });

  final DatabaseExecutor db;
  final String table;
  final T Function(Map<String, dynamic> json) decode;
  final Map<String, dynamic> Function(T value) encode;

  static String createTableSql(String table) =>
      '''
      CREATE TABLE $table (
        id TEXT PRIMARY KEY,
        json TEXT NOT NULL,
        updated_at INTEGER NOT NULL
      )''';

  DocumentLoad<T> _decodeRow(Map<String, Object?> row) {
    final id = row['id'] as String;
    try {
      final map = jsonDecode(row['json'] as String);
      if (map is! Map<String, dynamic>) {
        throw const FormatException('El documento no es un objeto JSON');
      }
      return DocumentLoaded(decode(map));
    } catch (e) {
      return DocumentCorrupt(id, e);
    }
  }

  Future<DocumentLoad<T>> load(String id) async {
    final rows = await db.query(table, where: 'id = ?', whereArgs: [id]);
    if (rows.isEmpty) return const DocumentMissing();
    return _decodeRow(rows.first);
  }

  /// Todos los documentos, más recientes primero.
  Future<List<DocumentLoad<T>>> loadAll() async {
    final rows = await db.query(table, orderBy: 'updated_at DESC');
    return rows.map(_decodeRow).toList();
  }

  Future<void> save(String id, T value, {DateTime? now}) async {
    await db.insert(table, {
      'id': id,
      'json': jsonEncode(encode(value)),
      'updated_at': (now ?? DateTime.now()).millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  Future<void> delete(String id) async {
    await db.delete(table, where: 'id = ?', whereArgs: [id]);
  }

  /// Escribe texto crudo (solo para pruebas de corrupción).
  Future<void> saveRaw(String id, String raw) async {
    await db.insert(table, {
      'id': id,
      'json': raw,
      'updated_at': DateTime.now().millisecondsSinceEpoch,
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }
}

/// Lanza [FormatException] si la versión del documento no es soportada.
void checkDocumentVersion(Map<String, dynamic> json, int supported) {
  final v = json['v'];
  if (v is! int || v < 1 || v > supported) {
    throw FormatException('Versión de datos desconocida: $v');
  }
}
