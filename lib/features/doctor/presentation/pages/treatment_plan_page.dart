import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/utils/email_launcher.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../medical_reports/domain/entities/medical_report.dart';
import '../../../patients/domain/entities/patient.dart';

class TreatmentPlanPage extends ConsumerStatefulWidget {
  const TreatmentPlanPage({super.key, required this.reportId});

  final String reportId;

  @override
  ConsumerState<TreatmentPlanPage> createState() => _TreatmentPlanPageState();
}

class _TreatmentPlanPageState extends ConsumerState<TreatmentPlanPage> {
  final summary = TextEditingController();
  final followUp = TextEditingController();
  final instructions = TextEditingController();
  final medName = TextEditingController();
  final medDose = TextEditingController();
  final medDuration = TextEditingController();
  List<Medication> medications = [];
  MedicalReport? report;
  Patient? patient;
  Examination? exam;
  String? error;
  bool loading = false;
  bool _loadingReport = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loadingReport = true;
      error = null;
    });
    try {
      final value =
          await ref.read(reportRepositoryProvider).getById(widget.reportId);
      if (!mounted) return;
      Patient? loadedPatient;
      Examination? loadedExam;
      if (value != null) {
        final extras = await Future.wait<Object?>([
          ref.read(patientRepositoryProvider).getById(value.patientId),
          if (value.examId != null)
            ref.read(examinationRepositoryProvider).getById(value.examId!)
          else
            Future<Examination?>.value(null),
        ]);
        loadedPatient = extras[0] as Patient?;
        loadedExam = extras[1] as Examination?;
      }
      if (!mounted) return;
      setState(() {
        report = value;
        patient = loadedPatient;
        exam = loadedExam;
        _loadingReport = false;
        if (value != null) {
          summary.text = value.treatmentPlan.summary ?? '';
          followUp.text = value.treatmentPlan.followUp ?? '';
          instructions.text = value.treatmentPlan.instructions ?? '';
          medications = List<Medication>.from(value.treatmentPlan.medications);
        }
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          _loadingReport = false;
          error = 'تعذر تحميل بيانات التقرير.';
        });
      }
    }
  }

  @override
  void dispose() {
    summary.dispose();
    followUp.dispose();
    instructions.dispose();
    medName.dispose();
    medDose.dispose();
    medDuration.dispose();
    super.dispose();
  }

  void _addMedication() {
    if (medName.text.trim().isEmpty) {
      setState(() => error = 'اكتب اسم الدواء قبل الإضافة.');
      return;
    }
    setState(() {
      medications.add(
        Medication(
          name: medName.text.trim(),
          dosage: medDose.text.trim().isEmpty ? '—' : medDose.text.trim(),
          duration: medDuration.text.trim().isEmpty
              ? '—'
              : medDuration.text.trim(),
        ),
      );
      medName.clear();
      medDose.clear();
      medDuration.clear();
      error = null;
    });
  }

  Future<MedicalReport?> _savePlan({required bool goNext}) async {
    FocusScope.of(context).unfocus();
    if (report == null) return null;
    if (summary.text.trim().isEmpty) {
      setState(() => error = 'ملخص خطة العلاج مطلوب.');
      return null;
    }
    setState(() {
      loading = true;
      error = null;
    });
    final pendingName = medName.text.trim();
    final effectiveMedications = <Medication>[
      ...medications,
      if (pendingName.isNotEmpty)
        Medication(
          name: pendingName,
          dosage: medDose.text.trim().isEmpty ? '—' : medDose.text.trim(),
          duration: medDuration.text.trim().isEmpty
              ? '—'
              : medDuration.text.trim(),
        ),
    ];
    final updated = MedicalReport(
      id: report!.id,
      patientId: report!.patientId,
      examId: report!.examId,
      status: ReportStatus.draft,
      createdAt: report!.createdAt,
      diagnosis: report!.diagnosis,
      clinicalNotes: report!.clinicalNotes,
      treatmentPlan: TreatmentPlan(
        summary: summary.text.trim(),
        medications: effectiveMedications,
        followUp: followUp.text.trim().isEmpty ? null : followUp.text.trim(),
        instructions: instructions.text.trim().isEmpty
            ? null
            : instructions.text.trim(),
      ),
      aiReviewSummary: report!.aiReviewSummary,
      approvedBy: report!.approvedBy,
      approvedAt: report!.approvedAt,
    );
    if (report!.examId == null) {
      setState(() {
        loading = false;
        error = 'لا يمكن حفظ خطة علاج دون فحص مرتبط.';
      });
      return null;
    }
    final repo = ref.read(reportRepositoryProvider);
    final items = <Map<String, dynamic>>[
      for (final m in effectiveMedications)
        {
          'item_type': 'MEDICATION',
          'description': m.name,
          'dosage': m.dosage,
          'duration': m.duration,
        },
      if (instructions.text.trim().isNotEmpty)
        {
          'item_type': 'OTHER',
          'description':
              '${AppConstants.patientInstructionsPrefix}${instructions.text.trim()}',
        },
    ];
    final savedPlan = await repo.saveTreatmentPlan(
      examId: report!.examId!,
      summary: summary.text.trim(),
      followUp: followUp.text.trim().isEmpty ? null : followUp.text.trim(),
      items: items,
    );
    if (!mounted) return null;
    if (savedPlan case Err(:final failure)) {
      setState(() {
        loading = false;
        error = failure.message;
      });
      return null;
    }
    final result = await repo.createDraft(updated);
    if (!mounted) return null;
    setState(() => loading = false);
    switch (result) {
      case Success(:final value):
        report = value;
        ref.read(selectionProvider.notifier).selectReport(value.id);
        ref.read(clinicTickProvider.notifier).state++;
        showToast(
          context,
          'تم حفظ خطة العلاج.',
          color: AppColors.success,
        );
        if (goNext) context.push('/app/report/${value.id}');
        return value;
      case Err(:final failure):
        setState(() => error = failure.message);
        return null;
    }
  }

  Future<void> _save(bool goNext) => _savePlan(goNext: goNext);

  Future<void> _sendToPatientEmail() async {
    final address = patient?.email?.trim() ?? '';
    if (!isValidEmail(address)) {
      showToast(
        context,
        'لا يوجد بريد إلكتروني مسجل لهذا المريض.',
        color: AppColors.warning,
      );
      return;
    }
    final saved = await _savePlan(goNext: false);
    if (saved == null || !mounted) return;
    final msg = buildMedicalReportEmail(
      report: saved,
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
    if (_loadingReport) {
      return const SaleemPage(
        title: 'الخطة العلاجية',
        children: [
          Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    if (report == null) {
      return SaleemPage(
        title: 'الخطة العلاجية',
        children: [
          ErrorState(
            message: error ?? 'لم يتم العثور على التقرير المطلوب.',
            onRetry: _load,
          ),
        ],
      );
    }

    return SaleemPage(
      title: 'الخطة العلاجية',
      children: [
        const ClinicalStepBar(currentStep: 2),
        InfoCard(
          title: 'التشخيص المُدخل',
          child: Text(
            report!.diagnosis,
            style: const TextStyle(height: 1.7, fontSize: 13.5),
          ),
        ),
        InfoCard(
          title: 'ملخص العلاج والأدوية',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SaleemTextField(
                label: 'ملخص خطة العلاج *',
                controller: summary,
                hint: 'مثال: إدارة محافظة مع مراقبة عن كثب',
                maxLines: 3,
                onChanged: (_) {
                  if (error != null) setState(() => error = null);
                },
              ),
              const Divider(height: 24),
              const Text(
                'الأدوية الموصوفة',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              if (medications.isNotEmpty) ...[
                ...medications.asMap().entries.map(
                  (entry) => Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                      vertical: AppSpacing.sm,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primaryLight,
                      borderRadius: BorderRadius.circular(AppRadius.sm),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.2),
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.medication_outlined,
                          color: AppColors.primary,
                          size: 20,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry.value.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13.5,
                                  color: AppColors.primaryDark,
                                ),
                              ),
                              Text(
                                '${entry.value.dosage} · ${entry.value.duration}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'حذف الدواء',
                          onPressed: () =>
                              setState(() => medications.removeAt(entry.key)),
                          icon: const Icon(
                            Icons.delete_outline,
                            color: AppColors.danger,
                            size: 20,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
              ],
              SaleemTextField(
                label: 'اسم الدواء',
                controller: medName,
                hint: 'اختياري',
                prefixIcon: Icons.medication_outlined,
              ),
              Row(
                children: [
                  Expanded(
                    child: SaleemTextField(
                      label: 'الجرعة',
                      controller: medDose,
                      hint: 'قرص كل 8 ساعات',
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: SaleemTextField(
                      label: 'المدة',
                      controller: medDuration,
                      hint: '7 أيام',
                    ),
                  ),
                ],
              ),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton.icon(
                  onPressed: _addMedication,
                  icon: const Icon(Icons.add),
                  label: const Text('إضافة الدواء للقائمة'),
                ),
              ),
            ],
          ),
        ),
        InfoCard(
          title: 'المتابعة والتعليمات',
          child: Column(
            children: [
              SaleemTextField(
                label: 'موعد المتابعة',
                controller: followUp,
                hint: 'مثال: مراجعة بعد 3 أشهر',
                maxLines: 2,
              ),
              SaleemTextField(
                label: 'تعليمات المريض',
                controller: instructions,
                hint: 'تعليمات عامة للمريض',
                maxLines: 3,
              ),
            ],
          ),
        ),
        if (error != null) ...[
          AlertBanner(type: AlertType.error, message: error!),
          const SizedBox(height: AppSpacing.md),
        ],
        PrimaryButton(
          label: 'حفظ وإنشاء التقرير النهائي',
          icon: Icons.description_outlined,
          loading: loading,
          onPressed: () => _save(true),
        ),
        const SizedBox(height: 10),
        Row(
          children: [
            Expanded(
              child: SecondaryButton(
                label: 'إرسال بالبريد',
                icon: Icons.email_outlined,
                onPressed: loading ? null : _sendToPatientEmail,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: GhostButton(
                label: 'حفظ المسودة',
                onPressed: loading ? null : () => _save(false),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
