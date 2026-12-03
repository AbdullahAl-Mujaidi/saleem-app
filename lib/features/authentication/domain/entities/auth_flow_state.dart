/// UI-only state for the two auth flows that cannot be represented by a signed-in
/// [SessionUser]: waiting for email confirmation and an active password-recovery
/// session.
class AuthFlowState {
  const AuthFlowState({
    this.needsVerification = false,
    this.verificationEmail,
    this.passwordRecovery = false,
    this.recoveryEmail,
  });

  final bool needsVerification;
  final String? verificationEmail;
  final bool passwordRecovery;
  final String? recoveryEmail;

  static const empty = AuthFlowState();

  AuthFlowState showVerification(String email) => AuthFlowState(
        needsVerification: true,
        verificationEmail: email,
      );

  AuthFlowState startRecovery(String email) => AuthFlowState(
        passwordRecovery: true,
        recoveryEmail: email,
      );

  AuthFlowState clearVerification() => AuthFlowState(
        needsVerification: false,
        verificationEmail: null,
        passwordRecovery: passwordRecovery,
        recoveryEmail: recoveryEmail,
      );

  AuthFlowState clear() => const AuthFlowState();
}
