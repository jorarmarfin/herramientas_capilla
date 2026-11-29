import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

/// Comparte [text] por WhatsApp. Intenta abrir la app directamente; si no
/// está instalada o no se puede abrir, muestra la hoja de compartir del
/// sistema (que también incluye WhatsApp, Telegram, correo, etc.).
///
/// No requiere permiso INTERNET: solo abre otra aplicación.
Future<void> shareViaWhatsApp(String text, {String? subject}) async {
  final encoded = Uri.encodeComponent(text);
  for (final uri in [
    Uri.parse('whatsapp://send?text=$encoded'),
    Uri.parse('https://wa.me/?text=$encoded'),
  ]) {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Sin app que lo abra: probar la siguiente opción.
    }
  }
  await shareText(text, subject: subject);
}

/// Hoja de compartir del sistema.
Future<void> shareText(String text, {String? subject}) =>
    SharePlus.instance.share(ShareParams(text: text, subject: subject));

/// Escribe [content] en un archivo temporal [fileName] y abre la hoja de
/// compartir del sistema con ese archivo (WhatsApp, correo, Drive,
/// Calendar…). No requiere permisos de almacenamiento ni INTERNET.
Future<void> shareTextFile({
  required String fileName,
  required String content,
  required String mimeType,
  String? subject,
  String? text,
}) => shareBytesFile(
  fileName: fileName,
  bytes: utf8.encode(content),
  mimeType: mimeType,
  subject: subject,
  text: text,
);

/// Igual que [shareTextFile] pero con bytes (p. ej. un .xlsx).
Future<void> shareBytesFile({
  required String fileName,
  required List<int> bytes,
  required String mimeType,
  String? subject,
  String? text,
}) async {
  final dir = await getTemporaryDirectory();
  final file = File(p.join(dir.path, fileName));
  await file.writeAsBytes(bytes, flush: true);
  await SharePlus.instance.share(
    ShareParams(
      files: [XFile(file.path, mimeType: mimeType)],
      subject: subject,
      text: text,
    ),
  );
}
