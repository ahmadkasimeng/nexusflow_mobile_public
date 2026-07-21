import 'package:hive_flutter/hive_flutter.dart';

class NotificationStorageBootstrap {
  const NotificationStorageBootstrap._();

  static bool _initialized = false;

  static Future<void> ensureInitialized() async {
    if (_initialized) return;
    await Hive.initFlutter();
    _initialized = true;
  }
}
