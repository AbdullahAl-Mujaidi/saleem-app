import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../app/di/injection.dart';
import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';
import '../../app/theme/app_tokens.dart';
import '../../core/constants/app_assets.dart';
import '../../core/l10n/app_locale.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/errors/auth_messages.dart';
import '../../core/widgets/app_dialogs.dart';
import '../../core/widgets/info_card.dart';
import '../../core/widgets/saleem_buttons.dart';
import '../../core/widgets/saleem_fields.dart';
import '../../features/authentication/domain/entities/user_role.dart';
import '../../features/authentication/presentation/providers/auth_controller.dart';
import '../../features/notifications/domain/entities/app_notification.dart';

final unreadNotificationsProvider = FutureProvider<int>((ref) async {
  final user = ref.watch(authControllerProvider).valueOrNull;
  if (user == null) return 0;
  ref.watch(notificationTickProvider);
  return ref.read(notificationRepositoryProvider).unreadCount();
});

class AppShell extends ConsumerWidget {
  const AppShell({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authControllerProvider).valueOrNull;
    if (user == null) {
      // Home owns the loading/offline UI while the session is being restored.
      return Scaffold(
        backgroundColor: AppColors.background,
        body: SafeArea(bottom: false, child: child),
      );
    }
    final s = AppStrings.of(context);
    final items = _nav(user.role, s);
    final location = GoRouterState.of(context).uri.path;
    final pageTitle = _titleForLocation(location, user.role, s);
    final showBack =
        Navigator.of(context).canPop() || location.split('/').length > 2;
    final unread =
        (ref.watch(unreadNotificationsProvider).valueOrNull ?? 0) > 0;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Container(
              height: 56,
              padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(
                  bottom: BorderSide(color: AppColors.borderLight),
                ),
              ),
              child: Row(
                children: [
                  if (showBack)
                    _roundBtn(
                      icon: Icons.arrow_back,
                      tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                      onTap: () {
                        if (context.canPop()) {
                          context.pop();
                        } else {
                          context.go(
                            user.role == UserRole.patient
                                ? '/app/portal'
                                : '/app',
                          );
                        }
                      },
                    )
                  else
                    const SizedBox(width: 44),
                  Expanded(
                    child: Text(
                      pageTitle,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.pageTitle,
                    ),
                  ),
                  _roundBtn(
                    icon: Icons.notifications_none,
                    tooltip: s.notifications,
                    badge: unread,
                    onTap: () => showSaleemSheet(
                      context,
                      title: s.notifications,
                      child: const _NotificationsBody(),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.sm),
                  Semantics(
                    button: true,
                    label: user.name,
                    child: InkWell(
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      onTap: () => showSaleemSheet(
                        context,
                        title: user.name,
                        child: Column(
                          children: [
                            ReportMini(
                              label: s.isAr ? 'الدور' : 'Role',
                              value: s.isAr
                                  ? user.role.labelAr()
                                  : user.role.labelEn(),
                            ),
                            ReportMini(
                              label: s.isAr ? 'اسم الحساب' : 'Account',
                              value: user.username,
                            ),
                            const SizedBox(height: AppSpacing.base),
                            SecondaryButton(
                              label: s.isAr
                                  ? 'تغيير كلمة المرور'
                                  : 'Change Password',
                              icon: Icons.lock_outline,
                              onPressed: () {
                                Navigator.pop(context);
                                showSaleemSheet(
                                  context,
                                  title: s.isAr
                                      ? 'تغيير كلمة المرور'
                                      : 'Change Password',
                                  child: const _ChangePasswordBody(),
                                );
                              },
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            if (user.role == UserRole.admin) ...[
                              SecondaryButton(
                                label: s.settings,
                                icon: Icons.settings_outlined,
                                onPressed: () {
                                  Navigator.pop(context);
                                  context.push('/app/settings');
                                },
                              ),
                              const SizedBox(height: AppSpacing.sm),
                            ],
                            PrimaryButton(
                              label: s.logout,
                              icon: Icons.logout,
                              color: AppColors.danger,
                              onPressed: () async {
                                Navigator.pop(context);
                                await _logout(context, ref);
                              },
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            TextButton.icon(
                              onPressed: () => ref
                                  .read(localeControllerProvider.notifier)
                                  .toggle(),
                              icon: const Icon(Icons.language, size: 18),
                              label: Text(s.switchLanguage),
                            ),
                            const SizedBox(height: AppSpacing.xs),
                            const Text(
                              'SALEEM · © 2026',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      child: CircleAvatar(
                        radius: 20,
                        backgroundColor: AppColors.primaryDark,
                        child: Text(
                          user.initials,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Expanded(child: child),
          ],
        ),
      ),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.borderLight)),
          boxShadow: AppElevation.floating,
        ),
        child: NavigationBar(
          selectedIndex: _selectedIndex(items, location),
          onDestinationSelected: (index) async {
            final item = items[index];
            if (item.route == null) {
              await _logout(context, ref);
              return;
            }
            context.go(item.route!);
          },
          destinations: [
            for (final item in items)
              NavigationDestination(
                icon: Icon(item.icon),
                selectedIcon: Icon(item.activeIcon ?? item.icon),
                label: item.label,
              ),
          ],
        ),
      ),
    );
  }

  int _selectedIndex(List<_NavItem> items, String location) {
    var bestIndex = 0;
    var bestLength = -1;
    for (var i = 0; i < items.length; i++) {
      final route = items[i].route;
      if (route == null) continue;
      final matches = location == route ||
          (route != '/app' && location.startsWith('$route/'));
      if (matches && route.length > bestLength) {
        bestLength = route.length;
        bestIndex = i;
      }
    }
    return bestIndex;
  }

  Widget _roundBtn({
    required IconData icon,
    required VoidCallback onTap,
    String? tooltip,
    bool badge = false,
  }) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        IconButton(
          onPressed: onTap,
          tooltip: tooltip,
          constraints: const BoxConstraints.tightFor(width: 44, height: 44),
          style: IconButton.styleFrom(
            backgroundColor: AppColors.surfaceAlt,
            side: const BorderSide(color: AppColors.border, width: 1.2),
            shape: const CircleBorder(),
          ),
          icon: Icon(icon, color: AppColors.primaryDark, size: 20),
        ),
        if (badge)
          const PositionedDirectional(
            top: 6,
            end: 6,
            child: CircleAvatar(radius: 4.5, backgroundColor: AppColors.danger),
          ),
      ],
    );
  }
}

class _ChangePasswordBody extends ConsumerStatefulWidget {
  const _ChangePasswordBody();

  @override
  ConsumerState<_ChangePasswordBody> createState() =>
      _ChangePasswordBodyState();
}

class _ChangePasswordBodyState extends ConsumerState<_ChangePasswordBody> {
  final currentPassword = TextEditingController();
  final newPassword = TextEditingController();
  bool obscure = true;
  bool saving = false;
  String? error;

  @override
  void dispose() {
    currentPassword.dispose();
    newPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (currentPassword.text.isEmpty) {
      setState(() => error = AuthMessages.wrongPassword);
      return;
    }
    if (newPassword.text.length < 8) {
      setState(() => error = AuthMessages.passwordTooShort);
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final message = await ref.read(authControllerProvider.notifier).changePassword(
          currentPassword: currentPassword.text,
          newPassword: newPassword.text,
        );
    if (!mounted) return;
    setState(() => saving = false);
    if (message != null) {
      setState(() => error = message);
      return;
    }
    Navigator.of(context).pop();
    showToast(context, AuthMessages.passwordChanged, color: AppColors.success);
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SaleemTextField(
          label: s.isAr ? 'كلمة المرور الحالية *' : 'Current password *',
          controller: currentPassword,
          hint: s.isAr ? 'أدخل كلمة المرور الحالية' : 'Enter current password',
          prefixIcon: Icons.lock_outlined,
          obscure: obscure,
          onToggleObscure: () => setState(() => obscure = !obscure),
        ),
        SaleemTextField(
          label: s.isAr ? 'كلمة المرور الجديدة *' : 'New password *',
          controller: newPassword,
          hint: s.isAr ? '8 أحرف على الأقل' : 'At least 8 characters',
          prefixIcon: Icons.lock_reset_outlined,
          obscure: obscure,
          onToggleObscure: () => setState(() => obscure = !obscure),
        ),
        if (error != null) ...[
          AlertBanner(type: AlertType.error, message: error!),
          const SizedBox(height: AppSpacing.sm),
        ],
        PrimaryButton(
          label: s.isAr ? 'حفظ' : 'Save',
          icon: Icons.save_outlined,
          loading: saving,
          onPressed: _save,
        ),
      ],
    );
  }
}

String _titleForLocation(String location, UserRole role, AppStrings s) {
  if (location == '/app') return s.dashboard;
  if (location == '/app/patients') return s.patients;
  if (location == '/app/assigned') return s.myPatients;
  if (location.startsWith('/app/patient/') && location.endsWith('/edit')) {
    return s.isAr ? 'تعديل بيانات مريض' : 'Edit Patient';
  }
  if (location.startsWith('/app/patient/') &&
      location.endsWith('/register-exam')) {
    return s.registerExam;
  }
  if (location.startsWith('/app/patient')) return s.patientDetail;
  if (location == '/app/register-patient') return s.registerPatient;
  if (location == '/app/register-exam') return s.registerExam;
  if (location.startsWith('/app/mri-upload')) return s.mriUpload;
  if (location.startsWith('/app/mri-viewer')) return s.mriViewer;
  if (location.startsWith('/app/radiology-report')) return s.radiologyReport;
  if (location.startsWith('/app/ai-jobs')) return s.aiJobs;
  if (location.startsWith('/app/ai-processing')) return s.aiProcessing;
  if (location.startsWith('/app/ai-result')) return s.aiResult;
  if (location.startsWith('/app/ai-review')) return s.aiReview;
  if (location.startsWith('/app/diagnosis')) return s.diagnosis;
  if (location.startsWith('/app/treatment')) return s.treatmentPlan;
  if (location == '/app/reports') return s.reports;
  if (location.startsWith('/app/report')) return s.reportDetail;
  if (location.startsWith('/app/portal')) {
    return s.isAr ? 'بوابة المريض' : 'Patient Portal';
  }
  if (location.startsWith('/app/users')) return s.users;
  if (location.startsWith('/app/audit')) return s.audit;
  if (location.startsWith('/app/settings')) return s.settings;
  if (location.startsWith('/app/unauthorized')) return s.unauthorized;
  return role == UserRole.patient ? s.myReports : s.appName;
}

Future<void> _logout(BuildContext context, WidgetRef ref) async {
  final ok = await confirmDialog(
    context,
    title: 'تسجيل الخروج',
    body: 'هل أنت متأكد من رغبتك في تسجيل الخروج من SALEEM؟',
    confirmLabel: 'تسجيل الخروج',
    danger: true,
  );
  if (!ok) return;
  await ref.read(authControllerProvider.notifier).signOut();
  if (context.mounted) context.go('/login');
}

class _NavItem {
  const _NavItem(this.label, this.icon, this.route, {this.activeIcon});
  final String label;
  final IconData icon;
  final IconData? activeIcon;
  final String? route;
}

List<_NavItem> _nav(UserRole role, AppStrings s) {
  switch (role) {
    case UserRole.admin:
      return [
        _NavItem(
          s.dashboard,
          Icons.home_outlined,
          '/app',
          activeIcon: Icons.home,
        ),
        _NavItem(
          s.patients,
          Icons.groups_outlined,
          '/app/patients',
          activeIcon: Icons.groups,
        ),
        _NavItem(
          s.reports,
          Icons.description_outlined,
          '/app/reports',
          activeIcon: Icons.description,
        ),
        _NavItem(
          s.users,
          Icons.manage_accounts_outlined,
          '/app/users',
          activeIcon: Icons.manage_accounts,
        ),
        _NavItem(
          s.audit,
          Icons.policy_outlined,
          '/app/audit',
          activeIcon: Icons.policy,
        ),
      ];
    case UserRole.receptionist:
      return [
        _NavItem(
          s.dashboard,
          Icons.home_outlined,
          '/app',
          activeIcon: Icons.home,
        ),
        _NavItem(
          s.patients,
          Icons.groups_outlined,
          '/app/patients',
          activeIcon: Icons.groups,
        ),
        _NavItem(
          s.register,
          Icons.person_add_alt_1_outlined,
          '/app/register-patient',
          activeIcon: Icons.person_add_alt_1,
        ),
      ];
    case UserRole.radiology:
    case UserRole.radiologist:
      return [
        _NavItem(
          s.dashboard,
          Icons.home_outlined,
          '/app',
          activeIcon: Icons.home,
        ),
        _NavItem(
          s.patients,
          Icons.groups_outlined,
          '/app/patients',
          activeIcon: Icons.groups,
        ),
        _NavItem(
          s.upload,
          Icons.cloud_upload_outlined,
          '/app/mri-upload',
          activeIcon: Icons.cloud_upload,
        ),
        _NavItem(
          s.aiJobs,
          Icons.auto_awesome_outlined,
          '/app/ai-jobs',
          activeIcon: Icons.auto_awesome,
        ),
      ];
    case UserRole.doctor:
      return [
        _NavItem(
          s.dashboard,
          Icons.home_outlined,
          '/app',
          activeIcon: Icons.home,
        ),
        _NavItem(
          s.myPatients,
          Icons.groups_outlined,
          '/app/assigned',
          activeIcon: Icons.groups,
        ),
        _NavItem(
          s.reports,
          Icons.description_outlined,
          '/app/reports',
          activeIcon: Icons.description,
        ),
      ];
    case UserRole.patient:
      return [
        _NavItem(
          s.myReports,
          Icons.description_outlined,
          '/app/portal',
          activeIcon: Icons.description,
        ),
        _NavItem(s.logout, Icons.logout, null),
      ];
  }
}

class ReportMini extends StatelessWidget {
  const ReportMini({super.key, required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.sm),
      child: Row(
        children: [
          Text(label, style: const TextStyle(color: AppColors.textSecondary)),
          const Spacer(),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

class _NotificationsBody extends ConsumerWidget {
  const _NotificationsBody();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FutureBuilder(
      future: ref.read(notificationRepositoryProvider).getMine(),
      builder: (context, snapshot) {
        final items = snapshot.data ?? const <AppNotification>[];
        if (!snapshot.hasData) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.xxl),
            child: Center(child: CircularProgressIndicator()),
          );
        }
        if (items.isEmpty) {
          return const Padding(
            padding: EdgeInsets.all(AppSpacing.xl),
            child: Text(
              'لا توجد إشعارات.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.textSecondary),
            ),
          );
        }
        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ...items.map(
              (n) => ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.xs,
                  vertical: AppSpacing.xs,
                ),
                leading: CircleAvatar(
                  backgroundColor: n.isRead
                      ? AppColors.grayBadge
                      : AppColors.primaryLight,
                  child: Icon(
                    n.isRead ? Icons.done : Icons.notifications_active_outlined,
                    color: n.isRead ? AppColors.textSecondary : AppColors.primary,
                  ),
                ),
                title: Text(
                  n.title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                subtitle: Text(
                  n.body,
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Text(
                  n.createdAt,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
                onTap: n.isRead
                    ? null
                    : () async {
                        await ref
                            .read(notificationRepositoryProvider)
                            .markRead(n.id);
                        if (context.mounted) {
                          ref.read(notificationTickProvider.notifier).state++;
                          Navigator.of(context).pop();
                        }
                      },
              ),
            ),
          ],
        );
      },
    );
  }
}

