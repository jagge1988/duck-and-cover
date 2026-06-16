import 'package:firebase_core/firebase_core.dart';

class FirebaseConfig {
  // === CONFIGURATION PLACEHOLDERS ===
  // Replace these placeholders with your actual Firebase project Web config keys.
  static const String apiKey = 'AIzaSyAu_0ajMXPyNoDSEo5MSVt8-YM-AFKwuGA';
  static const String authDomain = 'duck-and-cover-a88fa.firebaseapp.com';
  static const String projectId = 'duck-and-cover-a88fa';
  static const String storageBucket = 'duck-and-cover-a88fa.firebasestorage.app';
  static const String messagingSenderId = '633285303712';
  static const String appId = '1:633285303712:web:a3c3249060eb93645818c5';

  /// Check if the Firebase configuration has been customized by the user.
  /// If it still contains placeholders, the app will run in Demo/Mock mode.
  static bool get isConfigured {
    return apiKey != 'YOUR_API_KEY_HERE' &&
           projectId != 'YOUR_PROJECT_ID_HERE' &&
           appId != 'YOUR_APP_ID_HERE';
  }

  /// Returns the FirebaseOptions object if configured, otherwise null.
  static FirebaseOptions? get firebaseOptions {
    if (!isConfigured) return null;

    return const FirebaseOptions(
      apiKey: apiKey,
      authDomain: authDomain,
      projectId: projectId,
      storageBucket: storageBucket,
      messagingSenderId: messagingSenderId,
      appId: appId,
    );
  }
}
