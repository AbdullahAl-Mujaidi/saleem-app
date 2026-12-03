import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/widgets/app_dialogs.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_background.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';
import '../providers/auth_controller.dart';

class ResetPasswordPage extends ConsumerStatefulWidget {
  const ResetPasswordPage({super.key});

  @override
  ConsumerState<ResetPasswordPage> createState() => _ResetPasswordPageState();
}

class _ResetPasswordPageState extends ConsumerState<ResetPasswordPage> {
  final password = TextEditingController();
  final confirm = TextEditingController();
  bool obscure = true;
  bool saving = false;
  String? error;

  @override
  void initState() {
    super.initState();
    final flow = ref.read(authFlowProvider);
    if (!flow.passwordRecovery) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          showToast(context, AuthMessages.recoveryInvalid, color: AppColors.danger);
        }
      });
    }
  }

  @override
  void dispose() {
    password.dispose();
    confirm.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (saving) return;
    FocusScope.of(context).unfocus();
    if (password.text.length < 8) {
      setState(() => error = AuthMessages.passwordTooShort);
      return;
    }
    if (password.text != confirm.text) {
      setState(() => error = AuthMessages.passwordsMismatch);
      return;
    }
    setState(() {
      saving = true;
      error = null;
    });
    final err = await ref
        .read(authControllerProvider.notifier)
        .resetPassword(newPassword: password.text);
    if (!mounted) return;
    setState(() => saving = false);
    if (err != null) {
      setState(() => error = err);
      return;
    }
    showToast(context, AuthMessages.passwordChanged, color: AppColors.success);
  }

  @override
  Widget build(BuildContext context) {
    final flow = ref.watch(authFlowProvider);
    if (!flow.passwordRecovery) {
      return const SaleemBackground(
        child: Scaffold(
          backgroundColor: Colors.transparent,
          body: Center(child: CircularProgressIndicator()),
        ),
      );
    }
    return SaleemBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: IconButton(
            onPressed: () => context.go('/login'),
            icon: const Icon(Icons.arrow_back),
          ),
          title: const Text('تعيين كلمة مرور جديدة'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                if (flow.recoveryEmail != null &&
                    flow.recoveryEmail!.isNotEmpty)
                  InfoCard(
                    child: Row(
                      children: [
                        const Icon(
                          Icons.account_circle_outlined,
                          color: AppColors.primary,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'الحساب المستهدف: ${flow.recoveryEmail}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                InfoCard(
                  child: Column(
                    children: [
                      SaleemTextField(
                        label: 'كلمة المرور الجديدة',
                        controller: password,
                        hint: '8 أحرف على الأقل',
                        obscure: obscure,
                        onToggleObscure: () =>
                            setState(() => obscure = !obscure),
                        prefixIcon: Icons.lock_outline,
                        onChanged: (_) {
                          if (error != null) setState(() => error = null);
                        },
                      ),
                      SaleemTextField(
                        label: 'تأكيد كلمة المرور الجديدة',
                        controller: confirm,
                        hint: 'أعد كتابة كلمة المرور',
                        obscure: obscure,
                        onToggleObscure: () =>
                            setState(() => obscure = !obscure),
                        prefixIcon: Icons.lock_reset_outlined,
                        onChanged: (_) {
                          if (error != null) setState(() => error = null);
                        },
                      ),
                      if (error != null) ...[
                        AlertBanner(type: AlertType.error, message: error!),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      PrimaryButton(
                        label: 'حفظ كلمة المرور',
                        icon: Icons.save_outlined,
                        loading: saving,
                        onPressed: saving ? null : _save,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      GhostButton(
                        label: 'العودة لتسجيل الدخول',
                        onPressed: () => context.go('/login'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
