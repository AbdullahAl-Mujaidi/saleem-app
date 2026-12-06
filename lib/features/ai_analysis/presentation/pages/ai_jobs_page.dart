import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_constants.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../patients/domain/entities/patient.dart';
import '../../domain/entities/ai_result.dart';

class AiJobsPage extends ConsumerStatefulWidget {
  const AiJobsPage({super.key});

  @override
  ConsumerState<AiJobsPage> createState() => _AiJobsPageState();
}

class _AiJobsData {
  const _AiJobsData(this.jobs, this.exams, this.patientNames);
  final List<AiResult> jobs;
  final List<Examination> exams;
  final Map<String, String> patientNames;
}

class _AiJobsPageState extends ConsumerState<AiJobsPage> {
  String _query = '';
  String _status = 'all';
  bool _predicting = false;

  Future<_AiJobsData> _load() async {
    final results = await Future.wait([
      ref.read(aiAnalysisRepositoryProvider).getJobs(),
      ref.read(examinationRepositoryProvider).getAll(),
      ref.read(patientRepositoryProvider).getPatients(),
    ]);
    final jobs = results[0] as List<AiResult>;
    final exams = results[1] as List<Examination>;
    final patients = results[2] as List<Patient>;
    final names = <String, String>{for (final p in patients) p.id: p.name};
    return _AiJobsData(jobs, exams, names);
  }

