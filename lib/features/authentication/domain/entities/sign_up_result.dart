class SignUpResult {
  const SignUpResult({
    this.userId,
    required this.email,
    required this.needsVerification,
  });

  /// Null when the provider did not expose the new user id (for example when
  /// email confirmation is required). The profile is resolved after the user
  /// confirms their address and signs in.
  final String? userId;
  final String email;
  final bool needsVerification;
}
