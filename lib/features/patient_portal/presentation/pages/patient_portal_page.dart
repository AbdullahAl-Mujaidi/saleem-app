import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../medical_reports/domain/entities/medical_report.dart';
import '../../../patients/domain/entities/patient.dart';

class PatientPortalPage extends ConsumerWidget {
  const PatientPortalPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(clinicTickProvider);
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null || user.role != UserRole.patient) {
      return const SaleemPage(
        title: 'بوابة تقارير المريض',
        children: [
          EmptyState(
            title: 'بوابة المريض غير متاحة',
            subtitle: 'سجّل الدخول بحساب المريض لعرض التقارير المُسلّمة إليك.',
          ),
        ],
      );
    }
    final patientId = user.linkedPatientId;
    if (patientId == null) {
      return const SaleemPage(
        title: 'بوابة تقارير المريض',
        children: [EmptyState(title: 'لا يوجد ملف مريض مرتبط بحسابك')],
      );
    }

    return FutureBuilder<List<Object?>>(
      future: Future.wait<Object?>([
        ref.read(patientRepositoryProvider).getById(patientId),
        ref.read(examinationRepositoryProvider).getForPatient(patientId),
        ref.read(reportRepositoryProvider).getDeliveredReports(patientId),
        ref.read(reportRepositoryProvider).getDeliveries(patientId),
      ]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SaleemPage(
            title: 'بوابة تقارير المريض',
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
            title: 'بوابة تقارير المريض',
            children: [
              ErrorState(
                message: 'تعذر تحميل تقاريرك الطبية. تحقق من الاتصال.',
                onRetry: () => ref.read(clinicTickProvider.notifier).state++,
              ),
            ],
          );
        }
        final patient = snapshot.data![0] as Patient?;
        final exams = snapshot.data![1] as List<Examination>;
        final reports = snapshot.data![2] as List<MedicalReport>;
        final deliveryResult =
            snapshot.data![3] as Result<List<Map<String, dynamic>>>;
        final deliveries = switch (deliveryResult) {
          Success(:final value) => value,
          Err() => <Map<String, dynamic>>[],
        };

        return SaleemPage(
          title: 'بوابة تقارير المريض',
          onRefresh: () async {
            ref.read(firestoreCacheProvider).invalidateTags(const [
              CacheTags.patients,
              CacheTags.exams,
              CacheTags.reports,
            ]);
            ref.read(clinicTickProvider.notifier).state++;
          },
          children: [
            Container(
              margin: const EdgeInsets.only(bottom: AppSpacing.md),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.primaryDark, AppColors.primary],
                  begin: AlignmentDirectional.topStart,
                  end: AlignmentDirectional.bottomEnd,
                ),
                borderRadius: BorderRadius.circular(AppRadius.md),
                boxShadow: AppElevation.floating,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'مرحباً بعودتك،',
                    style: TextStyle(color: Colors.white70, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    patient?.name ?? user.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  const Row(
                    children: [
                      Icon(Icons.lock_outline, color: Colors.white70, size: 15),
                      SizedBox(width: 6),
                      Text(
                        'بوابة المريض — بياناتك محمية وخاصة بك',
                        style: TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SectionTitle('فحوصاتي'),
            if (exams.isEmpty)
              const InfoCard(
                child: Text(
                  'لا توجد فحوصات مسجلة حالياً.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...exams.map(
                (e) => InfoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const CircleAvatar(
                            backgroundColor: AppColors.primaryLight,
                            child: Icon(
                              Icons.image_outlined,
                              color: AppColors.primary,
                            ),
                          ),
                          const SizedBox(width: AppSpacing.md),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  e.type,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: AppColors.primaryDark,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  formatDateAr(e.date),
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          StatusBadge.exam(e.status),
                        ],
                      ),
                      if (e.mriFile?.imageUrl != null) ...[
                        const SizedBox(height: AppSpacing.md),
                        SecondaryButton(
                          label: 'عرض صورة الفحص',
                          icon: Icons.image_outlined,
                          onPressed: () => _openImage(context, ref, e.id),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            const SectionTitle('تقريري الطبي'),
            if (reports.isEmpty)
              const InfoCard(
                child: Text(
                  'لا توجد تقارير معتمدة للعرض حالياً.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...reports.map((r) {
                final delivery = deliveries.where(
                  (d) => d['report_id'] == r.id,
                );
                final deliveryId = delivery.isEmpty
                    ? null
                    : delivery.first['id'] as String?;
                return _reportCard(context, ref, r, deliveryId);
              }),
            const AlertBanner(
              type: AlertType.info,
              message:
                  'هذا التقرير لأغراض إعلامية ومتابعة الرعاية الصحية، ولا يُغني عن استشارة الطبيب المعالج.',
            ),
          ],
        );
      },
    );
  }

  void _openImage(BuildContext context, WidgetRef ref, String examId) {
    ref.read(selectionProvider.notifier).selectExam(examId);
    context.push('/app/mri-viewer/$examId');
  }

  Widget _reportCard(
    BuildContext context,
    WidgetRef ref,
    MedicalReport report,
    String? deliveryId,
  ) {
    return InfoCard(
      title: report.reportNumber.isNotEmpty ? report.reportNumber : report.id,
      trailing: const StatusBadge(
        label: 'معتمد',
        color: AppColors.success,
        background: AppColors.successBg,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'تشخيص الطبيب',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            report.diagnosis,
            style: const TextStyle(height: 1.7, fontSize: 14),
          ),
          const Divider(height: 24),
          const Text(
            'خطة العلاج',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            report.treatmentPlan.summary ?? '—',
            style: const TextStyle(height: 1.7, fontSize: 13.5),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'الأدوية الموصوفة',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 6),
          if (report.treatmentPlan.medications.isEmpty)
            const Text(
              'لا توجد أدوية موصوفة.',
              style: TextStyle(fontSize: 12.5, color: AppColors.textSecondary),
            )
          else
            ...report.treatmentPlan.medications.map(
              (m) => Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.md,
                  vertical: AppSpacing.sm,
                ),
                decoration: BoxDecoration(
                  color: AppColors.surfaceAlt,
                  borderRadius: BorderRadius.circular(AppRadius.xs),
                  border: Border.all(color: AppColors.borderLight),
                ),
                child: Text(
                  '${m.name} — ${m.dosage} (${m.duration})',
                  style: const TextStyle(fontSize: 13, height: 1.4),
                ),
              ),
            ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'المتابعة',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            report.treatmentPlan.followUp ?? '—',
            style: const TextStyle(fontSize: 13, height: 1.6),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            'تعليماتك',
            style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13.5,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            report.treatmentPlan.instructions ?? '—',
            style: const TextStyle(fontSize: 13, height: 1.6),
          ),
          if (deliveryId != null) ...[
            const SizedBox(height: AppSpacing.base),
            PrimaryButton(
              label: 'تحديد التقرير كمقروء',
              icon: Icons.visibility_outlined,
              onPressed: () async {
                await ref
                    .read(reportRepositoryProvider)
                    .markViewed(deliveryId);
                if (!context.mounted) return;
                ref.read(clinicTickProvider.notifier).state++;
                showToast(
                  context,
                  'تم تسجيل قراءة التقرير.',
                  color: AppColors.success,
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
