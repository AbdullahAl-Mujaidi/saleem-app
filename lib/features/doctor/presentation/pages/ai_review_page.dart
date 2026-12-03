import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../ai_analysis/domain/entities/ai_result.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';

class AiReviewPage extends ConsumerStatefulWidget {
  const AiReviewPage({super.key, this.jobId});

  final String? jobId;

  @override
  ConsumerState<AiReviewPage> createState() => _AiReviewPageState();
}

class _AiReviewPageState extends ConsumerState<AiReviewPage> {
  ReviewDecision? decision;
  final comment = TextEditingController();
  String? error;
  bool loading = false;
  bool _loadingJob = false;
  AiResult? job;

  @override
  void initState() {
    super.initState();
    final id = widget.jobId ?? ref.read(selectionProvider).jobId;
    if (id != null) {
      _loadingJob = true;
      ref.read(aiAnalysisRepositoryProvider).getById(id).then((value) {
        if (!mounted) return;
        setState(() {
          job = value;
          decision = value?.reviewDecision;
          comment.text = value?.reviewComment ?? '';
          _loadingJob = false;
        });
      }).catchError((_) {
        if (mounted) {
          setState(() {
            _loadingJob = false;
            error = 'تعذر تحميل نتيجة التحليل.';
          });
        }
      });
    }
  }

