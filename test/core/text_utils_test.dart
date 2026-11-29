import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/core/utils/text_utils.dart';

void main() {
  test('foldForSearch ignora mayúsculas, tildes y espacios exteriores', () {
    expect(foldForSearch('  Cronómetro '), 'cronometro');
    expect(foldForSearch('ÁÉÍÓÚÜ'), 'aeiouu');
  });

  test('foldForSearch elimina tildes combinantes', () {
    expect(foldForSearch('Cronómétro'.replaceAll('ó', 'ó')), 'cronometro');
  });

  test('foldForSearch mantiene la ñ distinta de la n', () {
    expect(foldForSearch('Año'), 'año');
    expect(foldForSearch('Año'), 'año');
  });
}
