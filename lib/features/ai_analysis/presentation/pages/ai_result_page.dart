import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/permissions/role_permissions.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/confidence_ring.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../patients/domain/entities/patient.dart';
import '../../domain/entities/ai_result.dart';
import '../../domain/entities/mri_prediction.dart';

class AiResultPage extends ConsumerWidget {
  const AiResultPage({super.key, this.jobId});

  final String? jobId;

  Future<({AiResult? job, Examination? exam, Patient? patient})> _load(
    WidgetRef ref,
    String id,
  ) async {
    final job = await ref.read(aiAnalysisRepositoryProvider).getById(id);
    if (job == null) return (job: null, exam: null, patient: null);
    final exam = await ref
        .read(examinationRepositoryProvider)
        .getById(job.examId);
    final patient = exam == null
        ? null
        : await ref.read(patientRepositoryProvider).getById(exam.patientId);
    return (job: job, exam: exam, patient: patient);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = jobId ?? ref.watch(selectionProvider).jobId;
    final role = ref.watch(authControllerProvider).valueOrNull?.role;

    if (id == null) {
      return const SaleemPage(
        title: 'نتيجة الذكاء الاصطناعي',
        children: [
          EmptyState(
            title: 'لم يتم اختيار نتيجة',
            subtitle: 'اختر مهمة من قائمة مهام الذكاء الاصطناعي.',
          ),
        ],
      );
    }

    return FutureBuilder<
      ({AiResult? job, Examination? exam, Patient? patient})
    >(
      future: _load(ref, id),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SaleemPage(
            title: 'نتيجة الذكاء الاصطناعي',
            children: [
              Padding(
                padding: EdgeInsets.all(48),
                child: Center(child: CircularProgressIndicator()),
              ),
            ],
          );
        }
        if (snapshot.hasError) {
          return SaleemPage(
            title: 'نتيجة الذكاء الاصطناعي',
            children: [
              ErrorState(
                message: 'تعذر تحميل نتيجة التحليل.',
                onRetry: () => ref.read(clinicTickProvider.notifier).state++,
              ),
            ],
          );
        }
        final data = snapshot.data!;
        final job = data.job;
        if (job == null) {
          return const SaleemPage(
            title: 'نتيجة الذكاء الاصطناعي',
            children: [EmptyState(title: 'لم يتم العثور على النتيجة')],
          );
        }
        if (job.status != AiJobStatus.completed) {
          return SaleemPage(
            title: 'نتيجة الذكاء الاصطناعي',
            children: [
              const AlertBanner(
                type: AlertType.warning,
                message: 'مهمة التحليل لم تكتمل بعد.',
              ),
              const SizedBox(height: AppSpacing.md),
              PrimaryButton(
                label: 'متابعة المعالجة',
                onPressed: () => context.push('/app/ai-processing/${job.id}'),
              ),
            ],
          );
        }

        final confidence = job.confidence ?? 0;
        final hasConfidence = job.confidence != null;
        final low = job.isLowConfidence;
        final patientName = data.patient?.name;
        final examType = data.exam?.type;

        return SaleemPage(
          title: 'نتيجة تحليل الذكاء الاصطناعي',
          children: [
            AlertBanner(
              type: AlertType.ai,
              message: job.isLivePrediction
                  ? AppConstants.researchAiDisclaimerAr
                  : AppConstants.demoAiDisclaimerAr,
            ),
            const SizedBox(height: AppSpacing.md),
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: const EdgeInsets.all(AppSpacing.base),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
                boxShadow: AppElevation.card,
              ),
              child: Row(
                children: [
                  if (hasConfidence)
                    ConfidenceRing(percent: confidence, low: low)
                  else
                    Container(
                      width: 72,
                      height: 72,
                      decoration: const BoxDecoration(
                        color: AppColors.grayBadge,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.analytics_outlined,
                        color: AppColors.textMuted,
                        size: 30,
                      ),
                    ),
                  const SizedBox(width: AppSpacing.base),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patientName ?? job.id,
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 16,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          examType != null
                              ? '$examType · ${job.examId}'
                              : 'الفحص: ${job.examId}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'النموذج: ${job.model}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        if (!hasConfidence)
                          const StatusBadge(
                            label: 'الثقة غير متوفرة — تتطلب مراجعة الطبيب',
                            color: AppColors.info,
                            background: AppColors.infoBg,
                          )
                        else if (low)
                          const StatusLowConfidence()
                        else
                          const StatusHighConfidence(),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            InfoCard(
              title: 'الملخص',
              child: Text(
                job.summary ?? 'لا يوجد ملخص.',
                style: const TextStyle(height: 1.7, fontSize: 13.5),
              ),
            ),
            if (job.livePrediction != null)
              _LivePredictionCard(prediction: job.livePrediction!),
            if (job.findings.isNotEmpty) ...[
              SectionTitle('المناطق المكتشفة (${job.findings.length})'),
              ...job.findings.map(
                (f) => InfoCard(
                  title: f.label,
                  child: Column(
                    children: [
                      ReportRow(label: 'الموقع', value: f.location),
                      ReportRow(label: 'الأبعاد', value: f.dimensions),
                      ReportRow(label: 'الثقة', value: '${f.confidence}٪'),
                      ReportRow(label: 'الشدة', value: f.severity),
                    ],
                  ),
                ),
              ),
            ] else if (!job.isLivePrediction)
              const InfoCard(
                child: Text(
                  'لم تُسجّل مناطق محددة في هذا التحليل.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              ),
            if (!job.isLivePrediction)
              InfoCard(
                title: 'القيود والتحذيرات',
                child: Text(
                  job.limitations ??
                      'نتائج مساعدة تستلزم مراجعة الطبيب المختص.',
                  style: const TextStyle(height: 1.6, fontSize: 13),
                ),
              ),
            InfoCard(
              title: 'بيانات المعالجة',
              child: Column(
                children: [
                  ReportRow(
                    label: 'وقت المعالجة',
                    value: job.processingTime ?? '—',
                  ),
                  ReportRow(
                    label: 'تاريخ الاكتمال',
                    value: formatDateAr(job.completedAt),
                  ),
                ],
              ),
            ),
            if (!job.isLivePrediction &&
                role != null &&
                RolePermissions.canReviewAi(role)) ...[
              PrimaryButton(
                label: job.reviewDecision == null
                    ? 'مراجعة النتيجة واتخاذ قرار'
                    : 'تعديل مراجعة النتيجة',
                icon: Icons.fact_check_outlined,
                onPressed: () => context.push('/app/ai-review/${job.id}'),
              ),
              const SizedBox(height: 10),
            ],
            SecondaryButton(
              label: 'عرض صورة الرنين',
              icon: Icons.image_outlined,
              onPressed: () {
                ref.read(selectionProvider.notifier).selectExam(job.examId);
                context.push('/app/mri-viewer/${job.examId}');
              },
            ),
          ],
        );
      },
    );
  }
}

/// Displays only values that were actually present in the live API response.
///
/// The successful schema of the deployed backend was not observable during
/// integration, so every recognized value is shown conditionally and the raw
/// JSON is always included for transparency.
class _LivePredictionCard extends StatelessWidget {
  const _LivePredictionCard({required this.prediction});

