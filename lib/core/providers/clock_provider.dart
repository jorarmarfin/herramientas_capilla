import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Reloj de pared inyectable (las pruebas lo sobrescriben).
final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);
