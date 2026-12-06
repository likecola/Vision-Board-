// 내보내기: 스토리 이미지·영상·보드 PNG
// ignore_for_file: invalid_use_of_protected_member
part of '../main.dart';

/// 저장·공유 이미지와 영상 만들기 (보드 화면 State 의 확장)
extension _ExportActions on _VisionBoardPageState {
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
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Jua',
                  fontFamilyFallback: const [kFullJuaFamily],
                  fontSize: 17,
                  color: t.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                spec,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Jua',
                  fontFamilyFallback: const [kFullJuaFamily],
                  fontSize: 12,
                  color: t.textSecondary,
                ),
              ),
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
                    child: Text(
                      tr('닫기', 'Close'),
                      style: TextStyle(
                        fontFamily: 'Jua',
                        color: t.textSecondary,
                      ),
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: t.accent),
                    ),
                    onPressed: () {
                      _downloadBytes(bytes, filename);
                      _notify(tr('저장했어요 ✨', 'Saved ✨'));
                    },
                    child: Text(
                      tr('저장하기', 'Save'),
                      style: TextStyle(
                        fontFamily: 'Jua',
                        fontFamilyFallback: const [kFullJuaFamily],
                        color: t.accent,
                      ),
                    ),
                  ),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: t.accent,
                      foregroundColor: t.deviceBg,
                    ),
                    onPressed: () => _deliverFile(bytes, filename, 'image/png'),
                    child: Text(
                      tr('공유하기', 'Share'),
                      style: const TextStyle(
                        fontFamily: 'Jua',
                        fontFamilyFallback: [kFullJuaFamily],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                tr(
                  '저장하기: 이 기기에 파일로 저장해요\n공유하기: 인스타·카톡 등으로 바로 보내요 (공유가 안 되는 기기에선 저장돼요)',
                  'Save: keeps the file on this device\nShare: sends it to Instagram, chat apps and more (saves instead if sharing is unavailable)',
                ),
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontFamily: 'Jua',
                  fontFamilyFallback: const [kFullJuaFamily],
                  fontSize: 11.5,
                  height: 1.45,
                  color: t.textSecondary,
                ),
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
      ..text = tr(
        '움직이는 스토리 미리보기 · 720×1280 (세로 9:16) · 5초',
        'Animated story preview · 720×1280 (vertical 9:16) · 5 s',
      )
      ..style.cssText = 'color:#fff;font-size:14px;text-align:center;';
    final video = html.VideoElement()
      ..src = url
      ..autoplay = true
      ..loop = true
      ..muted = true
      ..controls = true
      ..setAttribute('playsinline', '')
      ..style.cssText =
          'max-width:100%;max-height:68vh;border-radius:14px;background:#000;';
    void close() {
      overlay.remove();
      html.Url.revokeObjectUrl(url);
    }

    html.ButtonElement btn(
      String label,
      String bg,
      String fg,
      void Function() onTap,
    ) {
      final b = html.ButtonElement()
        ..text = label
        ..style.cssText =
            'border:0;border-radius:22px;padding:10px 18px;font-size:15px;font-family:inherit;background:$bg;color:$fg;cursor:pointer;';
      b.onClick.listen((_) => onTap());
      return b;
    }

    final row = html.DivElement()
      ..style.cssText =
          'display:flex;gap:10px;flex-wrap:wrap;justify-content:center;';
    row.children.addAll([
      btn(tr('닫기', 'Close'), '#444', '#fff', close),
      btn(
        tr('저장하기', 'Save'),
        '#fff',
        '#111',
        () => _downloadBytes(bytes, 'vision_board_story.$ext'),
      ),
      btn(
        tr('공유하기', 'Share'),
        accent,
        dark,
        () => _deliverFile(bytes, 'vision_board_story.$ext', type),
      ),
    ]);
    final note = html.DivElement()
      ..text = tr(
        '저장하기: 이 기기에 저장 · 공유하기: 인스타·카톡 등으로 바로 보내기 (안 되는 기기에선 저장돼요)',
        'Save: keep on this device · Share: send to Instagram, chat apps… (saves instead if unavailable)',
      )
      ..style.cssText =
          'color:#bbb;font-size:12px;text-align:center;max-width:420px;line-height:1.45;';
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
        spec: tr(
          '${_pngSize(bytes)} · 고화질 PNG',
          '${_pngSize(bytes)} · high-res PNG',
        ),
      );
    } catch (e) {
      _notify('Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }

  /// 기기의 공유 시트(인스타 스토리·카톡 등)로 파일을 보낸다.
  /// 지원하지 않거나 실패하면 파일로 저장한다. 사용자가 공유를 취소하면 아무것도 하지 않는다.
  Future<void> _deliverFile(
    Uint8List bytes,
    String filename,
    String mime,
  ) async {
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
    TextStyle fb(TextStyle s) =>
        s.copyWith(fontFamilyFallback: const [kFullJuaFamily]);
    switch (mood) {
      case 'manifestation': // 개척자 — 굵은 세리프 + 금빛 이중 테두리
        return _ExportStyle(
          latin: (s, c, sh) => fb(
            GoogleFonts.playfairDisplay(
              fontSize: s,
              color: c,
              fontWeight: FontWeight.w900,
              shadows: sh,
            ),
          ),
          ko: (s, c, w) => fb(GoogleFonts.blackHanSans(fontSize: s, color: c)),
          latinSpacing: 0.05,
          frame: 0,
          bg: 0,
        );
      case 'soft_life': // 관찰자 — 가는 이탤릭 세리프 + 은은한 보케
        return _ExportStyle(
          latin: (s, c, sh) => fb(
            GoogleFonts.cormorantGaramond(
              fontSize: s,
              color: c,
              fontWeight: FontWeight.w600,
              fontStyle: FontStyle.italic,
              shadows: sh,
            ),
          ),
          ko: (s, c, w) => fb(
            GoogleFonts.gowunBatang(
              fontSize: s,
              color: c,
              fontWeight: (w != null && w.index >= FontWeight.w700.index)
                  ? FontWeight.w700
                  : FontWeight.w400,
            ),
          ),
          latinSpacing: 0.04,
          frame: 1,
          bg: 1,
        );
      case 'that_girl': // 실천가 — 좁고 굵은 산세리프 + 격자·각진 테두리
        return _ExportStyle(
          latin: (s, c, sh) => fb(
            GoogleFonts.bebasNeue(fontSize: s * 1.15, color: c, shadows: sh),
          ),
          ko: (s, c, w) => fb(GoogleFonts.doHyeon(fontSize: s, color: c)),
          latinSpacing: 0.12,
          frame: 2,
          bg: 2,
        );
      case 'wanderlust': // 탐험가 — 타자기체 + 손글씨 + 여행 경로·점선 테두리
        return _ExportStyle(
          latin: (s, c, sh) => fb(
            GoogleFonts.specialElite(fontSize: s * 0.95, color: c, shadows: sh),
          ),
          ko: (s, c, w) => fb(
            GoogleFonts.nanumPenScript(
              fontSize: s < 50 ? s * 1.5 : s * 1.2,
              color: c,
            ),
          ),
          latinSpacing: 0.05,
          frame: 4,
          bg: 4,
        );
      default: // 창작자(cyber_dream) — 픽셀 글꼴 + 네온
        return _ExportStyle(
          latin: (s, c, sh) => fb(
            TextStyle(
              fontFamily: 'PressStart2P',
              fontSize: s * 0.9,
              color: c,
              shadows: sh,
            ),
          ),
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

  /// [forVideo] 가 true 면 보드 그림 없이 "틀"만 그린다 (보드와 움직이는 효과는 영상에서 프레임마다 얹는다).
  Future<Uint8List?> _composeShareImage({
    required bool story,
    bool forVideo = false,
  }) async {
    final st = _exportStyleFor(_currentMood);
    // 처음 쓰는 글꼴은 내려받아야 하므로 미리 요청하고 기다린다 (실패하면 기본 글꼴로 그린다)
    st.latin(10, Colors.white, null);
    st.ko(10, Colors.white, null);
    await ensureFullJuaLoaded();
    try {
      await GoogleFonts.pendingFonts().timeout(const Duration(seconds: 12));
    } catch (_) {}

    final sc = story ? 1.0 : 1.5; // 보드 이미지는 1.5배 고해상도
    final ui.Image? board = forVideo
        ? null
        : await _captureBoard(story ? 1400 : 1020 * sc);
    if (!forVideo && board == null) return null;
    if (forVideo && (_boardW <= 0 || _boardH <= 0)) return null;
    final t = _theme;
    final dm = diagMoods[_currentMood];
    const w = 1080.0;
    final aspect = board != null
        ? board.width / board.height
        : _boardW / _boardH;

    TextStyle spaced(TextStyle s, double size) =>
        s.copyWith(letterSpacing: size * st.latinSpacing);
    TextPainter tp(
      String text,
      TextStyle style, {
      double maxW = 920,
      double height = 1.2,
    }) {
      return TextPainter(
        text: TextSpan(
          text: text,
          style: style.copyWith(height: height),
        ),
        textDirection: TextDirection.ltr,
        textAlign: TextAlign.center,
      )..layout(maxWidth: maxW);
    }

    final days = DateTime(2027, 1, 1).difference(DateTime.now()).inDays;
    final glow = [Shadow(color: t.glowColor, blurRadius: 36)];
    final dayText = days >= 0
        ? tr('2027년까지  D-$days', '2027 in  D-$days')
        : tr('2027, 시작!', '2027 is here');

    // 글자 크기 배율 k 로 머리말·설명 문구를 다시 만들 수 있게 한다.
    late TextPainter p2027, pVB, pDay;
    TextPainter? pLabel, pTitle, pTag, pDesc, pTags;
    var headH = 0.0, blockH = 0.0;
    void build(double k) {
      p2027 = tp(
        '2027',
        spaced(
          st.latin(112 * k, t.accent, st.frame == 1 ? null : glow),
          112 * k,
        ),
        maxW: 1000,
      );
      pVB = tp(
        'VISION BOARD',
        spaced(st.latin(42 * k, t.textPrimary, null), 42 * k),
        maxW: 1000,
      );
      pDay = tp(dayText, st.ko(28 * k, t.textSecondary, null));
      headH = p2027.height + 2 * k + pVB.height + 10 * k + pDay.height;
      if (dm != null) {
        pLabel = tp(
          tr('나의 2027 무드', 'MY 2027 MOOD'),
          st.ko(26 * k, t.textSecondary, null),
        );
        pTitle = tp(
          dm.title,
          st
              .ko(84 * k, t.accent, FontWeight.w700)
              .copyWith(shadows: st.frame == 1 ? null : glow),
        );
        pTag = tp(dm.tag, st.ko(31 * k, t.textPrimary, FontWeight.w700));
        pDesc = tp(
          dm.desc,
          st.ko(30 * k, t.textPrimary.withOpacity(.88), null),
          height: 1.4,
        );
        pTags = tp(
          dm.keywords.join('   '),
          st
              .ko(
                30 * k,
                st.frame == 1
                    ? Color.lerp(t.accent, t.textPrimary, 0.72)!
                    : t.accent,
                FontWeight.w700,
              )
              .copyWith(
                shadows: st.frame == 1
                    ? [
                        Shadow(
                          color: t.deviceBg2.withOpacity(0.95),
                          blurRadius: 10,
                        ),
                        Shadow(
                          color: t.deviceBg2.withOpacity(0.9),
                          blurRadius: 3,
                        ),
                      ]
                    : null,
              ),
        );
        blockH =
            pLabel!.height +
            8 * k +
            pTitle!.height +
            28 * k +
            pTag!.height +
            12 * k +
            pDesc!.height +
            14 * k +
            pTags!.height;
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
    final canvas = Canvas(recorder, Rect.fromLTWH(0, 0, w * sc, canvasH * sc))
      ..scale(sc, sc);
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
            ..shader = ui.Gradient.radial(
              top,
              980,
              [
                t.accent.withOpacity(0.20),
                t.accent.withOpacity(0.07),
                t.accent.withOpacity(0.0),
              ],
              [0.0, 0.45, 1.0],
            ),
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
            ..shader = ui.Gradient.linear(
              Offset(w / 2, 0),
              Offset(w / 2, coneBottom),
              [t.accent.withOpacity(0.15), t.accent.withOpacity(0.0)],
            )
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 70),
        );
        canvas.drawOval(
          Rect.fromCenter(
            center: Offset(w / 2, coneBottom),
            width: 900,
            height: 200,
          ),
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
          p
            ..lineTo(w, base)
            ..close();
          canvas.drawPath(p, Paint()..color = t.accent.withOpacity(alpha));
        }
        ridge([
          Offset(0, base - 250),
          Offset(120, base - 340),
          Offset(260, base - 280),
          Offset(420, base - 440),
          Offset(560, base - 330),
          Offset(700, base - 390),
          Offset(860, base - 300),
          Offset(w, base - 350),
        ], 0.10);
        ridge([
          Offset(0, base - 170),
          Offset(180, base - 250),
          Offset(330, base - 190),
          Offset(520, base - 270),
          Offset(700, base - 180),
          Offset(880, base - 240),
          Offset(w, base - 200),
        ], 0.15);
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
          _sparkle(
            canvas,
            Offset(rng.nextDouble() * w, rng.nextDouble() * canvasH * 0.8),
            5 + rng.nextDouble() * 9,
            Paint()..color = t.accent.withOpacity(0.2 + rng.nextDouble() * 0.3),
          );
        }
      case 1: // 관찰자 — 고요한 숲: 햇살, 안개, 겹겹이 선 나무, 떠다니는 잎과 반딧불
        const sage = Color(0xFF86A98A), deep = Color(0xFF557F63);
        final sun = Offset(w * 0.84, canvasH * 0.1);
        canvas.drawCircle(
          sun,
          420,
          Paint()
            ..shader = ui.Gradient.radial(sun, 420, [
              const Color(0xFFFFE7A8).withOpacity(0.6),
              const Color(0xFFFFE7A8).withOpacity(0.0),
            ]),
        );
        // 나무 사이로 스며드는 빛
        for (final off in [0.55, 0.78, 1.0]) {
          final a0 = pi / 2 + off;
          canvas.drawPath(
            Path()
              ..moveTo(sun.dx, sun.dy)
              ..lineTo(
                sun.dx + 2200 * cos(a0 - 0.05),
                sun.dy + 2200 * sin(a0 - 0.05),
              )
              ..lineTo(
                sun.dx + 2200 * cos(a0 + 0.05),
                sun.dy + 2200 * sin(a0 + 0.05),
              )
              ..close(),
            Paint()
              ..shader =
                  ui.Gradient.linear(sun, Offset(w * 0.3, canvasH * 0.7), [
                    const Color(0xFFFFF3C4).withOpacity(0.22),
                    const Color(0xFFFFF3C4).withOpacity(0.0),
                  ])
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 22),
          );
        }
        void pine(double x, double baseY, double hgt, Color c) {
          final trunk = Rect.fromLTWH(
            x - hgt * 0.035,
            baseY - hgt * 0.12,
            hgt * 0.07,
            hgt * 0.12,
          );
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
          canvas.drawRect(
            Rect.fromLTWH(
              x - hgt * 0.03,
              baseY - hgt * 0.35,
              hgt * 0.06,
              hgt * 0.35,
            ),
            Paint()..color = c,
          );
          canvas.drawCircle(
            Offset(x, baseY - hgt * 0.62),
            hgt * 0.28,
            Paint()..color = c,
          );
          canvas.drawCircle(
            Offset(x - hgt * 0.17, baseY - hgt * 0.5),
            hgt * 0.2,
            Paint()..color = c,
          );
          canvas.drawCircle(
            Offset(x + hgt * 0.17, baseY - hgt * 0.5),
            hgt * 0.2,
            Paint()..color = c,
          );
        }
        void forest(
          double alpha,
          Color c,
          double minH,
          double maxH,
          double gap,
          double seedOff,
        ) {
          final r = Random(31 + seedOff.toInt());
          for (
            var x = -20.0;
            x < w + 40;
            x += gap * (0.7 + r.nextDouble() * 0.6)
          ) {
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
            Rect.fromCenter(
              center: Offset(w / 2, canvasH * fy),
              width: w * 1.3,
              height: 150,
            ),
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
            ..shader = ui.Gradient.radial(
              Offset(w / 2, bcy),
              640,
              [
                t.deviceBg2.withOpacity(0.86),
                t.deviceBg2.withOpacity(0.5),
                t.deviceBg2.withOpacity(0.0),
              ],
              [0.0, 0.55, 1.0],
            ),
        );
        // 떠다니는 잎
        for (var i = 0; i < 14; i++) {
          final lx = rng.nextDouble() * w,
              ly = rng.nextDouble() * canvasH * 0.75;
          canvas.save();
          canvas.translate(lx, ly);
          canvas.rotate(rng.nextDouble() * pi);
          canvas.drawOval(
            Rect.fromCenter(
              center: Offset.zero,
              width: 30 + rng.nextDouble() * 16,
              height: 14,
            ),
            Paint()..color = sage.withOpacity(0.38),
          );
          canvas.restore();
        }
        // 반딧불
        for (var i = 0; i < 12; i++) {
          final o = Offset(
            rng.nextDouble() * w,
            canvasH * (0.35 + rng.nextDouble() * 0.5),
          );
          canvas.drawCircle(
            o,
            9,
            Paint()
              ..color = const Color(0xFFFFE08A).withOpacity(0.55)
              ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
          );
          canvas.drawCircle(
            o,
            2.6,
            Paint()..color = const Color(0xFFFFF4C2).withOpacity(0.9),
          );
        }
        // 반짝이는 동그라미(보케) — 숲 위에 은은하게
        for (var i = 0; i < 12; i++) {
          canvas.drawCircle(
            Offset(rng.nextDouble() * w, rng.nextDouble() * canvasH * 0.85),
            26 + rng.nextDouble() * 90,
            Paint()
              ..color = (i.isEven ? const Color(0xFFFFE9B8) : Colors.white)
                  .withOpacity(0.10 + rng.nextDouble() * 0.10)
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
              ..color = (i.isEven ? t.accent : Colors.white).withOpacity(
                0.22 + rng.nextDouble() * 0.14,
              ),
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
            canvas.drawArc(
              Rect.fromCircle(center: ringC, radius: ringR[i]),
              -pi / 2,
              2 * pi * ringFill[i],
              false,
              rp..color = t.accent.withOpacity(0.55 - i * 0.13),
            );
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
        canvas.drawCircle(
          cy1,
          560,
          Paint()
            ..shader = ui.Gradient.radial(cy1, 560, [
              const Color(0xFF29E3FF).withOpacity(0.2),
              const Color(0xFF29E3FF).withOpacity(0.0),
            ]),
        );
        canvas.drawCircle(
          mg1,
          600,
          Paint()
            ..shader = ui.Gradient.radial(mg1, 600, [
              const Color(0xFFFF3DA8).withOpacity(0.16),
              const Color(0xFFFF3DA8).withOpacity(0.0),
            ]),
        );
        for (var i = 0; i < 10; i++) {
          canvas.drawCircle(
            Offset(rng.nextDouble() * w, rng.nextDouble() * canvasH),
            1.6 + rng.nextDouble() * 2.6,
            Paint()
              ..color = (i.isEven ? t.accent : t.textPrimary).withOpacity(
                0.14 + rng.nextDouble() * 0.2,
              ),
          );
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
        floor.shader = ui.Gradient.linear(
          Offset(0, horizon),
          Offset(0, canvasH),
          [cyan.withOpacity(0.0), cyan.withOpacity(0.30)],
        );
        for (var i = -9; i <= 9; i++) {
          canvas.drawLine(
            Offset(w / 2 + i * 26.0, horizon),
            Offset(w / 2 + i * 170.0, canvasH),
            floor,
          );
        }
        if (!forVideo) {
          for (var i = 1; i <= 8; i++) {
            final gy = horizon + (canvasH - horizon) * pow(i / 8, 2).toDouble();
            canvas.drawLine(Offset(0, gy), Offset(w, gy), floor);
          }
        }
        // 2) 양옆 회로선과 접점
        for (var n = 0; n < _cyberTraces.length; n++) {
          final pts = [
            for (final o in _cyberTraces[n]) Offset(o.dx, o.dy * canvasH),
          ];
          final col = n.isEven ? cyan : pink;
          final path = Path()..moveTo(pts.first.dx, pts.first.dy);
          for (final o in pts.skip(1)) {
            path.lineTo(o.dx, o.dy);
          }
          canvas.drawPath(
            path,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = col.withOpacity(0.34),
          );
          canvas.drawCircle(
            pts.last,
            9,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = col.withOpacity(0.7),
          );
          canvas.drawCircle(pts.last, 3, Paint()..color = col.withOpacity(0.9));
        }
        // 3) 모서리의 작은 시스템 표시
        TextPainter hud(String s, Color c) =>
            tp(s, st.latin(19, c, null), maxW: 400);
        hud(
          'SYS.2027',
          cyan.withOpacity(0.7),
        ).paint(canvas, const Offset(40, 44));
        final online = hud('ONLINE', pink.withOpacity(0.75));
        online.paint(canvas, Offset(w - 40 - online.width, 44));
        canvas.drawRect(
          Rect.fromLTWH(w - 62 - online.width, 52, 11, 11),
          Paint()..color = pink.withOpacity(0.85),
        );
      case 4: // 여행 경로
        final route = Path()
          ..moveTo(70, canvasH * .86)
          ..cubicTo(
            w * .1,
            canvasH * .55,
            w * .9,
            canvasH * .6,
            w - 70,
            canvasH * .12,
          );
        if (!forVideo) {
          _dashPath(
            canvas,
            route,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4
              ..color = t.accent.withOpacity(0.28),
            16,
            14,
          );
        }
        // 나침반 (왼쪽 위 모서리)
        final cmp = Offset(150, 190);
        canvas.drawCircle(
          cmp,
          64,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3
            ..color = t.accent.withOpacity(0.24),
        );
        canvas.drawCircle(
          cmp,
          46,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2
            ..color = t.accent.withOpacity(0.14),
        );
        for (var i = 0; i < 4; i++) {
          final ang = i * pi / 2;
          canvas.drawLine(
            cmp + Offset(cos(ang) * 64, sin(ang) * 64),
            cmp + Offset(cos(ang) * 80, sin(ang) * 80),
            Paint()
              ..strokeWidth = 3
              ..strokeCap = StrokeCap.round
              ..color = t.accent.withOpacity(0.28),
          );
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
        for (final xo in [
          Offset(w * 0.1, canvasH * 0.42),
          Offset(w * 0.91, canvasH * 0.6),
          Offset(w * 0.12, canvasH * 0.72),
        ]) {
          final xp = Paint()
            ..strokeWidth = 4
            ..strokeCap = StrokeCap.round
            ..color = t.accent.withOpacity(0.26);
          canvas.drawLine(
            xo + const Offset(-12, -12),
            xo + const Offset(12, 12),
            xp,
          );
          canvas.drawLine(
            xo + const Offset(12, -12),
            xo + const Offset(-12, 12),
            xp,
          );
        }
        for (var i = 0; i < 6; i++) {
          final side = i.isEven
              ? 40.0 + rng.nextDouble() * 120
              : w - 40 - rng.nextDouble() * 120;
          canvas.drawCircle(
            Offset(side, canvasH * (0.3 + rng.nextDouble() * 0.5)),
            2.5 + rng.nextDouble() * 2,
            Paint()..color = t.accent.withOpacity(0.25),
          );
        }
        for (final o in [
          Offset(70, canvasH * .86),
          Offset(w - 70, canvasH * .12),
        ]) {
          canvas.drawCircle(o, 13, Paint()..color = t.accent.withOpacity(0.4));
          canvas.drawCircle(
            o,
            24,
            Paint()
              ..style = PaintingStyle.stroke
              ..strokeWidth = 3
              ..color = t.accent.withOpacity(0.3),
          );
        }
    }

    // 아주 큰 연한 "2027" 워터마크 — 보드 뒤 빈 곳을 은은하게 채운다
    if (st.frame != 3) {
      // (창작자는 픽셀 글꼴이라 워터마크가 노이즈처럼 보여서 뺀다)
      final wm = tp(
        '2027',
        st
            .latin(430, t.accent.withOpacity(0.055), null)
            .copyWith(letterSpacing: 8),
        maxW: 1400,
      );
      wm.paint(
        canvas,
        Offset((w - wm.width) / 2, canvasH * 0.5 - wm.height / 2),
      );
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
    final radius = switch (st.frame) {
      2 => 8.0,
      1 => 34.0,
      4 => 16.0,
      0 => 14.0,
      _ => 24.0,
    };
    final rr = RRect.fromRectAndRadius(dst, Radius.circular(radius));
    if (st.frame == 1) {
      canvas.drawRRect(
        rr.shift(const Offset(0, 14)),
        Paint()
          ..color = Colors.black.withOpacity(0.22)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 28),
      );
    } else {
      canvas.drawRRect(
        rr.inflate(6),
        Paint()
          ..color = t.glowColor
          ..maskFilter = MaskFilter.blur(
            BlurStyle.normal,
            st.frame == 3 ? 38 : 26,
          ),
      );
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
        canvas.drawRRect(
          rr.deflate(12),
          stroke
            ..strokeWidth = 1.6
            ..color = t.accent.withOpacity(0.65),
        );
      case 1: // 얇은 테
        canvas.drawRRect(
          rr,
          stroke
            ..strokeWidth = 2.5
            ..color = t.accent.withOpacity(0.75),
        );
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
        _dashPath(
          canvas,
          Path()..addRRect(rr),
          stroke..strokeWidth = 4,
          22,
          12,
        );
      default: // 네온
        canvas.drawRRect(rr, stroke..strokeWidth = 3.5);
    }
    y += imgH + gapBx;

    // 무드 설명 (이름 · 유형 · 설명 · 해시태그)
    if (dm != null) {
      for (final p in [pLabel!, pTitle!, pTag!, pDesc!, pTags!]) {
        p.paint(canvas, Offset((w - p.width) / 2, y));
        y +=
            p.height +
            k *
                (identical(p, pLabel)
                    ? 8
                    : identical(p, pTitle)
                    ? 28
                    : identical(p, pTag)
                    ? 12
                    : identical(p, pDesc)
                    ? 14
                    : 0);
      }
    }
    final img = await recorder.endRecording().toImage(
      (w * sc).round(),
      (canvasH * sc).round(),
    );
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
        spec: tr(
          '${_pngSize(bytes)} · 세로 9:16 — 인스타 스토리에 딱 맞는 크기예요',
          '${_pngSize(bytes)} · vertical 9:16, made for Instagram stories',
        ),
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
          tr(
            '이 브라우저는 영상 저장을 지원하지 않아요. 스토리 이미지를 이용해 주세요.',
            'This browser cannot record video. Please use the story image.',
          ),
          error: true,
        );
        return;
      }
      _selectCard(null);
      if (_fitCardsInside()) _saveBoard();
      await Future.delayed(const Duration(milliseconds: 250));
      final boundary =
          _boardKey.currentContext?.findRenderObject()
              as RenderRepaintBoundary?;
      // 보드 없이 "틀"(배경·머리말·무드 설명)만 그린 이미지 — 보드는 프레임마다 실제 화면을 찍어 얹는다.
      final tpl = await _composeShareImage(story: true, forVideo: true);
      if (tpl == null || boundary == null) {
        _notify(
          tr(
            '보드를 불러오지 못했어요. 다시 시도해 주세요.',
            'Could not read the board. Please try again.',
          ),
          error: true,
        );
        return;
      }
      final rect = _storyBoardRect;
      final rad = _storyBoardRadius;
      _notify(
        tr(
          '영상을 만드는 중이에요… 5초만 기다려 주세요 🎬',
          'Making your video… about 5 seconds 🎬',
        ),
        seconds: 6,
      );

      const cw = 720, ch = 1280;
      const s = cw / 1080.0;
      final url = html.Url.createObjectUrlFromBlob(
        html.Blob([tpl], 'image/png'),
      );
      final tplImg = html.ImageElement(src: url);
      await tplImg.onLoad.first.timeout(const Duration(seconds: 10));
      final canvas = html.CanvasElement(width: cw, height: ch);
      final ctx = canvas.context2D;

      // ── 보드 화면을 계속 찍어 두는 루프 (보드의 실제 효과가 그대로 영상에 담긴다) ──
      html.CanvasElement? boardCv;
      var haveBoard = false, capturing = true;
      final ratio = (rect.width * s / boundary.size.width)
          .clamp(1.0, 3.0)
          .toDouble();
      Future<void> captureOnce() async {
        try {
          final im = await boundary.toImage(pixelRatio: ratio);
          final iw = im.width, ih = im.height;
          final bd = await im.toByteData(format: ui.ImageByteFormat.rawRgba);
          im.dispose();
          if (bd == null) return;
          boardCv ??= html.CanvasElement(width: iw, height: ih);
          boardCv!.context2D.putImageData(
            html.ImageData(
              Uint8ClampedList.view(
                bd.buffer,
                bd.offsetInBytes,
                bd.lengthInBytes,
              ),
              iw,
              ih,
            ),
            0,
            0,
          );
          haveBoard = true;
        } catch (e) {}
      }

      await captureOnce();
      () async {
        while (capturing) {
          await captureOnce();
          await Future.delayed(const Duration(milliseconds: 8));
        }
      }();

      final rec = html.MediaRecorder(canvas.captureStream(30), {
        'mimeType': mime,
        'videoBitsPerSecond': 4500000,
      });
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
      String rgba(Color c, double a) =>
          'rgba(${c.red},${c.green},${c.blue},${a.toStringAsFixed(3)})';
      final mood = _currentMood;
      final rng = Random(23);
      final bx = rect.left * s,
          by = rect.top * s,
          bw = rect.width * s,
          bh = rect.height * s,
          br = rad * s;
      final spark = [
        for (var i = 0; i < 26; i++)
          (
            x: rng.nextDouble() * cw,
            y: rng.nextDouble() * ch * 0.8,
            r: 4 + rng.nextDouble() * 8,
            ph: rng.nextDouble() * 6.28,
            sp: 1 + rng.nextDouble() * 2,
          ),
      ];
      final flies = [
        for (var i = 0; i < 16; i++)
          (
            x: rng.nextDouble() * cw,
            y: ch * (0.3 + rng.nextDouble() * 0.6),
            ph: rng.nextDouble() * 6.28,
            sp: 0.6 + rng.nextDouble(),
          ),
      ];
      final leaves = [
        for (var i = 0; i < 7; i++)
          (
            x: rng.nextDouble() * cw,
            y: rng.nextDouble() * ch,
            ph: rng.nextDouble() * 6.28,
            sp: 0.6 + rng.nextDouble() * 0.8,
          ),
      ];
      final bokeh = [
        for (var i = 0; i < 8; i++)
          (
            x: rng.nextDouble() * cw,
            y: rng.nextDouble() * ch * 0.85,
            r: 30 + rng.nextDouble() * 60,
            ph: rng.nextDouble() * 6.28,
          ),
      ];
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
            final g = ctx.createRadialGradient(
              cw / 2,
              0,
              10,
              cw / 2,
              0,
              900 * s,
            );
            g.addColorStop(0, rgba(acc, 0.07 + 0.10 * p));
            g.addColorStop(1, rgba(acc, 0));
            ctx.fillStyle = g;
            ctx.fillRect(0, 0, cw, 1100 * s);
          case 'soft_life': // 동그라미 보케가 천천히 맥동
            for (final b in bokeh) {
              final g = ctx.createRadialGradient(
                b.x,
                b.y,
                1,
                b.x,
                b.y,
                b.r * s * 1.4,
              );
              final a = 0.07 + 0.08 * (0.5 + 0.5 * sin(t * 0.9 + b.ph));
              g.addColorStop(0, 'rgba(255,233,184,${a.toStringAsFixed(3)})');
              g.addColorStop(1, 'rgba(255,233,184,0)');
              ctx.fillStyle = g;
              ctx.fillRect(
                b.x - b.r * 2 * s,
                b.y - b.r * 2 * s,
                b.r * 4 * s,
                b.r * 4 * s,
              );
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
              ctx.arc(
                1080 * 0.86 * s,
                1920 * 0.098 * s,
                rr[i] * s,
                -pi / 2,
                -pi / 2 + 2 * pi * ff[i] * e,
              );
              ctx.stroke();
            }
          case 'cyber_dream': // 네온 빛이 천천히 숨 쉬고, 얇은 스캔 빛이 한 번씩 내려간다
            final pa = 0.5 + 0.5 * sin(t * 1.3);
            final g1 = ctx.createRadialGradient(
              0,
              ch * 0.18,
              10,
              0,
              ch * 0.18,
              560 * s,
            );
            g1.addColorStop(
              0,
              'rgba(41,227,255,${(0.10 + 0.12 * pa).toStringAsFixed(3)})',
            );
            g1.addColorStop(1, 'rgba(41,227,255,0)');
            ctx.fillStyle = g1;
            ctx.fillRect(0, 0, cw, ch * 0.7);
            final g2 = ctx.createRadialGradient(
              cw,
              ch * 0.82,
              10,
              cw,
              ch * 0.82,
              600 * s,
            );
            g2.addColorStop(
              0,
              'rgba(255,61,168,${(0.08 + 0.10 * (1 - pa)).toStringAsFixed(3)})',
            );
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
              ctx.fillStyle =
                  'rgba(41,227,255,${(0.30 * f).toStringAsFixed(3)})';
              ctx.fillRect(0, horizon + (ch - horizon) * f * f, cw, 1.6);
            }
            // 회로선을 따라 달리는 빛
            for (var n = 0; n < _cyberTraces.length; n++) {
              final pts = [
                for (final o in _cyberTraces[n]) Offset(o.dx * s, o.dy * ch),
              ];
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
              final g = ctx.createRadialGradient(
                at.dx,
                at.dy,
                0.5,
                at.dx,
                at.dy,
                14 * s,
              );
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
            final px =
                v * v * v * x0 +
                3 * v * v * u * c1x +
                3 * v * u * u * c2x +
                u * u * u * x3;
            final py =
                v * v * v * y0 +
                3 * v * v * u * c1y +
                3 * v * u * u * c2y +
                u * u * u * y3;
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
              final fx = f.x + sin(t * 0.5 * f.sp + f.ph) * 34 * s,
                  fy = f.y + cos(t * 0.4 * f.sp + f.ph) * 26 * s;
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
            rrPath(
              bx + 5 * s,
              by + 5 * s,
              bw - 10 * s,
              bh - 10 * s,
              max(2.0, br - 5 * s),
            );
            ctx.clip();
            ctx.drawImageScaled(
              boardCv!,
              bx + 5 * s,
              by + 5 * s,
              bw - 10 * s,
              bh - 10 * s,
            );
            ctx.restore();
          }
          overlayFront(t);
          if (tm < totalMs) {
            html.window.requestAnimationFrame(frame);
          } else if (!finished.isCompleted) {
            finished.complete();
          }
        } catch (err) {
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
      final Uint8List bytes = res is Uint8List
          ? res
          : Uint8List.view(res as ByteBuffer);
      final ext = type.contains('mp4') ? 'mp4' : 'webm';
      if (mounted) setState(() => _isExporting = false);
      _showVideoPreview(bytes, type, ext);
    } catch (e) {
      _notify('Error: $e', error: true);
    } finally {
      if (mounted) setState(() => _isExporting = false);
    }
  }
}

/// 창작자 배경의 회로선 (x 는 1080 폭 기준, y 는 이미지 높이에 대한 비율)
const List<List<Offset>> _cyberTraces = [
  [Offset(0, 0.20), Offset(70, 0.20), Offset(118, 0.228), Offset(118, 0.31)],
  [Offset(0, 0.56), Offset(52, 0.56), Offset(52, 0.64), Offset(124, 0.682)],
  [
    Offset(1080, 0.34),
    Offset(1008, 0.34),
    Offset(962, 0.367),
    Offset(962, 0.45),
  ],
  [
    Offset(1080, 0.70),
    Offset(1030, 0.70),
    Offset(1030, 0.63),
    Offset(958, 0.588),
  ],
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
  final TextStyle Function(double size, Color color, List<Shadow>? shadows)
  latin;

  /// 한글 글꼴 (무드 이름·설명)
  final TextStyle Function(double size, Color color, FontWeight? weight) ko;
  final double latinSpacing;

  /// 테두리: 0 이중 금테, 1 얇은 테, 2 각진 테, 3 네온, 4 점선
  final int frame;

  /// 배경: 0 반짝이, 1 보케, 2 격자, 3 네온 점, 4 여행 경로
  final int bg;
}
