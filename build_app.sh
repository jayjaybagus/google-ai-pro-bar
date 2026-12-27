#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"

# Usage: ./build_app.sh [--restart]   (--restart replaces the running app with the new build)
# Tests and release build run side by side; separate folders, because SwiftPM locks its build folder.
swift test --scratch-path .build/tests & TESTS=$!
swift build -c release & BUILD=$!
STATUS=0
wait "$TESTS" || { echo "Tests failed" >&2; STATUS=1; }
wait "$BUILD" || { echo "Build failed" >&2; STATUS=1; }
[[ $STATUS -eq 0 ]] || exit 1

# The Google sign-in is stored per bundle ID. An untracked local.env can set BUNDLE_ID to keep an existing one.
if [[ -f local.env ]]; then source ./local.env; fi
BUNDLE_ID="${BUNDLE_ID:-io.github.jayjaybagus.googleaiprobar}"

APP="build/GoogleAIProBar.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"

cp .build/release/GoogleAIProBar "$APP/Contents/MacOS/GoogleAIProBar"

cat > "$APP/Contents/Info.plist" <<EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleDevelopmentRegion</key>
    <string>en</string>
    <key>CFBundleExecutable</key>
    <string>GoogleAIProBar</string>
    <key>CFBundleIdentifier</key>
    <string>${BUNDLE_ID}</string>
    <key>CFBundleInfoDictionaryVersion</key>
    <string>6.0</string>
    <key>CFBundleName</key>
    <string>Google AI Pro</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>CFBundleShortVersionString</key>
    <string>1.1.0</string>
    <key>CFBundleVersion</key>
    <string>2</string>
    <key>LSMinimumSystemVersion</key>
    <string>14.0</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

codesign --force --deep --sign - "$APP"
echo "Built: $(pwd)/$APP"

if [[ "${1:-}" == "--restart" ]]; then
    if pkill -x GoogleAIProBar; then
        while pgrep -x GoogleAIProBar >/dev/null; do sleep 0.2; done
    fi
    open -g "$APP"
    echo "Restarted."
fi
