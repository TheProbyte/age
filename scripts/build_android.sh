#!/usr/bin/env bash
# Builds an Iron Frontier APK headlessly. Used by CI, and works locally too.
#
#   scripts/build_android.sh debug    -> build/iron-frontier-debug.apk
#   scripts/build_android.sh release  -> build/iron-frontier.apk (needs a release keystore)
#
# Environment:
#   GODOT            path to the Godot 4.7 editor binary (default: godot)
#   ANDROID_HOME     Android SDK with build-tools (apksigner) and platform-tools
#   JAVA_HOME        JDK 17
#   Debug signing:   GODOT_ANDROID_KEYSTORE_DEBUG_PATH / _USER / _PASSWORD
#                    (a throwaway debug keystore is generated if unset)
#   Release signing: GODOT_ANDROID_KEYSTORE_RELEASE_PATH / _USER / _PASSWORD
set -euo pipefail

MODE="${1:-debug}"
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
: "${ANDROID_HOME:?ANDROID_HOME must point to an Android SDK}"
: "${JAVA_HOME:?JAVA_HOME must point to a JDK 17}"

# Godot reads the SDK and JDK paths from editor settings, not from the
# environment, so write a minimal settings file for this Godot version.
VER="$("$GODOT" --headless --version | sed -E 's/^([0-9]+\.[0-9]+).*/\1/')"
CFG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/godot"
mkdir -p "$CFG_DIR"
SETTINGS="$CFG_DIR/editor_settings-$VER.tres"
if [ ! -f "$SETTINGS" ]; then
  printf '[gd_resource type="EditorSettings" format=3]\n\n[resource]\n' > "$SETTINGS"
fi
sed -i '/^export\/android\/android_sdk_path/d; /^export\/android\/java_sdk_path/d' "$SETTINGS"
echo "export/android/android_sdk_path = \"$ANDROID_HOME\"" >> "$SETTINGS"
echo "export/android/java_sdk_path = \"$JAVA_HOME\"" >> "$SETTINGS"

if [ "$MODE" = "debug" ] && [ -z "${GODOT_ANDROID_KEYSTORE_DEBUG_PATH:-}" ]; then
  KS="$ROOT/build/debug.keystore"
  mkdir -p "$ROOT/build"
  if [ ! -f "$KS" ]; then
    "$JAVA_HOME/bin/keytool" -genkeypair -keystore "$KS" -storepass android \
      -alias androiddebugkey -keypass android -keyalg RSA -keysize 2048 \
      -validity 10000 -dname "CN=Android Debug,O=Android,C=US" >/dev/null
  fi
  export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$KS"
  export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
  export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
fi

mkdir -p "$ROOT/build"
"$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true
if [ "$MODE" = "release" ]; then
  OUT="$ROOT/build/iron-frontier.apk"
  "$GODOT" --headless --path "$ROOT/game" --export-release "Android" "$OUT"
else
  OUT="$ROOT/build/iron-frontier-debug.apk"
  "$GODOT" --headless --path "$ROOT/game" --export-debug "Android" "$OUT"
fi
test -s "$OUT" || { echo "Export failed: $OUT missing" >&2; exit 1; }
echo "Built $OUT ($(du -h "$OUT" | cut -f1))"
