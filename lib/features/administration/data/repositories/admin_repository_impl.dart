import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/firebase/firestore_paths.dart';
import '../../../authentication/domain/entities/auth_account_status.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../domain/entities/system_user.dart';
import '../../domain/repositories/admin_repository.dart';

class AdminRepositoryImpl implements AdminRepository {
  AdminRepositoryImpl(this._ref);

  final Ref _ref;

  FirebaseFirestore? get _db => _ref.read(firestoreProvider);
  String? get _uid => _ref.read(firebaseAuthProvider)?.currentUser?.uid;
  FirestoreCache get _cache => _ref.read(firestoreCacheProvider);

  static const Map<UserRole, String> _roleCodes = {
    UserRole.admin: 'ADMIN',
    UserRole.receptionist: 'RECEPTIONIST',
    UserRole.radiology: 'RADIOLOGY_STAFF',
    UserRole.doctor: 'TREATING_DOCTOR',
  };

  @override
  Future<List<SystemUser>> getUsers() async {
    final db = _db;
    if (db == null) return const [];
    return _cache.getOrFetch<List<SystemUser>>(
      'users:list',
      () async {
        try {
          final snapshot = await db
              .collection(Fs.users)
              .orderBy('full_name')
              .limit(200)
              .get();
          _cache.put<Map<String, String>>(
            'admin:user_names',
            {
              for (final doc in snapshot.docs)
                doc.id: (doc.data()['full_name'] as String? ?? '—'),
            },
            tags: const [CacheTags.users],
            ttl: const Duration(minutes: 2),
            uid: _uid,
            scope: db,
          );
          final codes = await _roleCodesByUser(db);
          final patientUserIds = snapshot.docs
              .where(
                (doc) => (codes[doc.id] ?? const <String>[]).contains('PATIENT'),
              )
              .map((doc) => doc.id)
              .toList();
          final livePatientNames =
              await _patientNamesByUser(db, patientUserIds);
          return snapshot.docs
              .where((doc) => doc.data()['status'] != 'DISABLED')
              .map((doc) {
                final userCodes = codes[doc.id] ?? const <String>[];
                final mapped = _mapUser(
                  <String, dynamic>{'id': doc.id, ...doc.data()},
                  userCodes,
                );
                // The patient file is the source of truth for a patient's name.
                // Receptionist edits update `patients`, not the older `users` copy.
                final liveName = livePatientNames[doc.id];
                if (userCodes.contains('PATIENT') &&
                    liveName != null &&
                    liveName.trim().isNotEmpty) {
                  mapped.name = liveName;
                }
                return mapped;
              })
              .toList(growable: false);
        } on Object catch (e) {
          debugBackend('admin_users', e);
          return const [];
        }
      },
      tags: const [CacheTags.users],
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<List<AuditLog>> getAuditLogs() async {
    final db = _db;
    if (db == null) return const [];
    return _cache.getOrFetch<List<AuditLog>>(
      'audit_logs',
      () async {
        try {
          final snapshot = await db
              .collection(Fs.auditLogs)
              .orderBy('occurred_at', descending: true)
              .limit(100)
              .get();
          final names = await _userNames(db);
          return snapshot.docs
              .map(
                (doc) => _mapAudit(
                  <String, dynamic>{'id': doc.id, ...doc.data()},
                  names,
                ),
              )
              .toList(growable: false);
        } on Object catch (e) {
          debugBackend('admin_audit', e);
          return const [];
        }
      },
      tags: const [CacheTags.audit],
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<Result<SystemUser>> addUser({
    required String name,
    required UserRole role,
    required String phone,
    required String email,
    required String password,
  }) async {
    final db = _db;
    if (db == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    if (name.trim().isEmpty ||
        phone.trim().isEmpty ||
        email.trim().isEmpty ||
        password.isEmpty) {
      return const Err(ValidationFailure('يرجى تعبئة جميع الحقول.'));
    }
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email.trim())) {
      return const Err(ValidationFailure(AuthMessages.emailInvalid));
    }
    if (role == UserRole.patient || role == UserRole.radiologist) {
      return const Err(ValidationFailure('هذا الدور غير متاح للإنشاء من هذه الشاشة.'));
    }

    final phoneNumber = phone.trim();
    final address = email.trim().toLowerCase();

    // users.phone was UNIQUE in SQL. Firestore has no unique constraint, so
    // check before creating the Firebase Auth identity.
    final duplicateCheck = await runFirestore(() async {
      return await db
          .collection(Fs.users)
          .where('phone', isEqualTo: phoneNumber)
          .limit(1)
          .get();
    });
    switch (duplicateCheck) {
      case Err(:final failure):
        return Err(failure);
      case Success(:final value):
        if (value.docs.isNotEmpty) {
          return const Err(ValidationFailure('رقم الهاتف مستخدم لمستخدم آخر.'));
        }
    }

    final authLookup =
        await _ref.read(authRepositoryProvider).findAuthAccount(address);
    if (authLookup case Err(:final failure)) return Err(failure);
    final AuthAccountStatus? existingAuth = switch (authLookup) {
      Success(:final value) => value,
      Err() => null,
    };

    String uid;
    if (existingAuth == null) {
      // A stale profile without an Auth identity cannot be linked safely.
      final emailCheck = await runFirestore(() async {
        return await db
            .collection(Fs.users)
            .where('email', isEqualTo: address)
            .limit(1)
            .get();
      });
      switch (emailCheck) {
        case Err(:final failure):
          return Err(failure);
        case Success(:final value):
          if (value.docs.isNotEmpty) {
            return const Err(
              ValidationFailure(
                'هذا البريد مرتبط بملف مستخدم قديم بدون حساب مصادقة. '
                'احذف الملف القديم ثم أعد المحاولة.',
              ),
            );
          }
      }

      // signUp uses the secondary `saleem-provisioning` app, so the signed-in
      // administrator's session is never replaced.
      final account = await _ref.read(authRepositoryProvider).signUp(
            email: address,
            password: password,
            fullName: name.trim(),
            reuseExistingWithSamePassword: true,
          );
      switch (account) {
        case Err(:final failure):
          return Err(failure);
        case Success(:final value):
          final newUid = value.userId;
          if (newUid == null || newUid.isEmpty) {
            return const Err(AuthFailure(AuthMessages.notActivated));
          }
          uid = newUid;
      }
    } else {
      uid = existingAuth.userId;
    }

    return runFirestore(() async {
      final userRef = db.collection(Fs.users).doc(uid);
      final snapshot = await userRef.get();
      final created = nowIso();
      if (snapshot.data() == null) {
        await userRef.set(<String, dynamic>{
          'id': uid,
          'email': address,
          'full_name': name.trim(),
          'phone': phoneNumber,
          'account_type': 'HUMAN',
          'status': 'ACTIVE',
          'must_change_password': false,
          'failed_login_count': 0,
          'created_at': created,
          'updated_at': created,
        });
      } else {
        await userRef.update(<String, dynamic>{
          'email': address,
          'full_name': name.trim(),
          'phone': phoneNumber,
          'status': 'ACTIVE',
          'updated_at': created,
        });
      }

      final roleCode = _roleCodes[role] ?? 'RECEPTIONIST';
      await db.collection(Fs.userRoles).doc(uid).set(<String, dynamic>{
        'user_id': uid,
        'codes': <String>[roleCode],
        'assigned_by': _uid ?? uid,
        'assigned_at': created,
        'updated_at': created,
      });
      await db.collection(Fs.emailLookup).doc(address).set(<String, dynamic>{
        'user_id': uid,
        'email': address,
        'email_verified': existingAuth?.emailConfirmed ?? false,
        'updated_at': created,
      });
      await writeAudit(
        db,
        actorId: _uid ?? uid,
        action: 'USER_CREATE',
        entityType: 'USER',
        entityId: uid,
        after: <String, dynamic>{'email': address, 'role': roleCode},
      );

      _cache.invalidateTags(
        const [CacheTags.users, CacheTags.doctors, CacheTags.audit],
      );
      final saved = await userRef.get();
      final savedData = saved.data() ??
          <String, dynamic>{
            'email': address,
            'full_name': name.trim(),
            'status': 'ACTIVE',
          };
      final codes = await _codesForUser(db, uid);
      return _mapUser(
        <String, dynamic>{'id': uid, ...savedData},
        codes,
      );
    });
  }

  @override
  Future<Result<SystemUser>> updateUser({
    required String userId,
    required String name,
    required UserRole role,
    required String email,
    String? newPassword,
  }) async {
    final db = _db;
    if (db == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    if (name.trim().isEmpty || email.trim().isEmpty) {
      return const Err(ValidationFailure('يرجى تعبئة جميع الحقول.'));
    }
    if (role == UserRole.radiologist) {
      return const Err(ValidationFailure('هذا الدور غير متاح من هذه الشاشة.'));
    }

    return runFirestore(() async {
      final userRef = db.collection(Fs.users).doc(userId);
      final snapshot = await userRef.get();
      final data = snapshot.data();
      if (data == null) {
        throw const UserFacingAuthException('المستخدم غير موجود.');
      }

      final roleSnap = await db.collection(Fs.userRoles).doc(userId).get();
      final currentCodes = (roleSnap.data()?['codes'] as List? ?? const <Object>[])
          .map((e) => e.toString().trim().toUpperCase())
          .toList();
      final currentlyPatient = currentCodes.contains('PATIENT');
      if (currentlyPatient && role != UserRole.patient) {
        throw const UserFacingAuthException(
          'لا يمكن ترقية حساب مريض إلى دور آخر.',
        );
      }
      if (role == UserRole.patient && !currentlyPatient) {
        throw const UserFacingAuthException(
          'لا يمكن تحويل حساب إلى مريض من هذه الشاشة.',
        );
      }

      final address = email.trim().toLowerCase();
      final oldEmail = (data['email'] as String?)?.trim().toLowerCase();
      // Firebase Auth owns the sign-in email. Changing it requires a
      // privileged SDK write, which this Spark-era client deliberately does
      // not contain. Keep Firestore in sync with Auth instead of silently
      // creating an account that can no longer sign in.
      if (oldEmail != null && oldEmail.isNotEmpty && oldEmail != address) {
        throw const UserFacingAuthException(
          'تغيير البريد الإلكتروني غير متاح من هذه الشاشة مع Firebase Auth. '
          'أنشئ حسابًا جديدًا بالبريد المطلوب ثم انقل الصلاحيات.',
        );
      }

      final roleCode = currentlyPatient && role == UserRole.patient
          ? 'PATIENT'
          : _roleCodes[role] ?? 'RECEPTIONIST';
      final updatedAt = nowIso();
      await userRef.update(<String, dynamic>{
        'full_name': name.trim(),
        'updated_at': updatedAt,
      });
      await db.collection(Fs.userRoles).doc(userId).set(<String, dynamic>{
        'user_id': userId,
        'codes': <String>[roleCode],
        'assigned_by': _uid ?? userId,
        'assigned_at': updatedAt,
        'updated_at': updatedAt,
      });
      final previousLookup =
          await db.collection(Fs.emailLookup).doc(address).get();
      await db.collection(Fs.emailLookup).doc(address).set(<String, dynamic>{
        'user_id': userId,
        'email': address,
        'email_verified': previousLookup.data()?['email_verified'] == true,
        'updated_at': updatedAt,
      });

      // Firebase Auth does not allow a client to set another user's password.
      // The admin form keeps its field, but the change is completed through
      // the user's password-reset email instead of a privileged SDK write.
      if (newPassword != null && newPassword.trim().isNotEmpty) {
        final reset =
            await _ref.read(authRepositoryProvider).requestPasswordReset(address);
        if (reset case Err(:final failure)) {
          throw UserFacingAuthException(failure.message, cause: failure);
        }
      }

      await writeAudit(
        db,
        actorId: _uid ?? userId,
        action: 'USER_UPDATE',
        entityType: 'USER',
        entityId: userId,
        after: <String, dynamic>{'email': address, 'role': roleCode},
      );

      _cache.invalidateTags(const [
        CacheTags.users,
        CacheTags.doctors,
        CacheTags.roles,
        CacheTags.patients,
        CacheTags.audit,
      ]);
      final saved = await userRef.get();
      final savedData = saved.data() ??
          <String, dynamic>{
            'email': address,
            'full_name': name.trim(),
            'status': 'ACTIVE',
          };
      return _mapUser(
        <String, dynamic>{'id': userId, ...savedData},
        <String>[roleCode],
      );
    });
  }

  @override
  Future<Result<SystemUser>> toggleStatus(String userId) async {
    final db = _db;
    if (db == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final userRef = db.collection(Fs.users).doc(userId);
      final snapshot = await userRef.get();
      final data = snapshot.data();
      if (data == null) {
        throw const UserFacingAuthException('المستخدم غير موجود.');
      }
      final next = data['status'] == 'ACTIVE' ? 'SUSPENDED' : 'ACTIVE';
      await userRef.update(<String, dynamic>{
        'status': next,
        'updated_at': nowIso(),
      });
      await writeAudit(
        db,
        actorId: _uid ?? userId,
        action: 'USER_STATUS',
        entityType: 'USER',
        entityId: userId,
        after: <String, dynamic>{'status': next},
      );
      _cache.invalidateTags(const [
        CacheTags.users,
        CacheTags.doctors,
        CacheTags.roles,
        CacheTags.audit,
      ]);
      return _mapUser(
        <String, dynamic>{'id': userId, ...data, 'status': next},
        await _codesForUser(db, userId),
      );
    });
  }

  @override
  Future<Result<void>> deleteUser(String userId) async {
    final db = _db;
    if (db == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    if (_uid == userId) {
      return const Err(ValidationFailure('لا يمكنك حذف حسابك الحالي.'));
    }
    return runFirestore<void>(() async {
      final userRef = db.collection(Fs.users).doc(userId);
      final snapshot = await userRef.get();
      if (snapshot.data() == null) {
        throw const UserFacingAuthException('المستخدم غير موجود.');
      }
      await userRef.update(<String, dynamic>{
        'status': 'DISABLED',
        'updated_at': nowIso(),
      });
      await writeAudit(
        db,
        actorId: _uid ?? userId,
        action: 'USER_DISABLE',
        entityType: 'USER',
        entityId: userId,
      );
      _cache.invalidateTags(const [
        CacheTags.users,
        CacheTags.doctors,
        CacheTags.roles,
        CacheTags.audit,
      ]);
    });
  }

  @override
  Future<void> addLog(AuditLog log) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) return;
    await db.collection(Fs.auditLogs).add(<String, dynamic>{
      'actor_user_id': uid,
      'action': log.action,
      'entity_type': 'OTHER',
      'after_data': <String, dynamic>{'target': log.target},
      'occurred_at': nowIso(),
    });
    _cache.invalidateTags(const [CacheTags.audit]);
  }

  AuditLog _mapAudit(
    Map<String, dynamic> row,
    Map<String, String> names,
  ) {
    final after = asMap(row['after_data']);
    final reportNumber = after['report_number'] as String?;
    return AuditLog(
      id: (row['id'] as String?) ?? '—',
      user: names[row['actor_user_id'] as String?] ??
          row['actor_role'] as String? ??
          'النظام',
      action: row['action'] as String? ?? '',
      target: row['entity_id'] as String? ??
          reportNumber ??
          row['entity_type'] as String? ??
          '—',
      time: datePart(isoText(row['occurred_at']) ?? ''),
    );
  }

  Future<List<String>> _codesForUser(
    FirebaseFirestore db,
    String userId,
  ) async {
    try {
      final snapshot = await db.collection(Fs.userRoles).doc(userId).get();
      final codes = snapshot.data()?['codes'] as List? ?? const <Object>[];
      return codes.map((e) => e.toString().trim().toUpperCase()).toList();
    } on Object catch (e) {
      debugBackend('admin_user_roles', e);
      return const <String>[];
    }
  }

  Future<Map<String, List<String>>> _roleCodesByUser(
    FirebaseFirestore db,
  ) async {
    try {
      final snapshot = await db.collection(Fs.userRoles).limit(200).get();
      return {
        for (final doc in snapshot.docs)
          doc.id: (doc.data()['codes'] as List? ?? const <Object>[])
              .map((e) => e.toString().trim().toUpperCase())
              .toList(),
      };
    } on Object catch (e) {
      debugBackend('admin_roles_read', e);
      return const {};
    }
  }

  Future<Map<String, String>> _userNames(FirebaseFirestore db) async {
    return _cache.getOrFetch<Map<String, String>>(
      'admin:user_names',
      () async {
        try {
          final snapshot = await db.collection(Fs.users).limit(200).get();
          return {
            for (final doc in snapshot.docs)
              doc.id: (doc.data()['full_name'] as String? ?? '—'),
          };
        } on Object catch (e) {
          debugBackend('admin_names_read', e);
          return const {};
        }
      },
      tags: const [CacheTags.users],
      uid: _uid,
      scope: db,
    );
  }

  Future<Map<String, String>> _patientNamesByUser(
    FirebaseFirestore db,
    List<String> userIds,
  ) async {
    if (userIds.isEmpty) return const <String, String>{};
    final names = <String, String>{};
    for (var start = 0; start < userIds.length; start += 10) {
      final chunk = userIds.sublist(
        start,
        (start + 10 < userIds.length) ? start + 10 : userIds.length,
      );
      try {
        final snapshot = await db
            .collection(Fs.patients)
            .where('user_id', whereIn: chunk)
            .get();
        for (final doc in snapshot.docs) {
          final uid = doc.data()['user_id'] as String?;
          final name = doc.data()['full_name'] as String?;
          if (uid != null && name != null && name.trim().isNotEmpty) {
            names[uid] = name;
          }
        }
      } on Object catch (e) {
        debugBackend('admin_patient_names_read', e);
      }
    }
    return names;
  }

  SystemUser _mapUser(Map<String, dynamic> row, List<String> codes) {
    return SystemUser(
      id: row['id'] as String,
      name: row['full_name'] as String? ?? '—',
      role: _role(codes),
      status: row['status'] == 'ACTIVE' ? 'active' : 'inactive',
      lastLogin: datePart(isoText(row['last_login_at']) ?? ''),
      email: row['email'] as String? ?? '',
    );
  }

  UserRole _role(List<String> codes) {
    const ordered = <String, UserRole>{
      'ADMIN': UserRole.admin,
      'TREATING_DOCTOR': UserRole.doctor,
      'RECEPTIONIST': UserRole.receptionist,
      'RADIOLOGY_STAFF': UserRole.radiology,
      'RADIOLOGIST': UserRole.radiologist,
      'PATIENT': UserRole.patient,
    };
    for (final entry in ordered.entries) {
      if (codes.contains(entry.key)) return entry.value;
    }
    return UserRole.receptionist;
  }
}
