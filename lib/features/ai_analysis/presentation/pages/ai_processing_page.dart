import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../domain/entities/ai_result.dart';

class AiProcessingPage extends ConsumerStatefulWidget {
  const AiProcessingPage({super.key, required this.jobId});

  final String jobId;

  @override
  ConsumerState<AiProcessingPage> createState() => _AiProcessingPageState();
}

class _AiProcessingPageState extends ConsumerState<AiProcessingPage> {
  Timer? _timer;
  bool _polling = false;
  String? error;
  AiJobStatus? status;
  bool finished = false;

  @override
  void initState() {
    super.initState();
    _poll();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) => _poll());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _poll() async {
    if (_polling) return;
    _polling = true;
    final job = await ref
        .read(aiAnalysisRepositoryProvider)
        .getById(widget.jobId);
    if (!mounted) return;
    _polling = false;

    if (job == null) {
      _timer?.cancel();
      setState(() {
        error = 'لم يتم العثور على مهمة التحليل.';
        finished = true;
      });
      return;
    }

    if (job.status == AiJobStatus.completed) {
      _timer?.cancel();
      ref.read(selectionProvider.notifier).selectJob(job.id);
      ref.read(clinicTickProvider.notifier).state++;
      if (mounted) context.go('/app/ai-result/${job.id}');
      return;
    }
    if (job.status == AiJobStatus.failed) {
      _timer?.cancel();
      setState(() {
        status = job.status;
        error = 'تعذر إتمام تحليل هذه الصورة. يمكنك إعادة المحاولة أو مراجعة الفحص.';
        finished = true;
      });
      return;
    }
    setState(() => status = job.status);
  }

  String _statusLabelAr(AiJobStatus? s) {
    switch (s) {
      case AiJobStatus.pending:
        return 'في قائمة الانتظار';
      case AiJobStatus.processing:
        return 'قيد التحليل الطبي';
      case AiJobStatus.completed:
        return 'اكتمل التحليل';
      case AiJobStatus.failed:
        return 'فشل التحليل';
      case null:
        return 'جارٍ الاتصال بالخدمة';
    }
  }

  @override
  Widget build(BuildContext context) {
    return SaleemPage(
      title: 'متابعة مهمة الذكاء الاصطناعي',
      children: [
        const AlertBanner(
          type: AlertType.ai,
          message: AppConstants.demoAiDisclaimerAr,
        ),
        const SizedBox(height: AppSpacing.lg),
        Container(
          padding: const EdgeInsets.all(AppSpacing.xl),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.border),
            boxShadow: AppElevation.card,
          ),
          child: Column(
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  color: error != null
                      ? AppColors.dangerBg
                      : AppColors.aiSurface,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  error != null ? Icons.error_outline : Icons.auto_awesome,
                  size: 36,
                  color: error != null ? AppColors.danger : AppColors.accent,
                ),
              ),
              const SizedBox(height: AppSpacing.base),
              Text(
                error != null
                    ? 'تعذر إكمال المعالجة'
                    : 'جارٍ تحليل صورة الرنين المغناطيسي…',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              Text(
                'الحالة الحالية: ${_statusLabelAr(status)}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (error == null) ...[
                const SizedBox(height: AppSpacing.lg),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                  child: const LinearProgressIndicator(
                    color: AppColors.accent,
                    backgroundColor: AppColors.primaryLight,
                    minHeight: 8,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                const Text(
                  'تُحدَّث الحالة تلقائياً كل 4 ثوانٍ حتى ظهور النتيجة.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.5,
                    color: AppColors.textMuted,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        const InfoCard(
          child: Text(
            'تُعرض النتائج فور اعتمادها وحفظها في السجل، مع وجوب المراجعة السريرية من الطبيب المعالج.',
            style: TextStyle(
              fontSize: 12.5,
              height: 1.6,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        if (error != null) ...[
          AlertBanner(type: AlertType.error, message: error!),
          const SizedBox(height: AppSpacing.md),
          PrimaryButton(
            label: 'إعادة المحاولة',
            icon: Icons.refresh,
            onPressed: () {
              setState(() {
                error = null;
                finished = false;
              });
              _poll();
              _timer ??= Timer.periodic(
                const Duration(seconds: 4),
                (_) => _poll(),
              );
            },
          ),
        ] else if (finished)
          PrimaryButton(
            label: 'عرض النتيجة',
            onPressed: () => context.go('/app/ai-result/${widget.jobId}'),
          ),
        const SizedBox(height: AppSpacing.sm),
        GhostButton(
          label: 'العودة إلى قائمة المهام',
          onPressed: () => context.go('/app/ai-jobs'),
        ),
      ],
    );
  }
}
