import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/auth_messages.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/firebase/firestore_paths.dart';
import '../../../../firebase_options.dart';
import '../../domain/entities/auth_account_status.dart';
import '../../domain/entities/auth_snapshot.dart';
import '../../domain/entities/session_user.dart';
import '../../domain/entities/sign_up_result.dart';
import '../../domain/entities/user_role.dart';
import '../../domain/repositories/auth_repository.dart';

/// Firebase Authentication implementation. Login identifiers may be the full
/// email or the short name of one of the clearly-labelled demonstration
/// accounts (same contract as the previous backend implementation).
class AuthRepositoryImpl implements AuthRepository {
  AuthRepositoryImpl(this._ref);

  final Ref _ref;

  FirebaseAuth? get _auth => _ref.read(firebaseAuthProvider);
  FirebaseFirestore? get _db => _ref.read(firestoreProvider);

  static const String provisioningAppName = 'saleem-provisioning';
  // Firebase's reset action page only accepts http/https continuation URLs.
  // A custom scheme (saleem://...) makes the hosted page fail with: "This
  // operation is not supported in the environment this application is running
  // on. location.protocol must be http, https or chrome-extension...".
  static const String resetPath =
      'https://saleem-57f1e.web.app/reset-password.html';

  /// Short names only. Passwords are deliberately not stored in the app.
  static const Map<String, String> demoEmails = {
    'admin': 'admin@saleem.demo',
    'reception': 'reception@saleem.demo',
    'radiology': 'radiology@saleem.demo',
    'doctor': 'doctor@saleem.demo',
    'patient': 'patient@saleem.demo',
  };

  String _identifier(String value) {
    final trimmed = value.trim();
    if (trimmed.contains('@')) return trimmed.toLowerCase();
    return demoEmails[trimmed.toLowerCase()] ?? trimmed;
  }

  String? _pendingResetCode;
  StreamController<AuthSnapshot>? _snapshotController;
  StreamSubscription<User?>? _authSubscription;
  StreamSubscription<Uri>? _linkSubscription;

  @override
  Future<Result<SessionUser>> login({
    required String username,
    required String password,
    UserRole? preferredRole,
  }) async {
    final auth = _auth;
    final db = _db;
    if (auth == null || db == null) {
      return const Err(AuthFailure(AuthMessages.notConfigured));
    }
    // The Firebase session is intentionally kept alive when only the email is
    // unverified: `sendEmailVerification()`, `reload()` and the manual
    // "check verification" button all require `auth.currentUser`. Signing out
    // here is what previously made the resend/retry mechanism impossible.
    var awaitingVerification = false;
    final result = await runFirestore(() async {
      final credential = await auth.signInWithEmailAndPassword(
        email: _identifier(username),
        password: password,
      );
      await credential.user?.reload();
      final current = auth.currentUser;
      if (current == null) {
        throw const UserFacingAuthException(AuthMessages.invalidCredentials);
      }
      if (current.emailVerified != true) {
        awaitingVerification = true;
        throw const UserFacingAuthException(
          AuthMessages.emailVerificationRequired,
        );
      }
      _ref.read(firestoreCacheProvider).ensureUser(current.uid);
      return await _loadProfile(db, auth);
    });
    if (result is Err && !awaitingVerification) {
      // Wrong password, disabled account, missing profile, etc. Never leave a
      // half-authenticated session behind for real failures.
      _ref.read(firestoreCacheProvider).clear();
      await _safeSignOut(auth);
    }
    return result;
  }

