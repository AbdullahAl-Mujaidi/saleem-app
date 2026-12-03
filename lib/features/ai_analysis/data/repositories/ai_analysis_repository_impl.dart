import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/auth_messages.dart';
import '../../../../core/errors/failures.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/firebase/firestore_paths.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../domain/entities/ai_result.dart';
import '../../domain/repositories/ai_analysis_repository.dart';

class AiAnalysisRepositoryImpl implements AiAnalysisRepository {
  AiAnalysisRepositoryImpl(this._ref);

  final Ref _ref;

  FirebaseFirestore? get _db => _ref.read(firestoreProvider);
  String? get _uid => _ref.read(firebaseAuthProvider)?.currentUser?.uid;
  FirestoreCache get _cache => _ref.read(firestoreCacheProvider);

  @override
  Future<List<AiResult>> getJobs() async {
    final db = _db;
    if (db == null) return const [];
    return _cache.getOrFetch<List<AiResult>>(
      'ai_jobs:list',
      () async {
        final roles = await currentFirestoreRoles(_ref);
        if (!FsRoles.isStaff(roles)) return const [];
        final snapshot = await db
            .collection(Fs.aiRequests)
            .orderBy('queued_at', descending: true)
            .limit(100)
            .get();
        final requests = snapshot.docs
            .map((doc) => <String, dynamic>{'id': doc.id, ...doc.data()})
            .toList();
        final related = await _related(
          db,
          requests.map((row) => row['id'] as String).toList(),
        );
        return requests
            .map(
              (row) => _mapJob(
                row,
                related.results[row['id'] as String],
                related.regions,
                related.reviews,
                related.models,
              ),
            )
            .toList(growable: false);
      },
      tags: const [CacheTags.ai],
      uid: _uid,
      scope: db,
    );
  }

  @override
  Future<AiResult?> getById(String id) async {
    final db = _db;
    if (db == null) return null;
    final cachedList = _cache.getIfValid<List<AiResult>>(
      'ai_jobs:list',
      uid: _uid,
      scope: db,
    );
    AiResult? fromList;
    if (cachedList != null) {
      for (final job in cachedList) {
        if (job.id == id) {
          fromList = job;
          break;
        }
      }
    }
    if (fromList != null && _isTerminal(fromList.status)) {
      return fromList;
    }
    final cachedSingle = _cache.getIfValid<AiResult?>(
      'ai_job:$id',
      uid: _uid,
      scope: db,
    );
    if (cachedSingle != null && _isTerminal(cachedSingle.status)) {
      return cachedSingle;
    }

    final wasActive = (fromList != null && !_isTerminal(fromList.status)) ||
        (cachedSingle != null && !_isTerminal(cachedSingle.status));

    return _cache.getOrFetch<AiResult?>(
      'ai_job:$id',
      () async {
        try {
          final snapshot = await db.collection(Fs.aiRequests).doc(id).get();
          final data = snapshot.data();
          if (data == null) return null;
          final related = await _related(db, <String>[id]);
          final job = _mapJob(
            <String, dynamic>{'id': snapshot.id, ...data},
            related.results[id],
            related.regions,
            related.reviews,
            related.models,
          );
          if (wasActive && _isTerminal(job.status)) {
            _cache.invalidateTags(
              const [CacheTags.exams, CacheTags.patients],
            );
            _cache.invalidateKey('ai_jobs:list');
          }
          return job;
        } on Object catch (e) {
          debugBackend('ai_job_read', e);
          return null;
        }
      },
      tags: const [CacheTags.ai],
      uid: _uid,
      scope: db,
      forceRefresh: wasActive,
      cacheNull: false,
    );
  }

  bool _isTerminal(AiJobStatus status) =>
      status == AiJobStatus.completed || status == AiJobStatus.failed;

