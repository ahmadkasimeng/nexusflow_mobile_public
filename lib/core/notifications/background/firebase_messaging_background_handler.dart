import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/widgets.dart';
import 'package:nexusflow_mobile/core/services/app_firebase_initializer.dart';
import 'package:nexusflow_mobile/core/utils/app_logger.dart';

@pragma('vm:entry-point')
Future<void> firebaseMessagingBackgroundHandler(RemoteMessage _) async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppFirebaseInitializer.initialize();

  AppLogger.i('Background notification received');

  // Hive 2.x is not multi-isolate safe. Persisting or replaying the payload in
  // Firebase's background isolate could race logout/account activation in the
  // main isolate and resurrect another user's data. Authenticated resume sync
  // recovers missed notifications from the backend instead.
}
