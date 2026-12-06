import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'dart:math';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;
import 'package:google_fonts/google_fonts.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'countdown.dart';
import 'diagnosis.dart';
import 'build_info.dart';
import 'diagnosis_data.dart';
import 'fonts.dart';
import 'intro.dart';
import 'web_synth.dart';

// ★ 공유 링크 해시 — Flutter 라우터가 URL을 덮어쓰기 전에 main()에서 캡처
String initialUrlHash = '';

/// 보드 로딩이 끝나면 true — 인트로의 HELLO 단계 진입 조건.
final ValueNotifier<bool> appReadyNotifier = ValueNotifier<bool>(false);


void main() {
  initialUrlHash = html.window.location.hash;
  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});
  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Vision Board',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.black),
        // 번들 폰트에 없는 한글은 Jua 전체 글꼴(내려받음)로 채운다.
        fontFamilyFallback: const [kFullJuaFamily],
      ),
      home: const IntroGate(),
    );
  }
}


/// 앱 위에 인트로를 덮어 보여주는 게이트.
/// - 공유 링크(#b=)로 들어온 방문자는 인트로 없이 바로 보드를 본다.
/// - 재방문자(intro_seen)만 SKIP(▸▸)/S 키를 쓸 수 있다.
/// - A(진단 시작)를 누르면 진단 모드를 열고 인트로를 페이드아웃한다.
class IntroGate extends StatefulWidget {
  const IntroGate({super.key});

  @override
  State<IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<IntroGate> {
  final _pageKey = GlobalKey<_VisionBoardPageState>();
  // ?intro=0 으로 인트로를 건너뛸 수 있다 (임베드/개발용)
  late bool _showIntro =
      !initialUrlHash.startsWith('#b=') &&
      Uri.base.queryParameters['intro'] != '0';
  bool _returning = false;

  @override
  void initState() {
    super.initState();
    ensureFullJua(); // 인트로에서 번들 폰트에 없는 한글이 깨지지 않도록 일찍 받아 둔다
    SharedPreferences.getInstance().then((p) {
      if (mounted) setState(() => _returning = p.getBool('intro_seen') ?? false);
    });
  }

  Future<void> _markSeen() async {
    ensureFullJua();
    final p = await SharedPreferences.getInstance();
    await p.setBool('intro_seen', true);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        VisionBoardPage(key: _pageKey),
        if (_showIntro)
          IntroOverlay(
            appReady: appReadyNotifier,
            allowSkip: _returning,
            onStarted: _markSeen,
            onStartDiagnosis: () => _pageKey.currentState?._startQuiz(),
            onFinished: () => setState(() => _showIntro = false),
          ),
      ],
    );
  }
}

class MoodTheme {
  final Color deviceBg; // shell1
  final Color deviceBg2; // shell2
  final Color deviceBorder; // shellHi
  final Color screenBorder; // bezel
  final Color accent; // accent
  final Color accent2; // accent2
  final Color accentDim;
  final Color buttonBg; // btnFace
  final Color buttonBorder; // btnEdge
  final Color buttonTop;
  final Color buttonSide;
  final Color textPrimary; // text
  final Color textSecondary; // muted
  final Color cardFrame; // cardFrame
  final Color glowColor; // glow
  final Color vigColor; // vignette

  const MoodTheme({
    required this.deviceBg,
    required this.deviceBg2,
    required this.deviceBorder,
    required this.screenBorder,
    required this.accent,
    required this.accent2,
    required this.accentDim,
    required this.buttonBg,
    required this.buttonBorder,
    required this.buttonTop,
    required this.buttonSide,
    required this.textPrimary,
    required this.textSecondary,
    required this.cardFrame,
    required this.glowColor,
    required this.vigColor,
  });
}

const moodThemes = {
  // ✨ Manifestation — 딥 퍼플/핑크, 화려하고 폭발적
  'manifestation': MoodTheme(
    deviceBg: Color(0xFF3a2566),
    deviceBg2: Color(0xFF1d1138),
    deviceBorder: Color(0xFF4e2f86),
    screenBorder: Color(0xFF0c0720),
    accent: Color(0xFFcf8bff),
    accent2: Color(0xFFff79c6),
    accentDim: Color(0xFF46298a),
    buttonBg: Color(0xFF46298a),
    buttonBorder: Color(0xFF241248),
    buttonTop: Color(0xFF5a3aa0),
    buttonSide: Color(0xFF160a30),
    textPrimary: Color(0xFFf3e8ff),
    textSecondary: Color(0xFFb79fdd),
    cardFrame: Color(0xFFece4f6),
    glowColor: Color(0x80cf8bff),
    vigColor: Color(0xA60a041e),
  ),
  // 🌿 Soft Life — 베이지/크림/테라코타
  'soft_life': MoodTheme(
    deviceBg: Color(0xFFe6d4b6),
    deviceBg2: Color(0xFFc3a87f),
    deviceBorder: Color(0xFFf1e4cd),
    screenBorder: Color(0xFF9c8059),
    accent: Color(0xFFb06a44),
    accent2: Color(0xFF7e8f5d),
    accentDim: Color(0xFFa87040),
    buttonBg: Color(0xFFd8c19c),
    buttonBorder: Color(0xFFa8865c),
    buttonTop: Color(0xFFe8d5b0),
    buttonSide: Color(0xFF8a6c42),
    textPrimary: Color(0xFF5a4733),
    textSecondary: Color(0xFF977f5e),
    cardFrame: Color(0xFFfcf7ec),
    glowColor: Color(0x73b06a44),
    vigColor: Color(0x66785f3c),
  ),
  // 💪 That Girl — 블랙/골드, 미니멀
  'that_girl': MoodTheme(
    deviceBg: Color(0xFF211e19),
    deviceBg2: Color(0xFF0c0b09),
    deviceBorder: Color(0xFF2f2a22),
    screenBorder: Color(0xFF000000),
    accent: Color(0xFFcba24f),
    accent2: Color(0xFFe7d29a),
    accentDim: Color(0xFF7a6230),
    buttonBg: Color(0xFF26221b),
    buttonBorder: Color(0xFF0c0b08),
    buttonTop: Color(0xFF322d24),
    buttonSide: Color(0xFF060504),
    textPrimary: Color(0xFFece5d6),
    textSecondary: Color(0xFF8a8270),
    cardFrame: Color(0xFF14120e),
    glowColor: Color(0x80cba24f),
    vigColor: Color(0xC8000000),
  ),
  // 🌀 Cyber Dream — 딥네이비/시안/핑크 네온
  'cyber_dream': MoodTheme(
    deviceBg: Color(0xFF0e1c3c),
    deviceBg2: Color(0xFF050a1c),
    deviceBorder: Color(0xFF1a3568),
    screenBorder: Color(0xFF01030c),
    accent: Color(0xFF2fe6ff),
    accent2: Color(0xFFff45e0),
    accentDim: Color(0xFF0a4060),
    buttonBg: Color(0xFF10254e),
    buttonBorder: Color(0xFF040a1c),
    buttonTop: Color(0xFF1a3060),
    buttonSide: Color(0xFF020610),
    textPrimary: Color(0xFFcdfbff),
    textSecondary: Color(0xFF5fa3cc),
    cardFrame: Color(0xFF06112a),
    glowColor: Color(0xBF2fe6ff),
    vigColor: Color(0xB202060f),
  ),
  // 🌍 Wanderlust — 딥틸/아쿠아
  'wanderlust': MoodTheme(
    deviceBg: Color(0xFF15414f),
    deviceBg2: Color(0xFF0a2330),
    deviceBorder: Color(0xFF1f6377),
    screenBorder: Color(0xFF06161d),
    accent: Color(0xFF52d6c8),
    accent2: Color(0xFF86bce0),
    accentDim: Color(0xFF1a5050),
    buttonBg: Color(0xFF134653),
    buttonBorder: Color(0xFF08222b),
    buttonTop: Color(0xFF1d5e6e),
    buttonSide: Color(0xFF040e14),
    textPrimary: Color(0xFFdff6f3),
    textSecondary: Color(0xFF7fb2b2),
    cardFrame: Color(0xFF08222b),
    glowColor: Color(0x8C52d6c8),
    vigColor: Color(0x99061e26),
  ),
};

enum CardStyle {
  torn,
  tornMore,
  lined,
  textOnly,
  stamp,
  handwritten,
  neon,
  hologram,
  bubble,
  outline,
  retro,
  glitch,
  chrome,
  rainbow,
}

enum BgType { solid, gradient, dots, lines, grid, crosshatch, image }

class BoardBackground {
  BgType type;
  int color1, color2, color3;
  bool useColor3;
  double patternSize;
  String? imageBase64;
  String? imageAsset;

  Uint8List? _decoded;
  String? _decodedFor;
  Uint8List? get imageBytes {
    final s = imageBase64;
    if (s == null) return null;
    if (_decodedFor != s) {
      _decoded = base64Decode(s);
      _decodedFor = s;
    }
    return _decoded;
  }

  BoardBackground({
    this.type = BgType.solid,
    this.color1 = 0xFF0a0a0a,
    this.color2 = 0xFF1a1a2e,
    this.color3 = 0xFF16213e,
    this.useColor3 = false,
    this.patternSize = 20.0,
    this.imageBase64,
    this.imageAsset,
  });

  Map<String, dynamic> toJson() => {
    'type': type.index,
    'color1': color1,
    'color2': color2,
    'color3': color3,
    'useColor3': useColor3,
    'patternSize': patternSize,
    'imageBase64': imageBase64,
    'imageAsset': imageAsset,
  };

  factory BoardBackground.fromJson(Map<String, dynamic> json) =>
      BoardBackground(
        type: BgType.values[json['type'] ?? 0],
        color1: json['color1'] ?? 0xFF0a0a0a,
        color2: json['color2'] ?? 0xFF1a1a2e,
        color3: json['color3'] ?? 0xFF16213e,
        useColor3: json['useColor3'] ?? false,
        patternSize: json['patternSize'] ?? 20.0,
        imageBase64: json['imageBase64'],
        imageAsset: json['imageAsset'],
      );
}

class BoardCard {
  String? imageUrl, imageBase64, text;
  double xRatio, yRatio, widthRatio, heightRatio, rotation;
  CardStyle style;
  int paperColor, textColor;

  /// 사진 프레임: 0 테이프, 1 마스킹테이프, 2 압정, 3 핀, 4 모서리 테이프 (모두 폴라로이드), 5 깔끔한 둥근 프레임
  int frame;

  // base64를 한 번만 풀어 같은 바이트 배열을 재사용한다. 화면이 갱신될 때마다 새로
  // 풀면 Flutter가 매번 "다른 이미지"로 보고 다시 불러서 사진이 흰색으로만 보인다.
  Uint8List? _decoded;
  String? _decodedFor;
  Uint8List? get imageBytes {
    final s = imageBase64;
    if (s == null) return null;
    if (_decodedFor != s) {
      _decoded = base64Decode(s);
      _decodedFor = s;
    }
    return _decoded;
  }

  BoardCard({
    this.imageUrl,
    this.imageBase64,
    this.text,
    required this.xRatio,
    required this.yRatio,
    required this.widthRatio,
    required this.heightRatio,
    this.rotation = 0,
    this.style = CardStyle.torn,
    this.paperColor = 0xFFF5F0E8,
    this.textColor = 0xFF1a1a1a,
    this.frame = 0,
  });

  double x(double w) => xRatio * w;
  double y(double h) => yRatio * h;
  double width(double w) => widthRatio * w;
  double height(double w) => heightRatio * w;

  Map<String, dynamic> toJson() => {
    'imageUrl': imageUrl,
    'imageBase64': imageBase64,
    'text': text,
    'xRatio': xRatio,
    'yRatio': yRatio,
    'widthRatio': widthRatio,
    'heightRatio': heightRatio,
    'rotation': rotation,
    'style': style.index,
    'paperColor': paperColor,
    'textColor': textColor,
    'frame': frame,
    'frameV': 2,
  };

  factory BoardCard.fromJson(Map<String, dynamic> json) {
    final hasRatio = json.containsKey('xRatio');
    final si = json['style'] ?? 0;
    return BoardCard(
      imageUrl: json['imageUrl'],
      imageBase64: json['imageBase64'],
      text: json['text'],
      xRatio: hasRatio ? json['xRatio'] : 0.1,
      yRatio: hasRatio ? json['yRatio'] : 0.1,
      widthRatio: hasRatio ? json['widthRatio'] : 0.12,
      heightRatio: hasRatio ? json['heightRatio'] : 0.12,
      rotation: json['rotation'] ?? 0,
      style: si < CardStyle.values.length
          ? CardStyle.values[si]
          : CardStyle.torn,
      paperColor: json['paperColor'] ?? 0xFFF5F0E8,
      textColor: json['textColor'] ?? 0xFF1a1a1a,
      // 옛 저장본(frameV 없음): 0 테이프, 1 핀, 2 깔끔 → 새 번호로 변환
      frame: json['frameV'] == 2
          ? (json['frame'] ?? 0)
          : switch (json['frame'] ?? 0) {
              1 => 2,
              2 => 5,
              _ => 0,
            },
    );
  }
}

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
        for (double y = sp; y < size.height; y += sp)
          canvas.drawCircle(Offset(x, y), 1.5, pp);
      return;
    }
    if (bg.type == BgType.lines) {
      for (double y = 0; y < size.height; y += sp)
        canvas.drawLine(Offset(0, y), Offset(size.width, y), pp);
      return;
    }
    if (bg.type == BgType.grid) {
      for (double x = 0; x < size.width; x += sp)
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), pp);
      for (double y = 0; y < size.height; y += sp)
        canvas.drawLine(Offset(0, y), Offset(size.width, y), pp);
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

// ★ 3D 버튼 위젯
class GameButton3D extends StatefulWidget {
  final String label;
  final VoidCallback onTap;
  final double width;
  final double height;
  final bool isActive;
  final MoodTheme theme;
  final double fontSize;
  final bool isVertical;
  final IconData? icon;

  const GameButton3D({
    super.key,
    required this.label,
    required this.onTap,
    this.width = 60,
    this.height = 30,
    this.isActive = false,
    required this.theme,
    this.fontSize = 8,
    this.isVertical = false,
    this.icon,
  });

  @override
  State<GameButton3D> createState() => _GameButton3DState();
}

class _GameButton3DState extends State<GameButton3D> {
  bool _pressed = false;
  static const _depth = 5.0;

  @override
  Widget build(BuildContext context) {
    final topColor = widget.isActive
        ? widget.theme.accent
        : widget.theme.buttonTop;
    final sideColor = widget.isActive
        ? widget.theme.accent.withOpacity(0.4)
        : widget.theme.buttonSide;

    Widget content;
    if (widget.isVertical && widget.icon != null) {
      // Claude Design 스타일 수직 버튼 (아이콘 위 + 라벨 아래) — 면의 정중앙에 배치
      final fg = widget.isActive
          ? widget.theme.deviceBg
          : widget.theme.textPrimary;
      final fg2 = widget.isActive
          ? widget.theme.deviceBg
          : widget.theme.textSecondary;
      content = Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(widget.icon, size: 19, color: fg),
            const SizedBox(height: 3),
            // letterSpacing은 글자 뒤에 붙으므로, 같은 만큼 앞을 띄워 시각적 중앙을 맞춘다.
            Padding(
              padding: const EdgeInsets.only(left: 0.8),
              child: Text(
                widget.label,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: fg2,
                  fontSize: widget.fontSize,
                  fontFamily: 'SpaceMono',
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.8,
                  height: 1.0,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      content = Center(
        child: Text(
          widget.label,
          style: TextStyle(
            color: widget.isActive
                ? widget.theme.deviceBg
                : widget.theme.textPrimary,
            fontSize: widget.fontSize,
            fontFamily: 'SpaceMono',
            fontWeight: FontWeight.bold,
          ),
        ),
      );
    }

    return GestureDetector(
      onTapDown: (_) => setState(() => _pressed = true),
      onTapUp: (_) {
        setState(() => _pressed = false);
        widget.onTap();
      },
      onTapCancel: () => setState(() => _pressed = false),
      child: SizedBox(
        width: widget.width,
        height: widget.height + _depth,
        child: Stack(
          children: [
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: widget.height,
                decoration: BoxDecoration(
                  color: sideColor,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: widget.theme.buttonBorder.withOpacity(0.6),
                    width: 1,
                  ),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: const Duration(milliseconds: 60),
              left: 0,
              right: 0,
              top: _pressed ? _depth : 0,
              child: Container(
                height: widget.height,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [widget.theme.deviceBorder, topColor],
                  ),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: widget.isActive
                        ? widget.theme.accent
                        : widget.theme.buttonBorder,
                    width: 1.5,
                  ),
                ),
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(7),
                        child: CustomPaint(painter: _ButtonScanlinePainter()),
                      ),
                    ),
                    content,
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ★ 콘솔 A / B 둥근 버튼 (진단 선택·취소, 보드에서는 카드 이동·해제)
class RoundPadButton extends StatefulWidget {
  const RoundPadButton({
    super.key,
    required this.label,
    required this.color,
    required this.theme,
    required this.onTap,
  });

  final String label;
  final Color color;
  final MoodTheme theme;
  final VoidCallback onTap;

  @override
  State<RoundPadButton> createState() => _RoundPadButtonState();
}

class _RoundPadButtonState extends State<RoundPadButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.color;
    final dark = Color.lerp(c, Colors.black, .45)!;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: '${widget.label} button',
          child: GestureDetector(
            onTapDown: (_) => setState(() => _down = true),
            onTapUp: (_) => setState(() => _down = false),
            onTapCancel: () => setState(() => _down = false),
            onTap: widget.onTap,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 60),
                width: 50,
                height: 50,
                transform: Matrix4.translationValues(0, _down ? 4 : 0, 0),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-.24, -.36),
                    radius: .9,
                    colors: [Color.lerp(c, Colors.white, .25)!, c],
                  ),
                  boxShadow: [
                    BoxShadow(color: dark, offset: Offset(0, _down ? 1 : 5)),
                    if (!_down)
                      const BoxShadow(
                        color: Color(0x66000000),
                        offset: Offset(0, 8),
                        blurRadius: 12,
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          widget.label,
          style: TextStyle(
            fontFamily: 'PressStart2P',
            fontSize: 9,
            color: widget.theme.textSecondary,
          ),
        ),
      ],
    );
  }
}

// ★ 작은 알약 버튼 (SELECT/START 느낌) — 콘솔 메뉴 버튼
class PadPillButton extends StatefulWidget {
  const PadPillButton({
    super.key,
    required this.label,
    required this.theme,
    required this.onTap,
  });

  final String label;
  final MoodTheme theme;
  final VoidCallback onTap;

  @override
  State<PadPillButton> createState() => _PadPillButtonState();
}

class _PadPillButtonState extends State<PadPillButton> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: widget.label,
          child: GestureDetector(
            onTapDown: (_) => setState(() => _down = true),
            onTapUp: (_) => setState(() => _down = false),
            onTapCancel: () => setState(() => _down = false),
            onTap: widget.onTap,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 60),
                width: 64,
                height: 18,
                transform: Matrix4.translationValues(0, _down ? 3 : 0, 0),
                decoration: BoxDecoration(
                  color: t.buttonTop,
                  borderRadius: BorderRadius.circular(10),
                  boxShadow: [
                    BoxShadow(color: t.buttonSide, offset: Offset(0, _down ? 0 : 3)),
                  ],
                ),
              ),
            ),
          ),
        ),
        const SizedBox(height: 7),
        Text(
          widget.label,
          style: TextStyle(
            fontFamily: 'SpaceMono',
            fontWeight: FontWeight.w700,
            fontSize: 9,
            letterSpacing: 2,
            color: t.textSecondary,
          ),
        ),
      ],
    );
  }
}

// ★ 버튼 표면용 미세 스캔라인 텍스처 (가벼운 레트로 질감)
class _ButtonScanlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withOpacity(0.08);
    for (double y = 1; y < size.height; y += 2.5) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // 상단에 살짝 밝은 하이라이트 줄 (광택 느낌)
    final highlight = Paint()..color = Colors.white.withOpacity(0.10);
    canvas.drawLine(Offset(0, 1), Offset(size.width, 1), highlight);
  }

  @override
  bool shouldRepaint(covariant _ButtonScanlinePainter old) => false;
}

// ★ 3D D-PAD 버튼
class DPadButton3D extends StatefulWidget {
  final IconData icon;
  final VoidCallback onTap;
  final MoodTheme theme;
  final double size;

  const DPadButton3D({
    super.key,
    required this.icon,
    required this.onTap,
    required this.theme,
    this.size = 32.0,
  });

  @override
  State<DPadButton3D> createState() => _DPadButton3DState();
}

class _DPadButton3DState extends State<DPadButton3D> {
  bool _pressed = false;
  Timer? _repeatTimer;
  static const _depth = 4.0;

  void _startRepeating() {
    widget.onTap();
    _repeatTimer?.cancel();
    _repeatTimer = Timer(const Duration(milliseconds: 350), () {
      _repeatTimer = Timer.periodic(
        const Duration(milliseconds: 80),
        (_) => widget.onTap(),
      );
    });
  }

  void _stopRepeating() {
    _repeatTimer?.cancel();
    _repeatTimer = null;
  }

