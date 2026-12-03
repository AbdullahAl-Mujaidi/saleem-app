import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/app_locale.dart';
import '../../core/permissions/role_permissions.dart';
import '../../features/administration/presentation/pages/audit_page.dart';
import '../../features/administration/presentation/pages/settings_page.dart';
import '../../features/administration/presentation/pages/users_page.dart';
import '../../features/ai_analysis/presentation/pages/ai_jobs_page.dart';
import '../../features/ai_analysis/presentation/pages/ai_processing_page.dart';
import '../../features/ai_analysis/presentation/pages/ai_result_page.dart';
import '../../features/authentication/domain/entities/auth_flow_state.dart';
import '../../features/authentication/domain/entities/session_user.dart';
import '../../features/authentication/presentation/pages/forgot_password_page.dart';
import '../../features/authentication/presentation/pages/login_page.dart';
import '../../features/authentication/presentation/pages/reset_password_page.dart';
import '../../features/authentication/presentation/providers/auth_controller.dart';
import '../../features/dashboards/presentation/pages/dashboard_page.dart';
import '../../features/doctor/presentation/pages/ai_review_page.dart';
import '../../features/doctor/presentation/pages/diagnosis_page.dart';
import '../../features/doctor/presentation/pages/treatment_plan_page.dart';
import '../../features/examinations/presentation/pages/register_examination_page.dart';
import '../../features/medical_reports/presentation/pages/report_page.dart';
import '../../features/medical_reports/presentation/pages/reports_page.dart';
import '../../features/patient_portal/presentation/pages/patient_portal_page.dart';
import '../../features/patients/presentation/pages/patient_detail_page.dart';
import '../../features/patients/presentation/pages/patients_page.dart';
import '../../features/patients/presentation/pages/register_patient_page.dart';
import '../../features/radiology/presentation/pages/mri_upload_page.dart';
import '../../features/radiology/presentation/pages/mri_viewer_page.dart';
import '../../features/radiology/presentation/pages/radiology_report_page.dart';
import '../../features/splash/presentation/pages/splash_page.dart';
import '../shell/app_shell.dart';
import '../theme/app_colors.dart';
import '../theme/app_tokens.dart';
import '../../core/widgets/saleem_buttons.dart';
import '../../features/authentication/domain/entities/user_role.dart';

