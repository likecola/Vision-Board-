#!/usr/bin/env bash
# Release web build. Always builds clean, and puts the build number in the
# main.dart.js file name so phones/browsers can't reuse an old file
# (GitHub Pages lets files be cached for 10 minutes).
set -euo pipefail
cd "$(dirname "$0")/.."
H="$(date +%m%d-%H%M)"

rm -rf build/web
flutter build web --release --base-href "/Vision-Board-/" --dart-define=BUILD_ID="$H"

cd build/web
mv main.dart.js "main.$H.dart.js"
perl -pi -e "s/main\\.dart\\.js/main.$H.dart.js/g" flutter_bootstrap.js
perl -pi -e "s#src=\"flutter_bootstrap\\.js\"#src=\"flutter_bootstrap.js?v=$H\"#" index.html

# Audit: any old names left, any images mixed in?
# main.dart.js inside flutter.js is just the loader's default string, so it is ignored.
if grep -l "main\.dart\.js" flutter_bootstrap.js index.html >/dev/null 2>&1; then echo "WARN: a main.dart.js reference is still there"; fi
echo "images: $(find . -type f \( -iname '*.jpg' -o -iname '*.jpeg' \) | wc -l)"
echo "build id: $H"
