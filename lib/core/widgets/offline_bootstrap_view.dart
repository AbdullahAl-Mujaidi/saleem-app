import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_tokens.dart';
import '../../features/authentication/presentation/providers/auth_controller.dart';
import 'saleem_buttons.dart';

/// Home content shown when the two-second splash deadline expires before a
/// session or clinical data could be loaded (offline cold start).
///
/// The page stays usable and offers a bounded retry action instead of leaving
/// the user stuck on the splash screen.
class OfflineHomeView extends ConsumerWidget {
  const OfflineHomeView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final retrying = ref.watch(authBootstrapRetryingProvider);

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: AppSpacing.xxl),
      children: [
        Container(
          margin: const EdgeInsets.fromLTRB(
            AppSpacing.base,
            AppSpacing.md,
            AppSpacing.base,
            AppSpacing.base,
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
          child: const Row(
            children: [
              Icon(Icons.cloud_off_outlined, color: Colors.white, size: 34),
              SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'مرحباً بك في سليم',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 2),
                    Text(
                      'الصفحة الرئيسية · وضع غير متصل',
                      style: TextStyle(fontSize: 12.5, color: Colors.white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.base),
          child: Container(
            padding: const EdgeInsets.all(AppSpacing.lg),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.md),
              border: Border.all(color: AppColors.border),
              boxShadow: AppElevation.card,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Container(
                  width: 64,
                  height: 64,
                  decoration: const BoxDecoration(
                    color: AppColors.warningBg,
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.wifi_off_rounded,
                    size: 32,
                    color: AppColors.warningIcon,
                  ),
                ),
                const SizedBox(height: AppSpacing.base),
                const Text(
                  'تعذّر تحميل الحساب والبيانات',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryDark,
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                const Text(
                  'لا يوجد اتصال بالإنترنت أو أن الاستجابة تأخرت. '
                  'تحقق من الاتصال ثم اضغط إعادة تحميل البيانات.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13.5,
                    height: 1.6,
                    color: AppColors.textSecondary,
                  ),
                ),
                if (retrying) ...[
                  const SizedBox(height: AppSpacing.base),
                  const LinearProgressIndicator(
                    minHeight: 4,
                    backgroundColor: AppColors.borderLight,
                    valueColor:
                        AlwaysStoppedAnimation<Color>(AppColors.secondary),
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  const Text(
                    'جارٍ إعادة التحميل...',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.xl),
                PrimaryButton(
                  label: retrying ? 'جارٍ التحميل...' : 'إعادة تحميل البيانات',
                  icon: Icons.refresh,
                  loading: retrying,
                  onPressed: () => ref
                      .read(authControllerProvider.notifier)
                      .retryBootstrap(),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