/// Named routes are centralised here. Screens never manage their own route
/// names, and protected routes are checked in [redirect].
final appRouterProvider = Provider<GoRouter>((ref) {
  // Do NOT `watch` auth/locale here: rebuilding the Provider<GoRouter> replaces
  // GoRouter, which unmounts LoginPage mid-submit and clears the text fields.
  // A refresh listenable lets the same router re-run `redirect` instead.
  final refresh = ValueNotifier<int>(0);
  ref.listen(authControllerProvider, (_, _) => refresh.value++);
  ref.listen(authFlowProvider, (_, _) => refresh.value++);
  ref.listen(authBootstrapDoneProvider, (_, _) => refresh.value++);
  ref.listen(authBootstrapTimedOutProvider, (_, _) => refresh.value++);
  ref.listen(authNoSessionProvider, (_, _) => refresh.value++);
  ref.listen(splashMinimumElapsedProvider, (_, _) => refresh.value++);
  ref.listen(localeControllerProvider, (_, _) => refresh.value++);
  ref.onDispose(refresh.dispose);

  return GoRouter(
    refreshListenable: refresh,
    initialLocation: '/splash',
    routes: [
      GoRoute(
        path: '/splash',
        pageBuilder: (context, state) => _FadePage(
          key: state.pageKey,
          child: const SplashPage(),
        ),
      ),
      GoRoute(
        path: '/login',
        pageBuilder: (context, state) => _FadePage(
          key: state.pageKey,
          child: const LoginPage(),
        ),
      ),
      GoRoute(
        path: '/forgot',
        builder: (context, state) => const ForgotPasswordPage(),
      ),

      GoRoute(
        path: '/reset-password',
        builder: (context, state) => const ResetPasswordPage(),
      ),
      ShellRoute(
        builder: (context, state, child) => AppShell(child: child),
        routes: [
          GoRoute(
            path: '/app',
            pageBuilder: (context, state) => _FadePage(
              key: state.pageKey,
              child: const DashboardPage(),
            ),
            routes: [
              GoRoute(
                path: 'patients',
                builder: (context, state) => const PatientsPage(),
              ),
              GoRoute(
                path: 'assigned',
                builder: (context, state) =>
                    const PatientsPage(assignedOnly: true),
              ),
              GoRoute(
                path: 'patient',
                builder: (context, state) => const PatientDetailPage(),
              ),
              GoRoute(
                path: 'patient/:patientId',
                builder: (context, state) => PatientDetailPage(
                  patientId: state.pathParameters['patientId'],
                ),
              ),
              GoRoute(
                path: 'patient/:patientId/edit',
                builder: (context, state) => RegisterPatientPage(
                  patientId: state.pathParameters['patientId'],
                ),
              ),
              GoRoute(
                path: 'patient/:patientId/register-exam',
                builder: (context, state) => RegisterExaminationPage(
                  patientId: state.pathParameters['patientId'],
                ),
              ),
              GoRoute(
                path: 'register-patient',
                builder: (context, state) => const RegisterPatientPage(),
              ),
              GoRoute(
                path: 'register-exam',
                builder: (context, state) => const RegisterExaminationPage(),
              ),
              GoRoute(
                path: 'mri-upload',
                builder: (context, state) => const MriUploadPage(),
              ),
              GoRoute(
                path: 'mri-viewer',
                builder: (context, state) => const MriViewerPage(),
              ),
              GoRoute(
                path: 'mri-viewer/:examId',
                builder: (context, state) =>
                    MriViewerPage(examId: state.pathParameters['examId']),
              ),
              GoRoute(
                path: 'radiology-report',
                builder: (context, state) => const RadiologyReportPage(),
              ),
              GoRoute(
                path: 'ai-jobs',
                builder: (context, state) => const AiJobsPage(),
              ),
              GoRoute(
                path: 'ai-processing/:jobId',
                builder: (context, state) =>
                    AiProcessingPage(jobId: state.pathParameters['jobId']!),
              ),
              GoRoute(
                path: 'ai-result',
                builder: (context, state) => const AiResultPage(),
              ),
              GoRoute(
                path: 'ai-result/:jobId',
                builder: (context, state) =>
                    AiResultPage(jobId: state.pathParameters['jobId']),
              ),
              GoRoute(
                path: 'ai-review',
                builder: (context, state) => const AiReviewPage(),
              ),
              GoRoute(
                path: 'ai-review/:jobId',
                builder: (context, state) =>
                    AiReviewPage(jobId: state.pathParameters['jobId']),
              ),
              GoRoute(
                path: 'diagnosis/:examId',
                builder: (context, state) =>
                    DiagnosisPage(examId: state.pathParameters['examId']!),
              ),
              GoRoute(
                path: 'treatment/:reportId',
                builder: (context, state) => TreatmentPlanPage(
                  reportId: state.pathParameters['reportId']!,
                ),
              ),
              GoRoute(
                path: 'reports',
                builder: (context, state) => const ReportsPage(),
              ),
              GoRoute(
                path: 'report',
                builder: (context, state) => const ReportPage(),
              ),
              GoRoute(
                path: 'report/:reportId',
                builder: (context, state) =>
                    ReportPage(reportId: state.pathParameters['reportId']),
              ),
              GoRoute(
                path: 'portal',
                builder: (context, state) => const PatientPortalPage(),
              ),
              GoRoute(
                path: 'users',
                builder: (context, state) => const UsersPage(),
              ),
              GoRoute(
                path: 'audit',
                builder: (context, state) => const AuditPage(),
              ),
              GoRoute(
                path: 'settings',
                builder: (context, state) => const SettingsPage(),
              ),
              GoRoute(
                path: 'unauthorized',
                builder: (context, state) => const UnauthorizedPage(),
              ),
            ],
          ),
        ],
      ),
    ],
    // يُقرأ من الحاوية مباشرة وليس عبر ref.read؛ لأن ref الخاص بالـ provider
    // قد يكون الهدف من تغيّر تبعية قبل إعادة بنائه (مثلاً تغيّر اللغة/الدخول)
    // فيُطلق Assertion: "Cannot use ref functions after the dependency ... changed".
    redirect: (context, state) => _redirect(
      ref.container.read(authControllerProvider).valueOrNull,
      ref.container.read(authFlowProvider),
      ref.container.read(authBootstrapDoneProvider),
      ref.container.read(splashMinimumElapsedProvider),
      ref.container.read(authNoSessionProvider),
      state,
    ),
    errorBuilder: (context, state) => Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.error_outline,
                size: 56,
                color: AppColors.danger,
              ),
              const SizedBox(height: AppSpacing.md),
              Text(
                'الصفحة غير موجودة',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                  color: AppColors.primaryDark,
                ),
              ),
              const SizedBox(height: AppSpacing.sm),
              const Text(
                'تعذر العثور على الصفحة المطلوبة. يمكنك العودة إلى الصفحة الرئيسية.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, height: 1.5),
              ),
              const SizedBox(height: AppSpacing.base),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 260),
                child: PrimaryButton(
                  label: 'العودة للوحة التحكم',
                  onPressed: () => context.go('/app'),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
});