  @override
  Future<Result<SignUpResult>> signUp({
    required String email,
    required String password,
    String? fullName,
    bool reuseExistingWithSamePassword = false,
  }) async {
    final db = _db;
    if (db == null) {
      return const Err(AuthFailure(AuthMessages.notConfigured));
    }
    final address = email.trim().toLowerCase();
    if (!_isEmail(address)) {
      return const Err(ValidationFailure(AuthMessages.emailInvalid));
    }
    FirebaseAuth? temporary;
    FirebaseAuth? mainAuth;
    var temporarilySignedIn = false;
    var completed = false;
    try {
      temporary = await _provisioningAuth();
      String uid;
      var needsVerification = true;
      try {
        UserCredential? created;
        for (var attempt = 0; attempt < 2; attempt++) {
          try {
            created = await temporary.createUserWithEmailAndPassword(
              email: address,
              password: password,
            );
            break;
          } on FirebaseAuthException catch (e) {
            debugBackend('signup_create', e);
            if (e.code == 'network-request-failed' && attempt == 0) {
              // The first request may have reached Firebase even though the
              // response was lost. Retrying either completes creation or
              // returns `email-already-in-use`, handled below.
              await Future<void>.delayed(const Duration(seconds: 2));
              continue;
            }
            rethrow;
          }
        }
        uid = created!.user!.uid;
        try {
          await created.user!.sendEmailVerification();
        } on FirebaseAuthException catch (e) {
          // Account creation already succeeded; verification can be retried
          // from the dialog/login flow.
          debugBackend('signup_send_verification', e);
        }
      } on FirebaseAuthException catch (e) {
        debugBackend('signup', e);
        if (!(reuseExistingWithSamePassword &&
            e.code == 'email-already-in-use')) {
          rethrow;
        }
        // Prove ownership of a previously created Auth account by signing in
        // with the same password in the isolated app. The active session is
        // never replaced.
        try {
          final existing = await temporary.signInWithEmailAndPassword(
            email: address,
            password: password,
          );
          uid = existing.user!.uid;
          await existing.user!.reload();
          needsVerification = existing.user!.emailVerified != true;
        } on FirebaseAuthException catch (signInError) {
          debugBackend('signup_existing_auth', signInError);
          if (signInError.code == 'wrong-password' ||
              signInError.code == 'invalid-credential' ||
              signInError.code == 'invalid-login-credentials') {
            return const Err(
              AuthFailure(
                'هذا البريد لديه حساب دخول بالفعل بكلمة مرور مختلفة. '
                'استخدم بريدًا آخر، أو أعد تعيين كلمة المرور للحساب الحالي.',
              ),
            );
          }
          rethrow;
        }
      }

      mainAuth = _auth;
      if (mainAuth == null) {
        return const Err(AuthFailure(AuthMessages.notConfigured));
      }
      if (mainAuth.currentUser == null) {
        final signedIn = await mainAuth.signInWithEmailAndPassword(
          email: address,
          password: password,
        );
        temporarilySignedIn = true;
        await signedIn.user?.reload();
        needsVerification = signedIn.user?.emailVerified != true;
      }
      // Write the new account's own profile with the provisioning app's
      // credentials (the new user is signed in there). With the reception
      // session, Firestore rules only allow self-profile writes, so creating a
      // patient account from reception would be rejected as permission-denied.
      final provisioningDb = FirebaseFirestore.instanceFor(app: temporary.app);
      await _ensureSelfPatientProfile(
        provisioningDb,
        uid: uid,
        email: address,
        fullName: fullName?.trim() ?? '',
      );
      completed = true;
      return Success(
        SignUpResult(
          userId: uid,
          email: address,
          needsVerification: needsVerification,
        ),
      );
    } on FirebaseAuthException catch (e) {
      debugBackend('signup_auth', e);
      final code = e.code.toLowerCase();
      if (code.contains('network')) {
        return const Err(AuthFailure(AuthMessages.authNetworkFailed));
      }
      return Err(AuthFailure(safeFirebaseAuthMessage(e)));
    } on FirebaseException catch (e) {
      debugBackend('signup_firestore', e);
      if (e.code == 'permission-denied') {
        return const Err(
          AuthFailure(
            'تعذر إنشاء ملف حساب المريض بسبب صلاحيات Firestore. '
            'تحقق من نشر قواعد Firestore ثم أعد المحاولة.',
          ),
        );
      }
      return const Err(UnexpectedFailure(AuthMessages.unexpected));
    } on Object catch (e) {
      debugBackend('signup_unexpected', e);
      return const Err(UnexpectedFailure(AuthMessages.unexpected));
    } finally {
      // Keep the fresh Auth session on success so the verification dialog can
      // resend the email and re-check `emailVerified`. Only roll it back when
      // sign-up failed after the app had to sign in temporarily.
      if (temporarilySignedIn && !completed) await _safeSignOut(mainAuth);
      await temporary?.signOut();
    }
  }

