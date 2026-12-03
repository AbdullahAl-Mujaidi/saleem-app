import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/l10n/app_locale.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../domain/entities/system_user.dart';

class AuditPage extends ConsumerStatefulWidget {
  const AuditPage({super.key});

  @override
  ConsumerState<AuditPage> createState() => _AuditPageState();
}

class _AuditPageState extends ConsumerState<AuditPage> {
  int _tab = 0;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    ref.watch(clinicTickProvider);
    return SaleemPage(
      title: 'سجل العمليات والإعدادات',
      bottomPadding: 96,
      onRefresh: () async {
        ref.read(firestoreCacheProvider).invalidateTags(const [CacheTags.audit]);
        ref.read(clinicTickProvider.notifier).state++;
      },
      children: [
        SegmentedButton<int>(
          segments: const [
            ButtonSegment(
              value: 0,
              icon: Icon(Icons.history, size: 18),
              label: Text('سجلات التدقيق'),
            ),
            ButtonSegment(
              value: 1,
              icon: Icon(Icons.tune, size: 18),
              label: Text('معلمات النظام'),
            ),
          ],
          selected: {_tab},
          onSelectionChanged: (set) {
            if (set.isNotEmpty) setState(() => _tab = set.first);
          },
        ),
        const SizedBox(height: AppSpacing.md),
        if (_tab == 0)
          ..._buildLogs()
        else
          _SettingsView(),
      ],
    );
  }

  List<Widget> _buildLogs() {
    return [
      SearchField(
        hint: 'بحث في السجل حسب العملية أو المستخدم...',
        onChanged: (v) => setState(() => _query = v),
      ),
      const SizedBox(height: AppSpacing.sm),
      FutureBuilder<List<AuditLog>>(
        future: ref.watch(adminRepositoryProvider).getAuditLogs(),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              !snapshot.hasData) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 48),
              child: Center(child: CircularProgressIndicator()),
            );
          }
          if (snapshot.hasError) {
            return ErrorState(
              message: 'تعذر تحميل سجل التدقيق.',
              onRetry: () => ref.read(clinicTickProvider.notifier).state++,
            );
          }
          final allLogs = snapshot.data ?? <AuditLog>[];
          final q = _query.trim().toLowerCase();
          final logs = allLogs.where((log) {
            if (q.isEmpty) return true;
            return log.action.toLowerCase().contains(q) ||
                log.user.toLowerCase().contains(q) ||
                log.target.toLowerCase().contains(q);
          }).toList();

          if (logs.isEmpty) {
            return const EmptyState(
              title: 'لا توجد سجلات تدقيق',
              subtitle: 'ستظهر العمليات الأمنية والإدارية المسجلة هنا.',
              icon: Icons.history_toggle_off,
            );
          }

          return Column(
            children: [
              for (final log in logs)
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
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
                                color: AppColors.primaryDark,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${log.user} · الهدف: ${log.target}',
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Text(
                        log.time,
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.textMuted,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ];
  }
}

class _SettingsView extends ConsumerWidget {
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const InfoCard(
          title: 'إعدادات التشغيل المعتمدة',
          child: Column(
            children: [
              ReportRow(label: 'حد ثقة الذكاء الاصطناعي', value: '70%'),
              ReportRow(label: 'انتهاء الجلسة', value: '30 دقيقة'),
              ReportRow(label: 'طريقة تسليم التقرير', value: 'البوابة الإلكترونية'),
              ReportRow(label: 'الحد الأقصى لحجم الرفع', value: '50 ميجابايت'),
            ],
          ),
        ),
        SecondaryButton(
          label: 'تبديل اللغة (العربية / English)',
          icon: Icons.language,
          onPressed: () => ref.read(localeControllerProvider.notifier).toggle(),
        ),
      ],
    );
  }
}
