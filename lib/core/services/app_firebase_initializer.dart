import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:nexusflow_mobile/firebase_options.dart';

class AppFirebaseInitializer {
  const AppFirebaseInitializer._();

  static Future<void> initialize() async {
    if (Firebase.apps.isNotEmpty) return;

    // On Android the native SDK reads the matching google-services.json client,
    // including the debug applicationIdSuffix.
    if (Platform.isAndroid) {
      await Firebase.initializeApp();
      return;
    }

    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
  }
}
