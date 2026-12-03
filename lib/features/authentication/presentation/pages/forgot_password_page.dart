import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../app/di/injection.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/errors/result.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_background.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../../../../core/widgets/saleem_fields.dart';

class ForgotPasswordPage extends ConsumerStatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  ConsumerState<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends ConsumerState<ForgotPasswordPage> {
  final email = TextEditingController();
  bool sending = false;
  bool sent = false;
  String? error;

  @override
  void dispose() {
    email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    FocusScope.of(context).unfocus();
    final address = email.text.trim();
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(address)) {
      setState(() => error = AuthMessages.emailInvalid);
      return;
    }
    setState(() {
      sending = true;
      error = null;
    });
    final result = await ref
        .read(authRepositoryProvider)
        .requestPasswordReset(address);
    if (!mounted) return;
    setState(() => sending = false);
    switch (result) {
      case Success():
        setState(() => sent = true);
      case Err(:final failure):
        setState(() => error = failure.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SaleemBackground(
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          leading: IconButton(
            onPressed: () {
              if (context.canPop()) {
                context.pop();
              } else {
                context.go('/login');
              }
            },
            icon: const Icon(Icons.arrow_back),
          ),
          title: const Text('استعادة كلمة المرور'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.lg),
              children: [
                InfoCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Center(
                        child: Container(
                          width: 56,
                          height: 56,
                          decoration: const BoxDecoration(
                            color: AppColors.primaryLight,
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.lock_reset_outlined,
                            color: AppColors.primary,
                            size: 28,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      const Text(
                        'أدخل بريدك الإلكتروني المسجّل وسنرسل لك رابطاً آمناً لإعادة تعيين كلمة المرور.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          height: 1.6,
                          fontSize: 13.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.base),
                      SaleemTextField(
                        label: 'البريد الإلكتروني',
                        controller: email,
                        hint: 'name@example.com',
                        keyboardType: TextInputType.emailAddress,
                        prefixIcon: Icons.email_outlined,
                        onChanged: (_) {
                          if (error != null) setState(() => error = null);
                        },
                      ),
                      if (error != null) ...[
                        AlertBanner(type: AlertType.error, message: error!),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      if (sent) ...[
                        const AlertBanner(
                          type: AlertType.success,
                          message: AuthMessages.resetEmailSent,
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      PrimaryButton(
                        label: sent
                            ? 'إعادة إرسال رابط الاستعادة'
                            : 'إرسال رابط الاستعادة',
                        loading: sending,
                        onPressed: sending ? null : _send,
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      GhostButton(
                        label: 'العودة لتسجيل الدخول',
                        onPressed: () => context.go('/login'),
                      ),
                    ],
                  ),
                ),
                const InfoCard(
                  child: Text(
                    'بعد فتح الرابط من بريدك الإلكتروني، اختر كلمة مرور جديدة ثم عد لتسجيل الدخول.',
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 1.6,
                      color: AppColors.textSecondary,
                    ),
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
