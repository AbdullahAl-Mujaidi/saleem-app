import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saleem_app/app/di/injection.dart';
import 'package:saleem_app/core/errors/auth_messages.dart';
import 'package:saleem_app/core/errors/failures.dart';
import 'package:saleem_app/core/errors/result.dart';
import 'package:saleem_app/features/authentication/domain/entities/auth_account_status.dart';
import 'package:saleem_app/features/authentication/domain/entities/auth_snapshot.dart';
import 'package:saleem_app/features/authentication/domain/entities/session_user.dart';
import 'package:saleem_app/features/authentication/domain/entities/sign_up_result.dart';
import 'package:saleem_app/features/authentication/domain/entities/user_role.dart';
import 'package:saleem_app/features/authentication/domain/repositories/auth_repository.dart';
import 'package:saleem_app/features/authentication/presentation/providers/auth_controller.dart';

class _FakeAuthRepository implements AuthRepository {
  _FakeAuthRepository({this.verified = false});

  static const _user = SessionUser(
    username: 'user',
    name: 'Test User',
    role: UserRole.patient,
    initials: 'TU',
    linkedPatientId: 'patient-1',
  );

  bool verified;
  int resendCalls = 0;
  int verifyChecks = 0;

  @override
  String? get currentAuthEmail => 'user@saleem.demo';

  @override
  Future<Result<SessionUser>> login({
    required String username,
    required String password,
    UserRole? preferredRole,
  }) async {
    if (!verified) {
      return const Err(AuthFailure(AuthMessages.emailVerificationRequired));
    }
    return const Success(_user);
  }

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
  Future<Result<void>> resendVerification(String email) async {
    resendCalls++;
    return const Success(null);
  }

  @override
  Future<Result<bool>> isEmailVerified({bool refresh = true}) async {
    verifyChecks++;
    return Success(verified);
  }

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
  Future<SessionUser?> currentUser() async => verified ? _user : null;

  @override
  Stream<AuthSnapshot> watchAuthState() => const Stream<AuthSnapshot>.empty();

  @override
  Future<void> logout() async {
    verified = false;
  }
}

ProviderContainer _container(_FakeAuthRepository repository) {
  final container = ProviderContainer(
    overrides: [authRepositoryProvider.overrideWithValue(repository)],
  );
  addTearDown(container.dispose);
  return container;
}

void main() {
  test('verified user signs in and reaches the app state', () async {
    final repository = _FakeAuthRepository(verified: true);
    final container = _container(repository);
    final controller = container.read(authControllerProvider.notifier);

    final error = await controller.signIn('user@saleem.demo', 'secret');

    expect(error, isNull);
    expect(container.read(authControllerProvider).valueOrNull, isNotNull);
    expect(container.read(authFlowProvider).needsVerification, isFalse);
  });

  test('unverified user never becomes the authenticated app user', () async {
    final repository = _FakeAuthRepository();
    final container = _container(repository);
    final controller = container.read(authControllerProvider.notifier);

    final error = await controller.signIn('user@saleem.demo', 'secret');

    expect(error, AuthMessages.emailVerificationRequired);
    expect(container.read(authControllerProvider).valueOrNull, isNull);
    final flow = container.read(authFlowProvider);
    expect(flow.needsVerification, isTrue);
    expect(flow.verificationEmail, 'user@saleem.demo');
  });

  test('demo short names resolve to the real Firebase address', () async {
    final repository = _FakeAuthRepository();
    final container = _container(repository);
    final controller = container.read(authControllerProvider.notifier);

    await controller.signIn('patient', 'secret');

    expect(
      container.read(authFlowProvider).verificationEmail,
      'user@saleem.demo',
    );
  });

  test('resend works once and is throttled afterwards', () async {
    final repository = _FakeAuthRepository();
    final container = _container(repository);
    final controller = container.read(authControllerProvider.notifier);
    await controller.signIn('user@saleem.demo', 'secret');

    final first = await controller.resendVerification('user@saleem.demo');
    final second = await controller.resendVerification('user@saleem.demo');

    expect(first, isNull);
    expect(repository.resendCalls, 1);
    expect(second, contains('ثانية'));
    expect(controller.verificationResendSecondsLeft, greaterThan(0));
  });

  test('sign-up starts the resend cooldown because Firebase sent an email',
      () async {
    final repository = _FakeAuthRepository();
    final container = _container(repository);
    final controller = container.read(authControllerProvider.notifier);

    final error = await controller.signUp(
      email: 'new@saleem.demo',
      password: 'secret123',
      fullName: 'New User',
    );

    expect(error, isNull);
    expect(container.read(authFlowProvider).needsVerification, isTrue);
    expect(controller.verificationResendSecondsLeft, greaterThan(0));
    final resend = await controller.resendVerification('new@saleem.demo');
    expect(resend, contains('ثانية'));
    expect(repository.resendCalls, 0);
  });

  test('check keeps the dialog state while unverified', () async {
    final repository = _FakeAuthRepository();
    final container = _container(repository);
    final controller = container.read(authControllerProvider.notifier);
    await controller.signIn('user@saleem.demo', 'secret');

    final result = await controller.checkEmailVerification();

    expect(result.verified, isFalse);
    expect(result.error, isNull);
    expect(repository.verifyChecks, 1);
    expect(container.read(authFlowProvider).needsVerification, isTrue);
  });

  test('confirming the email allows entry after reload/check', () async {
    final repository = _FakeAuthRepository();
    final container = _container(repository);
    final controller = container.read(authControllerProvider.notifier);
    await controller.signIn('user@saleem.demo', 'secret');

    // Simulate the user tapping the link in their mail app, then pressing the
    // "check verification" button.
    repository.verified = true;
    final result = await controller.checkEmailVerification();

    expect(result.verified, isTrue);
    expect(repository.verifyChecks, 1);
    expect(container.read(authControllerProvider).valueOrNull, isNotNull);
    expect(container.read(authFlowProvider).needsVerification, isFalse);
  });
}
