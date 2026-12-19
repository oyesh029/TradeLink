import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Firebase configuration connecting TradeLink to the Lab 3 Firebase project
/// (`mad-auth-lab-03`) across Android, Web, Windows, iOS, and macOS.
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        return web;
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA8Lwu2rQih91bPw7m1Z8QK-DyMCVU3OUU',
    appId: '1:242845833680:android:c3049a2d91cb51b37281d5',
    messagingSenderId: '242845833680',
    projectId: 'mad-auth-lab-03',
    storageBucket: 'mad-auth-lab-03.firebasestorage.app',
  );

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA8Lwu2rQih91bPw7m1Z8QK-DyMCVU3OUU',
    appId: '1:242845833680:android:c3049a2d91cb51b37281d5',
    messagingSenderId: '242845833680',
    projectId: 'mad-auth-lab-03',
    authDomain: 'mad-auth-lab-03.firebaseapp.com',
    storageBucket: 'mad-auth-lab-03.firebasestorage.app',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyA8Lwu2rQih91bPw7m1Z8QK-DyMCVU3OUU',
    appId: '1:242845833680:android:c3049a2d91cb51b37281d5',
    messagingSenderId: '242845833680',
    projectId: 'mad-auth-lab-03',
    authDomain: 'mad-auth-lab-03.firebaseapp.com',
    storageBucket: 'mad-auth-lab-03.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyA8Lwu2rQih91bPw7m1Z8QK-DyMCVU3OUU',
    appId: '1:242845833680:android:c3049a2d91cb51b37281d5',
    messagingSenderId: '242845833680',
    projectId: 'mad-auth-lab-03',
    storageBucket: 'mad-auth-lab-03.firebasestorage.app',
    iosBundleId: 'com.tradelink.tradelink',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyA8Lwu2rQih91bPw7m1Z8QK-DyMCVU3OUU',
    appId: '1:242845833680:android:c3049a2d91cb51b37281d5',
    messagingSenderId: '242845833680',
    projectId: 'mad-auth-lab-03',
    storageBucket: 'mad-auth-lab-03.firebasestorage.app',
    iosBundleId: 'com.tradelink.tradelink',
  );
}
