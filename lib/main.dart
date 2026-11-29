import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(
    ProviderScope(
      // Sin reintentos automáticos: los errores de almacenamiento se
      // muestran al usuario con opción de reintentar (SPEC §9).
      retry: (retryCount, error) => null,
      child: const HerramientasCapillaApp(),
    ),
  );
}
