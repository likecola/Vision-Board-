// 무드별 파티클 효과
part of '../main.dart';

// ★ 파티클 종류
// ★ HTML 원본과 동일한 파티클 타입
enum PType { star, dust, gold, glitch, bubble }

// ★ 무드별 파티클 설정 (HTML 원본과 동일)
class MoodParticleConfig {
  final PType ptype;
  final Color accent;
  final Color accent2;
  const MoodParticleConfig({
    required this.ptype,
    required this.accent,
    required this.accent2,
  });
}

// particleConfigs는 MoodTheme에서 직접 꺼냄 — 별도 map 불필요
// ptype 매핑
const moodPTypes = {
  'manifestation': PType.star,
  'soft_life': PType.dust,
  'that_girl': PType.gold,
  'cyber_dream': PType.glitch,
  'wanderlust': PType.bubble,
};

// ★ HTML 원본 Particle 구조 (픽셀 단위)
class HParticle {
  double x, y;
  double s; // star/gold: size, dust/bubble: radius
  double vy; // star/gold/bubble: vertical speed
  double vx; // dust: horizontal speed
  double ph; // phase
  double sp; // star/gold: twinkle speed
  double wob; // bubble: wobble
  double a; // bubble/dust: alpha
  double w, h, t; // glitch: width, height, ttl
  Color col; // glitch: color
  HParticle({
    this.x = 0,
    this.y = 0,
    this.s = 3,
    this.vy = 0.3,
    this.vx = 0,
    this.ph = 0,
    this.sp = 2,
    this.wob = 0.8,
    this.a = 0.2,
    this.w = 20,
    this.h = 2,
    this.t = 20,
    this.col = const Color(0xFFFFFFFF),
  });
}

// ★ 화면 전체 떠다니는 파티클 레이어 (HTML 원본 로직)
class ParticleOverlay extends StatefulWidget {
  final String mood;
  final Color accent;
  final Color accent2;
  const ParticleOverlay({
    super.key,
    required this.mood,
    required this.accent,
    required this.accent2,
  });

  @override
  State<ParticleOverlay> createState() => _ParticleOverlayState();
}

class _ParticleOverlayState extends State<ParticleOverlay>
    with SingleTickerProviderStateMixin {
  late AnimationController _ctrl;
  List<HParticle> _particles = [];
  String _builtForMood = '';
  double _w = 0, _h = 0;

  @override
  void initState() {
    super.initState();
    // HTML 원본: requestAnimationFrame 루프 → 60fps로 맞춤
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 60),
    )..repeat();
    _buildParticles(800, 500);
  }

  @override
  void didUpdateWidget(covariant ParticleOverlay old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) _buildParticles(_w, _h);
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  double _R(double a, double b) {
    final rng = Random();
    return a + rng.nextDouble() * (b - a);
  }

  void _buildParticles(double w, double h) {
    _w = w;
    _h = h;
    final ptype = moodPTypes[widget.mood] ?? PType.star;
    final List<HParticle> items = [];
    int n;
    switch (ptype) {
      case PType.star:
        n = 72;
        break;
      case PType.dust:
        n = 46;
        break;
      case PType.gold:
        n = 30;
        break;
      case PType.glitch:
        n = 58;
        break;
      case PType.bubble:
        n = 34;
        break;
    }
    if (kLite) n = (n * .35).round();
    for (int i = 0; i < n; i++) {
      switch (ptype) {
        case PType.star:
        case PType.gold:
          items.add(
            HParticle(
              x: _R(0, w),
              y: _R(0, h),
              s: _R(2, 7),
              vy: _R(.15, .6),
              ph: _R(0, 6.28),
              sp: _R(1.2, 3),
            ),
          );
          break;
        case PType.dust:
          items.add(
            HParticle(
              x: _R(0, w),
              y: _R(0, h),
              s: _R(8, 26),
              vx: _R(-.18, .18),
              vy: _R(-.14, .14),
              a: _R(.05, .16),
              ph: _R(0, 6.28),
            ),
          );
          break;
        case PType.glitch:
          items.add(
            HParticle(
              x: _R(0, w),
              y: _R(0, h),
              w: _R(3, 46),
              h: _R(1, 3),
              t: _R(6, 46),
              col: Random().nextDouble() < .5 ? widget.accent : widget.accent2,
            ),
          );
          break;
        case PType.bubble:
          items.add(
            HParticle(
              x: _R(0, w),
              y: _R(0, h),
              s: _R(4, 16),
              vy: _R(.25, .7),
              wob: _R(.4, 1.2),
              ph: _R(0, 6.28),
              a: _R(.1, .3),
            ),
          );
          break;
      }
    }
    _particles = items;
    _builtForMood = widget.mood;
  }

  @override
  Widget build(BuildContext context) {
    if (_builtForMood != widget.mood) _buildParticles(_w, _h);
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (constraints.maxWidth > 0 && constraints.maxHeight > 0) {
            if (_w != constraints.maxWidth || _h != constraints.maxHeight) {
              WidgetsBinding.instance.addPostFrameCallback((_) {
                if (mounted) {
                  _buildParticles(constraints.maxWidth, constraints.maxHeight);
                }
              });
            }
          }
          return AnimatedBuilder(
            animation: _ctrl,
            builder: (context, _) => CustomPaint(
              painter: HParticlePainter(
                particles: _particles,
                ptype: moodPTypes[widget.mood] ?? PType.star,
                accent: widget.accent,
                accent2: widget.accent2,
                w: constraints.maxWidth,
                h: constraints.maxHeight,
              ),
              size: Size.infinite,
            ),
          );
        },
      ),
    );
  }
}

