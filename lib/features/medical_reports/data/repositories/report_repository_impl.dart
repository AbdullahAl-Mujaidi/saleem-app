import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/firebase/firestore_paths.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../domain/entities/medical_report.dart';
import '../../domain/repositories/report_repository.dart';

class ReportRepositoryImpl implements ReportRepository {
  ReportRepositoryImpl(this._ref);

  final Ref _ref;

  FirebaseFirestore? get _db => _ref.read(firestoreProvider);
  String? get _uid => _ref.read(firebaseAuthProvider)?.currentUser?.uid;
  FirestoreCache get _cache => _ref.read(firestoreCacheProvider);

  @override
  Future<List<MedicalReport>> getAll() async {
    final db = _db;
    if (db == null) return const [];
    return _cache.getOrFetch<List<MedicalReport>>(
      'reports:list',
      () async {
        final roles = await currentFirestoreRoles(_ref);
        final List<QueryDocumentSnapshot<Map<String, dynamic>>> docs;
        if (FsRoles.canReadReports(roles)) {
          final snapshot = await db
              .collection(Fs.finalReports)
              .orderBy('created_at', descending: true)
              .limit(100)
              .get();
          docs = snapshot.docs;
        } else {
          // Only patients have a rules-backed filtered query here. Other
          // non-reader roles (e.g. radiology staff) must not issue a query that
          // Firestore rejects with PERMISSION_DENIED, otherwise opening a
          // patient file fails entirely just because the reports tab is loaded.
          if (!FsRoles.isPatient(roles)) return const [];
          final patientIds = await accessiblePatientIds(_ref);
          if (patientIds.isEmpty) return const [];
          final found = <QueryDocumentSnapshot<Map<String, dynamic>>>[];
          for (var start = 0; start < patientIds.length; start += 10) {
            final chunk = patientIds.sublist(
              start,
              (start + 10 < patientIds.length) ? start + 10 : patientIds.length,
            );
            final snapshot = await db
                .collection(Fs.finalReports)
                .where('status', isEqualTo: 'APPROVED')
                .where('patient_id', whereIn: chunk)
                .get();
            found.addAll(snapshot.docs);
          }
          found.sort(
            (a, b) => (isoText(b.data()['created_at']) ?? '')
                .compareTo(isoText(a.data()['created_at']) ?? ''),
          );
          docs = found.take(100).toList(growable: false);
        }
        final rows = docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList();
        final related = await _relatedForReports(db, rows);
        return rows
            .map(
              (row) => _mapReport(
                row,
                related.exams[row['id'] as String],
                related.diagnoses[row['id'] as String],
                related.reviews[row['id'] as String],
                related.plans[row['id'] as String],
                related.items,
              ),
            )
            .toList(growable: false);
      },
      tags: const [CacheTags.reports],
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<MedicalReport?> getById(String id) async {
    final db = _db;
    if (db == null) return null;
    final cachedList = _cache.getIfValid<List<MedicalReport>>(
      'reports:list',
      uid: _uid,
      scope: db,
    );
    if (cachedList != null) {
      for (final report in cachedList) {
        if (report.id == id) return report;
      }
    }
    return _cache.getOrFetch<MedicalReport?>(
      'report:$id',
      () async {
        try {
          final snapshot = await db.collection(Fs.finalReports).doc(id).get();
          final data = snapshot.data();
          if (data == null) return null;
          final row = <String, dynamic>{'id': snapshot.id, ...data};
          final related = await _relatedForReports(db, <Map<String, dynamic>>[row]);
          return _mapReport(
            row,
            related.exams[id],
            related.diagnoses[id],
            related.reviews[id],
            related.plans[id],
            related.items,
          );
        } on Object catch (e) {
          debugBackend('report_read', e);
          return null;
        }
      },
      tags: const [CacheTags.reports],
      uid: _uid,
      scope: db,
      cacheNull: false,
    );
  }

  @override
  Future<Result<String>> saveDiagnosis({
    required String examId,
    required String assessment,
    required String diagnosis,
  }) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final reviewRef = await _ensureSubmittedReview(
        db,
        examId: examId,
        actorId: uid,
        comment: assessment,
      );
      final versions = await db
          .collection(Fs.diagnoses)
          .where('examination_id', isEqualTo: examId)
          .get();
      final version = versions.docs
              .map((doc) => (doc.data()['version_no'] as num?)?.toInt() ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b) +
          1;
      final batch = db.batch();
      for (final doc in versions.docs.where(
            (doc) => doc.data()['is_current'] == true,
          )) {
        batch.update(doc.reference, <String, dynamic>{'is_current': false});
      }
      final ref = db.collection(Fs.diagnoses).doc();
      batch.set(ref, <String, dynamic>{
        'examination_id': examId,
        'doctor_review_id': reviewRef.id,
        'assessment_text': assessment.trim(),
        'diagnosis_text': diagnosis.trim(),
        'diagnosis_code': null,
        'version_no': version,
        'is_current': true,
        'authored_by': uid,
        'created_at': nowIso(),
      });
      await batch.commit();
      final exam = await db.collection(Fs.exams).doc(examId).get();
      final status = exam.data()?['status'] as String?;
      if (status != 'APPROVED' && status != 'DELIVERED') {
        await _tryChangeExamStatus(
          db,
          examId: examId,
          status: 'REPORT_IN_PROGRESS',
          actorId: uid,
        );
      }
      await writeAudit(
        db,
        actorId: uid,
        action: 'DIAGNOSIS_SAVE',
        entityType: 'DIAGNOSIS',
        entityId: ref.id,
        patientId: exam.data()?['patient_id'] as String?,
        after: <String, dynamic>{'version_no': version},
      );
      _cache.invalidateTags(const [
        CacheTags.reports,
        CacheTags.exams,
        CacheTags.patients,
        CacheTags.audit,
      ]);
      return ref.id;
    });
  }

  @override
  Future<Result<String>> saveTreatmentPlan({
    required String examId,
    required String summary,
    String? followUp,
    List<Map<String, dynamic>> items = const [],
  }) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final diagnoses = await db
          .collection(Fs.diagnoses)
          .where('examination_id', isEqualTo: examId)
          .where('is_current', isEqualTo: true)
          .limit(1)
          .get();
      if (diagnoses.docs.isEmpty) {
        throw const UserFacingAuthException('يجب حفظ التشخيص أولًا.');
      }
      final versionDocs = await db
          .collection(Fs.treatmentPlans)
          .where('examination_id', isEqualTo: examId)
          .get();
      final version = versionDocs.docs
              .map((doc) => (doc.data()['version_no'] as num?)?.toInt() ?? 0)
              .fold<int>(0, (a, b) => a > b ? a : b) +
          1;
      final batch = db.batch();
      for (final doc in versionDocs.docs.where(
            (doc) => doc.data()['is_current'] == true,
          )) {
        batch.update(doc.reference, <String, dynamic>{'is_current': false});
      }
      final planRef = db.collection(Fs.treatmentPlans).doc();
      batch.set(planRef, <String, dynamic>{
        'examination_id': examId,
        'diagnosis_id': diagnoses.docs.first.id,
        'summary': summary.trim(),
        'follow_up_notes':
            followUp == null || followUp.trim().isEmpty ? null : followUp.trim(),
        'version_no': version,
        'is_current': true,
        'authored_by': uid,
        'created_at': nowIso(),
      });
      var order = 1;
      for (final item in items) {
        batch.set(db.collection(Fs.treatmentItems).doc(), <String, dynamic>{
          'treatment_plan_id': planRef.id,
          'item_type': item['item_type'] as String? ?? 'OTHER',
          'description': item['description'] as String? ?? '',
          'dosage': _nullable(item['dosage']),
          'frequency': _nullable(item['frequency']),
          'duration': _nullable(item['duration']),
          'sort_order': order++,
          'created_at': nowIso(),
          'updated_at': nowIso(),
        });
      }
      await batch.commit();
      final exam = await db.collection(Fs.exams).doc(examId).get();
      await writeAudit(
        db,
        actorId: uid,
        action: 'TREATMENT_SAVE',
        entityType: 'TREATMENT_PLAN',
        entityId: planRef.id,
        patientId: exam.data()?['patient_id'] as String?,
        after: <String, dynamic>{'version_no': version},
      );
      _cache.invalidateTags(const [CacheTags.reports, CacheTags.audit]);
      return planRef.id;
    });
  }

  @override
  Future<Result<MedicalReport>> createDraft(MedicalReport report) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final text = [
        report.diagnosis,
        report.clinicalNotes,
        if (report.treatmentPlan.summary?.trim().isNotEmpty ?? false)
          'خطة العلاج: ${report.treatmentPlan.summary}',
        if (report.treatmentPlan.followUp?.trim().isNotEmpty ?? false)
          'المتابعة: ${report.treatmentPlan.followUp}',
        if (report.treatmentPlan.instructions?.trim().isNotEmpty ?? false)
          '${AppConstants.patientInstructionsPrefix}${report.treatmentPlan.instructions}',
        if (report.aiReviewSummary.isNotEmpty)
          'مراجعة الذكاء الاصطناعي: ${report.aiReviewSummary}',
      ].whereType<String>().where((part) => part.trim().isNotEmpty).join('\n\n');

      DocumentReference<Map<String, dynamic>>? existing;
      if (report.id.trim().isNotEmpty) {
        final snapshot = await db.collection(Fs.finalReports).doc(report.id).get();
        if (snapshot.data()?['status'] == 'DRAFT') existing = snapshot.reference;
      }
      String id;
      if (existing != null) {
        final examId = report.examId;
        String? planId;
        String? diagnosisId;
        if (examId != null && examId.isNotEmpty) {
          final plans = await db
              .collection(Fs.treatmentPlans)
              .where('examination_id', isEqualTo: examId)
              .where('is_current', isEqualTo: true)
              .limit(1)
              .get();
          planId = plans.docs.isEmpty ? null : plans.docs.first.id;
          final diagnoses = await db
              .collection(Fs.diagnoses)
              .where('examination_id', isEqualTo: examId)
              .where('is_current', isEqualTo: true)
              .limit(1)
              .get();
          diagnosisId = diagnoses.docs.isEmpty ? null : diagnoses.docs.first.id;
        }
        await existing.update(<String, dynamic>{
          'report_text': text,
          'updated_at': nowIso(),
          if (examId != null && examId.isNotEmpty) 'treatment_plan_id': planId,
          if (examId != null && examId.isNotEmpty) 'diagnosis_id': diagnosisId,
        });
        id = existing.id;
      } else {
        final examId = report.examId;
        if (examId == null || examId.isEmpty) {
          throw StateError('لا يمكن إنشاء تقرير دون فحص مرتبط.');
        }
        final exam = await db.collection(Fs.exams).doc(examId).get();
        final examData = exam.data();
        if (examData == null) throw StateError('الفحص غير موجود.');
        if (examData['status'] == 'DELIVERED') {
          throw const UserFacingAuthException(
            'لا يمكن إنشاء تقرير لفحص تم إرساله.',
          );
        }
        final reviewRef = await _ensureSubmittedReview(
          db,
          examId: examId,
          actorId: uid,
          comment: report.clinicalNotes ?? report.diagnosis,
        );
        final diagnoses = await db
            .collection(Fs.diagnoses)
            .where('examination_id', isEqualTo: examId)
            .where('is_current', isEqualTo: true)
            .limit(1)
            .get();
        if (diagnoses.docs.isEmpty) {
          throw const UserFacingAuthException(
            'يجب حفظ التشخيص قبل إنشاء التقرير.',
          );
        }
        final plans = await db
            .collection(Fs.treatmentPlans)
            .where('examination_id', isEqualTo: examId)
            .where('is_current', isEqualTo: true)
            .limit(1)
            .get();
        final versions = await db
            .collection(Fs.finalReports)
            .where('examination_id', isEqualTo: examId)
            .get();
        final version = versions.docs
                .map((doc) => (doc.data()['version_no'] as num?)?.toInt() ?? 0)
                .fold<int>(0, (a, b) => a > b ? a : b) +
            1;
        final number = await nextNumber(
          db,
          sequenceKey: 'REPORT_${DateTime.now().year}',
          prefix: 'RP',
        );
        final ref = db.collection(Fs.finalReports).doc();
        final created = nowIso();
        final batch = db.batch();
        batch.set(ref, <String, dynamic>{
          'report_number': number,
          'examination_id': examId,
          'doctor_review_id': reviewRef.id,
          'diagnosis_id': diagnoses.docs.first.id,
          'treatment_plan_id':
              plans.docs.isEmpty ? null : plans.docs.first.id,
          'patient_id': examData['patient_id'],
          'version_no': version,
          'status': 'DRAFT',
          'report_text': text.trim().isEmpty ? null : text.trim(),
          'include_ai_summary': true,
          'prepared_by': uid,
          'approved_by': null,
          'approved_at': null,
          'locked_at': null,
          'created_at': created,
          'updated_at': created,
        });
        batch.set(db.collection(Fs.auditLogs).doc(), <String, dynamic>{
          'actor_user_id': uid,
          'action': 'REPORT_SAVE',
          'entity_type': 'FINAL_REPORT',
          'entity_id': ref.id,
          'patient_id': examData['patient_id'],
          'outcome': 'SUCCESS',
          'after_data': <String, dynamic>{
            'report_number': number,
            'version_no': version,
          },
          'occurred_at': created,
        });
        await batch.commit();
        id = ref.id;
      }
      _cache.invalidateTags(const [CacheTags.reports, CacheTags.audit]);
      final created = await getById(id);
      if (created == null) throw StateError('Report could not be read back');
      return created;
    });
  }

  @override
  Future<Result<MedicalReport>> approve({
    required String reportId,
    required String approvedBy,
  }) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final ref = db.collection(Fs.finalReports).doc(reportId);
      final snapshot = await ref.get();
      final data = snapshot.data();
      if (data == null || data['status'] != 'DRAFT') {
        throw const UserFacingAuthException('المسودة غير موجودة أو معتمدة بالفعل.');
      }
      final examId = data['examination_id'] as String;
      final review = await _submittedReview(db, examId: examId, actorId: uid);
      if (review == null) {
        throw const UserFacingAuthException('يجب إرسال مراجعة الطبيب أولًا.');
      }
      final approvedAt = nowIso();
      final batch = db.batch();
      batch.update(ref, <String, dynamic>{
        'status': 'APPROVED',
        'approved_by': uid,
        'approved_at': approvedAt,
        'locked_at': approvedAt,
        'updated_at': approvedAt,
      });
      await batch.commit();
      await _tryChangeExamStatus(
        db,
        examId: examId,
        status: 'APPROVED',
        actorId: uid,
      );
      await writeAudit(
        db,
        actorId: uid,
        action: 'REPORT_APPROVE',
        entityType: 'FINAL_REPORT',
        entityId: reportId,
        patientId: data['patient_id'] as String?,
      );
      _cache.invalidateTags(const [
        CacheTags.reports,
        CacheTags.exams,
        CacheTags.patients,
        CacheTags.audit,
      ]);
      final approved = await getById(reportId);
      if (approved == null) throw StateError('Report could not be read back');
      return approved;
    });
  }

  @override
  Future<Result<void>> deliver(String reportId, {String channel = 'PORTAL'}) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    if (!<String>{'PORTAL', 'EMAIL', 'PRINT'}.contains(channel)) {
      return const Err(ValidationFailure('قناة الإرسال غير صالحة.'));
    }
    return runFirestore(() async {
      final report = await db.collection(Fs.finalReports).doc(reportId).get();
      final data = report.data();
      if (data == null || data['status'] != 'APPROVED') {
        throw const UserFacingAuthException('التقرير غير معتمد.');
      }
      final patientId = data['patient_id'] as String?;
      if (patientId == null) throw StateError('Report patient is missing');
      final created = nowIso();
      final delivery = await db.collection(Fs.deliveries).add(<String, dynamic>{
        'report_id': reportId,
        'patient_id': patientId,
        'channel': channel,
        'status': 'AVAILABLE',
        'delivered_by': uid,
        'available_at': created,
        'view_count': 0,
        'created_at': created,
        'updated_at': created,
      });
      final patient = await db.collection(Fs.patients).doc(patientId).get();
      final patientUserId = patient.data()?['user_id'] as String?;
      if (channel == 'PORTAL' &&
          patientUserId != null &&
          patientUserId.isNotEmpty) {
        await db.collection(Fs.notifications).add(<String, dynamic>{
          'recipient_user_id': patientUserId,
          'notification_type': 'REPORT_AVAILABLE',
          'title': 'Report available',
          'body': 'Your approved medical report is available in the patient portal.',
          'related_entity_type': 'FINAL_REPORT',
          'related_entity_id': reportId,
          'channel': 'IN_APP',
          'status': 'UNREAD',
          'created_at': created,
        });
      }
      await _tryChangeExamStatus(
        db,
        examId: data['examination_id'] as String,
        status: 'DELIVERED',
        actorId: uid,
      );
      await writeAudit(
        db,
        actorId: uid,
        action: 'REPORT_DELIVER',
        entityType: 'REPORT_DELIVERY',
        entityId: delivery.id,
        patientId: patientId,
      );
      _cache.invalidateTags(const [
        CacheTags.reports,
        CacheTags.exams,
        CacheTags.patients,
        CacheTags.notifications,
        CacheTags.audit,
      ]);
      _ref.read(notificationTickProvider.notifier).state++;
    });
  }

  @override
  Future<Result<List<Map<String, dynamic>>>> getDeliveries(
    String patientId,
  ) async {
    final db = _db;
    if (db == null) return const Success(<Map<String, dynamic>>[]);
    final cached = _cache.getIfValid<List<Map<String, dynamic>>>(
      'deliveries:$patientId',
      uid: _uid,
      scope: db,
    );
    if (cached != null) return Success(cached);

    final roles = await currentFirestoreRoles(_ref);
    if (!FsRoles.isStaff(roles)) {
      final accessible = await accessiblePatientIds(_ref);
      if (!accessible.contains(patientId)) {
        return const Success(<Map<String, dynamic>>[]);
      }
    }
    return runFirestore(() async {
      return _cache.getOrFetch<List<Map<String, dynamic>>>(
        'deliveries:$patientId',
        () async {
          final snapshot = await db
              .collection(Fs.deliveries)
              .where('patient_id', isEqualTo: patientId)
              .orderBy('created_at', descending: true)
              .limit(50)
              .get();
          return snapshot.docs
              .map(
                (doc) => <String, dynamic>{
                  ...doc.data(),
                  'id': doc.id,
                  'available_at': isoText(doc.data()['available_at']),
                },
              )
              .toList(growable: false);
        },
        tags: const [CacheTags.reports],
        uid: _uid,
        scope: db,
      );
    });
  }

  @override
  Future<List<MedicalReport>> getDeliveredReports(String patientId) async {
    final db = _db;
    if (db == null) return const [];
    return _cache.getOrFetch<List<MedicalReport>>(
      'reports:delivered:$patientId',
      () async {
        final deliveries = await getDeliveries(patientId);
        final rows = switch (deliveries) {
          Success(:final value) => value,
          Err() => const <Map<String, dynamic>>[],
        };
        final reportIds = <String>[];
        for (final row in rows) {
          final status = row['status'] as String?;
          if (status != 'AVAILABLE' && status != 'VIEWED') continue;
          final reportId = row['report_id'] as String?;
          if (reportId != null) reportIds.add(reportId);
        }
        final loaded = await Future.wait(reportIds.map(getById));
        return loaded.whereType<MedicalReport>().toList(growable: false);
      },
      tags: const [CacheTags.reports],
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<void> markViewed(String deliveryId) async {
    final db = _db;
    if (db == null) return;
    final now = nowIso();
    final ref = db.collection(Fs.deliveries).doc(deliveryId);
    final snapshot = await ref.get();
    final data = snapshot.data();
    if (data == null) return;
    final status = data['status'] as String?;
    if (status != 'AVAILABLE' && status != 'VIEWED') return;
    await ref.update(<String, dynamic>{
      'status': 'VIEWED',
      'first_viewed_at': data['first_viewed_at'] ?? now,
      'last_viewed_at': now,
      'view_count': FieldValue.increment(1),
      'updated_at': now,
    });
    final uid = _uid;
    if (uid != null) {
      await writeAudit(
        db,
        actorId: uid,
        action: 'REPORT_VIEW',
        entityType: 'REPORT_DELIVERY',
        entityId: deliveryId,
        patientId: data['patient_id'] as String?,
      );
    }
    _cache.invalidateTags(const [CacheTags.reports, CacheTags.audit]);
  }

  Future<DocumentReference<Map<String, dynamic>>> _ensureSubmittedReview(
    FirebaseFirestore db, {
    required String examId,
    required String actorId,
    required String comment,
  }) async {
    final submitted = await _submittedReview(db, examId: examId, actorId: actorId);
    if (submitted != null) return submitted;
    final result = await db
        .collection(Fs.aiResults)
        .where('examination_id', isEqualTo: examId)
        .where('is_current', isEqualTo: true)
        .limit(1)
        .get();
    final ref = db.collection(Fs.doctorReviews).doc();
    await ref.set(<String, dynamic>{
      'examination_id': examId,
      'ai_result_id': result.docs.isEmpty ? null : result.docs.first.id,
      'reviewer_id': actorId,
      'status': 'SUBMITTED',
      'decision': 'ACCEPTED',
      'comments': comment.trim().isEmpty ? null : comment.trim(),
      'started_at': nowIso(),
      'submitted_at': nowIso(),
      'created_at': nowIso(),
      'updated_at': nowIso(),
    });
    return ref;
  }

  Future<DocumentReference<Map<String, dynamic>>?> _submittedReview(
    FirebaseFirestore db, {
    required String examId,
    required String actorId,
  }) async {
    final snapshot = await db
        .collection(Fs.doctorReviews)
        .where('examination_id', isEqualTo: examId)
        .where('reviewer_id', isEqualTo: actorId)
        .where('status', isEqualTo: 'SUBMITTED')
        .limit(1)
        .get();
    return snapshot.docs.isEmpty ? null : snapshot.docs.first.reference;
  }

  String? _nullable(Object? value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  /// Exam status history is workflow metadata. A rejected history write must
  /// not block the doctor from saving the diagnosis/report or treatment plan.
  Future<void> _tryChangeExamStatus(
    FirebaseFirestore db, {
    required String examId,
    required String status,
    required String actorId,
  }) async {
    try {
      await changeExamStatus(
        db,
        examId: examId,
        status: status,
        actorId: actorId,
      );
    } on Object catch (e) {
      debugBackend('exam_status_write_skipped', e);
    }
  }

  Future<_ReportRelated> _relatedForReports(
    FirebaseFirestore db,
    List<Map<String, dynamic>> reportRows,
  ) async {
    final exams = <String, Map<String, dynamic>>{};
    final diagnoses = <String, Map<String, dynamic>>{};
    final reviews = <String, Map<String, dynamic>>{};
    final plans = <String, Map<String, dynamic>>{};
    final items = <String, List<Map<String, dynamic>>>{};
    if (reportRows.isEmpty) {
      return _ReportRelated(exams, diagnoses, reviews, plans, items);
    }

    // Read each related collection independently. A denied diagnosis/review
    // must not stop the treatment plan from being loaded.
    Future<Map<String, dynamic>?> readDoc(
      String collection,
      String id,
      String tag,
    ) async {
      try {
        final snap = await db.collection(collection).doc(id).get();
        final data = snap.data();
        if (data == null) return null;
        return <String, dynamic>{'id': snap.id, ...data};
      } on Object catch (e) {
        debugBackend('report_related_$tag', e);
        return null;
      }
    }

    Future<List<Map<String, dynamic>>> readItems(String planId) async {
      try {
        final snap = await db
            .collection(Fs.treatmentItems)
            .where('treatment_plan_id', isEqualTo: planId)
            .get();
        return snap.docs
            .map((item) => <String, dynamic>{'id': item.id, ...item.data()})
            .toList();
      } on Object catch (e) {
        debugBackend('report_related_items', e);
        return const <Map<String, dynamic>>[];
      }
    }

    final diagnosisIds = reportRows
        .map((row) => row['diagnosis_id'] as String?)
        .whereType<String>()
        .toSet();
    final reviewIds = reportRows
        .map((row) => row['doctor_review_id'] as String?)
        .whereType<String>()
        .toSet();
    final planIds = reportRows
        .map((row) => row['treatment_plan_id'] as String?)
        .whereType<String>()
        .toSet();
    final examIds = reportRows
        .map((row) => row['examination_id'] as String?)
        .whereType<String>()
        .toSet();

    final diagnosisById = <String, Map<String, dynamic>>{};
    final reviewById = <String, Map<String, dynamic>>{};
    final planById = <String, Map<String, dynamic>>{};
    final itemsByPlanId = <String, List<Map<String, dynamic>>>{};
    final examById = <String, Map<String, dynamic>>{};

    await Future.wait([
      ...diagnosisIds.map((id) async {
        final doc = await readDoc(Fs.diagnoses, id, 'diagnosis');
        if (doc != null) diagnosisById[id] = doc;
      }),
      ...reviewIds.map((id) async {
        final doc = await readDoc(Fs.doctorReviews, id, 'review');
        if (doc != null) reviewById[id] = doc;
      }),
      ...planIds.map((id) async {
        final results = await Future.wait<Object?>([
          readDoc(Fs.treatmentPlans, id, 'plan'),
          readItems(id),
        ]);
        final plan = results[0] as Map<String, dynamic>?;
        final planItems = results[1] as List<Map<String, dynamic>>;
        if (plan != null) {
          planById[id] = plan;
          itemsByPlanId[id] = planItems;
        }
      }),
      ...examIds.map((id) async {
        final doc = await readDoc(Fs.exams, id, 'exam');
        if (doc != null) examById[id] = doc;
      }),
    ]);

    for (final row in reportRows) {
      final reportId = row['id'] as String;
      final diagnosisId = row['diagnosis_id'] as String?;
      if (diagnosisId != null && diagnosisById.containsKey(diagnosisId)) {
        diagnoses[reportId] = diagnosisById[diagnosisId]!;
      }
      final reviewId = row['doctor_review_id'] as String?;
      if (reviewId != null && reviewById.containsKey(reviewId)) {
        reviews[reportId] = reviewById[reviewId]!;
      }
      final planId = row['treatment_plan_id'] as String?;
      if (planId != null && planById.containsKey(planId)) {
        plans[reportId] = planById[planId]!;
        items[reportId] = itemsByPlanId[planId] ?? const [];
      }
      final examId = row['examination_id'] as String?;
      if (examId != null && examById.containsKey(examId)) {
        exams[reportId] = examById[examId]!;
      }
    }

    return _ReportRelated(exams, diagnoses, reviews, plans, items);
  }

  MedicalReport _mapReport(
    Map<String, dynamic> row,
    Map<String, dynamic>? exam,
    Map<String, dynamic>? diagnosis,
    Map<String, dynamic>? review,
    Map<String, dynamic>? plan,
    Map<String, List<Map<String, dynamic>>> itemsByReport,
  ) {
    final items = itemsByReport[row['id'] as String] ?? const [];
    String? instructions;
    final medicines = <Medication>[];
    for (final item in items) {
      final description = item['description'] as String? ?? '';
      if (item['item_type'] == 'OTHER' &&
          description.startsWith(AppConstants.patientInstructionsPrefix)) {
        instructions = description.substring(
          AppConstants.patientInstructionsPrefix.length,
        );
        continue;
      }
      if (item['item_type'] == 'MEDICATION') {
        medicines.add(
          Medication(
            name: description,
            dosage: item['dosage'] as String? ?? '',
            duration: item['duration'] as String? ?? '',
          ),
        );
      }
    }
    return MedicalReport(
      id: row['id'] as String,
      reportNumber: row['report_number'] as String? ?? '',
      patientId: (row['patient_id'] as String?) ?? (exam?['patient_id'] as String?) ?? '',
      examId: row['examination_id'] as String?,
      status: switch (row['status']) {
        'APPROVED' => ReportStatus.approved,
        'DELIVERED' => ReportStatus.sent,
        _ => ReportStatus.draft,
      },
      createdAt: datePart(isoText(row['created_at']) ?? ''),
      diagnosis: diagnosis?['diagnosis_text'] as String? ??
          row['report_text'] as String? ??
          '',
      clinicalNotes: diagnosis?['assessment_text'] as String?,
      treatmentPlan: TreatmentPlan(
        summary: plan?['summary'] as String?,
        followUp: plan?['follow_up_notes'] as String?,
        instructions: instructions,
        medications: medicines,
      ),
      aiReviewSummary: review?['comments'] as String? ?? '',
      approvedBy: row['approved_by'] as String?,
      approvedAt: datePart(isoText(row['approved_at']) ?? ''),
    );
  }
}

class _ReportRelated {
  const _ReportRelated(
    this.exams,
    this.diagnoses,
    this.reviews,
    this.plans,
    this.items,
  );

  final Map<String, Map<String, dynamic>> exams;
  final Map<String, Map<String, dynamic>> diagnoses;
  final Map<String, Map<String, dynamic>> reviews;
  final Map<String, Map<String, dynamic>> plans;
  final Map<String, List<Map<String, dynamic>>> items;
}
