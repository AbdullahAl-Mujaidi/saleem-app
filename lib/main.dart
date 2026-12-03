import 'dart:async';

import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'app/app.dart';
import 'core/firebase/firebase_initializer.dart';
import 'core/firebase/firestore_backend.dart';
import 'features/authentication/presentation/providers/auth_controller.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final container = ProviderContainer();
  var initialized = false;

  // Firebase Authentication and Cloud Firestore are the application backends,
  // but a slow/offline device must never keep the splash screen blocked.
  try {
    await initializeFirebaseSafely();
    initialized = true;
    debugPrint('SALEEM Firebase initialized successfully.');
  } on Object catch (e) {
    debugPrint('SALEEM Firebase initialization failed: $e');
  }

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const SaleemApp(),
    ),
  );

  if (!initialized) {
    unawaited(_recoverFirebase(container));
  }
}

/// If the two-second Firebase deadline expired, the engine may still be
/// finishing initialisation in the background. Poll for it, then drop the
/// cached `null` Firebase providers and rebuild the auth stream so a restored
/// session still opens without the user signing in again.
Future<void> _recoverFirebase(ProviderContainer container) async {
  for (var attempt = 0; attempt < 30; attempt++) {
    await Future<void>.delayed(const Duration(seconds: 1));
    if (Firebase.apps.isEmpty) continue;
    container.invalidate(firebaseAuthProvider);
    container.invalidate(firestoreProvider);
    unawaited(
      container.read(authControllerProvider.notifier).retryBootstrap(),
    );
    return;
  }
}
