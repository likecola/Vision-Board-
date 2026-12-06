// 무드 테마와 보드 데이터 모델
part of '../main.dart';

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
