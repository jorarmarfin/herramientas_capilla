import 'dart:typed_data';

import 'package:archive/archive.dart';

import 'export_sheet.dart';

/// Escritor mínimo de Excel (.xlsx / Office Open XML) en Dart puro.
///
/// Un .xlsx es un zip con XML. Se escribe a mano para no depender de una
/// librería que choca con las versiones de `archive` del proyecto. Incluye:
/// encabezado en negrita con fondo, fila de encabezado inmovilizada,
/// autofiltro, anchos de columna, fechas reales de Excel y montos con 2
/// decimales. Los textos van como `inlineStr` (sin tabla compartida).
Uint8List buildXlsx(List<ExportSheet> sheets) {
  if (sheets.isEmpty) throw ArgumentError('Sin hojas');
  final names = uniqueSheetNames(sheets.map((s) => s.name).toList());
  final archive = Archive()
    ..add(ArchiveFile.string('[Content_Types].xml', _contentTypes(sheets)))
    ..add(ArchiveFile.string('_rels/.rels', _rootRels))
    ..add(ArchiveFile.string('docProps/app.xml', _appXml))
    ..add(ArchiveFile.string('xl/workbook.xml', _workbook(sheets, names)))
    ..add(
      ArchiveFile.string('xl/_rels/workbook.xml.rels', _workbookRels(sheets)),
    )
    ..add(ArchiveFile.string('xl/styles.xml', _styles));
  for (var i = 0; i < sheets.length; i++) {
    archive.add(
      ArchiveFile.string('xl/worksheets/sheet${i + 1}.xml', _sheet(sheets[i])),
    );
  }
  return ZipEncoder().encodeBytes(archive);
}

// ---------------------------------------------------------------------------
// Utilidades (públicas para pruebas)
// ---------------------------------------------------------------------------

/// `0` → `A`, `25` → `Z`, `26` → `AA`.
String columnLetter(int index) {
  var n = index + 1;
  final chars = <int>[];
  while (n > 0) {
    final rem = (n - 1) % 26;
    chars.insert(0, 65 + rem);
    n = (n - 1) ~/ 26;
  }
  return String.fromCharCodes(chars);
}

/// Número de serie de Excel (días desde 1899-12-30, con fracción de día).
double excelSerial(DateTime d) {
  final day = DateTime.utc(d.year, d.month, d.day);
  final days = day.difference(DateTime.utc(1899, 12, 30)).inDays;
  final seconds = d.hour * 3600 + d.minute * 60 + d.second;
  return days + seconds / 86400;
}

/// Escapa XML y quita caracteres de control no válidos en XML 1.0.
String xmlEscape(String s) {
  final clean = s.replaceAll(RegExp(r'[\x00-\x08\x0B\x0C\x0E-\x1F￾￿]'), '');
  return clean
      .replaceAll('&', '&amp;')
      .replaceAll('<', '&lt;')
      .replaceAll('>', '&gt;')
      .replaceAll('"', '&quot;');
}

/// Nombres de hoja válidos para Excel: sin `[]:*?/\`, máx. 31 caracteres,
/// no vacíos y sin repetir (sin distinguir mayúsculas).
List<String> uniqueSheetNames(List<String> raw) {
  final used = <String>{};
  final out = <String>[];
  for (final name in raw) {
    var base = name.replaceAll(RegExp(r'[\[\]:*?/\\]'), ' ').trim();
    base = base.replaceAll(RegExp(r"^'+|'+$"), '');
    if (base.isEmpty) base = 'Hoja';
    if (base.length > 31) base = base.substring(0, 31);
    var candidate = base;
    var n = 2;
    while (used.contains(candidate.toLowerCase())) {
      final suffix = ' ($n)';
      candidate =
          '${base.substring(0, (31 - suffix.length).clamp(0, base.length))}'
          '$suffix';
      n++;
    }
    used.add(candidate.toLowerCase());
    out.add(candidate);
  }
  return out;
}

// ---------------------------------------------------------------------------
// Partes del paquete
// ---------------------------------------------------------------------------

const _xmlHeader = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?>\n';

