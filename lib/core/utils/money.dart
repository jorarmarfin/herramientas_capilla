/// Aritmética monetaria en céntimos (PEN). Nunca usar `double` para montos.
library;

/// `4150` → `S/ 41.50`. Negativos con signo: `-S/ 1.00`.
String formatCents(int cents) {
  final negative = cents < 0;
  final abs = cents.abs();
  final soles = abs ~/ 100;
  final cent = (abs % 100).toString().padLeft(2, '0');
  final grouped = _groupThousands(soles);
  return '${negative ? '-' : ''}S/ $grouped.$cent';
}

/// Solo el número: `4150` → `41.50`.
String formatCentsPlain(int cents) {
  final abs = cents.abs();
  return '${cents < 0 ? '-' : ''}${abs ~/ 100}.${(abs % 100).toString().padLeft(2, '0')}';
}

String _groupThousands(int value) {
  final s = value.toString();
  final buffer = StringBuffer();
  for (var i = 0; i < s.length; i++) {
    if (i > 0 && (s.length - i) % 3 == 0) buffer.write(' ');
    buffer.write(s[i]);
  }
  return buffer.toString();
}

final _moneyPattern = RegExp(r'^(\d{1,9})(?:[.,](\d{1,2}))?$');

/// Convierte un monto escrito por el usuario a céntimos.
///
/// Acepta coma o punto como separador decimal y máximo dos decimales.
/// Rechaza separadores de miles, signos y montos negativos: devuelve `null`.
/// Ejemplos: `41.5` → 4150, `0,05` → 5, `10` → 1000, `1.000,50` → null.
int? parseMoneyToCents(String input) {
  final text = input.trim().replaceFirst(RegExp(r'^S/\s*'), '');
  final match = _moneyPattern.firstMatch(text);
  if (match == null) return null;
  final whole = int.parse(match.group(1)!);
  final frac = match.group(2);
  final cents = frac == null
      ? 0
      : int.parse(frac.length == 1 ? '${frac}0' : frac);
  return whole * 100 + cents;
}

/// Reparte [totalCents] entre [parts] usando cociente y resto: los primeros
/// reciben un céntimo adicional hasta agotar el resto.
List<int> splitCentsEvenly(int totalCents, int parts) {
  if (parts <= 0) throw ArgumentError.value(parts, 'parts', 'debe ser > 0');
  if (totalCents < 0) throw ArgumentError.value(totalCents, 'totalCents');
  final base = totalCents ~/ parts;
  final rest = totalCents % parts;
  return [for (var i = 0; i < parts; i++) base + (i < rest ? 1 : 0)];
}
