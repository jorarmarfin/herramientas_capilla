import 'package:flutter_test/flutter_test.dart';
import 'package:herramientas_capilla/features/letter_counter/domain/letter_counter.dart';

void main() {
  const defaults = LetterCountOptions();

  test('L01: «El Salmo» → 7 piezas, 6 distintas, L=2', () {
    final r = countLetters('El Salmo', defaults);
    expect(r.total, 7);
    expect(r.distinct, 6);
    expect(r.counts, {'A': 1, 'E': 1, 'L': 2, 'M': 1, 'O': 1, 'S': 1});
  });

  test('L02: «Aa» con y sin agrupación', () {
    expect(countLetters('Aa', defaults).counts, {'A': 2});
    expect(
      countLetters('Aa', const LetterCountOptions(caseSensitive: true)).counts,
      {'A': 1, 'a': 1},
    );
  });

  test('L03: Á precompuesta y A + tilde combinante son la misma letra', () {
    final r = countLetters('Á Á', defaults);
    expect(r.counts, {'Á': 2});
    expect(r.total, 2);
  });

  test('L04: «Ñ N Á A» unificando tildes', () {
    final r = countLetters(
      'Ñ N Á A',
      const LetterCountOptions(unifyAccents: true),
    );
    expect(r.counts, {'Ñ': 1, 'N': 1, 'A': 2});
  });

  test('Ejemplo SPEC: «Mamá, año 2026!»', () {
    final r = countLetters('Mamá, año 2026!', defaults);
    expect(r.counts, {'M': 2, 'A': 2, 'Á': 1, 'Ñ': 1, 'O': 1});
    expect(r.total, 7);
    final u = countLetters(
      'Mamá, año 2026!',
      const LetterCountOptions(unifyAccents: true),
    );
    expect(u.counts, {'A': 3, 'M': 2, 'Ñ': 1, 'O': 1});
    expect(u.total, 7);
  });

  test(
    'L05: espacios nunca cuentan; números, signos y emojis según filtros',
    () {
      const text = 'a 1\t,\n😀 b';
      expect(countLetters(text, defaults).counts, {'A': 1, 'B': 1});
      expect(
        countLetters(
          text,
          const LetterCountOptions(includeNumbers: true),
        ).counts,
        {'A': 1, 'B': 1, '1': 1},
      );
      final all = countLetters(
        text,
        const LetterCountOptions(includeNumbers: true, includeSymbols: true),
      );
      expect(all.counts, {'A': 1, 'B': 1, '1': 1, ',': 1, '😀': 1});
      expect(all.total, 5);
    },
  );

  test('emoji compuesto (familia/ZWJ) es un solo grafema', () {
    final r = countLetters(
      '👨‍👩‍👧',
      const LetterCountOptions(includeSymbols: true),
    );
    expect(r.total, 1);
  });

  test('L06: texto vacío o solo espacios → sin resultados ni excepciones', () {
    expect(countLetters('', defaults).isEmpty, isTrue);
    expect(countLetters('   \n\t', defaults).total, 0);
    expect(countLetters('123 !!', defaults).isEmpty, isTrue);
  });

  test('ß no se convierte en SS (no cambia piezas)', () {
    expect(countLetters('ß', defaults).total, 1);
  });

  test('supera el límite: informa sin truncar', () {
    final r = countLetters('a' * (kLetterCounterMaxGraphemes + 1), defaults);
    expect(r.exceedsLimit, isTrue);
    expect(r.counts, isEmpty);
    expect(r.graphemeCount, kLetterCounterMaxGraphemes + 1);
  });

  test('orden alfabético (Ñ tras N) y por cantidad', () {
    final r = countLetters('ooo ñ n a', defaults);
    expect(r.sorted(LetterSort.alphabetical).map((e) => e.key), [
      'A',
      'N',
      'Ñ',
      'O',
    ]);
    expect(r.sorted(LetterSort.countDesc).first.key, 'O');
  });

  test('resumen copiable', () {
    final s = countLetters(
      'El Salmo',
      defaults,
    ).summary(LetterSort.alphabetical);
    expect(s, contains('Total: 7 piezas'));
    expect(s, contains('L: 2'));
  });
}
