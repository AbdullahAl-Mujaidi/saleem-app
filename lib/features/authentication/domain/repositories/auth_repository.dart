import '../../../../core/errors/result.dart';
import '../entities/auth_account_status.dart';
import '../entities/auth_snapshot.dart';
import '../entities/session_user.dart';
import '../entities/sign_up_result.dart';
import '../entities/user_role.dart';

abstract class AuthRepository {
  Future<Result<SessionUser>> login({
    required String username,
    required String password,
    UserRole? preferredRole,
  });

  /// Creates a Firebase Auth account. A secondary Firebase app is used so the
  /// signed-in user's session is never replaced.
  Future<Result<SignUpResult>> signUp({
    required String email,
    required String password,
    String? fullName,
    bool reuseExistingWithSamePassword = false,
  });

  /// Finds an Auth identity that was already created by an earlier attempt.
  /// Returns null when no account exists for this email.
  Future<Result<AuthAccountStatus?>> findAuthAccount(String email);

  Future<Result<void>> resendVerification(String email);

  /// Address of the Firebase session that is waiting for confirmation. Used by
  /// the verification dialog so demo short names resolve to the real email.
  String? get currentAuthEmail;

  /// Reads the confirmation state from the server, not from cached memory.
  Future<Result<bool>> isEmailVerified({bool refresh = true});

  Future<Result<void>> requestPasswordReset(String identifier);
  Future<Result<void>> resetPassword({
    required String code,
    required String newPassword,
  });

  /// Changes the password of the currently signed-in user after verifying
  /// their current password. The session stays signed in.
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  });

  Future<SessionUser?> currentUser();

  /// Emits the database-backed profile whenever Firebase Auth state changes,
  /// including on cold start when the session is restored from storage.
  /// Unverified and password-recovery sessions are reported without exposing
  /// protected data.
  Stream<AuthSnapshot> watchAuthState();

  Future<void> logout();
}
