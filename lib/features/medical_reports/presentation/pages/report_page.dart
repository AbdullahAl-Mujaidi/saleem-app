import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/permissions/role_permissions.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/utils/email_launcher.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../patients/domain/entities/patient.dart';
import '../../domain/entities/medical_report.dart';

class ReportPage extends ConsumerStatefulWidget {
  const ReportPage({super.key, this.reportId});

  final String? reportId;

  @override
  ConsumerState<ReportPage> createState() => _ReportPageState();
}

class _ReportPageState extends ConsumerState<ReportPage> {
  MedicalReport? report;
  Examination? exam;
  Patient? patient;
  bool busy = false;
  bool _loadingReport = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final id = widget.reportId ?? ref.read(selectionProvider).reportId;
    if (id == null) {
      if (mounted) setState(() => _loadingReport = false);
      return;
    }
    try {
      final r = await ref.read(reportRepositoryProvider).getById(id);
      if (r == null || !mounted) {
        if (mounted) setState(() => _loadingReport = false);
        return;
      }
      final e = r.examId == null
          ? null
          : await ref.read(examinationRepositoryProvider).getById(r.examId!);
      final p = await ref.read(patientRepositoryProvider).getById(r.patientId);
      if (!mounted) return;
      setState(() {
        report = r;
        exam = e;
        patient = p;
        _loadingReport = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingReport = false);
    }
  }

