import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/shell/app_shell.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/home_loading_view.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/offline_bootstrap_view.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../administration/domain/entities/system_user.dart';
import '../../../ai_analysis/domain/entities/ai_result.dart';
import '../../../authentication/domain/entities/session_user.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../examinations/domain/entities/examination.dart';
import '../../../medical_reports/domain/entities/medical_report.dart';
import '../../../patients/domain/entities/patient.dart';

Future<T> _safe<T>(Future<T> future, T fallback) async {
  try {
    return await future;
  } on Object catch (e) {
    debugBackend('dashboard_section', e);
    return fallback;
  }
}

void _invalidateDashboardCache(WidgetRef ref) {
  ref.read(firestoreCacheProvider).invalidateTags(const [
    CacheTags.patients,
    CacheTags.exams,
    CacheTags.ai,
    CacheTags.reports,
    CacheTags.users,
    CacheTags.audit,
  ]);
  ref.read(clinicTickProvider.notifier).state++;
}

class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    ref.watch(clinicTickProvider);
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null) {
      // Loading spinner for the first minute, then the offline retry state.
      if (ref.watch(authBootstrapTimedOutProvider)) {
        return const OfflineHomeView();
      }
      return const HomeLoadingView();
    }
    final s = AppStrings.of(context);
    switch (user.role) {
      case UserRole.admin:
        return _AdminDash(s: s, user: user);
      case UserRole.receptionist:
        return _ReceptionDash(s: s, user: user);
      case UserRole.radiology:
      case UserRole.radiologist:
        return _RadioDash(s: s, user: user);
      case UserRole.doctor:
        return _DoctorDash(s: s, user: user);
      case UserRole.patient:
        return const SizedBox.shrink();
    }
  }
}

class _AdminDash extends ConsumerWidget {
  const _AdminDash({required this.s, required this.user});
  final AppStrings s;
  final SessionUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final patients = ref.watch(patientRepositoryProvider);
    final exams = ref.watch(examinationRepositoryProvider);
    final jobs = ref.watch(aiAnalysisRepositoryProvider);
    final reports = ref.watch(reportRepositoryProvider);
    final admin = ref.watch(adminRepositoryProvider);

