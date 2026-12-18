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
import 'countdown.dart';
import 'diagnosis.dart';
import 'analytics.dart';
import 'build_info.dart';
import 'diagnosis_data.dart';
import 'fonts.dart';
import 'intro.dart';
import 'web_synth.dart';

part 'src/models.dart';
part 'src/background_painters.dart';
part 'src/console_widgets.dart';
part 'src/particles.dart';
part 'src/card_painters.dart';
part 'src/export.dart';

// Share-link hash — captured in main() before Flutter's router overwrites the URL
String initialUrlHash = '';

/// True once the board has finished loading — condition for the intro's HELLO stage.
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
        // Korean characters missing from the bundled font are filled in from the full Jua font (downloaded).
        fontFamilyFallback: const [kFullJuaFamily],
      ),
      home: const IntroGate(),
    );
  }
}

/// Gate that shows the intro over the app.
/// - Visitors arriving via a share link (#b=) skip the intro and see the board right away.
/// - Only returning visitors (intro_seen) can use SKIP (▸▸) / the S key.
/// - Pressing A (start quiz) opens quiz mode and fades the intro out.
class IntroGate extends StatefulWidget {
  const IntroGate({super.key});

  @override
  State<IntroGate> createState() => _IntroGateState();
}

class _IntroGateState extends State<IntroGate> {
  final _pageKey = GlobalKey<_VisionBoardPageState>();
  // ?intro=0 skips the intro (for embedding / development)
  late bool _showIntro =
      !initialUrlHash.startsWith('#b=') &&
      Uri.base.queryParameters['intro'] != '0';
  bool _returning = false;
  // The board sits behind the opaque intro. Until the intro is done (or hands over to the quiz),
  // it is built but neither painted nor animated, which keeps phones smooth.
  late bool _holdBoard = _showIntro;

  @override
  void initState() {
    super.initState();
    SharedPreferences.getInstance().then((p) {
      if (mounted)
        setState(() => _returning = p.getBool('intro_seen') ?? false);
    });
  }