  Future<void> _approve() async {
    if (report == null) return;
    final messenger = ScaffoldMessenger.of(context);
    final ok = await confirmDialog(
      context,
      title: 'اعتماد التقرير',
      body: 'بعد الاعتماد لا يمكن تعديل التقرير. هل تريد المتابعة؟',
      confirmLabel: 'اعتماد نهائي',
    );
    if (!ok || !mounted) return;
    setState(() => busy = true);
    final result = await ref
        .read(reportRepositoryProvider)
        .approve(
          reportId: report!.id,
          approvedBy: '',
        );
    if (!mounted) return;
    switch (result) {
      case Success():
        ref.read(clinicTickProvider.notifier).state++;
        if (!context.mounted) return;
        setState(() => busy = false);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('تم اعتماد التقرير نهائياً.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        await _load();
      case Err(:final failure):
        setState(() => busy = false);
        if (mounted) {
          showToast(context, failure.message, color: AppColors.danger);
        }
    }
  }

  Future<void> _sendToPatient() async {
    if (report == null) return;
    final messenger = ScaffoldMessenger.of(context);
    setState(() => busy = true);
    final result = await ref
        .read(reportRepositoryProvider)
        .deliver(report!.id, channel: 'PORTAL');
    if (!mounted) return;
    switch (result) {
      case Success():
        ref.read(clinicTickProvider.notifier).state++;
        setState(() => busy = false);
        messenger.showSnackBar(
          const SnackBar(
            content: Text('أُتيح التقرير في بوابة المريض.'),
            behavior: SnackBarBehavior.floating,
          ),
        );
        await _load();
      case Err(:final failure):
        setState(() => busy = false);
        if (mounted) {
          showToast(context, failure.message, color: AppColors.danger);
        }
    }
  }

  Future<void> _sendToPatientEmail() async {
    final r = report;
    if (r == null) return;
    final address = patient?.email?.trim() ?? '';
    if (!isValidEmail(address)) {
      showToast(
        context,
        'لا يوجد بريد إلكتروني مسجل لهذا المريض.',
        color: AppColors.warning,
      );
      return;
    }
    final msg = buildMedicalReportEmail(
      report: r,
      patientName: patient?.name ?? '',
      examType: exam?.type,
    );
    final opened = await openEmailComposer(
      to: address,
      subject: msg.subject,
      body: msg.body,
    );
    if (!mounted) return;
    if (!opened) {
      showToast(
        context,
        'تعذر فتح تطبيق البريد الإلكتروني على هذا الجهاز.',
        color: AppColors.warning,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(clinicTickProvider);
    final role = ref.watch(authControllerProvider).valueOrNull?.role;
    if (_loadingReport) {
      return const SaleemPage(
        title: 'التقرير الطبي النهائي',
        children: [
          Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    final r = report;
    if (r == null) {
      return const SaleemPage(
        title: 'التقرير الطبي النهائي',
        children: [
          EmptyState(
            title: 'لم يتم اختيار تقرير',
            subtitle: 'اختر تقريراً من قائمة التقارير الطبية.',
          ),
        ],
      );
    }

    final approved = r.status != ReportStatus.draft;
    final canApprove = role != null && RolePermissions.canApproveReport(role);

    return SaleemPage(
      title: 'التقرير الطبي النهائي',
      children: [
        if (canApprove && !approved) const ClinicalStepBar(currentStep: 3),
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
          child: Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'SALEEM | سليم',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'منصة الذكاء الطبي · تقرير سريري',
                      style: TextStyle(color: Colors.white70, fontSize: 12.5),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 4,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  r.reportNumber.isNotEmpty ? r.reportNumber : r.id,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
        InfoCard(
          title: 'حالة التقرير',
          trailing: r.examId == null
              ? null
              : TextButton.icon(
                  onPressed: () {
                    ref.read(selectionProvider.notifier).selectExam(r.examId!);
                    context.push('/app/mri-viewer/${r.examId}');
                  },
                  icon: const Icon(Icons.image_outlined, size: 17),
                  label: const Text('صورة الرنين'),
                ),
          child: Row(
            children: [
              Icon(
                approved ? Icons.verified : Icons.edit_note,
                color: approved ? AppColors.success : AppColors.warningIcon,
              ),
              const SizedBox(width: AppSpacing.sm),
              Text(
                approved
                    ? (r.status == ReportStatus.sent
                          ? 'تم الإرسال إلى المريض'
                          : 'معتمد نهائياً')
                    : 'مسودة قيد الإعداد',
                style: TextStyle(
                  fontWeight: FontWeight.w800,
                  color: approved ? AppColors.success : AppColors.warning,
                ),
              ),
              const Spacer(),
              Text(
                formatDateAr(r.createdAt),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
        InfoCard(
          title: 'معلومات المريض والفحص',
          child: Column(
            children: [
              ReportRow(label: 'الاسم', value: patient?.name ?? '—'),
              ReportRow(label: 'رقم الملف', value: patient?.mrn ?? r.patientId),
              ReportRow(label: 'الفحص', value: exam?.type ?? '—'),
              ReportRow(label: 'رقم الفحص', value: r.examId ?? '—'),
            ],
          ),
        ),
        InfoCard(
          title: 'ملخص تحليل الذكاء الاصطناعي',
          child: Text(
            r.aiReviewSummary,
            style: const TextStyle(height: 1.7, fontSize: 13.5),
          ),
        ),
        InfoCard(
          title: 'تشخيص الطبيب',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.diagnosis,
                style: const TextStyle(
                  height: 1.7,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (r.clinicalNotes != null) ...[
                const Divider(height: 20),
                const Text(
                  'الملاحظات السريرية',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  r.clinicalNotes!,
                  style: const TextStyle(
                    height: 1.6,
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        InfoCard(
          title: 'خطة العلاج',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                r.treatmentPlan.summary ?? '—',
                style: const TextStyle(height: 1.7, fontSize: 13.5),
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'الأدوية',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 6),
              if (r.treatmentPlan.medications.isEmpty)
                const Text(
                  'لا توجد أدوية موصوفة.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textSecondary,
                  ),
                )
              else
                ...r.treatmentPlan.medications.map(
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
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                r.treatmentPlan.followUp ?? '—',
                style: const TextStyle(fontSize: 13, height: 1.6),
              ),
              const SizedBox(height: AppSpacing.md),
              const Text(
                'تعليمات المريض',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                r.treatmentPlan.instructions ?? '—',
                style: const TextStyle(fontSize: 13, height: 1.6),
              ),
            ],
          ),
        ),
        if (approved && r.approvedBy != null)
          InfoCard(
            title: 'الاعتماد',
            child: Column(
              children: [
                ReportRow(label: 'اعتمد بواسطة', value: r.approvedBy!),
                ReportRow(
                  label: 'التاريخ',
                  value: formatDateAr(r.approvedAt),
                ),
              ],
            ),
          ),
        if (!approved && canApprove) ...[
          PrimaryButton(
            label: 'اعتماد التقرير نهائياً',
            icon: Icons.verified_outlined,
            loading: busy,
            onPressed: _approve,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: SecondaryButton(
                  label: 'إرسال للبوابة',
                  icon: Icons.send_outlined,
                  onPressed: busy ? null : _sendToPatient,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SecondaryButton(
                  label: 'إرسال بالبريد',
                  icon: Icons.email_outlined,
                  onPressed: busy ? null : _sendToPatientEmail,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          GhostButton(
            label: 'تعديل التقرير',
            icon: Icons.edit_outlined,
            onPressed: () => context.push('/app/diagnosis/${r.examId ?? ''}'),
          ),
        ] else if (approved) ...[
          const Padding(
            padding: EdgeInsets.only(bottom: AppSpacing.md),
            child: AlertBanner(
              type: AlertType.success,
              message:
                  'هذا التقرير معتمد ومؤمّن. لا يمكن تعديله بعد الاعتماد.',
            ),
          ),
          SecondaryButton(
            label: r.status == ReportStatus.sent
                ? 'تم الإرسال لبوابة المريض'
                : 'إرسال إلى بوابة المريض',
            icon: Icons.send_outlined,
            loading: busy,
            onPressed: r.status == ReportStatus.sent ? null : _sendToPatient,
          ),
          if (canApprove) ...[
            const SizedBox(height: 10),
            SecondaryButton(
              label: 'إرسال إلى المريض عبر البريد',
              icon: Icons.email_outlined,
              onPressed: busy ? null : _sendToPatientEmail,
            ),
          ],
        ],
      ],
    );
  }
}