    return FutureBuilder(
      future: Future.wait([
        _safe(patients.getPatients(), <Patient>[]),
        _safe(exams.getAll(), <Examination>[]),
        _safe(jobs.getJobs(), <AiResult>[]),
        _safe(reports.getAll(), <MedicalReport>[]),
        _safe(admin.getUsers(), <SystemUser>[]),
        _safe(admin.getAuditLogs(), <AuditLog>[]),
      ]),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: ErrorState(
              message: 'تعذر تحميل بيانات لوحة التحكم.',
              onRetry: () => _invalidateDashboardCache(ref),
            ),
          );
        }
        final pts = snap.data![0] as List<Patient>;
        final examList = snap.data![1] as List<Examination>;
        final jobList = snap.data![2] as List<AiResult>;
        final reportList = snap.data![3] as List<MedicalReport>;
        final users = snap.data![4] as List<SystemUser>;
        final logs = snap.data![5] as List<AuditLog>;

        return RefreshIndicator(
          onRefresh: () async => _invalidateDashboardCache(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 90),
            children: [
              DashboardHero(
                greeting: s.isAr ? 'أهلاً ${user.name}' : 'Hello, ${user.name}',
                subtitle:
                    s.isAr ? user.role.labelAr() : user.role.labelEn(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.42,
                  children: [
                    StatCard(
                      icon: Icons.groups_outlined,
                      value: '${pts.length}',
                      label: 'المرضى المسجلون',
                      color: AppColors.primary,
                      onTap: () => context.go('/app/patients'),
                    ),
                    StatCard(
                      icon: Icons.verified_outlined,
                      value:
                          '${reportList.where((r) => r.status != ReportStatus.draft).length}',
                      label: 'التقارير المعتمدة',
                      color: AppColors.success,
                    ),
                    StatCard(
                      icon: Icons.image_outlined,
                      value:
                          '${examList.where((e) => e.status != ExamStatus.approved).length}',
                      label: 'الفحوصات النشطة',
                      color: AppColors.warningIcon,
                    ),
                    StatCard(
                      icon: Icons.auto_awesome_outlined,
                      value: '${jobList.length}',
                      label: 'مهام الذكاء الاصطناعي',
                      color: AppColors.accent,
                      onTap: () => context.go('/app/audit'),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.base,
                  10,
                  AppSpacing.base,
                  0,
                ),
                child: StatCard(
                  icon: Icons.manage_accounts_outlined,
                  value: '${users.length}',
                  label: 'مستخدمو النظام',
                  color: AppColors.primary,
                  wide: true,
                  onTap: () => context.go('/app/users'),
                ),
              ),
              _Section(
                'النشاط الأخير',
                action: 'عرض السجل',
                onAction: () => context.go('/app/audit'),
              ),
              if (logs.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.base),
                  child: InfoCard(
                    child: Text(
                      'لا توجد أنشطة مسجلة حتى الآن.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ...logs.take(5).map(
                      (log) => Container(
                        margin: const EdgeInsets.fromLTRB(
                          AppSpacing.base,
                          0,
                          AppSpacing.base,
                          AppSpacing.sm,
                        ),
                        padding: const EdgeInsets.all(AppSpacing.md),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.md),
                          border: Border.all(color: AppColors.border),
                          boxShadow: AppElevation.card,
                        ),
                        child: Row(
                          children: [
                            const CircleAvatar(
                              radius: 18,
                              backgroundColor: AppColors.primaryLight,
                              child: Icon(
                                Icons.history,
                                color: AppColors.primary,
                                size: 18,
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    log.action,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13.5,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${log.user} · ${log.target}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              log.time.split(' ').last,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
            ],
          ),
        );
      },
    );
  }
}

class _ReceptionDash extends ConsumerWidget {
  const _ReceptionDash({required this.s, required this.user});
  final AppStrings s;
  final SessionUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: Future.wait([
        _safe(ref.watch(patientRepositoryProvider).getPatients(), <Patient>[]),
        _safe(
          ref.watch(examinationRepositoryProvider).getAll(),
          <Examination>[],
        ),
      ]),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: ErrorState(
              message: 'تعذر تحميل بيانات الاستقبال.',
              onRetry: () => _invalidateDashboardCache(ref),
            ),
          );
        }
        final pts = snap.data![0] as List<Patient>;
        final exams = snap.data![1] as List<Examination>;
        final today = DateTime.now().toIso8601String().substring(0, 10);
        final registeredToday = pts
            .where((p) => p.registeredDate == today)
            .length;
        final awaitingExam = exams
            .where((e) => e.status == ExamStatus.pendingUpload)
            .length;

        return RefreshIndicator(
          onRefresh: () async => _invalidateDashboardCache(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 90),
            children: [
              DashboardHero(
                greeting: s.isAr ? 'أهلاً ${user.name}' : 'Hello, ${user.name}',
                subtitle: s.isAr ? user.role.labelAr() : user.role.labelEn(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.92,
                  children: [
                    StatCard(
                      icon: Icons.groups_outlined,
                      value: '${pts.length}',
                      label: 'المرضى المسجلون',
                      color: AppColors.primary,
                      onTap: () => context.go('/app/patients'),
                    ),
                    StatCard(
                      icon: Icons.person_add_outlined,
                      value: '$registeredToday',
                      label: 'المسجلون اليوم',
                      color: AppColors.success,
                    ),
                    StatCard(
                      icon: Icons.schedule_outlined,
                      value: '$awaitingExam',
                      label: 'بانتظار الفحص',
                      color: AppColors.warningIcon,
                    ),
                  ],
                ),
              ),
              const _Section('إجراءات سريعة'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: Row(
                  children: [
                    Expanded(
                      child: QuickCard(
                        icon: Icons.groups_outlined,
                        label: 'قائمة المرضى',
                        color: AppColors.primary,
                        onTap: () => context.go('/app/patients'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: QuickCard(
                        icon: Icons.person_add_alt_1_outlined,
                        label: 'تسجيل مريض جديد',
                        color: AppColors.success,
                        onTap: () => context.go('/app/register-patient'),
                      ),
                    ),
                  ],
                ),
              ),
              _Section(
                'المرضى الأخيرون',
                action: 'عرض الكل',
                onAction: () => context.go('/app/patients'),
              ),
              if (pts.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.base),
                  child: InfoCard(
                    child: Text(
                      'لا يوجد مرضى مسجلون بعد.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ...pts.take(4).map((p) => _patientRow(context, ref, p)),
            ],
          ),
        );
      },
    );
  }
}

