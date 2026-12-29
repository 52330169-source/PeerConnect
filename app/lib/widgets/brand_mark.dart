import 'package:flutter/material.dart';

import '../core/theme/app_colors.dart';

/// The PeerConnect logo: two overlapping rings (two peers meeting).
class BrandMark extends StatelessWidget {
  const BrandMark({super.key, this.size = 56});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'PeerConnect logo',
      child: CustomPaint(
        size: Size(size * 1.5, size),
        painter: const _RingsPainter(),
      ),
    );
  }
}

class _RingsPainter extends CustomPainter {
  const _RingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.height * 0.14;
    final radius = (size.height - stroke) / 2;
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke;

    final left = Offset(size.height / 2, size.height / 2);
    final right = Offset(size.width - size.height / 2, size.height / 2);

    canvas.drawCircle(left, radius, ring..color = AppColors.white);
    canvas.drawCircle(right, radius, ring..color = AppColors.tealBright);
    canvas.drawCircle(
      Offset(size.width / 2, size.height / 2),
      stroke * 0.7,
      Paint()..color = AppColors.tealBright,
    );
  }

  @override
  bool shouldRepaint(_RingsPainter oldDelegate) => false;
}