  @override
  Future<Result<AiResult>> startJob(String examId) async {
    final db = _db;
    final uid = _uid;
    if (db == null || uid == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final files = await db
          .collection(Fs.mriFiles)
          .where('examination_id', isEqualTo: examId)
          .where('upload_status', isEqualTo: 'AVAILABLE')
          .where('is_deleted', isEqualTo: false)
          .get();
      if (files.docs.isEmpty) {
        throw const UserFacingAuthException(
          'لا توجد صور رنين متاحة لهذا الفحص.',
        );
      }
      final versions = await db
          .collection(Fs.aiModelVersions)
          .where('is_active', isEqualTo: true)
          .limit(1)
          .get();
      if (versions.docs.isEmpty) {
        throw const UserFacingAuthException(
          'نموذج الذكاء الاصطناعي غير مُعدّ. راجع إعدادات النظام.',
        );
      }
      final exam = await db.collection(Fs.exams).doc(examId).get();
      final examData = exam.data();
      final allowedStatuses = <String>{
        'UPLOADED',
        'PROCESSING_FAILED',
        'ANALYSIS_COMPLETED',
        'AWAITING_REVIEW',
      };
      if (examData == null ||
          !allowedStatuses.contains(examData['status'] as String?)) {
        throw const UserFacingAuthException(
          'لا يمكن طلب تحليل الذكاء الاصطناعي في الحالة الحالية للفحص.',
        );
      }
      final requestRef = db.collection(Fs.aiRequests).doc();
      final created = nowIso();
      final batch = db.batch();
      batch.set(requestRef, <String, dynamic>{
        'examination_id': examId,
        'model_version_id': versions.docs.first.id,
        'requested_by': uid,
        'trigger_type': 'MANUAL',
        'status': 'QUEUED',
        'attempt_number': 1,
        'queued_at': created,
        'created_at': created,
        'updated_at': created,
      });
      for (final file in files.docs) {
        batch.set(db.collection(Fs.aiRequestFiles).doc(), <String, dynamic>{
          'request_id': requestRef.id,
          'file_id': file.id,
          'sort_order': 1,
          'created_at': created,
        });
      }
      await batch.commit();
      await changeExamStatus(
        db,
        examId: examId,
        status: 'PROCESSING',
        actorId: uid,
      );
      final doctorId = examData['treating_doctor_id'] as String?;
      if (doctorId != null && doctorId.isNotEmpty) {
        await db.collection(Fs.notifications).add(<String, dynamic>{
          'recipient_user_id': doctorId,
          'notification_type': 'AI_ANALYSIS_QUEUED',
          'title': 'AI analysis queued',
          'body': 'Examination ${examData['exam_number'] ?? examId} was submitted to the SALEEM AI service.',
          'related_entity_type': 'MRI_EXAMINATION',
          'related_entity_id': examId,
          'channel': 'IN_APP',
          'status': 'UNREAD',
          'created_at': created,
        });
      }
      await writeAudit(
        db,
        actorId: uid,
        action: 'AI_REQUEST',
        entityType: 'AI_ANALYSIS_REQUEST',
        entityId: requestRef.id,
        patientId: examData['patient_id'] as String?,
        after: <String, dynamic>{
          'files': files.docs.map((doc) => doc.id).toList(),
        },
      );
      _cache.invalidateTags(const [
        CacheTags.ai,
        CacheTags.exams,
        CacheTags.patients,
        CacheTags.notifications,
        CacheTags.audit,
      ]);
      _ref.read(notificationTickProvider.notifier).state++;
      final job = await getById(requestRef.id);
      if (job == null) throw StateError('Analysis request could not be read back');
      return job;
    });
  }

  @override
  Future<Result<AiResult>> saveReview({
    required String jobId,
    required ReviewDecision decision,
    required String comment,
    required String reviewedBy,
  }) async {
    final db = _db;
    if (db == null) {
      return const Err(ValidationFailure(AuthMessages.notConfigured));
    }
    return runFirestore(() async {
      final job = await getById(jobId);
      if (job == null) throw StateError('Analysis job not found');
      final uid = _uid ?? reviewedBy;
      final resultRefs = await db
          .collection(Fs.aiResults)
          .where('request_id', isEqualTo: jobId)
          .where('is_current', isEqualTo: true)
          .limit(1)
          .get();
      final resultId =
          resultRefs.docs.isEmpty ? null : resultRefs.docs.first.id;
      String reviewId;
      QuerySnapshot<Map<String, dynamic>> existingReview;
      if (resultId == null) {
        existingReview = await db
            .collection(Fs.doctorReviews)
            .where('examination_id', isEqualTo: job.examId)
            .where('reviewer_id', isEqualTo: uid)
            .limit(1)
            .get();
      } else {
        existingReview = await db
            .collection(Fs.doctorReviews)
            .where('ai_result_id', isEqualTo: resultId)
            .where('reviewer_id', isEqualTo: uid)
            .limit(1)
            .get();
      }
      final decisionCode = switch (decision) {
        ReviewDecision.accepted => 'ACCEPTED',
        ReviewDecision.acceptedWithNotes => 'ACCEPTED_WITH_NOTES',
        ReviewDecision.rejected => 'REJECTED',
      };
      if (existingReview.docs.isEmpty) {
        final created = await db.collection(Fs.doctorReviews).add(
              <String, dynamic>{
                'examination_id': job.examId,
                'ai_result_id': resultId,
                'reviewer_id': uid,
                'status': 'IN_PROGRESS',
                'started_at': nowIso(),
                'created_at': nowIso(),
                'updated_at': nowIso(),
              },
            );
        reviewId = created.id;
      } else {
        reviewId = existingReview.docs.first.id;
      }
      await db.collection(Fs.doctorReviews).doc(reviewId).update(
            <String, dynamic>{
              'status': 'SUBMITTED',
              'decision': decisionCode,
              'comments': comment.trim().isEmpty ? null : comment.trim(),
              'submitted_at': nowIso(),
              'updated_at': nowIso(),
            },
          );
      final exam = await db.collection(Fs.exams).doc(job.examId).get();
      final status = exam.data()?['status'] as String?;
      if (status != 'APPROVED' && status != 'DELIVERED') {
        await changeExamStatus(
          db,
          examId: job.examId,
          status: 'UNDER_REVIEW',
          actorId: uid,
        );
      }
      await writeAudit(
        db,
        actorId: uid,
        action: 'REVIEW_SUBMIT',
        entityType: 'DOCTOR_REVIEW',
        entityId: reviewId,
        patientId: exam.data()?['patient_id'] as String?,
        after: <String, dynamic>{'decision': decisionCode},
      );
      _cache.invalidateTags(const [
        CacheTags.ai,
        CacheTags.exams,
        CacheTags.patients,
        CacheTags.reports,
        CacheTags.audit,
      ]);
      final updated = await getById(jobId);
      if (updated == null) throw StateError('Review could not be read back');
      return updated;
    });
  }

  Future<_AiRelated> _related(
    FirebaseFirestore db,
    List<String> requestIds,
  ) async {
    final results = <String, Map<String, dynamic>>{};
    final regions = <String, List<Map<String, dynamic>>>{};
    final reviews = <String, List<Map<String, dynamic>>>{};
    final models = <String, String>{};
    if (requestIds.isEmpty) return _AiRelated(results, regions, reviews, models);

    for (var start = 0; start < requestIds.length; start += 10) {
      final chunk = requestIds.sublist(
        start,
        (start + 10 < requestIds.length) ? start + 10 : requestIds.length,
      );
      try {
        final resultSnapshot = await db
            .collection(Fs.aiResults)
            .where('request_id', whereIn: chunk)
            .where('is_current', isEqualTo: true)
            .get();
        for (final doc in resultSnapshot.docs) {
          final data = doc.data();
          final requestId = data['request_id'] as String?;
          if (requestId == null) continue;
          results[requestId] = <String, dynamic>{'id': doc.id, ...data};
        }
        final versionIds = resultSnapshot.docs
            .map((doc) => doc.data()['model_version_id'] as String?)
            .whereType<String>()
            .toSet()
            .toList();
        await Future.wait(
          versionIds.map((versionId) async {
            final label = await _cache.getOrFetch<String?>(
              'ai_model_version:$versionId',
              () async {
                final version = await db
                    .collection(Fs.aiModelVersions)
                    .doc(versionId)
                    .get();
                final versionData = version.data();
                if (versionData == null) return null;
                var text = versionData['version_label'] as String? ?? '';
                final modelId = versionData['model_id'] as String?;
                if (modelId != null) {
                  final model =
                      await db.collection(Fs.aiModels).doc(modelId).get();
                  final name = model.data()?['name'] as String?;
                  if (name != null && name.isNotEmpty) {
                    text = text.isEmpty ? name : '$name · $text';
                  }
                }
                return text;
              },
              tags: const [CacheTags.aiModels],
              ttl: const Duration(minutes: 10),
              uid: _uid,
              scope: db,
              cacheNull: false,
            );
            if (label != null) models[versionId] = label;
          }),
        );
      } on Object catch (e) {
        debugBackend('ai_results', e);
      }
    }

    final resultIds = results.values
        .map((row) => row['id'] as String)
        .toSet()
        .toList();
    for (var start = 0; start < resultIds.length; start += 10) {
      final chunk = resultIds.sublist(
        start,
        (start + 10 < resultIds.length) ? start + 10 : resultIds.length,
      );
      try {
        final regionSnapshot = await db
            .collection(Fs.aiRegions)
            .where('result_id', whereIn: chunk)
            .get();
        for (final doc in regionSnapshot.docs) {
          final data = doc.data();
          final resultId = data['result_id'] as String?;
          if (resultId == null) continue;
          regions
              .putIfAbsent(resultId, () => <Map<String, dynamic>>[])
              .add(<String, dynamic>{'id': doc.id, ...data});
        }
        final reviewSnapshot = await db
            .collection(Fs.doctorReviews)
            .where('ai_result_id', whereIn: chunk)
            .get();
        for (final doc in reviewSnapshot.docs) {
          final data = doc.data();
          final resultId = data['ai_result_id'] as String?;
          if (resultId == null) continue;
          reviews
              .putIfAbsent(resultId, () => <Map<String, dynamic>>[])
              .add(<String, dynamic>{'id': doc.id, ...data});
        }
      } on Object catch (e) {
        debugBackend('ai_related', e);
      }
    }
    return _AiRelated(results, regions, reviews, models);
  }

  AiResult _mapJob(
    Map<String, dynamic> row,
    Map<String, dynamic>? result,
    Map<String, List<Map<String, dynamic>>> regionsByResult,
    Map<String, List<Map<String, dynamic>>> reviewsByResult,
    Map<String, String> models,
  ) {
    final resultId = result?['id'] as String?;
    final versionId = result?['model_version_id'] as String?;
    final model = (versionId == null ? null : models[versionId]) ??
        'SALEEM Brain MRI Assistant';
    final status = switch (row['status'] as String?) {
      'COMPLETED' => AiJobStatus.completed,
      'FAILED' => AiJobStatus.failed,
      'PROCESSING' || 'SENDING' || 'QUEUED' => AiJobStatus.processing,
      _ => AiJobStatus.pending,
    };
    final regions = resultId == null
        ? const <Map<String, dynamic>>[]
        : regionsByResult[resultId] ?? const <Map<String, dynamic>>[];
    final reviews = resultId == null
        ? const <Map<String, dynamic>>[]
        : reviewsByResult[resultId] ?? const <Map<String, dynamic>>[];
    final sortedRegions = List<Map<String, dynamic>>.from(regions)
      ..sort(
        (a, b) => (a['region_number'] as num?)?.compareTo(
              (b['region_number'] as num?) ?? 0,
            ) ?? 0,
      );
    final review = reviews.isEmpty ? null : reviews.first;
    final raw = asMap(result?['raw_output']);
    final finding = asMap(raw['finding']);

    return AiResult(
      id: row['id'] as String,
      examId: row['examination_id'] as String,
      status: status,
      model: model,
      processingTime: raw['processing_time'] as String?,
      completedAt: datePart(isoText(row['completed_at']) ?? isoText(result?['generated_at'])),
      confidence: result?['overall_confidence'] == null
          ? null
          : (((result!['overall_confidence'] as num) * 100).round()),
      findings: sortedRegions
          .map(
            (r) => AiFinding(
              label: r['region_label'] as String? ?? 'منطقة ${r['region_number']}',
              location: finding['location'] as String? ?? '—',
              dimensions: finding['dimensions'] as String? ?? '—',
              confidence: ((r['confidence_score'] as num? ?? 0) * 100).round(),
              severity: finding['severity'] as String? ?? '—',
            ),
          )
          .toList(),
      summary: result?['result_summary'] as String?,
      limitations: raw['limitations'] as String?,
      reviewDecision: switch (review?['decision']) {
        'ACCEPTED' => ReviewDecision.accepted,
        'ACCEPTED_WITH_NOTES' => ReviewDecision.acceptedWithNotes,
        'REJECTED' => ReviewDecision.rejected,
        _ => null,
      },
      reviewComment: review?['comments'] as String?,
      reviewedBy: review?['reviewer_id'] as String?,
      reviewedAt: datePart(isoText(review?['submitted_at'])),
    );
  }
}

class _AiRelated {
  const _AiRelated(this.results, this.regions, this.reviews, this.models);

  final Map<String, Map<String, dynamic>> results;
  final Map<String, List<Map<String, dynamic>>> regions;
  final Map<String, List<Map<String, dynamic>>> reviews;
  final Map<String, String> models;
}