String _contentTypes(List<ExportSheet> sheets) =>
    '$_xmlHeader<Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types">'
    '<Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/>'
    '<Default Extension="xml" ContentType="application/xml"/>'
    '<Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/>'
    '<Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/>'
    '<Override PartName="/docProps/app.xml" ContentType="application/vnd.openxmlformats-officedocument.extended-properties+xml"/>'
    '${[for (var i = 1; i <= sheets.length; i++) '<Override PartName="/xl/worksheets/sheet$i.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/>'].join()}'
    '</Types>';

const _rootRels =
    '$_xmlHeader<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
    '<Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/>'
    '<Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/extended-properties" Target="docProps/app.xml"/>'
    '</Relationships>';

const _appXml =
    '$_xmlHeader<Properties xmlns="http://schemas.openxmlformats.org/officeDocument/2006/extended-properties">'
    '<Application>Herramientas Capilla</Application></Properties>';

String _workbook(List<ExportSheet> sheets, List<String> names) {
  final sheetTags = StringBuffer();
  final defined = StringBuffer();
  for (var i = 0; i < sheets.length; i++) {
    sheetTags.write(
      '<sheet name="${xmlEscape(names[i])}" sheetId="${i + 1}" r:id="rId${i + 1}"/>',
    );
    final ref = _filterRef(sheets[i]);
    if (ref != null) {
      final quoted = "'${names[i].replaceAll("'", "''")}'";
      defined.write(
        '<definedName name="_xlnm._FilterDatabase" localSheetId="$i" hidden="1">'
        '${xmlEscape('$quoted!${_absolute(ref)}')}</definedName>',
      );
    }
  }
  return '$_xmlHeader<workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" '
      'xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">'
      '<sheets>$sheetTags</sheets>'
      '${defined.isEmpty ? '' : '<definedNames>$defined</definedNames>'}'
      '</workbook>';
}

String _workbookRels(List<ExportSheet> sheets) {
  final n = sheets.length;
  return '$_xmlHeader<Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships">'
      '${[for (var i = 1; i <= n; i++) '<Relationship Id="rId$i" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet$i.xml"/>'].join()}'
      '<Relationship Id="rId${n + 1}" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/>'
      '</Relationships>';
}

/// Estilos (índice en cellXfs):
/// 0 normal · 1 encabezado · 2 fecha · 3 fecha y hora · 4 soles · 5 entero.
const _sHeader = 1, _sDate = 2, _sDateTime = 3, _sMoney = 4, _sInt = 5;

const _styles =
    '$_xmlHeader<styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<numFmts count="3">'
    '<numFmt numFmtId="164" formatCode="dd/mm/yyyy"/>'
    '<numFmt numFmtId="165" formatCode="dd/mm/yyyy hh:mm"/>'
    '<numFmt numFmtId="166" formatCode="&quot;S/&quot; #,##0.00"/>'
    '</numFmts>'
    '<fonts count="2">'
    '<font><sz val="11"/><name val="Calibri"/><family val="2"/></font>'
    '<font><b/><sz val="11"/><color rgb="FFFFFFFF"/><name val="Calibri"/><family val="2"/></font>'
    '</fonts>'
    '<fills count="3">'
    '<fill><patternFill patternType="none"/></fill>'
    '<fill><patternFill patternType="gray125"/></fill>'
    '<fill><patternFill patternType="solid"><fgColor rgb="FF0D3B66"/><bgColor indexed="64"/></patternFill></fill>'
    '</fills>'
    '<borders count="1"><border><left/><right/><top/><bottom/><diagonal/></border></borders>'
    '<cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs>'
    '<cellXfs count="6">'
    '<xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/>'
    '<xf numFmtId="0" fontId="1" fillId="2" borderId="0" xfId="0" applyFont="1" applyFill="1"/>'
    '<xf numFmtId="164" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="165" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="166" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '<xf numFmtId="1" fontId="0" fillId="0" borderId="0" xfId="0" applyNumberFormat="1"/>'
    '</cellXfs>'
    '<cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles>'
    '</styleSheet>';

String? _filterRef(ExportSheet s) {
  if (s.columns.isEmpty || s.rows.isEmpty) return null;
  return 'A1:${columnLetter(s.columns.length - 1)}${s.rows.length + 1}';
}

