import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saleem_app/app/di/injection.dart';
import 'package:saleem_app/app/router/app_router.dart';
import 'package:saleem_app/core/errors/result.dart';
import 'package:saleem_app/features/authentication/domain/entities/auth_account_status.dart';
import 'package:saleem_app/features/authentication/domain/entities/auth_snapshot.dart';
import 'package:saleem_app/features/authentication/domain/entities/session_user.dart';
import 'package:saleem_app/features/authentication/domain/entities/sign_up_result.dart';
import 'package:saleem_app/features/authentication/domain/entities/user_role.dart';
import 'package:saleem_app/features/authentication/domain/repositories/auth_repository.dart';
import 'package:saleem_app/features/authentication/presentation/providers/auth_controller.dart';

class _FakeAuthRepository implements AuthRepository {
  static const _user = SessionUser(
    username: 'admin',
    name: 'Admin',
    role: UserRole.admin,
    initials: 'A',
  );

  @override
  Future<Result<SessionUser>> login({
    required String username,
    required String password,
    UserRole? preferredRole,
  }) async =>
      const Success(_user);

  @override
  Future<Result<SignUpResult>> signUp({
    required String email,
    required String password,
    String? fullName,
    bool reuseExistingWithSamePassword = false,
  }) async =>
      Success(SignUpResult(email: email, needsVerification: true));

  @override
  Future<Result<AuthAccountStatus?>> findAuthAccount(String email) async =>
      const Success(null);

  @override
  String? get currentAuthEmail => 'admin@saleem.demo';

  @override
  Future<Result<void>> resendVerification(String email) async =>
      const Success(null);

  @override
  Future<Result<bool>> isEmailVerified({bool refresh = true}) async =>
      const Success(true);

  @override
  Future<Result<void>> requestPasswordReset(String identifier) async =>
      const Success(null);

  @override
  Future<Result<void>> resetPassword({
    required String code,
    required String newPassword,
  }) async =>
      const Success(null);

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async =>
      const Success(null);

  @override
  Future<SessionUser?> currentUser() async => null;

  @override
  Stream<AuthSnapshot> watchAuthState() async* {
    yield AuthSnapshot.empty;
  }

  @override
  Future<void> logout() async {}
}

void main() {
  test('auth state changes do not recreate GoRouter', () async {
    final container = ProviderContainer(
      overrides: [
        authRepositoryProvider.overrideWithValue(_FakeAuthRepository()),
      ],
    );
    addTearDown(container.dispose);

    final routerBefore = container.read(appRouterProvider);
    await container.read(authControllerProvider.notifier).signIn('admin', 'x');
    final routerAfter = container.read(appRouterProvider);

    expect(
      identical(routerBefore, routerAfter),
      isTrue,
      reason: 'Replacing GoRouter unmounts LoginPage and clears its controllers',
    );
    expect(container.read(authControllerProvider).valueOrNull, isNotNull);
  });
}
