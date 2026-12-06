import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform;
// ignore: avoid_web_libraries_in_flutter
import 'dart:html' as html;

/// App version and build number. Shown small on screen so you can tell which version a phone is running.
/// The build number is passed in by `tools/build_web.sh` via `--dart-define=BUILD_ID=...`.
const kAppVersion = '1.25.0';
const kBuildId = String.fromEnvironment('BUILD_ID', defaultValue: 'dev');
String get kVersionLabel => 'v$kAppVersion · $kBuildId';

/// On phones / narrow screens, use a lighter mode: fewer endless animations and large blurred shadows,
/// to reduce GPU/memory load (mobile browsers may kill heavy pages).
final bool kLite =
    defaultTargetPlatform == TargetPlatform.iOS ||
    defaultTargetPlatform == TargetPlatform.android ||
    (html.window.innerWidth ?? 1000) < 700;
