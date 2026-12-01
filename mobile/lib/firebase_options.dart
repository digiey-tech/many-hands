// Firebase settings for the Android and iOS apps registered in the many-hands-89696 project.
// Like the website's src/firebase.config.js, these values are public by design: security comes from
// firestore.rules. Never put a service-account key or any other secret here.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show TargetPlatform, defaultTargetPlatform;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform =>
      defaultTargetPlatform == TargetPlatform.iOS ? ios : android;

  static const android = FirebaseOptions(
    apiKey: 'AIzaSyC5MePzwp-pgF66LS9iPnz0Re8BN4lxtJs',
    appId: '1:758404785742:android:eb36ec13abbc120b3fc51f',
    messagingSenderId: '758404785742',
    projectId: 'many-hands-89696',
    storageBucket: 'many-hands-89696.firebasestorage.app',
  );

  static const ios = FirebaseOptions(
    apiKey: 'AIzaSyBbUOI7t4JGELbv0l6a8DA7unqCcysm2DM',
    appId: '1:758404785742:ios:4902633f7a2e7f2c3fc51f',
    messagingSenderId: '758404785742',
    projectId: 'many-hands-89696',
    storageBucket: 'many-hands-89696.firebasestorage.app',
    iosBundleId: 'io.github.digieytech.manyHands',
  );
}
