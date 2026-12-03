import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart' show debugPrint, kDebugMode;
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../errors/auth_messages.dart';
import '../errors/failures.dart';
import '../errors/result.dart';
import 'firestore_paths.dart';

/// Firestore is the single clinical/operational database.
/// The provider returns null (instead of throwing) when Firebase was not
/// initialised, so repositories can return the existing typed failures.
final firestoreProvider = Provider<FirebaseFirestore?>((ref) {
  try {
    return FirebaseFirestore.instance;
  } on Object catch (e) {
    debugBackend('firestore_unavailable', e);
    return null;
  }
});

final firebaseAuthProvider = Provider<FirebaseAuth?>((ref) {
  try {
    return FirebaseAuth.instance;
  } on Object catch (e) {
    debugBackend('auth_unavailable', e);
    return null;
  }
});

/// Cache invalidation domains used across repositories and screens.
abstract final class CacheTags {
  static const roles = 'roles';
  static const patients = 'patients';
  static const doctors = 'doctors';
  static const exams = 'exams';
  static const ai = 'ai';
  static const aiModels = 'ai_models';
  static const reports = 'reports';
  static const users = 'users';
  static const audit = 'audit';
  static const notifications = 'notifications';
}

class _CacheEntry {
  const _CacheEntry({
    required this.value,
    required this.tags,
    required this.uid,
    required this.scope,
    required this.expiresAt,
  });

  final Object? value;
  final Set<String> tags;
  final String? uid;
  final Object? scope;
  final DateTime expiresAt;
}

/// Session-scoped, in-memory query cache with TTL, tag invalidation, and
/// concurrent in-flight request deduplication.
///
/// Lives inside a Riverpod provider so each [ProviderContainer] (including unit
/// tests) is isolated, and is cleared on sign-out or UID change.
class FirestoreCache {
  final Map<String, _CacheEntry> _entries = <String, _CacheEntry>{};
  final Map<String, Future<Object?>> _inFlight = <String, Future<Object?>>{};
  int _generation = 0;
  String? _activeUid;

  /// Ensures cached medical data never leaks across Firebase user sessions.
  void ensureUser(String? uid) {
    if (_activeUid != uid) {
      _activeUid = uid;
      clear();
    }
  }

  /// Returns a valid cached value without starting a network call, or null.
  T? getIfValid<T>(
    String key, {
    String? uid,
    Object? scope,
  }) {
    if (uid != null) ensureUser(uid);
    final entry = _entries[key];
    if (entry == null) return null;
    if (entry.uid != uid || !identical(entry.scope, scope)) {
      _entries.remove(key);
      return null;
    }
    if (!DateTime.now().isBefore(entry.expiresAt)) {
      _entries.remove(key);
      return null;
    }
    return entry.value as T;
  }

  void put<T>(
    String key,
    T value, {
    required Iterable<String> tags,
    Duration ttl = const Duration(minutes: 2),
    String? uid,
    Object? scope,
  }) {
    if (uid != null) ensureUser(uid);
    _entries[key] = _CacheEntry(
      value: value,
      tags: tags.toSet(),
      uid: uid,
      scope: scope,
      expiresAt: DateTime.now().add(ttl),
    );
  }

  /// Returns cached data when valid, shares any matching in-flight request, or
  /// invokes [loader] once and stores its result when generation is unchanged.
  Future<T> getOrFetch<T>(
    String key,
    Future<T> Function() loader, {
    required Iterable<String> tags,
    Duration ttl = const Duration(minutes: 2),
    String? uid,
    Object? scope,
    bool forceRefresh = false,
    bool cacheNull = true,
  }) {
    if (uid != null) ensureUser(uid);
    if (!forceRefresh) {
      final cached = getIfValid<T>(key, uid: uid, scope: scope);
      if (cached != null || (cacheNull && _entries.containsKey(key))) {
        return Future<T>.value(cached as T);
      }
    }

    final flightKey = '${uid ?? ''}|$key';
    if (!forceRefresh) {
      final existing = _inFlight[flightKey];
      if (existing != null) {
        return existing.then((value) => value as T);
      }
    }

    final startGen = _generation;
    late final Future<T> future;
    future = () async {
      try {
        final result = await loader();
        final shouldCache = result != null || cacheNull;
        if (_generation == startGen &&
            shouldCache &&
            (_activeUid == uid || uid == null)) {
          _entries[key] = _CacheEntry(
            value: result,
            tags: tags.toSet(),
            uid: uid,
            scope: scope,
            expiresAt: DateTime.now().add(ttl),
          );
        }
        return result;
      } finally {
        if (identical(_inFlight[flightKey], future)) {
          _inFlight.remove(flightKey);
        }
      }
    }();

    _inFlight[flightKey] = future;
    return future;
  }

