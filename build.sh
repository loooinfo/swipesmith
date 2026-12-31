#!/bin/sh
# Builds build/SwipeSmith.app.
#
#   ./build.sh             build for this Mac
#   ./build.sh --install   build, then copy the app to /Applications
#                          (falls back to ~/Applications if not writable)
#   ./build.sh --release   universal (Apple Silicon + Intel) build plus
#                          build/SwipeSmith.zip; needs a full Xcode install
#
# Set SWIPESMITH_NO_SWIFTPM_SANDBOX=1 when SwiftPM's own sandbox is blocked
# by the environment you build in.
set -eu
cd "$(dirname "$0")"

NAME=SwipeSmith
BUNDLE_ID=com.cuizhe.swipesmith
MODE="${1:-}"
ARCH_FLAGS=""
SANDBOX_FLAG=""
if [ "$MODE" = "--release" ]; then
    ARCH_FLAGS="--arch arm64 --arch x86_64"
fi
if [ "${SWIPESMITH_NO_SWIFTPM_SANDBOX:-0}" = "1" ]; then
    SANDBOX_FLAG="--disable-sandbox"
fi

# shellcheck disable=SC2086
swift build -c release $ARCH_FLAGS $SANDBOX_FLAG
# shellcheck disable=SC2086
BIN="$(swift build -c release $ARCH_FLAGS $SANDBOX_FLAG --show-bin-path)/$NAME"

APP="build/$NAME.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp "$BIN" "$APP/Contents/MacOS/$NAME"
cp Resources/Info.plist "$APP/Contents/Info.plist"
cp Resources/AppIcon.icns "$APP/Contents/Resources/AppIcon.icns"
codesign --force --sign - --identifier "$BUNDLE_ID" "$APP"
echo "built $APP"

case "$MODE" in
    --install)
        # Stop a running copy first: replacing the bundle underneath a live process leaves the
        # old binary running and the new copy would exit on the single-instance check.
        if pgrep -x "$NAME" >/dev/null 2>&1; then
            echo "stopping running $NAME"
            pkill -x "$NAME" 2>/dev/null || true
            i=0
            while pgrep -x "$NAME" >/dev/null 2>&1 && [ "$i" -lt 30 ]; do
                sleep 0.1
                i=$((i + 1))
            done
        fi
        if [ -w /Applications ]; then
            INSTALL_DIR=/Applications
        else
            INSTALL_DIR="$HOME/Applications"
        fi
        mkdir -p "$INSTALL_DIR"
        rm -rf "$INSTALL_DIR/$NAME.app"
        cp -R "$APP" "$INSTALL_DIR/"
        echo "installed $INSTALL_DIR/$NAME.app"
        echo "note: ad-hoc re-sign may reset Accessibility permission; re-enable $NAME in System Settings if needed"
        ;;
    --release)
        rm -f "build/$NAME.zip"
        ditto -c -k --keepParent "$APP" "build/$NAME.zip"
        shasum -a 256 "build/$NAME.zip"
        ;;
esac
