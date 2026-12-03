import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/permissions/role_permissions.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/email_launcher.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../medical_reports/domain/entities/medical_report.dart';
import '../../domain/entities/patient.dart';

class PatientDetailPage extends ConsumerWidget {
  const PatientDetailPage({super.key, this.patientId});

  final String? patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(clinicTickProvider);
    final id = patientId ?? ref.watch(selectionProvider).patientId;
    final role = ref.watch(authControllerProvider).valueOrNull?.role;

    if (id == null) {
      return const SaleemPage(
        title: 'ملف المريض',
        children: [
          EmptyState(
            title: 'لم يتم اختيار مريض',
            subtitle: 'اختر مريضاً من قائمة المرضى لعرض سجله الطبي.',
          ),
        ],
      );
    }

    return FutureBuilder<List<Object?>>(
      future: Future.wait<Object?>([
        ref.read(patientRepositoryProvider).getById(id),
        ref.read(examinationRepositoryProvider).getForPatient(id),
        ref.read(reportRepositoryProvider).getAll(),
      ]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SaleemPage(
            title: 'ملف المريض',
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
            title: 'ملف المريض',
            children: [
              ErrorState(
                message: 'تعذر تحميل ملف المريض.',
                onRetry: () => ref.read(clinicTickProvider.notifier).state++,
              ),
            ],
          );
        }
        final patient = snapshot.data![0] as Patient?;
        final exams = snapshot.data![1] as List<Examination>;
        final reports = (snapshot.data![2] as List<MedicalReport>)
            .where((r) => r.patientId == id)
            .toList();
        if (patient == null) {
          return const SaleemPage(
            title: 'ملف المريض',
            children: [
              EmptyState(
                title: 'لم يتم العثور على ملف المريض',
                subtitle: 'ربما تم حذفه أو أن الرقم غير صحيح.',
              ),
            ],
          );
        }

        final effectiveRole = role ?? UserRole.patient;
        final canEdit = RolePermissions.canEditPatient(effectiveRole);
        final canExam = RolePermissions.canRegisterExam(effectiveRole);
        final canUpload = effectiveRole == UserRole.radiology;
        final canDiagnose = RolePermissions.canDiagnose(effectiveRole);
        final pendingExam = exams.where((e) => e.mriFile == null).toList();

        return SaleemPage(
          title: 'السجل الطبي للمريض',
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
              padding: const EdgeInsets.all(AppSpacing.base),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(AppRadius.md),
                border: Border.all(color: AppColors.border),
                boxShadow: AppElevation.card,
              ),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: AppColors.primary,
                    child: Text(
                      initialsOf(patient.name),
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          patient.name,
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primaryDark,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${patient.mrn} · ${patient.age} سنة · ${patient.gender}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12.5,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SectionTitle('الفحوصات (${exams.length})'),
            if (exams.isEmpty)
              const InfoCard(
                child: Text(
                  'لا توجد فحوصات مسجلة لهذا المريض.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...exams.map(
                (ex) => Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppElevation.card,
                  ),
                  child: Column(
                    children: [
                      Material(
                        type: MaterialType.transparency,
                        child: ListTile(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          leading: const CircleAvatar(
                            backgroundColor: AppColors.primaryLight,
                            child: Icon(
                              Icons.image_outlined,
                              color: AppColors.primary,
                            ),
                          ),
                          title: Text(
                            ex.type,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 14,
                              color: AppColors.primaryDark,
                            ),
                          ),
                          subtitle: Text(
                            '${formatDateAr(ex.date)} · ${ex.examNumber.isNotEmpty ? ex.examNumber : ex.id}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          trailing: StatusBadge.exam(ex.status),
                          onTap: () => _openExam(context, ref, ex, id),
                        ),
                      ),
                      if (canDiagnose || (canUpload && ex.mriFile == null))
                        Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            0,
                            AppSpacing.md,
                            AppSpacing.sm,
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.end,
                            children: [
                              if (canUpload && ex.mriFile == null)
                                TextButton.icon(
                                  onPressed: () {
                                    ref
                                        .read(selectionProvider.notifier)
                                        .selectExam(ex.id);
                                    context.push('/app/mri-upload');
                                  },
                                  icon: const Icon(
                                    Icons.cloud_upload_outlined,
                                    size: 17,
                                  ),
                                  label: const Text('رفع صورة'),
                                ),
                              if (canDiagnose)
                                TextButton.icon(
                                  onPressed: () {
                                    ref
                                        .read(selectionProvider.notifier)
                                        .selectExam(ex.id);
                                    context.push('/app/diagnosis/${ex.id}');
                                  },
                                  icon: const Icon(
                                    Icons.medical_services_outlined,
                                    size: 17,
                                  ),
                                  label: const Text('تشخيص هذا الفحص'),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            SectionTitle('التقارير الطبية (${reports.length})'),
            if (reports.isEmpty)
              const InfoCard(
                child: Text(
                  'لا توجد تقارير معتمدة بعد.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...reports.map(
                (r) => Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppElevation.card,
                  ),
                  child: Material(
                    type: MaterialType.transparency,
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadius.md),
                      ),
                      leading: const CircleAvatar(
                        backgroundColor: AppColors.successBg,
                        child: Icon(
                          Icons.description_outlined,
                          color: AppColors.success,
                        ),
                      ),
                      title: Text(
                        r.reportNumber.isNotEmpty ? r.reportNumber : r.id,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      subtitle: Text(
                        formatDateAr(r.createdAt),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: StatusBadge(
                        label: r.status == ReportStatus.approved
                            ? 'معتمد'
                            : r.status == ReportStatus.sent
                            ? 'تم الإرسال'
                            : 'مسودة',
                        color: r.status == ReportStatus.draft
                            ? AppColors.warning
                            : r.status == ReportStatus.sent
                            ? AppColors.info
                            : AppColors.success,
                        background: r.status == ReportStatus.draft
                            ? AppColors.warningBg
                            : r.status == ReportStatus.sent
                            ? AppColors.infoBg
                            : AppColors.successBg,
                      ),
                      onTap: () {
                        ref.read(selectionProvider.notifier).selectReport(r.id);
                        context.push('/app/report/${r.id}');
                      },
                    ),
                  ),
                ),
              ),
            const SectionTitle('بيانات المريض'),
            InfoCard(
              child: Column(
                children: [
                  ReportRow(label: 'رقم الملف', value: patient.mrn),
                  ReportRow(
                    label: 'تاريخ الميلاد',
                    value: formatDateAr(patient.dob),
                  ),
                  ReportRow(label: 'الجوال', value: patient.phone),
                  ReportRow(label: 'البريد الإلكتروني', value: patient.email ?? '—'),
                  ReportRow(label: 'سُجّل بواسطة', value: patient.registeredBy),
                  ReportRow(
                    label: 'تاريخ التسجيل',
                    value: formatDateAr(patient.registeredDate),
                  ),
                ],
              ),
            ),
            if (canEdit &&
                patient.email != null &&
                patient.email!.trim().isNotEmpty &&
                patient.userId == null)
              const Padding(
                padding: EdgeInsets.only(bottom: AppSpacing.md),
                child: AlertBanner(
                  type: AlertType.info,
                  message:
                      'لا يرتبط هذا الملف بحساب دخول مفعل في البوابة حتى الآن.',
                ),
              ),
            const SectionTitle('إجراءات'),
            if (canEdit &&
                patient.email != null &&
                patient.email!.trim().isNotEmpty &&
                patient.userId != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SecondaryButton(
                  label: 'إرسال بيانات الدخول للمريض',
                  icon: Icons.email_outlined,
                  onPressed: () async {
                    final email = patient.email!.trim();
                    final msg = buildAccountCredentialsEmail(
                      recipientName: patient.name,
                      email: email,
                      password: email,
                      roleLabel: 'مريض',
                    );
                    final opened = await openEmailComposer(
                      to: email,
                      subject: msg.subject,
                      body: msg.body,
                    );
                    if (!context.mounted) return;
                    if (!opened) {
                      showToast(
                        context,
                        'تعذر فتح تطبيق البريد الإلكتروني على هذا الجهاز.',
                        color: AppColors.warning,
                      );
                    }
                  },
                ),
              ),
            if (canEdit)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SecondaryButton(
                  label: 'تعديل بيانات المريض',
                  icon: Icons.edit_outlined,
                  onPressed: () => context.push('/app/patient/$id/edit'),
                ),
              ),
            if (canExam)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: PrimaryButton(
                  label: 'تسجيل فحص جديد',
                  icon: Icons.add,
                  onPressed: () =>
                      context.push('/app/patient/$id/register-exam'),
                ),
              ),
            if (canUpload)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SecondaryButton(
                  label: 'رفع صورة رنين مغناطيسي',
                  icon: Icons.cloud_upload_outlined,
                  onPressed: () {
                    if (pendingExam.isEmpty) {
                      showToast(
                        context,
                        'سجّل فحصاً جديداً أولاً.',
                        color: AppColors.warning,
                      );
                      return;
                    }
                    ref
                        .read(selectionProvider.notifier)
                        .selectExam(pendingExam.first.id);
                    context.push('/app/mri-upload');
                  },
                ),
              ),
            if (canDiagnose)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: SecondaryButton(
                  label: 'بدء التشخيص وكتابة التقرير',
                  icon: Icons.medical_services_outlined,
                  onPressed: () {
                    if (exams.isEmpty) {
                      showToast(
                        context,
                        'لا يوجد فحص لبدء التشخيص.',
                        color: AppColors.warning,
                      );
                      return;
                    }
                    context.push('/app/diagnosis/${exams.first.id}');
                  },
                ),
              ),
          ],
        );
      },
    );
  }

  void _openExam(
    BuildContext context,
    WidgetRef ref,
    Examination ex,
    String patientId,
  ) {
    ref.read(selectionProvider.notifier)
      ..selectExam(ex.id)
      ..selectPatient(patientId);
    if (ex.reportId != null) {
      ref.read(selectionProvider.notifier).selectReport(ex.reportId!);
      context.push('/app/report/${ex.reportId}');
    } else if (ex.mriFile != null) {
      context.push('/app/mri-viewer/${ex.id}');
    } else {
      context.push('/app/mri-upload');
    }
  }
}
