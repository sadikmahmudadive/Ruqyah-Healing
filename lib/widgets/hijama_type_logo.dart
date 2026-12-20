import 'package:flutter/material.dart';

import '../data/hijama_types.dart';
import '../theme/app_theme.dart';

/// The logo of one cupping type: a cupping glass holding the type's symbol.
class HijamaTypeLogo extends StatelessWidget {
  final HijamaType type;

  const HijamaTypeLogo(this.type, {super.key});

  @override
  Widget build(BuildContext context) {
    final dark = context.isDarkMode;
    final color = dark ? const Color(0xFF81C784) : const Color(0xFF1F4D2E);
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: dark ? const Color(0xFF243026) : const Color(0xFFEBF7F0),
        borderRadius: BorderRadius.circular(16),
      ),
      child: CustomPaint(
        painter: _CupPainter(color),
        child: Align(
          // Centred in the glass, which sits below the knob.
          alignment: const Alignment(0, 0.2),
          child: Icon(type.icon, size: 18, color: color),
        ),
      ),
    );
  }
}

class _CupPainter extends CustomPainter {
  final Color color;

  const _CupPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 52, size.height / 52);
    final line = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2
      ..strokeCap = StrokeCap.round;
    // The glass.
    canvas.drawPath(
      Path()
        ..moveTo(10, 43)
        ..lineTo(10, 28)
        ..cubicTo(10, 7, 42, 7, 42, 28)
        ..lineTo(42, 43),
      line,
    );
    // The rim resting on the skin.
    canvas.drawLine(const Offset(7, 43), const Offset(45, 43), line);
    // The knob on top.
    canvas.drawLine(const Offset(26, 12), const Offset(26, 9), line);
    canvas.drawCircle(const Offset(26, 7.5), 2.4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_CupPainter old) => old.color != color;
}