  Future<void> _startExamAnalysis(String examId) async {
    if (_predicting) return;
    setState(() => _predicting = true);
    try {
      final result = await ref
          .read(aiAnalysisRepositoryProvider)
          .predictLive(examId: examId);
      if (!mounted) return;
      if (result case Success(:final value)) {
        ref.read(selectionProvider.notifier).selectJob(value.id);
        context.push('/app/ai-result/${value.id}');
      } else if (result case Err(:final failure)) {
        showToast(context, failure.message, color: AppColors.danger);
      }
    } finally {
      if (mounted) setState(() => _predicting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(clinicTickProvider);
    return FutureBuilder<_AiJobsData>(
      future: _load(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SaleemPage(
            title: 'مهام الذكاء الاصطناعي',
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
            title: 'مهام الذكاء الاصطناعي',
            children: [
              ErrorState(
                message: 'تعذر تحميل مهام الذكاء الاصطناعي.',
                onRetry: () => ref.read(clinicTickProvider.notifier).state++,
              ),
            ],
          );
        }
        final data = snapshot.data!;
        final examMap = {for (final e in data.exams) e.id: e};
        final available = data.exams
            .where(
              (e) =>
                  e.mriFile != null && !data.jobs.any((j) => j.examId == e.id),
            )
            .toList();

        final q = _query.trim().toLowerCase();
        final jobs = data.jobs.where((j) {
          final exam = examMap[j.examId];
          final patientName = exam == null
              ? ''
              : (data.patientNames[exam.patientId] ?? '');
          final matchStatus = _status == 'all' || j.status.name == _status;
          final matchQuery =
              q.isEmpty ||
              patientName.toLowerCase().contains(q) ||
              (exam?.type.toLowerCase().contains(q) ?? false) ||
              j.id.toLowerCase().contains(q);
          return matchStatus && matchQuery;
        }).toList();

        return SaleemPage(
          title: 'مهام الذكاء الاصطناعي',
          onRefresh: () async {
            ref.read(firestoreCacheProvider).invalidateTags(const [
              CacheTags.ai,
              CacheTags.exams,
              CacheTags.patients,
            ]);
            ref.read(clinicTickProvider.notifier).state++;
          },
          children: [
            const AlertBanner(
              type: AlertType.ai,
              message: AppConstants.researchAiDisclaimerAr,
            ),
            if (_predicting) ...[
              const SizedBox(height: AppSpacing.md),
              const LinearProgressIndicator(color: AppColors.accent),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'جارٍ إرسال صورة الفحص إلى خدمة التحليل… قد يستغرق ذلك حتى دقيقتين.',
                textAlign: TextAlign.center,
                style: TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            if (available.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: AppSpacing.md),
                child: PrimaryButton(
                  label: 'بدء تحليل فحص جديد (${available.length})',
                  icon: Icons.auto_awesome,
                  loading: _predicting,
                  onPressed: _predicting
                      ? null
                      : () {
                          if (available.length == 1) {
                            _startExamAnalysis(available.first.id);
                            return;
                          }
                          showSaleemSheet(
                            context,
                            title: 'اختر الفحص للتحليل',
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final ex in available)
                                  ListTile(
                                    leading: const CircleAvatar(
                                      backgroundColor: AppColors.primaryLight,
                                      child: Icon(
                                        Icons.image_outlined,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                    title: Text(
                                      data.patientNames[ex.patientId] ?? 'مريض',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${ex.type} · ${formatDateAr(ex.date)}',
                                    ),
                                    trailing: const Icon(Icons.chevron_left),
                                    onTap: () {
                                      Navigator.pop(context);
                                      _startExamAnalysis(ex.id);
                                    },
                                  ),
                              ],
                            ),
                          );
                        },
                ),
              ),
            SearchField(
              hint: 'بحث باسم المريض أو نوع الفحص...',
              onChanged: (v) => setState(() => _query = v),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('الكل', 'all'),
                  _chip('مكتمل', 'completed'),
                  _chip('قيد المعالجة', 'processing'),
                  _chip('بانتظار', 'pending'),
                  _chip('فشل', 'failed'),
                ],
              ),
            ),
            SectionTitle('المهام (${jobs.length})'),
            if (jobs.isEmpty)
              const EmptyState(
                title: 'لا توجد مهام مطابقة',
                subtitle: 'ابدأ تحليلاً من فحص يحتوي على صورة مرفقة.',
              )
            else
              ...jobs.map((job) {
                final exam = examMap[job.examId];
                final patientName = exam == null
                    ? 'مريض غير معروف'
                    : (data.patientNames[exam.patientId] ?? 'مريض غير معروف');
                return Container(
                  margin: const EdgeInsets.only(bottom: 10),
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
                        backgroundColor: AppColors.aiSurface,
                        child: Icon(
                          Icons.auto_awesome,
                          color: AppColors.accent,
                        ),
                      ),
                      title: Text(
                        '$patientName — ${exam?.type ?? job.examId}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      subtitle: Text(
                        job.confidence != null &&
                                job.status == AiJobStatus.completed
                            ? '${job.model} · الثقة ${job.confidence}%'
                            : '${job.model} · ${job.id}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: _jobBadge(job.status),
                      onTap: _predicting
                          ? null
                          : () {
                              ref
                                  .read(selectionProvider.notifier)
                                  .selectJob(job.id);
                              if (job.status == AiJobStatus.processing ||
                                  job.status == AiJobStatus.pending) {
                                context.push('/app/ai-processing/${job.id}');
                              } else if (job.status == AiJobStatus.completed) {
                                context.push('/app/ai-result/${job.id}');
                              } else {
                                showToast(
                                  context,
                                  'فشلت معالجة هذه المهمة. يمكن إعادة تشغيل التحليل من الفحص.',
                                  color: AppColors.danger,
                                );
                              }
                            },
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }

  Widget _chip(String label, String value) {
    final active = _status == value;
    return Padding(
      padding: const EdgeInsetsDirectional.only(end: AppSpacing.sm),
      child: ChoiceChip(
        label: Text(label),
        selected: active,
        onSelected: (_) => setState(() => _status = value),
      ),
    );
  }

  Widget _jobBadge(AiJobStatus status) {
    switch (status) {
      case AiJobStatus.processing:
        return const StatusBadge(
          label: 'قيد المعالجة',
          color: AppColors.primary,
          background: AppColors.primaryLight,
        );
      case AiJobStatus.completed:
        return const StatusBadge(
          label: 'مكتمل',
          color: AppColors.success,
          background: AppColors.successBg,
        );
      case AiJobStatus.failed:
        return const StatusBadge(
          label: 'فشل',
          color: AppColors.danger,
          background: AppColors.dangerBg,
        );
      case AiJobStatus.pending:
        return const StatusBadge(
          label: 'بانتظار',
          color: AppColors.warning,
          background: AppColors.warningBg,
        );
    }
  }
}
