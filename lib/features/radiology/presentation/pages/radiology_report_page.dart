import 'package:flutter/material.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_page.dart';

/// Placeholder structure for the pending radiologist role.
class RadiologyReportPage extends StatelessWidget {
  const RadiologyReportPage({super.key});

  @override
  Widget build(BuildContext context) {
    return const SaleemPage(
      title: 'تقرير الأشعة',
      children: [
        AlertBanner(
          type: AlertType.info,
          message:
              'هذه الشاشة مخصصة لتقارير أخصائي الأشعة وهي غير مفعّلة للاستخدام السريري حالياً.',
        ),
        SizedBox(height: 12),
        InfoCard(
          title: 'مسودة تقرير الأشعة (غير مفعّلة)',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'نتائج الفحص',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              SizedBox(height: 6),
              Text('—', style: TextStyle(color: AppColors.textSecondary)),
              SizedBox(height: 14),
              Text(
                'الانطباع',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: AppColors.primaryDark,
                ),
              ),
              SizedBox(height: 6),
              Text('—', style: TextStyle(color: AppColors.textSecondary)),
            ],
          ),
        ),
      ],
    );
  }
}
