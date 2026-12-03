import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/firebase/firebase_initializer.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../domain/entities/auth_flow_state.dart';
import '../../domain/entities/auth_snapshot.dart';
import '../../domain/entities/session_user.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/usecases/login_usecase.dart';
import '../../../../core/errors/result.dart';

final authControllerProvider =
    StateNotifierProvider<AuthController, AsyncValue<SessionUser?>>((ref) {
  return AuthController(ref.watch(loginUseCaseProvider), ref);
});

/// Separate from the signed-in user: an unverified or recovery session must
/// never be treated as an authenticated app user.
final authFlowProvider = StateProvider<AuthFlowState>((ref) => AuthFlowState.empty);

/// Becomes true once Firebase Auth has emitted its first authoritative state,
/// or once the splash's two-second deadline forced the app to move on. The
/// router uses this to hold the splash only for a bounded window.
final authBootstrapDoneProvider = StateProvider<bool>((ref) => false);

/// True once the home page has waited too long for a usable session/profile.
/// The home page then shows the offline retry state instead of a spinner.
final authBootstrapTimedOutProvider = StateProvider<bool>((ref) => false);

/// Drives the loading state of the "retry" button shown on the offline home.
final authBootstrapRetryingProvider = StateProvider<bool>((ref) => false);

/// True only when Firebase Auth authoritatively reports that nobody is signed
/// in. The router uses it to reach the login screen instead of leaving a
/// signed-out user on the home loader forever.
final authNoSessionProvider = StateProvider<bool>((ref) => false);

class VerificationCheckResult {
  const VerificationCheckResult({required this.verified, this.error});

  final bool verified;
  final String? error;
}

