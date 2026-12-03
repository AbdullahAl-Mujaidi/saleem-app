import 'dart:typed_data';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/config/cloudinary_config.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/firebase/firestore_paths.dart';
import '../../../../core/storage/cloudinary_service.dart';
import '../../../../core/storage/mri_storage.dart';
import '../../domain/entities/examination.dart';
import '../../domain/repositories/examination_repository.dart';

class ExaminationRepositoryImpl implements ExaminationRepository {
  ExaminationRepositoryImpl(this._ref);

  final Ref _ref;

  FirebaseFirestore? get _db => _ref.read(firestoreProvider);
  String? get _uid => _ref.read(firebaseAuthProvider)?.currentUser?.uid;
  FirestoreCache get _cache => _ref.read(firestoreCacheProvider);

  @override
  Future<List<Examination>> getAll() async {
    final db = _db;
    if (db == null) return const [];
    return _cache.getOrFetch<List<Examination>>(
      'exams:list',
      () async {
        final roles = await currentFirestoreRoles(_ref);
        final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
        if (FsRoles.canReadAllPatients(roles)) {
          final snapshot = await db
              .collection(Fs.exams)
              .orderBy('examined_at', descending: true)
              .limit(200)
              .get();
          docs = snapshot.docs;
        } else {
          final patientIds = await accessiblePatientIds(_ref);
          if (patientIds.isEmpty) return const [];
          final found = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
          for (var start = 0; start < patientIds.length; start += 10) {
            final chunk = patientIds.sublist(
              start,
              (start + 10 < patientIds.length) ? start + 10 : patientIds.length,
            );
            final snapshot = await db
                .collection(Fs.exams)
                .where('patient_id', whereIn: chunk)
                .orderBy('examined_at', descending: true)
                .get();
            found.addAll(snapshot.docs);
          }
          found.sort(
            (a, b) => (isoText(b.data()['examined_at']) ?? '')
                .compareTo(isoText(a.data()['examined_at']) ?? ''),
          );
          docs = found.take(200).toList(growable: false);
        }
        final rows = docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList();
        final related = await _relatedForExams(
          db,
          rows.map((row) => row['id'] as String).toList(),
        );
        return rows
            .map(
              (row) => _mapExam(
                row,
                related.files[row['id'] as String] ?? const [],
                related.jobs[row['id'] as String] ?? const [],
              ),
            )
            .toList(growable: false);
      },
      tags: const [CacheTags.exams],
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<Examination?> getById(String id) async {
    final db = _db;
    if (db == null) return null;
    final cachedList = _cache.getIfValid<List<Examination>>(
      'exams:list',
      uid: _uid,
      scope: db,
    );
    if (cachedList != null) {
      for (final exam in cachedList) {
        if (exam.id == id) return exam;
      }
    }
    return _cache.getOrFetch<Examination?>(
      'exam:$id',
      () async {
        try {
          final snapshot = await db.collection(Fs.exams).doc(id).get();
          final data = snapshot.data();
          if (data == null) return null;
          final related = await _relatedForExams(db, <String>[id]);
          return _mapExam(
            <String, dynamic>{'id': snapshot.id, ...data},
            related.files[id] ?? const [],
            related.jobs[id] ?? const [],
          );
        } on Object catch (e) {
          debugBackend('exam_read', e);
          return null;
        }
      },
      tags: const [CacheTags.exams],
      uid: _uid,
      scope: db,
      cacheNull: false,
    );
  }

  @override
  Future<List<Examination>> getForPatient(String patientId) async {
    final db = _db;
    if (db == null) return const [];
    final cachedList = _cache.getIfValid<List<Examination>>(
      'exams:list',
      uid: _uid,
      scope: db,
    );
    if (cachedList != null && cachedList.length < 200) {
      return cachedList
          .where((exam) => exam.patientId == patientId)
          .toList(growable: false);
    }
    return _cache.getOrFetch<List<Examination>>(
      'exams:patient:$patientId',
      () async {
        final roles = await currentFirestoreRoles(_ref);
        if (!FsRoles.canReadAllPatients(roles)) {
          final accessible = await accessiblePatientIds(_ref);
          if (!accessible.contains(patientId)) return const [];
        }
        final snapshot = await db
            .collection(Fs.exams)
            .where('patient_id', isEqualTo: patientId)
            .orderBy('examined_at', descending: true)
            .get();
        final rows = snapshot.docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList();
        final related = await _relatedForExams(
          db,
          rows.map((row) => row['id'] as String).toList(),
        );
        return rows
            .map(
              (row) => _mapExam(
                row,
                related.files[row['id'] as String] ?? const [],
                related.jobs[row['id'] as String] ?? const [],
              ),
            )
            .toList(growable: false);
      },
      tags: const [CacheTags.exams],
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<Result<Examination>> register({
    required String patientId,
    required String type,
    required String date,
    required String technician,
    String? notes,
  }) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final examinedAt = DateTime.tryParse(date)?.toUtc() ?? DateTime.now().toUtc();
      final examRef = db.collection(Fs.exams).doc();
      await db.runTransaction((tx) async {
        final seqRef = db.collection(Fs.numberSequences).doc(
              'EXAM_${DateTime.now().year}',
            );
        final seq = await tx.get(seqRef);
        final last = (seq.data()?['last_value'] as num?)?.toInt() ?? 0;
        final next = last + 1;
        final examNumber =
            'EX-${DateTime.now().year}-${next.toString().padLeft(6, '0')}';
        final seqData = <String, dynamic>{
          'sequence_key': seqRef.id,
          'prefix': 'EX',
          'last_value': next,
          'updated_at': nowIso(),
          if (!seq.exists) 'created_at': nowIso(),
        };
        if (seq.exists) {
          tx.update(seqRef, seqData);
        } else {
          tx.set(seqRef, seqData);
        }
        final created = nowIso();
        tx.set(examRef, <String, dynamic>{
          'exam_number': examNumber,
          'patient_id': patientId,
          'treating_doctor_id': null,
          'registered_by': uid,
          'body_region': 'BRAIN',
          'examined_at': examinedAt.toIso8601String(),
          'clinical_indication':
              type.trim().isEmpty ? null : type.trim(),
          'notes': notes == null || notes.trim().isEmpty ? null : notes.trim(),
          'status': 'PENDING_UPLOAD',
          'status_changed_at': created,
          'created_at': created,
          'updated_at': created,
        });
        tx.set(db.collection(Fs.examStatusHistory).doc(), <String, dynamic>{
          'examination_id': examRef.id,
          'to_status': 'PENDING_UPLOAD',
          'changed_by': uid,
          'changed_at': created,
          'created_at': created,
        });
        tx.set(db.collection(Fs.auditLogs).doc(), <String, dynamic>{
          'actor_user_id': uid,
          'action': 'EXAM_REGISTER',
          'entity_type': 'MRI_EXAMINATION',
          'entity_id': examRef.id,
          'patient_id': patientId,
          'outcome': 'SUCCESS',
          'after_data': <String, dynamic>{'exam_number': examNumber},
          'occurred_at': created,
        });
      });
      _cache.invalidateTags(
        const [CacheTags.exams, CacheTags.patients, CacheTags.audit],
      );
      final exam = await getById(examRef.id);
      if (exam == null) throw StateError('Examination could not be read back');
      return exam;
    });
  }

  @override
  Future<Result<Examination>> attachMri({
    required String examId,
    required MriFileInfo file,
  }) async {
    final db = _db;
    if (db == null) {
      return const Err(UploadFailure(AuthMessages.notConfigured));
    }
    if (file.bytes == null || file.bytes!.isEmpty) {
      return const Err(UploadFailure('لم يتم اختيار صورة صالحة للرفع.'));
    }

    // Testing phase: upload the image bytes directly from Flutter to
    // Cloudinary using an unsigned preset. No API key/secret is used, and no
    // binary is ever written into Firestore.
    final service = _ref.read(cloudinaryServiceProvider);
    final validation = service.validate(
      bytes: Uint8List.fromList(file.bytes!),
      fileName: file.name,
    );
    if (validation != null) return Err(validation);

    final exam = await getById(examId);
    if (exam == null) {
      return const Err(NotFoundFailure('Examination not found'));
    }
    final number = exam.examNumber.isNotEmpty ? exam.examNumber : exam.id;
    final extension = _extension(file.name);
    final storageKey =
        '${DateTime.now().year}/$number/${DateTime.now().microsecondsSinceEpoch}$extension';
    final mime = file.mimeType ?? _mimeType(extension);

    final upload = await service.uploadImage(
      bytes: Uint8List.fromList(file.bytes!),
      fileName: storageKey,
      mimeType: mime,
    );
    return switch (upload) {
      Err(:final failure) => Err(failure),
      Success(:final value) => runFirestore(() async {
          // Metadata is appended to the EXISTING mri_files collection; no new
          // collection and no change to the database architecture.
          await db.collection(Fs.mriFiles).add(<String, dynamic>{
            'examination_id': examId,
            'original_filename': file.name,
            'file_format': value.format.toUpperCase(),
            'mime_type': value.mimeType,
            'size_bytes': value.bytes,
            'storage_bucket': 'cloudinary',
            'storage_key': value.publicId,
            'storage_provider': 'CLOUDINARY',
            'cloudinary_cloud_name': CloudinaryConfig.cloudName,
            'cloudinary_public_id': value.publicId,
            'cloudinary_asset_folder': value.assetFolder,
            'cloudinary_secure_url': value.secureUrl,
            'upload_status': 'AVAILABLE',
            'uploaded_by': _uid,
            'uploaded_at': nowIso(),
            'is_deleted': false,
            'created_at': nowIso(),
          });
          if (exam.status == ExamStatus.pendingUpload) {
            await changeExamStatus(
              db,
              examId: examId,
              status: 'UPLOADED',
              actorId: _uid ?? '',
            );
          }
          await writeAudit(
            db,
            actorId: _uid ?? '',
            action: 'EXAM_IMAGE_UPLOADED',
            entityType: 'MRI_FILE',
            entityId: value.publicId,
            patientId: exam.patientId,
            after: <String, dynamic>{
              'storage_provider': 'CLOUDINARY',
              'upload_preset': CloudinaryConfig.uploadPreset,
              'public_id': value.publicId,
              'examination_id': examId,
            },
          );
          _cache.invalidateTags(
            const [CacheTags.exams, CacheTags.patients, CacheTags.audit],
          );
          final updated = await getById(examId);
          if (updated == null) {
            throw StateError('Uploaded file could not be read back');
          }
          return updated;
        }),
    };
  }

  @override
  Future<String?> signedUrl(String storagePath) async {
    // Cloudinary public ids are stored in `storage_key`. Their secure_url is
    // read from the existing file document; no separate signed URL is needed.
    final db = _db;
    if (db != null) {
      return _cache.getOrFetch<String?>(
        'signed_url:$storagePath',
        () async {
          try {
            final snapshot = await db
                .collection(Fs.mriFiles)
                .where('storage_key', isEqualTo: storagePath)
                .where('storage_provider', isEqualTo: 'CLOUDINARY')
                .limit(1)
                .get();
            if (snapshot.docs.isNotEmpty) {
              final url = snapshot.docs.first.data()['cloudinary_secure_url'];
              if (url is String && url.startsWith('https://')) return url;
            }
          } on Object catch (e) {
            debugBackend('cloudinary_url_read', e);
          }
          final storage = _ref.read(mriObjectStorageProvider);
          if (!storage.isAvailable) return null;
          try {
            return await storage.signedUrl(storagePath);
          } on Object catch (e) {
            debugBackend('signed_url', e);
            return null;
          }
        },
        tags: const [CacheTags.exams],
        ttl: const Duration(minutes: 10),
        uid: _uid,
        scope: db,
        cacheNull: false,
      );
    }
    final storage = _ref.read(mriObjectStorageProvider);
    if (!storage.isAvailable) return null;
    try {
      return await storage.signedUrl(storagePath);
    } on Object catch (e) {
      debugBackend('signed_url', e);
      return null;
    }
  }

  @override
  Future<void> update(Examination exam) async {
    final db = _db;
    if (db == null) return;
    await changeExamStatus(
      db,
      examId: exam.id,
      status: _dbStatus(exam.status),
      actorId: _uid ?? '',
      notes: exam.notes,
    );
    _cache.invalidateTags(const [CacheTags.exams, CacheTags.patients]);
  }

  Future<_RelatedData> _relatedForExams(
    FirebaseFirestore db,
    List<String> examIds,
  ) async {
    final files = <String, List<Map<String, dynamic>>>{};
    final jobs = <String, List<Map<String, dynamic>>>{};
    if (examIds.isEmpty) return _RelatedData(files, jobs);
    for (var start = 0; start < examIds.length; start += 10) {
      final chunk = examIds.sublist(
        start,
        (start + 10 < examIds.length) ? start + 10 : examIds.length,
      );
      try {
        final fileSnapshot = await db
            .collection(Fs.mriFiles)
            .where('examination_id', whereIn: chunk)
            .get();
        for (final doc in fileSnapshot.docs) {
          final data = doc.data();
          final examId = data['examination_id'] as String?;
          if (examId == null) continue;
          files
              .putIfAbsent(examId, () => <Map<String, dynamic>>[])
              .add(<String, dynamic>{'id': doc.id, ...data});
        }
        final jobSnapshot = await db
            .collection(Fs.aiRequests)
            .where('examination_id', whereIn: chunk)
            .get();
        for (final doc in jobSnapshot.docs) {
          final data = doc.data();
          final examId = data['examination_id'] as String?;
          if (examId == null) continue;
          jobs
              .putIfAbsent(examId, () => <Map<String, dynamic>>[])
              .add(<String, dynamic>{'id': doc.id, ...data});
        }
      } on Object catch (e) {
        debugBackend('exam_related', e);
      }
    }
    return _RelatedData(files, jobs);
  }

  Examination _mapExam(
    Map<String, dynamic> row,
    List<Map<String, dynamic>> files,
    List<Map<String, dynamic>> jobs,
  ) {
    Map<String, dynamic>? usable;
    for (final file in files) {
      if (file['upload_status'] == 'AVAILABLE' && file['is_deleted'] != true) {
        usable = file;
        break;
      }
    }
    final sortedJobs = List<Map<String, dynamic>>.from(jobs)
      ..sort(
        (a, b) => (isoText(b['queued_at']) ?? '')
            .compareTo(isoText(a['queued_at']) ?? ''),
      );
    final storedType = (row['clinical_indication'] as String?)?.trim();
    return Examination(
      id: row['id'] as String,
      patientId: row['patient_id'] as String,
      examNumber: row['exam_number'] as String? ?? '',
      type: storedType != null && storedType.isNotEmpty
          ? storedType
          : (row['body_region'] == 'BRAIN' ? 'رنين الدماغ' : 'رنين'),
      date: datePart(isoText(row['examined_at']) ?? ''),
      status: _status(row['status'] as String?),
      technician: 'الأشعة',
      notes: row['notes'] as String?,
      aiJobId: sortedJobs.isEmpty ? null : sortedJobs.first['id'] as String?,
      mriFile: usable == null
          ? null
          : MriFileInfo(
              name: usable['original_filename'] as String? ?? 'MRI',
              sizeLabel: _sizeLabel(usable['size_bytes']),
              typeLabel: usable['mime_type'] as String? ?? '',
              storagePath: usable['storage_key'] as String?,
              mimeType: usable['mime_type'] as String?,
              imageUrl: usable['cloudinary_secure_url'] as String?,
              publicId: usable['cloudinary_public_id'] as String?,
            ),
    );
  }

  ExamStatus _status(String? code) {
    switch (code) {
      case 'UPLOADED':
        return ExamStatus.uploaded;
      case 'PROCESSING':
        return ExamStatus.processing;
      case 'ANALYSIS_COMPLETED':
        return ExamStatus.completed;
      case 'PROCESSING_FAILED':
        return ExamStatus.failed;
      case 'AWAITING_REVIEW':
        return ExamStatus.pendingReview;
      case 'UNDER_REVIEW':
      case 'REPORT_IN_PROGRESS':
        return ExamStatus.inReview;
      case 'APPROVED':
        return ExamStatus.approved;
      case 'DELIVERED':
        return ExamStatus.sent;
      default:
        return ExamStatus.pendingUpload;
    }
  }

  String _dbStatus(ExamStatus status) {
    switch (status) {
      case ExamStatus.pendingUpload:
        return 'PENDING_UPLOAD';
      case ExamStatus.uploaded:
        return 'UPLOADED';
      case ExamStatus.processing:
        return 'PROCESSING';
      case ExamStatus.completed:
        return 'ANALYSIS_COMPLETED';
      case ExamStatus.failed:
        return 'PROCESSING_FAILED';
      case ExamStatus.pendingReview:
        return 'AWAITING_REVIEW';
      case ExamStatus.inReview:
        return 'UNDER_REVIEW';
      case ExamStatus.approved:
        return 'APPROVED';
      case ExamStatus.sent:
        return 'DELIVERED';
    }
  }

  String _sizeLabel(Object? bytes) {
    final size = bytes is num ? bytes.toInt() : 0;
    if (size <= 0) return '—';
    if (size >= 1024 * 1024) {
      return '${(size / (1024 * 1024)).toStringAsFixed(1)} ميجابايت';
    }
    return '${(size / 1024).toStringAsFixed(0)} كيلوبايت';
  }

  String _extension(String name) {
    final dot = name.lastIndexOf('.');
    return dot >= 0 ? name.substring(dot) : '.png';
  }

  String _mimeType(String extension) {
    switch (extension.toLowerCase()) {
      case '.jpg':
      case '.jpeg':
        return 'image/jpeg';
      case '.webp':
        return 'image/webp';
      case '.dcm':
        return 'application/dicom';
      default:
        return 'image/png';
    }
  }
}

class _RelatedData {
  const _RelatedData(this.files, this.jobs);

  final Map<String, List<Map<String, dynamic>>> files;
  final Map<String, List<Map<String, dynamic>>> jobs;
}
