import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:saleem_app/core/errors/auth_messages.dart';
import 'package:saleem_app/core/errors/result.dart';
import 'package:saleem_app/core/firebase/firestore_backend.dart';
import 'package:saleem_app/features/authentication/data/repositories/auth_repository_impl.dart';
import 'package:saleem_app/features/authentication/domain/entities/user_role.dart';

Future<String> _messageFor(Object error) async {
  final result = await runFirestore<int>(() async => throw error);
  expect(result, isA<Err<int>>());
  return (result as Err<int>).failure.message;
}

Map<String, dynamic> _profile({
  required String status,
  String accountType = 'HUMAN',
  List<String> roles = const ['TREATING_DOCTOR'],
}) {
  return <String, dynamic>{
    'id': '44444444-4444-4444-8444-444444444444',
    'email': 'doctor@saleem.demo',
    'full_name': 'Test Doctor',
    'status': status,
    'account_type': accountType,
    'roles': roles,
    'linked_patient_id': null,
  };
}

void main() {
  test('exact Arabic messages are exposed unchanged', () {
    expect(
      AuthMessages.wrongPassword,
      'كلمة المرور غير صحيحة، يرجى المحاولة مجددًا.',
    );
    expect(
      AuthMessages.invalidCredentials,
      'لم نتمكن من تسجيل الدخول، تحقق من بياناتك.',
    );
    expect(
      AuthMessages.noInternet,
      'لا يوجد اتصال بالإنترنت، تحقق من الشبكة وحاول مجددًا.',
    );
    expect(
      AuthMessages.serverUnavailable,
      'تعذر الاتصال بالخادم حاليًا، حاول لاحقًا.',
    );
    expect(
      AuthMessages.notConfigured,
      'إعدادات الاتصال بالخادم غير مكتملة.',
    );
    expect(
      AuthMessages.notActivated,
      'حسابك غير مفعل، يرجى التواصل مع الإدارة.',
    );
    expect(
      AuthMessages.disabled,
      'لا يمكنك تسجيل الدخول بهذا الحساب، يرجى مراجعة الإدارة.',
    );
    expect(
      AuthMessages.unexpected,
      'حدث خطأ غير متوقع، يرجى المحاولة مجددًا.',
    );
    expect(AuthMessages.success, 'تم تسجيل الدخول بنجاح.');
  });

  group('runFirestore maps Firebase errors to safe messages', () {
    test('wrong password code', () async {
      expect(
        await _messageFor(
          FirebaseAuthException(
            code: 'wrong-password',
            message: 'Wrong password provided for that user.',
          ),
        ),
        AuthMessages.wrongPassword,
      );
    });

    test('invalid credential stays generic', () async {
      expect(
        await _messageFor(
          FirebaseAuthException(
            code: 'invalid-credential',
            message: 'Invalid login credentials',
          ),
        ),
        AuthMessages.invalidCredentials,
      );
    });

    test('unknown account stays generic (no account enumeration)', () async {
      expect(
        await _messageFor(
          FirebaseAuthException(
            code: 'user-not-found',
            message: 'There is no user record for this identifier.',
          ),
        ),
        AuthMessages.invalidCredentials,
      );
    });

    test('verification resend throttle is explained in Arabic', () async {
      expect(
        await _messageFor(
          FirebaseAuthException(
            code: 'too-many-requests',
            message: 'Too many requests, please try again later.',
          ),
        ),
        AuthMessages.verificationResendLimit,
      );
    });

    test('auth quota exhaustion is explained in Arabic', () async {
      expect(
        await _messageFor(
          FirebaseAuthException(
            code: 'quota-exceeded',
            message: 'Quota exceeded.',
          ),
        ),
        AuthMessages.emailQuotaExceeded,
      );
    });

    test('email verification is enforced before a profile is loaded', () async {
      expect(
        await _messageFor(
          const UserFacingAuthException(
            AuthMessages.emailVerificationRequired,
          ),
        ),
        AuthMessages.emailVerificationRequired,
      );
    });

    test('offline auth error', () async {
      expect(
        await _messageFor(
          FirebaseAuthException(
            code: 'network-request-failed',
            message: 'Failed host lookup',
          ),
        ),
        AuthMessages.noInternet,
      );
    });

    test('Firestore DNS failure is offline', () async {
      expect(
        await _messageFor(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'unavailable',
            message: 'Failed host lookup: "firestore.googleapis.com"',
          ),
        ),
        AuthMessages.noInternet,
      );
    });

    test('server failure', () async {
      expect(
        await _messageFor(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'internal',
            message: 'Internal server error',
          ),
        ),
        AuthMessages.serverUnavailable,
      );
    });

    test('permission denied is reported without technical details', () async {
      expect(
        await _messageFor(
          FirebaseException(
            plugin: 'cloud_firestore',
            code: 'permission-denied',
            message: 'Missing or insufficient permissions.',
          ),
        ),
        AuthMessages.permissionDenied,
      );
    });

    test('account status failure from profile loader', () async {
      expect(
        await _messageFor(
          const UserFacingAuthException(AuthMessages.disabled),
        ),
        AuthMessages.disabled,
      );
    });

    test('unknown auth error is generic', () async {
      expect(
        await _messageFor(
          FirebaseAuthException(
            code: 'unknown',
            message: 'Something odd happened',
          ),
        ),
        AuthMessages.unexpected,
      );
    });

    test('duplicate email is not shown as unexpected', () async {
      expect(
        await _messageFor(
          FirebaseAuthException(code: 'email-already-in-use'),
        ),
        AuthMessages.emailAlreadyRegistered,
      );
    });
  });

  group('profile parser enforces status before roles', () {
    test('active human profile loads the database role', () {
      final profile = AuthRepositoryImpl.parseProfile(
        _profile(status: 'ACTIVE'),
      );
      expect(profile.role, UserRole.doctor);
      expect(profile.username, 'doctor');
    });

    test('disabled account is blocked even with a doctor role', () {
      expect(
        () => AuthRepositoryImpl.parseProfile(_profile(status: 'DISABLED')),
        throwsA(
          isA<UserFacingAuthException>()
              .having((e) => e.userMessage, 'message', AuthMessages.disabled),
        ),
      );
    });

    test('suspended account is reported as not activated', () {
      expect(
        () => AuthRepositoryImpl.parseProfile(_profile(status: 'SUSPENDED')),
        throwsA(
          isA<UserFacingAuthException>().having(
            (e) => e.userMessage,
            'message',
            AuthMessages.notActivated,
          ),
        ),
      );
    });

    test('service account is not an interactive login', () {
      expect(
        () => AuthRepositoryImpl.parseProfile(
          _profile(status: 'ACTIVE', accountType: 'SERVICE'),
        ),
        throwsA(
          isA<UserFacingAuthException>()
              .having((e) => e.userMessage, 'message', AuthMessages.disabled),
        ),
      );
    });

    test('empty roles never downgrade to patient', () {
      expect(
        () => AuthRepositoryImpl.parseProfile(
          _profile(status: 'ACTIVE', roles: const []),
        ),
        throwsA(isA<UserFacingAuthException>()),
      );
    });

    test('unknown roles never downgrade to patient', () {
      expect(
        () => AuthRepositoryImpl.parseProfile(
          _profile(status: 'ACTIVE', roles: const ['UNKNOWN_ROLE']),
        ),
        throwsA(isA<UserFacingAuthException>()),
      );
    });
  });
}
