import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_text_styles.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/constants/app_assets.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/l10n/app_locale.dart';
import '../../../../core/l10n/app_strings.dart';
import '../../../../core/utils/email_launcher.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_background.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../../domain/entities/auth_flow_state.dart';
import '../providers/auth_controller.dart';
import '../widgets/email_verification_dialog.dart';

class LoginPage extends ConsumerStatefulWidget {
  const LoginPage({super.key});

  @override
  ConsumerState<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends ConsumerState<LoginPage> {
  final userCtrl = TextEditingController();
  final passCtrl = TextEditingController();
  String? userErr;
  String? passErr;
  String? formErr;
  bool obscure = true;
  bool submitting = false;
  bool _verificationDialogShown = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _maybeShowVerification(ref.read(authFlowProvider));
    });
  }

  void _maybeShowVerification(AuthFlowState flow) {
    if (_verificationDialogShown || !flow.needsVerification) return;
    final email = flow.verificationEmail?.trim() ?? '';
    if (email.isEmpty) return;
    _verificationDialogShown = true;
    showEmailVerificationDialog(context, email: email).whenComplete(() {
      if (mounted) {
        setState(() => _verificationDialogShown = false);
      }
    });
  }

  @override
  void dispose() {
    userCtrl.dispose();
    passCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (submitting) return;
    FocusScope.of(context).unfocus();
    final s = AppStrings.of(context);
    final email = userCtrl.text.trim();
    setState(() {
      if (email.isEmpty) {
        userErr = s.usernameRequired;
      } else if (!isValidEmail(email)) {
        userErr = s.emailInvalid;
      } else {
        userErr = null;
      }
      passErr = passCtrl.text.isEmpty ? s.passwordRequired : null;
      formErr = null;
    });
    if (userErr != null || passErr != null) return;
    setState(() => submitting = true);
    try {
      final err = await ref
          .read(authControllerProvider.notifier)
          .signIn(userCtrl.text, passCtrl.text);
      if (!mounted) return;
      if (err != null) {
        setState(() => formErr = err);
        return;
      }
      showToast(
        context,
        AuthMessages.success,
        color: AppColors.success,
      );
    } finally {
      if (mounted) {
        setState(() => submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);
    final authLoading = ref.watch(authControllerProvider).isLoading;
    final loading = submitting || authLoading;
    ref.listen(authFlowProvider, (_, next) => _maybeShowVerification(next));

    return SaleemBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 430),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.lg,
                  AppSpacing.base,
                  AppSpacing.lg,
                  AppSpacing.xxl,
                ),
                children: [
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton.icon(
                      onPressed: () =>
                          ref.read(localeControllerProvider.notifier).toggle(),
                      style: TextButton.styleFrom(
                        backgroundColor: AppColors.surface.withValues(alpha: 0.9),
                        foregroundColor: AppColors.primaryDark,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpacing.md,
                          vertical: 6,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                          side: const BorderSide(color: AppColors.border),
                        ),
                      ),
                      icon: const Icon(Icons.language, size: 18),
                      label: Text(
                        s.isAr ? 'English' : 'العربية',
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  Center(
                    child: Image.asset(
                      AppAssets.logo,
                      width: 136,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    s.welcome,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.hero,
                  ),
                  const SizedBox(height: AppSpacing.xs),
                  Text(
                    s.loginTagline,
                    textAlign: TextAlign.center,
                    style: AppTextStyles.bodySmall,
                  ),
                  Center(
                    child: Container(
                      margin: const EdgeInsets.only(
                        top: AppSpacing.md,
                        bottom: AppSpacing.lg,
                      ),
                      width: 48,
                      height: 3,
                      decoration: BoxDecoration(
                        color: AppColors.secondary,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.all(AppSpacing.lg),
                    decoration: BoxDecoration(
                      color: AppColors.surface.withValues(alpha: 0.96),
                      borderRadius: BorderRadius.circular(AppRadius.md),
                      border: Border.all(color: AppColors.border),
                      boxShadow: AppElevation.floating,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          s.loginSubtitle,
                          style: AppTextStyles.section,
                        ),
                        const SizedBox(height: AppSpacing.base),
                        SaleemTextField(
                          label: s.username,
                          controller: userCtrl,
                          hint: 'name@example.com',
                          errorText: userErr,
                          keyboardType: TextInputType.emailAddress,
                          prefixIcon: Icons.email_outlined,
                          onChanged: (value) {
                            final trimmed = value.trim();
                            final nextErr = trimmed.isEmpty
                                ? null
                                : (isValidEmail(trimmed) ? null : s.emailInvalid);
                            if (nextErr != userErr || formErr != null) {
                              setState(() {
                                userErr = nextErr;
                                formErr = null;
                              });
                            }
                          },
                        ),
                        SaleemTextField(
                          label: s.password,
                          controller: passCtrl,
                          hint: s.password,
                          errorText: passErr,
                          obscure: obscure,
                          onToggleObscure: () =>
                              setState(() => obscure = !obscure),
                          prefixIcon: Icons.lock_outline,
                          onChanged: (value) {
                            if (passErr != null && value.isNotEmpty) {
                              setState(() => passErr = null);
                            }
                          },
                        ),
                        Align(
                          alignment: AlignmentDirectional.centerEnd,
                          child: TextButton(
                            onPressed: () => context.push('/forgot'),
                            child: Text(
                              s.forgotPassword,
                              style: const TextStyle(
                                color: AppColors.secondary,
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        if (formErr != null) ...[
                          AlertBanner(type: AlertType.error, message: formErr!),
                          const SizedBox(height: AppSpacing.md),
                        ],
                        PrimaryButton(
                          label: loading ? s.loggingIn : s.login,
                          onPressed: _submit,
                          loading: loading,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  const Text(
                    'SALEEM Medical Platform · © 2026',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