  final MriPrediction prediction;

  @override
  Widget build(BuildContext context) {
    final probabilities = prediction.probabilities.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final extras = prediction.extraFields.entries.toList()
      ..sort((a, b) => a.key.compareTo(b.key));
    final raw = const JsonEncoder.withIndent('  ').convert(prediction.raw);
    final decision = switch (prediction.accepted) {
      null => 'لم تُعلن الخدمة قرارًا صريحًا',
      true => 'مقبولة وفق حد الثقة',
      false => 'غير مؤكدة أو مرفوضة',
    };

    return InfoCard(
      title: 'نتيجة النموذج المباشر',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (prediction.predictedClass != null)
            ReportRow(label: 'التصنيف', value: prediction.predictedClass!),
          ReportRow(
            label: 'الثقة',
            value: prediction.confidence == null
                ? 'غير متوفرة في الاستجابة'
                : '${prediction.confidence!.toStringAsFixed(1)}٪',
          ),
          if (prediction.threshold != null)
            ReportRow(
              label: 'حد الثقة',
              value: '${prediction.threshold!.toStringAsFixed(1)}٪',
            ),
          ReportRow(label: 'قرار الخدمة', value: decision),
          if (prediction.message != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              prediction.message!,
              style: const TextStyle(height: 1.6, fontSize: 13),
            ),
          ],
          if (probabilities.isNotEmpty) ...[
            const Divider(
              height: AppSpacing.base * 2,
              color: AppColors.borderLight,
            ),
            const Text(
              'احتمالات الفئات',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...probabilities.map(
              (entry) => ReportRow(
                label: entry.key,
                value: '${entry.value.toStringAsFixed(1)}٪',
              ),
            ),
          ],
          if (extras.isNotEmpty) ...[
            const Divider(
              height: AppSpacing.base * 2,
              color: AppColors.borderLight,
            ),
            const Text(
              'حقول إضافية من الاستجابة',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.primaryDark,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            ...extras.map(
              (entry) => ReportRow(label: entry.key, value: entry.value),
            ),
          ],
          const Divider(
            height: AppSpacing.base * 2,
            color: AppColors.borderLight,
          ),
          const Text(
            'الاستجابة الخام (JSON)',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          Container(
            constraints: const BoxConstraints(maxHeight: 320),
            padding: const EdgeInsets.all(AppSpacing.sm),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border),
            ),
            child: SingleChildScrollView(
              child: SelectableText(
                raw,
                textDirection: TextDirection.ltr,
                style: const TextStyle(
                  fontFamily: 'monospace',
                  fontSize: 11,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class StatusLowConfidence extends StatelessWidget {
  const StatusLowConfidence({super.key});

  @override
  Widget build(BuildContext context) {
    return const StatusBadge(
      label: 'ثقة منخفضة — مراجعة الطبيب إلزامية',
      color: AppColors.warning,
      background: AppColors.warningBg,
    );
  }
}

class StatusHighConfidence extends StatelessWidget {
  const StatusHighConfidence({super.key});

  @override
  Widget build(BuildContext context) {
    return const StatusBadge(
      label: 'ثقة مرتفعة — تتطلب مراجعة الطبيب',
      color: AppColors.success,
      background: AppColors.successBg,
    );
  }
}