class _RadioDash extends ConsumerWidget {
  const _RadioDash({required this.s, required this.user});
  final AppStrings s;
  final SessionUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: Future.wait([
        _safe(ref.watch(patientRepositoryProvider).getPatients(), <Patient>[]),
        _safe(
          ref.watch(examinationRepositoryProvider).getAll(),
          <Examination>[],
        ),
      ]),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: ErrorState(
              message: 'تعذر تحميل بيانات قسم الأشعة.',
              onRetry: () => _invalidateDashboardCache(ref),
            ),
          );
        }
        final pts = snap.data![0] as List<Patient>;
        final exams = snap.data![1] as List<Examination>;
        final pending = exams
            .where((e) => e.status == ExamStatus.pendingUpload)
            .length;
        final processing = exams
            .where((e) => e.status == ExamStatus.processing)
            .length;
        Examination? viewable;
        for (final e in exams) {
          if (e.mriFile != null) {
            viewable = e;
            break;
          }
        }
        viewable ??= exams.isEmpty ? null : exams.first;

        return RefreshIndicator(
          onRefresh: () async => _invalidateDashboardCache(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 90),
            children: [
              DashboardHero(
                greeting: s.isAr ? 'أهلاً ${user.name}' : 'Hello, ${user.name}',
                subtitle: s.isAr ? user.role.labelAr() : user.role.labelEn(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: GridView.count(
                  crossAxisCount: 3,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  childAspectRatio: 0.92,
                  children: [
                    StatCard(
                      icon: Icons.groups_outlined,
                      value: '${pts.length}',
                      label: 'المرضى المسجلون',
                      color: AppColors.primary,
                      onTap: () => context.go('/app/patients'),
                    ),
                    StatCard(
                      icon: Icons.cloud_upload_outlined,
                      value: '$pending',
                      label: 'بانتظار الرفع',
                      color: AppColors.warningIcon,
                      onTap: () => context.go('/app/mri-upload'),
                    ),
                    StatCard(
                      icon: Icons.auto_awesome_outlined,
                      value: '$processing',
                      label: 'قيد المعالجة',
                      color: AppColors.accent,
                      onTap: () => context.go('/app/ai-jobs'),
                    ),
                  ],
                ),
              ),
              const _Section('إجراءات سريعة'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: Row(
                  children: [
                    Expanded(
                      child: QuickCard(
                        icon: Icons.groups_outlined,
                        label: 'المرضى',
                        color: AppColors.primary,
                        onTap: () => context.go('/app/patients'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: QuickCard(
                        icon: Icons.cloud_upload_outlined,
                        label: 'رفع صورة',
                        color: AppColors.secondary,
                        onTap: () => context.go('/app/mri-upload'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: QuickCard(
                        icon: Icons.image_search_outlined,
                        label: 'عارض الرنين',
                        color: AppColors.accent,
                        onTap: () {
                          if (viewable == null) {
                            showToast(
                              context,
                              'لا توجد فحوصات متاحة للعرض حالياً.',
                              color: AppColors.info,
                            );
                            return;
                          }
                          ref
                              .read(selectionProvider.notifier)
                              .selectExam(viewable.id);
                          context.push('/app/mri-viewer/${viewable.id}');
                        },
                      ),
                    ),
                  ],
                ),
              ),
              const _Section('الفحوصات الأخيرة'),
              if (exams.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.base),
                  child: InfoCard(
                    child: Text(
                      'لا توجد فحوصات مسجلة بعد.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ...exams.take(4).map((ex) {
                  Patient? pat;
                  for (final p in pts) {
                    if (p.id == ex.patientId) pat = p;
                  }
                  return _examRow(context, ref, ex, pat);
                }),
            ],
          ),
        );
      },
    );
  }
}