  @override
  void dispose() {
    comment.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (job == null || decision == null) {
      setState(() => error = 'يرجى اختيار قرار المراجعة.');
      return;
    }
    if (decision == ReviewDecision.rejected && comment.text.trim().isEmpty) {
      setState(() => error = 'يرجى ذكر سبب رفض نتيجة الذكاء الاصطناعي.');
      return;
    }
    setState(() {
      loading = true;
      error = null;
    });
    final user = ref.read(authControllerProvider).valueOrNull;
    final result = await ref
        .read(aiAnalysisRepositoryProvider)
        .saveReview(
          jobId: job!.id,
          decision: decision!,
          comment: comment.text.trim(),
          reviewedBy: user?.name ?? 'الطبيب المعالج',
        );
    if (!mounted) return;
    setState(() => loading = false);
    switch (result) {
      case Success():
        ref.read(clinicTickProvider.notifier).state++;
        showToast(
          context,
          'تم حفظ قرار المراجعة.',
          color: AppColors.success,
        );
        context.push('/app/diagnosis/${job!.examId}');
      case Err(:final failure):
        setState(() => error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loadingJob) {
      return const SaleemPage(
        title: 'مراجعة نتائج الذكاء الاصطناعي',
        children: [
          Padding(
            padding: EdgeInsets.all(48),
            child: Center(child: CircularProgressIndicator()),
          ),
        ],
      );
    }
    if (job == null) {
      return const SaleemPage(
        title: 'مراجعة نتائج الذكاء الاصطناعي',
        children: [
          EmptyState(
            title: 'لم يتم اختيار نتيجة للمراجعة',
            subtitle: 'اختر نتيجة من شاشة نتائج الذكاء الاصطناعي.',
          ),
        ],
      );
    }

    return SaleemPage(
      title: 'مراجعة نتائج الذكاء الاصطناعي',
      children: [
        const ClinicalStepBar(currentStep: 0),
        const AlertBanner(
          type: AlertType.ai,
          message: AppConstants.demoAiDisclaimerAr,
        ),
        const SizedBox(height: AppSpacing.md),
        InfoCard(
          title: 'ملخص الذكاء الاصطناعي',
          trailing: TextButton.icon(
            onPressed: () {
              ref.read(selectionProvider.notifier).selectExam(job!.examId);
              context.push('/app/mri-viewer/${job!.examId}');
            },
            icon: const Icon(Icons.image_outlined, size: 17),
            label: const Text('صورة الرنين'),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ReportRow(label: 'الفحص', value: job!.examId),
              ReportRow(label: 'الثقة', value: '${job!.confidence ?? 0}٪'),
              if (job!.isLowConfidence)
                const Padding(
                  padding: EdgeInsets.only(top: AppSpacing.sm),
                  child: AlertBanner(
                    type: AlertType.warning,
                    message:
                        'نتيجة منخفضة الثقة — تستلزم تدقيقاً سريرياً إضافياً.',
                  ),
                ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                job!.summary ?? 'لا يوجد ملخص.',
                style: const TextStyle(height: 1.7, fontSize: 13.5),
              ),
            ],
          ),
        ),
        const SectionTitle('قرار مراجعة الطبيب'),
        RadioGroup<ReviewDecision>(
          groupValue: decision,
          onChanged: (value) => setState(() => decision = value),
          child: Column(
            children: [
              for (final d in ReviewDecision.values) _decisionCard(d),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.sm),
        SaleemTextField(
          label: decision == ReviewDecision.rejected
              ? 'تعليق الطبيب (سبب الرفض مطلوب) *'
              : 'تعليق الطبيب',
          controller: comment,
          hint: 'اكتب ملاحظاتك السريرية أو سبب الرفض',
          maxLines: 4,
          onChanged: (_) {
            if (error != null) setState(() => error = null);
          },
        ),
        if (job!.reviewDecision != null && job!.reviewedBy != null)
          InfoCard(
            title: 'سجل المراجعة السابق',
            child: Column(
              children: [
                ReportRow(label: 'القرار', value: _label(job!.reviewDecision!)),
                ReportRow(label: 'الطبيب', value: job!.reviewedBy!),
                ReportRow(
                  label: 'التاريخ',
                  value: formatDateAr(job!.reviewedAt),
                ),
              ],
            ),
          ),
        if (error != null) ...[
          AlertBanner(type: AlertType.error, message: error!),
          const SizedBox(height: AppSpacing.md),
        ],
        PrimaryButton(
          label: 'حفظ قرار المراجعة والمتابعة للتشخيص',
          icon: Icons.fact_check_outlined,
          loading: loading,
          onPressed: _save,
        ),
      ],
    );
  }

  Widget _decisionCard(ReviewDecision d) {
    final selected = decision == d;
    final color = switch (d) {
      ReviewDecision.accepted => AppColors.success,
      ReviewDecision.acceptedWithNotes => AppColors.primary,
      ReviewDecision.rejected => AppColors.danger,
    };
    final bg = switch (d) {
      ReviewDecision.accepted => AppColors.successBg,
      ReviewDecision.acceptedWithNotes => AppColors.primaryLight,
      ReviewDecision.rejected => AppColors.dangerBg,
    };
    final icon = switch (d) {
      ReviewDecision.accepted => Icons.check_circle_outline,
      ReviewDecision.acceptedWithNotes => Icons.rate_review_outlined,
      ReviewDecision.rejected => Icons.cancel_outlined,
    };

    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.sm),
      decoration: BoxDecoration(
        color: selected ? bg : AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: selected ? color : AppColors.border,
          width: selected ? 1.5 : 1,
        ),
        boxShadow: AppElevation.card,
      ),
      child: Material(
        type: MaterialType.transparency,
        child: ListTile(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.md),
          ),
          leading: Radio<ReviewDecision>(value: d),
          title: Row(
            children: [
              Icon(icon, size: 18, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _label(d),
                  style: TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                    color: selected ? color : AppColors.primaryDark,
                  ),
                ),
              ),
            ],
          ),
          subtitle: Text(
            _hint(d),
            style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
          ),
          onTap: () => setState(() => decision = d),
        ),
      ),
    );
  }

  String _label(ReviewDecision d) {
    switch (d) {
      case ReviewDecision.accepted:
        return 'قبول — معلومة مساعدة مفيدة';
      case ReviewDecision.acceptedWithNotes:
        return 'قبول مع ملاحظات';
      case ReviewDecision.rejected:
        return 'رفض — لا يُستخدم للتشخيص';
    }
  }

  String _hint(ReviewDecision d) {
    switch (d) {
      case ReviewDecision.accepted:
        return 'تُعتبر النتيجة دعماً سريرياً فقط.';
      case ReviewDecision.acceptedWithNotes:
        return 'قبول مع تدوين ملاحظات إضافية في التقرير.';
      case ReviewDecision.rejected:
        return 'يجب كتابة السبب. القرار الطبي النهائي للطبيب.';
    }
  }
}
