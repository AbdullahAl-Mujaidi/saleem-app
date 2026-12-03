import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_tokens.dart';
import '../../features/examinations/domain/entities/examination.dart';

class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.background,
  });

  factory StatusBadge.exam(ExamStatus status) {
    switch (status) {
      case ExamStatus.pendingUpload:
        return const StatusBadge(
          label: 'بانتظار الرفع',
          color: AppColors.warning,
          background: AppColors.warningBg,
        );
      case ExamStatus.uploaded:
        return const StatusBadge(
          label: 'تم الرفع',
          color: AppColors.info,
          background: AppColors.infoBg,
        );
      case ExamStatus.processing:
        return const StatusBadge(
          label: 'قيد المعالجة',
          color: AppColors.primary,
          background: AppColors.primaryLight,
        );
      case ExamStatus.completed:
        return const StatusBadge(
          label: 'اكتمل التحليل',
          color: AppColors.success,
          background: AppColors.successBg,
        );
      case ExamStatus.failed:
        return const StatusBadge(
          label: 'فشل',
          color: AppColors.danger,
          background: AppColors.dangerBg,
        );
      case ExamStatus.pendingReview:
        return const StatusBadge(
          label: 'بانتظار المراجعة',
          color: AppColors.primary,
          background: AppColors.primaryLight,
        );
      case ExamStatus.inReview:
        return const StatusBadge(
          label: 'قيد المراجعة',
          color: AppColors.purple,
          background: AppColors.purpleBg,
        );
      case ExamStatus.approved:
        return const StatusBadge(
          label: 'معتمد',
          color: AppColors.success,
          background: AppColors.successBg,
        );
      case ExamStatus.sent:
        return const StatusBadge(
          label: 'تم إرسال التقرير',
          color: AppColors.info,
          background: AppColors.infoBg,
        );
    }
  }

  factory StatusBadge.fromKey(String key) {
    return StatusBadge.exam(examStatusFromKey(key));
  }

  final String label;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