class _DoctorDash extends ConsumerWidget {
  const _DoctorDash({required this.s, required this.user});
  final AppStrings s;
  final SessionUser user;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: Future.wait([
        _safe(ref.watch(patientRepositoryProvider).getPatients(), <Patient>[]),
        _safe(
          ref.watch(examinationRepositoryProvider).getAll(),
          <Examination>[],
        ),
        _safe(
          ref.watch(aiAnalysisRepositoryProvider).getJobs(),
          <AiResult>[],
        ),
        _safe(
          ref.watch(reportRepositoryProvider).getAll(),
          <MedicalReport>[],
        ),
      ]),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snap.hasError) {
          return Center(
            child: ErrorState(
              message: 'تعذر تحميل بيانات الطبيب.',
              onRetry: () => _invalidateDashboardCache(ref),
            ),
          );
        }
        final pts = snap.data![0] as List<Patient>;
        final exams = snap.data![1] as List<Examination>;
        final jobs = snap.data![2] as List<AiResult>;
        final reports = snap.data![3] as List<MedicalReport>;
        final pending = exams
            .where((e) => e.status == ExamStatus.pendingReview)
            .toList();

        return RefreshIndicator(
          onRefresh: () async => _invalidateDashboardCache(ref),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 90),
            children: [
              DashboardHero(
                greeting: s.isAr ? 'أهلاً ${user.name}' : 'Hello, ${user.name}',
                subtitle: s.isAr ? user.role.labelAr() : user.role.labelEn(),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.42,
                  children: [
                    StatCard(
                      icon: Icons.groups_outlined,
                      value: '${pts.length}',
                      label: 'مرضاي',
                      color: AppColors.primary,
                      onTap: () => context.go('/app/assigned'),
                    ),
                    StatCard(
                      icon: Icons.pending_actions_outlined,
                      value: '${pending.length}',
                      label: 'بانتظار المراجعة',
                      color: AppColors.warningIcon,
                      onTap: () => context.go('/app/assigned'),
                    ),
                    StatCard(
                      icon: Icons.verified_outlined,
                      value:
                          '${reports.where((r) => r.status != ReportStatus.draft).length}',
                      label: 'التقارير المعتمدة',
                      color: AppColors.success,
                      onTap: () => context.go('/app/reports'),
                    ),
                    StatCard(
                      icon: Icons.auto_awesome_outlined,
                      value: '${jobs.length}',
                      label: 'نتائج الذكاء الاصطناعي',
                      color: AppColors.accent,
                      onTap: () => context.go('/app/ai-jobs'),
                    ),
                  ],
                ),
              ),
              _Section(
                'المراجعات المعلّقة',
                action: 'عرض الكل',
                onAction: () => context.go('/app/assigned'),
              ),
              if (pending.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(horizontal: AppSpacing.base),
                  child: InfoCard(
                    child: Text(
                      'لا توجد مراجعات معلّقة حالياً.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                ...pending.take(5).map((ex) {
                  Patient? pat;
                  for (final p in pts) {
                    if (p.id == ex.patientId) pat = p;
                  }
                  return _examRow(context, ref, ex, pat);
                }),
              const _Section('إجراءات سريعة'),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
                child: GridView.count(
                  crossAxisCount: 2,
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 1.45,
                  children: [
                    QuickCard(
                      icon: Icons.groups_outlined,
                      label: 'مرضاي',
                      color: AppColors.primary,
                      onTap: () => context.go('/app/assigned'),
                    ),
                    QuickCard(
                      icon: Icons.auto_awesome_outlined,
                      label: 'نتائج الذكاء الاصطناعي',
                      color: AppColors.accent,
                      onTap: () => context.push('/app/ai-jobs'),
                    ),
                    QuickCard(
                      icon: Icons.description_outlined,
                      label: 'التقارير الطبية',
                      color: AppColors.success,
                      onTap: () => context.go('/app/reports'),
                    ),
                    QuickCard(
                      icon: Icons.fact_check_outlined,
                      label: 'أحدث مراجعة',
                      color: AppColors.warningIcon,
                      onTap: () {
                        if (jobs.isEmpty) {
                          showToast(
                            context,
                            'لا توجد نتائج ذكاء اصطناعي للمراجعة بعد.',
                            color: AppColors.info,
                          );
                          return;
                        }
                        final completed = jobs
                            .where((j) => j.status == AiJobStatus.completed)
                            .toList();
                        final target =
                            completed.isNotEmpty ? completed.first : jobs.first;
                        ref
                            .read(selectionProvider.notifier)
                            .selectJob(target.id);
                        context.push('/app/ai-review/${target.id}');
                      },
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _Section extends StatelessWidget {
  const _Section(this.title, {this.action, this.onAction});
  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        18,
        AppSpacing.base,
        8,
      ),
      child: Row(
        children: [
          Text(title, style: AppTextStyles.section),
          const Spacer(),
          if (action != null)
            TextButton(
              onPressed: onAction,
              child: Text(
                action!,
                style: const TextStyle(
                  color: AppColors.secondary,
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

Widget _patientRow(BuildContext context, WidgetRef ref, Patient p) {
  return Container(
    margin: const EdgeInsets.fromLTRB(
      AppSpacing.base,
      0,
      AppSpacing.base,
      AppSpacing.sm,
    ),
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
        onTap: () {
          ref.read(selectionProvider.notifier).selectPatient(p.id);
          context.push('/app/patient/${p.id}');
        },
        leading: CircleAvatar(
          backgroundColor: AppColors.primary,
          child: Text(
            initialsOf(p.name),
            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
          ),
        ),
        title: Text(
          p.name,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
            color: AppColors.primaryDark,
          ),
        ),
        subtitle: Text(
          '${p.mrn} · ${p.age} سنة · ${p.gender}',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        trailing: p.lastExam == null
            ? const StatusBadge(
                label: 'جديد',
                color: AppColors.textSecondary,
                background: AppColors.grayBadge,
              )
            : StatusBadge.fromKey(p.lastExam!.status),
      ),
    ),
  );
}

Widget _examRow(
  BuildContext context,
  WidgetRef ref,
  Examination ex,
  Patient? pat,
) {
  return Container(
    margin: const EdgeInsets.fromLTRB(
      AppSpacing.base,
      0,
      AppSpacing.base,
      AppSpacing.sm,
    ),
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
        onTap: () {
          ref.read(selectionProvider.notifier).selectExam(ex.id);
          if (pat != null) {
            ref.read(selectionProvider.notifier).selectPatient(pat.id);
            context.push('/app/patient/${pat.id}');
          } else {
            context.push('/app/mri-viewer/${ex.id}');
          }
        },
        leading: CircleAvatar(
          backgroundColor: AppColors.primaryLight,
          child: Text(
            pat == null ? '?' : initialsOf(pat.name),
            style: const TextStyle(
              color: AppColors.primaryDark,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        title: Text(
          pat?.name ?? 'مريض غير معروف',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14.5,
            color: AppColors.primaryDark,
          ),
        ),
        subtitle: Text(
          '${ex.type} · ${formatDateAr(ex.date)}',
          style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
        ),
        trailing: StatusBadge.exam(ex.status),
      ),
    ),
  );
}
