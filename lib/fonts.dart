import 'package:google_fonts/google_fonts.dart';

/// Name google_fonts uses when it registers the full Jua font.
const kFullJuaFamily = 'Jua_regular';

/// Korean characters missing from the bundled Jua (a subset of commonly used glyphs, in assets/fonts)
/// are filled in from this full font. The file is large (several MB), so it is downloaded once, only when needed.
/// Starting it when START is pressed in the intro means it is ready by the time the quiz screen is reached.
bool _started = false;
void ensureFullJua() {
  if (_started) return;
  _started = true;
  GoogleFonts.jua();
}

/// Waits until the full Jua has actually been downloaded (for image export, which draws straight onto a canvas).
Future<void> ensureFullJuaLoaded() async {
  ensureFullJua();
  try {
    await GoogleFonts.pendingFonts();
  } catch (_) {}
}
