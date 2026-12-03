import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/l10n/app_locale.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/domain/entities/user_role.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';

class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locale = ref.watch(localeControllerProvider);
    final user = ref.watch(authControllerProvider).valueOrNull;
    return SaleemPage(
      title: 'إعدادات النظام',
      children: [
        InfoCard(
          title: 'اللغة والمظهر',
          child: Material(
            type: MaterialType.transparency,
            child: RadioGroup<String>(
              groupValue: locale.languageCode,
              onChanged: (value) => ref
                  .read(localeControllerProvider.notifier)
                  .setLocale(Locale(value ?? 'ar')),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Radio<String>(value: 'ar'),
                    title: const Text(
                      'العربية',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onTap: () => ref
                        .read(localeControllerProvider.notifier)
                        .setLocale(const Locale('ar')),
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Radio<String>(value: 'en'),
                    title: const Text(
                      'English',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    onTap: () => ref
                        .read(localeControllerProvider.notifier)
                        .setLocale(const Locale('en')),
                  ),
                ],
              ),
            ),
          ),
        ),
        InfoCard(
          title: 'الحساب الحالي',
          child: Column(
            children: [
              ReportRow(label: 'الاسم', value: user?.name ?? '—'),
              ReportRow(label: 'الدور', value: user?.role.labelAr() ?? '—'),
              ReportRow(label: 'اسم الحساب', value: user?.username ?? '—'),
            ],
          ),
        ),
        const InfoCard(
          title: 'سياسة الأمان والوصول',
          child: Text(
            'تُدار جميع صلاحيات الوصول والبيانات الطبية بشكل مركزي وآمن وفق دور كل مستخدم.',
            style: TextStyle(
              height: 1.6,
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.xs),
        PrimaryButton(
          label: 'تسجيل الخروج',
          icon: Icons.logout,
          color: AppColors.danger,
          onPressed: () async {
            await ref.read(authControllerProvider.notifier).signOut();
            if (context.mounted) context.go('/login');
          },
        ),
      ],
    );
  }
}
