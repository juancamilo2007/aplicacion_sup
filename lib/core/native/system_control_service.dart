import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

enum SystemActionStatus { success, permissionRequested, error }

class SystemControlService {
  static const MethodChannel _channel = MethodChannel('com.aplicacion.sup/system');

  static Future<SystemActionStatus> maxBrightness() => _invokeSystemAction('maxBrightness');

  static Future<SystemActionStatus> setBrightness(int levelPercent) =>
      _invokeSystemAction('setBrightness', {'level': levelPercent.clamp(0, 100)});

  static Future<SystemActionStatus> silentMode() => _invokeSystemAction('silentMode');

  static Future<SystemActionStatus> _invokeSystemAction(
    String method, [
    Map<String, dynamic>? arguments,
  ]) async {
    try {
      await _channel.invokeMethod(method, arguments);
      return SystemActionStatus.success;
    } on PlatformException catch (e) {
      debugPrint("PlatformException en $method: ${e.code} - ${e.message}");
      if (e.code == 'PERMISO') {
        return SystemActionStatus.permissionRequested;
      }
      return SystemActionStatus.error;
    } catch (e) {
      debugPrint("Error en $method: $e");
      return SystemActionStatus.error;
    }
  }
}
