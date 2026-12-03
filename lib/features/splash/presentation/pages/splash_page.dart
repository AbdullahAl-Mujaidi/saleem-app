import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/constants/app_assets.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../authentication/presentation/providers/auth_controller.dart';

/// Set by [SplashPage] after its minimum two-second display. The router waits
/// for this *and* for either the first Firebase Auth snapshot or the two-second
/// deadline, so the splash can never stay on screen indefinitely.
final splashMinimumElapsedProvider = StateProvider<bool>((ref) => false);

class SplashPage extends ConsumerStatefulWidget {
  const SplashPage({super.key});

  @override
  ConsumerState<SplashPage> createState() => _SplashPageState();
}

class _SplashPageState extends ConsumerState<SplashPage>
    with SingleTickerProviderStateMixin {
  static const _minimumDisplay = Duration(seconds: 2);

  late final AnimationController _loadingController;
  Timer? _minimumTimer;

  @override
  void initState() {
    super.initState();
    _loadingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat(reverse: true);
    _minimumTimer = Timer(_minimumDisplay, () {
      if (!mounted) return;
      // Two seconds is the only splash deadline. From here the home page takes
      // over with a circular loader; the offline state appears a minute later.
      if (!ref.read(authBootstrapDoneProvider)) {
        ref.read(authBootstrapDoneProvider.notifier).state = true;
      }
      ref.read(splashMinimumElapsedProvider.notifier).state = true;
      ref.read(authControllerProvider.notifier).startHomeLoadDeadline();
    });
  }

  @override
  void dispose() {
    _minimumTimer?.cancel();
    _loadingController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: LayoutBuilder(
        builder: (context, constraints) {
          final logoSize =
              (constraints.maxWidth * 0.5).clamp(148.0, 252.0).toDouble();
          final titleSize =
              (constraints.maxWidth * 0.086).clamp(27.0, 38.0).toDouble();
          final taglineSize =
              (constraints.maxWidth * 0.041).clamp(14.0, 18.0).toDouble();
          final glowSize = constraints.maxWidth > constraints.maxHeight
              ? constraints.maxHeight * 0.72
              : constraints.maxWidth * 0.95;

          return Stack(
            fit: StackFit.expand,
            children: [
              const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Color(0xFF06172B),
                      Color(0xFF0A2E52),
                      Color(0xFF0F6F8E),
                    ],
                    stops: [0.0, 0.55, 1.0],
                  ),
                ),
              ),
              const CustomPaint(
                painter: _SplashWavesPainter(),
                child: SizedBox.expand(),
              ),
              Center(
                child: Container(
                  width: glowSize,
                  height: glowSize,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        Color(0x6647B6FF),
                        Color(0x1A1E5FA8),
                        Colors.transparent,
                      ],
                      stops: [0.0, 0.45, 1.0],
                    ),
                  ),
                ),
              ),
              Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: logoSize,
                      height: logoSize,
                      padding: EdgeInsets.all(logoSize * 0.12),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(logoSize * 0.28),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0x8073D7FF).withValues(alpha: 0.35),
                            blurRadius: 36,
                            spreadRadius: 6,
                          ),
                          const BoxShadow(
                            color: Color(0x66021630),
                            blurRadius: 18,
                            offset: Offset(0, 10),
                          ),
                        ],
                      ),
                      child: Image.asset(
                        AppAssets.logo,
                        fit: BoxFit.contain,
                        filterQuality: FilterQuality.high,
                      ),
                    ),
                    SizedBox(height: logoSize * 0.16),
                    Text(
                      'سليم',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: titleSize,
                        fontWeight: FontWeight.w800,
                        height: 1.2,
                      ),
                    ),
                    SizedBox(height: logoSize * 0.05),
                    Text(
                      'صحتك تستحق...',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.92),
                        fontSize: taglineSize,
                        fontWeight: FontWeight.w500,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
              Positioned(
                left: constraints.maxWidth * 0.18,
                right: constraints.maxWidth * 0.18,
                bottom: 42,
                child: _LoadingBar(controller: _loadingController),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _LoadingBar extends StatelessWidget {
  const _LoadingBar({required this.controller});

  final AnimationController controller;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final progress = Curves.easeInOut.transform(controller.value);
        return ClipRRect(
          borderRadius: BorderRadius.circular(99),
          child: Container(
            height: 5,
            color: Colors.white.withValues(alpha: 0.18),
            child: Align(
              alignment: Alignment(-1.0 + (2.0 * progress), 0),
              widthFactor: 0.45,
              child: const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Color(0xFF5CC8FF),
                      Color(0xFF14A3B8),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SplashWavesPainter extends CustomPainter {
  const _SplashWavesPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final back = Path()
      ..moveTo(0, size.height * 0.84)
      ..quadraticBezierTo(
        size.width * 0.24,
        size.height * 0.74,
        size.width * 0.52,
        size.height * 0.85,
      )
      ..quadraticBezierTo(
        size.width * 0.78,
        size.height * 0.95,
        size.width,
        size.height * 0.82,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      back,
      Paint()..color = AppColors.primary.withValues(alpha: 0.28),
    );

    final middle = Path()
      ..moveTo(0, size.height * 0.91)
      ..quadraticBezierTo(
        size.width * 0.28,
        size.height * 0.83,
        size.width * 0.55,
        size.height * 0.92,
      )
      ..quadraticBezierTo(
        size.width * 0.8,
        size.height,
        size.width,
        size.height * 0.9,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      middle,
      Paint()..color = AppColors.secondary.withValues(alpha: 0.24),
    );

    final front = Path()
      ..moveTo(0, size.height * 0.96)
      ..quadraticBezierTo(
        size.width * 0.3,
        size.height * 0.9,
        size.width * 0.6,
        size.height * 0.97,
      )
      ..quadraticBezierTo(
        size.width * 0.82,
        size.height * 1.02,
        size.width,
        size.height * 0.95,
      )
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(
      front,
      Paint()
        ..shader = const LinearGradient(
          colors: [AppColors.secondary, AppColors.accent],
        ).createShader(
          Rect.fromLTWH(
            0,
            size.height * 0.88,
            size.width,
            size.height * 0.12,
          ),
        ),
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
