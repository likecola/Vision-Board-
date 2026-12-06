// Game-console style buttons (round A/B, pill buttons, D-pad)
part of '../main.dart';

// 3D button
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
      // Vertical button with the icon on top and the label below — centered on the face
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
            // letterSpacing is added after each letter, so add the same amount in front to keep it visually centered.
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

// Round A / B buttons (select / cancel in the quiz, move / release cards on the board)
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

// Small pill button (SELECT/START style) — the console menu button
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
                    BoxShadow(
                      color: t.buttonSide,
                      offset: Offset(0, _down ? 0 : 3),
                    ),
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

// Fine scanline texture on the button surface
class _ButtonScanlinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = Colors.black.withOpacity(0.08);
    for (double y = 1; y < size.height; y += 2.5) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // slightly brighter highlight line at the top (glossy look)
    final highlight = Paint()..color = Colors.white.withOpacity(0.10);
    canvas.drawLine(Offset(0, 1), Offset(size.width, 1), highlight);
  }

  @override
  bool shouldRepaint(covariant _ButtonScanlinePainter old) => false;
}

// 3D D-PAD button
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
            // side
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
            // surface (light face → button-color gradient)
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