class DashboardHero extends StatelessWidget {
  const DashboardHero({
    super.key,
    required this.greeting,
    required this.subtitle,
  });
  final String greeting;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.md,
        AppSpacing.base,
        AppSpacing.sm,
      ),
      padding: const EdgeInsets.all(AppSpacing.base),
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
          Container(
            width: 52,
            height: 52,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(AppRadius.sm),
            ),
            child: Image.asset(
              AppAssets.logo,
              filterQuality: FilterQuality.high,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                    height: 1.3,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: Colors.white70,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class StatCard extends StatelessWidget {
  const StatCard({
    super.key,
    required this.icon,
    required this.value,
    required this.label,
    required this.color,
    this.wide = false,
    this.onTap,
  });

  final IconData icon;
  final String value;
  final String label;
  final Color color;
  final bool wide;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final content = Container(
      padding: EdgeInsets.all(wide ? AppSpacing.base : AppSpacing.md),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
        boxShadow: AppElevation.card,
      ),
      child: wide
          ? Row(
              children: [
                _icon(),
                const SizedBox(width: AppSpacing.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(value, style: AppTextStyles.metric),
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (onTap != null)
                  const Icon(Icons.chevron_left, color: AppColors.textMuted),
              ],
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                return FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: SizedBox(
                    width: constraints.maxWidth,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Row(
                          children: [
                            _icon(),
                            const Spacer(),
                            if (onTap != null)
                              const Icon(
                                Icons.arrow_outward,
                                size: 16,
                                color: AppColors.textMuted,
                              ),
                          ],
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: Text(value, style: AppTextStyles.metric),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          label,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textSecondary,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
    );
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: content,
    );
  }

  Widget _icon() => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: color.withValues(alpha: 0.12),
      borderRadius: BorderRadius.circular(AppRadius.sm),
    ),
    child: Icon(icon, color: color, size: 20),
  );
}

class QuickCard extends StatelessWidget {
  const QuickCard({
    super.key,
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: Container(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.sm,
          vertical: AppSpacing.md,
        ),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.md),
          border: Border.all(color: AppColors.border),
          boxShadow: AppElevation.card,
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Icon(icon, color: color, size: 22),
            ),
            const SizedBox(height: AppSpacing.sm),
            Flexible(
              child: Text(
                label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                  height: 1.25,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
