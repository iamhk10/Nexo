import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../models/avatars.dart';

enum _Ears { none, round, pointy, long, antenna, horns, tuft }

enum _Eyes { dots, big, visor, frog, mask }

enum _Mouth { smile, open, beak, teeth, none }

class _Look {
  const _Look(
    this.top,
    this.bottom,
    this.head,
    this.ear, {
    this.ears = _Ears.none,
    this.eyes = _Eyes.dots,
    this.mouth = _Mouth.smile,
    this.patch,
  });

  final int top;
  final int bottom;
  final int head;
  final int ear;
  final _Ears ears;
  final _Eyes eyes;
  final _Mouth mouth;

  /// Colour of the face patch (muzzle or belly), if any.
  final int? patch;
}

const _looks = <_Look>[
  _Look(0xFF7DD3FC, 0xFF0A59F7, 0xFFFFFFFF, 0xFF1F2937,
      ears: _Ears.round, eyes: _Eyes.mask),
  _Look(0xFFFFD6A5, 0xFFF97316, 0xFFFB923C, 0xFF9A3412,
      ears: _Ears.pointy, patch: 0xFFFFF7ED),
  _Look(0xFFF9A8D4, 0xFFDB2777, 0xFFFDE68A, 0xFFF59E0B, ears: _Ears.pointy),
  _Look(0xFFA5B4FC, 0xFF4338CA, 0xFFE2E8F0, 0xFF64748B,
      ears: _Ears.antenna, eyes: _Eyes.visor, mouth: _Mouth.teeth),
  _Look(0xFF312E81, 0xFF0F172A, 0xFF86EFAC, 0xFF22C55E,
      ears: _Ears.antenna, eyes: _Eyes.big),
  _Look(0xFFFEF08A, 0xFF16A34A, 0xFF4ADE80, 0xFF22C55E,
      eyes: _Eyes.frog, mouth: _Mouth.open),
  _Look(0xFFC4B5FD, 0xFF7C3AED, 0xFFFFFFFF, 0xFFFBCFE8, ears: _Ears.long),
  _Look(0xFF99F6E4, 0xFF0D9488, 0xFFB45309, 0xFF92400E,
      ears: _Ears.round, patch: 0xFFFDE68A),
  _Look(0xFFBAE6FD, 0xFF0284C7, 0xFF1F2937, 0xFF111827,
      mouth: _Mouth.beak, patch: 0xFFFFFFFF),
  _Look(0xFFFECACA, 0xFFDC2626, 0xFFFBBF24, 0xFF78350F,
      ears: _Ears.round, mouth: _Mouth.teeth, patch: 0xFFFFFBEB),
  _Look(0xFF6366F1, 0xFF1E1B4B, 0xFFF8FAFC, 0xFFF8FAFC, mouth: _Mouth.open),
  _Look(0xFFFBCFE8, 0xFF9333EA, 0xFF60A5FA, 0xFFFDE047,
      ears: _Ears.horns, eyes: _Eyes.big, mouth: _Mouth.teeth),
  _Look(0xFF1E3A8A, 0xFF020617, 0xFFF1F5F9, 0xFFCBD5E1,
      ears: _Ears.antenna, eyes: _Eyes.visor, mouth: _Mouth.none),
  _Look(0xFFD9F99D, 0xFF65A30D, 0xFF9CA3AF, 0xFFD1D5DB,
      ears: _Ears.round, eyes: _Eyes.big, mouth: _Mouth.none),
  _Look(0xFFA7F3D0, 0xFF0891B2, 0xFFFDE047, 0xFFF59E0B,
      ears: _Ears.tuft, mouth: _Mouth.beak),
  _Look(0xFFFDA4AF, 0xFFBE123C, 0xFF111827, 0xFFEF4444,
      ears: _Ears.tuft, eyes: _Eyes.visor, mouth: _Mouth.none),
];

/// A little character drawn in code, so it looks the same on every platform.
class NexoAvatar extends StatelessWidget {
  const NexoAvatar({super.key, required this.index, this.size = 52});

  final int index;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '${kAvatarNames[index % kAvatarNames.length]} avatar',
        child: RepaintBoundary(
          child: CustomPaint(
            size: Size.square(size),
            painter: _AvatarPainter(index % _looks.length),
          ),
        ),
      );
}

class _AvatarPainter extends CustomPainter {
  const _AvatarPainter(this.index);

  final int index;

