import 'package:flutter/material.dart';
import 'dart:math' as math;

class ChartData {
  final String appName;
  final int usageMs;
  final Color color;

  ChartData({required this.appName, required this.usageMs, required this.color});
}

class DonutChartPainter extends CustomPainter {
  final List<ChartData> data;
  final int totalMs;

  DonutChartPainter({required this.data, required this.totalMs});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2.5;
    const strokeWidth = 14.0;
    const gapAngle = 0.05;

    double startAngle = -math.pi / 2;

    if (data.isEmpty || totalMs <= 0) {
      final paint = Paint()
        ..color = Colors.grey.withOpacity(0.2)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;
      canvas.drawCircle(center, radius, paint);
      return;
    }

    for (var segment in data) {
      final sweepAngle = (segment.usageMs / totalMs) * (2 * math.pi) - gapAngle;
      if (sweepAngle <= 0) continue;

      final paint = Paint()
        ..color = segment.color
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..strokeCap = StrokeCap.round;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweepAngle,
        false,
        paint,
      );

      _drawLabel(canvas, center, radius + 32, startAngle + (sweepAngle / 2), segment.appName);
      startAngle += sweepAngle + gapAngle;
    }
  }

  void _drawLabel(Canvas canvas, Offset center, double radius, double angle, String text) {
    final x = center.dx + radius * math.cos(angle);
    final y = center.dy + radius * math.sin(angle);

    final textSpan = TextSpan(
      text: text.length > 10 ? "${text.substring(0, 10)}..." : text,
      style: const TextStyle(color: Colors.white70, fontSize: 12),
    );
    final textPainter = TextPainter(
      text: textSpan,
      textDirection: TextDirection.ltr,
    );
    textPainter.layout();

    final offset = Offset(
      x - (math.cos(angle) > 0 ? 0 : textPainter.width),
      y - (textPainter.height / 2),
    );

    textPainter.paint(canvas, offset);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => true;
}