String? _redirect(
  SessionUser? user,
  AuthFlowState flow,
  bool authReady,
  bool splashElapsed,
  bool noSession,
  GoRouterState state,
) {
  final location = state.matchedLocation;
  final waiting = !authReady || !splashElapsed;

  // Hold every deep link on the splash only until Firebase Auth answers or the
  // two-second deadline expires — never indefinitely on an offline device.
  if (waiting && location != '/splash') return '/splash';
  if (location == '/splash') {
    if (waiting) return null;
    if (flow.passwordRecovery) return '/reset-password';
    // A confirmed signed-out device goes to login, exactly as before. Only a
    // session that is still being restored (or failed to restore) opens the
    // home page, which owns the spinner/offline-retry UI.
    if (noSession) return '/login';
    return '/app';
  }

  final isAuthRoute =
      location == '/login' || location == '/forgot' || location == '/sign-up';

  if (user == null) {
    if (flow.passwordRecovery && location == '/reset-password') return null;
    if (flow.passwordRecovery) return '/reset-password';
    if (isAuthRoute) return null;
    // Signed out: send the user to login so they can sign in again.
    if (noSession) return '/login';
    // Session still restoring (or restore failed): stay on home, which shows
    // the spinner and, after the deadline, the retry button.
    return location == '/app' ? null : '/app';
  }
  if (flow.passwordRecovery && location == '/reset-password') return null;
  if (isAuthRoute) return '/app';
  if (location == '/app/unauthorized') return null;

  final role = user.role;
  final roleName = role.name;
  bool has(String permission) {
    switch (permission) {
      case 'registerPatient':
        return RolePermissions.canRegisterPatient(role);
      case 'registerExam':
        return RolePermissions.canRegisterExam(role);
      case 'uploadMri':
        return RolePermissions.canUploadMri(role);
      case 'runAi':
        return RolePermissions.canRunAi(role);
      case 'reviewAi':
        return RolePermissions.canReviewAi(role);
      case 'patients':
        return RolePermissions.canAccessPatients(role);
      case 'admin':
        return RolePermissions.canManageUsers(role);
      case 'portal':
        return roleName == 'patient';
      default:
        return false;
    }
  }

  const denied = '/app/unauthorized';

  // The patient has no dashboard tiles. Landing on '/app' therefore looked
  // frozen; send them straight to their reports portal after login.
  if (location == '/app' && roleName == 'patient') {
    return user.linkedPatientId == null ? denied : '/app/portal';
  }

  if (_is(location, '/app/users') ||
      _is(location, '/app/audit') ||
      _is(location, '/app/settings')) {
    return has('admin') ? null : denied;
  }
  if (_is(location, '/app/register-patient') || location.endsWith('/edit')) {
    return has('registerPatient') ? null : denied;
  }
  if (_is(location, '/app/register-exam')) {
    return has('registerExam') ? null : denied;
  }
  if (_is(location, '/app/mri-upload')) {
    // Image upload/change is reserved for radiology staff; admin must not use it.
    return roleName == 'radiology' ? null : denied;
  }
  if (_is(location, '/app/ai-jobs') ||
      _is(location, '/app/ai-processing') ||
      _is(location, '/app/ai-result')) {
    return has('runAi') || has('reviewAi') ? null : denied;
  }
  // Reports are read-only for admins; AI review/diagnosis remain doctor-only.
  if (_is(location, '/app/reports') || _is(location, '/app/report')) {
    return has('reviewAi') || roleName == 'admin' ? null : denied;
  }
  if (_is(location, '/app/ai-review') ||
      _is(location, '/app/diagnosis') ||
      _is(location, '/app/treatment')) {
    return has('reviewAi') ? null : denied;
  }
  if (_is(location, '/app/radiology-report')) {
    // Prototype screen: only the (not yet approved) radiologist role may see it.
    return roleName == 'radiologist' ? null : denied;
  }
  if (_is(location, '/app/portal')) {
    if (!has('portal')) return denied;
    final linkedId = user.linkedPatientId;
    if (location != '/app/portal') return null;
    return linkedId == null ? denied : null;
  }
  if (_is(location, '/app/mri-viewer')) {
    // The image viewer is allowed for every signed-in role. Firestore rules
    // enforce that a patient can only read their own exam and image file.
    return roleName == 'patient' && user.linkedPatientId == null
        ? denied
        : null;
  }
  if (_is(location, '/app/patients') ||
      _is(location, '/app/assigned') ||
      _is(location, '/app/patient')) {
    if (!has('patients')) return denied;
    if (roleName == 'patient' && location.startsWith('/app/patient/')) {
      final id = location.split('/').last;
      if (user.linkedPatientId != id) return denied;
    }
    return null;
  }
  return null;
}