class AuthController extends StateNotifier<AsyncValue<SessionUser?>>
    with WidgetsBindingObserver {
  AuthController(this._login, this._ref) : super(const AsyncData(null)) {
    try {
      WidgetsBinding.instance.addObserver(this);
      _lifecycleObserverAdded = true;
    } on Object {
      // Pure unit tests may build the provider before a Flutter binding exists.
      _lifecycleObserverAdded = false;
    }
    _authSubscription = _ref
        .read(authRepositoryProvider)
        .watchAuthState()
        .listen(_onAuthSnapshot);
  }

  final LoginUseCase _login;
  final Ref _ref;
  StreamSubscription<AuthSnapshot>? _authSubscription;
  Timer? _homeLoadTimer;
  bool _lifecycleObserverAdded = false;
  bool _busy = false;
  bool _retrying = false;
  Completer<void>? _bootstrapRetryCompleter;
  UserRole? preferredRole;

  /// Protects Firebase from rapid duplicate verification emails. The deadline is
  /// kept on the controller (not the dialog) so it survives a dialog rebuild or
  /// reopening and is shared by every entry point.
  static const Duration verificationResendCooldown = Duration(seconds: 60);
  DateTime? _verificationResendAt;

  SessionUser? get user => state.valueOrNull;

  /// Seconds left before another verification email may be requested.
  int get verificationResendSecondsLeft {
    final until = _verificationResendAt;
    if (until == null) return 0;
    final left = until.difference(DateTime.now()).inSeconds;
    return left > 0 ? left : 0;
  }

  @override
  void dispose() {
    if (_lifecycleObserverAdded) {
      WidgetsBinding.instance.removeObserver(this);
    }
    _authSubscription?.cancel();
    _homeLoadTimer?.cancel();
    super.dispose();
  }

  /// The splash hands over to the home page after two seconds. Give the
  /// session/data up to a minute to arrive before showing the offline state.
  void startHomeLoadDeadline({
    Duration duration = const Duration(seconds: 60),
  }) {
    _homeLoadTimer?.cancel();
    if (state.valueOrNull != null) return;
    // A signed-out device has nothing to restore; the router sends it to login.
    if (_ref.read(authNoSessionProvider)) return;
    _homeLoadTimer = Timer(duration, () {
      if (state.valueOrNull == null) {
        _ref.read(authBootstrapTimedOutProvider.notifier).state = true;
      }
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    // The user may have tapped the confirmation link in their mail app.
    unawaited(checkEmailVerification());
  }

  void _setFlow(AuthFlowState flow) {
    _ref.read(authFlowProvider.notifier).state = flow;
  }

  void _onAuthSnapshot(AuthSnapshot snapshot) {
    _ref.read(authBootstrapDoneProvider.notifier).state = true;
    final retry = _bootstrapRetryCompleter;
    if (retry != null && !retry.isCompleted) retry.complete();
    if (_busy) return;
    final current = _ref.read(authFlowProvider);
    if (snapshot.passwordRecovery) {
      _ref.read(authNoSessionProvider.notifier).state = false;
      state = const AsyncData(null);
      _setFlow(current.startRecovery(snapshot.email ?? ''));
      return;
    }
    if (snapshot.needsVerification) {
      _homeLoadTimer?.cancel();
      _ref.read(authNoSessionProvider.notifier).state = true;
      _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
      state = const AsyncData(null);
      _setFlow(current.showVerification(snapshot.email ?? ''));
      return;
    }
    if (snapshot.restoreFailed) {
      // A cached session exists but its profile could not be read right now.
      // Keep the session (never sign out on connectivity) and show the retry
      // state on the home page immediately instead of a minute of spinner.
      _homeLoadTimer?.cancel();
      _ref.read(authNoSessionProvider.notifier).state = false;
      _ref.read(authBootstrapTimedOutProvider.notifier).state = true;
      state = const AsyncData(null);
      _setFlow(AuthFlowState.empty);
      return;
    }
    if (snapshot.user != null) {
      // A real session finally arrived: stop the deadline and leave offline mode.
      _homeLoadTimer?.cancel();
      _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
      _ref.read(authNoSessionProvider.notifier).state = false;
      _verificationResendAt = null;
      state = AsyncData(snapshot.user);
      _setFlow(AuthFlowState.empty);
      return;
    }
    // Authoritative signed-out snapshot: nothing to restore.
    _homeLoadTimer?.cancel();
    _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
    _ref.read(authNoSessionProvider.notifier).state = true;
    state = const AsyncData(null);
    if (!current.passwordRecovery) {
      _verificationResendAt = null;
      _setFlow(AuthFlowState.empty);
    }
  }

  /// Re-runs cold-start bootstrap from the offline home page. Firebase may have
  /// been unavailable when the app opened, so it is initialised again (bounded
  /// by a deadline) and the auth stream is subscribed from scratch. The method
  /// never waits longer than two seconds, keeping the retry button responsive.
  Future<void> retryBootstrap() async {
    if (_retrying || _busy) return;
    _retrying = true;
    // Show the loading state again, then allow another minute for recovery.
    _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
    _ref.read(authNoSessionProvider.notifier).state = false;
    startHomeLoadDeadline();
    _ref.read(authBootstrapRetryingProvider.notifier).state = true;
    final completer = Completer<void>();
    _bootstrapRetryCompleter = completer;
    try {
      await initializeFirebaseSafely();
      // Providers cache `null` when Firebase was not ready at cold start.
      _ref.invalidate(firebaseAuthProvider);
      _ref.invalidate(firestoreProvider);
      await _authSubscription?.cancel();
      _authSubscription = null;
      _authSubscription = _ref
          .read(authRepositoryProvider)
          .watchAuthState()
          .listen(_onAuthSnapshot);
      await completer.future.timeout(const Duration(seconds: 2));
    } on Object catch (e) {
      debugBackend('bootstrap_retry', e);
    } finally {
      if (identical(_bootstrapRetryCompleter, completer)) {
        _bootstrapRetryCompleter = null;
      }
      _ref.read(authBootstrapRetryingProvider.notifier).state = false;
      _retrying = false;
    }
  }

  Future<String?> signIn(String username, String password) async {
    // Explicit lock: Riverpod rebuilds after AsyncLoading, but a very fast
    // second tap can arrive before that rebuild.
    if (_busy) return AuthMessages.unexpected;
    _busy = true;
    state = const AsyncLoading();
    try {
      final result = await _login(
        username: username,
        password: password,
        preferredRole: preferredRole,
      );
      switch (result) {
        case Success(:final value):
          _verificationResendAt = null;
          _ref.read(authNoSessionProvider.notifier).state = false;
          _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
          state = AsyncData(value);
          _setFlow(AuthFlowState.empty);
          return null;
        case Err(:final failure):
          state = const AsyncData(null);
          if (failure.message == AuthMessages.emailVerificationRequired) {
            // Demo identifiers are short names; Firebase knows the real
            // address, so use it for display and for resend/validation.
            final email = _ref.read(authRepositoryProvider).currentAuthEmail ??
                username.trim();
            _setFlow(_ref.read(authFlowProvider).showVerification(email));
          }
          return failure.message;
      }
    } on Object catch (e) {
      debugBackend('login_controller', e);
      state = const AsyncData(null);
      return AuthMessages.unexpected;
    } finally {
      _busy = false;
    }
  }

  Future<String?> signUp({
    required String email,
    required String password,
    String? fullName,
  }) async {
    if (_busy) return AuthMessages.unexpected;
    _busy = true;
    state = const AsyncLoading();
    try {
      final result = await _ref.read(authRepositoryProvider).signUp(
            email: email,
            password: password,
            fullName: fullName,
          );
      switch (result) {
        case Success(:final value):
          state = const AsyncData(null);
          if (value.needsVerification) {
            // Sign-up already triggers one verification email from Firebase.
            // Start the cooldown so the dialog cannot immediately send another.
            _verificationResendAt =
                DateTime.now().add(verificationResendCooldown);
            _setFlow(_ref.read(authFlowProvider).showVerification(value.email));
          } else {
            await refreshAfterVerification();
          }
          return null;
        case Err(:final failure):
          state = const AsyncData(null);
          return failure.message;
      }
    } on Object catch (e) {
      debugBackend('signup_controller', e);
      state = const AsyncData(null);
      return AuthMessages.unexpected;
    } finally {
      _busy = false;
    }
  }

  Future<String?> resendVerification(String email) async {
    final left = verificationResendSecondsLeft;
    if (left > 0) {
      return AuthMessages.verificationResendWait(left);
    }
    final result =
        await _ref.read(authRepositoryProvider).resendVerification(email);
    switch (result) {
      case Success():
        _verificationResendAt =
            DateTime.now().add(verificationResendCooldown);
        return null;
      case Err(:final failure):
        // Firebase's own throttle means we must wait too, even if our local
        // deadline had already elapsed.
        if (failure.message == AuthMessages.verificationResendLimit) {
          _verificationResendAt =
              DateTime.now().add(verificationResendCooldown);
        }
        return failure.message;
    }
  }

  Future<VerificationCheckResult> checkEmailVerification() async {
    final flow = _ref.read(authFlowProvider);
    if (!flow.needsVerification) {
      return const VerificationCheckResult(verified: false);
    }
    final result = await _ref.read(authRepositoryProvider).isEmailVerified();
    switch (result) {
      case Success(:final value):
        if (value) {
          _verificationResendAt = null;
          await refreshAfterVerification();
          return const VerificationCheckResult(verified: true);
        }
        return const VerificationCheckResult(verified: false);
      case Err(:final failure):
        return VerificationCheckResult(verified: false, error: failure.message);
    }
  }

  Future<void> refreshAfterVerification() async {
    final profile = await _ref.read(authRepositoryProvider).currentUser();
    state = AsyncData(profile);
    if (profile != null) {
      _verificationResendAt = null;
      _ref.read(authNoSessionProvider.notifier).state = false;
      _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
      _setFlow(AuthFlowState.empty);
    } else {
      // A verified Auth user without a usable profile must not stay signed in.
      await _ref.read(authRepositoryProvider).logout();
      _ref.read(authNoSessionProvider.notifier).state = true;
      state = const AsyncData(null);
      _verificationResendAt = null;
      _setFlow(AuthFlowState.empty);
    }
  }

  Future<String?> resetPassword({required String newPassword}) async {
    if (!_ref.read(authFlowProvider).passwordRecovery) {
      return AuthMessages.recoveryInvalid;
    }
    if (_busy) return AuthMessages.unexpected;
    _busy = true;
    try {
      final result = await _ref.read(authRepositoryProvider).resetPassword(
            code: '',
            newPassword: newPassword,
          );
      switch (result) {
        case Success():
          await _ref.read(authRepositoryProvider).logout();
          _ref.read(authNoSessionProvider.notifier).state = true;
          _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
          state = const AsyncData(null);
          _setFlow(AuthFlowState.empty);
          return null;
        case Err(:final failure):
          return failure.message;
      }
    } on Object catch (e) {
      debugBackend('reset_password_controller', e);
      return AuthMessages.unexpected;
    } finally {
      _busy = false;
    }
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    if (_busy) return AuthMessages.unexpected;
    _busy = true;
    try {
      final result = await _ref.read(authRepositoryProvider).changePassword(
            currentPassword: currentPassword,
            newPassword: newPassword,
          );
      switch (result) {
        case Success():
          return null;
        case Err(:final failure):
          return failure.message;
      }
    } on Object catch (e) {
      debugBackend('change_password_controller', e);
      return AuthMessages.unexpected;
    } finally {
      _busy = false;
    }
  }

  Future<void> signOut() async {
    if (_busy) return;
    _busy = true;
    try {
      await _ref.read(authRepositoryProvider).logout();
      preferredRole = null;
      _verificationResendAt = null;
      _homeLoadTimer?.cancel();
      _ref.read(authNoSessionProvider.notifier).state = true;
      _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
      state = const AsyncData(null);
      _setFlow(AuthFlowState.empty);
    } on Object catch (e) {
      debugBackend('logout_controller', e);
      preferredRole = null;
      _verificationResendAt = null;
      _homeLoadTimer?.cancel();
      _ref.read(authNoSessionProvider.notifier).state = true;
      _ref.read(authBootstrapTimedOutProvider.notifier).state = false;
      state = const AsyncData(null);
      _setFlow(AuthFlowState.empty);
    } finally {
      _busy = false;
    }
  }
}

class SelectionState {
  const SelectionState({
    this.patientId,
    this.examId,
    this.jobId,
    this.reportId,
  });

  final String? patientId;
  final String? examId;
  final String? jobId;
  final String? reportId;

  SelectionState copyWith({
    String? patientId,
    String? examId,
    String? jobId,
    String? reportId,
  }) {
    return SelectionState(
      patientId: patientId ?? this.patientId,
      examId: examId ?? this.examId,
      jobId: jobId ?? this.jobId,
      reportId: reportId ?? this.reportId,
    );
  }
}

final selectionProvider =
    StateNotifierProvider<SelectionController, SelectionState>(
  (ref) => SelectionController(),
);

class SelectionController extends StateNotifier<SelectionState> {
  SelectionController() : super(const SelectionState());

  void selectPatient(String id) => state = state.copyWith(patientId: id);
  void selectExam(String id) => state = state.copyWith(examId: id);
  void selectJob(String id) => state = state.copyWith(jobId: id);
  void selectReport(String id) => state = state.copyWith(reportId: id);
}

final clinicTickProvider = StateProvider<int>((ref) => 0);

/// Scoped tick for notification badge/list updates so reading a notification
/// does not reload unrelated clinical screens.
final notificationTickProvider = StateProvider<int>((ref) => 0);

void bumpClinic(WidgetRef ref) {
  ref.read(clinicTickProvider.notifier).state++;
}
