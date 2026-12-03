import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';
import '../../app/theme/app_text_styles.dart';
import '../../app/theme/app_tokens.dart';
import 'saleem_buttons.dart';

class InfoCard extends StatelessWidget {
  const InfoCard({
    super.key,
    this.title,
    this.trailing,
    required this.child,
    this.margin = const EdgeInsets.only(bottom: AppSpacing.md),
  });

  final String? title;
  final Widget? trailing;
  final Widget child;
  final EdgeInsets margin;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: margin,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.border),
        boxShadow: AppElevation.card,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.base,
                14,
                AppSpacing.base,
                10,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(title!, style: AppTextStyles.section),
                  ),
                  ?trailing,
                ],
              ),
            ),
          if (title != null)
            const Divider(height: 1, color: AppColors.borderLight),
          Padding(padding: const EdgeInsets.all(AppSpacing.base), child: child),
        ],
      ),
    );
  }
}

class AlertBanner extends StatelessWidget {
  const AlertBanner({
    super.key,
    required this.message,
    this.type = AlertType.info,
  });

  final String message;
  final AlertType type;

  @override
  Widget build(BuildContext context) {
    late Color bg;
    late Color fg;
    late Color iconColor;
    late IconData icon;
    switch (type) {
      case AlertType.error:
        bg = AppColors.dangerBg;
        fg = AppColors.danger;
        iconColor = AppColors.danger;
        icon = Icons.error_outline;
      case AlertType.success:
        bg = AppColors.successBg;
        fg = AppColors.success;
        iconColor = AppColors.success;
        icon = Icons.check_circle_outline;
      case AlertType.warning:
        bg = AppColors.warningBg;
        fg = AppColors.warning;
        iconColor = AppColors.warningIcon;
        icon = Icons.warning_amber_rounded;
      case AlertType.info:
        bg = AppColors.infoBg;
        fg = AppColors.info;
        iconColor = AppColors.info;
        icon = Icons.info_outline;
      case AlertType.ai:
        bg = AppColors.aiSurface;
        fg = AppColors.primaryDark;
        iconColor = AppColors.accent;
        icon = Icons.auto_awesome_outlined;
    }
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadius.sm),
        border: Border.all(color: iconColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: iconColor, size: 19),
          const SizedBox(width: AppSpacing.sm),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: fg,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

enum AlertType { error, success, warning, info, ai }

class EmptyState extends StatelessWidget {
  const EmptyState({
    super.key,
    required this.title,
    this.subtitle,
    this.action,
    this.icon = Icons.search_off_rounded,
  });

  final String title;
  final String? subtitle;
  final Widget? action;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 68,
            height: 68,
            decoration: const BoxDecoration(
              color: AppColors.primaryLight,
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 34, color: AppColors.primary),
          ),
          const SizedBox(height: AppSpacing.base),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 16,
              color: AppColors.primaryDark,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.sm),
            Text(
              subtitle!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
                height: 1.5,
              ),
            ),
          ],
          if (action != null) ...[
            const SizedBox(height: AppSpacing.base),
            action!,
          ],
        ],
      ),
    );
  }
}

class ErrorState extends StatelessWidget {
  const ErrorState({
    super.key,
    required this.message,
    required this.onRetry,
    this.retryLabel = 'إعادة المحاولة',
  });

  final String message;
  final VoidCallback onRetry;
  final String retryLabel;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(AppSpacing.xxl),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: const BoxDecoration(
              color: AppColors.dangerBg,
              shape: BoxShape.circle,
            ),
            child: const Icon(
              Icons.cloud_off_outlined,
              size: 32,
              color: AppColors.danger,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textPrimary,
              fontSize: 14,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
          const SizedBox(height: AppSpacing.base),
          SizedBox(
            width: 180,
            child: SecondaryButton(
              label: retryLabel,
              icon: Icons.refresh,
              onPressed: onRetry,
            ),
          ),
        ],
      ),
    );
  }
}

class ReportRow extends StatelessWidget {
  const ReportRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
