import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../ai_analysis/domain/entities/ai_result.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../medical_reports/domain/entities/medical_report.dart';
import '../../../patients/domain/entities/patient.dart';

class DiagnosisPage extends ConsumerStatefulWidget {
  const DiagnosisPage({super.key, required this.examId});

  final String examId;

  @override
  ConsumerState<DiagnosisPage> createState() => _DiagnosisPageState();
}

class _DiagnosisPageState extends ConsumerState<DiagnosisPage> {
  final diagnosis = TextEditingController();
  final notes = TextEditingController();
  String? error;
  bool loading = false;
  String? reportId;
  Examination? exam;
  Patient? patient;
  AiResult? ai;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final e = await ref
        .read(examinationRepositoryProvider)
        .getById(widget.examId);
    if (e == null || !mounted) {
      if (mounted) setState(() => error = 'لم يتم العثور على الفحص.');
      return;
    }
    final p = await ref.read(patientRepositoryProvider).getById(e.patientId);
    final reports = await ref.read(reportRepositoryProvider).getAll();
    final aiJob = e.aiJobId == null
        ? null
        : await ref.read(aiAnalysisRepositoryProvider).getById(e.aiJobId!);
    if (!mounted) return;
    final existing = reports.where(
      (r) => r.examId == e.id && r.status == ReportStatus.draft,
    );
    setState(() {
      exam = e;
      patient = p;
      ai = aiJob;
      if (existing.isNotEmpty) {
        reportId = existing.first.id;
        diagnosis.text = existing.first.diagnosis;
        notes.text = existing.first.clinicalNotes ?? '';
      }
    });
  }

  @override
  void dispose() {
    diagnosis.dispose();
    notes.dispose();
    super.dispose();
  }

  Future<void> _save(bool goNext) async {
    FocusScope.of(context).unfocus();
    if (exam == null || patient == null) return;
    if (diagnosis.text.trim().isEmpty) {
      setState(() => error = 'التشخيص السريري مطلوب.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    final repo = ref.read(reportRepositoryProvider);
    final saved = await repo.saveDiagnosis(
      examId: exam!.id,
      assessment: notes.text.trim().isEmpty
          ? diagnosis.text.trim()
          : notes.text.trim(),
      diagnosis: diagnosis.text.trim(),
    );
    if (!mounted) return;
    if (saved case Err(:final failure)) {
      setState(() {
        loading = false;
        error = failure.message;
      });
      return;
    }

    final id = reportId ?? '';
    final report = MedicalReport(
      id: id,
      patientId: patient!.id,
      examId: exam!.id,
      status: ReportStatus.draft,
      createdAt: DateTime.now().toString().substring(0, 19),
      diagnosis: diagnosis.text.trim(),
      clinicalNotes: notes.text.trim().isEmpty ? null : notes.text.trim(),
      treatmentPlan: TreatmentPlan(),
      aiReviewSummary:
          ai?.summary ?? 'لا توجد نتيجة ذكاء اصطناعي مرتبطة بهذا الفحص.',
    );
    final result = await repo.createDraft(report);
    if (!mounted) return;
    setState(() => loading = false);
    switch (result) {
      case Success(:final value):
        reportId = value.id;
        ref.read(selectionProvider.notifier)
          ..selectReport(value.id)
          ..selectExam(exam!.id)
          ..selectPatient(patient!.id);
        ref.read(clinicTickProvider.notifier).state++;
        showToast(context, 'تم حفظ التشخيص.', color: AppColors.success);
        if (goNext) context.push('/app/treatment/${value.id}');
      case Err(:final failure):
        setState(() => error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (exam == null) {
      return SaleemPage(
        title: 'التشخيص والملاحظات',
        children: [
          if (error != null)
            AlertBanner(type: AlertType.error, message: error!)
          else
            const Padding(
              padding: EdgeInsets.all(48),
              child: Center(child: CircularProgressIndicator()),
            ),
        ],
      );
    }

    return SaleemPage(
      title: 'التشخيص والملاحظات الطبية',
      children: [
        const ClinicalStepBar(currentStep: 1),
        const AlertBanner(
          type: AlertType.ai,
          message:
              'نتائج الذكاء الاصطناعي معلومات مساعدة فقط، والقرار الطبي النهائي مسؤولية الطبيب المعالج.',
        ),
        const SizedBox(height: AppSpacing.md),
        InfoCard(
          title: 'الفحص والمريض',
          trailing: TextButton.icon(
            onPressed: () {
              ref.read(selectionProvider.notifier).selectExam(exam!.id);
              context.push('/app/mri-viewer/${exam!.id}');
            },
            icon: const Icon(Icons.image_outlined, size: 17),
            label: const Text('صورة الرنين'),
          ),
          child: Column(
            children: [
              ReportRow(label: 'المريض', value: patient?.name ?? '—'),
              ReportRow(label: 'رقم الملف', value: patient?.mrn ?? '—'),
              ReportRow(label: 'الفحص', value: '${exam!.type} · ${exam!.id}'),
              ReportRow(label: 'التاريخ', value: formatDateAr(exam!.date)),
            ],
          ),
        ),
        if (ai != null)
          InfoCard(
            title: 'ملخص تحليل الذكاء الاصطناعي',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ReportRow(label: 'الثقة', value: '${ai!.confidence ?? 0}٪'),
                const SizedBox(height: AppSpacing.xs),
                Text(
                  ai!.summary ?? 'لا يوجد ملخص.',
                  style: const TextStyle(fontSize: 13.5, height: 1.6),
                ),
              ],
            ),
          ),
        InfoCard(
          title: 'التشخيص',
          child: Column(
            children: [
              SaleemTextField(
                label: 'التشخيص السريري *',
                controller: diagnosis,
                hint: 'اكتب التشخيص السريري المستند إلى الفحص والمراجعة',
                maxLines: 4,
                onChanged: (_) {
                  if (error != null) setState(() => error = null);
                },
              ),
              SaleemTextField(
                label: 'الملاحظات السريرية والمشاهدات',
                controller: notes,
                hint: 'الأعراض، الفحص السريري، المشاهدات ذات الصلة…',
                maxLines: 5,
              ),
            ],
          ),
        ),
        if (error != null) ...[
          AlertBanner(type: AlertType.error, message: error!),
          const SizedBox(height: AppSpacing.md),
        ],
        PrimaryButton(
          label: 'حفظ التشخيص ومتابعة خطة العلاج',
          icon: Icons.arrow_forward,
          loading: loading,
          onPressed: () => _save(true),
        ),
        const SizedBox(height: 10),
        GhostButton(
          label: 'حفظ كمسودة',
          icon: Icons.save_outlined,
          onPressed: loading ? null : () => _save(false),
        ),
      ],
    );
  }
}
