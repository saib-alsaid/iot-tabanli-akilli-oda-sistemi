// widgets/climate_gauge.dart
// ignore_for_file: file_names

import 'package:flutter/material.dart';
import 'dart:math';

class ClimateGauge extends StatefulWidget {
  final double temperature;
  final double minTemp;
  final double maxTemp;
  final Color color;
  final String status;

  const ClimateGauge({
    super.key,
    required this.temperature,
    required this.minTemp,
    required this.maxTemp,
    required this.color,
    required this.status,
  });

  @override
  State<ClimateGauge> createState() => _ClimateGaugeState();
}

class _ClimateGaugeState extends State<ClimateGauge>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  late Animation<double> _anim;
  double _prevNorm = 0;

  double _normalize(double t) =>
      ((t - 10) / 40).clamp(0.0, 1.0); // range 10°C–50°C

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _anim = Tween<double>(begin: 0, end: _normalize(widget.temperature))
        .animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
    _ctrl.forward();
  }

  @override
  void didUpdateWidget(ClimateGauge old) {
    super.didUpdateWidget(old);
    if (old.temperature != widget.temperature) {
      _anim = Tween<double>(
        begin: _prevNorm,
        end: _normalize(widget.temperature),
      ).animate(CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic));
      _ctrl
        ..reset()
        ..forward();
    }
    _prevNorm = _normalize(widget.temperature);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _anim,
      builder: (_, _) => CustomPaint(
        painter: _GaugePainter(
          value: _anim.value,
          color: widget.color,
          minTemp: widget.minTemp,
          maxTemp: widget.maxTemp,
        ),
        child: Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 50),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '${widget.temperature.toStringAsFixed(1)}°C',
                  style: TextStyle(
                    color: widget.color,
                    fontSize: 36,
                    fontWeight: FontWeight.w900,
                    letterSpacing: -1,
                  ),
                ),
                const SizedBox(height: 4),
                AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 400),
                  style: TextStyle(
                    
                    color: widget.color.withValues(alpha:0.7),
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 1.2,
                  ),
                  child: Text(widget.status.toUpperCase()),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  final double value; // 0.0–1.0
  final Color color;
  final double minTemp;
  final double maxTemp;

  _GaugePainter({
    required this.value,
    required this.color,
    required this.minTemp,
    required this.maxTemp,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height * 0.60);
    final radius = size.width * 0.42;
    const startAngle = pi * 0.75;
    const sweepAngle = pi * 1.5;

    // Glow
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle * value,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12)
        
        ..color = color.withValues(alpha:0.20),
    );

    // BG track
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      sweepAngle,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 14
        ..strokeCap = StrokeCap.round
        
        ..color = Colors.white.withValues(alpha:0.07),
    );

    // Colored arc — gradient from cold (blue) to hot (red)
    final arcColors = [
      const Color(0xFF00B4D8), // cold
      const Color(0xFF76FF03), // comfortable
      const Color(0xFFFFD60A), // warm
      const Color(0xFFFF6B35), // hot
      const Color(0xFFFF1744), // danger
    ];

    for (int i = 0; i < arcColors.length; i++) {
      final segStart = startAngle + sweepAngle * (i / arcColors.length);
      final segSweep = sweepAngle / arcColors.length;
      final segEnd = (i + 1) / arcColors.length;
      if (value < i / arcColors.length) break;
      final actual = value > segEnd
          ? segSweep
          : segSweep *
              ((value - i / arcColors.length) /
                  (1 / arcColors.length));
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        segStart,
        actual,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 14
          ..strokeCap = StrokeCap.round
          ..color = arcColors[i],
      );
    }

    // Min/Max threshold markers
    _drawMarker(canvas, center, radius, minTemp, const Color(0xFF00B4D8));
    _drawMarker(canvas, center, radius, maxTemp, const Color(0xFFFF6B35));

    // Needle
    final needleAngle = startAngle + sweepAngle * value;
    final needleLen = radius * 0.72;
    final needleEnd = Offset(
      center.dx + cos(needleAngle) * needleLen,
      center.dy + sin(needleAngle) * needleLen,
    );
    canvas.drawLine(
        center,
        needleEnd,
        Paint()
          ..color = Colors.white
          ..strokeWidth = 2.5
          ..strokeCap = StrokeCap.round);

    // Center dot
    canvas.drawCircle(center, 10,
        Paint()..color = const Color(0xFF1C2333));
    canvas.drawCircle(
        center,
        10,
        Paint()
          
          ..color = Colors.white.withValues(alpha:0.35)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2);

    // Ticks
    for (int i = 0; i <= 10; i++) {
      final angle = startAngle + sweepAngle * (i / 10);
      final major = i % 5 == 0;
      final r1 = radius + 4;
      final r2 = radius - (major ? 12 : 7);
      canvas.drawLine(
        Offset(center.dx + cos(angle) * r1, center.dy + sin(angle) * r1),
        Offset(center.dx + cos(angle) * r2, center.dy + sin(angle) * r2),
        Paint()
          
          ..color = Colors.white.withValues(alpha:major ? 0.45 : 0.18)
          ..strokeWidth = major ? 2.0 : 1.0,
      );
    }
  }

  void _drawMarker(
      Canvas canvas, Offset center, double radius, double temp, Color c) {
    final norm = ((temp - 10) / 40).clamp(0.0, 1.0);
    const startAngle = pi * 0.75;
    const sweepAngle = pi * 1.5;
    final angle = startAngle + sweepAngle * norm;
    final r = radius + 10;
    canvas.drawLine(
      Offset(center.dx + cos(angle) * (radius - 16),
          center.dy + sin(angle) * (radius - 16)),
      Offset(center.dx + cos(angle) * r, center.dy + sin(angle) * r),
      Paint()
        ..color = c
        ..strokeWidth = 2.5
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_GaugePainter old) =>
      old.value != value || old.color != color;
}