  @override
  Future<Result<AuthAccountStatus?>> findAuthAccount(String email) async {
    final db = _db;
    if (db == null) {
      return const Err(AuthFailure(AuthMessages.notConfigured));
    }
    final address = email.trim().toLowerCase();
    if (!_isEmail(address)) {
      return const Err(ValidationFailure(AuthMessages.emailInvalid));
    }
    return runFirestore(() async {
      final lookup =
          await db.collection(Fs.emailLookup).doc(address).get();
      final data = lookup.data();
      if (data == null) return null;
      final uid = data['user_id'] as String?;
      if (uid == null || uid.isEmpty) return null;
      return AuthAccountStatus(
        userId: uid,
        email: (data['email'] as String?) ?? address,
        emailConfirmed: data['email_verified'] == true,
      );
    });
  }

  @override
  String? get currentAuthEmail => _auth?.currentUser?.email;

  @override
  Future<Result<void>> resendVerification(String email) async {
    final auth = _auth;
    if (auth == null) {
      return const Err(AuthFailure(AuthMessages.notConfigured));
    }
    final address = email.trim().toLowerCase();
    if (!_isEmail(address)) {
      return const Err(ValidationFailure(AuthMessages.emailInvalid));
    }
    final current = auth.currentUser;
    if (current == null) {
      return const Err(AuthFailure(AuthMessages.verificationSessionExpired));
    }
    if (current.email?.toLowerCase() != address) {
      return const Err(AuthFailure(AuthMessages.verificationWrongAccount));
    }
    return runFirestore(() async {
      // Refresh the cached profile first so an already-confirmed address is not
      // spammed with duplicate messages.
      await current.reload();
      final fresh = auth.currentUser;
      if (fresh == null) {
        throw const UserFacingAuthException(
          AuthMessages.verificationSessionExpired,
        );
      }
      if (fresh.emailVerified) return;
      await fresh.sendEmailVerification();
    });
  }

  @override
  Future<Result<bool>> isEmailVerified({bool refresh = true}) async {
    final auth = _auth;
    if (auth == null) {
      return const Err(AuthFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final user = auth.currentUser;
      if (user == null) {
        // The verification dialog must stay usable: tell the user to sign in
        // again with the same address instead of silently reporting "false".
        throw const UserFacingAuthException(
          AuthMessages.verificationSessionExpired,
        );
      }
      if (refresh) await user.reload();
      // Re-read `auth.currentUser` after reload(); never trust the object that
      // existed before the round-trip.
      final current = auth.currentUser;
      if (current == null) {
        throw const UserFacingAuthException(
          AuthMessages.verificationSessionExpired,
        );
      }
      final verified = current.emailVerified;
      if (verified) {
        await _markEmailVerifiedInLookup(current);
      }
      return verified;
    });
  }

  @override
  Future<Result<void>> requestPasswordReset(String identifier) async {
    final auth = _auth;
    if (auth == null) {
      return const Err(AuthFailure(AuthMessages.notConfigured));
    }
    final address = _identifier(identifier);
    if (!_isEmail(address)) {
      return const Err(ValidationFailure(AuthMessages.emailInvalid));
    }
    return runFirestore(() async {
      try {
        await auth.sendPasswordResetEmail(
          email: address,
          actionCodeSettings: ActionCodeSettings(
            url: resetPath,
            handleCodeInApp: false,
          ),
        );
      } on FirebaseAuthException catch (e) {
        // Some Firebase projects reject custom continuation URLs until an
        // Android/iOS bundle is registered. The standard email still works.
        if (e.code == 'invalid-continue-url' ||
            e.code == 'argument-error' ||
            e.code == 'invalid-action-code') {
          await auth.sendPasswordResetEmail(email: address);
          return;
        }
        rethrow;
      }
    });
  }

