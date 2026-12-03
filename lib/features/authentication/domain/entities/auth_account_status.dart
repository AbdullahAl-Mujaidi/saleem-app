/// Read-only view of an existing Firebase Auth identity.
///
/// Used when an earlier attempt created the Auth account but failed before the
/// public profile was linked. The app can then finish the linking step without
/// calling `signUp` again and triggering duplicate-email errors.
class AuthAccountStatus {
  const AuthAccountStatus({
    required this.userId,
    required this.email,
    required this.emailConfirmed,
  });

  final String userId;
  final String email;
  final bool emailConfirmed;
}
