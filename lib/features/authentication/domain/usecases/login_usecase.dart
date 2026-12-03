import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../entities/session_user.dart';
import '../entities/user_role.dart';
import '../repositories/auth_repository.dart';

class LoginUseCase {
  const LoginUseCase(this._repository);
  final AuthRepository _repository;

  Future<Result<SessionUser>> call({
    required String username,
    required String password,
    UserRole? preferredRole,
  }) {
    if (username.trim().isEmpty) {
      return Future.value(const Err(ValidationFailure('اسم المستخدم مطلوب.')));
    }
    if (password.isEmpty) {
      return Future.value(const Err(ValidationFailure('كلمة المرور مطلوبة.')));
    }
    return _repository.login(
      username: username.trim(),
      password: password,
      preferredRole: preferredRole,
    );
  }
}
