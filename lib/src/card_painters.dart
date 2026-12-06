// Photo decorations (tape, thumbtack, pins) and screen-effect painters
part of '../main.dart';

// Mood switch: blackout + scanlines
// Masking tape: pastel base + diagonal stripes, with slightly serrated ends
class _WashiTapePainter extends CustomPainter {
  _WashiTapePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()..moveTo(0, 0);
    const teeth = 5;
    final dy = size.height / teeth;
    for (var i = 0; i < teeth; i++) {
      path.lineTo(i.isEven ? 2.5 : 0, dy * (i + 1));
    }
    path.lineTo(size.width, size.height);
    for (var i = teeth; i > 0; i--) {
      path.lineTo(i.isEven ? size.width : size.width - 2.5, dy * (i - 1));
    }
    path.close();
    canvas.drawShadow(path, Colors.black.withOpacity(.4), 1.5, false);
    canvas.drawPath(path, Paint()..color = color.withOpacity(.9));
    canvas.save();
    canvas.clipPath(path);
    final stripe = Paint()
      ..color = Colors.white.withOpacity(.45)
      ..strokeWidth = 3;
    for (double x = -size.height; x < size.width + size.height; x += 9) {
      canvas.drawLine(
        Offset(x, size.height),
        Offset(x + size.height, 0),
        stripe,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WashiTapePainter old) => old.color != color;
}

// Thumbtack: top-down view — base ring + domed head + glint (drawn at 22x22)
class _TackPainter extends CustomPainter {
  _TackPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 22);
    const c = Offset(11, 10);
    // shadow
    canvas.drawCircle(
      c.translate(2.2, 3.4),
      8.4,
      Paint()
        ..color = Colors.black.withOpacity(kLite ? .32 : .3)
        ..maskFilter = kLite
            ? null
            : const MaskFilter.blur(BlurStyle.normal, 1.8),
    );
    // base ring (dark edge)
    canvas.drawCircle(
      c,
      8.6,
      Paint()..color = Color.lerp(color, Colors.black, .45)!,
    );
    // domed head
    final dome = Rect.fromCircle(center: c.translate(-.3, -.5), radius: 7.4);
    canvas.drawCircle(
      c.translate(-.3, -.5),
      7.4,
      Paint()
        ..shader = RadialGradient(
          center: const Alignment(-.45, -.5),
          radius: 1.05,
          colors: [
            Color.lerp(color, Colors.white, .7)!,
            color,
            Color.lerp(color, Colors.black, .28)!,
          ],
          stops: const [0, .5, 1],
        ).createShader(dome),
    );
    // glint
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(7.6, 6.2), width: 4.2, height: 2.6),
      Paint()..color = Colors.white.withOpacity(.8),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TackPainter old) => old.color != color;
}

// Per-mood pins (drawn at 24x28, then stretched to fit)
//   manifestation: gold star / soft_life: flower / that_girl: gold clip
//   cyber_dream: neon chip / wanderlust: map location pin
class _MoodPinPainter extends CustomPainter {
  _MoodPinPainter({
    required this.mood,
    required this.c1,
    required this.c2,
    required this.seed,
  });
  final String mood;
  final Color c1, c2;
  final int seed;

  static Path _star(Offset c, double ro, double ri, {int n = 5}) {
    final p = Path();
    for (var i = 0; i < n * 2; i++) {
      final r = i.isEven ? ro : ri;
      final a = -pi / 2 + i * pi / n;
      final pt = c + Offset(cos(a) * r, sin(a) * r);
      i == 0 ? p.moveTo(pt.dx, pt.dy) : p.lineTo(pt.dx, pt.dy);
    }
    return p..close();
  }

  void _soft(
    Canvas canvas,
    Path path, {
    Offset shift = const Offset(1.5, 2.5),
    double a = .3,
  }) {
    canvas.drawPath(
      path.shift(shift),
      Paint()
        ..color = Colors.black.withOpacity(a)
        ..maskFilter = kLite
            ? null
            : const MaskFilter.blur(BlurStyle.normal, 1.4),
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 24, size.height / 28);
    switch (mood) {
      case 'manifestation':
        _paintStar(canvas);
      case 'soft_life':
        _paintFlower(canvas);
      case 'that_girl':
        _paintClip(canvas);
      case 'cyber_dream':
        _paintChip(canvas);
      default:
        _paintMapPin(canvas);
    }
    canvas.restore();
  }