  Future<void> _markSeen() async {
    final p = await SharedPreferences.getInstance();
    await p.setBool('intro_seen', true);
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        Visibility(
          visible: !_holdBoard,
          maintainState: true,
          maintainAnimation: false,
          child: VisionBoardPage(key: _pageKey),
        ),
        if (_showIntro)
          IntroOverlay(
            appReady: appReadyNotifier,
            allowSkip: _returning,
            onStarted: _markSeen,
            onStartDiagnosis: () {
              setState(() => _holdBoard = false);
              _pageKey.currentState?._startQuiz();
            },
            onFinished: () => setState(() {
              _showIntro = false;
              _holdBoard = false;
            }),
          ),
      ],
    );
  }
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
  int? draggingIndex; // card being dragged (for the lift effect)
  int? spawnIndex; // card just added (for the spit-out entrance effect)
  bool isLoading = true;
  bool _animStarted = false;
  bool _isExporting = false;
  String _currentMood = 'manifestation';

  // Values at the start of a two-finger gesture (move · scale · rotate)
  double _gW0 = 0,
      _gH0 = 0,
      _gRot0 = 0,
      _gCx0 = 0,
      _gCy0 = 0,
      _gDx = 0,
      _gDy = 0;

  // Mood finder (quiz) state
  bool _showQuiz = false;
  String? _myResultMood; // saved quiz result of mine (for compatibility)
  final _diagController = DiagnosisController();

  // State when opened through an old share link
  bool _isSharedView = false;
  bool _sharedBannerOpen =
      true; // starts large, then collapses into a small button after a few seconds
  String? _sharedResultMood; // quiz result of the person who shared

  // Asset paths actually bundled. Missing images are not requested; a tile is drawn straight away (avoids 404s).
  Set<String> _assetKeys = const {};
  bool _hasAsset(String? path) => path != null && _assetKeys.contains(path);

  // Sound uses the WebSynth shared with the intro (lib/web_synth.dart)
  bool get _soundOn => WebSynth.instance.enabled;

  final GlobalKey _boardKey = GlobalKey();
  late AnimationController _introController;
  late AnimationController _floatController;
  late AnimationController _neonController;
  late AnimationController _spotlightController; // spotlight animation
  late AnimationController
  _selectScaleController; // selected-card enlarge animation
  late AnimationController
  _moodTransitionController; // mood-switch transition (cartridge swap feel)
  late AnimationController
  _spawnController; // new-card spit-out entrance animation
  late AnimationController _savePulseController; // screen pulse effect on save
  final List<double> _floatOffsets = [];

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
    // palette-based radial gradient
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

  // Mood button names — names that convey the feel at a glance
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
      // Light mode: stop the endless effects and leave things still.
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
    for (int i = 0; i < cards.length; i++) {
      _floatOffsets.add(rng.nextDouble() * pi * 2);
    }
  }

  void _startIntroAnimation() {
    if (_animStarted) return;
    _animStarted = true;
    _introController.reset();
    _introController.forward();
  }

  // ── Board touch handling (Instagram-story style) ──
  // One detector for the whole board. A touch grabs only the topmost card under
  // the finger (rotation-aware), the selected card gets priority, and a
  // two-finger pinch/twist works on the selected card wherever the fingers are.
  int? _gTarget;
  Offset? _dtPos;

  int? _hitCard(Offset p, double sw, double sh, {bool preferSelected = false}) {
    final unit = _unit(sw, sh);
    bool inside(int i, double pad) {
      final c = cards[i];
      final w = c.width(unit), h = c.height(unit) + 24;
      final dx = p.dx - (c.x(sw) + w / 2), dy = p.dy - (c.y(sh) + h / 2);
      final a = -c.rotation;
      final rx = dx * cos(a) - dy * sin(a), ry = dx * sin(a) + dy * cos(a);
      return rx.abs() <= w / 2 + pad && ry.abs() <= h / 2 + pad;
    }

    final sel = selectedIndex;
    if (preferSelected &&
        sel != null &&
        sel < cards.length &&
        inside(sel, 24)) {
      return sel;
    }
    for (var i = cards.length - 1; i >= 0; i--) {
      if (inside(i, 6)) return i;
    }
    return null;
  }

  /// A photo frame that has no picture yet (shows the dashed "add photo" tile).
  bool _isEmptySlot(BoardCard c) =>
      c.text == null && c.imageBytes == null && !_hasAsset(c.imageUrl);

  void _boardTap(Offset p, double sw, double sh) {
    final hit = _hitCard(p, sw, sh);
    if (hit != null && _isEmptySlot(cards[hit])) {
      // Tapping an empty frame opens the photo picker straight away.
      _replaceCardImage(hit);
      return;
    }
    _selectCard(hit == null || hit == selectedIndex ? null : hit);
  }

  void _boardDoubleTap(double sw, double sh) {
    final p = _dtPos;
    if (p == null) return;
    final hit = _hitCard(p, sw, sh);
    if (hit != null && cards[hit].text != null) _showTextDialog(editIndex: hit);
  }

  void _boardScaleStart(ScaleStartDetails d, double sw, double sh) {
    var t = _gTarget; // kept while fingers are added / lifted in one touch
    t ??= _hitCard(d.localFocalPoint, sw, sh, preferSelected: true);
    if (t == null && d.pointerCount >= 2) t = selectedIndex;
    if (t == null || t >= cards.length) return;
    _gTarget = t;
    final unit = _unit(sw, sh);
    final c = cards[t];
    _gW0 = c.width(unit);
    _gH0 = c.height(unit);
    _gRot0 = c.rotation;
    _gCx0 = c.x(sw) + _gW0 / 2;
    _gCy0 = c.y(sh) + (_gH0 + 24) / 2;
    _gDx = 0;
    _gDy = 0;
    setState(() => draggingIndex = t);
  }

  void _boardScaleUpdate(ScaleUpdateDetails d, double sw, double sh) {
    final t = _gTarget;
    if (t == null || t >= cards.length) return;
    final card = cards[t];
    final unit = _unit(sw, sh);
    setState(() {
      _gDx += d.focalPointDelta.dx;
      _gDy += d.focalPointDelta.dy;
      var w = _gW0, h = _gH0;
      if (d.pointerCount >= 2) {
        // Two fingers: spread to enlarge, pinch to shrink, twist to rotate
        final k = d.scale.clamp(.3, 4.0);
        w = (_gW0 * k).clamp(unit * .06, unit * .9);
        h = (_gH0 * k).clamp(unit * .03, unit * .9);
        card.widthRatio = w / unit;
        card.heightRatio = h / unit;
        card.rotation = _gRot0 + d.rotation;
      }
      card.xRatio = ((_gCx0 + _gDx - w / 2) / sw).clamp(0.0, 1.0);
      card.yRatio = ((_gCy0 + _gDy - (h + 24) / 2) / sh).clamp(0.0, 1.0);
    });
  }

  void _boardScaleEnd(ScaleEndDetails d) {
    // pointerCount > 0: a finger was added or lifted and the gesture restarts.
    if (d.pointerCount == 0) {
      _gTarget = null;
      setState(() => draggingIndex = null);
    }
    _saveBoard();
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

  // Trigger the "spit-out" entrance animation when a new card is added
  void _triggerSpawnAnimation(int index) {
    setState(() => spawnIndex = index);
    _spawnController.forward(from: 0).then((_) {
      if (mounted) setState(() => spawnIndex = null);
    });
  }

  // Move a card with the D-PAD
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

    // When opened via a share link (#b=), show the shared board first
    if (_loadFromHash()) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Future.delayed(const Duration(milliseconds: 100), () {
          if (mounted) _startIntroAnimation();
        });
      });
      return;
    }

    final savedBg = prefs.getString('board_background');
    if (savedBg != null) {
      background = BoardBackground.fromJson(jsonDecode(savedBg));
    }
    // The mood (console skin) is restored together with the board
    final savedMood = prefs.getString('current_mood');
    if (savedMood != null && moodThemes.containsKey(savedMood)) {
      _currentMood = savedMood;
    }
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
    // While viewing a share link, don't overwrite the visitor's own board
    if (_isSharedView) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      'board_cards',
      jsonEncode(cards.map((c) => c.toJson()).toList()),
    );
    await prefs.setString('board_background', jsonEncode(background.toJson()));
    await prefs.setString('current_mood', _currentMood);
  }

  // Remember where the board was last drawn (in 1080 coordinates) so the animated story video knows the board area.
  Rect _storyBoardRect = Rect.zero;
  double _storyBoardRadius = 0;

  // Mood finder (quiz) — hooks up DiagnosisScreen from lib/diagnosis.dart

  bool _showBoardTour = false;
  // Show the mood buttons only after the quiz is finished or skipped (at first, just the default board)
  bool _quizDone = false;

  void _startQuiz() {
    _selectCard(null);
    setState(() => _showQuiz = true);
  }

  Future<void> _onDiagResult(String mood, Map<String, int> scores) async {
    WebSynth.instance.moodChime(mood);
    track('quiz-done/$mood');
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
    // Once my board is made, explain how to use it with a translucent frame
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

  /// Right after my board is made — explain each feature at once with a translucent frame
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
                          style: const TextStyle(
                            fontFamily: 'Jua',
                            fontSize: 15,
                          ),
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
    // The mood buttons appear and the board shrinks a little, so pull cards that stick out back inside.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _fitCardsInside()) _saveBoard();
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('quiz_done', true);
  }

  DiagPalette _diagPalette(String mood) {
    final t = moodThemes[mood] ?? _theme;
    // The quiz screen sits on a dark background, so always use a light text color instead of the theme's
    // (so it stays readable even in the bright SOFT theme) and mix in only a little of the mood color.
    return DiagPalette(
      accent: Color.lerp(t.accent, Colors.white, .12)!,
      accent2: t.accent2,
      text: Color.lerp(Colors.white, t.accent, .1)!,
      muted: Color.lerp(Colors.white, t.accent, .4)!.withOpacity(.72),
      bg: Color.lerp(const Color(0xFF0B0814), t.accent, .14)!,
      glow: t.glowColor,
    );
  }

  // Console A / B — quiz controls during the quiz; select-move / release cards on the board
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

  // Opens an old share link (#b=...). No new links are made; only links already out there are read.
  // (Photos are not stored in the link, so they show up as empty photo slots.)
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
        if (bgJson is Map<String, dynamic>) {
          background = BoardBackground.fromJson(bgJson);
        }
        isLoading = false;
      });
      _initFloatOffsets();
      _updateFloatSpeed();
      // After a few seconds the banner collapses into a small button so it doesn't cover the board
      Future.delayed(const Duration(seconds: 6), () {
        if (mounted && _isSharedView) setState(() => _sharedBannerOpen = false);
      });
      return true;
    } catch (_) {
      return false;
    }
  }

  // "Make mine too" from the shared view — remove the hash and start my own quiz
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

    // Cartridge-swap transition
    // 1. blackout (350ms) → 2. swap contents → 3. brighten (350ms) → 4. intro animation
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
    // If the board hasn't been drawn yet, its real size is unknown → build again once the size is set.
    _relayoutPending = _boardW <= 0 || _boardH <= 0;
    final newCards = _buildMoodCards('manifestation', Random(56));
    setState(() => cards = newCards);
    _saveBoard();
  }

  bool _relayoutPending = false;
  Size _fitSize = Size.zero;

  /// Called when the board size is set or changes (the board's LayoutBuilder).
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
    // Fit only once on first load. (If it ran on every window resize, just rotating the device would
    // keep shrinking and saving the cards, so otherwise it runs only right before export.)
    if (_fitSize == Size.zero) {
      _fitSize = Size(w, h);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _fitCardsInside()) _saveBoard();
      });
    }
  }

  /// Keeps cards from being cut off outside the board when the aspect ratio changes (phone↔computer, landscape↔portrait):
  /// cards larger than the board are shrunk, and cards sticking out are pulled inside.
  bool _fitCardsInside() {
    final bw = _boardW, bh = _boardH;
    if (bw <= 0 || bh <= 0 || cards.isEmpty) return false;
    final u = _unit(bw, bh);
    var any = false;
    for (final c in cards) {
      final photo = c.imageUrl != null || c.imageBase64 != null;
      var w = c.width(u), h = c.height(u) + (photo ? 24 : 0);
      final cs = cos(c.rotation).abs(), sn = sin(c.rotation).abs();
      var ew = w * cs + h * sn,
          eh = w * sn + h * cs; // rectangle occupied by a tilted card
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

  // Actual size of the board (updated by the board screen's LayoutBuilder)
  double _boardW = 0, _boardH = 0;

  /// Roomy, large layout: split the board into cells and place one slightly jittered card in each.
  /// Landscape 4×3, near-square 3×3, portrait (phone) 2×4. About a third are text cards.
  List<BoardCard> _buildMoodCards(String moodKey, Random rng) {
    final mq = MediaQuery.of(context).size;
    final bw = _boardW > 0 ? _boardW : max(320.0, mq.width - 440);
    final bh = _boardH > 0 ? _boardH : max(300.0, mq.height - 200);
    final aspect = bw / bh;
    final u = _unit(bw, bh); // base for the card size ratio (same as rendering)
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
    final textSlots = (List.generate(
      slots,
      (i) => i,
    )..shuffle(rng)).take(nText).toSet();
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
        // Fill most of the cell with a large position jitter, so neighbors overlap slightly.
        final asp = .9 + rng.nextDouble() * .25; // photo height / width
        final grow =
            .9 + rng.nextDouble() * .16; // vary the size a little per card
        final wPx = min(cellW * .92, (cellH * .84 - 24) / asp) * grow;
        final hPx = wPx * asp;
        final cx = baseX + jit(cellW * .34), cy = baseY + jit(cellH * .2);
        photos.add(
          BoardCard(
            imageUrl: images[pi++ % images.length],
            // Leave a margin so tilted cards don't touch the edges.
            xRatio: ((cx - wPx / 2) / bw).clamp(.03, .97 - wPx / bw),
            yRatio: ((cy - (hPx + 24) / 2) / bh).clamp(
              .04,
              .96 - (hPx + 24) / bh,
            ),
            widthRatio: wPx / u,
            heightRatio: hPx / u,
            rotation: jit(.4),
            frame: rng.nextInt(5), // vary the decoration per card
          ),
        );
      }
    }
    // Shuffle the stacking order, and always keep text cards above photos (so they aren't hidden).
    photos.shuffle(rng);
    return [...photos, ...texts2];
  }

  /// Loads a photo and shrinks it to a 1280px-long-side JPEG. Saving a large photo as-is
  /// would exceed the browser storage limit (about 5MB) so saving fails, and it uses a lot of memory on phones.
  /// Returns null if the format can't be opened.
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
      ctx.fillStyle =
          '#ffffff'; // transparent PNGs are composited onto a white background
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
      _notify(
        tr(
          '이 사진은 열 수 없어요. JPG나 PNG로 시도해 주세요.',
          "Can't open this photo. Try a JPG or PNG.",
        ),
      );
    }
    return prep;
  }

  /// New photo: placed at the center of the board in a frame of a fitting size.
  Future<void> _pickImage() async {
    final prep = await _chooseAndPrepPhoto();
    if (prep == null || !mounted) return;
    track('board/photo-added');
    final rng = Random();
    final bw = _boardW > 0 ? _boardW : 600.0;
    final bh = _boardH > 0 ? _boardH : 600.0;
    final u = _unit(bw, bh);
    final aspect = prep.aspect.clamp(.75, 1.35); // width / height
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
          yRatio: ((cy - (hPx + 24) / 2) / bh).clamp(
            .02,
            .98 - (hPx + 24) / bh,
          ),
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

  /// Puts a photo into a sample frame (or replaces an existing photo). Keeps the frame size and only fits the ratio.
  Future<void> _replaceCardImage(int index) async {
    if (index < 0 || index >= cards.length) return;
    final prep = await _chooseAndPrepPhoto();
    if (prep == null || !mounted || index >= cards.length) return;
    track('board/photo-added');
    final aspect = prep.aspect.clamp(.75, 1.35);
    setState(() {
      final c = cards[index];
      c.imageBase64 = prep.b64;
      c.imageUrl = null;
      // Keep the frame width and adjust the height to the photo's ratio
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
          tr(
            '지금 보드에 놓은 사진과 글귀가 지워지고, 같은 무드의 새 보드가 만들어져요. 무드와 진단 결과는 그대로 남아요.',
            'The photos and text on this board will be cleared and a fresh board in the same mood is made. Your mood and quiz result stay.',
          ),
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
              // Only rebuilds the board (photos · text · background). Mood and quiz record are left untouched.
              _applyMood(_currentMood, force: true);
            },
            child: Text(
              tr('새 보드', 'NEW BOARD'),
              style: const TextStyle(
                color: Colors.red,
                fontFamily: 'Jua',
                fontFamilyFallback: [kFullJuaFamily],
              ),
            ),
          ),
        ],
      ),
    );
  }

  // Card edit handles (shown around a selected card)
  void _deleteCardAt(int index) {
    setState(() {
      cards.removeAt(index);
      if (index < _floatOffsets.length) _floatOffsets.removeAt(index);
    });
    _selectCard(null);
    _saveBoard();
  }

  /// Moves a card one step back (-1) or forward (+1) in the stacking order.
  void _shiftCard(int index, int d) {
    final to = index + d;
    if (to < 0 || to >= cards.length) return;
    setState(() {
      final c = cards.removeAt(index);
      cards.insert(to, c);
      if (index < _floatOffsets.length && to < _floatOffsets.length) {
        final o = _floatOffsets.removeAt(index);
        _floatOffsets.insert(to, o);
      }
    });
    _selectCard(to);
    _saveBoard();
  }

  /// Phones: one small toolbar floating just above (or below) the selected card,
  /// so the card itself stays free to drag. Resize / rotate use two fingers.
  Widget _touchToolbar(
    BoardCard card,
    int index,
    double sw,
    double sh,
    bool isPhoto,
  ) {
    final u = _unit(sw, sh);
    final w = card.width(u), h = card.height(u) + 24;
    final cx = card.x(sw) + w / 2, cy = card.y(sh) + h / 2;
    final c = cos(card.rotation).abs(), s = sin(card.rotation).abs();
    final eh = w * s + h * c; // height of the rotated card's bounding box
    final n = isPhoto ? 5 : 4;
    final bw = n * 38.0 + (n - 1) * 4.0 + 12.0;
    const bh = 46.0;
    final left = (cx - bw / 2).clamp(4.0, max(4.0, sw - bw - 4)).toDouble();
    var top = cy - eh / 2 - bh - 8;
    if (top < 4) {
      top = (cy + eh / 2 + 8).clamp(4.0, max(4.0, sh - bh - 4)).toDouble();
    }
    final btns = <Widget>[
      _handle(
        icon: isPhoto ? Icons.add_photo_alternate : Icons.edit,
        bg: _theme.accent,
        iconColor: _theme.deviceBg2,
        onTap: () => isPhoto
            ? _replaceCardImage(index)
            : _showTextDialog(editIndex: index),
      ),
      if (isPhoto)
        _handle(
          icon: Icons.filter_frames,
          bg: _theme.buttonBg,
          iconColor: _theme.textPrimary,
          onTap: () => _cycleFrame(index),
        ),
      _handle(
        icon: Icons.arrow_downward,
        bg: _theme.buttonBg,
        iconColor: _theme.textPrimary,
        onTap: () => _shiftCard(index, -1),
      ),
      _handle(
        icon: Icons.arrow_upward,
        bg: _theme.buttonBg,
        iconColor: _theme.textPrimary,
        onTap: () => _shiftCard(index, 1),
      ),
      _handle(
        icon: Icons.close,
        bg: Colors.red.shade700,
        iconColor: Colors.white,
        onTap: () => _deleteCardAt(index),
      ),
    ];
    return Positioned(
      left: left,
      top: top,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          color: _theme.deviceBg2.withOpacity(0.88),
          borderRadius: BorderRadius.circular(24),
          border: Border.all(color: _theme.accent.withOpacity(0.7)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < btns.length; i++) ...[
              if (i > 0) const SizedBox(width: 4),
              btns[i],
            ],
          ],
        ),
      ),
    );
  }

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

  /// Reference length for card size. If it followed only the width, widening the window would make cards grow
  /// and overflow below the board, so the height sets an upper limit.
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
    final hh = kLite ? 19.0 : 14.0; // handle radius
    final midX = (left + right) / 2;
    final isPhoto = card.imageUrl != null || card.imageBase64 != null;
    if (kLite) {
      return [_touchToolbar(card, index, screenW, screenH, isPhoto)];
    }
    return [
      Positioned(
        left: right - hh,
        top: top - hh,
        child: _handle(
          icon: Icons.close,
          bg: Colors.red.shade700,
          iconColor: Colors.white,
          onTap: () => _deleteCardAt(index),
        ),
      ),
      Positioned(
        left: left - hh,
        top: top - hh,
        child: _handle(
          icon: Icons.arrow_downward,
          bg: _theme.buttonBg,
          iconColor: _theme.textPrimary,
          onTap: () => _shiftCard(index, -1),
        ),
      ),
      Positioned(
        left: left + hh + 4,
        top: top - hh,
        child: _handle(
          icon: Icons.arrow_upward,
          bg: _theme.buttonBg,
          iconColor: _theme.textPrimary,
          onTap: () => _shiftCard(index, 1),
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
            card.widthRatio = ((card.width(u) + d.delta.dx) / u).clamp(
              0.05,
              0.6,
            );
            card.heightRatio = ((card.height(u) + d.delta.dy) / u).clamp(
              0.03,
              0.6,
            );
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
      // top center: edit text / change photo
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
      // bottom center: change photo frame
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
      if (background.imageBase64 != null) {
        return Image.memory(
          background.imageBytes!,
          fit: BoxFit.cover,
          gaplessPlayback: true,
        );
      }
      if (background.imageAsset != null && _hasAsset(background.imageAsset)) {
        return Image.asset(
          background.imageAsset!,
          fit: BoxFit.cover,
          // Fall back to the mood gradient where the background asset is missing
          errorBuilder: (context, error, stackTrace) => CustomPaint(
            painter: BackgroundPainter(
              moodBackgrounds[_currentMood] ?? BoardBackground(),
            ),
          ),
        );
      }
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

  // Top bar
  Widget _buildGameHeader() {
    // On phone widths, shrink the mood name and decorative LEDs to fit on one line.
    final compact = MediaQuery.of(context).size.width < 560;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 12),
      child: Row(
        children: [
          // Left: LED + title
          Row(
            children: [
              AnimatedBuilder(
                animation: _neonController,
                builder: (_, _) {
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
              // VISION BOARD — Press Start 2P style (Space Mono fallback)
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
          // Right: current mood badge + dots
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
              // 3 status LEDs
              Row(
                children: [
                  // sound toggle
                  GestureDetector(
                    onTap: () {
                      setState(
                        () => WebSynth.instance.enabled =
                            !WebSynth.instance.enabled,
                      );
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
                    builder: (_, _) {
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

  // Bezel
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
            color: _theme.screenBorder,
            boxShadow: [
              // the inset effect is drawn with an outer shadow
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
              // MOODCOLLAGE text (top of the bezel)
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
              // screen body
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

  // Shared-board banner (when arriving via a friend's link)
  Widget _buildSharedBanner() {
    final t = _theme;
    if (!_sharedBannerOpen) {
      // Collapsed: a small button that doesn't cover the board (tap to make my own board)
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
    final sharedLabel = sharedMood?.title;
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
                    ? tr(
                        '📡 친구의 보드 — $sharedLabel',
                        '📡 INCOMING BOARD — $sharedLabel',
                      )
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
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 7,
                      ),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: t.textSecondary.withOpacity(0.6),
                        ),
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

  // Board screen (bezel + board) — shared by the landscape and portrait layouts.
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
                  child: GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onTapUp: (d) =>
                        _boardTap(d.localPosition, screenW, screenH),
                    onDoubleTapDown: (d) => _dtPos = d.localPosition,
                    onDoubleTap: () => _boardDoubleTap(screenW, screenH),
                    onScaleStart: (d) => _boardScaleStart(d, screenW, screenH),
                    onScaleUpdate: (d) =>
                        _boardScaleUpdate(d, screenW, screenH),
                    onScaleEnd: _boardScaleEnd,
                    child: SizedBox(
                      width: screenW,
                      height: screenH,
                      child: Stack(
                        children: [
                          Positioned.fill(child: _buildBackground()),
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
                              final spotlightVal = _spotlightController.value;
                              return Stack(
                                children: List.generate(cards.length, (index) {
                                  final card = cards[index];
                                  final isSelected = selectedIndex == index;
                                  final px = card.x(screenW);
                                  final py = card.y(screenH);
                                  final unit = _unit(screenW, screenH);
                                  final pw = card.width(unit);
                                  final ph = card.height(unit);
                                  final total = cards.length.clamp(1, 9999);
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
                                  final introOpacity = (iv['opacity']!).clamp(
                                    0.0,
                                    1.0,
                                  );
                                  final scale = (iv['scale']!).clamp(0.0, 1.5);
                                  final introDx = iv['dx']!;
                                  final introDy = iv['dy']!;
                                  final introRotate = iv['rotate']!;
                                  final floatBlend = introOpacity.clamp(
                                    0.0,
                                    1.0,
                                  );
                                  final floatY = isSelected
                                      ? 0.0
                                      : sin(
                                              _floatController.value * pi +
                                                  floatOffset,
                                            ) *
                                            _floatAmplitude *
                                            floatBlend;
                                  final floatRot = isSelected
                                      ? 0.0
                                      : sin(
                                              _floatController.value * pi +
                                                  floatOffset +
                                                  1.0,
                                            ) *
                                            0.008 *
                                            floatBlend;
                                  final neonFlicker =
                                      card.style == CardStyle.neon
                                      ? _neonIntensityBase +
                                            sin(
                                                  _neonController.value *
                                                          pi *
                                                          2 +
                                                      floatOffset,
                                                ) *
                                                (1.0 - _neonIntensityBase)
                                      : 1.0;
                                  final dimOpacity = selectedIndex != null
                                      ? (isSelected
                                            ? 1.0
                                            : (1.0 - spotlightVal * 0.65))
                                      : 1.0;
                                  final selectCurve = Curves.elasticOut
                                      .transform(_selectScaleController.value);
                                  final selectScale = isSelected
                                      ? (1.0 + selectCurve * 0.1)
                                      : 1.0;
                                  final isDragging = draggingIndex == index;
                                  final dragScale = isDragging ? 1.22 : 1.0;
                                  final isSpawning = spawnIndex == index;
                                  final spawnT = Curves.elasticOut.transform(
                                    _spawnController.value.clamp(0.0, 1.0),
                                  );
                                  final spawnScale = isSpawning
                                      ? (0.05 + spawnT * 0.95)
                                      : 1.0;
                                  final spawnOpacity = isSpawning
                                      ? _spawnController.value.clamp(0.0, 1.0)
                                      : 1.0;
                                  final spawnRiseY = isSpawning
                                      ? (1.0 -
                                                _spawnController.value.clamp(
                                                  0.0,
                                                  1.0,
                                                )) *
                                            60.0
                                      : 0.0;
                                  final dragLift = isDragging ? -10.0 : 0.0;

                                  return Positioned(
                                    left: px + introDx,
                                    top:
                                        py +
                                        introDy +
                                        floatY +
                                        spawnRiseY +
                                        dragLift,
                                    child: IgnorePointer(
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
                                            duration: const Duration(
                                              milliseconds: 90,
                                            ),
                                            decoration: BoxDecoration(
                                              boxShadow: isDragging
                                                  ? [
                                                      BoxShadow(
                                                        color: Colors.black
                                                            .withOpacity(0.65),
                                                        blurRadius: 30,
                                                        offset: const Offset(
                                                          0,
                                                          18,
                                                        ),
                                                        spreadRadius: 2,
                                                      ),
                                                    ]
                                                  : [],
                                            ),
                                            child: Transform.rotate(
                                              angle: introRotate + floatRot,
                                              child: Stack(
                                                clipBehavior: Clip.none,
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
                                                              color: _theme
                                                                  .glowColor
                                                                  .withOpacity(
                                                                    0.7 *
                                                                        spotlightVal,
                                                                  ),
                                                              blurRadius: 16,
                                                              spreadRadius: 2,
                                                            ),
                                                          ],
                                                          border: Border.all(
                                                            color: _theme.accent
                                                                .withOpacity(
                                                                  0.8 *
                                                                      spotlightVal,
                                                                ),
                                                            width: 2,
                                                          ),
                                                        ),
                                                      ),
                                                    ),
                                                  card.imageUrl != null ||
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
                                                          text: card.text!,
                                                          style: card.style,
                                                          textColor: Color(
                                                            card.textColor,
                                                          ),
                                                          paperColor: Color(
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
                          // particles
                          Positioned.fill(
                            // Particles stand still while the quiz covers the board.
                            child: TickerMode(
                              enabled: !_showQuiz,
                              child: ParticleOverlay(
                                mood: _currentMood,
                                accent: _theme.accent,
                                accent2: _theme.accent2,
                              ),
                            ),
                          ),
                          // bloom: screen blending adds only the bright parts
                          Positioned.fill(
                            child: IgnorePointer(
                              child: AnimatedBuilder(
                                animation: _moodTransitionController,
                                builder: (_, _) => ColorFiltered(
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
                          // vignette (inset style — darkens only the edges)
                          Positioned.fill(
                            child: IgnorePointer(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  gradient: RadialGradient(
                                    radius: 1.1,
                                    colors: [
                                      Colors.transparent,
                                      _theme.vigColor.withOpacity(0.55),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                          // glass reflection at the top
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
                                      Colors.white.withOpacity(0.09),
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
                ),
                if (selectedIndex != null && selectedIndex! < cards.length)
                  ..._buildControls(
                    cards[selectedIndex!],
                    selectedIndex!,
                    screenW,
                    screenH,
                  ),
                // Mood-switch transition — outside the RepaintBoundary, on top
                Positioned.fill(
                  child: AnimatedBuilder(
                    animation: _moodTransitionController,
                    builder: (context, _) => IgnorePointer(
                      child: _moodTransitionController.value > 0.001
                          ? CustomPaint(
                              painter: MoodTransitionPainter(
                                t: _moodTransitionController.value,
                                color: _theme.accent,
                              ),
                              size: Size.infinite,
                            )
                          : const SizedBox.shrink(),
                    ),
                  ),
                ),
                // Shared-board banner (friend-link view)
                if (_isSharedView && !_showQuiz) _buildSharedBanner(),
                // DREAM OS quiz overlay — always on the very top
                if (_showBoardTour && !_showQuiz) _buildBoardTour(),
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

  // A / B — tilted round buttons (top right of the console)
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

  // A/B (+ MENU after the quiz is done) — kept simple like a game console
  Widget _buildRightDeck() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        _buildAbCluster(),
        if (!_showQuiz) ...[const SizedBox(height: 22), _buildMenuPill()],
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

  // MENU — 5 large tiles (Add / Background / Find mood / Export / New board)
  // On first open (or when ? is pressed), a translucent frame explains what each tile does.
  Future<void> _showMenuSheet() async {
    track('board/menu-opened');
    final t = _theme;
    final prefs = await SharedPreferences.getInstance();
    final seen = prefs.getBool('menu_help_seen') ?? false;
    if (!mounted) return;
    final items = <({IconData icon, String label, String help, VoidCallback onTap})>[
      (
        icon: Icons.add_box_sharp,
        label: tr('추가', 'ADD'),
        help: tr(
          '내 사진을 올리거나, 글귀 카드를 만들어요 (추천 문구도 있어요).',
          'Upload your photo or make a text card (with suggested phrases).',
        ),
        onTap: _showAddSheet,
      ),
      (
        icon: Icons.wallpaper_sharp,
        label: tr('배경', 'BG'),
        help: tr(
          '보드의 배경 색이나 사진을 바꿔요.',
          'Change the board background color or photo.',
        ),
        onTap: _showBgDialog,
      ),
      (
        icon: Icons.psychology_sharp,
        label: tr('무드 찾기', 'MOOD QUIZ'),
        help: tr(
          '질문 3개로 나에게 맞는 무드를 다시 찾아요.',
          'Find the mood that fits you again with 3 questions.',
        ),
        onTap: _startQuiz,
      ),
      (
        icon: Icons.ios_share_sharp,
        label: tr('내보내기', 'EXPORT'),
        help: tr(
          '스토리용 이미지(9:16), 움직이는 스토리 영상, 고화질 보드 이미지를 만들어 저장하거나 공유해요.',
          'Make a 9:16 story image, an animated story video or a high-res board image, then save or share it.',
        ),
        onTap: _showExportSheet,
      ),
      (
        icon: Icons.restart_alt_sharp,
        label: tr('새 보드', 'NEW BOARD'),
        help: tr(
          '지금 보드를 지우고 같은 무드의 새 보드로 바꿔요. (무드와 진단 결과는 그대로예요)',
          'Clear this board and make a fresh one in the same mood. (Your mood and quiz result stay.)',
        ),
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
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 4,
                        ),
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
                              showHelp
                                  ? tr('닫기', 'Close')
                                  : tr('설명 보기', 'Help'),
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
                      border: Border.all(
                        color: t.accent.withOpacity(.7),
                        width: 2,
                      ),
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
                                padding: const EdgeInsets.symmetric(
                                  vertical: 18,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(
                                    color: t.accent.withOpacity(.35),
                                  ),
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

  // Wide screens: the buttons are always below the board — [D-PAD] [ mood + MENU ] [A/B] in one row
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

  // Portrait (phone) screens: mood → [D-PAD + 3×3 buttons]. Wraps when narrow.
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

  // Mood pills — one row, scrolls horizontally if it overflows (phone), centered if there is room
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

  // Choice sheet (shared by ADD / EXPORT)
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

  Future<void> _showExportSheet() {
    track('board/export-sheet');
    return _showExportChoices();
  }

  Future<void> _showExportChoices() => _showChoiceSheet('EXPORT', [
    (
      icon: Icons.smartphone_sharp,
      label: tr('스토리 이미지 (9:16)', 'Story image (9:16)'),
      sub: tr(
        '인스타 스토리에 딱 맞는 세로 이미지예요. 저장하거나 바로 공유해 보세요',
        'A vertical image made for Instagram stories. Save it or share it right away',
      ),
      onTap: _exportStory,
    ),
    (
      icon: Icons.movie_creation_outlined,
      label: tr('움직이는 스토리 (영상)', 'Animated story (video)'),
      sub: tr(
        '반짝이는 5초 영상이에요. 스토리에 자유롭게 공유해 보세요',
        'A sparkling 5-second video. Share it freely on your story',
      ),
      onTap: _exportStoryVideo,
    ),
    (
      icon: Icons.image_sharp,
      label: tr('보드 이미지 (PNG)', 'Board image (PNG)'),
      sub: tr(
        '고화질 보드를 2027 프레임에 담아 저장해요',
        'Save a high-resolution board in a 2027 frame',
      ),
      onTap: _exportAsPng,
    ),
  ]);

  // Pill mood button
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

  // D-PAD: center bead + gradient buttons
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
          // horizontal bar
          Positioned(
            top: arm,
            left: 0,
            child: _dpadArm(width: size, height: center),
          ),
          // vertical bar
          Positioned(
            left: arm,
            top: 0,
            child: _dpadArm(width: center, height: size),
          ),
          // direction buttons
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
          // center bead
          Center(
            child: AnimatedBuilder(
              animation: _neonController,
              builder: (_, _) => Container(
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
    // Tell the intro when the board has finished loading (condition for the HELLO stage)
    if (!isLoading && !appReadyNotifier.value) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        appReadyNotifier.value = true;
      });
    }
    if (isLoading) {
      return Scaffold(
        backgroundColor: _theme.deviceBg,
        body: Center(child: CircularProgressIndicator(color: _theme.accent)),
      );
    }

    return Scaffold(
      // page radial gradient (whole background)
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

  // The whole console body (shell gradient + screws + gloss)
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
          // plastic gloss (top + bottom highlights)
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
          // 4 screws
          ..._buildScrews(),
          // console body contents
          Padding(
            padding: MediaQuery.of(context).size.width < 600
                ? const EdgeInsets.fromLTRB(12, 12, 12, 14)
                : const EdgeInsets.fromLTRB(22, 16, 22, 20),
            child: LayoutBuilder(
              builder: (context, box) {
                // Buttons are always below the board: one row when wide, two rows stacked when narrow (portrait phone).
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
                                // On touch you can tap cards directly, so give the quiz screen more room.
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

  // 4 screws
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

    // Frame 2: clean rounded frame (no caption)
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
        child: ClipRRect(borderRadius: BorderRadius.circular(13), child: photo),
      );
    }

    // Frames 0–4: Polaroid + decoration (tape, masking tape, thumbtack, pin, corner tape)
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
                    ? '' // no text in an empty slot that has no photo yet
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
    final seed = (card.imageUrl ?? card.imageBase64?.substring(0, 24) ?? '')
        .hashCode
        .abs();
    final deco = _photoDeco(card.frame, w, seed);
    return Stack(clipBehavior: Clip.none, children: [polaroid, ...deco]);
  }

  /// Decoration attached on top of the photo. [kind] 0 tape, 1 masking tape, 2 thumbtack, 3 pin, 4 corner tape.
  /// Its size scales with the card width, so it doesn't look oversized on small cards (phones).
  List<Widget> _photoDeco(int kind, double w, int seed) {
    final k = (w / 150).clamp(.7, 1.15); // tape types
    final kp = (w / 150).clamp(
      1.0,
      1.2,
    ); // pins and thumbtacks are not shrunk on small cards (phones)
    // Thumbtack color to suit the mood: accent / secondary / pearl / gold
    final tacks = [
      _theme.accent,
      _theme.accent2,
      Color.lerp(Colors.white, _theme.accent, .25)!,
      const Color(0xFFE7C873),
    ];
    const washi = [
      Color(0xFFF7B7C9),
      Color(0xFFB8E1F0),
      Color(0xFFFFE08A),
      Color(0xFFC9E8B8),
    ];
    Widget tape(double width, double angle) => Transform.rotate(
      angle: angle,
      child: Container(
        width: width * k,
        height: 13 * k,
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(.58),
          boxShadow: const [
            BoxShadow(
              color: Color(0x33000000),
              blurRadius: 2,
              offset: Offset(0, 1),
            ),
          ],
        ),
      ),
    );
    switch (kind) {
      case 1: // masking tape: pastel stripes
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
      case 2: // thumbtack
        final c = tacks[seed % tacks.length];
        final d = 22 * kp;
        return [
          Positioned(
            top: -d / 2 + 3 * kp,
            left: w / 2 - d / 2,
            child: CustomPaint(size: Size(d, d), painter: _TackPainter(c)),
          ),
        ];
      case 3: // pin: a different shape per mood (star / flower / gold clip / neon chip / location pin)
        final pk = kp * 1.3; // pins get more presence than tape
        double top, left;
        switch (_currentMood) {
          case 'wanderlust': // the location pin's pointed tip touches the card's top edge
            top = -25 * pk;
            left = w / 2 - 12 * pk;
          case 'that_girl': // the clip hangs over the top-left of the top edge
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
      case 4: // two corner tapes
        return [
          Positioned(top: -2 * k, left: -10 * k, child: tape(30, -.72)),
          Positioned(top: -2 * k, right: -10 * k, child: tape(30, .72)),
        ];
      default: // 0: tape in the middle
        return [
          Positioned(top: -7 * k, left: w / 2 - 20 * k, child: tape(40, -.08)),
        ];
    }
  }

  // Empty photo slot shown when there is no photo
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
              painter: _StripeTilePainter(
                color: Colors.black.withOpacity(0.10),
              ),
            ),
          ),
          if (onTap != null)
            Center(
              child: LayoutBuilder(
                builder: (context, c) {
                  final side = (min(c.maxWidth, c.maxHeight) * .34).clamp(
                    22.0,
                    56.0,
                  );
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

  // Per-mood photo captions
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

  // ── Text suggestions (mostly English + Korean) ──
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

  /// Picks [n] phrases in [lang] ('en'|'ko') from the current mood + common suggestions, mixed.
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
    ensureFullJua(); // the user may type Korean that is not in the bundled subset
    final isEdit = editIndex != null;
    final card = isEdit ? cards[editIndex] : null;
    final controller = TextEditingController(text: card?.text ?? '');
    CardStyle selectedStyle = card?.style ?? CardStyle.torn;
    Color selectedPaperColor = Color(card?.paperColor ?? 0xFFF5F0E8);
    Color selectedTextColor = Color(card?.textColor ?? 0xFF1a1a1a);
    // Suggested phrases: English by default, can switch to Korean
    String sugLang = 'en';
    List<String> sugShown = _pickSuggestions(sugLang);

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => Dialog(
          backgroundColor: _theme.deviceBg,
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 20,
          ),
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
                      // On phone widths, move the preview up and stack in one column.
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
                              children: [
                                preview,
                                const SizedBox(height: 14),
                                editor,
                              ],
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
                            if (newIndex != null) {
                              _triggerSpawnAnimation(newIndex!);
                            }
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
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 20,
          ),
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
                            selectedImageBase64 =
                                prep?.b64 ?? base64Encode(bytes);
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

  // On narrow screens (phones), even when the card width shrinks the text must not be cut off,
  // so draw at a minimum reference size, then scale down keeping the ratio.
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
    if (style == CardStyle.textOnly) {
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
    }
    if (style == CardStyle.stamp) {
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
    }
    if (style == CardStyle.handwritten) {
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
    }
    if ([CardStyle.torn, CardStyle.tornMore, CardStyle.lined].contains(style)) {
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
    }
    if (style == CardStyle.neon) {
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
    }
    if (style == CardStyle.hologram) {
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
    }
    if (style == CardStyle.bubble) {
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
    }
    if (style == CardStyle.outline) {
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
    }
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
    if (style == CardStyle.glitch) {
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
    }
    if (style == CardStyle.chrome) {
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
    }
    if (style == CardStyle.rainbow) {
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
    }
    return SizedBox(
      width: w,
      height: h,
      child: Center(
        child: Text(text, style: const TextStyle(color: Colors.white)),
      ),
    );
  }
}
