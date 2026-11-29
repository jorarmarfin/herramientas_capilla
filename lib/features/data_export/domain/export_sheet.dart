/// Modelo neutro de una hoja exportable (independiente del formato).
library;

/// Tipo de una columna: define cómo se escribe cada celda.
enum ColumnKind {
  text,
  integer,

  /// Céntimos (int) → número con 2 decimales en soles.
  money,

  /// Solo fecha.
  date,

  /// Fecha y hora.
  dateTime,

  /// Sí / No.
  boolean,
}

class ExportColumn {
  const ExportColumn(this.title, [this.kind = ColumnKind.text]);
  final String title;
  final ColumnKind kind;
}

/// Una hoja: columnas y filas. Cada celda es `null` (vacía) o un valor del
/// tipo de su columna: `String`, `int` (entero o céntimos), `DateTime` o
/// `bool`.
class ExportSheet {
  const ExportSheet({
    required this.name,
    required this.columns,
    required this.rows,
  });

  final String name;
  final List<ExportColumn> columns;
  final List<List<Object?>> rows;

  bool get isEmpty => rows.isEmpty;
}
