// lib/firebase_options.dart

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart' show kIsWeb, defaultTargetPlatform;
import 'package:flutter/material.dart' show TargetPlatform;
import 'package:flutter/services.dart' show rootBundle;

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    } else if (defaultTargetPlatform == TargetPlatform.android) {
      return android;
    } else if (defaultTargetPlatform == TargetPlatform.iOS) {
      return ios;
    }
    throw UnsupportedError(
      'FirebaseOptions have not been configured for this platform.',
    );
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyA5rRzudtfCCyITqhUtWBn96bHXn9h3stA',
    authDomain: 'roomsplit-30f30.firebaseapp.com',
    projectId: 'roomsplit-30f30',
    storageBucket: 'roomsplit-30f30.firebasestorage.app',
    messagingSenderId: '423758514773',
    appId: '1:423758514773:web:f6e15b94197650cc0522dc',
    measurementId: 'G-7G7Q5KTM8G',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyA5rRzudtfCCyITqhUtWBn96bHXn9h3stA',
    authDomain: 'roomsplit-30f30.firebaseapp.com',
    projectId: 'roomsplit-30f30',
    storageBucket: 'roomsplit-30f30.firebasestorage.app',
    messagingSenderId: '423758514773',
    appId: '1:423758514773:android:f6e15b94197650cc0522dc',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyA5rRzudtfCCyITqhUtWBn96bHXn9h3stA',
    authDomain: 'roomsplit-30f30.firebaseapp.com',
    projectId: 'roomsplit-30f30',
    storageBucket: 'roomsplit-30f30.firebasestorage.app',
    messagingSenderId: '423758514773',
    appId: '1:423758514773:ios:f6e15b94197650cc0522dc',
    measurementId: 'G-7G7Q5KTM8G',
  );
}