  void invalidateKey(String key) {
    _generation++;
    _entries.remove(key);
    _inFlight.removeWhere((flightKey, _) => flightKey.endsWith('|$key'));
  }

  void invalidateTags(Iterable<String> tags) {
    final target = tags.toSet();
    if (target.isEmpty) return;
    _generation++;
    _entries.removeWhere(
      (_, entry) => entry.tags.any(target.contains),
    );
    _inFlight.clear();
  }

  void clear() {
    _generation++;
    _entries.clear();
    _inFlight.clear();
  }
}

final firestoreCacheProvider = Provider<FirestoreCache>((ref) => FirestoreCache());

/// Role codes stored in `user_roles/{uid}`. Queries must use the same scope as
/// the Firestore rules; otherwise a client query can be denied even when the
/// current user is allowed to read the individual documents.
abstract final class FsRoles {
  static const admin = 'ADMIN';
  static const doctor = 'TREATING_DOCTOR';
  static const receptionist = 'RECEPTIONIST';
  static const radiologyStaff = 'RADIOLOGY_STAFF';
  static const radiologist = 'RADIOLOGIST';
  static const patient = 'PATIENT';

  static const staff = <String>{
    admin,
    doctor,
    receptionist,
    radiologyStaff,
    radiologist,
  };

  /// Roles allowed to read every patient file without a filter. Treating
  /// doctors are scoped to their assigned patients; the inactive radiologist
  /// prototype is intentionally excluded, matching the rules.
  static const patientFullReaders = <String>{
    admin,
    receptionist,
    radiologyStaff,
  };

  /// Roles allowed to read every final report, independent of ownership.
  static const reportReaders = <String>{admin, doctor, receptionist};

  static Set<String> normalize(Object? value) {
    if (value is! List) return const <String>{};
    return value
        .map((code) => code.toString().trim().toUpperCase())
        .where((code) => code.isNotEmpty)
        .toSet();
  }

  static bool isStaff(Set<String> codes) => codes.any(staff.contains);

  static bool canReadAllPatients(Set<String> codes) =>
      codes.any(patientFullReaders.contains);

  static bool canReadReports(Set<String> codes) =>
      codes.any(reportReaders.contains);

  static bool isDoctor(Set<String> codes) =>
      codes.contains(doctor) || codes.contains(admin);

  static bool isPatient(Set<String> codes) => codes.contains(patient);
}

/// Reads the authoritative role codes for the signed-in user. Returns an empty
/// set when Firebase is unavailable so repositories keep their existing safe
/// empty/failure behaviour.
Future<Set<String>> currentFirestoreRoles(Ref ref) async {
  final db = ref.read(firestoreProvider);
  final uid = ref.read(firebaseAuthProvider)?.currentUser?.uid;
  if (db == null || uid == null) return const <String>{};
  final cache = ref.read(firestoreCacheProvider);
  return cache.getOrFetch<Set<String>>(
    'roles:$uid',
    () async {
      try {
        final snapshot = await db.collection(Fs.userRoles).doc(uid).get();
        return FsRoles.normalize(snapshot.data()?['codes']);
      } on Object catch (e) {
        debugBackend('role_codes', e);
        return const <String>{};
      }
    },
    tags: const [CacheTags.roles],
    ttl: const Duration(minutes: 2),
    uid: uid,
    scope: db,
  );
}

