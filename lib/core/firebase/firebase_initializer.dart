import 'package:firebase_core/firebase_core.dart';

import '../../firebase_options.dart';

/// Firebase initialisation with a hard deadline.
///
/// A device without connectivity (or with slow Play services) must still reach
/// the UI within the splash window; the offline home page can retry later.
Future<void> initializeFirebaseSafely() async {
  if (Firebase.apps.isNotEmpty) return;
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  ).timeout(const Duration(seconds: 2));
}
