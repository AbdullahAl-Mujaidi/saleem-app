import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';
import '../../app/theme/app_tokens.dart';

/// Common mobile scaffold for SALEEM inner screens.
/// Uses the clean clinical surface (#F4F7FB) while AppShell provides the
/// top header bar (back button, current page title, notifications, profile).
class SaleemPage extends StatelessWidget {
  const SaleemPage({
    super.key,
    required this.title,
    required this.children,
    this.actions,
    this.floatingActionButton,
    this.bottomPadding = 90,
    this.centerTitle = true,
    this.onRefresh,
    this.backgroundColor,
  });

  final String title;
  final List<Widget> children;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final double bottomPadding;
  final bool centerTitle;
  final Future<void> Function()? onRefresh;
  final Color? backgroundColor;

  @override
  Widget build(BuildContext context) {
    final listView = ListView(
      physics: onRefresh == null ? null : const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.base,
        AppSpacing.md,
        AppSpacing.base,
        bottomPadding,
      ),
      children: children,
    );
    return Scaffold(
      backgroundColor: backgroundColor ?? AppColors.background,
      floatingActionButton: floatingActionButton,
      body: SafeArea(
        top: false,
        child: onRefresh == null
            ? listView
            : RefreshIndicator(
                onRefresh: onRefresh!,
                child: listView,
              ),
      ),
    );
  }
}

/// Small section title used between cards on inner screens.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.title, {super.key, this.action, this.onAction});

  final String title;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(2, 14, 2, 8),
      child: Row(
        children: [
          Expanded(
            child: Text(title, style: AppTextStyles.section),
          ),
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

/// Step progress indicator for the Doctor clinical workflow.
class ClinicalStepBar extends StatelessWidget {
  const ClinicalStepBar({super.key, required this.currentStep});

  /// 0 = AI Review, 1 = Diagnosis, 2 = Treatment Plan, 3 = Final Report
  final int currentStep;

  static const _steps = [
    'مراجعة AI',
    'التشخيص',
    'خطة العلاج',
    'التقرير',
  ];

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: AppSpacing.md),
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          for (var i = 0; i < _steps.length; i++) ...[
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 4,
                    decoration: BoxDecoration(
                      color: i <= currentStep
                          ? AppColors.primary
                          : AppColors.border,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${i + 1}. ${_steps[i]}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight:
                          i == currentStep ? FontWeight.w800 : FontWeight.w600,
                      color: i <= currentStep
                          ? AppColors.primaryDark
                          : AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (i < _steps.length - 1) const SizedBox(width: 6),
          ],
        ],
      ),
    );
  }
}
