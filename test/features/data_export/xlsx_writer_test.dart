import 'dart:convert';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/data_export/domain/export_sheet.dart';
import 'package:herramientas_capilla/features/data_export/domain/xlsx_writer.dart';
import 'package:xml/xml.dart';

Map<String, String> unzip(List<int> bytes) {
  final archive = ZipDecoder().decodeBytes(bytes);
  return {
    for (final f in archive.files)
      if (f.isFile) f.name: utf8.decode(f.content as List<int>),
  };
}

void main() {
  test('letras de columna', () {
    expect(columnLetter(0), 'A');
    expect(columnLetter(25), 'Z');
    expect(columnLetter(26), 'AA');
    expect(columnLetter(701), 'ZZ');
    expect(columnLetter(702), 'AAA');
  });

  test('fecha serial de Excel', () {
    expect(excelSerial(DateTime(2024, 1, 1)), 45292);
    expect(excelSerial(DateTime(1900, 3, 1)), 61);
    expect(excelSerial(DateTime(2024, 1, 1, 18)), 45292.75);
  });

  test('nombres de hoja válidos y únicos', () {
    expect(
      uniqueSheetNames([
        'Sorteos',
        'sorteos',
        'A/B:C*?[x]',
        '',
        'x' * 40,
        'x' * 40,
      ]),
      [
        'Sorteos',
        'sorteos (2)',
        'A B C   x',
        'Hoja',
        'x' * 31,
        '${'x' * 27} (2)',
      ],
    );
  });

  test('genera un .xlsx con XML bien formado, tipos y estilos', () {
    final bytes = buildXlsx([
      const ExportSheet(
        name: 'Colectas',
        columns: [
          ExportColumn('Colecta'),
          ExportColumn('Fecha', ColumnKind.date),
          ExportColumn('Cantidad', ColumnKind.integer),
          ExportColumn('Subtotal', ColumnKind.money),
          ExportColumn('Cerrada', ColumnKind.boolean),
          ExportColumn('Hora', ColumnKind.dateTime),
        ],
        rows: [],
      ),
      ExportSheet(
        name: 'Datos <&> "raros"',
        columns: const [
          ExportColumn('Texto'),
          ExportColumn('Monto', ColumnKind.money),
        ],
        rows: [
          ['Misa & kermés <niños> "Ñandú"\u0001', 4150],
          [null, -5],
          ['solo texto'],
        ],
      ),
    ]);
    // Firma de zip.
    expect(bytes.sublist(0, 2), [0x50, 0x4B]);
    final files = unzip(bytes);
    expect(
      files.keys,
      containsAll([
        '[Content_Types].xml',
        '_rels/.rels',
        'xl/workbook.xml',
        'xl/_rels/workbook.xml.rels',
        'xl/styles.xml',
        'xl/worksheets/sheet1.xml',
        'xl/worksheets/sheet2.xml',
      ]),
    );
    for (final xml in files.values) {
      XmlDocument.parse(xml); // lanza si no está bien formado
    }
    final wb = files['xl/workbook.xml']!;
    expect(wb, contains('name="Colectas"'));
    expect(wb, contains('name="Datos &lt;&amp;&gt; &quot;raros&quot;"'));

    final s2 = XmlDocument.parse(files['xl/worksheets/sheet2.xml']!);
    final cells = s2.findAllElements('c').toList();
    String? valueOf(String ref) {
      final c = cells.firstWhere((c) => c.getAttribute('r') == ref);
      return (c.getElement('v') ?? c.findAllElements('t').first).innerText;
    }

    expect(valueOf('A1'), 'Texto');
    expect(valueOf('A2'), 'Misa & kermés <niños> "Ñandú"'); // sin control
    expect(valueOf('B2'), '41.50');
    expect(valueOf('B3'), '-0.05');
    // Celda nula = no se escribe.
    expect(cells.any((c) => c.getAttribute('r') == 'A3'), isFalse);
    // Encabezado inmovilizado y autofiltro.
    expect(files['xl/worksheets/sheet2.xml'], contains('state="frozen"'));
    expect(
      files['xl/worksheets/sheet2.xml'],
      contains('<autoFilter ref="A1:B4"/>'),
    );
    // Hoja vacía: sin autofiltro.
    expect(files['xl/worksheets/sheet1.xml'], isNot(contains('autoFilter')));
  });

  test('fecha, entero, booleano y fecha-hora', () {
    final files = unzip(
      buildXlsx([
        ExportSheet(
          name: 'T',
          columns: const [
            ExportColumn('F', ColumnKind.date),
            ExportColumn('N', ColumnKind.integer),
            ExportColumn('B', ColumnKind.boolean),
            ExportColumn('H', ColumnKind.dateTime),
          ],
          rows: [
            [DateTime(2024, 1, 1, 15), 7, true, DateTime(2024, 1, 1, 18)],
          ],
        ),
      ]),
    );
    final xml = files['xl/worksheets/sheet1.xml']!;
    expect(xml, contains('<c r="A2" s="2"><v>45292</v></c>'));
    expect(xml, contains('<c r="B2" s="5"><v>7</v></c>'));
    expect(xml, contains('<t xml:space="preserve">Sí</t>'));
    expect(xml, contains('<c r="D2" s="3"><v>45292.75</v></c>'));
  });
}
