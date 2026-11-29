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