// ★ HTML 원본 drawParticles 로직을 그대로 포팅
class HParticlePainter extends CustomPainter {
  final List<HParticle> particles;
  final PType ptype;
  final Color accent, accent2;
  final double w, h;

  HParticlePainter({
    required this.particles,
    required this.ptype,
    required this.accent,
    required this.accent2,
    required this.w,
    required this.h,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final time = DateTime.now().millisecondsSinceEpoch / 1000.0;
    final dt = 1.0; // 프레임당 픽셀 이동량 (HTML 원본: rAF 60fps 기준)

    for (int i = 0; i < particles.length; i++) {
      final p = particles[i];

      if (ptype == PType.star || ptype == PType.gold) {
        // HTML: p.y -= p.vy; if(p.y < -12){ p.y = h+12; p.x = random*w; }
        p.y -= p.vy * dt;
        if (p.y < -12) {
          p.y = h + 12;
          p.x = Random().nextDouble() * w;
        }

        final al = (.3 + .7 * (sin(time * p.sp + p.ph)).abs()).clamp(0.0, 1.0);

        Color fillColor;
        if (ptype == PType.gold) {
          fillColor = accent;
        } else {
          fillColor = (i % 5 == 0)
              ? accent2
              : (i % 2 == 1 ? accent : Colors.white);
        }

        canvas.save();
        final r = p.s;
        final x = p.x;
        final y = p.y;
        // 글로우
        canvas.drawCircle(
          Offset(x, y),
          r * 2,
          Paint()
            ..color = fillColor.withOpacity(al * 0.3)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, r * 1.5),
        );
        // 8각별
        final path = Path();
        path.moveTo(x, y - r);
        path.lineTo(x + r * .26, y - r * .26);
        path.lineTo(x + r, y);
        path.lineTo(x + r * .26, y + r * .26);
        path.lineTo(x, y + r);
        path.lineTo(x - r * .26, y + r * .26);
        path.lineTo(x - r, y);
        path.lineTo(x - r * .26, y - r * .26);
        path.close();
        canvas.drawPath(path, Paint()..color = fillColor.withOpacity(al));
        canvas.restore();
      } else if (ptype == PType.dust) {
        // HTML: p.x += p.vx; p.y += p.vy; wrap around
        p.x += p.vx * dt;
        p.y += p.vy * dt;
        if (p.x < -30) p.x = w + 30;
        if (p.x > w + 30) p.x = -30;
        if (p.y < -30) p.y = h + 30;
        if (p.y > h + 30) p.y = -30;

        final al = p.a * (.6 + .4 * sin(time * .5 + p.ph));
        final fillColor = i % 2 == 1 ? accent2 : accent;
        canvas.drawCircle(
          Offset(p.x, p.y),
          p.s,
          Paint()..color = fillColor.withOpacity(al.clamp(0.0, 1.0)),
        );
      } else if (ptype == PType.glitch) {
        // HTML: p.t -= 1; if(p.t<=0) regenerate
        p.t -= dt;
        if (p.t <= 0) {
          p.x = Random().nextDouble() * w;
          p.y = Random().nextDouble() * h;
          p.w = 3 + Random().nextDouble() * 46;
          p.h = 1 + Random().nextDouble() * 3;
          p.t = 6 + Random().nextDouble() * 46;
          p.col = Random().nextDouble() < .5 ? accent : accent2;
        }
        canvas.drawRect(
          Rect.fromLTWH(p.x, p.y, p.w, p.h),
          Paint()..color = p.col.withOpacity(0.55),
        );
      } else {
        // bubble
        // HTML: p.y -= p.vy; p.x += sin(time*p.wob+p.ph)*0.5;
        p.y -= p.vy * dt;
        p.x += sin(time * p.wob + p.ph) * 0.5;
        if (p.y < -p.s) {
          p.y = h + p.s;
          p.x = Random().nextDouble() * w;
        }

        canvas.drawCircle(
          Offset(p.x, p.y),
          p.s,
          Paint()
            ..color = accent.withOpacity(p.a)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.0,
        );
        // 하이라이트 (HTML: accent2 dot)
        canvas.drawCircle(
          Offset(p.x - p.s * .3, p.y - p.s * .3),
          p.s * .18,
          Paint()..color = accent2.withOpacity((p.a * 1.4).clamp(0.0, 1.0)),
        );
      }
    }
    canvas.drawColor(Colors.transparent, BlendMode.dstOver);
  }

  @override
  bool shouldRepaint(covariant HParticlePainter old) => true;
}

// particleConfigs는 LED 색상용으로만 유지
const particleConfigs = {
  'manifestation': _PInfo(color: Color(0xFFcf8bff)),
  'soft_life': _PInfo(color: Color(0xFFb06a44)),
  'that_girl': _PInfo(color: Color(0xFFcba24f)),
  'cyber_dream': _PInfo(color: Color(0xFF2fe6ff)),
  'wanderlust': _PInfo(color: Color(0xFF52d6c8)),
};

class _PInfo {
  final Color color;
  const _PInfo({required this.color});
}
