import '../../../../core/errors/result.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../entities/system_user.dart';

abstract class AdminRepository {
  Future<List<SystemUser>> getUsers();
  Future<List<AuditLog>> getAuditLogs();
  Future<Result<SystemUser>> addUser({
    required String name,
    required UserRole role,
    required String phone,
    required String email,
    required String password,
  });
  Future<Result<SystemUser>> updateUser({
    required String userId,
    required String name,
    required UserRole role,
    required String email,
    String? newPassword,
  });
  Future<Result<SystemUser>> toggleStatus(String userId);
  /// Disables the account so it can no longer sign in and hides it from the
  /// administrator list. Firestore rules and the profile parser both enforce
  /// the disabled status.
  Future<Result<void>> deleteUser(String userId);
  Future<void> addLog(AuditLog log);
}
