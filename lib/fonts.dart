import 'package:google_fonts/google_fonts.dart';

/// Name google_fonts uses when it registers the full Jua font.
const kFullJuaFamily = 'Jua_regular';

/// The bundled Jua (assets/fonts, built by tools/make_jua_subset.py) already holds every
/// character the app's own text uses, so nothing is downloaded for normal use.
/// The full font (about 1.3 MB) is only fetched when the user opens the text editor,
/// in case they type Korean that is not in the subset.
bool _started = false;
void ensureFullJua() {
  if (_started) return;
  _started = true;
  GoogleFonts.jua();
}

/// If the full Jua was requested, waits until it has been downloaded
/// (image export draws straight onto a canvas). Does not start a download itself.
Future<void> ensureFullJuaLoaded() async {
  if (!_started) return;
  try {
    await GoogleFonts.pendingFonts();
  } catch (_) {}
}
