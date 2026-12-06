import 'dart:js_interop';

/// Anonymous usage counters (no personal data, no photos, no board contents).
///
/// `window.vbTrack` is defined in web/index.html. It does nothing until a
/// GoatCounter site code is filled in there, so calling [track] is always safe.
@JS('vbTrack')
external void _vbTrack(String name);

void track(String name) {
  try {
    _vbTrack(name);
  } catch (_) {}
}