  void _paintStar(Canvas canvas) {
    const c = Offset(12, 12);
    final star = _star(c, 10, 4.6);
    _soft(canvas, star);
    final rect = Rect.fromCircle(center: c, radius: 10);
    canvas.drawPath(
      star,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFFF3B0), Color(0xFFFFC93C), Color(0xFFE09A1A)],
        ).createShader(rect),
    );
    canvas.drawPath(
      star,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..strokeJoin = StrokeJoin.round
        ..color = const Color(0xFFB97A10).withOpacity(.7),
    );
    canvas.drawCircle(
      const Offset(10.2, 9.6),
      1.3,
      Paint()..color = Colors.white.withOpacity(.85),
    );
    // small glint (mood's secondary color)
    final sp = _star(const Offset(20, 4.5), 3, 1, n: 4);
    canvas.drawPath(sp, Paint()..color = Color.lerp(c2, Colors.white, .5)!);
  }

  void _paintFlower(Canvas canvas) {
    const c = Offset(12, 12);
    const petals = [Color(0xFFFFF6EA), Color(0xFFFADBC9), Color(0xFFF6C8CF)];
    final petal = petals[seed % petals.length];
    final shadow = Path();
    final tips = <Offset>[];
    for (var i = 0; i < 5; i++) {
      final a = -pi / 2 + i * 2 * pi / 5;
      final pc = c + Offset(cos(a) * 5.2, sin(a) * 5.2);
      tips.add(pc);
      shadow.addOval(Rect.fromCircle(center: pc, radius: 4.5));
    }
    _soft(canvas, shadow, shift: const Offset(1.2, 2), a: .25);
    for (final pc in tips) {
      canvas.drawCircle(pc, 4.5, Paint()..color = petal);
      canvas.drawCircle(
        pc,
        4.5,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = .5
          ..color = c1.withOpacity(.35),
      );
    }
    final core = Rect.fromCircle(center: c, radius: 3.4);
    canvas.drawCircle(
      c,
      3.4,
      Paint()
        ..shader = const RadialGradient(
          center: Alignment(-.4, -.4),
          colors: [Color(0xFFFFE3A3), Color(0xFFE8A85C), Color(0xFFC9803A)],
        ).createShader(core),
    );
    canvas.drawCircle(
      const Offset(11, 10.9),
      .9,
      Paint()..color = Colors.white.withOpacity(.8),
    );
  }

  void _paintClip(Canvas canvas) {
    canvas.translate(12, 14);
    canvas.rotate(.25);
    canvas.translate(-12, -14);
    final path = Path()
      ..moveTo(8, 23)
      ..lineTo(8, 8)
      ..arcToPoint(
        const Offset(16, 8),
        radius: const Radius.circular(4),
        clockwise: true,
      )
      ..lineTo(16, 20)
      ..arcToPoint(
        const Offset(11, 20),
        radius: const Radius.circular(2.5),
        clockwise: true,
      )
      ..lineTo(11, 11);
    canvas.drawPath(
      path.shift(const Offset(1.3, 2)),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = Colors.black.withOpacity(.25),
    );
    canvas.drawPath(
      path,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.7
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(c1, Colors.white, .55)!,
            c1,
            Color.lerp(c1, Colors.black, .3)!,
          ],
        ).createShader(const Rect.fromLTWH(7, 4, 10, 20)),
    );
  }

  void _paintChip(Canvas canvas) {
    const c = Offset(12, 12);
    // neon glow
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: c, width: 16, height: 16),
        const Radius.circular(4),
      ),
      Paint()
        ..color = c1.withOpacity(.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.2),
    );
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: c, width: 12, height: 12),
      const Radius.circular(2.4),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF12356E), Color(0xFF040E26)],
        ).createShader(body.outerRect),
    );
    canvas.drawRRect(
      body,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..color = c1,
    );
    // central core + corner pixels (secondary color)
    canvas.drawRect(
      Rect.fromCenter(center: c, width: 5, height: 5),
      Paint()..color = c1,
    );
    canvas.drawRect(
      Rect.fromCenter(center: c, width: 2, height: 2),
      Paint()..color = Colors.white.withOpacity(.9),
    );
    canvas.drawRect(
      const Rect.fromLTWH(15.4, 6, 1.8, 1.8),
      Paint()..color = c2,
    );
  }

  void _paintMapPin(Canvas canvas) {
    final pin = Path()
      ..moveTo(12, 26)
      ..cubicTo(5.2, 18.6, 5.2, 14.5, 5.2, 9.5)
      ..arcToPoint(
        const Offset(18.8, 9.5),
        radius: const Radius.circular(6.8),
        clockwise: true,
      )
      ..cubicTo(18.8, 14.5, 18.8, 18.6, 12, 26)
      ..close();
    _soft(canvas, pin);
    canvas.drawPath(
      pin,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color.lerp(c1, Colors.white, .45)!,
            c1,
            Color.lerp(c1, Colors.black, .35)!,
          ],
        ).createShader(const Rect.fromLTWH(5, 2, 14, 24)),
    );
    canvas.drawPath(
      pin,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..color = Color.lerp(c1, Colors.black, .5)!.withOpacity(.6),
    );
    canvas.drawCircle(
      const Offset(12, 9.5),
      2.9,
      Paint()..color = Colors.white.withOpacity(.95),
    );
    canvas.drawCircle(
      const Offset(12, 9.5),
      2.9,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .6
        ..color = Color.lerp(c1, Colors.black, .4)!.withOpacity(.5),
    );
    canvas.drawCircle(
      const Offset(8.8, 6.2),
      1.1,
      Paint()..color = Colors.white.withOpacity(.5),
    );
  }

  @override
  bool shouldRepaint(_MoodPinPainter old) =>
      old.mood != mood || old.c1 != c1 || old.c2 != c2 || old.seed != seed;
}

