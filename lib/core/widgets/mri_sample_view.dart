import 'package:flutter/material.dart';

import '../../app/theme/app_colors.dart';

class MriSampleView extends StatelessWidget {
  const MriSampleView({
    super.key,
    this.showOverlay = true,
    this.height = 240,
    this.scale = 1,
  });

  final bool showOverlay;
  final double height;
  final double scale;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: ColoredBox(
        color: AppColors.mriBg,
        child: SizedBox(
          height: height,
          width: double.infinity,
          child: Transform.scale(
            scale: scale,
            child: CustomPaint(painter: _MriPainter(showOverlay: showOverlay)),
          ),
        ),
      ),
    );
  }
}

class _MriPainter extends CustomPainter {
  _MriPainter({required this.showOverlay});
  final bool showOverlay;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy),
        width: size.width * 0.7,
        height: size.height * 0.8,
      ),
      Paint()
        ..style = PaintingStyle.stroke
        ..color = const Color(0xFF2A4A6A)
        ..strokeWidth = 2,
    );
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(cx, cy),
        width: size.width * 0.5,
        height: size.height * 0.55,
      ),
      Paint()..color = const Color(0xCC1A3A5A),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx - 40, cy - 20), width: 80, height: 70),
      Paint()..color = const Color(0x992A6A9A),
    );
    canvas.drawOval(
      Rect.fromCenter(center: Offset(cx + 40, cy - 20), width: 80, height: 70),
      Paint()..color = const Color(0x992A6A9A),
    );
    if (showOverlay) {
      final r = Rect.fromCenter(
        center: Offset(cx + 50, cy - 32),
        width: 36,
        height: 28,
      );
      canvas.drawOval(r, Paint()..color = const Color(0x59E8A020));
      canvas.drawOval(
        r,
        Paint()
          ..style = PaintingStyle.stroke
          ..color = AppColors.warningIcon
          ..strokeWidth = 2,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MriPainter oldDelegate) =>
      oldDelegate.showOverlay != showOverlay;
}
