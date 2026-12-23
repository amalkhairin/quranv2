import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'notification_service.dart';

/// Akses pengaturan sistem Android yang tidak disediakan plugin
/// (optimasi baterai dan halaman Autostart produsen HP). Lihat MainActivity.kt.
class SystemSettings {
  SystemSettings._();

  static const _channel = MethodChannel('alquran/system');

  static Future<T> _call<T>(String method, T fallback) async {
    try {
      return await _channel.invokeMethod<T>(method) ?? fallback;
    } catch (e) {
      debugPrint('SystemSettings.$method: $e');
      return fallback;
    }
  }

  static Future<String> manufacturer() => _call('manufacturer', '');

  /// True kalau aplikasi sudah dikecualikan dari optimasi baterai.
  static Future<bool> batteryOptimizationIgnored() => _call('batteryOptimizationIgnored', true);

  /// Menampilkan dialog sistem "Izinkan berjalan di latar belakang?".
  static Future<bool> requestIgnoreBatteryOptimizations() => _call('requestIgnoreBatteryOptimizations', false);

  /// True kalau halaman Autostart khusus produsen berhasil dibuka
  /// (kalau tidak, halaman info aplikasi yang dibuka).
  static Future<bool> openAutostartSettings() => _call('openAutostartSettings', false);

  static Future<bool> openAppSettings() => _call('openAppSettings', false);
}

/// Produsen HP yang dikenal menghentikan aplikasi di latar belakang
/// sehingga alarm terjadwal ikut terhapus, kecuali Autostart diaktifkan.
const _aggressiveBrands = {
  'xiaomi', 'redmi', 'poco', 'oppo', 'realme', 'oneplus', 'vivo', 'iqoo',
  'huawei', 'honor', 'asus', 'meizu', 'letv', 'tecno', 'infinix', 'itel', 'lenovo',
};

/// Kondisi yang menentukan apakah notifikasi adzan dan sedekah bisa muncul
/// saat aplikasi ditutup.
@immutable
class NotificationHealth {
  const NotificationHealth({
    required this.notifications,
    required this.exactAlarms,
    required this.batteryUnrestricted,
    required this.manufacturer,
  });

  /// Izin notifikasi aktif.
  final bool notifications;

  /// Alarm tepat waktu diizinkan. Tanpa ini notifikasi bisa terlambat sampai 1 jam.
  final bool exactAlarms;

  /// Aplikasi dikecualikan dari optimasi baterai.
  final bool batteryUnrestricted;

  final String manufacturer;

  /// HP ini dari produsen yang biasanya butuh Autostart diaktifkan.
  bool get needsAutostart => _aggressiveBrands.contains(manufacturer);

  /// Hal-hal wajib (tanpa ini notifikasi pasti tidak muncul atau terlambat).
  bool get essentialOk => notifications && exactAlarms;

  bool get allOk => essentialOk && batteryUnrestricted;

  static Future<NotificationHealth> check() async {
    final n = NotificationService.instance;
    final results = await Future.wait<Object>([
      n.notificationsEnabled(),
      n.canScheduleExact(),
      SystemSettings.batteryOptimizationIgnored(),
      SystemSettings.manufacturer(),
    ]);
    return NotificationHealth(
      notifications: results[0] as bool,
      exactAlarms: results[1] as bool,
      batteryUnrestricted: results[2] as bool,
      manufacturer: results[3] as String,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is NotificationHealth &&
      other.notifications == notifications &&
      other.exactAlarms == exactAlarms &&
      other.batteryUnrestricted == batteryUnrestricted &&
      other.manufacturer == manufacturer;

  @override
  int get hashCode => Object.hash(notifications, exactAlarms, batteryUnrestricted, manufacturer);
}