String _absolute(String ref) => ref
    .split(':')
    .map((c) {
      final m = RegExp(r'^([A-Z]+)(\d+)$').firstMatch(c)!;
      return '\$${m[1]}\$${m[2]}';
    })
    .join(':');

String _sheet(ExportSheet s) {
  final widths = _columnWidths(s);
  final out = StringBuffer(
    '$_xmlHeader<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main">'
    '<sheetViews><sheetView workbookViewId="0">'
    '<pane ySplit="1" topLeftCell="A2" activePane="bottomLeft" state="frozen"/>'
    '</sheetView></sheetViews>'
    '<sheetFormatPr defaultRowHeight="15"/>',
  );
  if (s.columns.isNotEmpty) {
    out.write('<cols>');
    for (var c = 0; c < s.columns.length; c++) {
      out.write(
        '<col min="${c + 1}" max="${c + 1}" width="${widths[c]}" customWidth="1"/>',
      );
    }
    out.write('</cols>');
  }
  out.write('<sheetData>');
  // Encabezado.
  out.write('<row r="1">');
  for (var c = 0; c < s.columns.length; c++) {
    out.write(_text('${columnLetter(c)}1', s.columns[c].title, _sHeader));
  }
  out.write('</row>');
  for (var r = 0; r < s.rows.length; r++) {
    final rowNum = r + 2;
    out.write('<row r="$rowNum">');
    final row = s.rows[r];
    for (var c = 0; c < s.columns.length; c++) {
      final value = c < row.length ? row[c] : null;
      if (value == null) continue;
      out.write(_cell('${columnLetter(c)}$rowNum', value, s.columns[c].kind));
    }
    out.write('</row>');
  }
  out.write('</sheetData>');
  final ref = _filterRef(s);
  if (ref != null) out.write('<autoFilter ref="$ref"/>');
  out.write(
    '<pageMargins left="0.7" right="0.7" top="0.75" bottom="0.75" header="0.3" footer="0.3"/>'
    '</worksheet>',
  );
  return out.toString();
}

String _text(String ref, String value, [int style = 0]) =>
    '<c r="$ref" t="inlineStr"${style == 0 ? '' : ' s="$style"'}>'
    '<is><t xml:space="preserve">${xmlEscape(value)}</t></is></c>';

String _number(String ref, num value, int style) =>
    '<c r="$ref"${style == 0 ? '' : ' s="$style"'}><v>$value</v></c>';

String _cell(String ref, Object value, ColumnKind kind) {
  switch (kind) {
    case ColumnKind.integer when value is int:
      return _number(ref, value, _sInt);
    case ColumnKind.money when value is int:
      // Céntimos → soles exactos (división decimal solo al escribir).
      final sign = value < 0 ? '-' : '';
      final abs = value.abs();
      final v = '$sign${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
      return '<c r="$ref" s="$_sMoney"><v>$v</v></c>';
    case ColumnKind.date when value is DateTime:
      return _number(ref, excelSerial(value).floor(), _sDate);
    case ColumnKind.dateTime when value is DateTime:
      return _number(
        ref,
        double.parse(excelSerial(value).toStringAsFixed(8)),
        _sDateTime,
      );
    case ColumnKind.boolean when value is bool:
      return _text(ref, value ? 'Sí' : 'No');
    default:
      return _text(ref, value.toString());
  }
}

/// Ancho aproximado por contenido (en caracteres), entre 8 y 50.
List<double> _columnWidths(ExportSheet s) {
  return [
    for (var c = 0; c < s.columns.length; c++)
      () {
        var max = s.columns[c].title.length;
        final kind = s.columns[c].kind;
        if (kind == ColumnKind.date) max = max < 11 ? 11 : max;
        if (kind == ColumnKind.dateTime) max = max < 17 ? 17 : max;
        if (kind == ColumnKind.money) max = max < 12 ? 12 : max;
        for (final row in s.rows.take(500)) {
          final v = c < row.length ? row[c] : null;
          if (v is String && v.length > max) max = v.length;
        }
        return (max.clamp(6, 48) + 2).toDouble();
      }(),
  ];
}