  @override
  Future<Result<void>> resetPassword({
    required String code,
    required String newPassword,
  }) async {
    final auth = _auth;
    if (auth == null) {
      return const Err(AuthFailure(AuthMessages.notConfigured));
    }
    if (newPassword.length < 8) {
      return const Err(
        ValidationFailure(AuthMessages.passwordTooShort),
      );
    }
    final oobCode = code.trim().isNotEmpty ? code.trim() : _pendingResetCode;
    if (oobCode == null || oobCode.isEmpty) {
      return const Err(ValidationFailure(AuthMessages.recoveryInvalid));
    }
    return runFirestore(() async {
      await auth.confirmPasswordReset(
        code: oobCode,
        newPassword: newPassword,
      );
      _pendingResetCode = null;
    });
  }

  @override
  Future<Result<void>> changePassword({
    required String currentPassword,
    required String newPassword,
  }) async {
    final auth = _auth;
    final user = auth?.currentUser;
    if (auth == null || user == null) {
      return const Err(AuthFailure(AuthMessages.notConfigured));
    }
    final email = user.email;
    if (email == null || email.isEmpty) {
      return const Err(ValidationFailure(AuthMessages.emailInvalid));
    }
    if (currentPassword.isEmpty) {
      return const Err(ValidationFailure(AuthMessages.wrongPassword));
    }
    if (newPassword.length < 8) {
      return const Err(ValidationFailure(AuthMessages.passwordTooShort));
    }
    return runFirestore(() async {
      final credential = EmailAuthProvider.credential(
        email: email,
        password: currentPassword,
      );
      await user.reauthenticateWithCredential(credential);
      await user.updatePassword(newPassword);
    });
  }

  @override
  Future<SessionUser?> currentUser() async {
    final auth = _auth;
    final db = _db;
    if (auth == null || db == null || auth.currentUser == null) return null;
    return _safeLoadProfile(db, auth);
  }

  @override
  Stream<AuthSnapshot> watchAuthState() {
    final auth = _auth;
    if (auth == null) return Stream<AuthSnapshot>.value(AuthSnapshot.empty);

    _snapshotController ??= StreamController<AuthSnapshot>.broadcast(
      onCancel: () async {
        await _authSubscription?.cancel();
        await _linkSubscription?.cancel();
        _authSubscription = null;
        _linkSubscription = null;
        _snapshotController = null;
      },
    );
    final controller = _snapshotController!;

    if (_authSubscription == null) {
      // Exactly one auth stream is consumed. `userChanges` is deliberately not
      // subscribed in parallel: it overlaps with `authStateChanges` and would
      // emit duplicate snapshots, racing the router redirect. Email
      // confirmation is refreshed explicitly via `reload()` (button/lifecycle)
      // and on the next cold start through this same stream.
      _authSubscription = auth.authStateChanges().listen(
        (user) => unawaited(_emitAuthSnapshot(user, controller)),
      );
      unawaited(_listenForResetLinks(controller));
    }
    return controller.stream;
  }

  Future<void> _emitAuthSnapshot(
    User? user,
    StreamController<AuthSnapshot> controller,
  ) async {
    if (_pendingResetCode != null) return;
    void emit(AuthSnapshot snapshot) {
      if (!controller.isClosed) controller.add(snapshot);
    }

    if (user == null) {
      _ref.read(firestoreCacheProvider).clear();
      emit(AuthSnapshot.empty);
      return;
    }
    _ref.read(firestoreCacheProvider).ensureUser(user.uid);
    final auth = _auth;
    if (auth == null) {
      emit(const AuthSnapshot(restoreFailed: true));
      return;
    }
    try {
      // Bounded: an unreachable Auth backend must not freeze the whole restore.
      await user.reload().timeout(const Duration(seconds: 5));
    } on Object catch (e) {
      // Offline cold start: keep the cached verification flag instead of
      // crashing the stream or silently dropping the restored session.
      debugBackend('auth_reload', e);
    }
    final current = auth.currentUser;
    if (current == null) {
      emit(AuthSnapshot.empty);
      return;
    }
    if (current.emailVerified != true) {
      emit(
        AuthSnapshot(
          needsVerification: true,
          email: current.email,
        ),
      );
      return;
    }
    final db = _db;
    if (db == null) {
      // Firebase is not ready yet; there is nothing safe to read.
      emit(const AuthSnapshot(restoreFailed: true));
      return;
    }
    final profile = await _safeLoadProfile(db, auth);
    if (profile == null) {
      // `_safeLoadProfile` signs the user out for disabled/not-activated
      // accounts. If the Auth session is still present, the failure was
      // transient (network/timeout) — keep the session and retry later.
      if (auth.currentUser == null) {
        emit(AuthSnapshot.empty);
      } else {
        emit(const AuthSnapshot(restoreFailed: true));
      }
      return;
    }
    emit(AuthSnapshot(user: profile));
  }