// Diagonal stripes of an empty photo slot
class _StripeTilePainter extends CustomPainter {
  final Color color;
  _StripeTilePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 7;
    final maxD = size.width + size.height;
    for (double d = 0; d < maxD; d += 14) {
      canvas.drawLine(
        Offset(d, 0),
        Offset(d - size.height, size.height),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _StripeTilePainter old) => old.color != color;
}

class MoodTransitionPainter extends CustomPainter {
  final double t; // 0 (normal) → 1 (full blackout) → 0 (back)
  final Color color;
  MoodTransitionPainter({required this.t, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0.001) return;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    // blackout (black fade)
    canvas.drawRect(
      rect,
      Paint()..color = Colors.black.withOpacity((t * 0.92).clamp(0.0, 0.92)),
    );

    // scanline sweeping quickly from top to bottom
    final scanY = t * size.height * 1.4 - size.height * 0.2;
    final scanPaint = Paint()
      ..shader = LinearGradient(
        colors: [
          color.withOpacity(0.0),
          color.withOpacity(0.55),
          color.withOpacity(0.0),
        ],
        stops: const [0.0, 0.5, 1.0],
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
      ).createShader(Rect.fromLTWH(0, scanY - 60, size.width, 120));
    canvas.drawRect(Rect.fromLTWH(0, scanY - 60, size.width, 120), scanPaint);

    // thin horizontal scanline texture (subtle)
    final linePaint = Paint()..color = color.withOpacity(0.06 * t);
    for (double y = 0; y < size.height; y += 3) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), linePaint);
    }
  }

  @override
  bool shouldRepaint(covariant MoodTransitionPainter old) =>
      old.t != t || old.color != color;
}

class _BloomPainter extends CustomPainter {
  final Color color;
  final double opacity;
  const _BloomPainter({required this.color, required this.opacity});

  @override
  void paint(Canvas canvas, Size size) {
    // soft light spreading from the top center (screen blending, so only bright areas add)
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    final paint = Paint()
      ..shader = RadialGradient(
        center: const Alignment(0, -0.88),
        radius: 0.7,
        colors: [color.withOpacity(opacity), Colors.transparent],
      ).createShader(rect)
      ..blendMode = BlendMode.screen;
    canvas.drawRect(rect, paint);
  }

  @override
  bool shouldRepaint(covariant _BloomPainter old) =>
      old.color != color || old.opacity != opacity;
}

class _StickerCurve extends Curve {
  const _StickerCurve();
  @override
  double transform(double t) {
    if (t < 0.6) {
      return Curves.easeOut.transform(t / 0.6);
    } else if (t < 0.75)
      return 1.0 + (t - 0.6) / 0.15 * 0.12;
    else if (t < 0.9)
      return 1.12 - (t - 0.75) / 0.15 * 0.16;
    else
      return 0.96 + (t - 0.9) / 0.1 * 0.04;
  }
}
