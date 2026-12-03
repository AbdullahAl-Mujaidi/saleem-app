import 'session_user.dart';

/// Emitted by the repository whenever Firebase Auth state changes.
/// A user is exposed to the app only after email confirmation and a valid
/// database profile have both been verified.
class AuthSnapshot {
  const AuthSnapshot({
    this.user,
    this.needsVerification = false,
    this.email,
    this.passwordRecovery = false,
    this.restoreFailed = false,
  });

  final SessionUser? user;
  final bool needsVerification;
  final String? email;
  final bool passwordRecovery;

  /// A cached Firebase Auth session exists, but its Firestore profile could not
  /// be loaded (usually because the device is offline). The session must be
  /// kept — signing the user out here would lose the account on every network
  /// hiccup — and the home page shows its retry state instead.
  final bool restoreFailed;

  static const empty = AuthSnapshot();
}
