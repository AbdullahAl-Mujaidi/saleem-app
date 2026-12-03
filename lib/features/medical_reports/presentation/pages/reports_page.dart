import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/firebase/firestore_backend.dart';
import '../../../../core/utils/date_format.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../../../core/widgets/saleem_page.dart';
import '../../../../core/widgets/status_badge.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';
import '../../../patients/domain/entities/patient.dart';
import '../../domain/entities/medical_report.dart';

class ReportsPage extends ConsumerStatefulWidget {
  const ReportsPage({super.key});

  @override
  ConsumerState<ReportsPage> createState() => _ReportsPageState();
}

class _ReportsPageState extends ConsumerState<ReportsPage> {
  String _query = '';
  String _status = 'all';

  @override
  Widget build(BuildContext context) {
    ref.watch(clinicTickProvider);
    return FutureBuilder<List<Object>>(
      future: Future.wait([
        ref.read(reportRepositoryProvider).getAll(),
        ref.read(patientRepositoryProvider).getPatients(),
      ]),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting &&
            !snapshot.hasData) {
          return const SaleemPage(
            title: 'التقارير الطبية',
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
            title: 'التقارير الطبية',
            children: [
              ErrorState(
                message: 'تعذر تحميل التقارير الطبية.',
                onRetry: () => ref.read(clinicTickProvider.notifier).state++,
              ),
            ],
          );
        }
        final allReports = snapshot.data![0] as List<MedicalReport>;
        final patients = snapshot.data![1] as List<Patient>;
        final patientNames = <String, String>{
          for (final p in patients) p.id: p.name,
        };

        final q = _query.trim().toLowerCase();
        final reports = allReports.where((r) {
          final name = (patientNames[r.patientId] ?? '').toLowerCase();
          final num = (r.reportNumber.isNotEmpty ? r.reportNumber : r.id)
              .toLowerCase();
          final matchQ = q.isEmpty || name.contains(q) || num.contains(q);
          final matchS = _status == 'all' || r.status.name == _status;
          return matchQ && matchS;
        }).toList();

        return SaleemPage(
          title: 'التقارير الطبية (${reports.length})',
          onRefresh: () async {
            ref
                .read(firestoreCacheProvider)
                .invalidateTags(const [CacheTags.reports, CacheTags.patients]);
            ref.read(clinicTickProvider.notifier).state++;
          },
          children: [
            SearchField(
              hint: 'بحث باسم المريض أو رقم التقرير...',
              onChanged: (v) => setState(() => _query = v),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _chip('الكل', 'all'),
                  _chip('مسودة', 'draft'),
                  _chip('معتمد', 'approved'),
                  _chip('تم الإرسال', 'sent'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            if (reports.isEmpty)
              const EmptyState(
                title: 'لا توجد تقارير مطابقة',
                subtitle:
                    'تُنشأ التقارير من مراجعة الطبيب للتشخيص والخطة العلاجية.',
              )
            else
              ...reports.map((r) {
                final name = patientNames[r.patientId] ?? 'مريض غير معروف';
                final isDraft = r.status == ReportStatus.draft;
                final isSent = r.status == ReportStatus.sent;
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
                      leading: CircleAvatar(
                        backgroundColor: isDraft
                            ? AppColors.warningBg
                            : isSent
                            ? AppColors.infoBg
                            : AppColors.successBg,
                        child: Icon(
                          Icons.description_outlined,
                          color: isDraft
                              ? AppColors.warning
                              : isSent
                              ? AppColors.info
                              : AppColors.success,
                        ),
                      ),
                      title: Text(
                        '$name — ${r.reportNumber.isNotEmpty ? r.reportNumber : r.id}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: AppColors.primaryDark,
                        ),
                      ),
                      subtitle: Text(
                        '${r.examId ?? '—'} · ${formatDateAr(r.createdAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      trailing: StatusBadge(
                        label: r.status == ReportStatus.approved
                            ? 'معتمد'
                            : isSent
                            ? 'تم الإرسال'
                            : 'مسودة',
                        color: isDraft
                            ? AppColors.warning
                            : isSent
                            ? AppColors.info
                            : AppColors.success,
                        background: isDraft
                            ? AppColors.warningBg
                            : isSent
                            ? AppColors.infoBg
                            : AppColors.successBg,
                      ),
                      onTap: () {
                        ref.read(selectionProvider.notifier).selectReport(r.id);
                        context.push('/app/report/${r.id}');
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
}
