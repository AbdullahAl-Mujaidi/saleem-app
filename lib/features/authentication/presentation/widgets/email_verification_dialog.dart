import 'dart:async';

import 'package:awesome_dialog/awesome_dialog.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../app/theme/app_tokens.dart';
import '../../../../core/errors/auth_messages.dart';
import '../../../../core/widgets/info_card.dart';
import '../../../../core/widgets/saleem_buttons.dart';
import '../providers/auth_controller.dart';

/// Shows a blocking-but-friendly verification dialog. The user can still leave
/// the app to open their mail client, but cannot reach protected screens until
/// Firebase Auth confirms the address or they sign out.
Future<void> showEmailVerificationDialog(
  BuildContext context, {
  required String email,
}) {
  return AwesomeDialog(
    context: context,
    dialogType: DialogType.noHeader,
    animType: AnimType.scale,
    dismissOnTouchOutside: false,
    dismissOnBackKeyPress: false,
    showCloseIcon: false,
    autoDismiss: false,
    onDismissCallback: (_) {},
    useRootNavigator: false,
    body: _VerificationBody(email: email),
  ).show();
}

class _VerificationBody extends ConsumerStatefulWidget {
  const _VerificationBody({required this.email});

  final String email;

  @override
  ConsumerState<_VerificationBody> createState() => _VerificationBodyState();
}

class _VerificationBodyState extends ConsumerState<_VerificationBody> {
  bool _sending = false;
  bool _checking = false;
  String? _message;
  DateTime? _cooldownUntil;
  Timer? _ticker;
  int _secondsLeft = 0;
  bool _popRequested = false;

  @override
  void initState() {
    super.initState();
    ref.listenManual(authFlowProvider, (previous, next) {
      if (previous?.needsVerification == true && !next.needsVerification) {
        _schedulePop();
      }
    });
    final left =
        ref.read(authControllerProvider.notifier).verificationResendSecondsLeft;
    if (left > 0) _startCooldown(left);
  }

  void _schedulePop() {
    if (_popRequested || !mounted) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => _safePop());
  }

  void _safePop() {
    if (_popRequested || !mounted) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    _popRequested = true;
    try {
      final navigator = Navigator.of(context);
      if (navigator.canPop()) navigator.pop();
    } on Object catch (_) {}
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  void _startCooldown(int seconds) {
    if (seconds <= 0) return;
    _cooldownUntil = DateTime.now().add(Duration(seconds: seconds));
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      final left = _cooldownUntil!.difference(DateTime.now()).inSeconds;
      if (left <= 0) {
        _ticker?.cancel();
        _cooldownUntil = null;
        _secondsLeft = 0;
      } else {
        _secondsLeft = left;
      }
      if (mounted) setState(() {});
    });
    _secondsLeft = seconds;
  }

  Future<void> _resend() async {
    if (_sending || _secondsLeft > 0) return;
    setState(() {
      _sending = true;
      _message = null;
    });
    final controller = ref.read(authControllerProvider.notifier);
    final error = await controller.resendVerification(widget.email);
    if (!mounted) return;
    setState(() {
      _sending = false;
      _message = error ?? AuthMessages.verificationSent;
      final left = controller.verificationResendSecondsLeft;
      if (left > 0) _startCooldown(left);
    });
  }

  Future<void> _check() async {
    if (_checking) return;
    setState(() {
      _checking = true;
      _message = null;
    });
    final result = await ref
        .read(authControllerProvider.notifier)
        .checkEmailVerification();
    if (!mounted) return;
    setState(() {
      _checking = false;
      if (result.verified) {
        _message = AuthMessages.verificationSuccess;
      } else {
        _message = result.error ?? AuthMessages.verificationStillPending;
      }
    });
  }

  Future<void> _logout() async {
    await ref.read(authControllerProvider.notifier).signOut();
    _safePop();
  }

  @override
  Widget build(BuildContext context) {
    final resendLabel = _secondsLeft > 0
        ? 'إعادة الإرسال ($_secondsLeft ث)'
        : 'إعادة إرسال رسالة التحقق';
    return SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 64,
              height: 64,
              decoration: const BoxDecoration(
                color: AppColors.primaryLight,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.mark_email_unread_outlined,
                size: 32,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          const Text(
            AuthMessages.verificationTitle,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w800,
              color: AppColors.primaryDark,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          const Text(
            AuthMessages.verificationBody,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              height: 1.6,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: AppSpacing.xs),
          const Text(
            AuthMessages.verificationHint,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.md,
              vertical: 10,
            ),
            decoration: BoxDecoration(
              color: AppColors.primaryLight,
              borderRadius: BorderRadius.circular(AppRadius.sm),
              border: Border.all(color: AppColors.border),
            ),
            child: Text(
              widget.email,
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13.5,
                color: AppColors.primaryDark,
              ),
            ),
          ),
          if (_message != null) ...[
            const SizedBox(height: AppSpacing.md),
            AlertBanner(
              message: _message!,
              type: _message == AuthMessages.verificationSent ||
                      _message == AuthMessages.verificationSuccess
                  ? AlertType.success
                  : AlertType.warning,
            ),
          ] else if (_secondsLeft > 0) ...[
            const SizedBox(height: AppSpacing.md),
            AlertBanner(
              message: AuthMessages.verificationResendWait(_secondsLeft),
              type: AlertType.info,
            ),
          ],
          const SizedBox(height: AppSpacing.base),
          PrimaryButton(
            label: resendLabel,
            icon: Icons.send_outlined,
            loading: _sending,
            onPressed: _sending || _secondsLeft > 0 ? null : _resend,
          ),
          const SizedBox(height: AppSpacing.sm),
          SecondaryButton(
            label: 'التحقق من حالة البريد',
            icon: Icons.verified_outlined,
            loading: _checking,
            onPressed: _checking ? null : _check,
          ),
          const SizedBox(height: AppSpacing.xs),
          TextButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout, size: 18, color: AppColors.danger),
            label: const Text(
              'تسجيل الخروج',
              style: TextStyle(
                color: AppColors.danger,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
