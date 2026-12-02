import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Worth showing only while it is in doubt: once a player is known to be
/// the partner (their J♦ shows) or known not to be, the gauge goes.
bool isPartnerUncertain(int percent) => percent > 0 && percent < 100;

/// How likely a player is to be the picker's hidden partner, as a small
/// dial: empty at no chance, full at certain. Tap it for the evidence.
class PartnerGauge extends StatelessWidget {
  const PartnerGauge({super.key, required this.percent, required this.onTap});
  final int percent;
  final VoidCallback onTap;

  static const width = 38.0;

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Partner? $percent%',
    button: true,
    excludeSemantics: true,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: TweenAnimationBuilder<double>(
        // The needle swings as the evidence comes in.
        tween: Tween(end: percent / 100),
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeOut,
        builder: (context, value, _) => CustomPaint(
          size: const Size(width, width * 0.6),
          painter: _GaugePainter(value),
        ),
      ),
    ),
  );
}

class _GaugePainter extends CustomPainter {
  _GaugePainter(this.value);
  final double value;

  @override
  void paint(Canvas canvas, Size size) {
    final stroke = size.width * 0.16;
    final center = Offset(size.width / 2, size.height - stroke / 4);
    final radius = size.width / 2 - stroke / 2;
    final arc = Rect.fromCircle(center: center, radius: radius);
    canvas.drawArc(
      arc,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = Colors.white24
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    // Cool to hot: from grey-blue at no chance to the J♦'s red at certain.
    final color = Color.lerp(
      const Color(0xFF90A4AE),
      const Color(0xFFE53935),
      value,
    )!;
    canvas.drawArc(
      arc,
      math.pi,
      math.pi * value,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
    final angle = math.pi + math.pi * value;
    canvas.drawLine(
      center,
      center + Offset(math.cos(angle), math.sin(angle)) * (radius * 0.85),
      Paint()
        ..color = Colors.white
        ..strokeWidth = size.width * 0.06
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, size.width * 0.07, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_GaugePainter old) => old.value != value;
}