  Future<void> _listenForResetLinks(
    StreamController<AuthSnapshot> controller,
  ) async {
    try {
      final links = AppLinks();
      _linkSubscription = links.uriLinkStream.listen(_handleResetLink);
      final initial = await links.getInitialLink();
      if (initial != null) _handleResetLink(initial);
    } on Object catch (e) {
      debugBackend('reset_link_listener', e);
    }
  }

  void _handleResetLink(Uri uri) {
    final code = uri.queryParameters['oobCode'];
    if (uri.host != 'auth-callback' || code == null || code.isEmpty) return;
    _pendingResetCode = code;
    final auth = _auth;
    unawaited(
      auth == null
          ? Future<void>.value()
          : _readResetEmail(auth, code).then((email) {
              if (!_snapshotController!.isClosed) {
                _snapshotController!.add(
                  AuthSnapshot(passwordRecovery: true, email: email),
                );
              }
            }),
    );
  }

  Future<String?> _readResetEmail(FirebaseAuth auth, String code) async {
    try {
      final info = await auth.checkActionCode(code);
      return info.data['email'] as String?;
    } on Object catch (e) {
      debugBackend('reset_link_code', e);
      return null;
    }
  }

  @override
  Future<void> logout() async {
    _ref.read(firestoreCacheProvider).clear();
    final auth = _auth;
    if (auth == null) return;
    _pendingResetCode = null;
    try {
      await auth.signOut();
    } on Object catch (e) {
      debugBackend('logout', e);
    }
    try {
      final provisioning = await _provisioningAuth();
      await provisioning.signOut();
    } on Object catch (e) {
      debugBackend('logout_provisioning', e);
    }
  }

  Future<FirebaseAuth> _provisioningAuth() async {
    FirebaseApp app;
    if (Firebase.apps.any((element) => element.name == provisioningAppName)) {
      app = Firebase.app(provisioningAppName);
    } else {
      app = await Firebase.initializeApp(
        name: provisioningAppName,
        options: DefaultFirebaseOptions.currentPlatform,
      );
    }
    return FirebaseAuth.instanceFor(app: app);
  }

  Future<void> _ensureSelfPatientProfile(
    FirebaseFirestore db, {
    required String uid,
    required String email,
    required String fullName,
  }) async {
    final userRef = db.collection(Fs.users).doc(uid);
    final snapshot = await userRef.get();
    if (!snapshot.exists) {
      await userRef.set(<String, dynamic>{
        'id': uid,
        'email': email,
        'full_name': fullName.isNotEmpty ? fullName : email.split('@').first,
        'account_type': 'HUMAN',
        'status': 'ACTIVE',
        'must_change_password': false,
        'failed_login_count': 0,
        'created_at': nowIso(),
        'updated_at': nowIso(),
      });
    }
    final rolesRef = db.collection(Fs.userRoles).doc(uid);
    final rolesSnapshot = await rolesRef.get();
    if (!rolesSnapshot.exists) {
      await rolesRef.set(<String, dynamic>{
        'user_id': uid,
        'codes': <String>['PATIENT'],
        'assigned_by': uid,
        'assigned_at': nowIso(),
      });
    }
    await _writeEmailLookup(db, uid: uid, email: email);
  }

  Future<void> _writeEmailLookup(
    FirebaseFirestore db, {
    required String uid,
    required String email,
    bool verified = false,
  }) async {
    await db.collection(Fs.emailLookup).doc(email.toLowerCase()).set(
          <String, dynamic>{
            'user_id': uid,
            'email': email.toLowerCase(),
            'email_verified': verified,
            'updated_at': nowIso(),
          },
        );
  }

