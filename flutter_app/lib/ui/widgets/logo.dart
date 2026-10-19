import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../data/logo_store.dart';

/// The default Garage Guru mark: a metallic badge, a crossed wrench and a "G", with a slow
/// light sheen sliding across it.
class MechanicalGLogo extends StatefulWidget {
  const MechanicalGLogo({super.key, this.size = 120, this.animate = true});

  final double size;
  final bool animate;

  @override
  State<MechanicalGLogo> createState() => _MechanicalGLogoState();
}

class _MechanicalGLogoState extends State<MechanicalGLogo> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 2500));

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.repeat();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: AnimatedBuilder(
        animation: _c,
        builder: (_, _) => CustomPaint(
          size: Size.square(widget.size),
          painter: _LogoPainter(widget.animate ? _c.value : 0.35),
        ),
      ),
    );
  }
}

class _LogoPainter extends CustomPainter {
  _LogoPainter(this.progress);

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 120; // drawn on a 120-unit grid, scaled to fit
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2.3;

    canvas.drawCircle(center, radius + 8 * s, Paint()..color = const Color(0x3D0F172A));
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..shader = const RadialGradient(colors: [Color(0xFFE2E8F0), Color(0xFF94A3B8), Color(0xFF475569)])
            .createShader(Rect.fromCircle(center: center, radius: radius)),
    );

    // Crossed wrench at 45°.
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(math.pi / 4);
    canvas.translate(-center.dx, -center.dy);
    final wrench = Path()
      ..addRect(Rect.fromLTRB(center.dx - 6 * s, center.dy - radius * 0.8, center.dx + 6 * s, center.dy + radius * 0.8))
      ..addOval(Rect.fromLTRB(center.dx - 15 * s, center.dy - radius * 0.95, center.dx + 15 * s, center.dy - radius * 0.55))
      ..addOval(Rect.fromLTRB(center.dx - 15 * s, center.dy + radius * 0.55, center.dx + 15 * s, center.dy + radius * 0.95));
    canvas.drawPath(
      wrench,
      Paint()
        ..shader = const LinearGradient(colors: [Color(0xFFCBD5E1), Color(0xFF64748B), Color(0xFFE2E8F0)])
            .createShader(Rect.fromCircle(center: center, radius: radius)),
    );
    final jaw = Paint()..color = const Color(0xFF475569);
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - 6 * s, center.dy - radius)
        ..lineTo(center.dx + 6 * s, center.dy - radius)
        ..lineTo(center.dx, center.dy - radius * 0.7)
        ..close(),
      jaw,
    );
    canvas.drawPath(
      Path()
        ..moveTo(center.dx - 6 * s, center.dy + radius)
        ..lineTo(center.dx + 6 * s, center.dy + radius)
        ..lineTo(center.dx, center.dy + radius * 0.7)
        ..close(),
      jaw,
    );
    canvas.restore();

    // The "G".
    final g = Paint()
      ..color = const Color(0xFF0F172A)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 8 * s
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius * 0.75), -math.pi / 4, math.pi * 1.5, false, g);
    canvas.drawRect(
      Rect.fromLTRB(center.dx, center.dy, center.dx + radius * 0.65, center.dy + 7 * s),
      Paint()..color = const Color(0xFF0F172A),
    );

    // Sheen.
    final x = (-100 + progress * 300) * s;
    canvas.drawCircle(
      center,
      radius - 1,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.white.withValues(alpha: 0), Colors.white.withValues(alpha: 0.45), Colors.white.withValues(alpha: 0)],
        ).createShader(Rect.fromPoints(Offset(x, -50 * s), Offset(x + 75 * s, 200 * s))),
    );
  }

  @override
  bool shouldRepaint(_LogoPainter old) => old.progress != progress;
}

/// The workshop's own logo when one is uploaded, otherwise the default mark.
class GarageLogoMark extends StatelessWidget {
  const GarageLogoMark({super.key, this.size = 40, this.radius = 12, this.bytes});

  final double size;
  final double radius;

  /// Overrides the cached logo (used by previews before upload completes).
  final Uint8List? bytes;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<Uint8List?>(
      valueListenable: GarageLogoStore.logo,
      builder: (context, cached, _) {
        final data = bytes ?? cached;
        if (data != null && data.isNotEmpty) {
          return ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: Image.memory(
              data,
              width: size,
              height: size,
              fit: BoxFit.cover,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => MechanicalGLogo(size: size, animate: false),
            ),
          );
        }
        return MechanicalGLogo(size: size, animate: false);
      },
    );
  }
}
