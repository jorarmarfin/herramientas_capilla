import 'package:characters/characters.dart';
import 'package:unorm_dart/unorm_dart.dart' as unorm;

/// Límite inicial de grafemas (SPEC §5, regla 7).
const int kLetterCounterMaxGraphemes = 50000;

enum LetterSort { alphabetical, countDesc }

class LetterCountOptions {
  const LetterCountOptions({
    this.caseSensitive = false,
    this.unifyAccents = false,
    this.includeNumbers = false,
    this.includeSymbols = false,
  });

  /// `false` (predeterminado): agrupa mayúsculas y minúsculas bajo la
  /// mayúscula. `true`: las distingue.
  final bool caseSensitive;

  /// Á→A, É→E, Í→I, Ó→O, Ú→U, Ü→U. La Ñ nunca se unifica con la N.
  final bool unifyAccents;
  final bool includeNumbers;

  /// Signos de puntuación y símbolos. Los emojis son símbolos (categoría
  /// Unicode `So`), así que solo cuentan con esta opción activada.
  final bool includeSymbols;

  LetterCountOptions copyWith({
    bool? caseSensitive,
    bool? unifyAccents,
    bool? includeNumbers,
    bool? includeSymbols,
  }) => LetterCountOptions(
    caseSensitive: caseSensitive ?? this.caseSensitive,
    unifyAccents: unifyAccents ?? this.unifyAccents,
    includeNumbers: includeNumbers ?? this.includeNumbers,
    includeSymbols: includeSymbols ?? this.includeSymbols,
  );

  Map<String, Object> toJson() => {
    'caseSensitive': caseSensitive,
    'unifyAccents': unifyAccents,
    'includeNumbers': includeNumbers,
    'includeSymbols': includeSymbols,
  };

  factory LetterCountOptions.fromJson(Map<String, dynamic> json) =>
      LetterCountOptions(
        caseSensitive: json['caseSensitive'] == true,
        unifyAccents: json['unifyAccents'] == true,
        includeNumbers: json['includeNumbers'] == true,
        includeSymbols: json['includeSymbols'] == true,
      );

  @override
  bool operator ==(Object other) =>
      other is LetterCountOptions &&
      other.caseSensitive == caseSensitive &&
      other.unifyAccents == unifyAccents &&
      other.includeNumbers == includeNumbers &&
      other.includeSymbols == includeSymbols;

  @override
  int get hashCode =>
      Object.hash(caseSensitive, unifyAccents, includeNumbers, includeSymbols);
}

class LetterCountResult {
  const LetterCountResult({
    required this.counts,
    required this.total,
    required this.graphemeCount,
    this.exceedsLimit = false,
  });

  static const empty = LetterCountResult(
    counts: {},
    total: 0,
    graphemeCount: 0,
  );

  /// Carácter (grafema normalizado) → piezas.
  final Map<String, int> counts;

  /// Suma de frecuencias.
  final int total;

  /// Grafemas del texto de entrada (incluye espacios).
  final int graphemeCount;

  /// El texto supera [kLetterCounterMaxGraphemes]: no se contó.
  final bool exceedsLimit;

  int get distinct => counts.length;
  bool get isEmpty => counts.isEmpty;

  List<MapEntry<String, int>> sorted(LetterSort sort) {
    final entries = counts.entries.toList();
    int alpha(MapEntry<String, int> a, MapEntry<String, int> b) =>
        _compareCharacters(a.key, b.key);
    switch (sort) {
      case LetterSort.alphabetical:
        entries.sort(alpha);
      case LetterSort.countDesc:
        entries.sort((a, b) {
          final byCount = b.value.compareTo(a.value);
          return byCount != 0 ? byCount : alpha(a, b);
        });
    }
    return entries;
  }

  /// Texto para copiar al portapapeles.
  String summary(LetterSort sort) {
    final lines = sorted(sort).map((e) => '${e.key}: ${e.value}');
    return [
      'Contador de letras',
      'Total: $total ${total == 1 ? 'pieza' : 'piezas'} · '
          '$distinct ${distinct == 1 ? 'carácter distinto' : 'caracteres distintos'}',
      '',
      ...lines,
    ].join('\n');
  }
}

final _letter = RegExp(r'^\p{L}', unicode: true);
final _digit = RegExp(r'^\p{Nd}$', unicode: true);
final _symbol = RegExp(r'^[\p{P}\p{S}]', unicode: true);
// El analizador no reconoce esta propiedad, pero la VM de Dart sí (probado).
final _emojiOrPictographic = RegExp(
  // ignore: valid_regexps
  r'\p{Extended_Pictographic}',
  unicode: true,
);
final _whitespace = RegExp(r'^\s+$', unicode: true);

const _accentMap = {
  'Á': 'A', 'É': 'E', 'Í': 'I', 'Ó': 'O', 'Ú': 'U', 'Ü': 'U', //
  'á': 'a', 'é': 'e', 'í': 'i', 'ó': 'o', 'ú': 'u', 'ü': 'u',
};

/// Orden alfabético español aproximado: letra base, luego variantes;
/// la Ñ va después de la N.
int _compareCharacters(String a, String b) {
  String base(String s) {
    final upper = s.toUpperCase();
    final mapped = _accentMap[upper] ?? upper;
    return mapped == 'Ñ' ? 'N\u{10FFFF}' : mapped;
  }

  final byBase = base(a).compareTo(base(b));
  if (byBase != 0) return byBase;
  return a.compareTo(b);
}

enum _Kind { letter, digit, symbol, ignored }

_Kind _classify(String grapheme) {
  if (_whitespace.hasMatch(grapheme)) return _Kind.ignored;
  if (_letter.hasMatch(grapheme)) return _Kind.letter;
  if (_digit.hasMatch(grapheme)) return _Kind.digit;
  if (_symbol.hasMatch(grapheme) || _emojiOrPictographic.hasMatch(grapheme)) {
    return _Kind.symbol;
  }
  return _Kind.ignored;
}

String _letterKey(String grapheme, LetterCountOptions options) {
  var key = grapheme;
  if (options.unifyAccents) key = _accentMap[key] ?? key;
  if (!options.caseSensitive) {
    final upper = key.toUpperCase();
    // Evita que «ß» → «SS» cambie la cantidad de piezas.
    if (upper.characters.length == 1) key = upper;
  }
  return key;
}

/// Cuenta piezas por carácter (SPEC §5): normaliza a NFC, segmenta por
/// grafemas, ignora espacios y aplica las opciones de agrupación y filtros.
LetterCountResult countLetters(String text, LetterCountOptions options) {
  if (text.isEmpty) return LetterCountResult.empty;
  final graphemes = unorm.nfc(text).characters;
  final graphemeCount = graphemes.length;
  if (graphemeCount > kLetterCounterMaxGraphemes) {
    return LetterCountResult(
      counts: const {},
      total: 0,
      graphemeCount: graphemeCount,
      exceedsLimit: true,
    );
  }

  final counts = <String, int>{};
  var total = 0;
  for (final g in graphemes) {
    final String key;
    switch (_classify(g)) {
      case _Kind.letter:
        key = _letterKey(g, options);
      case _Kind.digit:
        if (!options.includeNumbers) continue;
        key = g;
      case _Kind.symbol:
        if (!options.includeSymbols) continue;
        key = g;
      case _Kind.ignored:
        continue;
    }
    counts[key] = (counts[key] ?? 0) + 1;
    total++;
  }
  return LetterCountResult(
    counts: Map.unmodifiable(counts),
    total: total,
    graphemeCount: graphemeCount,
  );
}