  Future<void> _markEmailVerifiedInLookup(User? user) async {
    final db = _db;
    final email = user?.email;
    if (db == null || email == null) return;
    try {
      await db.collection(Fs.emailLookup).doc(email.toLowerCase()).set(
            <String, dynamic>{'email_verified': true, 'updated_at': nowIso()},
            SetOptions(merge: true),
          );
    } on Object catch (e) {
      debugBackend('verified_lookup', e);
    }
  }

  /// Profile reads are bounded so a flaky/offline network can never keep the
  /// home page spinning forever; on timeout the on-device Firestore cache is
  /// used, which is what makes a restored session open instantly.
  static const Duration _profileReadTimeout = Duration(seconds: 6);

  Future<DocumentSnapshot<Map<String, dynamic>>> _readDoc(
    DocumentReference<Map<String, dynamic>> ref,
    String tag,
  ) async {
    try {
      return await ref.get().timeout(_profileReadTimeout);
    } on Object catch (e) {
      debugBackend('${tag}_read', e);
      return ref.get(const GetOptions(source: Source.cache));
    }
  }

  Future<SessionUser> _loadProfile(FirebaseFirestore db, FirebaseAuth auth) async {
    final uid = auth.currentUser?.uid;
    final email = auth.currentUser?.email;
    if (uid == null) {
      throw const UserFacingAuthException(AuthMessages.invalidCredentials);
    }
    final userRef = db.collection(Fs.users).doc(uid);
    var userSnapshot = await _readDoc(userRef, 'profile');
    if (!userSnapshot.exists) {
      await _tryBootstrapAdmin(db, uid: uid, email: email)
          .timeout(_profileReadTimeout);
      userSnapshot = await _readDoc(userRef, 'profile');
    }
    final data = userSnapshot.data();
    if (data == null) {
      throw const UserFacingAuthException(AuthMessages.notActivated);
    }
    final roleRef = db.collection(Fs.userRoles).doc(uid);
    final roleSnapshot = await _readDoc(roleRef, 'roles');
    final codes = (roleSnapshot.data()?['codes'] as List? ?? const [])
        .map((e) => e.toString().trim().toUpperCase())
        .toList();
    final linkedPatient = await _linkedPatientId(db, uid);
    final profile = <String, dynamic>{
      ...data,
      'roles': codes,
      'linked_patient_id': linkedPatient,
    };
    final sessionUser = parseProfile(profile);
    // Housekeeping writes must never block the restored session: offline they
    // stay queued (or fail) long after the dashboard should already be open.
    unawaited(
      userRef.update(<String, dynamic>{'last_login_at': nowIso()}).catchError(
        (Object e) {
          debugBackend('last_login', e);
        },
      ),
    );
    unawaited(
      _writeEmailLookup(
        db,
        uid: uid,
        email: (data['email'] as String?) ?? email ?? '',
        verified: auth.currentUser?.emailVerified ?? false,
      ).catchError((Object e) {
        debugBackend('email_lookup', e);
      }),
    );
    return sessionUser;
  }

  Future<String?> _linkedPatientId(FirebaseFirestore db, String uid) async {
    try {
      final patients = await db
          .collection(Fs.patients)
          .where('user_id', isEqualTo: uid)
          .limit(1)
          .get()
          .timeout(_profileReadTimeout);
      return patients.docs.isEmpty ? null : patients.docs.first.id;
    } on Object catch (e) {
      debugBackend('linked_patient', e);
      return null;
    }
  }

