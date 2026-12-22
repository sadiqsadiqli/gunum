import 'package:flutter/services.dart';

/// Android tərəfi (MainActivity.kt) ilə körpü.
class Platform {
  static const _ch = MethodChannel('gunum/platform');

  static Future<String> filesDir() async => (await _ch.invokeMethod<String>('filesDir'))!;

  /// 'ok' — paylaşım pəncərəsi açıldı, 'missing' — Instagram quraşdırılmayıb.
  static Future<String> shareImage(Uint8List png, {required bool instagram}) async =>
      (await _ch.invokeMethod<String>('shareImage', {'png': png, 'instagram': instagram}))!;

  /// Sistemin "Yadda saxla" pəncərəsi. Ləğv edilsə false.
  static Future<bool> saveText(String name, String text) async =>
      await _ch.invokeMethod<bool>('saveText', {'name': name, 'text': text}) ?? false;

  /// Fayl seçdirir və mətnini qaytarır. Ləğv edilsə null.
  static Future<String?> openText() => _ch.invokeMethod<String>('openText');

  static Future<bool> notificationsAllowed() async => await _ch.invokeMethod<bool>('notificationsAllowed') ?? false;
  static Future<bool> exactAlarmsAllowed() async => await _ch.invokeMethod<bool>('exactAlarmsAllowed') ?? true;
  static Future<bool> batteryUnrestricted() async => await _ch.invokeMethod<bool>('batteryUnrestricted') ?? true;
  static Future<void> requestBatteryUnrestricted() => _ch.invokeMethod<void>('requestBatteryUnrestricted');
}
