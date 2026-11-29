const _accents = {
  'á': 'a', 'à': 'a', 'ä': 'a', 'â': 'a', //
  'é': 'e', 'è': 'e', 'ë': 'e', 'ê': 'e',
  'í': 'i', 'ì': 'i', 'ï': 'i', 'î': 'i',
  'ó': 'o', 'ò': 'o', 'ö': 'o', 'ô': 'o',
  'ú': 'u', 'ù': 'u', 'ü': 'u', 'û': 'u',
};

/// Pliega texto para búsquedas: minúsculas, sin tildes, espacios recortados.
/// Solo para comparar/buscar; nunca para transformar datos del usuario.
/// La ñ se conserva distinta de la n.
String foldForSearch(String input) {
  final lower = input.trim().toLowerCase();
  final buffer = StringBuffer();
  for (final rune in lower.runes) {
    final ch = String.fromCharCode(rune);
    // Tilde combinante U+0300–U+036F (texto no normalizado): se descarta,
    // salvo la virgulilla U+0303 que forma la ñ.
    if (rune >= 0x300 && rune <= 0x36F && rune != 0x303) continue;
    buffer.write(_accents[ch] ?? ch);
  }
  return buffer.toString();
}

/// Nombres pegados, uno por línea; ignora líneas vacías.
List<String> parseNameLines(String text) => text
    .split(RegExp(r'\r?\n'))
    .map((l) => l.trim())
    .where((l) => l.isNotEmpty)
    .toList();
