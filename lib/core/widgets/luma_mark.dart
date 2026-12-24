import 'dart:ui' as ui;

import 'package:flutter/widgets.dart';

/// A folded ribbon. The same vector geometry is used on the launcher.
final class LumaMark extends StatelessWidget {
  const LumaMark({this.size = 32, super.key});
  final double size;
  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: const LumaPainter());
}

final class LumaPainter extends CustomPainter {
  const LumaPainter({this.monochrome = false});
  final bool monochrome;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 40, size.height / 40);
    final top = Path()
      ..moveTo(5, 6.2)
      ..cubicTo(5, 2.5, 8.75, 0.5, 12, 2.4)
      ..lineTo(35, 15.6)
      ..cubicTo(38.4, 17.6, 38.4, 22.4, 35, 24.4)
      ..lineTo(30, 27.3)
      ..lineTo(15.2, 18.6)
      ..lineTo(5, 24.6)
      ..close();
    final lower = Path()
      ..moveTo(5, 28.1)
      ..lineTo(15.25, 22.1)
      ..lineTo(26.95, 29)
      ..lineTo(12, 37.6)
      ..cubicTo(8.75, 39.5, 5, 37.5, 5, 33.8)
      ..close();
    Paint paint(List<Color> colors) => Paint()
      ..shader = ui.Gradient.linear(
        const Offset(3, 2),
        const Offset(24, 37),
        monochrome ? const [Color(0xFFFFFFFF), Color(0xFFFFFFFF)] : colors,
        monochrome ? null : const [0, .5, 1],
      );
    canvas.drawPath(
      top,
      paint(const [Color(0xFFAEFFE0), Color(0xFF4CE7C2), Color(0xFF38D7BD)]),
    );
    canvas.drawPath(
      lower,
      paint(const [Color(0xFF60E7C2), Color(0xFF14BFBF), Color(0xFF49B9F3)]),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(LumaPainter oldDelegate) =>
      oldDelegate.monochrome != monochrome;
}
