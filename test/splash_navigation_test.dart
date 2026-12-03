import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:saleem_app/app/app.dart';
import 'package:saleem_app/app/di/injection.dart';
import 'package:saleem_app/core/errors/result.dart';
import 'package:saleem_app/features/authentication/domain/entities/auth_account_status.dart';
import 'package:saleem_app/features/authentication/domain/entities/auth_snapshot.dart';
import 'package:saleem_app/features/authentication/domain/entities/session_user.dart';
import 'package:saleem_app/features/authentication/domain/entities/sign_up_result.dart';
import 'package:saleem_app/features/authentication/domain/entities/user_role.dart';
import 'package:saleem_app/features/authentication/domain/repositories/auth_repository.dart';
import 'package:saleem_app/features/authentication/presentation/pages/login_page.dart';
import 'package:saleem_app/features/dashboards/presentation/pages/dashboard_page.dart';
import 'package:saleem_app/features/splash/presentation/pages/splash_page.dart';

class _RestoredSessionAuthRepository implements AuthRepository {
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
  Future<Result<void>> resendVerification(String email) async =>
      const Success(null);

  @override
  String? get currentAuthEmail => 'admin@saleem.demo';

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
  Future<SessionUser?> currentUser() async => _user;

  @override
  Stream<AuthSnapshot> watchAuthState() async* {
    await Future<void>.delayed(const Duration(milliseconds: 300));
    yield const AuthSnapshot(user: _user);
  }

  @override
  Future<void> logout() async {}
}

/// Simulates an offline cold start: Firebase Auth never answers, so the only
/// way out of the splash must be its own two-second deadline.
class _NeverAuthRepository extends _RestoredSessionAuthRepository {
  @override
  Stream<AuthSnapshot> watchAuthState() => const Stream<AuthSnapshot>.empty();
}

/// Simulates a cached Firebase session whose Firestore profile cannot be read
/// (offline/timeout). The home page must show the retry state, not spin.
class _RestoreFailedAuthRepository extends _RestoredSessionAuthRepository {
  @override
  Stream<AuthSnapshot> watchAuthState() async* {
    yield const AuthSnapshot(restoreFailed: true);
  }
}

/// Advances the 320ms fade transition without `pumpAndSettle`, which would
/// never finish while an indeterminate loader is animating on the new page.
Future<void> _pumpTransition(WidgetTester tester) async {
  for (var i = 0; i < 8; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
}

void main() {
  testWidgets(
    'offline home shows a loader for a minute, then the retry state',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(_NeverAuthRepository()),
          ],
          child: const SaleemApp(),
        ),
      );
      await tester.pump();

      expect(find.byType(SplashPage), findsOneWidget);
      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(DashboardPage), findsNothing);

      // The splash hands over to the home page with a circular loader. A short
      // extra pump lets the 320ms fade transition finish without a settle,
      // which would never complete while the loader animates.
      await tester.pump(const Duration(milliseconds: 700));
      await _pumpTransition(tester);

      expect(find.byType(SplashPage), findsNothing);
      expect(find.byType(DashboardPage), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text('جارٍ تحميل البيانات...'), findsOneWidget);
      expect(find.text('إعادة تحميل البيانات'), findsNothing);

      // The offline retry state appears only after the one-minute deadline.
      await tester.pump(const Duration(seconds: 30));
      expect(find.text('إعادة تحميل البيانات'), findsNothing);

      await tester.pump(const Duration(seconds: 31));
      await tester.pump();

      expect(find.text('إعادة تحميل البيانات'), findsOneWidget);
      expect(find.byIcon(Icons.refresh), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'signed-out device reaches login after the two-second splash',
    (tester) async {
      await tester.pumpWidget(const ProviderScope(child: SaleemApp()));
      await tester.pump();

      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);

      await tester.pump(const Duration(milliseconds: 1500));
      expect(find.byType(SplashPage), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      await _pumpTransition(tester);

      expect(find.byType(SplashPage), findsNothing);
      expect(find.byType(LoginPage), findsOneWidget);
      expect(find.byType(DashboardPage), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'a failed session restore opens the home retry state instead of spinning',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _RestoreFailedAuthRepository(),
            ),
          ],
          child: const SaleemApp(),
        ),
      );
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 2200));
      await _pumpTransition(tester);

      expect(find.byType(SplashPage), findsNothing);
      expect(find.byType(DashboardPage), findsOneWidget);
      expect(find.text('إعادة تحميل البيانات'), findsOneWidget);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'restored session stays on splash until the minimum delay, then opens home',
    (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            authRepositoryProvider.overrideWithValue(
              _RestoredSessionAuthRepository(),
            ),
          ],
          child: const SaleemApp(),
        ),
      );
      await tester.pump();

      expect(find.byType(SplashPage), findsOneWidget);
      expect(find.byType(LoginPage), findsNothing);

      // Auth is restored at 300ms, but the splash must still be visible.
      await tester.pump(const Duration(milliseconds: 700));
      expect(find.byType(SplashPage), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 1500));
      await tester.pumpAndSettle();

      expect(find.byType(SplashPage), findsNothing);
      expect(find.byType(DashboardPage), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