bool _is(String location, String base) =>
    location == base || location.startsWith('$base/');

class _FadePage<T> extends Page<T> {
  const _FadePage({required this.child, super.key});

  final Widget child;

  @override
  Route<T> createRoute(BuildContext context) {
    return PageRouteBuilder<T>(
      settings: this,
      pageBuilder: (context, animation, secondaryAnimation) => child,
      transitionsBuilder: (context, animation, secondaryAnimation, child) =>
          FadeTransition(opacity: animation, child: child),
      transitionDuration: const Duration(milliseconds: 320),
    );
  }
}

class UnauthorizedPage extends ConsumerWidget {
  const UnauthorizedPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    final unlinkedPatient =
        user?.role == UserRole.patient && user?.linkedPatientId == null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.xl),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 76,
                  height: 76,
                  decoration: const BoxDecoration(
                    color: AppColors.warningBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.lock_outline,
                    size: 38,
                    color: AppColors.warningIcon,
                  ),
                ),
                const SizedBox(height: AppSpacing.base),
                Text(
                  unlinkedPatient
                      ? 'حسابك غير مرتبط بملف طبي بعد'
                      : 'لا تملك صلاحية دخول هذه الشاشة',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  unlinkedPatient
                      ? 'يرجى التواصل مع قسم الاستقبال لربط حسابك بملفك الطبي قبل استعراض التقارير.'
                      : 'هذا القسم مخصص لأدوار سريرية أو إدارية محددة وفق صلاحيات حسابك.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    height: 1.6,
                    fontSize: 13.5,
                  ),
                ),
                const SizedBox(height: AppSpacing.xl),
                if (unlinkedPatient)
                  PrimaryButton(
                    label: 'تسجيل الخروج',
                    icon: Icons.logout,
                    color: AppColors.danger,
                    onPressed: () async {
                      await ref.read(authControllerProvider.notifier).signOut();
                      if (context.mounted) context.go('/login');
                    },
                  )
                else
                  PrimaryButton(
                    label: user?.role == UserRole.patient
                        ? 'العودة لبوابتي'
                        : 'العودة للوحة التحكم',
                    onPressed: () => context.go(
                      user?.role == UserRole.patient ? '/app/portal' : '/app',
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