/// Patient IDs the current user may read according to the Firestore rules.
/// Used by list screens so a query never asks for documents outside its scope.
Future<List<String>> accessiblePatientIds(
  Ref ref, {
  int limit = 200,
}) async {
  final db = ref.read(firestoreProvider);
  final uid = ref.read(firebaseAuthProvider)?.currentUser?.uid;
  if (db == null || uid == null) return const <String>[];
  final roles = await currentFirestoreRoles(ref);
  if (!FsRoles.canReadAllPatients(roles) &&
      !FsRoles.isDoctor(roles) &&
      !FsRoles.isPatient(roles)) {
    return const <String>[];
  }
  final cache = ref.read(firestoreCacheProvider);
  return cache.getOrFetch<List<String>>(
    'accessible_patients:$uid:$limit',
    () async {
      Query<Map<String, dynamic>> query = db.collection(Fs.patients);
      if (!FsRoles.canReadAllPatients(roles)) {
        if (FsRoles.isDoctor(roles)) {
          query = query.where('active_doctor_ids', arrayContains: uid);
        } else {
          query = query.where('user_id', isEqualTo: uid);
        }
      }
      try {
        final snapshot = await query.limit(limit).get();
        return snapshot.docs.map((doc) => doc.id).toList(growable: false);
      } on Object catch (e) {
        debugBackend('accessible_patients', e);
        return const <String>[];
      }
    },
    tags: const [CacheTags.patients],
    ttl: const Duration(minutes: 2),
    uid: uid,
    scope: db,
  );
}

/// Converts Firestore/Firebase Auth errors into the app's existing Result type.
/// Only pre-approved, safe messages reach the UI.
Future<Result<T>> runFirestore<T>(Future<T> Function() operation) async {
  try {
    return Success(await operation());
  } on UserFacingAuthException catch (e) {
    debugBackend('user_facing', e.cause ?? e);
    return Err(AuthFailure(e.userMessage));
  } on FirebaseAuthException catch (e) {
    debugBackend('firebase_auth', e);
    return Err(AuthFailure(safeFirebaseAuthMessage(e)));
  } on FirebaseException catch (e) {
    debugBackend('firebase', e);
    if (_isNetworkCode(e.code)) {
      return const Err(AuthFailure(AuthMessages.noInternet));
    }
    if (e.code == 'permission-denied') {
      return Err(PermissionFailure(AuthMessages.permissionDenied));
    }
    if (e.code == 'unavailable' ||
        e.code == 'deadline-exceeded' ||
        e.code == 'internal' ||
        e.code == 'resource-exhausted') {
      return const Err(AuthFailure(AuthMessages.serverUnavailable));
    }
    return const Err(UnexpectedFailure(AuthMessages.unexpected));
  } on Object catch (e) {
    debugBackend('firestore_unexpected', e);
    if (_isNetworkText(e.toString())) {
      return const Err(AuthFailure(AuthMessages.noInternet));
    }
    return const Err(UnexpectedFailure(AuthMessages.unexpected));
  }
}

String safeFirebaseAuthMessage(FirebaseAuthException error) {
  final code = error.code.toLowerCase();
  final text = (error.message ?? '').toLowerCase();
  if (code.contains('network') || _isNetworkText(text)) {
    return AuthMessages.noInternet;
  }
  if (code.contains('too-many-requests') || code.contains('rate-limit') ||
      text.contains('too many requests')) {
    return AuthMessages.verificationResendLimit;
  }
  if (code == 'quota-exceeded') {
    return AuthMessages.emailQuotaExceeded;
  }
  if (code == 'email-already-in-use' || text.contains('already in use')) {
    return AuthMessages.emailAlreadyRegistered;
  }
  if (code == 'weak-password') return AuthMessages.weakPassword;
  if (code == 'invalid-email') return AuthMessages.emailInvalid;
  // Firebase uses `invalid-credential` for both an unknown account and a
  // wrong password. Keep one generic message to avoid account enumeration.
  if (code == 'wrong-password' || text.contains('wrong password')) {
    return AuthMessages.wrongPassword;
  }
  if (code == 'user-not-found' || code == 'invalid-login-credentials') {
    return AuthMessages.invalidCredentials;
  }
  if (code == 'user-disabled') return AuthMessages.disabled;
  if (code == 'invalid-action-code' || code == 'expired-action-code') {
    return AuthMessages.recoveryExpired;
  }
  if (text.contains('invalid') || text.contains('credential')) {
    return AuthMessages.invalidCredentials;
  }
  return AuthMessages.unexpected;
}

bool _isNetworkCode(String code) =>
    code == 'unavailable' ||
    code == 'deadline-exceeded' ||
    code.contains('network');

