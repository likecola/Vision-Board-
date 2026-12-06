// CustomPainters that draw the torn paper and board backgrounds
part of '../main.dart';

class TornPaperPainter extends CustomPainter {
  final Color color;
  final int seed;
  final CardStyle style;
  TornPaperPainter({
    required this.color,
    required this.seed,
    required this.style,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rng = Random(seed);
    final skip = [
      CardStyle.textOnly,
      CardStyle.stamp,
      CardStyle.handwritten,
      CardStyle.neon,
      CardStyle.hologram,
      CardStyle.bubble,
      CardStyle.outline,
      CardStyle.retro,
      CardStyle.glitch,
      CardStyle.chrome,
      CardStyle.rainbow,
    ];
    if (skip.contains(style)) return;
    final paint = Paint()..color = color;
    if (style == CardStyle.lined) {
      canvas.drawRect(Rect.fromLTWH(0, 0, size.width, size.height), paint);
      canvas.drawLine(
        const Offset(28, 0),
        Offset(28, size.height),
        Paint()
          ..color = const Color(0xFFFF9999).withOpacity(0.6)
          ..strokeWidth = 1.5,
      );
      final lp = Paint()
        ..color = const Color(0xFF99BBDD).withOpacity(0.5)
        ..strokeWidth = 0.8;
      double ly = 20;
      while (ly < size.height) {
        canvas.drawLine(Offset(0, ly), Offset(size.width, ly), lp);
        ly += 18;
      }
      final tp = Paint()..color = const Color(0xFF0a0a0a);
      final top = Path();
      top.moveTo(0, 0);
      double x = 0;
      while (x < size.width) {
        x += 5 + rng.nextDouble() * 7;
        top.lineTo(x.clamp(0, size.width), rng.nextDouble() * 10);
      }
      top.lineTo(size.width, 0);
      top.close();
      canvas.drawPath(top, tp);
      final bot = Path();
      bot.moveTo(0, size.height);
      x = 0;
      while (x < size.width) {
        x += 5 + rng.nextDouble() * 7;
        bot.lineTo(x.clamp(0, size.width), size.height - rng.nextDouble() * 10);
      }
      bot.lineTo(size.width, size.height);
      bot.close();
      canvas.drawPath(bot, tp);
      return;
    }
    final r = style == CardStyle.tornMore ? 0.25 : 0.15;
    final path = Path();
    path.moveTo(0, size.height * r);
    double xp = 0;
    while (xp < size.width) {
      xp += 4 + rng.nextDouble() * (style == CardStyle.tornMore ? 6 : 8);
      path.lineTo(
        xp.clamp(0, size.width),
        size.height * 0.02 + rng.nextDouble() * size.height * r,
      );
    }
    path.lineTo(size.width, size.height * (1 - r));
    xp = size.width;
    while (xp > 0) {
      xp -= 4 + rng.nextDouble() * (style == CardStyle.tornMore ? 6 : 8);
      path.lineTo(
        xp.clamp(0, size.width),
        size.height * (1 - r * 0.3) + rng.nextDouble() * size.height * r,
      );
    }
    path.close();
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}

class BackgroundPainter extends CustomPainter {
  final BoardBackground bg;
  BackgroundPainter(this.bg);

  @override
  void paint(Canvas canvas, Size size) {
    final c1 = Color(bg.color1);
    final c2 = Color(bg.color2);
    final c3 = Color(bg.color3);
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);
    if (bg.type == BgType.solid || bg.type == BgType.image) {
      canvas.drawRect(rect, Paint()..color = c1);
      return;
    }
    if (bg.type == BgType.gradient) {
      final colors = bg.useColor3 ? [c1, c2, c3] : [c1, c2];
      final stops = bg.useColor3 ? [0.0, 0.5, 1.0] : [0.0, 1.0];
      canvas.drawRect(
        rect,
        Paint()
          ..shader = LinearGradient(
            colors: colors,
            stops: stops,
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ).createShader(rect),
      );
      return;
    }
    canvas.drawRect(rect, Paint()..color = c1);
    final pp = Paint()
      ..color = c2
      ..strokeWidth = 1.0
      ..style = PaintingStyle.stroke;
    final sp = bg.patternSize;
    if (bg.type == BgType.dots) {
      pp.style = PaintingStyle.fill;
      for (double x = sp; x < size.width; x += sp)
        for (double y = sp; y < size.height; y += sp) {
          canvas.drawCircle(Offset(x, y), 1.5, pp);
        }
      return;
    }
    if (bg.type == BgType.lines) {
      for (double y = 0; y < size.height; y += sp) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), pp);
      }
      return;
    }
    if (bg.type == BgType.grid) {
      for (double x = 0; x < size.width; x += sp) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), pp);
      }
      for (double y = 0; y < size.height; y += sp) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), pp);
      }
      return;
    }
    if (bg.type == BgType.crosshatch) {
      for (double i = -size.height; i < size.width + size.height; i += sp) {
        canvas.drawLine(Offset(i, 0), Offset(i + size.height, size.height), pp);
        canvas.drawLine(Offset(i + size.height, 0), Offset(i, size.height), pp);
      }
    }
  }

  @override
  bool shouldRepaint(covariant BackgroundPainter old) =>
      old.bg.type != bg.type ||
      old.bg.color1 != bg.color1 ||
      old.bg.color2 != bg.color2 ||
      old.bg.color3 != bg.color3 ||
      old.bg.useColor3 != bg.useColor3 ||
      old.bg.patternSize != bg.patternSize;
}
