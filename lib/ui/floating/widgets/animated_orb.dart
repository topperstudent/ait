import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_theme.dart';

class AnimatedEnergyOrb extends StatefulWidget {
  final double size;
  final bool isListening;
  final bool isExecuting;
  final bool isSpeaking;
  final double audioLevel;
  final double speedMultiplier;
  final Color accentColor;

  const AnimatedEnergyOrb({
    super.key,
    this.size = 148.0,
    this.isListening = false,
    this.isExecuting = false,
    this.isSpeaking = false,
    this.audioLevel = 0.0,
    this.speedMultiplier = 1.0,
    this.accentColor = AppTheme.cyanAccent,
  });

  @override
  State<AnimatedEnergyOrb> createState() => _AnimatedEnergyOrbState();
}

class _AnimatedEnergyOrbState extends State<AnimatedEnergyOrb>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: _durationForSpeed(widget.speedMultiplier),
    )..repeat();
  }

  Duration _durationForSpeed(double speed) {
    final ms = (4200 / speed.clamp(0.4, 2.5)).round();
    return Duration(milliseconds: ms);
  }

  @override
  void didUpdateWidget(covariant AnimatedEnergyOrb oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.speedMultiplier != widget.speedMultiplier) {
      _controller.duration = _durationForSpeed(widget.speedMultiplier);
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, child) {
        return CustomPaint(
          size: Size(widget.size, widget.size),
          painter: OrbPainter(
            animationValue: _controller.value,
            isListening: widget.isListening,
            isExecuting: widget.isExecuting,
            isSpeaking: widget.isSpeaking,
            audioLevel: widget.audioLevel,
            accentColor: widget.accentColor,
          ),
        );
      },
    );
  }
}

class OrbPainter extends CustomPainter {
  final double animationValue;
  final bool isListening;
  final bool isExecuting;
  final bool isSpeaking;
  final double audioLevel;
  final Color accentColor;

  OrbPainter({
    required this.animationValue,
    required this.isListening,
    required this.isExecuting,
    required this.isSpeaking,
    required this.audioLevel,
    required this.accentColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final levelBoost = isListening ? (audioLevel * 0.35) : (isSpeaking ? 0.14 : 0.0);
    final baseRadius = size.width * 0.29;
    final radius = baseRadius * (1.0 + levelBoost);

    final primary = isListening
        ? AppTheme.cyanGlow
        : (isExecuting
            ? AppTheme.warningOrange
            : (isSpeaking ? AppTheme.greenHighlight : accentColor));

    // 1. Soft Ambient Aura
    final auraPaint = Paint()
      ..shader = RadialGradient(
        colors: [
          primary.withValues(alpha: isListening ? 0.65 : 0.42),
          AppTheme.purpleGlow.withValues(alpha: 0.22),
          Colors.transparent,
        ],
        stops: const [0.0, 0.58, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: baseRadius * 1.9));

    final pulse = baseRadius *
        (1.35 + 0.14 * math.sin(animationValue * 2 * math.pi) + levelBoost * 0.7);
    canvas.drawCircle(center, pulse, auraPaint);

    // 2. Concentric Audio-Reactive Wave Rings
    final ringPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = isListening ? 2.2 : 1.6;

    for (int i = 0; i < 3; i++) {
      final p = (animationValue + (i * 0.333)) % 1.0;
      final r = radius * (0.9 + p * (0.85 + levelBoost));
      ringPaint.color = (i == 1 ? AppTheme.purpleGlow : primary)
          .withValues(alpha: ((1.0 - p) * (isListening ? 0.9 : 0.6)).clamp(0.0, 1.0));
      canvas.drawCircle(center, r, ringPaint);
    }

    // 3. Harmonic Waveform Ring when Listening or Speaking
    if (isListening || isSpeaking) {
      final wavePaint = Paint()
        ..color = primary.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0;

      final path = Path();
      const segments = 64;
      for (int i = 0; i <= segments; i++) {
        final theta = (i / segments) * 2 * math.pi;
        final amp = (isListening ? (4.0 + audioLevel * 14.0) : 5.0) *
            math.sin(theta * 6 + animationValue * 6 * math.pi);
        final wr = radius * 1.12 + amp;
        final wx = center.dx + wr * math.cos(theta);
        final wy = center.dy + wr * math.sin(theta);
        if (i == 0) {
          path.moveTo(wx, wy);
        } else {
          path.lineTo(wx, wy);
        }
      }
      path.close();
      canvas.drawPath(path, wavePaint);
    }

    // 4. Core Energy Sphere
    final corePaint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(-0.25, -0.25),
        colors: [
          Colors.white,
          primary,
          AppTheme.emeraldDeep,
          AppTheme.darkMauveSurface,
        ],
        stops: const [0.0, 0.32, 0.72, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: radius));

    canvas.drawCircle(center, radius, corePaint);

    // 5. Orbiting Energy Nodes (inspired by AIT logo orbital ring)
    final particlePaint = Paint()..style = PaintingStyle.fill;
    final count = isListening ? 10 : 6;
    for (int i = 0; i < count; i++) {
      final dir = i % 2 == 0 ? 1 : -1;
      final angle = (animationValue * 2 * math.pi * dir) +
          (i * (2 * math.pi / count));
      final orbitR = baseRadius * (1.28 + 0.14 * math.sin(angle * 2));
      final px = center.dx + orbitR * math.cos(angle);
      final py = center.dy + orbitR * math.sin(angle) * 0.78;
      particlePaint.color = i % 2 == 0 ? primary : AppTheme.purpleGlow;
      canvas.drawCircle(Offset(px, py), isListening ? 3.8 : 2.8, particlePaint);
    }
  }

  @override
  bool shouldRepaint(covariant OrbPainter oldDelegate) {
    return oldDelegate.animationValue != animationValue ||
        oldDelegate.isListening != isListening ||
        oldDelegate.isExecuting != isExecuting ||
        oldDelegate.isSpeaking != isSpeaking ||
        oldDelegate.audioLevel != audioLevel ||
        oldDelegate.accentColor != accentColor;
  }
}