  @override
  void paint(Canvas canvas, Size size) {
    final look = _looks[index];
    canvas.scale(size.width / 100);
    const bounds = Rect.fromLTWH(0, 0, 100, 100);
    canvas.clipPath(Path()..addOval(bounds));
    canvas.drawRect(
      bounds,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(look.top), Color(look.bottom)],
        ).createShader(bounds),
    );

    Paint fill(int color) => Paint()..color = Color(color);
    final ink = fill(0xFF111827);
    final white = fill(0xFFFFFFFF);
    void dot(double x, double y, double r, Paint p) =>
        canvas.drawCircle(Offset(x, y), r, p);
    void oval(double x, double y, double w, double h, Paint p) => canvas
        .drawOval(Rect.fromCenter(center: Offset(x, y), width: w, height: h), p);
    void triangle(Offset a, Offset b, Offset c, Paint p) => canvas.drawPath(
          Path()..addPolygon([a, b, c], true),
          p,
        );
    Paint stroke(int color, double width) => Paint()
      ..color = Color(color)
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;

    final ear = fill(look.ear);
    switch (look.ears) {
      case _Ears.round:
        dot(25, 33, 14, ear);
        dot(75, 33, 14, ear);
      case _Ears.pointy:
        triangle(const Offset(17, 52), const Offset(22, 12),
            const Offset(48, 30), ear);
        triangle(const Offset(83, 52), const Offset(78, 12),
            const Offset(52, 30), ear);
      case _Ears.long:
        for (final x in const [36.0, 64.0]) {
          oval(x, 24, 17, 46, fill(look.head));
          oval(x, 24, 8, 32, ear);
        }
      case _Ears.antenna:
        canvas.drawLine(
            const Offset(50, 30), const Offset(50, 13), stroke(look.ear, 4));
        dot(50, 12, 6, fill(0xFFFBBF24));
      case _Ears.horns:
        triangle(const Offset(22, 44), const Offset(20, 14),
            const Offset(42, 32), ear);
        triangle(const Offset(78, 44), const Offset(80, 14),
            const Offset(58, 32), ear);
      case _Ears.tuft:
        for (final x in const [-9.0, 0.0, 9.0]) {
          canvas.drawLine(const Offset(50, 34),
              Offset(50 + x, 14 + x.abs() * .4), stroke(look.ear, 5));
        }
      case _Ears.none:
        break;
    }

    // Head.
    oval(50, 62, 70, 66, fill(look.head));
    final patch = look.patch;
    if (patch != null) oval(50, 74, 48, 38, fill(patch));

    switch (look.eyes) {
      case _Eyes.dots:
        for (final x in const [37.0, 63.0]) {
          dot(x, 57, 5.5, ink);
          dot(x + 1.8, 55, 1.8, white);
        }
      case _Eyes.big:
        for (final x in const [36.0, 64.0]) {
          dot(x, 57, 10, white);
          dot(x, 58, 6, ink);
          dot(x + 2, 55, 2.2, white);
        }
      case _Eyes.visor:
        canvas.drawRRect(
          RRect.fromRectAndRadius(
              const Rect.fromLTWH(24, 47, 52, 21), const Radius.circular(10)),
          ink,
        );
        dot(39, 57.5, 4, fill(0xFF22D3EE));
        dot(61, 57.5, 4, fill(0xFF22D3EE));
      case _Eyes.frog:
        for (final x in const [31.0, 69.0]) {
          dot(x, 36, 13, fill(look.head));
          dot(x, 36, 8, white);
          dot(x, 37, 4.5, ink);
        }
      case _Eyes.mask:
        for (final x in const [36.0, 64.0]) {
          oval(x, 58, 19, 22, ink);
          dot(x, 57, 5, white);
          dot(x, 58, 3, ink);
        }
    }

    switch (look.mouth) {
      case _Mouth.smile:
        oval(50, 68, 8, 5.5, ink);
        canvas.drawArc(const Rect.fromLTWH(41, 68, 9, 9), 0, math.pi, false,
            stroke(0xFF111827, 2.4));
        canvas.drawArc(const Rect.fromLTWH(50, 68, 9, 9), 0, math.pi, false,
            stroke(0xFF111827, 2.4));
      case _Mouth.open:
        canvas.drawArc(
            const Rect.fromLTWH(38, 62, 24, 20), 0, math.pi, true, ink);
        oval(50, 79, 11, 5, fill(0xFFF87171));
      case _Mouth.beak:
        triangle(const Offset(41, 66), const Offset(59, 66),
            const Offset(50, 78), fill(0xFFF97316));
      case _Mouth.teeth:
        canvas.drawArc(
            const Rect.fromLTWH(34, 62, 32, 22), 0, math.pi, true, ink);
        canvas.drawRect(const Rect.fromLTWH(40, 73, 7, 6), white);
        canvas.drawRect(const Rect.fromLTWH(53, 73, 7, 6), white);
      case _Mouth.none:
        break;
    }

    if (look.eyes != _Eyes.visor) {
      final blush = Paint()..color = const Color(0x55F43F5E);
      dot(25, 70, 5, blush);
      dot(75, 70, 5, blush);
    }
  }

  @override
  bool shouldRepaint(_AvatarPainter oldDelegate) => oldDelegate.index != index;
}
