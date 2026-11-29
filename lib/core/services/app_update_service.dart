import 'dart:io' show Platform;

import 'package:flutter/foundation.dart';
import 'package:in_app_update/in_app_update.dart';

/// Actualización desde Google Play apenas se publica una nueva versión.
///
/// - Solo Android y solo en builds release instaladas desde Play Store.
/// - Preferencia: actualización inmediata; si Play no la permite, flexible.
/// - Sin Play Store, sin conexión o instalación manual (APK): se ignora en
///   silencio; la app sigue funcionando offline.
class AppUpdateService {
  AppUpdateService({this.minInterval = const Duration(hours: 1)});

  final Duration minInterval;
  DateTime? _lastCheck;
  bool _running = false;

  bool get _supported => !kIsWeb && Platform.isAndroid && kReleaseMode;

  Future<void> check({bool force = false}) async {
    if (!_supported || _running) return;
    final now = DateTime.now();
    if (!force &&
        _lastCheck != null &&
        now.difference(_lastCheck!) < minInterval) {
      return;
    }
    _running = true;
    _lastCheck = now;
    try {
      final info = await InAppUpdate.checkForUpdate();
      if (info.updateAvailability == UpdateAvailability.updateAvailable) {
        if (info.immediateUpdateAllowed) {
          await InAppUpdate.performImmediateUpdate();
        } else if (info.flexibleUpdateAllowed) {
          await InAppUpdate.startFlexibleUpdate();
          await InAppUpdate.completeFlexibleUpdate();
        }
      } else if (info.installStatus == InstallStatus.downloaded) {
        // Una actualización flexible quedó descargada: instalarla.
        await InAppUpdate.completeFlexibleUpdate();
      }
    } catch (e) {
      debugPrint('Actualización no disponible: $e');
    } finally {
      _running = false;
    }
  }
}
