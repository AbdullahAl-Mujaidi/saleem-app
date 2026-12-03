import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/injection.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/firebase/firestore_paths.dart';
import '../../../authentication/domain/entities/auth_account_status.dart';
import '../../domain/entities/patient.dart';
import '../../domain/repositories/patient_repository.dart';

class PatientRepositoryImpl implements PatientRepository {
  PatientRepositoryImpl(this._ref);

  final Ref _ref;

  FirebaseFirestore? get _db => _ref.read(firestoreProvider);
  String? get _uid => _ref.read(firebaseAuthProvider)?.currentUser?.uid;
  FirestoreCache get _cache => _ref.read(firestoreCacheProvider);

  @override
  Future<List<Patient>> getPatients() async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) return const [];
    return _cache.getOrFetch<List<Patient>>(
      'patients:list',
      () async {
        final roles = await currentFirestoreRoles(_ref);
        Query<Map<String, dynamic>> query = db.collection(Fs.patients);
        if (!FsRoles.canReadAllPatients(roles)) {
          if (FsRoles.isDoctor(roles)) {
            query = query.where('active_doctor_ids', arrayContains: uid);
          } else if (FsRoles.isPatient(roles)) {
            query = query.where('user_id', isEqualTo: uid);
          } else {
            return const [];
          }
        }
        final snapshot = await query
            .orderBy('created_at', descending: true)
            .limit(200)
            .get();
        final rows = snapshot.docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList();
        final ids = rows.map((row) => row['id'] as String).toList(growable: false);
        if (rows.length < 200) {
          _cache.put<List<String>>(
            'accessible_patients:$uid:200',
            ids,
            tags: const [CacheTags.patients],
            ttl: const Duration(minutes: 2),
            uid: uid,
            scope: db,
          );
        }
        final names = await _userNames(db, roles, uid);
        final exams = await _examsForPatients(db, ids);
        return rows
            .map((row) => _mapPatient(row, names, exams))
            .toList(growable: false);
      },
      tags: const [CacheTags.patients],
      uid: uid,
      scope: db,
    );
  }

  @override
  Future<List<DoctorOption>> getDoctors() async {
    final db = _db;
    if (db == null) return const [];
    return _cache.getOrFetch<List<DoctorOption>>(
      'doctors:list',
      () async {
        try {
          final profiles = await db
              .collection(Fs.doctorProfiles)
              .limit(100)
              .get();
          final userSnapshots = await Future.wait(
            profiles.docs.map(
              (doc) => db.collection(Fs.users).doc(doc.id).get(),
            ),
          );
          final doctors = <DoctorOption>[];
          for (var i = 0; i < profiles.docs.length; i++) {
            final doc = profiles.docs[i];
            final data = doc.data();
            final user = userSnapshots[i];
            if (user.data()?['status'] != 'ACTIVE') continue;
            final name = user.data()?['full_name'] as String? ?? doc.id;
            final specialty = data['specialty'] as String? ?? '';
            doctors.add(
              DoctorOption(
                id: doc.id,
                name: specialty.trim().isEmpty ? name : '$name — $specialty',
              ),
            );
          }
          doctors.sort((a, b) => a.name.compareTo(b.name));
          return doctors;
        } on Object catch (e) {
          debugBackend('doctor_list', e);
          return const [];
        }
      },
      tags: const [CacheTags.doctors],
      ttl: const Duration(minutes: 5),
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<String?> getAssignedDoctor(String patientId) async {
    final db = _db;
    if (db == null) return null;
    return _cache.getOrFetch<String?>(
      'assigned_doctor:$patientId',
      () async {
        try {
          final snapshot = await db
              .collection(Fs.assignments)
              .where('patient_id', isEqualTo: patientId)
              .where('is_active', isEqualTo: true)
              .orderBy('assigned_at', descending: true)
              .limit(1)
              .get();
          return snapshot.docs.isEmpty
              ? null
              : snapshot.docs.first.data()['doctor_id'] as String?;
        } on Object catch (e) {
          debugBackend('assigned_doctor', e);
          return null;
        }
      },
      tags: const [CacheTags.patients],
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<Result<void>> assignDoctor({
    required String patientId,
    required String doctorId,
  }) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final previous = await db
          .collection(Fs.assignments)
          .where('patient_id', isEqualTo: patientId)
          .where('is_active', isEqualTo: true)
          .get();
      final batch = db.batch();
      for (final doc in previous.docs) {
        batch.update(doc.reference, <String, dynamic>{
          'is_active': false,
          'ended_at': nowIso(),
        });
      }
      batch.set(db.collection(Fs.assignments).doc(), <String, dynamic>{
        'patient_id': patientId,
        'doctor_id': doctorId,
        'assigned_by': uid,
        'assigned_at': nowIso(),
        'is_active': true,
        'created_at': nowIso(),
      });
      batch.update(db.collection(Fs.patients).doc(patientId), <String, dynamic>{
        'active_doctor_ids': FieldValue.arrayUnion(<String>[doctorId]),
        'updated_at': nowIso(),
      });
      await batch.commit();
      await writeAudit(
        db,
        actorId: uid,
        action: 'DOCTOR_ASSIGN',
        entityType: 'PATIENT',
        entityId: patientId,
        patientId: patientId,
        after: <String, dynamic>{'doctor_id': doctorId},
      );
      _cache.invalidateTags(const [CacheTags.patients, CacheTags.audit]);
    });
  }

  @override
  Future<Patient?> getById(String id) async {
    final db = _db;
    if (db == null) return null;
    final cachedList = _cache.getIfValid<List<Patient>>(
      'patients:list',
      uid: _uid,
      scope: db,
    );
    if (cachedList != null) {
      for (final patient in cachedList) {
        if (patient.id == id) return patient;
      }
    }
    return _cache.getOrFetch<Patient?>(
      'patient:$id',
      () async {
        try {
          final snapshot = await db.collection(Fs.patients).doc(id).get();
          final data = snapshot.data();
          if (data == null || data.isEmpty) return null;
          final row = <String, dynamic>{'id': snapshot.id, ...data};
          final exams = await _examsForPatients(db, <String>[id]);
          final roles = await currentFirestoreRoles(_ref);
          return _mapPatient(row, await _userNames(db, roles, _uid), exams);
        } on Object catch (e) {
          debugBackend('patient_read', e);
          return null;
        }
      },
      tags: const [CacheTags.patients],
      uid: _uid,
      scope: db,
      cacheNull: false,
    );
  }

  @override
  Future<Result<Patient>> register({
    required String name,
    required String dob,
    required String gender,
    required String phone,
    String? email,
    required String registeredBy,
  }) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final patientRef = db.collection(Fs.patients).doc();
      String fileNumber;
      await db.runTransaction((tx) async {
        final seqRef = db.collection(Fs.numberSequences).doc(
              'PATIENT_FILE_${DateTime.now().year}',
            );
        final seq = await tx.get(seqRef);
        final last = (seq.data()?['last_value'] as num?)?.toInt() ?? 0;
        final next = last + 1;
        fileNumber =
            'SLM-${DateTime.now().year}-${next.toString().padLeft(6, '0')}';
        final seqData = <String, dynamic>{
          'sequence_key': seqRef.id,
          'prefix': 'SLM',
          'last_value': next,
          'updated_at': nowIso(),
          if (!seq.exists) 'created_at': nowIso(),
        };
        if (seq.exists) {
          tx.update(seqRef, seqData);
        } else {
          tx.set(seqRef, seqData);
        }
        final createdAt = nowIso();
        tx.set(patientRef, <String, dynamic>{
          'file_number': fileNumber,
          'user_id': null,
          'full_name': name.trim(),
          'date_of_birth': dob.trim().isEmpty ? null : dob.trim(),
          'sex': gender == 'أنثى' || gender.toLowerCase() == 'female'
              ? 'FEMALE'
              : 'MALE',
          'national_id': null,
          'phone': phone.trim(),
          'email': email == null || email.trim().isEmpty ? null : email.trim(),
          'address': null,
          'status': 'ACTIVE',
          'registered_by': uid,
          'created_at': createdAt,
          'updated_at': createdAt,
          'active_doctor_ids': <String>[],
        });
        tx.set(db.collection(Fs.medicalRecords).doc(), <String, dynamic>{
          'patient_id': patientRef.id,
          'created_at': createdAt,
        });
        tx.set(db.collection(Fs.auditLogs).doc(), <String, dynamic>{
          'actor_user_id': uid,
          'action': 'PATIENT_REGISTER',
          'entity_type': 'PATIENT',
          'entity_id': patientRef.id,
          'patient_id': patientRef.id,
          'outcome': 'SUCCESS',
          'after_data': <String, dynamic>{'file_number': fileNumber},
          'occurred_at': createdAt,
        });
      });
      _cache.invalidateTags(const [CacheTags.patients, CacheTags.audit]);
      final created = await getById(patientRef.id);
      if (created == null) {
        throw StateError('Patient was created but could not be read back');
      }
      return created;
    });
  }

  @override
  Future<Result<Patient>> updateBasic(Patient patient) async {
    final db = _db;
    if (db == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      await db.collection(Fs.patients).doc(patient.id).update(<String, dynamic>{
        'full_name': patient.name,
        'date_of_birth': patient.dob,
        'sex': patient.gender == 'أنثى' || patient.gender.toLowerCase() == 'female'
            ? 'FEMALE'
            : 'MALE',
        'phone': patient.phone,
        'email': patient.email?.trim().isEmpty ?? true ? null : patient.email!.trim(),
        'updated_at': nowIso(),
      });
      _cache.invalidateTags(const [CacheTags.patients, CacheTags.audit]);
      final updated = await getById(patient.id);
      if (updated == null) throw StateError('Patient could not be read back');
      return updated;
    });
  }

  @override
  Future<Result<String>> ensurePatientAccount({
    required String patientId,
    required String email,
    String? fullName,
  }) async {
    final db = _db;
    if (db == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    final address = email.trim().toLowerCase();
    final existing = await getById(patientId);

    final authLookup =
        await _ref.read(authRepositoryProvider).findAuthAccount(address);
    if (authLookup case Err(:final failure)) return Err(failure);
    final AuthAccountStatus? existingAuth = switch (authLookup) {
      Success(:final value) => value,
      Err() => null,
    };

    final String? userId;
    if (existing?.userId != null && existing!.userId!.isNotEmpty) {
      userId = existing.userId;
    } else if (existingAuth != null) {
      userId = existingAuth.userId;
    } else {
      final emailOwner = await runFirestore(() async {
        return await db
            .collection(Fs.users)
            .where('email', isEqualTo: address)
            .limit(1)
            .get();
      });
      switch (emailOwner) {
        case Err(:final failure):
          return Err(failure);
        case Success(:final value):
          if (value.docs.isNotEmpty) {
            return const Err(
              ValidationFailure(
                'هذا البريد مرتبط بملف مستخدم قديم. احذف الملف القديم ثم أعد المحاولة.',
              ),
            );
          }
      }

      final account = await _ref.read(authRepositoryProvider).signUp(
            email: address,
            password: address,
            fullName: fullName?.trim() ?? '',
            reuseExistingWithSamePassword: true,
          );
      switch (account) {
        case Err(:final failure):
          return Err(failure);
        case Success(:final value):
          userId = value.userId;
      }
    }

    if (userId == null || userId.isEmpty) {
      return const Err(
        AuthFailure('تعذر تحديد حساب المريض. حاول إنشاء الحساب مرة أخرى.'),
      );
    }
    final resolvedUserId = userId;

    return runFirestore(() async {
      final patientRef = db.collection(Fs.patients).doc(patientId);
      final patient = await patientRef.get();
      final data = patient.data();
      if (data == null) {
        throw const UserFacingAuthException('ملف المريض غير موجود.');
      }
      final linked = data['user_id'] as String?;
      if (linked != null && linked.isNotEmpty && linked != resolvedUserId) {
        throw const UserFacingAuthException(
          'هذا البريد الإلكتروني مرتبط بمريض آخر. استخدم بريدًا مختلفًا.',
        );
      }
      if (linked == null || linked.isEmpty) {
        await patientRef.update(<String, dynamic>{
          'user_id': resolvedUserId,
          'updated_at': nowIso(),
        });
      }
      final uid = _uid;
      if (uid != null) {
        await writeAudit(
          db,
          actorId: uid,
          action: 'PATIENT_ACCOUNT',
          entityType: 'PATIENT',
          entityId: patientId,
          patientId: patientId,
          after: <String, dynamic>{'email': address, 'user_id': resolvedUserId},
        );
      }
      _cache.invalidateTags(
        const [CacheTags.patients, CacheTags.users, CacheTags.audit],
      );
      return resolvedUserId;
    });
  }

  Future<Map<String, String>> _userNames(
    FirebaseFirestore db,
    Set<String> roles,
    String? uid,
  ) async {
    try {
      if (!FsRoles.isStaff(roles)) {
        if (uid == null) return const <String, String>{};
        final self = await db.collection(Fs.users).doc(uid).get();
        final data = self.data();
        if (data == null) return const <String, String>{};
        return <String, String>{uid: data['full_name'] as String? ?? '—'};
      }
      final snapshot = await db.collection(Fs.users).limit(200).get();
      return {
        for (final doc in snapshot.docs)
          doc.id: (doc.data()['full_name'] as String? ?? '—')
      };
    } on Object catch (e) {
      debugBackend('user_names', e);
      return const {};
    }
  }

  Future<Map<String, List<Map<String, dynamic>>>> _examsForPatients(
    FirebaseFirestore db,
    List<String> patientIds,
  ) async {
    final result = <String, List<Map<String, dynamic>>>{};
    if (patientIds.isEmpty) return result;
    // Firestore limits `whereIn` to 10 values (older SDKs); chunk explicitly.
    for (var start = 0; start < patientIds.length; start += 10) {
      final chunk = patientIds.sublist(
        start,
        (start + 10 < patientIds.length) ? start + 10 : patientIds.length,
      );
      try {
        final snapshot = await db
            .collection(Fs.exams)
            .where('patient_id', whereIn: chunk)
            .get();
        for (final doc in snapshot.docs) {
          final data = doc.data();
          final patientId = data['patient_id'] as String?;
          if (patientId == null) continue;
          result
              .putIfAbsent(patientId, () => <Map<String, dynamic>>[])
              .add(<String, dynamic>{'id': doc.id, ...data});
        }
      } on Object catch (e) {
        debugBackend('patient_exams', e);
      }
    }
    return result;
  }

  Patient _mapPatient(
    Map<String, dynamic> row,
    Map<String, String> names,
    Map<String, List<Map<String, dynamic>>> examsByPatient,
  ) {
    final exams = examsByPatient[row['id'] as String] ?? const [];
    Map<String, dynamic>? last;
    if (exams.isNotEmpty) {
      final sorted = List<Map<String, dynamic>>.from(exams)
        ..sort(
          (a, b) => (isoText(b['examined_at']) ?? '')
              .compareTo(isoText(a['examined_at']) ?? ''),
        );
      last = sorted.first;
    }
    final dob = datePart(isoText(row['date_of_birth']) ?? '—');
    final lastType = (last?['clinical_indication'] as String?)?.trim();
    return Patient(
      id: row['id'] as String,
      mrn: row['file_number'] as String? ?? '—',
      name: row['full_name'] as String? ?? '—',
      dob: dob,
      age: _age(dob),
      gender: row['sex'] == 'FEMALE' ? 'أنثى' : 'ذكر',
      phone: row['phone'] as String? ?? '',
      email: row['email'] as String?,
      userId: row['user_id'] as String?,
      registeredBy: names[row['registered_by'] as String?] ?? '—',
      registeredDate: datePart(isoText(row['created_at']) ?? ''),
      examinations: exams.map((e) => e['id'] as String).toList(),
      lastExam: last == null
          ? null
          : LastExamSummary(
              date: datePart(isoText(last['examined_at']) ?? ''),
              type: lastType != null && lastType.isNotEmpty
                  ? lastType
                  : (last['body_region'] == 'BRAIN' ? 'رنين الدماغ' : 'رنين'),
              status: _examStatus(last['status'] as String?),
            ),
    );
  }

  int _age(String dob) {
    final parsed = DateTime.tryParse(dob);
    if (parsed == null) return 0;
    final now = DateTime.now();
    var age = now.year - parsed.year;
    if (now.month < parsed.month ||
        (now.month == parsed.month && now.day < parsed.day)) {
      age--;
    }
    return age < 0 ? 0 : age;
  }

  String _examStatus(String? status) {
    switch (status) {
      case 'PENDING_UPLOAD':
        return 'pending_upload';
      case 'UPLOADED':
        return 'uploaded';
      case 'PROCESSING':
        return 'processing';
      case 'ANALYSIS_COMPLETED':
        return 'completed';
      case 'PROCESSING_FAILED':
        return 'failed';
      case 'AWAITING_REVIEW':
        return 'pending_review';
      case 'UNDER_REVIEW':
      case 'REPORT_IN_PROGRESS':
        return 'in_review';
      case 'APPROVED':
        return 'approved';
      case 'DELIVERED':
        return 'sent';
      default:
        return 'pending_upload';
    }
  }
}