  /// Console-driven first administrator bootstrap (Spark, no Cloud Functions).
  Future<void> _tryBootstrapAdmin(
    FirebaseFirestore db, {
    required String uid,
    required String? email,
  }) async {
    if (email == null) return;
    final bootstrapRef = db.collection(Fs.system).doc('bootstrap');
    final snapshot = await bootstrapRef.get();
    final data = snapshot.data();
    if (data == null || data['consumed'] == true) return;
    final firstAdmin = data['firstAdminEmail'] as String?;
    if (firstAdmin == null ||
        firstAdmin.toLowerCase() != email.trim().toLowerCase()) {
      return;
    }
    final batch = db.batch();
    batch.set(db.collection(Fs.users).doc(uid), <String, dynamic>{
      'id': uid,
      'email': email.toLowerCase(),
      'full_name': email.split('@').first,
      'account_type': 'HUMAN',
      'status': 'ACTIVE',
      'must_change_password': false,
      'failed_login_count': 0,
      'created_at': nowIso(),
      'updated_at': nowIso(),
    });
    batch.set(db.collection(Fs.userRoles).doc(uid), <String, dynamic>{
      'user_id': uid,
      'codes': <String>['ADMIN'],
      'assigned_by': uid,
      'assigned_at': nowIso(),
    });
    await batch.commit();
    await bootstrapRef.update(<String, dynamic>{'consumed': true});
  }

  Future<SessionUser?> _safeLoadProfile(
    FirebaseFirestore db,
    FirebaseAuth auth,
  ) async {
    try {
      return await _loadProfile(db, auth);
    } on UserFacingAuthException catch (e) {
      debugBackend('profile_restore', e.cause ?? e, context: e.userMessage);
      if (e.userMessage == AuthMessages.disabled ||
          e.userMessage == AuthMessages.notActivated) {
        await _safeSignOut(auth);
      }
      return null;
    } on Object catch (e) {
      debugBackend('profile_restore', e);
      return null;
    }
  }

  Future<void> _safeSignOut(FirebaseAuth? auth) async {
    if (auth == null) return;
    try {
      await auth.signOut();
    } on Object catch (e) {
      debugBackend('signout_after_failure', e);
    }
  }

  /// Parses the Firestore profile and enforces account status before any role
  /// is exposed to the UI. Kept public so it can be unit-tested directly.
  static SessionUser parseProfile(Object? response) {
    if (response is! Map) {
      throw const UserFacingAuthException(AuthMessages.invalidCredentials);
    }
    final data = Map<String, dynamic>.from(response);
    final status = (data['status'] as String?)?.trim().toUpperCase();
    final accountType = (data['account_type'] as String?)?.trim().toUpperCase();

    if (accountType == 'SERVICE') {
      throw const UserFacingAuthException(AuthMessages.disabled);
    }
    if (status == 'DISABLED') {
      throw const UserFacingAuthException(AuthMessages.disabled);
    }
    if (status != 'ACTIVE') {
      throw const UserFacingAuthException(AuthMessages.notActivated);
    }

    final roles = (data['roles'] as List? ?? const [])
        .map((e) => e.toString().trim().toUpperCase())
        .toList();
    if (roles.isEmpty) {
      throw const UserFacingAuthException(AuthMessages.notActivated);
    }
    final role = pickRole(roles);

    final fullName = data['full_name'] as String?;
    final name = (fullName != null && fullName.trim().isNotEmpty)
        ? fullName
        : (data['email'] as String? ?? 'SALEEM');
    final email = (data['email'] as String?) ?? '';
    final linked = data['linked_patient_id'] as String?;

    return SessionUser(
      username: email.split('@').first,
      name: name,
      role: role,
      initials: _initials(name),
      linkedPatientId: linked,
    );
  }

  /// The backend profile is authoritative; a UI role chip can never elevate a
  /// user to a role they do not actually hold.
  static UserRole pickRole(List<String> codes) {
    const order = <String, UserRole>{
      'ADMIN': UserRole.admin,
      'TREATING_DOCTOR': UserRole.doctor,
      'RECEPTIONIST': UserRole.receptionist,
      'RADIOLOGY_STAFF': UserRole.radiology,
      'RADIOLOGIST': UserRole.radiologist,
      'PATIENT': UserRole.patient,
    };
    for (final entry in order.entries) {
      if (codes.contains(entry.key)) return entry.value;
    }
    throw const UserFacingAuthException(AuthMessages.notActivated);
  }

  static String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
    if (parts.isEmpty) return 'س';
    if (parts.length == 1) return parts.first.substring(0, parts.first.length > 2 ? 2 : 1);
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}';
  }

  static bool _isEmail(String value) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(value);
}