  @override
  void dispose() {
    _repeatTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return GestureDetector(
      onTapDown: (_) {
        setState(() => _pressed = true);
        _startRepeating();
      },
      onTapUp: (_) {
        setState(() => _pressed = false);
        _stopRepeating();
      },
      onTapCancel: () {
        setState(() => _pressed = false);
        _stopRepeating();
      },
      child: SizedBox(
        width: s,
        height: s + _depth,
        child: Stack(
          children: [
            // 측면
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                height: s,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  color: widget.theme.buttonSide,
                  border: Border.all(
                    color: widget.theme.buttonBorder.withOpacity(0.5),
                  ),
                ),
              ),
            ),
            // 표면 (Claude Design: shellHi→btnFace 그라디언트)
            AnimatedPositioned(
              duration: const Duration(milliseconds: 60),
              left: 0,
              right: 0,
              top: _pressed ? _depth : 0,
              child: Container(
                height: s,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [widget.theme.deviceBorder, widget.theme.buttonBg],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: widget.theme.buttonSide,
                      offset: const Offset(0, 4),
                    ),
                  ],
                  border: Border.all(
                    color: widget.theme.buttonBorder.withOpacity(0.7),
                  ),
                ),
                child: Icon(
                  widget.icon,
                  color: widget.theme.textSecondary,
                  size: s * 0.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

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
                if (mounted)
                  _buildParticles(constraints.maxWidth, constraints.maxHeight);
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

class VisionBoardPage extends StatefulWidget {
  const VisionBoardPage({super.key});
  @override
  State<VisionBoardPage> createState() => _VisionBoardPageState();
}

class _VisionBoardPageState extends State<VisionBoardPage>
    with TickerProviderStateMixin {
  List<BoardCard> cards = [];
  BoardBackground background = BoardBackground();
  int? selectedIndex;
  int? draggingIndex; // ★ 드래그 중인 카드 (들어올리기 효과용)
  int? spawnIndex; // ★ 방금 추가된 카드 (뱉어내는 등장 효과용)
  bool isLoading = true;
  bool _animStarted = false;
  bool _isExporting = false;
  String _currentMood = 'manifestation';

  // 두 손가락 제스처(이동·확대·회전) 시작 시점의 값
  double _gW0 = 0, _gH0 = 0, _gRot0 = 0, _gCx0 = 0, _gCy0 = 0, _gDx = 0, _gDy = 0;

  // ★ DREAM OS 진단 (심리테스트) 상태
  bool _showQuiz = false;
  String? _myResultMood; // 저장된 내 진단 결과 (궁합 계산용)
  final _diagController = DiagnosisController();

  // ★ 공유 보드 뷰 상태
  bool _isSharedView = false;
  bool _sharedBannerOpen = true; // 처음엔 크게, 몇 초 뒤 작은 버튼으로 접힌다
  String? _sharedResultMood; // 공유한 사람의 진단 결과

  // 번들에 실제로 포함된 에셋 경로. 없는 이미지는 요청하지 않고 바로 타일로 그린다(404 방지).
  Set<String> _assetKeys = const {};
  bool _hasAsset(String? path) => path != null && _assetKeys.contains(path);

  // ★ 사운드는 인트로와 공유하는 WebSynth를 쓴다 (lib/web_synth.dart)
  bool get _soundOn => WebSynth.instance.enabled;

  final GlobalKey _boardKey = GlobalKey();
  late AnimationController _introController;
  late AnimationController _floatController;
  late AnimationController _neonController;
  late AnimationController _spotlightController; // ★ 스포트라이트 애니메이션
  late AnimationController _selectScaleController; // ★ 선택 카드 확대 애니메이션
  late AnimationController
  _moodTransitionController; // ★ 무드 전환 트랜지션 (카트리지 교체 느낌)
  late AnimationController _spawnController; // ★ 새 카드 뱉어내는 등장 애니메이션
  late AnimationController _savePulseController; // ★ 저장 시 화면 펄스 효과
  final List<double> _floatOffsets = [];
  static const _stickerCurve = _StickerCurve();

  MoodTheme get _theme =>
      moodThemes[_currentMood] ?? moodThemes['manifestation']!;

  double get _floatAmplitude {
    switch (_currentMood) {
      case 'manifestation':
        return 6.0;
      case 'soft_life':
        return 2.5;
      case 'that_girl':
        return 1.0;
      case 'cyber_dream':
        return 8.0;
      case 'wanderlust':
        return 5.0;
      default:
        return 4.0;
    }
  }

  double get _floatSpeedSeconds {
    switch (_currentMood) {
      case 'manifestation':
        return 2.5;
      case 'soft_life':
        return 5.0;
      case 'that_girl':
        return 4.0;
      case 'cyber_dream':
        return 1.2;
      case 'wanderlust':
        return 3.5;
      default:
        return 3.0;
    }
  }

  double get _neonIntensityBase {
    switch (_currentMood) {
      case 'manifestation':
        return 0.5;
      case 'cyber_dream':
        return 0.15;
      default:
        return 0.7;
    }
  }

  static const styleLabels = {
    CardStyle.torn: 'Torn',
    CardStyle.tornMore: 'Ripped',
    CardStyle.lined: 'Notebook',
    CardStyle.textOnly: 'Float',
    CardStyle.stamp: 'Stamp',
    CardStyle.handwritten: 'Script',
    CardStyle.neon: '⚡ Neon',
    CardStyle.hologram: '🌈 Holo',
    CardStyle.bubble: '🫧 Bubble',
    CardStyle.outline: '⬜ Outline',
    CardStyle.retro: '🎮 Retro',
    CardStyle.glitch: '👾 Glitch',
    CardStyle.chrome: '🪞 Chrome',
    CardStyle.rainbow: '🌈 Rainbow',
  };

  static const bgTypeLabels = {
    BgType.solid: 'Solid',
    BgType.gradient: 'Gradient',
    BgType.dots: 'Dots',
    BgType.lines: 'Lines',
    BgType.grid: 'Grid',
    BgType.crosshatch: 'Cross',
    BgType.image: 'Image',
  };

  static const presetPaperColors = [
    Color(0xFFF5F0E8),
    Color(0xFFE8E8E8),
    Color(0xFFF0ECD8),
    Color(0xFFEAEAEA),
    Color(0xFFF5EFD6),
    Color(0xFFF2F2F2),
    Color(0xFFEDE8D0),
    Color(0xFFFFE4E4),
    Color(0xFFE4F0FF),
    Color(0xFFE8F5E8),
    Color(0xFFFFF3CD),
    Color(0xFFEDE0FF),
  ];

  static const presetTextColors = [
    Color(0xFF1a1a1a),
    Color(0xFFFFFFFF),
    Color(0xFF8B0000),
    Color(0xFF1B3A6B),
    Color(0xFF2D5A27),
    Color(0xFF4A0E5C),
    Color(0xFFB8860B),
    Color(0xFF8B4513),
    Color(0xFF006666),
    Color(0xFF8B008B),
  ];

  static final bgPresets = [
    {
      'name': 'Black',
      'bg': BoardBackground(type: BgType.solid, color1: 0xFF0a0a0a),
    },
    {
      'name': 'Dark Blue',
      'bg': BoardBackground(
        type: BgType.gradient,
        color1: 0xFF0a0a1a,
        color2: 0xFF1a1a3e,
      ),
    },
    {
      'name': 'Midnight',
      'bg': BoardBackground(
        type: BgType.gradient,
        color1: 0xFF0d0d0d,
        color2: 0xFF1a0a2e,
        color3: 0xFF0a1a2e,
        useColor3: true,
      ),
    },
    {
      'name': 'Warm Dark',
      'bg': BoardBackground(
        type: BgType.gradient,
        color1: 0xFF1a0a00,
        color2: 0xFF2e1a0a,
      ),
    },
    {
      'name': 'Dots',
      'bg': BoardBackground(
        type: BgType.dots,
        color1: 0xFF0a0a0a,
        color2: 0xFF333333,
        patternSize: 24,
      ),
    },
    {
      'name': 'Grid',
      'bg': BoardBackground(
        type: BgType.grid,
        color1: 0xFF0a0a0a,
        color2: 0xFF1e1e1e,
        patternSize: 30,
      ),
    },
    {
      'name': 'Lines',
      'bg': BoardBackground(
        type: BgType.lines,
        color1: 0xFF0a0a0a,
        color2: 0xFF1e1e1e,
        patternSize: 28,
      ),
    },
    {
      'name': 'Cross',
      'bg': BoardBackground(
        type: BgType.crosshatch,
        color1: 0xFF0a0a0a,
        color2: 0xFF1a1a1a,
        patternSize: 20,
      ),
    },
    {
      'name': 'Forest',
      'bg': BoardBackground(
        type: BgType.gradient,
        color1: 0xFF0a1a0a,
        color2: 0xFF1a2e1a,
      ),
    },
    {
      'name': 'Rose',
      'bg': BoardBackground(
        type: BgType.gradient,
        color1: 0xFF1a0a0f,
        color2: 0xFF2e0a1a,
      ),
    },
    {
      'name': 'White',
      'bg': BoardBackground(type: BgType.solid, color1: 0xFFF5F0E8),
    },
    {
      'name': 'Cream',
      'bg': BoardBackground(
        type: BgType.dots,
        color1: 0xFFF5F0E8,
        color2: 0xFFDDD8CC,
        patternSize: 20,
      ),
    },
  ];

  static const defaultImages = [
    'imgs/Manifestation/manifestation_01.jpg',
    'imgs/Manifestation/manifestation_02.jpg',
    'imgs/Manifestation/manifestation_03.jpg',
    'imgs/Manifestation/manifestation_04.jpg',
    'imgs/Manifestation/manifestation_05.jpg',
    'imgs/Manifestation/manifestation_06.jpg',
    'imgs/Manifestation/manifestation_07.jpg',
    'imgs/Manifestation/manifestation_08.jpg',
    'imgs/Manifestation/manifestation_09.jpg',
    'imgs/Manifestation/manifestation_10.jpg',
    'imgs/Manifestation/manifestation_11.jpg',
    'imgs/Manifestation/manifestation_12.jpg',
    'imgs/Manifestation/manifestation_13.jpg',
    'imgs/Manifestation/manifestation_14.jpg',
    'imgs/Manifestation/manifestation_15.jpg',
    'imgs/Manifestation/manifestation_16.jpg',
    'imgs/Manifestation/manifestation_17.jpg',
    'imgs/Manifestation/manifestation_18.jpg',
    'imgs/Manifestation/manifestation_19.jpg',
    'imgs/Manifestation/manifestation_20.jpg',
    'imgs/Manifestation/manifestation_21.jpg',
    'imgs/Manifestation/manifestation_22.jpg',
    'imgs/Manifestation/manifestation_23.jpg',
    'imgs/Manifestation/manifestation_24.jpg',
    'imgs/Manifestation/manifestation_25.jpg',
    'imgs/Manifestation/manifestation_26.jpg',
    'imgs/Manifestation/manifestation_27.jpg',
    'imgs/Manifestation/manifestation_28.jpg',
    'imgs/Manifestation/manifestation_29.jpg',
    'imgs/Manifestation/manifestation_30.jpg',
    'imgs/Manifestation/manifestation_31.jpg',
    'imgs/Manifestation/manifestation_32.jpg',
    'imgs/Manifestation/manifestation_33.jpg',
    'imgs/Manifestation/manifestation_34.jpg',
    'imgs/Manifestation/manifestation_35.png',
  ];

  static const moodImages = {
    'soft_life': [
      'imgs/soft_life/soft_life_01.jpg',
      'imgs/soft_life/soft_life_02.jpg',
      'imgs/soft_life/soft_life_03.jpg',
      'imgs/soft_life/soft_life_04.jpg',
      'imgs/soft_life/soft_life_05.jpg',
      'imgs/soft_life/soft_life_06.jpg',
      'imgs/soft_life/soft_life_07.jpg',
      'imgs/soft_life/soft_life_08.jpg',
      'imgs/soft_life/soft_life_09.jpg',
      'imgs/soft_life/soft_life_10.jpg',
      'imgs/soft_life/soft_life_11.jpg',
      'imgs/soft_life/soft_life_12.jpg',
      'imgs/soft_life/soft_life_13.jpg',
      'imgs/soft_life/soft_life_14.jpg',
      'imgs/soft_life/soft_life_15.jpg',
      'imgs/soft_life/soft_life_16.jpg',
      'imgs/soft_life/soft_life_17.jpg',
      'imgs/soft_life/soft_life_18.jpg',
      'imgs/soft_life/soft_life_19.jpg',
      'imgs/soft_life/soft_life_20.png',
    ],
    'that_girl': [
      'imgs/That_Girl/that_girl_01.jpg',
      'imgs/That_Girl/that_girl_02.jpg',
      'imgs/That_Girl/that_girl_03.jpg',
      'imgs/That_Girl/that_girl_04.jpg',
      'imgs/That_Girl/that_girl_05.jpg',
      'imgs/That_Girl/that_girl_06.jpg',
      'imgs/That_Girl/that_girl_07.jpg',
      'imgs/That_Girl/that_girl_08.jpg',
      'imgs/That_Girl/that_girl_09.jpg',
      'imgs/That_Girl/that_girl_10.jpg',
      'imgs/That_Girl/that_girl_11.jpg',
      'imgs/That_Girl/that_girl_12.jpg',
      'imgs/That_Girl/that_girl_13.jpg',
      'imgs/That_Girl/that_girl_14.jpg',
      'imgs/That_Girl/that_girl_15.jpg',
      'imgs/That_Girl/that_girl_16.jpg',
      'imgs/That_Girl/that_girl_17.jpg',
      'imgs/That_Girl/that_girl_18.jpg',
      'imgs/That_Girl/that_girl_19.jpg',
      'imgs/That_Girl/that_girl_20.jpg',
      'imgs/That_Girl/that_girl_21.jpg',
      'imgs/That_Girl/that_girl_22.jpg',
      'imgs/That_Girl/that_girl_23.png',
    ],
    'cyber_dream': [
      'imgs/Cyber_Dream/cyber_dream_01.jpg',
      'imgs/Cyber_Dream/cyber_dream_02.jpg',
      'imgs/Cyber_Dream/cyber_dream_03.jpg',
      'imgs/Cyber_Dream/cyber_dream_04.jpg',
      'imgs/Cyber_Dream/cyber_dream_05.jpg',
      'imgs/Cyber_Dream/cyber_dream_06.jpg',
      'imgs/Cyber_Dream/cyber_dream_07.jpg',
      'imgs/Cyber_Dream/cyber_dream_08.jpg',
      'imgs/Cyber_Dream/cyber_dream_09.jpg',
      'imgs/Cyber_Dream/cyber_dream_10.jpg',
      'imgs/Cyber_Dream/cyber_dream_11.jpg',
      'imgs/Cyber_Dream/cyber_dream_12.jpg',
      'imgs/Cyber_Dream/cyber_dream_13.jpg',
      'imgs/Cyber_Dream/cyber_dream_14.jpg',
      'imgs/Cyber_Dream/cyber_dream_15.jpg',
      'imgs/Cyber_Dream/cyber_dream_16.jpg',
      'imgs/Cyber_Dream/cyber_dream_17.jpg',
      'imgs/Cyber_Dream/cyber_dream_18.jpg',
    ],
    'wanderlust': [
      'imgs/wanderlust/wanderlust_01.jpg',
      'imgs/wanderlust/wanderlust_02.jpg',
      'imgs/wanderlust/wanderlust_03.jpg',
      'imgs/wanderlust/wanderlust_04.jpg',
      'imgs/wanderlust/wanderlust_05.jpg',
      'imgs/wanderlust/wanderlust_06.jpg',
      'imgs/wanderlust/wanderlust_07.jpg',
      'imgs/wanderlust/wanderlust_08.jpg',
      'imgs/wanderlust/wanderlust_09.jpg',
      'imgs/wanderlust/wanderlust_10.jpg',
      'imgs/wanderlust/wanderlust_11.jpg',
      'imgs/wanderlust/wanderlust_12.jpg',
      'imgs/wanderlust/wanderlust_13.jpg',
      'imgs/wanderlust/wanderlust_14.jpg',
      'imgs/wanderlust/wanderlust_15.jpg',
      'imgs/wanderlust/wanderlust_16.jpg',
      'imgs/wanderlust/wanderlust_17.jpg',
      'imgs/wanderlust/wanderlust_18.jpg',
      'imgs/wanderlust/wanderlust_19.jpg',
      'imgs/wanderlust/wanderlust_20.jpg',
      'imgs/wanderlust/wanderlust_21.jpg',
      'imgs/wanderlust/wanderlust_22.jpg',
      'imgs/wanderlust/wanderlust_23.jpg',
      'imgs/wanderlust/wanderlust_24.jpg',
      'imgs/wanderlust/wanderlust_25.jpg',
      'imgs/wanderlust/wanderlust_26.jpg',
      'imgs/wanderlust/wanderlust_27.jpg',
      'imgs/wanderlust/wanderlust_28.jpg',
      'imgs/wanderlust/wanderlust_29.jpg',
    ],
  };

  static const moodTextSets = {
    'manifestation': [
      ('BOSS ERA', CardStyle.neon, 0xFFF5F0E8, 0xFFFF6EC7),
      ('MAKE IT HAPPEN', CardStyle.hologram, 0xFFF5F0E8, 0xFFFFFFFF),
      ('MAIN CHARACTER', CardStyle.bubble, 0xFFF0ECD8, 0xFFFFFFFF),
      ('BIG MOVES ONLY', CardStyle.glitch, 0xFFEAEAEA, 0xFFFFFFFF),
      ('LEVEL UP', CardStyle.retro, 0xFFF5EFD6, 0xFFFFD700),
      (
        "i'm in love\nwith my future.",
        CardStyle.handwritten,
        0xFFF5F0E8,
        0xFFFFFFFF,
      ),
      ('SHE WINS.', CardStyle.chrome, 0xFFEDE8D0, 0xFFFFFFFF),
      ('DREAM BIG', CardStyle.rainbow, 0xFFF5F0E8, 0xFFFFFFFF),
    ],
    'soft_life': [
      (
        'slow down,\nit\'s okay.',
        CardStyle.handwritten,
        0xFFF7EFE5,
        0xFF3D2314,
      ),
      ('rest is\nproductive.', CardStyle.torn, 0xFFF0E4D0, 0xFF3D2314),
      ('joy is enough.', CardStyle.lined, 0xFFF7EFE5, 0xFF3D2314),
      ('nourish &\nflourish.', CardStyle.handwritten, 0xFFEDE0D0, 0xFF3D2314),
      ('SELF CARE\nFIRST', CardStyle.stamp, 0xFFD4956A, 0xFFF7EFE5),
      (
        'peace over\neverything.',
        CardStyle.handwritten,
        0xFFF7EFE5,
        0xFF3D2314,
      ),
      ('HEALING ERA', CardStyle.textOnly, 0xFFF7EFE5, 0xFFD4956A),
      ('choose gentle.', CardStyle.tornMore, 0xFFEDE0D0, 0xFF3D2314),
    ],
    'that_girl': [
      ('05:30', CardStyle.stamp, 0xFF080808, 0xFFC8A97E),
      ('DISCIPLINE', CardStyle.outline, 0xFF080808, 0xFFFFFFFF),
      ('HUSTLE', CardStyle.chrome, 0xFF080808, 0xFFFFFFFF),
      ('DEBT FREE', CardStyle.textOnly, 0xFF080808, 0xFFFFFFFF),
      ('I AM THAT GIRL', CardStyle.stamp, 0xFF080808, 0xFFC8A97E),
      ('FINANCIALLY\nFREE', CardStyle.outline, 0xFF080808, 0xFFFFFFFF),
      ('show up\nevery day.', CardStyle.torn, 0xFF222222, 0xFFFFFFFF),
      (
        'discipline\nis self love.',
        CardStyle.handwritten,
        0xFF111111,
        0xFFFFFFFF,
      ),
    ],
    'cyber_dream': [
      ('NO ONE CAN\nSAVE YOU\nBUT ME', CardStyle.neon, 0xFF0d0520, 0xFFFF2D9E),
      ('ENTER\nTHE VOID', CardStyle.glitch, 0xFF0d0520, 0xFF00F5FF),
      ('GLITCH\nTHE SYSTEM', CardStyle.bubble, 0xFF0d0520, 0xFFE8B4FF),
      ('UNPLUG.\nRESET.', CardStyle.neon, 0xFF0d0520, 0xFFFF2D9E),
      ('BEYOND\nLIMITS', CardStyle.glitch, 0xFF0d0520, 0xFF00F5FF),
      ('DREAM IN\nPIXELS', CardStyle.hologram, 0xFF0d0520, 0xFFE8B4FF),
      ('LIVE IN NEON', CardStyle.neon, 0xFF0d0520, 0xFFFF2D9E),
      ('CTRL+ALT\n+MANIFEST', CardStyle.outline, 0xFF0d0520, 0xFF00F5FF),
    ],
    'wanderlust': [
      ('to travel\nis to live.', CardStyle.retro, 0xFF0E2A3A, 0xFF6BAED6),
      ('FLOW', CardStyle.torn, 0xFF1A3D5C, 0xFFE8F4FD),
      ('just start.', CardStyle.textOnly, 0xFF0E2A3A, 0xFFE8F4FD),
      ('DREAM BIG,\nWORK HARD', CardStyle.outline, 0xFF0E2A3A, 0xFF6BAED6),
      ('2026', CardStyle.stamp, 0xFF1A3D5C, 0xFFC8A97E),
      ('learn · grow\n· explore', CardStyle.retro, 0xFF0E2A3A, 0xFF6BAED6),
      ('the world\nis yours.', CardStyle.handwritten, 0xFF1A3D5C, 0xFFE8F4FD),
      ('NO LIMITS', CardStyle.torn, 0xFF0E2A3A, 0xFFE8F4FD),
    ],
  };

  static final moodBackgrounds = {
    // Claude Design 팔레트 기반 — radial gradient 스타일
    'manifestation': BoardBackground(
      type: BgType.gradient,
      color1: 0xFF271447,
      color2: 0xFF0c0718,
      color3: 0xFF150a30,
      useColor3: true,
    ),
    'soft_life': BoardBackground(
      type: BgType.gradient,
      color1: 0xFFcdb796,
      color2: 0xFF8f7a5c,
      color3: 0xFFead7b8,
      useColor3: true,
    ),
    'that_girl': BoardBackground(
      type: BgType.gradient,
      color1: 0xFF1a1814,
      color2: 0xFF050504,
      color3: 0xFF100e0b,
      useColor3: true,
    ),
    'cyber_dream': BoardBackground(
      type: BgType.gradient,
      color1: 0xFF0c1a3a,
      color2: 0xFF02040d,
      color3: 0xFF061336,
      useColor3: true,
    ),
    'wanderlust': BoardBackground(
      type: BgType.gradient,
      color1: 0xFF103440,
      color2: 0xFF04161d,
      color3: 0xFF134552,
      useColor3: true,
    ),
  };

  static const moodBgImages = {
    'manifestation': [
      'background/Manifestation/bg_manifestation_01.jpg',
      'background/Manifestation/bg_manifestation_02.png',
    ],
    'soft_life': [
      'background/soft_life/bg_soft_life_01.jpg',
      'background/soft_life/bg_soft_life_02.jpg',
      'background/soft_life/bg_soft_life_03.jpg',
      'background/soft_life/bg_soft_life_04.jpg',
      'background/soft_life/bg_soft_life_05.jpg',
    ],
    'that_girl': [
      'background/That_Girl/bg_that_girl_01.jpg',
      'background/That_Girl/bg_that_girl_02.jpg',
      'background/That_Girl/bg_that_girl_03.jpg',
      'background/That_Girl/bg_that_girl_04.jpg',
    ],
    'cyber_dream': [
      'background/Cyber_Dream/bg_cyber_dream_01.jpg',
      'background/Cyber_Dream/bg_cyber_dream_02.jpg',
      'background/Cyber_Dream/bg_cyber_dream_03.jpg',
      'background/Cyber_Dream/bg_cyber_dream_04.jpg',
      'background/Cyber_Dream/bg_cyber_dream_05.jpg',
      'background/Cyber_Dream/bg_cyber_dream_06.jpg',
      'background/Cyber_Dream/bg_cyber_dream_07.png',
    ],
    'wanderlust': [
      'background/wanderlust/bg_wanderlust_01.jpg',
      'background/wanderlust/bg_wanderlust_02.jpg',
      'background/wanderlust/bg_wanderlust_03.jpg',
      'background/wanderlust/bg_wanderlust_04.jpg',
      'background/wanderlust/bg_wanderlust_05.jpg',
      'background/wanderlust/bg_wanderlust_06.jpg',
    ],
  };

  // 무드 버튼 이름 — 한 눈에 어떤 느낌인지 알 수 있는 이름으로
  static Map<String, String> get moodLabels => {
    'manifestation': '✨ ${tr('개척자', 'PIONEER')}',
    'soft_life': '🌿 ${tr('관찰자', 'OBSERVER')}',
    'that_girl': '💪 ${tr('실천가', 'DOER')}',
    'cyber_dream': '🔮 ${tr('창작자', 'MAKER')}',
    'wanderlust': '🌍 ${tr('탐험가', 'EXPLORER')}',
  };

  Future<void> _onLangChanged() async {
    if (mounted) setState(() {});
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('lang', appLang.value);
  }

  @override
  void initState() {
    super.initState();
    appLang.addListener(_onLangChanged);
    AssetManifest.loadFromAssetBundle(rootBundle).then((m) {
      if (mounted) setState(() => _assetKeys = m.listAssets().toSet());
    });
    _introController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2200),
    );
    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    );
    _neonController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1500),
    );
    if (kLite) {
      // 가벼운 모드: 계속 움직이는 효과를 멈추고 정지 상태로 둔다.
      _floatController.value = .5;
      _neonController.value = .6;
    } else {
      _floatController.repeat(reverse: true);
      _neonController.repeat(reverse: true);
    }
    _spotlightController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 250),
    );
    _selectScaleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _moodTransitionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _spawnController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 500),
    );
    _savePulseController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    );
    _loadBoard();
  }

  @override
  void dispose() {
    appLang.removeListener(_onLangChanged);
    _introController.dispose();
    _floatController.dispose();
    _neonController.dispose();
    _spotlightController.dispose();
    _selectScaleController.dispose();
    _moodTransitionController.dispose();
    _spawnController.dispose();
    _savePulseController.dispose();
    super.dispose();
  }

  void _updateFloatSpeed() {
    if (kLite) return;
    final duration = Duration(
      milliseconds: (_floatSpeedSeconds * 1000).round(),
    );
    _floatController.stop();
    _floatController.duration = duration;
    _floatController.repeat(reverse: true);
  }

  void _initFloatOffsets() {
    final rng = Random(42);
    _floatOffsets.clear();
    for (int i = 0; i < cards.length; i++)
      _floatOffsets.add(rng.nextDouble() * pi * 2);
  }

  void _startIntroAnimation() {
    if (_animStarted) return;
    _animStarted = true;
    _introController.reset();
    _introController.forward();
  }

  void _selectCard(int? index) {
    setState(() => selectedIndex = index);
    if (index != null) {
      _pickBlip(true);
      _spotlightController.forward(from: 0);
      _selectScaleController.forward(from: 0);
    } else {
      _spotlightController.reverse();
      _selectScaleController.reverse();
    }
  }

  // ★ 새 카드 추가 시 "뱉어내는" 등장 애니메이션 트리거
  void _triggerSpawnAnimation(int index) {
    setState(() => spawnIndex = index);
    _spawnController.forward(from: 0).then((_) {
      if (mounted) setState(() => spawnIndex = null);
    });
  }

  // ★ D-PAD로 카드 이동
  void _moveSelectedCard(double dx, double dy) {
    if (_showQuiz) {
      _diagController.press(
        dx < 0
            ? DiagKey.left
            : dx > 0
            ? DiagKey.right
            : dy < 0
            ? DiagKey.up
            : DiagKey.down,
      );
      return;
    }
    if (selectedIndex == null || selectedIndex! >= cards.length) return;
    _dpadBlip();
    setState(() {
      final card = cards[selectedIndex!];
      card.xRatio = (card.xRatio + dx).clamp(0.0, 1.0);
      card.yRatio = (card.yRatio + dy).clamp(0.0, 1.0);
    });
    _scheduleSave();
  }

  Timer? _saveDebounce;
  void _scheduleSave() {
    _saveDebounce?.cancel();
    _saveDebounce = Timer(const Duration(milliseconds: 400), _saveBoard);
  }

  Future<void> _loadBoard() async {
    final prefs = await SharedPreferences.getInstance();
    _myResultMood = prefs.getString('quiz_result');
    _quizDone = prefs.getBool('quiz_done') ?? false;
    final savedLang = prefs.getString('lang');
    if (savedLang == 'en' || savedLang == 'ko') appLang.value = savedLang!;

    // ★ 공유 링크(#b=)로 들어온 경우 — 공유된 보드를 우선 표시
    if (_loadFromHash()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) _startIntroAnimation();
        });
      });
      return;
    }

    final savedBg = prefs.getString('board_background');
    if (savedBg != null)
      background = BoardBackground.fromJson(jsonDecode(savedBg));
    // ★ 무드(콘솔 스킨)도 보드와 함께 복원
    final savedMood = prefs.getString('current_mood');
    if (savedMood != null && moodThemes.containsKey(savedMood))
      _currentMood = savedMood;
    final saved = prefs.getString('board_cards');
    if (saved != null) {
      final List<dynamic> jsonList = jsonDecode(saved);
      setState(() {
        cards = jsonList.map((e) => BoardCard.fromJson(e)).toList();
        isLoading = false;
      });
      _initFloatOffsets();
      _updateFloatSpeed();
    } else {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _generateDefaultBoard();
        setState(() => isLoading = false);
        _initFloatOffsets();
      });
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      Future.delayed(const Duration(milliseconds: 100), () {
        if (mounted) _startIntroAnimation();
      });
    });
  }

  Future<void> _saveBoard() async {
    // 공유 링크 열람 중에는 방문자의 보드를 덮어쓰지 않음
    if (_isSharedView) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'board_cards',
      jsonEncode(cards.map((c) => c.toJson()).toList()),
    );
    await prefs.setString('board_background', jsonEncode(background.toJson()));
    await prefs.setString('current_mood', _currentMood);
  }

  void _notify(String msg, {bool error = false, int seconds = 3}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: TextStyle(
            color: error ? Colors.white : _theme.accent,
            fontFamily: 'Jua',
            fontFamilyFallback: const [kFullJuaFamily],
            fontSize: 14,
          ),
        ),
        duration: Duration(seconds: seconds),
        backgroundColor: error ? Colors.red : _theme.deviceBg,
      ),
    );
  }

  /// PNG 바이트에서 가로×세로를 읽는다.
  String _pngSize(Uint8List b) {
    if (b.length < 24) return '';
    final bd = ByteData.sublistView(b);
    return '${bd.getUint32(16)}×${bd.getUint32(20)}';
  }

  /// 저장 전에 실제 이미지를 보여 주는 미리보기. 저장하기 / 공유하기를 여기서 고른다.
  Future<void> _showImagePreview({
    required Uint8List bytes,
    required String filename,
    required String title,
    required String spec,
  }) {
    final t = _theme;
    final maxH = min(MediaQuery.of(context).size.height * 0.6, 560.0);
    return showDialog<void>(
      context: context,
      builder: (ctx) => Dialog(
        backgroundColor: t.deviceBg2,
        insetPadding: const EdgeInsets.all(14),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(title, style: TextStyle(fontFamily: 'Jua', fontFamilyFallback: const [kFullJuaFamily], fontSize: 17, color: t.textPrimary)),
              const SizedBox(height: 2),
              Text(spec, textAlign: TextAlign.center, style: TextStyle(fontFamily: 'Jua', fontFamilyFallback: const [kFullJuaFamily], fontSize: 12, color: t.textSecondary)),
              const SizedBox(height: 10),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: maxH),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: Image.memory(bytes, fit: BoxFit.contain),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 6,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: Text(tr('닫기', 'Close'), style: TextStyle(fontFamily: 'Jua', color: t.textSecondary)),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(side: BorderSide(color: t.accent)),
                    onPressed: () {
                      _downloadBytes(bytes, filename);
                      _notify(tr('저장했어요 ✨', 'Saved ✨'));
                    },
                    child: Text(tr('저장하기', 'Save'), style: TextStyle(fontFamily: 'Jua', fontFamilyFallback: const [kFullJuaFamily], color: t.accent)),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(backgroundColor: t.accent, foregroundColor: t.deviceBg),
                    onPressed: () => _deliverFile(bytes, filename, 'image/png'),
                    child: Text(tr('공유하기', 'Share'), style: const TextStyle(fontFamily: 'Jua', fontFamilyFallback: [kFullJuaFamily])),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                tr('저장하기: 이 기기에 파일로 저장해요\n공유하기: 인스타·카톡 등으로 바로 보내요 (공유가 안 되는 기기에선 저장돼요)',
                    'Save: keeps the file on this device\nShare: sends it to Instagram, chat apps and more (saves instead if sharing is unavailable)'),
                textAlign: TextAlign.center,
                style: TextStyle(fontFamily: 'Jua', fontFamilyFallback: const [kFullJuaFamily], fontSize: 11.5, height: 1.45, color: t.textSecondary),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 움직이는 스토리 미리보기 — 화면 위에 영상 플레이어 + 버튼을 띄운다.
  void _showVideoPreview(Uint8List bytes, String type, String ext) {
    final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes], type));
    final accent = _cssHex(_theme.accent);
    final dark = _cssHex(_theme.deviceBg);
    final overlay = html.DivElement()
      ..style.cssText =
          'position:fixed;left:0;top:0;right:0;bottom:0;z-index:2147483000;background:rgba(0,0,0,.88);display:flex;flex-direction:column;align-items:center;justify-content:center;gap:12px;padding:16px;box-sizing:border-box;font-family:Jua,sans-serif;';
    final title = html.DivElement()
      ..text = tr('움직이는 스토리 미리보기 · 720×1280 (세로 9:16) · 5초', 'Animated story preview · 720×1280 (vertical 9:16) · 5 s')
      ..style.cssText = 'color:#fff;font-size:14px;text-align:center;';
    final video = html.VideoElement()
      ..src = url
      ..autoplay = true
      ..loop = true
      ..muted = true
      ..controls = true
      ..setAttribute('playsinline', '')
      ..style.cssText = 'max-width:100%;max-height:68vh;border-radius:14px;background:#000;';
    void close() {
      overlay.remove();
      html.Url.revokeObjectUrl(url);
    }

    html.ButtonElement btn(String label, String bg, String fg, void Function() onTap) {
      final b = html.ButtonElement()
        ..text = label
        ..style.cssText =
            'border:0;border-radius:22px;padding:10px 18px;font-size:15px;font-family:inherit;background:$bg;color:$fg;cursor:pointer;';
      b.onClick.listen((_) => onTap());
      return b;
    }

    final row = html.DivElement()..style.cssText = 'display:flex;gap:10px;flex-wrap:wrap;justify-content:center;';
    row.children.addAll([
      btn(tr('닫기', 'Close'), '#444', '#fff', close),
      btn(tr('저장하기', 'Save'), '#fff', '#111', () => _downloadBytes(bytes, 'vision_board_story.$ext')),
      btn(tr('공유하기', 'Share'), accent, dark, () => _deliverFile(bytes, 'vision_board_story.$ext', type)),
    ]);
    final note = html.DivElement()
      ..text = tr('저장하기: 이 기기에 저장 · 공유하기: 인스타·카톡 등으로 바로 보내기 (안 되는 기기에선 저장돼요)',
          'Save: keep on this device · Share: send to Instagram, chat apps… (saves instead if unavailable)')
      ..style.cssText = 'color:#bbb;font-size:12px;text-align:center;max-width:420px;line-height:1.45;';
    overlay.children.addAll([title, video, row, note]);
    html.document.body!.append(overlay);
  }

  /// 보드를 선명하게 캡처한다. 폰처럼 작은 화면에서도 가로 [targetW]px 이상이 되도록 배율을 올린다.
  Future<ui.Image?> _captureBoard(double targetW) async {
    _selectCard(null);
    // 저장 이미지에서 사진이 잘리지 않도록, 보드 밖으로 삐져나간 카드를 먼저 안쪽으로 맞춘다.
    if (_fitCardsInside()) _saveBoard();
    await Future.delayed(const Duration(milliseconds: 200));
    final boundary =
        _boardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return null;
    final ratio = (targetW / boundary.size.width).clamp(2.0, 5.0).toDouble();
    return boundary.toImage(pixelRatio: ratio);
  }

  Future<Uint8List?> _renderBoardPng() => _composeShareImage(story: false);

  Future<void> _exportAsPng() async {
    setState(() => _isExporting = true);
    try {
      final bytes = await _renderBoardPng();
      if (bytes == null) return;
      if (!mounted) return;
      setState(() => _isExporting = false); // 미리보기가 떠 있는 동안은 저장 중 표시를 끈다
      await _showImagePreview(
        bytes: bytes,
        filename: 'vision_board.png',
        title: tr('보드 이미지 미리보기', 'Board image preview'),
        spec: tr('${_pngSize(bytes)} · 고화질 PNG', '${_pngSize(bytes)} · high-res PNG'),
      );
    } catch (e) {
      _notify('Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  /// 기기의 공유 시트(인스타 스토리·카톡 등)로 파일을 보낸다.
  /// 지원하지 않거나 실패하면 파일로 저장한다. 사용자가 공유를 취소하면 아무것도 하지 않는다.
  Future<void> _deliverFile(Uint8List bytes, String filename, String mime) async {
    try {
      final file = html.File([bytes], filename, {'type': mime});
      await html.window.navigator.share({
        'files': [file],
        'title': tr('나의 2027 비전보드', 'My 2027 vision board'),
      });
      return;
    } catch (e) {
      if (e.toString().contains('AbortError')) return; // 사용자가 취소
    }
    _downloadBytes(bytes, filename);
    _notify(
      tr(
        '이미지를 저장했어요. 저장한 파일을 스토리에 올려 주세요 📲',
        'Saved. Upload the saved file to your story 📲',
      ),
      seconds: 4,
    );
  }

  void _downloadBytes(Uint8List bytes, String filename) {
    final blob = html.Blob([bytes]);
    final url = html.Url.createObjectUrlFromBlob(blob);
    html.AnchorElement(href: url)
      ..setAttribute('download', filename)
      ..click();
    html.Url.revokeObjectUrl(url);
  }

  // ─────────────────────────────────────────────
  // ★ 사운드 — 공용 WebSynth로 위임 (브라우저 autoplay 정책상 첫 클릭 후부터 소리남)
  // ─────────────────────────────────────────────
  void _buttonBlip() => WebSynth.instance.buttonBlip();
  void _dpadBlip() => WebSynth.instance.dpadBlip();
  void _pickBlip(bool on) => WebSynth.instance.pickBlip(on);
  void _moodChime(String key) => WebSynth.instance.moodChime(key);

  // ─────────────────────────────────────────────
  // ★ 스토리 export — 보드 캡처를 1080×1920 세로 프레임에 합성
  // 인스타 스토리 공유용
  // ─────────────────────────────────────────────
  Future<Uint8List?> _renderStoryPng() => _composeShareImage(story: true);

  // ─────────────────────────────────────────────
  // ★ 내보내기 이미지 — 무드마다 다른 글꼴·배경·테두리
  // 구성: 머리말(2027 · VISION BOARD · D-day) → 큰 보드 → 무드 설명(이름·유형·설명·해시태그)
  // ─────────────────────────────────────────────
  _ExportStyle _exportStyleFor(String mood) {
    TextStyle fb(TextStyle s) => s.copyWith(fontFamilyFallback: const [kFullJuaFamily]);
    switch (mood) {
      case 'manifestation': // 개척자 — 굵은 세리프 + 금빛 이중 테두리
        return _ExportStyle(
          latin: (s, c, sh) => fb(GoogleFonts.playfairDisplay(fontSize: s, color: c, fontWeight: FontWeight.w900, shadows: sh)),
          ko: (s, c, w) => fb(GoogleFonts.blackHanSans(fontSize: s, color: c)),
          latinSpacing: 0.05,
          frame: 0,
          bg: 0,
        );
      case 'soft_life': // 관찰자 — 가는 이탤릭 세리프 + 은은한 보케
        return _ExportStyle(
          latin: (s, c, sh) => fb(GoogleFonts.cormorantGaramond(fontSize: s, color: c, fontWeight: FontWeight.w600, fontStyle: FontStyle.italic, shadows: sh)),
          ko: (s, c, w) => fb(GoogleFonts.gowunBatang(fontSize: s, color: c, fontWeight: (w != null && w.index >= FontWeight.w700.index) ? FontWeight.w700 : FontWeight.w400)),
          latinSpacing: 0.04,
          frame: 1,
          bg: 1,
        );
      case 'that_girl': // 실천가 — 좁고 굵은 산세리프 + 격자·각진 테두리
        return _ExportStyle(
          latin: (s, c, sh) => fb(GoogleFonts.bebasNeue(fontSize: s * 1.15, color: c, shadows: sh)),
          ko: (s, c, w) => fb(GoogleFonts.doHyeon(fontSize: s, color: c)),
          latinSpacing: 0.12,
          frame: 2,
          bg: 2,
        );
      case 'wanderlust': // 탐험가 — 타자기체 + 손글씨 + 여행 경로·점선 테두리
        return _ExportStyle(
          latin: (s, c, sh) => fb(GoogleFonts.specialElite(fontSize: s * 0.95, color: c, shadows: sh)),
          ko: (s, c, w) => fb(GoogleFonts.nanumPenScript(fontSize: s < 50 ? s * 1.5 : s * 1.2, color: c)),
          latinSpacing: 0.05,
          frame: 4,
          bg: 4,
        );
      default: // 창작자(cyber_dream) — 픽셀 글꼴 + 네온
        return _ExportStyle(
          latin: (s, c, sh) => fb(TextStyle(fontFamily: 'PressStart2P', fontSize: s * 0.9, color: c, shadows: sh)),
          ko: (s, c, w) => fb(GoogleFonts.dotGothic16(fontSize: s, color: c)),
          latinSpacing: 0.12,
          frame: 3,
          bg: 3,
        );
    }
  }

  void _sparkle(Canvas c, Offset o, double r, Paint p) {
    final path = Path()
      ..moveTo(o.dx, o.dy - r)
      ..lineTo(o.dx + r * .2, o.dy - r * .2)
      ..lineTo(o.dx + r, o.dy)
      ..lineTo(o.dx + r * .2, o.dy + r * .2)
      ..lineTo(o.dx, o.dy + r)
      ..lineTo(o.dx - r * .2, o.dy + r * .2)
      ..lineTo(o.dx - r, o.dy)
      ..lineTo(o.dx - r * .2, o.dy - r * .2)
      ..close();
    c.drawPath(path, p);
  }

  void _dashPath(Canvas c, Path path, Paint p, double dash, double gap) {
    for (final m in path.computeMetrics()) {
      var d = 0.0;
      while (d < m.length) {
        c.drawPath(m.extractPath(d, min(d + dash, m.length)), p);
        d += dash + gap;
      }
    }
  }

  // 움직이는 스토리 영상이 보드 영역을 알 수 있게, 가장 최근에 그린 보드 위치(1080 기준)를 기억한다.
  Rect _storyBoardRect = Rect.zero;
  double _storyBoardRadius = 0;

  /// [forVideo] 가 true 면 보드 그림 없이 "틀"만 그린다 (보드와 움직이는 효과는 영상에서 프레임마다 얹는다).
  Future<Uint8List?> _composeShareImage({required bool story, bool forVideo = false}) async {
    final st = _exportStyleFor(_currentMood);
    // 처음 쓰는 글꼴은 내려받아야 하므로 미리 요청하고 기다린다 (실패하면 기본 글꼴로 그린다)
    st.latin(10, Colors.white, null);
    st.ko(10, Colors.white, null);
    await ensureFullJuaLoaded();
    try {
      await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 12));
    } catch (_) {}

    final sc = story ? 1.0 : 1.5; // 보드 이미지는 1.5배 고해상도
    final ui.Image? board = forVideo ? null : await _captureBoard(story ? 1400 : 1020 * sc);
    if (!forVideo && board == null) return null;
    if (forVideo && (_boardW <= 0 || _boardH <= 0)) return null;
    final t = _theme;
    final dm = diagMoods[_currentMood];
    const w = 1080.0;
    final aspect = board != null ? board.width / board.height : _boardW / _boardH;

    TextStyle spaced(TextStyle s, double size) => s.copyWith(letterSpacing: size * st.latinSpacing);
    TextPainter tp(String text, TextStyle style, {double maxW = 920, double height = 1.2}) {
      return TextPainter(
        text: TextSpan(text: text, style: style.copyWith(height: height)),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: maxW);
    }

    final days = DateTime(2027, 1, 1).difference(DateTime.now()).inDays;
    final glow = [Shadow(color: t.glowColor, blurRadius: 36)];
    final dayText = days >= 0 ? tr('2027년까지  D-$days', '2027 in  D-$days') : tr('2027, 시작!', '2027 is here');

    // 글자 크기 배율 k 로 머리말·설명 문구를 다시 만들 수 있게 한다.
    late TextPainter p2027, pVB, pDay;
    TextPainter? pLabel, pTitle, pTag, pDesc, pTags;
    var headH = 0.0, blockH = 0.0;
    void build(double k) {
      p2027 = tp('2027', spaced(st.latin(112 * k, t.accent, st.frame == 1 ? null : glow), 112 * k), maxW: 1000);
      pVB = tp('VISION BOARD', spaced(st.latin(42 * k, t.textPrimary, null), 42 * k), maxW: 1000);
      pDay = tp(dayText, st.ko(28 * k, t.textSecondary, null));
      headH = p2027.height + 2 * k + pVB.height + 10 * k + pDay.height;
      if (dm != null) {
        pLabel = tp(tr('나의 2027 무드', 'MY 2027 MOOD'), st.ko(26 * k, t.textSecondary, null));
        pTitle = tp(dm.title, st.ko(84 * k, t.accent, FontWeight.w700).copyWith(shadows: st.frame == 1 ? null : glow));
        pTag = tp(dm.tag, st.ko(31 * k, t.textPrimary, FontWeight.w700));
        pDesc = tp(dm.desc, st.ko(30 * k, t.textPrimary.withOpacity(.88), null), height: 1.4);
        pTags = tp(
        dm.keywords.join('   '),
        st.ko(30 * k, st.frame == 1 ? Color.lerp(t.accent, t.textPrimary, 0.72)! : t.accent, FontWeight.w700).copyWith(
          shadows: st.frame == 1
              ? [Shadow(color: t.deviceBg2.withOpacity(0.95), blurRadius: 10), Shadow(color: t.deviceBg2.withOpacity(0.9), blurRadius: 3)]
              : null,
        ),
      );
        blockH = pLabel!.height + 8 * k + pTitle!.height + 28 * k + pTag!.height + 12 * k + pDesc!.height + 14 * k + pTags!.height;
      }
    }

    const margin = 56.0;
    var k = 1.0;
    build(k);
    double fixedAt() => headH + 46 * k + (dm == null ? 0 : 34 * k + blockH);
    double imgW = 1020, imgH = imgW / aspect, canvasH, top, spare = 0;
    if (story) {
      canvasH = 1920;
      final avail = canvasH - margin * 2;
      if (imgH + fixedAt() > avail) {
        // 세로로 긴 보드: 글자를 조금 줄여서 보드를 최대한 크게
        k = 0.9;
        build(k);
        final maxImgH = avail - fixedAt();
        if (imgH > maxImgH) {
          imgH = maxImgH;
          imgW = imgH * aspect;
        }
      } else {
        // 가로로 넓은 보드(컴퓨터): 글자를 키워서 위아래 빈 곳을 채운다
        k = ((avail - imgH) / fixedAt()).clamp(1.0, 1.5);
        build(k);
        while (k > 1.0 && imgH + fixedAt() > avail) {
          k -= 0.05;
          build(k);
        }
      }
      spare = max(0.0, avail - (fixedAt() + imgH));
      top = margin + spare * 0.25;
    } else {
      canvasH = margin * 2 + fixedAt() + imgH;
      top = margin;
    }
    final gapAx = 46 * k + spare * 0.35, gapBx = 34 * k + spare * 0.1;

    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w * sc, canvasH * sc))..scale(sc, sc);
    canvas.drawRect(
      Rect.fromLTWH(0, 0, w, canvasH),
      Paint()
        ..shader = ui.Gradient.linear(
          const Offset(w / 2, 0),
          Offset(w / 2, canvasH),
          [t.deviceBorder, t.deviceBg, t.deviceBg2],
          [0.0, 0.22, 1.0],
        ),
    );

    // 배경 장식
    final rng = Random(7);
    switch (st.bg) {
      case 0: // 개척자 — 은은한 위쪽 조명 + 먼 산봉우리와 깃발 + 금빛 반짝이
        final top = Offset(w / 2, -30);
        canvas.drawRect(
          Rect.fromLTWH(0, 0, w, canvasH),
          Paint()
            ..shader = ui.Gradient.radial(top, 980, [
              t.accent.withOpacity(0.20),
              t.accent.withOpacity(0.07),
              t.accent.withOpacity(0.0),
            ], [0.0, 0.45, 1.0]),
        );
        // 무대 조명: 위가 좁고 아래로 넓어지는 하나의 부드러운 원뿔 + 바닥에 번진 빛
        final coneBottom = canvasH * 0.64;
        canvas.drawPath(
          Path()
            ..moveTo(w / 2 - 70, -40)
            ..lineTo(w / 2 + 70, -40)
            ..lineTo(w / 2 + 540, coneBottom)
            ..lineTo(w / 2 - 540, coneBottom)
            ..close(),
          Paint()
            ..shader = ui.Gradient.linear(Offset(w / 2, 0), Offset(w / 2, coneBottom), [
              t.accent.withOpacity(0.15),
              t.accent.withOpacity(0.0),
            ])
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70),
        );
        canvas.drawOval(
          Rect.fromCenter(center: Offset(w / 2, coneBottom), width: 900, height: 200),
          Paint()
            ..color = t.accent.withOpacity(0.10)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 40),
        );
        final base = canvasH;
        void ridge(List<Offset> pts, double alpha) {
          final p = Path()..moveTo(0, base);
          for (final o in pts) {
            p.lineTo(o.dx, o.dy);
          }
          p..lineTo(w, base)..close();
          canvas.drawPath(p, Paint()..color = t.accent.withOpacity(alpha));
        }
        ridge([Offset(0, base - 250), Offset(120, base - 340), Offset(260, base - 280), Offset(420, base - 440), Offset(560, base - 330), Offset(700, base - 390), Offset(860, base - 300), Offset(w, base - 350)], 0.10);
        ridge([Offset(0, base - 170), Offset(180, base - 250), Offset(330, base - 190), Offset(520, base - 270), Offset(700, base - 180), Offset(880, base - 240), Offset(w, base - 200)], 0.15);
        final flag = Paint()
          ..color = t.accent.withOpacity(0.7)
          ..strokeWidth = 4;
        canvas.drawLine(Offset(420, base - 440), Offset(420, base - 520), flag);
        canvas.drawPath(
          Path()
            ..moveTo(420, base - 520)
            ..lineTo(472, base - 502)
            ..lineTo(420, base - 484)
            ..close(),
          Paint()..color = t.accent.withOpacity(0.75),
        );
        for (var i = 0; i < 16; i++) {
          _sparkle(canvas, Offset(rng.nextDouble() * w, rng.nextDouble() * canvasH * 0.8), 5 + rng.nextDouble() * 9,
              Paint()..color = t.accent.withOpacity(0.2 + rng.nextDouble() * 0.3));
        }
      case 1: // 관찰자 — 고요한 숲: 햇살, 안개, 겹겹이 선 나무, 떠다니는 잎과 반딧불
        const sage = Color(0xFF86A98A), deep = Color(0xFF557F63);
        final sun = Offset(w * 0.84, canvasH * 0.1);
        canvas.drawCircle(
          sun,
          420,
          Paint()..shader = ui.Gradient.radial(sun, 420, [const Color(0xFFFFE7A8).withOpacity(0.6), const Color(0xFFFFE7A8).withOpacity(0.0)]),
        );
        // 나무 사이로 스며드는 빛
        for (final off in [0.55, 0.78, 1.0]) {
          final a0 = pi / 2 + off;
          canvas.drawPath(
            Path()
              ..moveTo(sun.dx, sun.dy)
              ..lineTo(sun.dx + 2200 * cos(a0 - 0.05), sun.dy + 2200 * sin(a0 - 0.05))
              ..lineTo(sun.dx + 2200 * cos(a0 + 0.05), sun.dy + 2200 * sin(a0 + 0.05))
              ..close(),
            Paint()
              ..shader = ui.Gradient.linear(sun, Offset(w * 0.3, canvasH * 0.7), [
                const Color(0xFFFFF3C4).withOpacity(0.22),
                const Color(0xFFFFF3C4).withOpacity(0.0),
              ])
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
          );
        }
        void pine(double x, double baseY, double hgt, Color c) {
          final trunk = Rect.fromLTWH(x - hgt * 0.035, baseY - hgt * 0.12, hgt * 0.07, hgt * 0.12);
          canvas.drawRect(trunk, Paint()..color = c);
          for (var i = 0; i < 4; i++) {
            final tw = hgt * (0.46 - i * 0.09);
            final ty = baseY - hgt * (0.1 + i * 0.22);
            canvas.drawPath(
              Path()
                ..moveTo(x, ty - hgt * 0.34)
                ..lineTo(x + tw / 2, ty)
                ..lineTo(x - tw / 2, ty)
                ..close(),
              Paint()..color = c,
            );
          }
        }
        void roundTree(double x, double baseY, double hgt, Color c) {
          canvas.drawRect(Rect.fromLTWH(x - hgt * 0.03, baseY - hgt * 0.35, hgt * 0.06, hgt * 0.35), Paint()..color = c);
          canvas.drawCircle(Offset(x, baseY - hgt * 0.62), hgt * 0.28, Paint()..color = c);
          canvas.drawCircle(Offset(x - hgt * 0.17, baseY - hgt * 0.5), hgt * 0.2, Paint()..color = c);
          canvas.drawCircle(Offset(x + hgt * 0.17, baseY - hgt * 0.5), hgt * 0.2, Paint()..color = c);
        }
        void forest(double alpha, Color c, double minH, double maxH, double gap, double seedOff) {
          final r = Random(31 + seedOff.toInt());
          for (var x = -20.0; x < w + 40; x += gap * (0.7 + r.nextDouble() * 0.6)) {
            final hh = minH + r.nextDouble() * (maxH - minH);
            if (r.nextInt(4) == 0) {
              roundTree(x, canvasH + 10, hh, c.withOpacity(alpha));
            } else {
              pine(x, canvasH + 10, hh, c.withOpacity(alpha));
            }
          }
        }
        forest(0.20, sage, 420, 600, 120, 0);
        // 숲 사이 안개
        for (final fy in [0.62, 0.74, 0.86]) {
          canvas.drawOval(
            Rect.fromCenter(center: Offset(w / 2, canvasH * fy), width: w * 1.3, height: 150),
            Paint()
              ..color = Colors.white.withOpacity(0.26)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 38),
          );
        }
        forest(0.30, deep, 300, 460, 100, 1);
        forest(0.38, deep, 170, 270, 80, 2);
        // 설명 글자 주변은 숲이 트이도록 흐리게 (글자가 읽히게)
        final bcy = top + headH + gapAx + imgH + gapBx + blockH / 2;
        canvas.drawRect(
          Rect.fromLTWH(0, max(0.0, bcy - 650), w, 1300),
          Paint()
            ..shader = ui.Gradient.radial(Offset(w / 2, bcy), 640, [
              t.deviceBg2.withOpacity(0.86),
              t.deviceBg2.withOpacity(0.5),
              t.deviceBg2.withOpacity(0.0),
            ], [0.0, 0.55, 1.0]),
        );
        // 떠다니는 잎
        for (var i = 0; i < 14; i++) {
          final lx = rng.nextDouble() * w, ly = rng.nextDouble() * canvasH * 0.75;
          canvas.save();
          canvas.translate(lx, ly);
          canvas.rotate(rng.nextDouble() * pi);
          canvas.drawOval(Rect.fromCenter(center: Offset.zero, width: 30 + rng.nextDouble() * 16, height: 14), Paint()..color = sage.withOpacity(0.38));
          canvas.restore();
        }
        // 반딧불
        for (var i = 0; i < 12; i++) {
          final o = Offset(rng.nextDouble() * w, canvasH * (0.35 + rng.nextDouble() * 0.5));
          canvas.drawCircle(o, 9, Paint()
            ..color = const Color(0xFFFFE08A).withOpacity(0.55)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8));
          canvas.drawCircle(o, 2.6, Paint()..color = const Color(0xFFFFF4C2).withOpacity(0.9));
        }
        // 반짝이는 동그라미(보케) — 숲 위에 은은하게
        for (var i = 0; i < 12; i++) {
          canvas.drawCircle(
            Offset(rng.nextDouble() * w, rng.nextDouble() * canvasH * 0.85),
            26 + rng.nextDouble() * 90,
            Paint()
              ..color = (i.isEven ? const Color(0xFFFFE9B8) : Colors.white).withOpacity(0.10 + rng.nextDouble() * 0.10)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10),
          );
        }
        for (var i = 0; i < 12; i++) {
          canvas.drawCircle(
            Offset(rng.nextDouble() * w, rng.nextDouble() * canvasH * 0.85),
            8 + rng.nextDouble() * 34,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 2
              ..color = (i.isEven ? t.accent : Colors.white).withOpacity(0.22 + rng.nextDouble() * 0.14),
          );
        }
      case 2: // 실천가 — 모던·미니멀: 옅은 격자 + 활동 링 3겹 + 양옆 눈금자
        final gp = Paint()
          ..color = t.accent.withOpacity(0.05)
          ..strokeWidth = 1.5;
        for (var x = 0.0; x <= w; x += 90) {
          canvas.drawLine(Offset(x, 0), Offset(x, canvasH), gp);
        }
        for (var y = 0.0; y <= canvasH; y += 90) {
          canvas.drawLine(Offset(0, y), Offset(w, y), gp);
        }
        final ringC = Offset(w * 0.86, canvasH * 0.098);
        const ringR = [96.0, 72.0, 48.0];
        const ringFill = [0.75, 0.55, 0.9];
        for (var i = 0; i < 3; i++) {
          final rp = Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 14
            ..strokeCap = StrokeCap.round
            ..color = t.accent.withOpacity(0.10);
          canvas.drawCircle(ringC, ringR[i], rp);
          if (!forVideo) {
            canvas.drawArc(Rect.fromCircle(center: ringC, radius: ringR[i]), -pi / 2, 2 * pi * ringFill[i], false, rp..color = t.accent.withOpacity(0.55 - i * 0.13));
          }
        }
        canvas.drawCircle(ringC, 5, Paint()..color = t.accent.withOpacity(0.5));
        final tick = Paint()
          ..strokeWidth = 2
          ..color = t.accent.withOpacity(0.15);
        var tn = 0;
        for (var yy = 330.0; yy < canvasH - 330; yy += 24, tn++) {
          final len = tn % 5 == 0 ? 36.0 : 18.0;
          canvas.drawLine(Offset(0, yy), Offset(len, yy), tick);
          canvas.drawLine(Offset(w, yy), Offset(w - len, yy), tick);
        }
      case 3: // 창작자 — 절제한 네온: 양쪽 모서리의 은은한 빛 번짐 + 작은 점 + 옅은 스캔라인
        final cy1 = Offset(0, canvasH * 0.18), mg1 = Offset(w, canvasH * 0.82);
        canvas.drawCircle(cy1, 560, Paint()..shader = ui.Gradient.radial(cy1, 560, [const Color(0xFF29E3FF).withOpacity(0.2), const Color(0xFF29E3FF).withOpacity(0.0)]));
        canvas.drawCircle(mg1, 600, Paint()..shader = ui.Gradient.radial(mg1, 600, [const Color(0xFFFF3DA8).withOpacity(0.16), const Color(0xFFFF3DA8).withOpacity(0.0)]));
        for (var i = 0; i < 10; i++) {
          canvas.drawCircle(Offset(rng.nextDouble() * w, rng.nextDouble() * canvasH), 1.6 + rng.nextDouble() * 2.6,
              Paint()..color = (i.isEven ? t.accent : t.textPrimary).withOpacity(0.14 + rng.nextDouble() * 0.2));
        }
        final sp = Paint()
          ..color = Colors.white.withOpacity(0.015)
          ..strokeWidth = 2;
        for (var y = 0.0; y < canvasH; y += 12) {
          canvas.drawLine(Offset(0, y), Offset(w, y), sp);
        }
        const cyan = Color(0xFF29E3FF), pink = Color(0xFFFF3DA8);
        // 1) 아래쪽 원근 격자 바닥
        final horizon = canvasH * 0.80;
        final floor = Paint()..strokeWidth = 2;
        floor.shader = ui.Gradient.linear(Offset(0, horizon), Offset(0, canvasH), [cyan.withOpacity(0.0), cyan.withOpacity(0.30)]);
        for (var i = -9; i <= 9; i++) {
          canvas.drawLine(Offset(w / 2 + i * 26.0, horizon), Offset(w / 2 + i * 170.0, canvasH), floor);
        }
        if (!forVideo) {
          for (var i = 1; i <= 8; i++) {
            final gy = horizon + (canvasH - horizon) * pow(i / 8, 2).toDouble();
            canvas.drawLine(Offset(0, gy), Offset(w, gy), floor);
          }
        }
        // 2) 양옆 회로선과 접점
        for (var n = 0; n < _cyberTraces.length; n++) {
          final pts = [for (final o in _cyberTraces[n]) Offset(o.dx, o.dy * canvasH)];
          final col = n.isEven ? cyan : pink;
          final path = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (final o in pts.skip(1)) {
            path.lineTo(o.dx, o.dy);
          }
          canvas.drawPath(path, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = col.withOpacity(0.34));
          canvas.drawCircle(pts.last, 9, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = col.withOpacity(0.7));
          canvas.drawCircle(pts.last, 3, Paint()..color = col.withOpacity(0.9));
        }
        // 3) 모서리의 작은 시스템 표시
        TextPainter hud(String s, Color c) => tp(s, st.latin(19, c, null), maxW: 400);
        hud('SYS.2027', cyan.withOpacity(0.7)).paint(canvas, const Offset(40, 44));
        final online = hud('ONLINE', pink.withOpacity(0.75));
        online.paint(canvas, Offset(w - 40 - online.width, 44));
        canvas.drawRect(Rect.fromLTWH(w - 62 - online.width, 52, 11, 11), Paint()..color = pink.withOpacity(0.85));
      case 4: // 여행 경로
        final route = Path()
          ..moveTo(70, canvasH * .86)
          ..cubicTo(w * .1, canvasH * .55, w * .9, canvasH * .6, w - 70, canvasH * .12);
        if (!forVideo) {
          _dashPath(canvas, route, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4
            ..color = t.accent.withOpacity(0.28), 16, 14);
        }
        // 나침반 (왼쪽 위 모서리)
        final cmp = Offset(150, 190);
        canvas.drawCircle(cmp, 64, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = t.accent.withOpacity(0.24));
        canvas.drawCircle(cmp, 46, Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = t.accent.withOpacity(0.14));
        for (var i = 0; i < 4; i++) {
          final ang = i * pi / 2;
          canvas.drawLine(cmp + Offset(cos(ang) * 64, sin(ang) * 64), cmp + Offset(cos(ang) * 80, sin(ang) * 80), Paint()
            ..strokeWidth = 3
            ..strokeCap = StrokeCap.round
            ..color = t.accent.withOpacity(0.28));
        }
        canvas.drawPath(
          Path()
            ..moveTo(cmp.dx + 30, cmp.dy - 30)
            ..lineTo(cmp.dx + 6, cmp.dy - 6)
            ..lineTo(cmp.dx - 6, cmp.dy + 6)
            ..lineTo(cmp.dx - 30, cmp.dy + 30)
            ..lineTo(cmp.dx - 6, cmp.dy + 6)
            ..lineTo(cmp.dx + 6, cmp.dy - 6)
            ..close(),
          Paint()..color = t.accent.withOpacity(0.3),
        );
        // 지도 위의 작은 x 표시 세 개
        for (final xo in [Offset(w * 0.1, canvasH * 0.42), Offset(w * 0.91, canvasH * 0.6), Offset(w * 0.12, canvasH * 0.72)]) {
          final xp = Paint()
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..color = t.accent.withOpacity(0.26);
          canvas.drawLine(xo + const Offset(-12, -12), xo + const Offset(12, 12), xp);
          canvas.drawLine(xo + const Offset(12, -12), xo + const Offset(-12, 12), xp);
        }
        for (var i = 0; i < 6; i++) {
          final side = i.isEven ? 40.0 + rng.nextDouble() * 120 : w - 40 - rng.nextDouble() * 120;
          canvas.drawCircle(Offset(side, canvasH * (0.3 + rng.nextDouble() * 0.5)), 2.5 + rng.nextDouble() * 2, Paint()..color = t.accent.withOpacity(0.25));
        }
        for (final o in [Offset(70, canvasH * .86), Offset(w - 70, canvasH * .12)]) {
          canvas.drawCircle(o, 13, Paint()..color = t.accent.withOpacity(0.4));
          canvas.drawCircle(o, 24, Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = t.accent.withOpacity(0.3));
        }
    }

    // 아주 큰 연한 "2027" 워터마크 — 보드 뒤 빈 곳을 은은하게 채운다
    if (st.frame != 3) {
      // (창작자는 픽셀 글꼴이라 워터마크가 노이즈처럼 보여서 뺀다)
      final wm = tp('2027', st.latin(430, t.accent.withOpacity(0.055), null).copyWith(letterSpacing: 8), maxW: 1400);
      wm.paint(canvas, Offset((w - wm.width) / 2, canvasH * 0.5 - wm.height / 2));
    }

    // 머리말
    var y = top;
    p2027.paint(canvas, Offset((w - p2027.width) / 2, y));
    y += p2027.height + 2 * k;
    pVB.paint(canvas, Offset((w - pVB.width) / 2, y));
    y += pVB.height + 10 * k;
    pDay.paint(canvas, Offset((w - pDay.width) / 2, y));
    y += pDay.height + gapAx;

    // 보드 + 무드별 테두리
    final dst = Rect.fromLTWH((w - imgW) / 2, y, imgW, imgH);
    final radius = switch (st.frame) { 2 => 8.0, 1 => 34.0, 4 => 16.0, 0 => 14.0, _ => 24.0 };
    final rr = RRect.fromRectAndRadius(dst, Radius.circular(radius));
    if (st.frame == 1) {
      canvas.drawRRect(rr.shift(const Offset(0, 14)), Paint()
        ..color = Colors.black.withOpacity(0.22)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28));
    } else {
      canvas.drawRRect(rr.inflate(6), Paint()
        ..color = t.glowColor
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, st.frame == 3 ? 38 : 26));
    }
    _storyBoardRect = dst;
    _storyBoardRadius = radius;
    canvas.save();
    canvas.clipRRect(rr);
    if (board != null) {
      canvas.drawImageRect(
        board,
        Rect.fromLTWH(0, 0, board.width.toDouble(), board.height.toDouble()),
        dst,
        Paint()..filterQuality = FilterQuality.high,
      );
    } else {
      canvas.drawRect(dst, Paint()..color = const Color(0xFF0A0A0F));
    }
    canvas.restore();
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..color = t.accent;
    switch (st.frame) {
      case 0: // 이중 금테
        canvas.drawRRect(rr, stroke..strokeWidth = 4);
        canvas.drawRRect(rr.deflate(12), stroke..strokeWidth = 1.6..color = t.accent.withOpacity(0.65));
      case 1: // 얇은 테
        canvas.drawRRect(rr, stroke..strokeWidth = 2.5..color = t.accent.withOpacity(0.75));
      case 2: // 각진 테 + 모서리 표시
        canvas.drawRRect(rr, stroke..strokeWidth = 5);
        final tick = Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.square
          ..color = t.accent;
        const o = 22.0, l = 52.0;
        for (final sx in [-1.0, 1.0]) {
          for (final sy in [-1.0, 1.0]) {
            final cx = sx < 0 ? dst.left - o : dst.right + o;
            final cy = sy < 0 ? dst.top - o : dst.bottom + o;
            canvas.drawLine(Offset(cx, cy), Offset(cx - sx * l, cy), tick);
            canvas.drawLine(Offset(cx, cy), Offset(cx, cy - sy * l), tick);
          }
        }
      case 4: // 점선
        _dashPath(canvas, Path()..addRRect(rr), stroke..strokeWidth = 4, 22, 12);
      default: // 네온
        canvas.drawRRect(rr, stroke..strokeWidth = 3.5);
    }
    y += imgH + gapBx;

    // 무드 설명 (이름 · 유형 · 설명 · 해시태그)
    if (dm != null) {
      for (final p in [pLabel!, pTitle!, pTag!, pDesc!, pTags!]) {
        p.paint(canvas, Offset((w - p.width) / 2, y));
        y += p.height + k * (identical(p, pLabel) ? 8 : identical(p, pTitle) ? 28 : identical(p, pTag) ? 12 : identical(p, pDesc) ? 14 : 0);
      }
    }
    final img = await recorder.endRecording().toImage((w * sc).round(), (canvasH * sc).round());
    final bd = await img.toByteData(format: ui.ImageByteFormat.png);
    return bd?.buffer.asUint8List();
  }

  /// 스토리 이미지(9:16) — 공유 시트로 바로 보내거나, 안 되면 저장
  Future<void> _exportStory() async {
    setState(() => _isExporting = true);
    try {
      final bytes = await _renderStoryPng();
      if (bytes == null) return;
      if (!mounted) return;
      setState(() => _isExporting = false);
      await _showImagePreview(
        bytes: bytes,
        filename: 'vision_board_story.png',
        title: tr('스토리 이미지 미리보기', 'Story image preview'),
        spec: tr('${_pngSize(bytes)} · 세로 9:16 — 인스타 스토리에 딱 맞는 크기예요', '${_pngSize(bytes)} · vertical 9:16, made for Instagram stories'),
      );
    } catch (e) {
      _notify('Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  String _cssHex(Color c) =>
      '#${(c.value & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

  /// 움직이는 스토리 — 스토리 이미지에 반짝임과 천천히 다가오는 줌을 넣은 5초 영상.
  /// (인스타 스토리는 GIF 파일을 움직이는 그림으로 올릴 수 없어서 영상으로 만든다)
  Future<void> _exportStoryVideo() async {
    setState(() => _isExporting = true);
    try {
      String? mime;
      for (final c in const [
        'video/mp4;codecs=avc1',
        'video/mp4',
        'video/webm;codecs=vp9',
        'video/webm',
      ]) {
        if (html.MediaRecorder.isTypeSupported(c)) {
          mime = c;
          break;
        }
      }
      if (mime == null) {
        _notify(
          tr('이 브라우저는 영상 저장을 지원하지 않아요. 스토리 이미지를 이용해 주세요.',
              'This browser cannot record video. Please use the story image.'),
          error: true,
        );
        return;
      }
      _selectCard(null);
      if (_fitCardsInside()) _saveBoard();
      await Future.delayed(const Duration(milliseconds: 250));
      final boundary = _boardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      // 보드 없이 "틀"(배경·머리말·무드 설명)만 그린 이미지 — 보드는 프레임마다 실제 화면을 찍어 얹는다.
      final tpl = await _composeShareImage(story: true, forVideo: true);
      if (tpl == null || boundary == null) {
        _notify(tr('보드를 불러오지 못했어요. 다시 시도해 주세요.', 'Could not read the board. Please try again.'), error: true);
        return;
      }
      final rect = _storyBoardRect;
      final rad = _storyBoardRadius;
      _notify(tr('영상을 만드는 중이에요… 5초만 기다려 주세요 🎬', 'Making your video… about 5 seconds 🎬'), seconds: 6);

      const cw = 720, ch = 1280;
      const s = cw / 1080.0;
      final url = html.Url.createObjectUrlFromBlob(html.Blob([tpl], 'image/png'));
      final tplImg = html.ImageElement(src: url);
      await tplImg.onLoad.first.timeout(const Duration(seconds: 10));
      final canvas = html.CanvasElement(width: cw, height: ch);
      final ctx = canvas.context2D;

      // ── 보드 화면을 계속 찍어 두는 루프 (보드의 실제 효과가 그대로 영상에 담긴다) ──
      html.CanvasElement? boardCv;
      var haveBoard = false, capturing = true;
      final ratio = (rect.width * s / boundary.size.width).clamp(1.0, 3.0).toDouble();
      Future<void> captureOnce() async {
        try {
          final im = await boundary.toImage(pixelRatio: ratio);
          final iw = im.width, ih = im.height;
          final bd = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
          im.dispose();
          if (bd == null) return;
          boardCv ??= html.CanvasElement(width: iw, height: ih);
          boardCv!.context2D.putImageData(
            html.ImageData(Uint8ClampedList.view(bd.buffer, bd.offsetInBytes, bd.lengthInBytes), iw, ih),
            0,
            0,
          );
          haveBoard = true;
        } catch (e) {
          html.window.console.log('[video] capture $e');
        }
      }

      await captureOnce();
      () async {
        while (capturing) {
          await captureOnce();
          await Future.delayed(const Duration(milliseconds: 8));
        }
      }();

      final rec = html.MediaRecorder(canvas.captureStream(30), {'mimeType': mime, 'videoBitsPerSecond': 4500000});
      final chunks = <html.Blob>[];
      rec.addEventListener('dataavailable', (e) {
        final d = (e as html.BlobEvent).data;
        if (d != null && d.size > 0) chunks.add(d);
      });
      final stopped = Completer<void>();
      rec.addEventListener('stop', (_) {
        if (!stopped.isCompleted) stopped.complete();
      });

      final acc = _theme.accent;
      String rgba(Color c, double a) => 'rgba(${c.red},${c.green},${c.blue},${a.toStringAsFixed(3)})';
      final mood = _currentMood;
      final rng = Random(23);
      final bx = rect.left * s, by = rect.top * s, bw = rect.width * s, bh = rect.height * s, br = rad * s;
      final spark = [for (var i = 0; i < 26; i++) (x: rng.nextDouble() * cw, y: rng.nextDouble() * ch * 0.8, r: 4 + rng.nextDouble() * 8, ph: rng.nextDouble() * 6.28, sp: 1 + rng.nextDouble() * 2)];
      final flies = [for (var i = 0; i < 16; i++) (x: rng.nextDouble() * cw, y: ch * (0.3 + rng.nextDouble() * 0.6), ph: rng.nextDouble() * 6.28, sp: 0.6 + rng.nextDouble())];
      final leaves = [for (var i = 0; i < 7; i++) (x: rng.nextDouble() * cw, y: rng.nextDouble() * ch, ph: rng.nextDouble() * 6.28, sp: 0.6 + rng.nextDouble() * 0.8)];
      final bokeh = [for (var i = 0; i < 8; i++) (x: rng.nextDouble() * cw, y: rng.nextDouble() * ch * 0.85, r: 30 + rng.nextDouble() * 60, ph: rng.nextDouble() * 6.28)];
      void rrPath(double x, double y, double w, double h, double r) {
        ctx.beginPath();
        ctx.moveTo(x + r, y);
        ctx.arcTo(x + w, y, x + w, y + h, r);
        ctx.arcTo(x + w, y + h, x, y + h, r);
        ctx.arcTo(x, y + h, x, y, r);
        ctx.arcTo(x, y, x + w, y, r);
        ctx.closePath();
      }

      void plus(double x, double y, double r) {
        ctx.fillRect(x - r, y - r * 0.18, r * 2, r * 0.36);
        ctx.fillRect(x - r * 0.18, y - r, r * 0.36, r * 2);
      }

      // 보드 뒤쪽에 깔리는 배경 효과
      void overlayBack(double t) {
        switch (mood) {
          case 'manifestation': // 무대 조명이 은은하게 숨 쉰다
            final p = 0.5 + 0.5 * sin(t * 1.5);
            final g = ctx.createRadialGradient(cw / 2, 0, 10, cw / 2, 0, 900 * s);
            g.addColorStop(0, rgba(acc, 0.07 + 0.10 * p));
            g.addColorStop(1, rgba(acc, 0));
            ctx.fillStyle = g;
            ctx.fillRect(0, 0, cw, 1100 * s);
          case 'soft_life': // 동그라미 보케가 천천히 맥동
            for (final b in bokeh) {
              final g = ctx.createRadialGradient(b.x, b.y, 1, b.x, b.y, b.r * s * 1.4);
              final a = 0.07 + 0.08 * (0.5 + 0.5 * sin(t * 0.9 + b.ph));
              g.addColorStop(0, 'rgba(255,233,184,${a.toStringAsFixed(3)})');
              g.addColorStop(1, 'rgba(255,233,184,0)');
              ctx.fillStyle = g;
              ctx.fillRect(b.x - b.r * 2 * s, b.y - b.r * 2 * s, b.r * 4 * s, b.r * 4 * s);
            }
          case 'that_girl': // 활동 링이 차례로 차오른다
            const rr = [96.0, 72.0, 48.0];
            const ff = [0.75, 0.55, 0.9];
            for (var i = 0; i < 3; i++) {
              final p = ((t - i * 0.35) / 2.4).clamp(0.0, 1.0);
              final e = 1 - pow(1 - p, 3).toDouble();
              ctx
                ..lineWidth = 14 * s
                ..lineCap = 'round'
                ..strokeStyle = rgba(acc, 0.55 - i * 0.13);
              ctx.beginPath();
              ctx.arc(1080 * 0.86 * s, 1920 * 0.098 * s, rr[i] * s, -pi / 2, -pi / 2 + 2 * pi * ff[i] * e);
              ctx.stroke();
            }
          case 'cyber_dream': // 네온 빛이 천천히 숨 쉬고, 얇은 스캔 빛이 한 번씩 내려간다
            final pa = 0.5 + 0.5 * sin(t * 1.3);
            final g1 = ctx.createRadialGradient(0, ch * 0.18, 10, 0, ch * 0.18, 560 * s);
            g1.addColorStop(0, 'rgba(41,227,255,${(0.10 + 0.12 * pa).toStringAsFixed(3)})');
            g1.addColorStop(1, 'rgba(41,227,255,0)');
            ctx.fillStyle = g1;
            ctx.fillRect(0, 0, cw, ch * 0.7);
            final g2 = ctx.createRadialGradient(cw, ch * 0.82, 10, cw, ch * 0.82, 600 * s);
            g2.addColorStop(0, 'rgba(255,61,168,${(0.08 + 0.10 * (1 - pa)).toStringAsFixed(3)})');
            g2.addColorStop(1, 'rgba(255,61,168,0)');
            ctx.fillStyle = g2;
            ctx.fillRect(0, ch * 0.3, cw, ch * 0.7);
            final sy = ((t * 0.22) % 1.2 - 0.1) * ch;
            ctx.fillStyle = 'rgba(41,227,255,0.07)';
            ctx.fillRect(0, sy, cw, 3 * s);
            // 원근 격자의 가로줄이 앞으로 흘러온다
            final horizon = ch * 0.80;
            for (var i = 0; i < 8; i++) {
              final f = ((i / 8) + t * 0.16) % 1.0;
              ctx.fillStyle = 'rgba(41,227,255,${(0.30 * f).toStringAsFixed(3)})';
              ctx.fillRect(0, horizon + (ch - horizon) * f * f, cw, 1.6);
            }
            // 회로선을 따라 달리는 빛
            for (var n = 0; n < _cyberTraces.length; n++) {
              final pts = [for (final o in _cyberTraces[n]) Offset(o.dx * s, o.dy * ch)];
              var total = 0.0;
              for (var i = 1; i < pts.length; i++) {
                total += (pts[i] - pts[i - 1]).distance;
              }
              var d = ((t * 0.55 + n * 0.23) % 1.0) * total;
              var at = pts.last;
              for (var i = 1; i < pts.length; i++) {
                final len = (pts[i] - pts[i - 1]).distance;
                if (d <= len) {
                  at = Offset.lerp(pts[i - 1], pts[i], d / len)!;
                  break;
                }
                d -= len;
              }
              final rgb = n.isEven ? '41,227,255' : '255,61,168';
              final g = ctx.createRadialGradient(at.dx, at.dy, 0.5, at.dx, at.dy, 14 * s);
              g.addColorStop(0, 'rgba($rgb,0.95)');
              g.addColorStop(1, 'rgba($rgb,0)');
              ctx.fillStyle = g;
              ctx.fillRect(at.dx - 16 * s, at.dy - 16 * s, 32 * s, 32 * s);
            }
          case 'wanderlust': // 점선 여행 경로가 흘러가고 작은 점이 따라 날아간다
            final x0 = 70 * s, y0 = 1920 * 0.86 * s;
            final c1x = 1080 * 0.1 * s, c1y = 1920 * 0.55 * s;
            final c2x = 1080 * 0.9 * s, c2y = 1920 * 0.6 * s;
            final x3 = (1080 - 70) * s, y3 = 1920 * 0.12 * s;
            ctx
              ..setLineDash([16 * s, 14 * s])
              ..lineDashOffset = -t * 34 * s
              ..lineWidth = 4 * s
              ..strokeStyle = rgba(acc, 0.34);
            ctx.beginPath();
            ctx.moveTo(x0, y0);
            ctx.bezierCurveTo(c1x, c1y, c2x, c2y, x3, y3);
            ctx.stroke();
            ctx.setLineDash([]);
            final u = (t * 0.16) % 1.0, v = 1 - u;
            final px = v * v * v * x0 + 3 * v * v * u * c1x + 3 * v * u * u * c2x + u * u * u * x3;
            final py = v * v * v * y0 + 3 * v * v * u * c1y + 3 * v * u * u * c2y + u * u * u * y3;
            final g = ctx.createRadialGradient(px, py, 1, px, py, 26 * s);
            g.addColorStop(0, rgba(acc, 0.9));
            g.addColorStop(1, rgba(acc, 0));
            ctx.fillStyle = g;
            ctx.fillRect(px - 30 * s, py - 30 * s, 60 * s, 60 * s);
        }
      }

      // 보드 앞으로 떠다니는 효과
      void overlayFront(double t) {
        switch (mood) {
          case 'manifestation': // 금빛 반짝임이 제자리에서 깜빡
            for (final sp in spark) {
              final a = max(0.0, sin(t * sp.sp + sp.ph));
              if (a < 0.05) continue;
              ctx.fillStyle = rgba(acc, a * 0.8);
              plus(sp.x, sp.y, sp.r * s * 1.4);
            }
          case 'soft_life': // 반딧불 + 떨어지는 잎
            for (final f in flies) {
              final fx = f.x + sin(t * 0.5 * f.sp + f.ph) * 34 * s, fy = f.y + cos(t * 0.4 * f.sp + f.ph) * 26 * s;
              final a = 0.25 + 0.75 * max(0.0, sin(t * 1.3 * f.sp + f.ph * 2));
              final g = ctx.createRadialGradient(fx, fy, 0.5, fx, fy, 16 * s);
              g.addColorStop(0, 'rgba(255,236,160,${a.toStringAsFixed(3)})');
              g.addColorStop(1, 'rgba(255,224,138,0)');
              ctx.fillStyle = g;
              ctx.fillRect(fx - 18 * s, fy - 18 * s, 36 * s, 36 * s);
            }
            for (final l in leaves) {
              final ly = ((l.y + t * 46 * s * l.sp) % (ch + 80 * s)) - 40 * s;
              final lx = l.x + sin(t * 0.8 + l.ph) * 36 * s;
              ctx.save();
              ctx.translate(lx, ly);
              ctx.rotate(t * 0.6 + l.ph);
              ctx.fillStyle = 'rgba(134,169,138,0.5)';
              ctx.beginPath();
              ctx.ellipse(0, 0, 14 * s, 6 * s, 0, 0, 2 * pi, false);
              ctx.fill();
              ctx.restore();
            }
          default:
            break;
        }
      }

      const totalMs = 5000;
      final sw = Stopwatch()..start();
      final finished = Completer<void>();
      void frame(num _) {
        try {
          final tm = sw.elapsedMilliseconds;
          final t = tm / 1000.0;
          ctx.setTransform(1, 0, 0, 1, 0, 0);
          ctx.globalAlpha = 1;
          ctx.clearRect(0, 0, cw, ch);
          ctx.drawImageScaled(tplImg, 0, 0, cw, ch);
          overlayBack(t);
          if (haveBoard && boardCv != null) {
            ctx.save();
            rrPath(bx + 5 * s, by + 5 * s, bw - 10 * s, bh - 10 * s, max(2.0, br - 5 * s));
            ctx.clip();
            ctx.drawImageScaled(boardCv!, bx + 5 * s, by + 5 * s, bw - 10 * s, bh - 10 * s);
            ctx.restore();
          }
          overlayFront(t);
          if (tm < totalMs) {
            html.window.requestAnimationFrame(frame);
          } else if (!finished.isCompleted) {
            finished.complete();
          }
        } catch (err) {
          html.window.console.log('[video] frame error $err');
          if (!finished.isCompleted) finished.completeError(err);
        }
      }

      rec.start();
      html.window.requestAnimationFrame(frame);
      await finished.future.timeout(const Duration(seconds: 25));
      capturing = false;
      rec.stop();
      await stopped.future.timeout(const Duration(seconds: 10));
      html.Url.revokeObjectUrl(url);

      final type = mime.split(';').first;
      final blob = html.Blob(chunks, type);
      final reader = html.FileReader()..readAsArrayBuffer(blob);
      await reader.onLoadEnd.first.timeout(const Duration(seconds: 10));
      final res = reader.result;
      final Uint8List bytes = res is Uint8List ? res : Uint8List.view(res as ByteBuffer);
      final ext = type.contains('mp4') ? 'mp4' : 'webm';
      if (mounted) setState(() => _isExporting = false);
      _showVideoPreview(bytes, type, ext);
    } catch (e) {
      html.window.console.log('[video] error $e');
      _notify('Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  // ─────────────────────────────────────────────
  // ★ DREAM OS 진단 — lib/diagnosis.dart 의 DiagnosisScreen을 연결한다.
  // ─────────────────────────────────────────────

  bool _showBoardTour = false;
  // 퀴즈를 끝내거나 건너뛴 뒤에만 무드 버튼을 보여 준다 (처음엔 기본 보드만)
  bool _quizDone = false;

  void _startQuiz() {
    ensureFullJua();
    _selectCard(null);
    setState(() => _showQuiz = true);
  }

  Future<void> _onDiagResult(String mood, Map<String, int> scores) async {
    WebSynth.instance.moodChime(mood);
    setState(() => _myResultMood = mood);
    final prefs = await SharedPreferences.getInstance();
    if (mounted) setState(() => _quizDone = true);
    await prefs.setString('quiz_result', mood);
    await prefs.setString('quiz_scores', jsonEncode(scores));
    await prefs.setBool('quiz_done', true);
  }

  void _onDiagBuild(String mood) {
    setState(() => _showQuiz = false);
    _applyMood(mood, force: true);
    // 내 보드가 만들어지면 사용법을 반투명 프레임으로 안내한다
    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) setState(() => _showBoardTour = true);
    });
  }

  Widget _tourRow(IconData icon, String title, String body) {
    final t = _theme;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: t.accent.withOpacity(.18),
              border: Border.all(color: t.accent.withOpacity(.7)),
            ),
            child: Icon(icon, size: 18, color: t.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontFamily: 'Jua',
                    fontSize: 15,
                    color: Colors.white,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  body,
                  style: TextStyle(
                    fontFamily: 'Jua',
                    fontSize: 12.5,
                    height: 1.4,
                    color: Colors.white.withOpacity(.82),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 내 보드가 만들어진 직후 — 반투명 프레임으로 각 기능을 한 번에 설명
  Widget _buildBoardTour() {
    final t = _theme;
    return Positioned.fill(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: Container(
          color: Colors.black.withOpacity(.74),
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Container(
                constraints: const BoxConstraints(maxWidth: 460),
                padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: t.accent.withOpacity(.8), width: 2),
                  color: Colors.white.withOpacity(.07),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      tr('내 보드, 이렇게 쓰면 돼요 ✦', 'How to use your board ✦'),
                      style: TextStyle(
                        fontFamily: 'Jua',
                        fontSize: 18,
                        color: t.accent,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      tr(
                        '사진만 채우면 비전보드 완성! 어렵지 않아요.',
                        'Just add photos and your vision board is done!',
                      ),
                      style: TextStyle(
                        fontFamily: 'Jua',
                        fontSize: 13,
                        color: Colors.white.withOpacity(.8),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Flexible(
                      child: SingleChildScrollView(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                    _tourRow(
                      Icons.add_photo_alternate_outlined,
                      tr('사진 넣기', 'Add photos'),
                      tr(
                        '점선 사진 칸을 눌러 내 사진을 올려요. 칸마다 눌러서 채우면 끝!',
                        'Tap a photo slot to upload your own picture. Fill them one by one!',
                      ),
                    ),
                    _tourRow(
                      Icons.edit_outlined,
                      tr('글귀 고치기', 'Edit text'),
                      tr(
                        '글귀 카드를 누르면 ✏️ 버튼이 나와요. 문장을 바꾸거나 추천 문구(영어·한국어)를 골라 쓸 수 있어요.',
                        'Tap a text card to reveal ✏️. Change the line or pick a suggested phrase (English or Korean).',
                      ),
                    ),
                    _tourRow(
                      Icons.open_with,
                      tr('옮기고 키우기', 'Move & resize'),
                      tr(
                        '카드를 끌어서 옮기고, 두 손가락으로 크기와 각도를 바꿔요.',
                        'Drag cards to move them; use two fingers to resize and rotate.',
                      ),
                    ),
                    _tourRow(
                      Icons.palette_outlined,
                      tr('무드 바꾸기', 'Switch mood'),
                      tr(
                        '아래 무드 버튼을 누르면 보드 분위기가 바뀌어요.',
                        'Tap a mood button below to change the board vibe.',
                      ),
                    ),
                    _tourRow(
                      Icons.menu,
                      'MENU',
                      tr(
                        '사진·글귀 추가, 배경, 이미지 저장, 링크 공유가 모두 여기 있어요.',
                        'Adding things, background, saving images and sharing all live here.',
                      ),
                    ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Center(
                      child: ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: t.accent,
                          foregroundColor: t.deviceBg,
                        ),
                        onPressed: () => setState(() => _showBoardTour = false),
                        child: Text(
                          tr('알겠어요, 시작할게요!', 'Got it, let me start!'),
                          style: const TextStyle(fontFamily: 'Jua', fontSize: 15),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _onDiagClose() async {
    setState(() {
      _showQuiz = false;
      _quizDone = true;
    });
    // 무드 버튼이 나타나 보드가 조금 줄어들므로, 삐져나간 카드를 안쪽으로 맞춘다.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _fitCardsInside()) _saveBoard();
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('quiz_done', true);
  }

  DiagPalette _diagPalette(String mood) {
    final t = moodThemes[mood] ?? _theme;
    // 진단 화면은 어두운 바탕 위에서 보이므로, 밝은 테마(SOFT)에서도 읽히도록
    // 테마의 글자색 대신 항상 밝은 글자색을 쓰고 무드 색은 살짝만 섞는다.
    return DiagPalette(
      accent: Color.lerp(t.accent, Colors.white, .12)!,
      accent2: t.accent2,
      text: Color.lerp(Colors.white, t.accent, .1)!,
      muted: Color.lerp(Colors.white, t.accent, .4)!.withOpacity(.72),
      bg: Color.lerp(const Color(0xFF0B0814), t.accent, .14)!,
      glow: t.glowColor,
    );
  }

  // 콘솔 A / B — 진단 중엔 진단 조작, 보드에서는 카드 선택 이동 / 해제
  void _consoleA() {
    if (_showQuiz) {
      _diagController.press(DiagKey.a);
      return;
    }
    if (cards.isEmpty) return;
    _selectCard(((selectedIndex ?? -1) + 1) % cards.length);
  }

  void _consoleB() {
    if (_showQuiz) {
      _diagController.press(DiagKey.b);
      return;
    }
    _selectCard(null);
  }

  // ─────────────────────────────────────────────
  // ★ 공유 링크 — 보드 상태를 URL 해시(#b=)에 직렬화
  // 업로드한 base64 이미지는 제외 (URL 길이 제한)
  // ─────────────────────────────────────────────

  double _r4(double v) => (v * 10000).roundToDouble() / 10000;

  bool _loadFromHash() {
    final live = html.window.location.hash;
    final hash = live.startsWith('#b=') ? live : initialUrlHash;
    if (!hash.startsWith('#b=')) return false;
    try {
      final raw = utf8.decode(
        base64Url.decode(base64Url.normalize(hash.substring(3))),
      );
      final payload = jsonDecode(raw) as Map<String, dynamic>;
      final mood = payload['m'] as String?;
      if (mood == null || !moodThemes.containsKey(mood)) return false;
      final loaded = <BoardCard>[];
      for (final c in (payload['c'] as List? ?? [])) {
        final si = (c['s'] ?? 0) as int;
        loaded.add(
          BoardCard(
            imageUrl: c['u'],
            text: c['t'],
            xRatio: (c['x'] ?? 0.1).toDouble(),
            yRatio: (c['y'] ?? 0.1).toDouble(),
            widthRatio: (c['w'] ?? 0.12).toDouble(),
            heightRatio: (c['h'] ?? 0.12).toDouble(),
            rotation: (c['o'] ?? 0).toDouble(),
            style: si < CardStyle.values.length
                ? CardStyle.values[si]
                : CardStyle.torn,
            paperColor: c['p'] ?? 0xFFF5F0E8,
            textColor: c['k'] ?? 0xFF1a1a1a,
          ),
        );
      }
      if (loaded.isEmpty) return false;
      final bgJson = payload['bg'];
      setState(() {
        _currentMood = mood;
        _sharedResultMood = payload['r'];
        _isSharedView = true;
        _sharedBannerOpen = true;
        cards = loaded;
        if (bgJson is Map<String, dynamic>)
          background = BoardBackground.fromJson(bgJson);
        isLoading = false;
      });
      _initFloatOffsets();
      _updateFloatSpeed();
      // 보드를 가리지 않도록 몇 초 뒤 배너를 작은 버튼으로 접는다
      Future.delayed(const Duration(seconds: 6), () {
        if (mounted && _isSharedView) setState(() => _sharedBannerOpen = false);
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  // 공유 뷰에서 "나도 만들기" — 해시 제거 후 내 진단 시작
  void _exitSharedView() {
    final loc = html.window.location;
    html.window.history.replaceState(null, '', '${loc.pathname}${loc.search}');
    setState(() {
      _isSharedView = false;
      _sharedResultMood = null;
    });
    _startQuiz();
  }

  void _applyMood(String moodKey, {bool force = false}) {
    if (moodKey == _currentMood && !force) return;
    _moodChime(moodKey);
    final rng = Random(DateTime.now().millisecondsSinceEpoch);
    final newCards = _buildMoodCards(moodKey, rng);

    final bgImageList = moodBgImages[moodKey] ?? [];
    final randomBgAsset = bgImageList.isNotEmpty
        ? bgImageList[rng.nextInt(bgImageList.length)]
        : null;
    BoardBackground newBg;
    if (randomBgAsset != null) {
      newBg = BoardBackground(
        type: BgType.image,
        imageAsset: randomBgAsset,
        color1: 0xFF0a0a0a,
      );
    } else {
      final fallback = moodBackgrounds[moodKey]!;
      newBg = BoardBackground(
        type: fallback.type,
        color1: fallback.color1,
        color2: fallback.color2,
        color3: fallback.color3,
        useColor3: fallback.useColor3,
        patternSize: fallback.patternSize,
      );
    }

    _selectCard(null);

    // ★ 카트리지 교체 트랜지션
    // 1. 암전 (350ms) → 2. 콘텐츠 교체 → 3. 밝아짐 (350ms) → 4. 인트로 애니메이션
    _moodTransitionController.duration = const Duration(milliseconds: 350);
    _moodTransitionController.forward(from: 0).then((_) {
      if (!mounted) return;
      setState(() {
        cards = newCards;
        background = newBg;
        _animStarted = false;
        _currentMood = moodKey;
      });
      _initFloatOffsets();
      _updateFloatSpeed();
      _saveBoard();
      _moodTransitionController.duration = const Duration(milliseconds: 500);
      _moodTransitionController.reverse();
      Future.delayed(const Duration(milliseconds: 80), () {
        if (mounted) _startIntroAnimation();
      });
    });
  }

  void _generateDefaultBoard() {
    // 보드가 아직 그려지기 전이면 실제 크기를 모른다 → 크기가 정해진 뒤에 한 번 더 맞춰 만든다.
    _relayoutPending = _boardW <= 0 || _boardH <= 0;
    final newCards = _buildMoodCards('manifestation', Random(56));
    setState(() => cards = newCards);
    _saveBoard();
  }

  bool _relayoutPending = false;
  Size _fitSize = Size.zero;

  /// 보드 크기가 정해지거나 바뀔 때 호출 (보드 LayoutBuilder).
  void _onBoardSized(double w, double h) {
    if (w <= 0 || h <= 0 || isLoading || cards.isEmpty) return;
    if (_relayoutPending) {
      _relayoutPending = false;
      _fitSize = Size(w, h);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => cards = _buildMoodCards('manifestation', Random(56)));
        _initFloatOffsets();
        _updateFloatSpeed();
        _saveBoard();
      });
      return;
    }
    // 처음 불러올 때 한 번만 맞춘다. (창 크기를 바꿀 때마다 맞추면 가로/세로를 돌리기만 해도
    // 카드가 계속 줄고 저장되므로, 그 밖에는 내보내기 직전에만 맞춘다.)
    if (_fitSize == Size.zero) {
      _fitSize = Size(w, h);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _fitCardsInside()) _saveBoard();
      });
    }
  }

  /// 화면 비율이 달라져도(휴대폰↔컴퓨터, 가로↔세로) 카드가 보드 밖으로 잘리지 않게 한다:
  /// 보드보다 큰 카드는 줄이고, 삐져나간 카드는 안쪽으로 당긴다.
  bool _fitCardsInside() {
    final bw = _boardW, bh = _boardH;
    if (bw <= 0 || bh <= 0 || cards.isEmpty) return false;
    final u = _unit(bw, bh);
    var any = false;
    for (final c in cards) {
      final photo = c.imageUrl != null || c.imageBase64 != null;
      var w = c.width(u), h = c.height(u) + (photo ? 24 : 0);
      final cs = cos(c.rotation).abs(), sn = sin(c.rotation).abs();
      var ew = w * cs + h * sn, eh = w * sn + h * cs; // 기울어진 카드가 차지하는 사각형
      final k = min(1.0, min((bw - 8) / ew, (bh - 8) / eh));
      final cx = c.x(bw) + w / 2, cy = c.y(bh) + h / 2;
      if (k < 1) {
        w *= k;
        h *= k;
        ew *= k;
        eh *= k;
      }
      final ncx = cx.clamp(ew / 2 + 2, bw - ew / 2 - 2).toDouble();
      final ncy = cy.clamp(eh / 2 + 2, bh - eh / 2 - 2).toDouble();
      if (k < 1 || (ncx - cx).abs() > 1 || (ncy - cy).abs() > 1) {
        if (k < 1) {
          c.widthRatio *= k;
          c.heightRatio *= k;
        }
        c.xRatio = (ncx - w / 2) / bw;
        c.yRatio = (ncy - h / 2) / bh;
        any = true;
      }
    }
    if (any && mounted) setState(() {});
    return any;
  }

  // 보드의 실제 크기 (보드 화면 LayoutBuilder가 갱신)
  double _boardW = 0, _boardH = 0;

  /// 여유롭고 큼직한 배치: 보드를 칸으로 나누고 칸마다 카드 하나를 약간 흔들어 놓는다.
  /// 가로 4×3, 정사각에 가까우면 3×3, 세로(휴대폰) 2×4. 문구는 약 1/3.
  List<BoardCard> _buildMoodCards(String moodKey, Random rng) {
    final mq = MediaQuery.of(context).size;
    final bw = _boardW > 0 ? _boardW : max(320.0, mq.width - 440);
    final bh = _boardH > 0 ? _boardH : max(300.0, mq.height - 200);
    final aspect = bw / bh;
    final u = _unit(bw, bh); // 카드 크기 비율의 기준(렌더링과 동일)
    final int cols, rows;
    if (aspect >= 1.9) {
      cols = 5;
      rows = 2;
    } else if (aspect >= 1.25) {
      cols = 4;
      rows = 3;
    } else if (aspect >= 0.8) {
      cols = 3;
      rows = 3;
    } else {
      cols = 2;
      rows = 4;
    }
    final slots = cols * rows;
    final nText = (slots / 3).round();
    final textSlots = (List.generate(slots, (i) => i)..shuffle(rng))
        .take(nText)
        .toSet();
    final images = [
      ...(moodKey == 'manifestation'
          ? defaultImages
          : (moodImages[moodKey] ?? defaultImages)),
    ]..shuffle(rng);
    final texts = [...moodTextSets[moodKey]!]..shuffle(rng);

    final cellW = bw / cols, cellH = bh / rows;
    final photos = <BoardCard>[];
    final texts2 = <BoardCard>[];
    var pi = 0, ti = 0;
    double jit(double v) => (rng.nextDouble() - .5) * v;
    for (var slot = 0; slot < slots; slot++) {
      final col = slot % cols, row = slot ~/ cols;
      final baseX = (col + .5) * cellW, baseY = (row + .5) * cellH;
      if (textSlots.contains(slot)) {
        final (text, style, paper, color) = texts[ti++ % texts.length];
        final cx = baseX + jit(cellW * .16), cy = baseY + jit(cellH * .16);
        final wPx = cellW * .62;
        final hPx = min(cellH * .42, wPx * .45);
        texts2.add(
          BoardCard(
            text: text,
            xRatio: ((cx - wPx / 2) / bw).clamp(.01, .99 - wPx / bw),
            yRatio: ((cy - hPx / 2) / bh).clamp(.01, .99 - hPx / bh),
            widthRatio: wPx / u,
            heightRatio: hPx / u,
            rotation: jit(.2),
            style: style,
            paperColor: paper,
            textColor: color,
          ),
        );
      } else {
        // 칸을 거의 채우는 크기에 위치를 크게 흔들어, 이웃끼리 살짝 겹치게 한다.
        final asp = .9 + rng.nextDouble() * .25; // 사진 높이 / 너비
        final grow = .9 + rng.nextDouble() * .16; // 카드마다 크기를 조금씩 다르게
        final wPx = min(cellW * .92, (cellH * .84 - 24) / asp) * grow;
        final hPx = wPx * asp;
        final cx = baseX + jit(cellW * .34), cy = baseY + jit(cellH * .2);
        photos.add(
          BoardCard(
            imageUrl: images[pi++ % images.length],
            // 기울어져도 가장자리에 닿지 않도록 여백을 둔다.
            xRatio: ((cx - wPx / 2) / bw).clamp(.03, .97 - wPx / bw),
            yRatio: ((cy - (hPx + 24) / 2) / bh).clamp(.04, .96 - (hPx + 24) / bh),
            widthRatio: wPx / u,
            heightRatio: hPx / u,
            rotation: jit(.4),
            frame: rng.nextInt(5), // 장식을 카드마다 다르게
          ),
        );
      }
    }
    // 겹치는 순서를 섞고, 문구 카드는 항상 사진 위에 올린다(가려지지 않게).
    photos.shuffle(rng);
    return [...photos, ...texts2];
  }

  bool _overlaps(Rect a, Rect b) {
    if (!a.overlaps(b)) return false;
    final intersection = a.intersect(b);
    final smallerArea = min(a.width * a.height, b.width * b.height);
    return (intersection.width * intersection.height) > smallerArea * 0.25;
  }

  /// 사진을 불러와 긴 변 1280px JPEG로 줄인다. 큰 사진을 그대로 저장하면 브라우저
  /// 저장공간(약 5MB)을 넘겨 저장이 실패하고, 휴대폰에서는 메모리도 많이 먹는다.
  /// 열 수 없는 형식이면 null.
  Future<({String b64, double aspect})?> _prepPhoto(
    Uint8List bytes, {
    int maxSide = 1280,
  }) async {
    final url = html.Url.createObjectUrlFromBlob(html.Blob([bytes]));
    try {
      final img = html.ImageElement();
      final done = Completer<bool>();
      img.onLoad.first.then((_) {
        if (!done.isCompleted) done.complete(true);
      });
      img.onError.first.then((_) {
        if (!done.isCompleted) done.complete(false);
      });
      img.src = url;
      final ok = await done.future.timeout(
        const Duration(seconds: 20),
        onTimeout: () => false,
      );
      if (!ok) return null;
      final w = img.naturalWidth, h = img.naturalHeight;
      if (w == 0 || h == 0) return null;
      final k = min(1.0, maxSide / max(w, h));
      final cw = max(1, (w * k).round()), ch = max(1, (h * k).round());
      final canvas = html.CanvasElement(width: cw, height: ch);
      final ctx = canvas.context2D;
      ctx.fillStyle = '#ffffff'; // 투명 PNG는 흰 바탕 위에 합성
      ctx.fillRect(0, 0, cw, ch);
      ctx.drawImageScaled(img, 0, 0, cw, ch);
      final dataUrl = canvas.toDataUrl('image/jpeg', 0.86);
      final comma = dataUrl.indexOf(',');
      if (comma < 0) return null;
      return (b64: dataUrl.substring(comma + 1), aspect: w / h);
    } catch (_) {
      return null;
    } finally {
      html.Url.revokeObjectUrl(url);
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: _theme.accent, fontFamily: 'Jua')),
        duration: const Duration(seconds: 2),
        backgroundColor: _theme.screenBorder,
      ),
    );
  }

  Future<({String b64, double aspect})?> _chooseAndPrepPhoto() async {
    final result = await FilePicker.pickFiles(
      type: FileType.image,
      allowMultiple: false,
      withData: true,
    );
    if (result == null) return null;
    final bytes = result.files.first.bytes;
    if (bytes == null) return null;
    final prep = await _prepPhoto(bytes);
    if (prep == null) {
      _notify(tr('이 사진은 열 수 없어요. JPG나 PNG로 시도해 주세요.', "Can't open this photo. Try a JPG or PNG."));
    }
    return prep;
  }

  /// 새 사진: 보드 가운데에 알맞은 크기의 프레임으로 넣는다.
  Future<void> _pickImage() async {
    final prep = await _chooseAndPrepPhoto();
    if (prep == null || !mounted) return;
    final rng = Random();
    final bw = _boardW > 0 ? _boardW : 600.0;
    final bh = _boardH > 0 ? _boardH : 600.0;
    final u = _unit(bw, bh);
    final aspect = prep.aspect.clamp(.75, 1.35); // 너비 / 높이
    final wPx = min(bw * .34, bh * .5 * aspect);
    final hPx = wPx / aspect;
    final cx = bw / 2 + (rng.nextDouble() - .5) * bw * .12;
    final cy = bh / 2 + (rng.nextDouble() - .5) * bh * .1;
    int newIndex = 0;
    setState(() {
      cards.add(
        BoardCard(
          imageBase64: prep.b64,
          xRatio: ((cx - wPx / 2) / bw).clamp(.02, .98 - wPx / bw),
          yRatio: ((cy - (hPx + 24) / 2) / bh).clamp(.02, .98 - (hPx + 24) / bh),
          widthRatio: wPx / u,
          heightRatio: hPx / u,
          rotation: (rng.nextDouble() - .5) * .2,
          frame: rng.nextInt(5),
        ),
      );
      _floatOffsets.add(rng.nextDouble() * pi * 2);
      newIndex = cards.length - 1;
    });
    _triggerSpawnAnimation(newIndex);
    _saveBoard();
  }

  /// 샘플 프레임(또는 기존 사진)에 사진을 넣어 바꾼다. 프레임 크기는 유지하고 비율만 맞춘다.
  Future<void> _replaceCardImage(int index) async {
    if (index < 0 || index >= cards.length) return;
    final prep = await _chooseAndPrepPhoto();
    if (prep == null || !mounted || index >= cards.length) return;
    final aspect = prep.aspect.clamp(.75, 1.35);
    setState(() {
      final c = cards[index];
      c.imageBase64 = prep.b64;
      c.imageUrl = null;
      // 프레임 폭은 유지하고 사진 비율에 맞춰 높이를 조정
      c.heightRatio = (c.widthRatio / aspect).clamp(0.03, 0.9);
    });
    _saveBoard();
  }

  void _cycleFrame(int index) {
    if (index < 0 || index >= cards.length) return;
    setState(() => cards[index].frame = (cards[index].frame + 1) % 6);
    _saveBoard();
  }

  void _confirmReset() {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: _theme.deviceBg,
        title: Text(
          tr('새 보드로 바꿀까요?', 'Start a new board?'),
          style: TextStyle(
            color: _theme.textPrimary,
            fontSize: 15,
            fontFamily: 'Jua',
            fontFamilyFallback: const [kFullJuaFamily],
          ),
        ),
        content: Text(
          tr('지금 보드에 놓은 사진과 글귀가 지워지고, 같은 무드의 새 보드가 만들어져요. 무드와 진단 결과는 그대로 남아요.',
              'The photos and text on this board will be cleared and a fresh board in the same mood is made. Your mood and quiz result stay.'),
          style: TextStyle(
            color: _theme.textSecondary,
            fontSize: 13,
            height: 1.4,
            fontFamily: 'Jua',
            fontFamilyFallback: const [kFullJuaFamily],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(
              tr('취소', 'CANCEL'),
              style: TextStyle(color: _theme.textSecondary, fontFamily: 'Jua'),
            ),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(ctx);
              _selectCard(null);
              // 보드(사진·글귀·배경)만 새로 만든다. 무드와 진단 기록은 건드리지 않는다.
              _applyMood(_currentMood, force: true);
            },
            child: Text(
              tr('새 보드', 'NEW BOARD'),
              style: const TextStyle(color: Colors.red, fontFamily: 'Jua', fontFamilyFallback: [kFullJuaFamily]),
            ),
          ),
        ],
      ),
    );
  }

  // ★ 카드 편집 핸들 (선택 시 카드 주변에 표시)
  Widget _handle({
    required IconData icon,
    required Color bg,
    required Color iconColor,
    VoidCallback? onTap,
    GestureDragUpdateCallback? onPanUpdate,
    GestureDragEndCallback? onPanEnd,
  }) {
    return GestureDetector(
      onTap: onTap,
      onPanUpdate: onPanUpdate,
      onPanEnd: onPanEnd,
      child: Container(
        width: kLite ? 38 : 28,
        height: kLite ? 38 : 28,
        decoration: BoxDecoration(
          color: bg,
          shape: BoxShape.circle,
          border: Border.all(color: _theme.accent.withOpacity(0.6), width: 1.5),
          boxShadow: [
            BoxShadow(color: _theme.accent.withOpacity(0.3), blurRadius: 8),
            BoxShadow(color: Colors.black.withOpacity(0.4), blurRadius: 4),
          ],
        ),
        child: Icon(icon, color: iconColor, size: kLite ? 19 : 14),
      ),
    );
  }

  /// 카드 크기의 기준 길이. 폭에만 비례하면 창을 가로로 넓힐 때 카드만 커져서
  /// 보드 아래로 넘치므로, 높이로 상한을 둔다.
  double _unit(double w, double h) => min(w, h * 1.5);

  List<Widget> _buildControls(
    BoardCard card,
    int index,
    double screenW,
    double screenH,
  ) {
    final u = _unit(screenW, screenH);
    final left = card.x(screenW);
    final top = card.y(screenH);
    final right = left + card.width(u);
    final bottom = top + card.height(u) + 24;
    final hh = kLite ? 19.0 : 14.0; // 핸들 반지름
    final midX = (left + right) / 2;
    final isPhoto = card.imageUrl != null || card.imageBase64 != null;
    return [
      Positioned(
        left: right - hh,
        top: top - hh,
        child: _handle(
          icon: Icons.close,
          bg: Colors.red.shade700,
          iconColor: Colors.white,
          onTap: () {
            setState(() {
              cards.removeAt(index);
              if (index < _floatOffsets.length) _floatOffsets.removeAt(index);
            });
            _selectCard(null);
            _saveBoard();
          },
        ),
      ),
      Positioned(
        left: left - hh,
        top: top - hh,
        child: _handle(
          icon: Icons.arrow_downward,
          bg: _theme.buttonBg,
          iconColor: _theme.textPrimary,
          onTap: () {
            if (index > 0) {
              setState(() {
                final c = cards.removeAt(index);
                cards.insert(index - 1, c);
                if (index < _floatOffsets.length) {
                  final o = _floatOffsets.removeAt(index);
                  _floatOffsets.insert(index - 1, o);
                }
              });
              _selectCard(index - 1);
              _saveBoard();
            }
          },
        ),
      ),
      Positioned(
        left: left + hh + 4,
        top: top - hh,
        child: _handle(
          icon: Icons.arrow_upward,
          bg: _theme.buttonBg,
          iconColor: _theme.textPrimary,
          onTap: () {
            if (index < cards.length - 1) {
              setState(() {
                final c = cards.removeAt(index);
                cards.insert(index + 1, c);
                if (index < _floatOffsets.length) {
                  final o = _floatOffsets.removeAt(index);
                  _floatOffsets.insert(index + 1, o);
                }
              });
              _selectCard(index + 1);
              _saveBoard();
            }
          },
        ),
      ),
      Positioned(
        left: right - hh,
        top: bottom - hh,
        child: _handle(
          icon: Icons.open_in_full,
          bg: _theme.buttonBg,
          iconColor: _theme.textPrimary,
          onPanUpdate: (d) => setState(() {
            card.widthRatio = ((card.width(u) + d.delta.dx) / u).clamp(0.05, 0.6);
            card.heightRatio = ((card.height(u) + d.delta.dy) / u).clamp(0.03, 0.6);
          }),
          onPanEnd: (_) => _saveBoard(),
        ),
      ),
      Positioned(
        left: left - hh,
        top: bottom - hh,
        child: _handle(
          icon: Icons.rotate_right,
          bg: _theme.buttonBg,
          iconColor: _theme.textPrimary,
          onPanUpdate: (d) =>
              setState(() => card.rotation += d.delta.dx * 0.01),
          onPanEnd: (_) => _saveBoard(),
        ),
      ),
      // 가운데 위: 글귀 수정 / 사진 바꾸기
      Positioned(
        left: midX - hh,
        top: top - hh,
        child: _handle(
          icon: isPhoto ? Icons.add_photo_alternate : Icons.edit,
          bg: _theme.accent,
          iconColor: _theme.deviceBg2,
          onTap: () => isPhoto
              ? _replaceCardImage(index)
              : _showTextDialog(editIndex: index),
        ),
      ),
      // 가운데 아래: 사진 프레임 바꾸기
      if (isPhoto)
        Positioned(
          left: midX - hh,
          top: bottom - hh,
          child: _handle(
            icon: Icons.filter_frames,
            bg: _theme.buttonBg,
            iconColor: _theme.textPrimary,
            onTap: () => _cycleFrame(index),
          ),
        ),
    ];
  }

  Widget _buildBackground() {
    if (background.type == BgType.image) {
      if (background.imageBase64 != null)
        return Image.memory(
          background.imageBytes!,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        );
      if (background.imageAsset != null && _hasAsset(background.imageAsset))
        return Image.asset(
          background.imageAsset!,
          fit: BoxFit.cover,
          // 배경 에셋이 없는 환경에서는 무드 그라디언트로 폴백
          errorBuilder: (context, error, stackTrace) => CustomPaint(
            painter: BackgroundPainter(
              moodBackgrounds[_currentMood] ?? BoardBackground(),
            ),
          ),
        );
    }
    return CustomPaint(painter: BackgroundPainter(background));
  }

  Map<String, double> _calcIntroValues(
    int index,
    int total,
    double animValue,
    double screenW,
    double screenH,
    BoardCard card,
  ) {
    final floatOffset = index < _floatOffsets.length
        ? _floatOffsets[index]
        : 0.0;
    switch (_currentMood) {
      case 'manifestation':
        {
          final progress = total <= 1 ? 0.0 : index / (total - 1);
          final delay = (progress * 0.6).clamp(0.0, 0.6);
          final end = (delay + 0.35).clamp(delay + 0.01, 1.0);
          final t = ((animValue - delay) / (end - delay)).clamp(0.0, 1.0);
          final curved = _StickerCurve().transform(t);
          final angle = floatOffset * 2 - pi;
          final dist = (1.0 - curved) * 400.0;
          return {
            'opacity': Curves.easeIn.transform(t.clamp(0.0, 1.0)),
            'scale': curved.clamp(0.0, 1.3),
            'dx': cos(angle) * dist,
            'dy': sin(angle) * dist,
            'rotate':
                card.rotation + (1.0 - curved) * (index.isEven ? 0.5 : -0.5),
          };
        }
      case 'soft_life':
        {
          final progress = total <= 1 ? 0.0 : index / (total - 1);
          final delay = (progress * 0.7).clamp(0.0, 0.7);
          final end = (delay + 0.3).clamp(delay + 0.01, 1.0);
          final t = ((animValue - delay) / (end - delay)).clamp(0.0, 1.0);
          final curved = Curves.easeInOutSine.transform(t);
          final fallDist = (1.0 - curved) * 300.0;
          final sway = sin(t * pi * 2 + floatOffset) * 20.0 * (1.0 - curved);
          return {
            'opacity': t < 0.3 ? t / 0.3 : 1.0,
            'scale': 0.7 + curved * 0.3,
            'dx': sway,
            'dy': -fallDist,
            'rotate': card.rotation + (1.0 - curved) * sin(floatOffset) * 0.15,
          };
        }
      case 'that_girl':
        {
          final col = (card.xRatio * 4).floor().clamp(0, 3);
          final row = (card.yRatio * 3).floor().clamp(0, 2);
          final order = row * 4 + col;
          final delay = (order / 12.0 * 0.7).clamp(0.0, 0.7);
          final end = (delay + 0.15).clamp(delay + 0.01, 1.0);
          final t = ((animValue - delay) / (end - delay)).clamp(0.0, 1.0);
          final curved = Curves.easeOutCubic.transform(t);
          return {
            'opacity': curved,
            'scale': 0.85 + curved * 0.15,
            'dx': 0.0,
            'dy': 0.0,
            'rotate': card.rotation,
          };
        }
      case 'cyber_dream':
        {
          final progress = total <= 1 ? 0.0 : index / (total - 1);
          final delay = (progress * 0.4).clamp(0.0, 0.4);
          final end = (delay + 0.5).clamp(delay + 0.01, 1.0);
          final t = ((animValue - delay) / (end - delay)).clamp(0.0, 1.0);
          double glitchX = 0.0, glitchY = 0.0, glitchOpacity = 0.0;
          if (t < 0.15) {
            glitchOpacity = 0.0;
          } else if (t < 0.3) {
            glitchOpacity = 0.7;
            glitchX = sin(floatOffset * 5) * 120.0;
            glitchY = cos(floatOffset * 3) * 80.0;
          } else if (t < 0.45) {
            glitchOpacity = 0.2;
            glitchX = -sin(floatOffset * 4) * 60.0;
            glitchY = cos(floatOffset * 2) * 40.0;
          } else if (t < 0.6) {
            glitchOpacity = 0.9;
            glitchX = cos(floatOffset * 3) * 40.0;
            glitchY = sin(floatOffset * 5) * 30.0;
          } else {
            final settle = Curves.easeOutExpo.transform((t - 0.6) / 0.4);
            glitchOpacity = settle;
            glitchX = cos(floatOffset * 3) * 40.0 * (1.0 - settle);
            glitchY = sin(floatOffset * 5) * 30.0 * (1.0 - settle);
          }
          return {
            'opacity': glitchOpacity,
            'scale': t < 0.6
                ? 0.9
                : (0.9 + Curves.easeOutExpo.transform((t - 0.6) / 0.4) * 0.1),
            'dx': glitchX,
            'dy': glitchY,
            'rotate': card.rotation + (t < 0.6 ? sin(t * pi * 6) * 0.1 : 0.0),
          };
        }
      case 'wanderlust':
        {
          final progress = total <= 1 ? 0.0 : index / (total - 1);
          final delay = (progress * 0.65).clamp(0.0, 0.65);
          final end = (delay + 0.35).clamp(delay + 0.01, 1.0);
          final t = ((animValue - delay) / (end - delay)).clamp(0.0, 1.0);
          final curved = Curves.easeOutQuart.transform(t);
          final riseDist = (1.0 - curved) * 150.0;
          final sway = sin(t * pi * 1.5 + floatOffset) * 12.0 * (1.0 - curved);
          return {
            'opacity': t < 0.4 ? Curves.easeIn.transform(t / 0.4) : 1.0,
            'scale': 0.85 + curved * 0.15,
            'dx': sway,
            'dy': riseDist,
            'rotate': card.rotation + (1.0 - curved) * sin(floatOffset) * 0.1,
          };
        }
      default:
        {
          final progress = total <= 1 ? 0.0 : index / (total - 1);
          final delay = (progress * 0.65).clamp(0.0, 0.65);
          final end = (delay + 0.3).clamp(delay + 0.01, 1.0);
          final t = ((animValue - delay) / (end - delay)).clamp(0.0, 1.0);
          final curved = _StickerCurve().transform(t);
          return {
            'opacity': Curves.easeIn.transform(t.clamp(0.0, 1.0)),
            'scale': curved.clamp(0.0, 1.3),
            'dx': 0.0,
            'dy': 0.0,
            'rotate':
                card.rotation +
                (1.0 - t.clamp(0.0, 1.0)) * (index.isEven ? 0.2 : -0.2),
          };
        }
    }
  }

  // ★ Claude Design: 상단 바
  Widget _buildGameHeader() {
    // 휴대폰 폭에서는 무드 이름과 장식 LED를 줄여 한 줄에 맞춘다.
    final compact = MediaQuery.of(context).size.width < 560;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        children: [
          // 왼쪽: LED + 타이틀
          Row(
            children: [
              AnimatedBuilder(
                animation: _neonController,
                builder: (_, __) {
                  final ledColor = _theme.accent;
                  final glow = (0.5 + _neonController.value * 0.5).clamp(
                    0.0,
                    1.0,
                  );
                  return Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      color: ledColor,
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: ledColor.withOpacity(glow),
                          blurRadius: 10,
                        ),
                      ],
                    ),
                  );
                },
              ),
              const SizedBox(width: 12),
              // VISION BOARD - Press Start 2P 스타일 (Space Mono fallback)
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  RichText(
                    text: TextSpan(
                      children: [
                        TextSpan(
                          text: '2027 ',
                          style: TextStyle(
                            color: _theme.accent,
                            fontSize: compact ? 12 : 13,
                            fontFamily: 'SpaceMono',
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                        TextSpan(
                          text: 'VISION',
                          style: TextStyle(
                            color: _theme.textPrimary,
                            fontSize: compact ? 12 : 13,
                            fontFamily: 'SpaceMono',
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                        TextSpan(
                          text: ' BOARD',
                          style: TextStyle(
                            color: _theme.accent,
                            fontSize: compact ? 12 : 13,
                            fontFamily: 'SpaceMono',
                            fontWeight: FontWeight.bold,
                            letterSpacing: 1,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 3),
                  NewYearCountdown(color: _theme.textPrimary.withOpacity(0.75)),
                ],
              ),
            ],
          ),
          const Spacer(),
          // 오른쪽: 현재 무드 배지 + dots
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _theme.accent.withOpacity(0.4)),
                  color: Colors.white.withOpacity(0.05),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      moodLabels[_currentMood]?.split(' ').first ?? '',
                      style: const TextStyle(fontSize: 13),
                    ),
                    if (!compact) ...[
                    const SizedBox(width: 6),
                    Text(
                      moodLabels[_currentMood]?.split(' ').last ?? '',
                      style: TextStyle(
                        color: _theme.textPrimary,
                        fontSize: 11,
                        fontFamily: 'SpaceMono',
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1,
                      ),
                    ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 14),
              // 상태 LED 3개
              Row(
                children: [
                  // ★ 사운드 토글
                  GestureDetector(
                    onTap: () {
                      setState(() => WebSynth.instance.enabled = !WebSynth.instance.enabled);
                      if (_soundOn) _buttonBlip();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Icon(
                        _soundOn
                            ? Icons.volume_up_sharp
                            : Icons.volume_off_sharp,
                        size: 17,
                        color: _theme.textSecondary,
                      ),
                    ),
                  ),
                  if (!compact) ...[
                  const SizedBox(width: 10),
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _theme.textSecondary.withOpacity(0.5),
                    ),
                  ),
                  const SizedBox(width: 7),
                  Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: _theme.textSecondary.withOpacity(0.5),
                    ),
                  ),
                  const SizedBox(width: 7),
                  ],
                  AnimatedBuilder(
                    animation: _savePulseController,
                    builder: (_, __) {
                      final ledColor =
                          particleConfigs[_currentMood]?.color ?? _theme.accent;
                      final blink = _savePulseController.isAnimating
                          ? (sin(_savePulseController.value * pi * 10) + 1) / 2
                          : 0.0;
                      return Container(
                        width: 9,
                        height: 9,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: ledColor,
                          boxShadow: [
                            BoxShadow(
                              color: ledColor.withOpacity(0.7 + blink * 0.3),
                              blurRadius: 8 + blink * 8,
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              ),
            ],
          ),
        ],
      ),
    );
  }

  // ★ Claude Design: 베젤
  Widget _buildScreenBezel({required Widget child}) {
    return AnimatedBuilder(
      animation: _savePulseController,
      builder: (context, _) {
        final pulse = (sin(_savePulseController.value * pi)).clamp(0.0, 1.0);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 700),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            color: _theme.screenBorder, // bezel color
            boxShadow: [
              // inset 효과를 outer shadow로 표현
              BoxShadow(
                color: Colors.white.withOpacity(0.06),
                offset: const Offset(0, 2),
                blurRadius: 6,
              ),
              BoxShadow(
                color: Colors.black.withOpacity(0.6),
                offset: const Offset(0, -3),
                blurRadius: 8,
              ),
              if (pulse > 0.01)
                BoxShadow(
                  color: _theme.glowColor.withOpacity(pulse * 0.9),
                  blurRadius: 30 + pulse * 30,
                  spreadRadius: 3,
                ),
            ],
          ),
          child: Stack(
            children: [
              // MOODCOLLAGE 텍스트 (베젤 상단)
              Positioned(
                top: -10,
                left: 0,
                right: 0,
                child: Center(
                  child: Text(
                    '— MOODCOLLAGE • DREAMOS v6 —',
                    style: TextStyle(
                      color: _theme.textSecondary.withOpacity(0.5),
                      fontSize: 7,
                      fontFamily: 'SpaceMono',
                      letterSpacing: 2,
                    ),
                  ),
                ),
              ),
              // 화면 본체
              AnimatedContainer(
                duration: const Duration(milliseconds: 700),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(11),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.6),
                      spreadRadius: 2,
                    ),
                    BoxShadow(
                      color: _theme.glowColor.withOpacity(0.4),
                      blurRadius: 40,
                    ),
                  ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(11),
                  child: child,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ─────────────────────────────────────────────
  // ★ 공유 보드 배너 (친구 링크로 들어왔을 때)
  // ─────────────────────────────────────────────
  Widget _buildSharedBanner() {
    final t = _theme;
    if (!_sharedBannerOpen) {
      // 접힌 상태: 보드를 가리지 않는 작은 버튼 (누르면 내 보드 만들기)
      return Positioned(
        top: 8,
        right: 8,
        child: GestureDetector(
          onTap: _exitSharedView,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.7),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: t.accent.withOpacity(0.8)),
            ),
            child: Text(
              tr('나도 만들기 ▸', 'MAKE MINE ▸'),
              style: TextStyle(
                fontFamily: 'Jua',
                fontFamilyFallback: const [kFullJuaFamily],
                fontSize: 13,
                color: t.accent,
              ),
            ),
          ),
        ),
      );
    }
    final sharedMood = diagMoods[_sharedResultMood];
    final sharedLabel = sharedMood == null ? null : sharedMood.title;
    final compat = (_myResultMood != null && _sharedResultMood != null)
        ? compatLine(_myResultMood!, _sharedResultMood!)
        : null;
    return Positioned(
      top: 12,
      left: 0,
      right: 0,
      child: Center(
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withOpacity(0.72),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: t.accent.withOpacity(0.8)),
            boxShadow: [BoxShadow(color: t.glowColor, blurRadius: 20)],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                sharedLabel != null
                    ? tr('📡 친구의 보드 — $sharedLabel', '📡 INCOMING BOARD — $sharedLabel')
                    : tr('📡 친구의 보드', '📡 INCOMING BOARD'),
                style: TextStyle(
                  color: t.accent,
                  fontSize: 11,
                  fontFamily: 'SpaceMono',
                  fontWeight: FontWeight.bold,
                  letterSpacing: 1.5,
                ),
              ),
              if (compat != null) ...[
                const SizedBox(height: 6),
                Text(
                  compat,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 10,
                    fontFamily: 'SpaceMono',
                    letterSpacing: 0.5,
                  ),
                ),
              ],
              const SizedBox(height: 8),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  GameButton3D(
                    label: tr('나도 만들기 ▸', 'MAKE MINE ▸'),
                    onTap: _exitSharedView,
                    width: 110,
                    height: 30,
                    theme: t,
                    fontSize: 9,
                    isActive: true,
                  ),
                  const SizedBox(width: 10),
                  GestureDetector(
                    onTap: () => setState(() => _sharedBannerOpen = false),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: t.textSecondary.withOpacity(0.6)),
                      ),
                      child: Text(
                        tr('닫기', 'Close'),
                        style: TextStyle(
                          fontFamily: 'Jua',
                          fontFamilyFallback: const [kFullJuaFamily],
                          fontSize: 12,
                          color: t.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ★ 보드 화면(베젤 + 보드) — 가로/세로 레이아웃이 공유한다.
  Widget _buildBoardScreen() {
    return _buildScreenBezel(
                    child: LayoutBuilder(
                      builder: (context, inner) {
                        final screenW = inner.maxWidth;
                        final screenH = inner.maxHeight;
                        _boardW = screenW;
                        _boardH = screenH;
                        _onBoardSized(screenW, screenH);
                        return GestureDetector(
                          onTap: () => _selectCard(null),
                          behavior: HitTestBehavior.translucent,
                          child: Stack(
                            children: [
                              RepaintBoundary(
                                key: _boardKey,
                                child: SizedBox(
                                  width: screenW,
                                  height: screenH,
                                  child: Stack(
                                    children: [
                                      Positioned.fill(
                                        child: _buildBackground(),
                                      ),
                                      AnimatedBuilder(
                                        animation: Listenable.merge([
                                          _introController,
                                          _floatController,
                                          _neonController,
                                          _spotlightController,
                                          _selectScaleController,
                                          _spawnController,
                                        ]),
                                        builder: (context, _) {
                                          final spotlightVal =
                                              _spotlightController.value;
                                          return Stack(
                                            children: List.generate(cards.length, (
                                              index,
                                            ) {
                                              final card = cards[index];
                                              final isSelected =
                                                  selectedIndex == index;
                                              final px = card.x(screenW);
                                              final py = card.y(screenH);
                                              final unit = _unit(screenW, screenH);
                                              final pw = card.width(unit);
                                              final ph = card.height(unit);
                                              final total = cards.length.clamp(
                                                1,
                                                9999,
                                              );
                                              final floatOffset =
                                                  index < _floatOffsets.length
                                                  ? _floatOffsets[index]
                                                  : 0.0;
                                              final iv = _calcIntroValues(
                                                index,
                                                total,
                                                _introController.value,
                                                screenW,
                                                screenH,
                                                card,
                                              );
                                              final introOpacity =
                                                  (iv['opacity']! as double)
                                                      .clamp(0.0, 1.0);
                                              final scale =
                                                  (iv['scale']! as double)
                                                      .clamp(0.0, 1.5);
                                              final introDx =
                                                  iv['dx']! as double;
                                              final introDy =
                                                  iv['dy']! as double;
                                              final introRotate =
                                                  iv['rotate']! as double;
                                              final floatBlend = introOpacity
                                                  .clamp(0.0, 1.0);
                                              final floatY = isSelected
                                                  ? 0.0
                                                  : sin(
                                                          _floatController
                                                                      .value *
                                                                  pi +
                                                              floatOffset,
                                                        ) *
                                                        _floatAmplitude *
                                                        floatBlend;
                                              final floatRot = isSelected
                                                  ? 0.0
                                                  : sin(
                                                          _floatController
                                                                      .value *
                                                                  pi +
                                                              floatOffset +
                                                              1.0,
                                                        ) *
                                                        0.008 *
                                                        floatBlend;
                                              final neonFlicker =
                                                  card.style == CardStyle.neon
                                                  ? _neonIntensityBase +
                                                        sin(
                                                              _neonController
                                                                          .value *
                                                                      pi *
                                                                      2 +
                                                                  floatOffset,
                                                            ) *
                                                            (1.0 -
                                                                _neonIntensityBase)
                                                  : 1.0;
                                              final dimOpacity =
                                                  selectedIndex != null
                                                  ? (isSelected
                                                        ? 1.0
                                                        : (1.0 -
                                                              spotlightVal *
                                                                  0.65))
                                                  : 1.0;
                                              final selectCurve = Curves
                                                  .elasticOut
                                                  .transform(
                                                    _selectScaleController
                                                        .value,
                                                  );
                                              final selectScale = isSelected
                                                  ? (1.0 + selectCurve * 0.1)
                                                  : 1.0;
                                              final isDragging =
                                                  draggingIndex == index;
                                              final dragScale = isDragging
                                                  ? 1.22
                                                  : 1.0;
                                              final isSpawning =
                                                  spawnIndex == index;
                                              final spawnT = Curves.elasticOut
                                                  .transform(
                                                    _spawnController.value
                                                        .clamp(0.0, 1.0),
                                                  );
                                              final spawnScale = isSpawning
                                                  ? (0.05 + spawnT * 0.95)
                                                  : 1.0;
                                              final spawnOpacity = isSpawning
                                                  ? _spawnController.value
                                                        .clamp(0.0, 1.0)
                                                  : 1.0;
                                              final spawnRiseY = isSpawning
                                                  ? (1.0 -
                                                            _spawnController
                                                                .value
                                                                .clamp(
                                                                  0.0,
                                                                  1.0,
                                                                )) *
                                                        60.0
                                                  : 0.0;
                                              final dragLift = isDragging
                                                  ? -10.0
                                                  : 0.0;

                                              return Positioned(
                                                left: px + introDx,
                                                top:
                                                    py +
                                                    introDy +
                                                    floatY +
                                                    spawnRiseY +
                                                    dragLift,
                                                child: GestureDetector(
                                                  behavior:
                                                      HitTestBehavior.opaque,
                                                  onTap: () => _selectCard(
                                                    selectedIndex == index
                                                        ? null
                                                        : index,
                                                  ),
                                                  onDoubleTap: () {
                                                    if (card.text != null)
                                                      _showTextDialog(
                                                        editIndex: index,
                                                      );
                                                  },
                                                  onScaleStart: (d) {
                                                    _gW0 = card.width(unit);
                                                    _gH0 = card.height(unit);
                                                    _gRot0 = card.rotation;
                                                    _gCx0 = card.x(screenW) + _gW0 / 2;
                                                    _gCy0 = card.y(screenH) + (_gH0 + 24) / 2;
                                                    _gDx = 0;
                                                    _gDy = 0;
                                                    setState(() => draggingIndex = index);
                                                  },
                                                  onScaleUpdate: (d) {
                                                    setState(() {
                                                      _gDx += d.focalPointDelta.dx;
                                                      _gDy += d.focalPointDelta.dy;
                                                      var w = _gW0, h = _gH0;
                                                      if (d.pointerCount >= 2) {
                                                        // 두 손가락: 벌리면 확대, 모으면 축소, 비틀면 회전
                                                        final k = d.scale.clamp(.3, 4.0);
                                                        w = (_gW0 * k).clamp(unit * .06, unit * .9);
                                                        h = (_gH0 * k).clamp(unit * .03, unit * .9);
                                                        card.widthRatio = w / unit;
                                                        card.heightRatio = h / unit;
                                                        card.rotation = _gRot0 + d.rotation;
                                                      }
                                                      final cx = _gCx0 + _gDx;
                                                      final cy = _gCy0 + _gDy;
                                                      card.xRatio = ((cx - w / 2) / screenW).clamp(0.0, 1.0);
                                                      card.yRatio = ((cy - (h + 24) / 2) / screenH).clamp(0.0, 1.0);
                                                    });
                                                  },
                                                  onScaleEnd: (_) {
                                                    setState(() => draggingIndex = null);
                                                    _saveBoard();
                                                  },
                                                  child: Opacity(
                                                    opacity:
                                                        (introOpacity *
                                                                dimOpacity *
                                                                spawnOpacity)
                                                            .clamp(0.0, 1.0),
                                                    child: AnimatedScale(
                                                      scale:
                                                          scale *
                                                          selectScale *
                                                          dragScale *
                                                          spawnScale,
                                                      duration: const Duration(
                                                        milliseconds: 90,
                                                      ),
                                                      curve: Curves.easeOut,
                                                      child: AnimatedContainer(
                                                        duration:
                                                            const Duration(
                                                              milliseconds: 90,
                                                            ),
                                                        decoration: BoxDecoration(
                                                          boxShadow: isDragging
                                                              ? [
                                                                  BoxShadow(
                                                                    color: Colors
                                                                        .black
                                                                        .withOpacity(
                                                                          0.65,
                                                                        ),
                                                                    blurRadius:
                                                                        30,
                                                                    offset:
                                                                        const Offset(
                                                                          0,
                                                                          18,
                                                                        ),
                                                                    spreadRadius:
                                                                        2,
                                                                  ),
                                                                ]
                                                              : [],
                                                        ),
                                                        child: Transform.rotate(
                                                          angle:
                                                              introRotate +
                                                              floatRot,
                                                          child: Stack(
                                                            clipBehavior:
                                                                Clip.none,
                                                            children: [
                                                              if (isSelected)
                                                                Positioned(
                                                                  left: -3,
                                                                  top: -3,
                                                                  right: -3,
                                                                  bottom: -3,
                                                                  child: Container(
                                                                    decoration: BoxDecoration(
                                                                      borderRadius:
                                                                          BorderRadius.circular(
                                                                            4,
                                                                          ),
                                                                      boxShadow: [
                                                                        BoxShadow(
                                                                          color: _theme.glowColor.withOpacity(
                                                                            0.7 *
                                                                                spotlightVal,
                                                                          ),
                                                                          blurRadius:
                                                                              16,
                                                                          spreadRadius:
                                                                              2,
                                                                        ),
                                                                      ],
                                                                      border: Border.all(
                                                                        color: _theme
                                                                            .accent
                                                                            .withOpacity(
                                                                              0.8 *
                                                                                  spotlightVal,
                                                                            ),
                                                                        width:
                                                                            2,
                                                                      ),
                                                                    ),
                                                                  ),
                                                                ),
                                                              card.imageUrl !=
                                                                          null ||
                                                                      card.imageBase64 !=
                                                                          null
                                                                  ? _buildPhotoCard(
                                                                      card,
                                                                      pw,
                                                                      ph,
                                                                      onFill: () =>
                                                                          _replaceCardImage(
                                                                            index,
                                                                          ),
                                                                    )
                                                                  : _buildSpecialTextCard(
                                                                      text: card
                                                                          .text!,
                                                                      style: card
                                                                          .style,
                                                                      textColor:
                                                                          Color(
                                                                            card.textColor,
                                                                          ),
                                                                      paperColor:
                                                                          Color(
                                                                            card.paperColor,
                                                                          ),
                                                                      w: pw,
                                                                      h: ph,
                                                                      neonFlicker:
                                                                          neonFlicker,
                                                                    ),
                                                            ],
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              );
                                            }),
                                          );
                                        },
                                      ),
                                      // 파티클
                                      Positioned.fill(
                                        child: ParticleOverlay(
                                          mood: _currentMood,
                                          accent: _theme.accent,
                                          accent2: _theme.accent2,
                                        ),
                                      ),
                                      // ★ bloom (HTML: mix-blend-mode:screen)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: AnimatedBuilder(
                                            animation:
                                                _moodTransitionController,
                                            builder: (_, __) => ColorFiltered(
                                              colorFilter: ColorFilter.mode(
                                                Colors.transparent,
                                                BlendMode.screen,
                                              ),
                                              child: CustomPaint(
                                                painter: _BloomPainter(
                                                  color: _theme.accent,
                                                  opacity: 0.55,
                                                ),
                                                size: Size.infinite,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // ★ vignette (inset 방식 - 가장자리만 어둡게)
                                      Positioned.fill(
                                        child: IgnorePointer(
                                          child: DecoratedBox(
                                            decoration: BoxDecoration(
                                              gradient: RadialGradient(
                                                radius: 1.1,
                                                colors: [
                                                  Colors.transparent,
                                                  _theme.vigColor.withOpacity(
                                                    0.55,
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                      // ★ 상단 유리 반사광
                                      Positioned(
                                        top: 0,
                                        left: 0,
                                        right: 0,
                                        height: 80,
                                        child: IgnorePointer(
                                          child: Container(
                                            decoration: BoxDecoration(
                                              gradient: LinearGradient(
                                                begin: Alignment.topCenter,
                                                end: Alignment.bottomCenter,
                                                colors: [
                                                  Colors.white.withOpacity(
                                                    0.09,
                                                  ),
                                                  Colors.transparent,
                                                ],
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              if (selectedIndex != null &&
                                  selectedIndex! < cards.length)
                                ..._buildControls(
                                  cards[selectedIndex!],
                                  selectedIndex!,
                                  screenW,
                                  screenH,
                                ),
                              // ★ 무드 전환 트랜지션 — RepaintBoundary 밖, 맨 위
                              Positioned.fill(
                                child: AnimatedBuilder(
                                  animation: _moodTransitionController,
                                  builder: (context, _) => IgnorePointer(
                                    child:
                                        _moodTransitionController.value > 0.001
                                        ? CustomPaint(
                                            painter: MoodTransitionPainter(
                                              t: _moodTransitionController
                                                  .value,
                                              color: _theme.accent,
                                            ),
                                            size: Size.infinite,
                                          )
                                        : const SizedBox.shrink(),
                                  ),
                                ),
                              ),
                              // ★ 공유 보드 배너 (친구 링크 뷰)
                              if (_isSharedView && !_showQuiz)
                                _buildSharedBanner(),
                              // ★ DREAM OS 진단 오버레이 — 항상 최상단
                              if (_showBoardTour && !_showQuiz)
                                _buildBoardTour(),
                              if (_showQuiz)
                                DiagnosisScreen(
                                  palette: _diagPalette(_currentMood),
                                  paletteOf: _diagPalette,
                                  controller: _diagController,
                                  onResult: _onDiagResult,
                                  onBuild: _onDiagBuild,
                                  onClose: _onDiagClose,
                                ),
                            ],
                          ),
                        );
                      },
                    ),
                  );
  }

  // A / B — 기울어진 둥근 버튼 (콘솔 오른쪽 위)
  Widget _buildAbCluster() {
    return Transform.rotate(
      angle: -18 * pi / 180,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 22),
            child: RoundPadButton(
              label: 'B',
              color: _theme.accent,
              theme: _theme,
              onTap: () {
                if (!_showQuiz) _buttonBlip();
                _consoleB();
              },
            ),
          ),
          const SizedBox(width: 16),
          RoundPadButton(
            label: 'A',
            color: _theme.accent2,
            theme: _theme,
            onTap: () {
              if (!_showQuiz) _buttonBlip();
              _consoleA();
            },
          ),
        ],
      ),
    );
  }

  // A/B (+ 진단이 끝난 뒤에는 MENU) — 게임기처럼 단순하게
  Widget _buildRightDeck() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildAbCluster(),
        if (!_showQuiz) ...[
          const SizedBox(height: 22),
          _buildMenuPill(),
        ],
      ],
    );
  }

  Widget _buildMenuPill({bool tilt = true}) {
    final pill = PadPillButton(
      label: _isExporting ? 'SAVING…' : 'MENU',
      theme: _theme,
      onTap: () {
        _buttonBlip();
        _showMenuSheet();
      },
    );
    return tilt ? Transform.rotate(angle: -18 * pi / 180, child: pill) : pill;
  }

  // MENU — 큰 타일 5개 (추가 / 배경 / 무드 찾기 / 내보내기 / 새 보드)
  // 처음 열면(또는 ? 를 누르면) 각 타일이 무슨 일을 하는지 반투명 프레임으로 알려준다.
  Future<void> _showMenuSheet() async {
    final t = _theme;
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('menu_help_seen') ?? false;
    if (!mounted) return;
    final items = <({IconData icon, String label, String help, VoidCallback onTap})>[
      (
        icon: Icons.add_box_sharp,
        label: tr('추가', 'ADD'),
        help: tr('내 사진을 올리거나, 글귀 카드를 만들어요 (추천 문구도 있어요).', 'Upload your photo or make a text card (with suggested phrases).'),
        onTap: _showAddSheet,
      ),
      (
        icon: Icons.wallpaper_sharp,
        label: tr('배경', 'BG'),
        help: tr('보드의 배경 색이나 사진을 바꿔요.', 'Change the board background color or photo.'),
        onTap: _showBgDialog,
      ),
      (
        icon: Icons.psychology_sharp,
        label: tr('무드 찾기', 'MOOD QUIZ'),
        help: tr('질문 3개로 나에게 맞는 무드를 다시 찾아요.', 'Find the mood that fits you again with 3 questions.'),
        onTap: _startQuiz,
      ),
      (
        icon: Icons.ios_share_sharp,
        label: tr('내보내기', 'EXPORT'),
        help: tr('스토리용 이미지(9:16), 움직이는 스토리 영상, 고화질 보드 이미지를 만들어 저장하거나 공유해요.', 'Make a 9:16 story image, an animated story video or a high-res board image, then save or share it.'),
        onTap: _showExportSheet,
      ),
      (
        icon: Icons.restart_alt_sharp,
        label: tr('새 보드', 'NEW BOARD'),
        help: tr('지금 보드를 지우고 같은 무드의 새 보드로 바꿔요. (무드와 진단 결과는 그대로예요)', 'Clear this board and make a fresh one in the same mood. (Your mood and quiz result stay.)'),
        onTap: _confirmReset,
      ),
    ];
    var showHelp = !seen;
    if (!seen) {
      prefs.setBool('menu_help_seen', true);
    }
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.deviceBg2,
      constraints: const BoxConstraints(maxWidth: 560),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheet) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 22),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(
                    'MENU',
                    style: TextStyle(
                      fontFamily: 'PressStart2P',
                      fontSize: 11,
                      color: t.accent,
                      letterSpacing: 1,
                    ),
                  ),
                  const Spacer(),
                  InkWell(
                    borderRadius: BorderRadius.circular(16),
                    onTap: () => setSheet(() => showHelp = !showHelp),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: t.accent.withOpacity(.6)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.help_outline, size: 15, color: t.accent),
                          const SizedBox(width: 4),
                          Text(
                            showHelp ? tr('닫기', 'Close') : tr('설명 보기', 'Help'),
                            style: TextStyle(
                              fontFamily: 'Jua',
                              fontSize: 12,
                              color: t.textPrimary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              if (showHelp)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: t.accent.withOpacity(.7), width: 2),
                    color: Colors.white.withOpacity(.07),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final it in items)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 5),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(it.icon, size: 20, color: t.accent),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Text.rich(
                                  TextSpan(
                                    children: [
                                      TextSpan(
                                        text: '${it.label}  ',
                                        style: TextStyle(
                                          color: t.textPrimary,
                                          fontSize: 14,
                                        ),
                                      ),
                                      TextSpan(
                                        text: it.help,
                                        style: TextStyle(
                                          color: t.textSecondary,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                    ],
                                    style: const TextStyle(
                                      fontFamily: 'Jua',
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          TextButton(
                            onPressed: () {
                              Navigator.pop(ctx);
                              setState(() => _showBoardTour = true);
                            },
                            child: Text(
                              tr('보드 사용법 보기', 'How to use the board'),
                              style: TextStyle(
                                fontFamily: 'Jua',
                                fontSize: 13,
                                color: t.accent,
                              ),
                            ),
                          ),
                          const Spacer(),
                          ElevatedButton(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: t.accent,
                              foregroundColor: t.deviceBg,
                            ),
                            onPressed: () => setSheet(() => showHelp = false),
                            child: Text(
                              tr('알겠어요', 'Got it'),
                              style: const TextStyle(fontFamily: 'Jua'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                )
              else
              LayoutBuilder(
                builder: (context, c) {
                  const gap = 12.0;
                  final w = (c.maxWidth - gap * 2) / 3;
                  return Wrap(
                    spacing: gap,
                    runSpacing: gap,
                    children: [
                      for (final it in items)
                        InkWell(
                          borderRadius: BorderRadius.circular(16),
                          onTap: () {
                            Navigator.pop(ctx);
                            Future.microtask(it.onTap);
                          },
                          child: Container(
                            width: w,
                            padding: const EdgeInsets.symmetric(vertical: 18),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: t.accent.withOpacity(.35)),
                              color: Colors.white.withOpacity(.04),
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(it.icon, size: 30, color: t.accent),
                                const SizedBox(height: 10),
                                Text(
                                  it.label,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontFamily: 'Jua',
                                    fontSize: 16,
                                    color: t.textPrimary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  );
                },
              ),
              const SizedBox(height: 14),
              Center(
                child: Text(
                  kVersionLabel,
                  style: TextStyle(
                    fontFamily: 'SpaceMono',
                    fontSize: 10,
                    letterSpacing: 1,
                    color: t.textSecondary.withOpacity(.7),
                  ),
                ),
              ),
            ],
          ),
        ),
        ),
      ),
    );
  }

  // ★ 넓은 화면: 버튼은 항상 보드 아래에 — [D-PAD] [ 무드 + MENU ] [A/B] 한 줄
  Widget _buildLandscapeControls() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        SizedBox(width: 150, child: Center(child: _build3DDPad())),
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              _buildMoodPills(),
              if (!_showQuiz) ...[
                const SizedBox(height: 14),
                _buildMenuPill(tilt: false),
              ],
            ],
          ),
        ),
        SizedBox(width: 150, child: Center(child: _buildAbCluster())),
      ],
    );
  }

  // ★ 세로(휴대폰) 화면: 무드 → [D-PAD + 버튼 3×3]. 좁으면 줄바꿈.
  Widget _buildGameButtons() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildMoodPills(),
        const SizedBox(height: 14),
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 16,
          runSpacing: 12,
          children: [_build3DDPad(), _buildRightDeck()],
        ),
      ],
    );
  }

  // 무드 pill — 한 줄, 넘치면 가로 스크롤(휴대폰), 남으면 가운데 정렬
  Widget _buildMoodPills() {
    if (!_quizDone || _showQuiz) return const SizedBox(height: 2);
    final dm = diagMoods[_currentMood];
    final pillRow = _buildMoodPillRow();
    if (dm == null) return pillRow;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        pillRow,
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Text(
            '${dm.emoji} ${dm.title} — ${dm.tag}',
            textAlign: TextAlign.center,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontFamily: 'Jua',
              fontFamilyFallback: const [kFullJuaFamily],
              fontSize: 12.5,
              height: 1.3,
              color: _theme.textSecondary,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMoodPillRow() {
    final pills = [
      for (final e in moodLabels.entries) _moodPillButton(e.key, e.value),
    ];
    return LayoutBuilder(
      builder: (context, c) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: c.maxWidth),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i < pills.length; i++) ...[
                if (i > 0) const SizedBox(width: 11),
                pills[i],
              ],
            ],
          ),
        ),
      ),
    );
  }

  // 선택지 시트 (ADD / EXPORT 공용)
  Future<void> _showChoiceSheet(
    String title,
    List<({IconData icon, String label, String sub, VoidCallback onTap})> items,
  ) {
    final t = _theme;
    return showModalBottomSheet<void>(
      context: context,
      backgroundColor: t.deviceBg2,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'PressStart2P',
                  fontSize: 11,
                  color: t.accent,
                  letterSpacing: 1,
                ),
              ),
              const SizedBox(height: 14),
              for (final it in items)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () {
                      Navigator.pop(ctx);
                      _buttonBlip();
                      it.onTap();
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: t.accent.withOpacity(.4)),
                        color: Colors.white.withOpacity(.04),
                      ),
                      child: Row(
                        children: [
                          Icon(it.icon, color: t.accent, size: 26),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  it.label,
                                  style: TextStyle(
                                    fontFamily: 'Jua',
                                    fontSize: 17,
                                    color: t.textPrimary,
                                  ),
                                ),
                                Text(
                                  it.sub,
                                  style: TextStyle(
                                    fontFamily: 'Jua',
                                    fontSize: 13,
                                    color: t.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _showAddSheet() => _showChoiceSheet('ADD', [
    (
      icon: Icons.add_photo_alternate_sharp,
      label: tr('사진 올리기', 'Upload a photo'),
      sub: tr('내 사진을 보드에 붙여요', 'Pin your own photo to the board'),
      onTap: _pickImage,
    ),
    (
      icon: Icons.title_sharp,
      label: tr('글귀 추가', 'Add text'),
      sub: tr('좋아하는 문장을 카드로 만들어요', 'Turn a line you love into a card'),
      onTap: () => _showTextDialog(),
    ),
  ]);

  Future<void> _showExportSheet() => _showChoiceSheet('EXPORT', [
    (
      icon: Icons.smartphone_sharp,
      label: tr('스토리 이미지 (9:16)', 'Story image (9:16)'),
      sub: tr('인스타 스토리에 딱 맞는 세로 이미지예요. 저장하거나 바로 공유해 보세요', 'A vertical image made for Instagram stories. Save it or share it right away'),
      onTap: _exportStory,
    ),
    (
      icon: Icons.movie_creation_outlined,
      label: tr('움직이는 스토리 (영상)', 'Animated story (video)'),
      sub: tr('반짝이는 5초 영상이에요. 스토리에 자유롭게 공유해 보세요', 'A sparkling 5-second video. Share it freely on your story'),
      onTap: _exportStoryVideo,
    ),
    (
      icon: Icons.image_sharp,
      label: tr('보드 이미지 (PNG)', 'Board image (PNG)'),
      sub: tr('고화질 보드를 2027 프레임에 담아 저장해요', 'Save a high-resolution board in a 2027 frame'),
      onTap: _exportAsPng,
    ),
  ]);

  // ★ Claude Design 스타일 pill 무드 버튼
  Widget _moodPillButton(String moodKey, String label) {
    final isActive = _currentMood == moodKey;
    final parts = label.split(' ');
    final emoji = parts.isNotEmpty ? parts[0] : '';
    final text = parts.length > 1 ? parts[1] : label;
    return GestureDetector(
      onTap: () => _applyMood(moodKey),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 300),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(30),
          color: isActive ? _theme.accent : _theme.buttonBg.withOpacity(0.6),
          border: Border.all(
            color: isActive
                ? _theme.accent
                : _theme.buttonBorder.withOpacity(0.5),
            width: 1.5,
          ),
          boxShadow: isActive
              ? [
                  BoxShadow(
                    color: _theme.glowColor,
                    blurRadius: 14,
                    spreadRadius: 1,
                  ),
                ]
              : [],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(emoji, style: const TextStyle(fontSize: 13)),
            const SizedBox(width: 5),
            Text(
              text,
              style: TextStyle(
                color: isActive ? _theme.screenBorder : _theme.textSecondary,
                fontSize: appLang.value == 'en' ? 11 : 13,
                fontFamily: appLang.value == 'en' ? 'SpaceMono' : 'Jua',
                fontFamilyFallback: const [kFullJuaFamily],
                fontWeight: FontWeight.bold,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ★ Claude Design D-PAD: 중앙 구슬 + 그라디언트 버튼
  Widget _build3DDPad() {
    const moveStep = 0.018;
    const size = 108.0;
    const arm = 38.0;
    const center = 32.0;
    return SizedBox(
      width: size,
      height: size,
      child: Stack(
        children: [
          // 가로 바
          Positioned(
            top: arm,
            left: 0,
            child: _dpadArm(width: size, height: center),
          ),
          // 세로 바
          Positioned(
            left: arm,
            top: 0,
            child: _dpadArm(width: center, height: size),
          ),
          // 방향 버튼
          Positioned(
            top: 0,
            left: arm,
            child: DPadButton3D(
              icon: Icons.keyboard_arrow_up,
              theme: _theme,
              onTap: () => _moveSelectedCard(0, -moveStep),
              size: center,
            ),
          ),
          Positioned(
            bottom: 0,
            left: arm,
            child: DPadButton3D(
              icon: Icons.keyboard_arrow_down,
              theme: _theme,
              onTap: () => _moveSelectedCard(0, moveStep),
              size: center,
            ),
          ),
          Positioned(
            left: 0,
            top: arm,
            child: DPadButton3D(
              icon: Icons.keyboard_arrow_left,
              theme: _theme,
              onTap: () => _moveSelectedCard(-moveStep, 0),
              size: center,
            ),
          ),
          Positioned(
            right: 0,
            top: arm,
            child: DPadButton3D(
              icon: Icons.keyboard_arrow_right,
              theme: _theme,
              onTap: () => _moveSelectedCard(moveStep, 0),
              size: center,
            ),
          ),
          // ★ 중앙 구슬 (Claude Design: radial gradient accent + glow)
          Center(
            child: AnimatedBuilder(
              animation: _neonController,
              builder: (_, __) => Container(
                width: center,
                height: center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: RadialGradient(
                    center: const Alignment(-0.35, -0.35),
                    radius: 0.8,
                    colors: [_theme.accent, _theme.buttonBg],
                  ),
                  boxShadow: [
                    BoxShadow(color: _theme.screenBorder, spreadRadius: 3),
                    BoxShadow(
                      color: _theme.glowColor.withOpacity(
                        0.4 + _neonController.value * 0.3,
                      ),
                      blurRadius: 10,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _dpadArm({required double width, required double height}) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 700),
      width: width,
      height: height,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(8),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [_theme.deviceBorder, _theme.buttonBg],
        ),
        boxShadow: [
          BoxShadow(color: _theme.buttonSide, offset: const Offset(0, 4)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // ★ 보드 로딩이 끝나면 인트로에 알린다 (HELLO 단계 진입 조건)
    if (!isLoading && !appReadyNotifier.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        appReadyNotifier.value = true;
      });
    }
    if (isLoading)
      return Scaffold(
        backgroundColor: _theme.deviceBg,
        body: Center(child: CircularProgressIndicator(color: _theme.accent)),
      );

    return Scaffold(
      // ★ Claude Design: page radial gradient (전체 배경)
      backgroundColor: Colors.transparent,
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 700),
        decoration: BoxDecoration(
          gradient: RadialGradient(
            center: const Alignment(0, -1.3),
            radius: 1.5,
            colors: [_theme.deviceBg, _theme.deviceBg2],
          ),
        ),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1760),
              child: Padding(
                padding: EdgeInsets.all(
                  MediaQuery.of(context).size.width < 600 ? 8 : 16,
                ),
                child: _buildConsole(),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ★ Claude Design: 게임기 본체 전체 (shell gradient + 나사 + 광택)
  Widget _buildConsole() {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 700),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(32),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          stops: const [0.0, 0.14, 1.0],
          colors: [_theme.deviceBorder, _theme.deviceBg, _theme.deviceBg2],
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.white.withOpacity(0.10),
            offset: const Offset(0, 2),
            blurRadius: 0,
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.45),
            offset: const Offset(0, -8),
            blurRadius: kLite ? 10 : 22,
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.55),
            offset: const Offset(0, 40),
            blurRadius: kLite ? 26 : 80,
          ),
          BoxShadow(color: Colors.white.withOpacity(0.05), spreadRadius: 1),
        ],
      ),
      child: Stack(
        children: [
          // ★ 플라스틱 광택 (상단 + 하단 하이라이트)
          Positioned.fill(
            child: IgnorePointer(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(32),
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    stops: const [0.0, 0.22, 0.78, 1.0],
                    colors: [
                      Colors.white.withOpacity(0.10),
                      Colors.transparent,
                      Colors.transparent,
                      Colors.black.withOpacity(0.18),
                    ],
                  ),
                ),
              ),
            ),
          ),
          // 나사 4개
          ..._buildScrews(),
          // 본체 콘텐츠
          Padding(
            padding: MediaQuery.of(context).size.width < 600
                ? const EdgeInsets.fromLTRB(12, 12, 12, 14)
                : const EdgeInsets.fromLTRB(22, 16, 22, 20),
            child: LayoutBuilder(
              builder: (context, box) {
                // 버튼은 항상 보드 아래. 넓으면 한 줄, 좁으면(휴대폰 세로) 두 줄로 쌓는다.
                final landscape =
                    box.maxWidth >= 720 && box.maxWidth >= box.maxHeight * 1.2;
                return Column(
                  mainAxisSize: MainAxisSize.max,
                  children: [
                    _buildGameHeader(),
                    Expanded(child: _buildBoardScreen()),
                    const SizedBox(height: 14),
                    landscape
                        ? _buildLandscapeControls()
                        : AnimatedSize(
                            duration: const Duration(milliseconds: 250),
                            curve: Curves.easeOut,
                            alignment: Alignment.topCenter,
                            child: _showQuiz
                                // 터치로는 카드를 직접 누르면 되므로 진단 화면을 넓게 쓴다.
                                ? const SizedBox(width: double.infinity)
                                : _buildGameButtons(),
                          ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  // ★ 나사 4개 (Claude Design 스타일 - radial gradient)
  List<Widget> _buildScrews() {
    const s = 9.0;
    const pad = 14.0;
    Widget screw(double? top, double? bottom, double? left, double? right) =>
        Positioned(
          top: top,
          bottom: bottom,
          left: left,
          right: right,
          child: Container(
            width: s,
            height: s,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              gradient: const RadialGradient(
                center: Alignment(-0.3, -0.3),
                radius: 0.8,
                colors: [Colors.white, Color(0x80000000)],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.5),
                  blurRadius: 1,
                  offset: const Offset(0, 1),
                ),
              ],
            ),
          ),
        );
    return [
      screw(pad, null, pad, null),
      screw(pad, null, null, pad),
      screw(null, pad, pad, null),
      screw(null, pad, null, pad),
    ];
  }

  Widget _buildPhotoCard(
    BoardCard card,
    double w,
    double h, {
    VoidCallback? onFill,
  }) {
    final bytes = card.imageBytes;
    Widget photo;
    if (bytes != null) {
      photo = Image.memory(
        bytes,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, e, st) => _placeholderTile(onTap: onFill),
      );
    } else if (!_hasAsset(card.imageUrl)) {
      photo = _placeholderTile(onTap: onFill);
    } else {
      photo = Image.asset(
        card.imageUrl!,
        fit: BoxFit.cover,
        gaplessPlayback: true,
        errorBuilder: (context, error, stackTrace) =>
            _placeholderTile(onTap: onFill),
      );
    }

    // 프레임 2: 깔끔한 둥근 프레임 (캡션 없음)
    if (card.frame == 5) {
      return Container(
        width: w,
        height: h + 24,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Colors.white.withOpacity(.85), width: 3),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: kLite ? 8 : 18,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(13),
          child: photo,
        ),
      );
    }

    // 프레임 0~4: 폴라로이드 + 장식(테이프, 마스킹테이프, 압정, 핀, 모서리 테이프)
    final polaroid = Container(
      width: w,
      height: h + 24,
      decoration: BoxDecoration(
        color: _theme.cardFrame,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: _theme.cardFrame, width: 4),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.55),
            blurRadius: kLite ? 8 : 14,
            offset: const Offset(3, 6),
          ),
        ],
      ),
      child: Column(
        children: [
          Expanded(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(1),
              child: SizedBox(width: double.infinity, child: photo),
            ),
          ),
          Container(
            height: 22,
            color: _theme.cardFrame,
            alignment: Alignment.centerLeft,
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                (card.imageBase64 == null && !_hasAsset(card.imageUrl))
                    ? '' // 아직 사진이 없는 빈 칸에는 글자를 넣지 않는다
                    : _moodCaption(card.imageUrl),
                softWrap: false,
                style: TextStyle(
                  color: _theme.accentDim,
                  fontSize: 7,
                  fontFamily: 'SpaceMono',
                  letterSpacing: 1.5,
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final seed = (card.imageUrl ?? card.imageBase64?.substring(0, 24) ?? '').hashCode.abs();
    final deco = _photoDeco(card.frame, w, seed);
    return Stack(clipBehavior: Clip.none, children: [polaroid, ...deco]);
  }

  /// 사진 위에 붙는 장식. [kind] 0 테이프, 1 마스킹테이프, 2 압정, 3 핀, 4 모서리 테이프.
  /// 크기는 카드 폭에 비례해서 작은 카드(휴대폰)에서도 과하게 커 보이지 않는다.
  List<Widget> _photoDeco(int kind, double w, int seed) {
    final k = (w / 150).clamp(.7, 1.15); // 테이프류
    final kp = (w / 150).clamp(1.0, 1.2); // 핀·압정은 작은 카드(휴대폰)에서도 줄이지 않는다
    // 압정 색은 무드에 어울리게: 포인트색 / 보조색 / 진주 / 금
    final tacks = [
      _theme.accent,
      _theme.accent2,
      Color.lerp(Colors.white, _theme.accent, .25)!,
      const Color(0xFFE7C873),
    ];
    const washi = [Color(0xFFF7B7C9), Color(0xFFB8E1F0), Color(0xFFFFE08A), Color(0xFFC9E8B8)];
    Widget tape(double width, double angle) => Transform.rotate(
      angle: angle,
      child: Container(
        width: width * k,
        height: 13 * k,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.58),
          boxShadow: const [
            BoxShadow(color: Color(0x33000000), blurRadius: 2, offset: Offset(0, 1)),
          ],
        ),
      ),
    );
    switch (kind) {
      case 1: // 마스킹테이프: 파스텔 줄무늬
        final c = washi[seed % washi.length];
        return [
          Positioned(
            top: -8 * k,
            left: w / 2 - 24 * k,
            child: Transform.rotate(
              angle: ((seed % 5) - 2) * .035,
              child: CustomPaint(
                size: Size(48 * k, 15 * k),
                painter: _WashiTapePainter(c),
              ),
            ),
          ),
        ];
      case 2: // 압정
        final c = tacks[seed % tacks.length];
        final d = 22 * kp;
        return [
          Positioned(
            top: -d / 2 + 3 * kp,
            left: w / 2 - d / 2,
            child: CustomPaint(size: Size(d, d), painter: _TackPainter(c)),
          ),
        ];
      case 3: // 핀: 무드마다 다른 모양 (별 / 꽃 / 금색 클립 / 네온 칩 / 위치 핀)
        final pk = kp * 1.3; // 핀은 테이프보다 존재감 있게
        double top, left;
        switch (_currentMood) {
          case 'wanderlust': // 위치 핀은 뾰족한 끝이 카드 윗변에 닿게
            top = -25 * pk;
            left = w / 2 - 12 * pk;
          case 'that_girl': // 클립은 윗변 왼쪽에 걸친다
            top = -14 * pk;
            left = w * .16;
          default:
            top = -12 * pk;
            left = w / 2 - 12 * pk;
        }
        return [
          Positioned(
            top: top,
            left: left,
            child: CustomPaint(
              size: Size(24 * pk, 28 * pk),
              painter: _MoodPinPainter(
                mood: _currentMood,
                c1: _theme.accent,
                c2: _theme.accent2,
                seed: seed,
              ),
            ),
          ),
        ];
      case 4: // 모서리 테이프 두 개
        return [
          Positioned(top: -2 * k, left: -10 * k, child: tape(30, -.72)),
          Positioned(top: -2 * k, right: -10 * k, child: tape(30, .72)),
        ];
      default: // 0: 가운데 테이프
        return [
          Positioned(top: -7 * k, left: w / 2 - 20 * k, child: tape(40, -.08)),
        ];
    }
  }

  // ★ 에셋 없는 환경용 플레이스홀더 타일 (Claude Design HTML의 cardTile 스타일)
  Widget _placeholderTile({VoidCallback? onTap}) {
    final tile = Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [_theme.accentDim, _theme.accent.withOpacity(0.55)],
        ),
      ),
      child: Stack(
        children: [
          Positioned.fill(
            child: CustomPaint(
              painter: _StripeTilePainter(color: Colors.black.withOpacity(0.10)),
            ),
          ),
          if (onTap != null)
            Center(
              child: LayoutBuilder(
                builder: (context, c) {
                  final side = (min(c.maxWidth, c.maxHeight) * .34).clamp(22.0, 56.0);
                  return Container(
                    width: side,
                    height: side,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.black.withOpacity(.28),
                      border: Border.all(color: Colors.white.withOpacity(.6)),
                    ),
                    child: Icon(
                      Icons.add_photo_alternate_outlined,
                      color: Colors.white.withOpacity(.9),
                      size: side * .56,
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
    if (onTap == null) return tile;
    return Semantics(
      button: true,
      label: tr('사진 넣기', 'Add a photo'),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: tile,
      ),
    );
  }

  // Claude Design 스타일 캡션 (무드별 사전 텍스트)
  static const _captionSets = {
    'manifestation': [
      'DREAM HOME',
      'FIRST CLASS',
      'NEW ERA',
      'ABUNDANCE',
      'GLOW UP',
      'ALIGNED',
      'STAGE LIGHT',
      'SOULMATE',
      'THE VIEW',
      'BOSS ERA',
    ],
    'soft_life': [
      'SLOW DAYS',
      'SOFT HOURS',
      'GOLDEN AGE',
      'REST MODE',
      'PURE JOY',
      'NOURISH',
      'PEACE OUT',
      'BLOOM',
    ],
    'that_girl': [
      '5 A.M',
      'DISCIPLINE',
      'HUSTLE MODE',
      'DEBT FREE',
      'LEVEL UP',
      'SHOW UP',
      'WORK HARD',
      'ALIGNED',
    ],
    'cyber_dream': [
      'SYSTEM ON',
      'ENTER VOID',
      'GLITCH ON',
      'CTRL+ALT',
      'NEON LIFE',
      'OVERRIDE',
      'UPLOAD',
      'BOOT UP',
    ],
    'wanderlust': [
      'KEEP MOVING',
      'OPEN ROADS',
      'NEW HORIZON',
      'WANDER ON',
      'EXPLORE',
      'DEPARTURE',
      'FLOW STATE',
      'ONWARDS',
    ],
  };

  // ── 글귀 추천 (영어 위주 + 한국어) ──
  static const Map<String, Map<String, List<String>>> _suggestionSets = {
    'common': {
      'en': [
        '2027 is my year',
        'Make it happen',
        'Slow progress is still progress',
        'Trust the timing',
        'Do it scared',
        'Become who I am meant to be',
        'Future me says thank you',
        'Dream it. Plan it. Do it.',
      ],
      'ko': [
        '2027, 내 해가 온다',
        '해내고 말 거야',
        '느려도 괜찮아, 가고 있으니까',
        '타이밍을 믿어',
        '미래의 내가 고마워할 거야',
        '꿈꾸고, 계획하고, 해내기',
      ],
    },
    'manifestation': {
      'en': [
        "It's already mine",
        'I attract what I am',
        'Main character era',
        'Say it. Believe it. Receive it.',
        'Big things are coming',
        'Claim it',
      ],
      'ko': ['이미 내 것이야', '말하는 대로 이뤄진다', '올해의 주인공은 나', '큰일이 오고 있어', '나는 끌어당긴다'],
    },
    'soft_life': {
      'en': [
        'Soft life, slow mornings',
        'Peace over everything',
        'Rest is productive',
        'Choose calm',
        'Bloom at my own pace',
        'Less rush, more joy',
      ],
      'ko': ['천천히, 나답게', '평온이 최고의 사치', '쉬는 것도 성장이야', '여유롭게 피어나는 중', '오늘도 충분해'],
    },
    'that_girl': {
      'en': [
        'Discipline is self-love',
        '1% better every day',
        'Show up for myself',
        'Consistency over motivation',
        'Small habits, big change',
        'Wake up. Work out. Glow up.',
      ],
      'ko': ['꾸준함이 실력이다', '매일 1%씩 성장', '나와의 약속 지키기', '작은 습관, 큰 변화', '갓생 살기 시작'],
    },
    'cyber_dream': {
      'en': [
        'Build the future',
        'Make it weird. Make it mine.',
        'Dream in neon',
        'Create something new',
        'Ideas become reality',
        'Imagination is my superpower',
      ],
      'ko': ['상상을 현실로', '나만의 길을 만든다', '미래를 짓는 중', '아이디어는 힘이다', '새로운 걸 만들자'],
    },
    'wanderlust': {
      'en': [
        'Collect moments, not things',
        'Say yes to the unknown',
        'Adventure awaits',
        'Not all who wander are lost',
        'Pack light, dream big',
        'Passport ready',
      ],
      'ko': ['낯선 곳에서 나를 만나기', '떠날 용기', '여권 준비 완료', '더 넓은 세상으로', '일단 떠나보자'],
    },
  };

  /// 현재 무드 + 공통 추천 중 [lang]('en'|'ko') 문구를 섞어 [n]개 뽑는다.
  List<String> _pickSuggestions(String lang, {int n = 6}) {
    final pool = <String>[
      ...?_suggestionSets[_currentMood]?[lang],
      ...?_suggestionSets['common']?[lang],
    ]..shuffle(Random());
    return pool.take(n).toList();
  }

  String _moodCaption(String? imageUrl) {
    if (imageUrl == null) return '';
    final set = _captionSets[_currentMood] ?? _captionSets['manifestation']!;
    final idx = imageUrl.hashCode.abs() % set.length;
    return set[idx];
  }

  void _showTextDialog({int? editIndex}) {
    ensureFullJua(); // 추천 문구·입력에 쓰이는 한글 글자 보장
    final isEdit = editIndex != null;
    final card = isEdit ? cards[editIndex] : null;
    final controller = TextEditingController(text: card?.text ?? '');
    CardStyle selectedStyle = card?.style ?? CardStyle.torn;
    Color selectedPaperColor = Color(card?.paperColor ?? 0xFFF5F0E8);
    Color selectedTextColor = Color(card?.textColor ?? 0xFF1a1a1a);
    // 추천 문구: 영어 기본, 한국어 전환 가능
    String sugLang = 'en';
    List<String> sugShown = _pickSuggestions(sugLang);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: _theme.deviceBg,
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 600),
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEdit ? tr('글귀 수정', 'EDIT TEXT') : tr('글귀 추가', 'ADD TEXT'),
                  style: TextStyle(
                    color: _theme.textPrimary,
                    fontSize: 14,
                    fontFamily: 'Jua',
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 20),
                LayoutBuilder(
                  builder: (ctx2, box) {
                    // 폰 폭에서는 미리보기를 위로 올려 한 열로 쌓는다.
                    final narrow = box.maxWidth < 480;
                    final editor = Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TextField(
                            controller: controller,
                            style: TextStyle(color: _theme.textPrimary),
                            maxLines: 4,
                            onChanged: (_) => setDialogState(() {}),
                            decoration: InputDecoration(
                              hintText: tr('글귀를 입력하세요', 'Enter text...'),
                              hintStyle: TextStyle(color: _theme.textSecondary),
                              enabledBorder: OutlineInputBorder(
                                borderSide: BorderSide(
                                  color: _theme.buttonBorder,
                                ),
                              ),
                              focusedBorder: OutlineInputBorder(
                                borderSide: BorderSide(color: _theme.accent),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Text(
                                tr('추천 문구', 'SUGGESTIONS'),
                                style: TextStyle(
                                  color: _theme.textSecondary,
                                  fontSize: 11,
                                  fontFamily: 'Jua',
                                ),
                              ),
                              const Spacer(),
                              for (final l in const ['en', 'ko']) ...[
                                GestureDetector(
                                  onTap: () => setDialogState(() {
                                    sugLang = l;
                                    sugShown = _pickSuggestions(l);
                                  }),
                                  child: Container(
                                    margin: const EdgeInsets.only(left: 6),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 9,
                                      vertical: 3,
                                    ),
                                    decoration: BoxDecoration(
                                      color: sugLang == l
                                          ? _theme.accent
                                          : Colors.transparent,
                                      border: Border.all(
                                        color: sugLang == l
                                            ? _theme.accent
                                            : _theme.buttonBorder,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      l == 'en' ? 'EN' : '한국어',
                                      style: TextStyle(
                                        color: sugLang == l
                                            ? _theme.deviceBg
                                            : _theme.textPrimary,
                                        fontSize: 10,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                              const SizedBox(width: 4),
                              IconButton(
                                tooltip: tr('다른 추천', 'Shuffle'),
                                visualDensity: VisualDensity.compact,
                                padding: EdgeInsets.zero,
                                constraints: const BoxConstraints(
                                  minWidth: 30,
                                  minHeight: 30,
                                ),
                                icon: Icon(
                                  Icons.casino_outlined,
                                  size: 18,
                                  color: _theme.accent,
                                ),
                                onPressed: () => setDialogState(
                                  () => sugShown = _pickSuggestions(sugLang),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: [
                              for (final sug in sugShown)
                                GestureDetector(
                                  onTap: () => setDialogState(() {
                                    controller.text = sug;
                                    controller.selection =
                                        TextSelection.collapsed(
                                          offset: sug.length,
                                        );
                                  }),
                                  child: Container(
                                    constraints: const BoxConstraints(
                                      maxWidth: 260,
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: _theme.accent.withOpacity(0.12),
                                      border: Border.all(
                                        color: _theme.accent.withOpacity(0.5),
                                      ),
                                      borderRadius: BorderRadius.circular(14),
                                    ),
                                    child: Text(
                                      sug,
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: _theme.textPrimary,
                                        fontSize: 11,
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Text(
                            tr('스타일', 'STYLE'),
                            style: TextStyle(
                              color: _theme.textSecondary,
                              fontSize: 11,
                              fontFamily: 'Jua',
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 6,
                            children: CardStyle.values.map((s) {
                              final isSel = selectedStyle == s;
                              return GestureDetector(
                                onTap: () =>
                                    setDialogState(() => selectedStyle = s),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSel
                                        ? _theme.accent
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: isSel
                                          ? _theme.accent
                                          : _theme.buttonBorder,
                                    ),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    styleLabels[s]!,
                                    style: TextStyle(
                                      color: isSel
                                          ? _theme.deviceBg
                                          : _theme.textPrimary,
                                      fontSize: 11,
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            tr('글자 색', 'TEXT COLOR'),
                            style: TextStyle(
                              color: _theme.textSecondary,
                              fontSize: 11,
                              fontFamily: 'Jua',
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 6,
                            runSpacing: 6,
                            children: presetTextColors
                                .map(
                                  (c) => GestureDetector(
                                    onTap: () => setDialogState(
                                      () => selectedTextColor = c,
                                    ),
                                    child: Container(
                                      width: 24,
                                      height: 24,
                                      decoration: BoxDecoration(
                                        color: c,
                                        shape: BoxShape.circle,
                                        border: Border.all(
                                          color: selectedTextColor == c
                                              ? _theme.accent
                                              : Colors.grey.withOpacity(0.4),
                                          width: 2,
                                        ),
                                      ),
                                      child: selectedTextColor == c
                                          ? Icon(
                                              Icons.check,
                                              size: 12,
                                              color: c.computeLuminance() > 0.5
                                                  ? Colors.black
                                                  : Colors.white,
                                            )
                                          : null,
                                    ),
                                  ),
                                )
                                .toList(),
                          ),
                        ],
                      );
                    final preview = Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          tr('미리보기', 'PREVIEW'),
                          style: TextStyle(
                            color: _theme.textSecondary,
                            fontSize: 11,
                            fontFamily: 'Jua',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          width: 160,
                          height: 200,
                          color: _theme.deviceBg2,
                          child: Center(
                            child: _buildSpecialTextCard(
                              text: controller.text.isEmpty
                                  ? tr('미리보기', 'Preview')
                                  : controller.text,
                              style: selectedStyle,
                              textColor: selectedTextColor,
                              paperColor: selectedPaperColor,
                              w: 150,
                              h: 80,
                              neonFlicker: 1.0,
                            ),
                          ),
                        ),
                      ],
                    );
                    return narrow
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [preview, const SizedBox(height: 14), editor],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: editor),
                              const SizedBox(width: 16),
                              preview,
                            ],
                          );
                  },
                ),
                const SizedBox(height: 20),
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(ctx),
                      child: Text(
                        tr('취소', 'CANCEL'),
                        style: TextStyle(color: _theme.textSecondary),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _theme.accent,
                      ),
                      onPressed: () {
                        if (controller.text.isNotEmpty) {
                          final rng = Random();
                          int? newIndex;
                          setState(() {
                            if (isEdit) {
                              cards[editIndex].text = controller.text;
                              cards[editIndex].style = selectedStyle;
                              cards[editIndex].paperColor =
                                  selectedPaperColor.value;
                              cards[editIndex].textColor =
                                  selectedTextColor.value;
                            } else {
                              cards.add(
                                BoardCard(
                                  text: controller.text,
                                  xRatio: 0.05,
                                  yRatio: 0.05,
                                  widthRatio: 0.13,
                                  heightRatio: 0.09,
                                  rotation: (rng.nextDouble() - 0.5) * 0.3,
                                  style: selectedStyle,
                                  paperColor: selectedPaperColor.value,
                                  textColor: selectedTextColor.value,
                                ),
                              );
                              _floatOffsets.add(rng.nextDouble() * pi * 2);
                              newIndex = cards.length - 1;
                            }
                          });
                          _saveBoard();
                          if (newIndex != null)
                            _triggerSpawnAnimation(newIndex!);
                        }
                        Navigator.pop(ctx);
                      },
                      child: Text(
                        isEdit ? tr('저장', 'SAVE') : tr('추가', 'ADD'),
                        style: TextStyle(
                          color: _theme.deviceBg,
                          fontFamily: 'Jua',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            ),
          ),
        ),
      ),
    );
  }

  void _showBgDialog() {
    BgType selectedType = background.type;
    Color selectedColor1 = Color(background.color1);
    Color selectedColor2 = Color(background.color2);
    Color selectedColor3 = Color(background.color3);
    bool useColor3 = background.useColor3;
    double patternSize = background.patternSize;
    String? selectedImageBase64 = background.imageBase64;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: _theme.deviceBg,
          insetPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 20),
          child: Container(
            constraints: const BoxConstraints(maxWidth: 520),
            padding: const EdgeInsets.all(20),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'BACKGROUND',
                    style: TextStyle(
                      color: _theme.textPrimary,
                      fontSize: 14,
                      fontFamily: 'SpaceMono',
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 16),
                  GestureDetector(
                    onTap: () async {
                      final result = await FilePicker.pickFiles(
                        type: FileType.image,
                        allowMultiple: false,
                        withData: true,
                      );
                      if (result != null) {
                        final bytes = result.files.first.bytes;
                        if (bytes != null) {
                          final prep = await _prepPhoto(bytes, maxSide: 1600);
                          setDialogState(() {
                            selectedType = BgType.image;
                            selectedImageBase64 = prep?.b64 ?? base64Encode(bytes);
                          });
                        }
                      }
                    },
                    child: Container(
                      height: 44,
                      decoration: BoxDecoration(
                        color: _theme.buttonBg,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: _theme.buttonBorder),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.wallpaper,
                            color: _theme.textPrimary,
                            size: 18,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            selectedType == BgType.image &&
                                    selectedImageBase64 != null
                                ? 'Image uploaded ✓'
                                : 'Upload Image',
                            style: TextStyle(
                              color: _theme.textPrimary,
                              fontSize: 12,
                              fontFamily: 'SpaceMono',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'PATTERN',
                    style: TextStyle(
                      color: _theme.textSecondary,
                      fontSize: 11,
                      fontFamily: 'SpaceMono',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: BgType.values.where((t) => t != BgType.image).map(
                      (t) {
                        final isSel = selectedType == t;
                        return GestureDetector(
                          onTap: () => setDialogState(() => selectedType = t),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            decoration: BoxDecoration(
                              color: isSel ? _theme.accent : _theme.buttonBg,
                              border: Border.all(
                                color: isSel
                                    ? _theme.accent
                                    : _theme.buttonBorder,
                              ),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              bgTypeLabels[t]!,
                              style: TextStyle(
                                color: isSel
                                    ? _theme.deviceBg
                                    : _theme.textPrimary,
                                fontSize: 11,
                                fontFamily: 'SpaceMono',
                              ),
                            ),
                          ),
                        );
                      },
                    ).toList(),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'PRESETS',
                    style: TextStyle(
                      color: _theme.textSecondary,
                      fontSize: 11,
                      fontFamily: 'SpaceMono',
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    height: 56,
                    child: ListView.builder(
                      scrollDirection: Axis.horizontal,
                      itemCount: bgPresets.length,
                      itemBuilder: (ctx, i) {
                        final presetBg = bgPresets[i]['bg'] as BoardBackground;
                        return GestureDetector(
                          onTap: () => setDialogState(() {
                            selectedType = presetBg.type;
                            selectedColor1 = Color(presetBg.color1);
                            selectedColor2 = Color(presetBg.color2);
                            selectedColor3 = Color(presetBg.color3);
                            useColor3 = presetBg.useColor3;
                            patternSize = presetBg.patternSize;
                            selectedImageBase64 = null;
                          }),
                          child: Container(
                            width: 52,
                            height: 52,
                            margin: const EdgeInsets.only(right: 8),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: _theme.buttonBorder),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(5),
                              child: CustomPaint(
                                size: const Size(52, 52),
                                painter: BackgroundPainter(presetBg),
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'PREVIEW',
                    style: TextStyle(
                      color: _theme.textSecondary,
                      fontSize: 11,
                      fontFamily: 'SpaceMono',
                    ),
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 80,
                      width: double.infinity,
                      child:
                          selectedType == BgType.image &&
                              selectedImageBase64 != null
                          ? Image.memory(
                              base64Decode(selectedImageBase64!),
                              fit: BoxFit.cover,
                            )
                          : CustomPaint(
                              size: const Size(double.infinity, 80),
                              painter: BackgroundPainter(
                                BoardBackground(
                                  type: selectedType,
                                  color1: selectedColor1.value,
                                  color2: selectedColor2.value,
                                  color3: selectedColor3.value,
                                  useColor3: useColor3,
                                  patternSize: patternSize,
                                ),
                              ),
                            ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: Text(
                          'CANCEL',
                          style: TextStyle(color: _theme.textSecondary),
                        ),
                      ),
                      const SizedBox(width: 8),
                      ElevatedButton(
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _theme.accent,
                        ),
                        onPressed: () {
                          setState(() {
                            background = BoardBackground(
                              type: selectedType,
                              color1: selectedColor1.value,
                              color2: selectedColor2.value,
                              color3: selectedColor3.value,
                              useColor3: useColor3,
                              patternSize: patternSize,
                              imageBase64: selectedImageBase64,
                            );
                          });
                          _saveBoard();
                          Navigator.pop(ctx);
                        },
                        child: Text(
                          'APPLY',
                          style: TextStyle(
                            color: _theme.deviceBg,
                            fontFamily: 'SpaceMono',
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ★ 좁은 화면(휴대폰)에서 카드 폭이 줄어도 글자가 잘리지 않도록,
  // 최소 기준 크기로 그린 뒤 비율을 유지한 채 축소한다.
  Widget _buildSpecialTextCard({
    required String text,
    required CardStyle style,
    required Color textColor,
    required Color paperColor,
    required double w,
    required double h,
    required double neonFlicker,
  }) {
    const minW = 150.0, minH = 60.0;
    if (w >= minW && h >= minH) {
      return _buildSpecialTextCardRaw(
        text: text,
        style: style,
        textColor: textColor,
        paperColor: paperColor,
        w: w,
        h: h,
        neonFlicker: neonFlicker,
      );
    }
    return SizedBox(
      width: w,
      height: h,
      child: FittedBox(
        fit: BoxFit.contain,
        child: _buildSpecialTextCardRaw(
          text: text,
          style: style,
          textColor: textColor,
          paperColor: paperColor,
          w: max(w, minW),
          h: max(h, minH),
          neonFlicker: neonFlicker,
        ),
      ),
    );
  }

  Widget _buildSpecialTextCardRaw({
    required String text,
    required CardStyle style,
    required Color textColor,
    required Color paperColor,
    required double w,
    required double h,
    required double neonFlicker,
  }) {
    if (style == CardStyle.textOnly)
      return SizedBox(
        width: w,
        height: h,
        child: Center(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.playfairDisplay(
              color: textColor,
              fontSize: 15,
              fontWeight: FontWeight.w800,
              letterSpacing: 2,
              shadows: [
                Shadow(color: Colors.black.withOpacity(0.8), blurRadius: 8),
              ],
            ),
          ),
        ),
      );
    if (style == CardStyle.stamp)
      return Container(
        width: w,
        height: h,
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          border: Border.all(color: paperColor, width: 3),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: GoogleFonts.playfairDisplay(
            color: textColor,
            fontSize: 13,
            fontWeight: FontWeight.w900,
            letterSpacing: 3,
          ),
        ),
      );
    if (style == CardStyle.handwritten)
      return Container(
        width: w,
        height: h,
        alignment: Alignment.center,
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: GoogleFonts.dancingScript(
            color: textColor,
            fontSize: 18,
            fontWeight: FontWeight.w700,
            shadows: [
              Shadow(color: Colors.black.withOpacity(0.6), blurRadius: 6),
            ],
          ),
        ),
      );
    if ([CardStyle.torn, CardStyle.tornMore, CardStyle.lined].contains(style))
      return SizedBox(
        width: w,
        height: h,
        child: CustomPaint(
          painter: TornPaperPainter(
            color: paperColor,
            seed: text.hashCode,
            style: style,
          ),
          child: Center(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                style == CardStyle.lined ? 36 : 12,
                16,
                12,
                12,
              ),
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  color: textColor,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5,
                  height: 1.4,
                ),
              ),
            ),
          ),
        ),
      );
    if (style == CardStyle.neon)
      return SizedBox(
        width: w,
        height: h,
        child: Center(
          child: Opacity(
            opacity: neonFlicker.clamp(0.15, 1.0),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                color: textColor,
                fontSize: 16,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
                shadows: [
                  Shadow(color: textColor.withOpacity(0.9), blurRadius: 4),
                  Shadow(color: textColor.withOpacity(0.7), blurRadius: 10),
                  Shadow(color: textColor.withOpacity(0.4), blurRadius: 20),
                  Shadow(color: textColor.withOpacity(0.2), blurRadius: 40),
                ],
              ),
            ),
          ),
        ),
      );
    if (style == CardStyle.hologram)
      return SizedBox(
        width: w,
        height: h,
        child: Center(
          child: ShaderMask(
            shaderCallback: (b) => const LinearGradient(
              colors: [
                Color(0xFFFF6EC7),
                Color(0xFFA78BFA),
                Color(0xFF60A5FA),
                Color(0xFF34D399),
                Color(0xFFFF6EC7),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ).createShader(b),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
                letterSpacing: 2,
              ),
            ),
          ),
        ),
      );
    if (style == CardStyle.bubble)
      return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: BackdropFilter(
          filter: ui.ImageFilter.blur(sigmaX: 8, sigmaY: 8),
          child: Container(
            width: w,
            height: h,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: Colors.white.withOpacity(0.25),
                width: 1.5,
              ),
            ),
            child: Center(
              child: Text(
                text,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  color: Colors.white.withOpacity(0.9),
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  shadows: [
                    Shadow(color: Colors.white.withOpacity(0.3), blurRadius: 8),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    if (style == CardStyle.outline)
      return SizedBox(
        width: w,
        height: h,
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                text,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeWidth = 1.5
                    ..color = textColor,
                ),
              ),
              Text(
                text,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 2,
                  color: Colors.transparent,
                ),
              ),
            ],
          ),
        ),
      );
    if (style == CardStyle.retro) {
      final sc = HSLColor.fromColor(textColor)
          .withLightness(
            (HSLColor.fromColor(textColor).lightness * 0.5).clamp(0.0, 1.0),
          )
          .toColor();
      return SizedBox(
        width: w,
        height: h,
        child: Center(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: GoogleFonts.playfairDisplay(
              color: textColor,
              fontSize: 16,
              fontWeight: FontWeight.w900,
              letterSpacing: 2,
              shadows: [
                Shadow(color: sc, offset: const Offset(1, 1)),
                Shadow(color: sc.withOpacity(0.8), offset: const Offset(2, 2)),
                Shadow(color: sc.withOpacity(0.6), offset: const Offset(3, 3)),
                Shadow(
                  color: Colors.black.withOpacity(0.4),
                  offset: const Offset(4, 4),
                  blurRadius: 2,
                ),
              ],
            ),
          ),
        ),
      );
    }
    if (style == CardStyle.glitch)
      return SizedBox(
        width: w,
        height: h,
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              Transform.translate(
                offset: const Offset(2.5, 0),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.playfairDisplay(
                    color: const Color(0xFF00FFFF).withOpacity(0.7),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                  ),
                ),
              ),
              Transform.translate(
                offset: const Offset(-2.5, 0),
                child: Text(
                  text,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.playfairDisplay(
                    color: const Color(0xFFFF0066).withOpacity(0.7),
                    fontSize: 15,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 2,
                  ),
                ),
              ),
              Text(
                text,
                textAlign: TextAlign.center,
                style: GoogleFonts.playfairDisplay(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 2,
                ),
              ),
            ],
          ),
        ),
      );
    if (style == CardStyle.chrome)
      return SizedBox(
        width: w,
        height: h,
        child: Center(
          child: ShaderMask(
            shaderCallback: (b) => const LinearGradient(
              colors: [
                Color(0xFFFFFFFF),
                Color(0xFF888888),
                Color(0xFFFFFFFF),
                Color(0xFF555555),
                Color(0xFFFFFFFF),
              ],
              stops: [0.0, 0.3, 0.5, 0.7, 1.0],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ).createShader(b),
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                color: Colors.white,
                fontSize: 16,
                fontWeight: FontWeight.w900,
                letterSpacing: 3,
              ),
            ),
          ),
        ),
      );
    if (style == CardStyle.rainbow)
      return Container(
        width: w,
        height: h,
        padding: const EdgeInsets.all(2),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(10),
          gradient: const LinearGradient(
            colors: [
              Color(0xFFFF6EC7),
              Color(0xFFA78BFA),
              Color(0xFF60A5FA),
              Color(0xFF34D399),
              Color(0xFFFBBF24),
              Color(0xFFFF6EC7),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        child: Container(
          decoration: BoxDecoration(
            color: const Color(0xFF0a0a0a),
            borderRadius: BorderRadius.circular(9),
          ),
          child: Center(
            child: Text(
              text,
              textAlign: TextAlign.center,
              style: GoogleFonts.playfairDisplay(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.5,
              ),
            ),
          ),
        ),
      );
    return SizedBox(
      width: w,
      height: h,
      child: Center(
        child: Text(text, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}

// ★ 무드 전환 시 카트리지 교체 느낌 - 암전 + 스캔라인
// 마스킹테이프: 파스텔 바탕 + 대각선 줄무늬, 양 끝은 살짝 톱니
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
    final stripe = Paint()..color = Colors.white.withOpacity(.45)..strokeWidth = 3;
    for (double x = -size.height; x < size.width + size.height; x += 9) {
      canvas.drawLine(Offset(x, size.height), Offset(x + size.height, 0), stripe);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_WashiTapePainter old) => old.color != color;
}

// 압정: 위에서 본 모습 — 바닥 링 + 볼록한 머리 + 반짝임 (22x22 기준)
class _TackPainter extends CustomPainter {
  _TackPainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 22);
    const c = Offset(11, 10);
    // 그림자
    canvas.drawCircle(
      c.translate(2.2, 3.4),
      8.4,
      Paint()
        ..color = Colors.black.withOpacity(kLite ? .32 : .3)
        ..maskFilter = kLite ? null : const MaskFilter.blur(BlurStyle.normal, 1.8),
    );
    // 바닥 링(어두운 가장자리)
    canvas.drawCircle(c, 8.6, Paint()..color = Color.lerp(color, Colors.black, .45)!);
    // 볼록한 머리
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
    // 반짝임
    canvas.drawOval(
      Rect.fromCenter(center: const Offset(7.6, 6.2), width: 4.2, height: 2.6),
      Paint()..color = Colors.white.withOpacity(.8),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(_TackPainter old) => old.color != color;
}

// 무드별 핀 (24x28 기준으로 그린 뒤 크기에 맞춰 늘린다)
//  manifestation: 금색 별 / soft_life: 꽃 / that_girl: 금색 클립
//  cyber_dream: 네온 칩 / wanderlust: 위치(지도) 핀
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

  void _soft(Canvas canvas, Path path, {Offset shift = const Offset(1.5, 2.5), double a = .3}) {
    canvas.drawPath(
      path.shift(shift),
      Paint()
        ..color = Colors.black.withOpacity(a)
        ..maskFilter = kLite ? null : const MaskFilter.blur(BlurStyle.normal, 1.4),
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
    canvas.drawCircle(const Offset(10.2, 9.6), 1.3, Paint()..color = Colors.white.withOpacity(.85));
    // 작은 반짝임 (무드 보조색)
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
    canvas.drawCircle(const Offset(11, 10.9), .9, Paint()..color = Colors.white.withOpacity(.8));
  }

  void _paintClip(Canvas canvas) {
    canvas.translate(12, 14);
    canvas.rotate(.25);
    canvas.translate(-12, -14);
    final path = Path()
      ..moveTo(8, 23)
      ..lineTo(8, 8)
      ..arcToPoint(const Offset(16, 8), radius: const Radius.circular(4), clockwise: true)
      ..lineTo(16, 20)
      ..arcToPoint(const Offset(11, 20), radius: const Radius.circular(2.5), clockwise: true)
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
          colors: [Color.lerp(c1, Colors.white, .55)!, c1, Color.lerp(c1, Colors.black, .3)!],
        ).createShader(const Rect.fromLTWH(7, 4, 10, 20)),
    );
  }

  void _paintChip(Canvas canvas) {
    const c = Offset(12, 12);
    // 네온 번짐
    canvas.drawRRect(
      RRect.fromRectAndRadius(Rect.fromCenter(center: c, width: 16, height: 16), const Radius.circular(4)),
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
    // 중앙 코어 + 모서리 픽셀(보조색)
    canvas.drawRect(
      Rect.fromCenter(center: c, width: 5, height: 5),
      Paint()..color = c1,
    );
    canvas.drawRect(
      Rect.fromCenter(center: c, width: 2, height: 2),
      Paint()..color = Colors.white.withOpacity(.9),
    );
    canvas.drawRect(const Rect.fromLTWH(15.4, 6, 1.8, 1.8), Paint()..color = c2);
  }

  void _paintMapPin(Canvas canvas) {
    final pin = Path()
      ..moveTo(12, 26)
      ..cubicTo(5.2, 18.6, 5.2, 14.5, 5.2, 9.5)
      ..arcToPoint(const Offset(18.8, 9.5), radius: const Radius.circular(6.8), clockwise: true)
      ..cubicTo(18.8, 14.5, 18.8, 18.6, 12, 26)
      ..close();
    _soft(canvas, pin);
    canvas.drawPath(
      pin,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color.lerp(c1, Colors.white, .45)!, c1, Color.lerp(c1, Colors.black, .35)!],
        ).createShader(const Rect.fromLTWH(5, 2, 14, 24)),
    );
    canvas.drawPath(
      pin,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7
        ..color = Color.lerp(c1, Colors.black, .5)!.withOpacity(.6),
    );
    canvas.drawCircle(const Offset(12, 9.5), 2.9, Paint()..color = Colors.white.withOpacity(.95));
    canvas.drawCircle(const Offset(12, 9.5), 2.9, Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = .6
      ..color = Color.lerp(c1, Colors.black, .4)!.withOpacity(.5));
    canvas.drawCircle(const Offset(8.8, 6.2), 1.1, Paint()..color = Colors.white.withOpacity(.5));
  }

  @override
  bool shouldRepaint(_MoodPinPainter old) =>
      old.mood != mood || old.c1 != c1 || old.c2 != c2 || old.seed != seed;
}

// ★ 플레이스홀더 타일의 대각선 스트라이프 (HTML repeating-linear-gradient 대응)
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
      canvas.drawLine(Offset(d, 0), Offset(d - size.height, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(covariant _StripeTilePainter old) => old.color != color;
}

class MoodTransitionPainter extends CustomPainter {
  final double t; // 0(평소) → 1(완전 암전) → 0(복귀)
  final Color color;
  MoodTransitionPainter({required this.t, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    if (t <= 0.001) return;
    final rect = Rect.fromLTWH(0, 0, size.width, size.height);

    // 암전 (검은 페이드)
    canvas.drawRect(
      rect,
      Paint()..color = Colors.black.withOpacity((t * 0.92).clamp(0.0, 0.92)),
    );

    // 스캔라인이 위에서 아래로 휙 지나가는 효과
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

    // 가는 가로 스캔라인 텍스처 (은은하게)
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
    // HTML: radial-gradient 60% 50% at 50% 6%, accent → transparent
    // mix-blend-mode: screen → 밝은 부분만 더해짐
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
    if (t < 0.6)
      return Curves.easeOut.transform(t / 0.6);
    else if (t < 0.75)
      return 1.0 + (t - 0.6) / 0.15 * 0.12;
    else if (t < 0.9)
      return 1.12 - (t - 0.75) / 0.15 * 0.16;
    else
      return 0.96 + (t - 0.9) / 0.1 * 0.04;
  }
}

/// 창작자 배경의 회로선 (x 는 1080 폭 기준, y 는 이미지 높이에 대한 비율)
const List<List<Offset>> _cyberTraces = [
  [Offset(0, 0.20), Offset(70, 0.20), Offset(118, 0.228), Offset(118, 0.31)],
  [Offset(0, 0.56), Offset(52, 0.56), Offset(52, 0.64), Offset(124, 0.682)],
  [Offset(1080, 0.34), Offset(1008, 0.34), Offset(962, 0.367), Offset(962, 0.45)],
  [Offset(1080, 0.70), Offset(1030, 0.70), Offset(1030, 0.63), Offset(958, 0.588)],
];

/// 내보내기 이미지의 무드별 꾸밈 (글꼴 · 배경 · 테두리)
class _ExportStyle {
  const _ExportStyle({
    required this.latin,
    required this.ko,
    required this.latinSpacing,
    required this.frame,
    required this.bg,
  });

  /// "2027", "VISION BOARD" 같은 영문 제목 글꼴
  final TextStyle Function(double size, Color color, List<Shadow>? shadows) latin;

  /// 한글 글꼴 (무드 이름·설명)
  final TextStyle Function(double size, Color color, FontWeight? weight) ko;
  final double latinSpacing;

  /// 테두리: 0 이중 금테, 1 얇은 테, 2 각진 테, 3 네온, 4 점선
  final int frame;

  /// 배경: 0 반짝이, 1 보케, 2 격자, 3 네온 점, 4 여행 경로
  final int bg;
}