bool _isNetworkText(String text) {
  final lower = text.toLowerCase();
  return lower.contains('failed host lookup') ||
      lower.contains('network is unreachable') ||
      lower.contains('connection refused') ||
      lower.contains('connection reset') ||
      lower.contains('timed out') ||
      lower.contains('failed to fetch');
}

/// Logs technical details for developers only; never shown in the UI.
/// Sensitive values are redacted before reaching the debug console.
void debugBackend(String tag, Object error, {String? context}) {
  if (!kDebugMode) return;
  var text = error.toString();
  text = text.replaceAllMapped(
    RegExp(
      r'(password|passwd|token|secret|api[_-]?key|publishable[_-]?key)\s*[:=]\s*\S+',
      caseSensitive: false,
    ),
    (match) => '${match.group(1)}=[redacted]',
  );
  text = text.replaceAllMapped(
    RegExp(r'\b[\w.+-]+@[\w.-]+\.\w+\b'),
    (_) => '[email]',
  );
  debugPrint(
    '[SALEEM:$tag] ${error.runtimeType}: $text${context == null ? '' : ' | $context'}',
  );
}

String datePart(Object? value) {
  if (value == null) return '—';
  final text = value.toString();
  return text.length >= 10 ? text.substring(0, 10) : text;
}

String nowIso() => DateTime.now().toUtc().toIso8601String();

String? isoText(Object? value) {
  if (value == null) return null;
  if (value is Timestamp) return value.toDate().toIso8601String();
  return value.toString();
}

Map<String, dynamic> asMap(Object? value) {
  if (value == null) return const <String, dynamic>{};
  if (value is Map) return Map<String, dynamic>.from(value);
  return const <String, dynamic>{};
}

List<Map<String, dynamic>> mapList(Object? value) {
  if (value is! List) return const <Map<String, dynamic>>[];
  return value
      .whereType<Map>()
      .map((e) => Map<String, dynamic>.from(e))
      .toList(growable: false);
}

Future<String> nextNumber(
  FirebaseFirestore db, {
  required String sequenceKey,
  required String prefix,
}) {
  final ref = db.collection(Fs.numberSequences).doc(sequenceKey);
  final year = DateTime.now().year.toString();
  return db.runTransaction((tx) async {
    final snapshot = await tx.get(ref);
    final last = (snapshot.data()?['last_value'] as num?)?.toInt() ?? 0;
    final next = last + 1;
    final data = <String, dynamic>{
      'sequence_key': sequenceKey,
      'prefix': prefix,
      'last_value': next,
      'updated_at': nowIso(),
      if (!snapshot.exists) 'created_at': nowIso(),
    };
    if (snapshot.exists) {
      tx.update(ref, data);
    } else {
      tx.set(ref, data);
    }
    return '$prefix-$year-${next.toString().padLeft(6, '0')}';
  });
}

Future<void> writeAudit(
  FirebaseFirestore db, {
  required String actorId,
  required String action,
  required String entityType,
  String? entityId,
  String? patientId,
  Map<String, dynamic> after = const <String, dynamic>{},
}) async {
  await db.collection(Fs.auditLogs).add(<String, dynamic>{
    'actor_user_id': actorId,
    'action': action,
    'entity_type': entityType,
    'entity_id': entityId,
    'patient_id': patientId,
    'outcome': 'SUCCESS',
    'after_data': after,
    'occurred_at': nowIso(),
  });
}

/// Every exam status change is recorded in the append-only history collection
/// and stamps `status_changed_at`, matching the SQL trigger behaviour.
Future<void> changeExamStatus(
  FirebaseFirestore db, {
  required String examId,
  required String status,
  required String actorId,
  String? notes,
}) async {
  final examRef = db.collection(Fs.exams).doc(examId);
  final batch = db.batch();
  final update = <String, dynamic>{
    'status': status,
    'status_changed_at': nowIso(),
    'updated_at': nowIso(),
    'notes': ?notes,
  };
  batch.update(examRef, update);
  batch.set(db.collection(Fs.examStatusHistory).doc(), <String, dynamic>{
    'examination_id': examId,
    'from_status': null,
    'to_status': status,
    'changed_by': actorId,
    'changed_at': nowIso(),
    'created_at': nowIso(),
  });
  await batch.commit();
}

bool isUuid(String value) => RegExp(
      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-'
      r'[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
    ).hasMatch(value.trim());
