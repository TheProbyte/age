#!/usr/bin/env bash
# Publishes a game update that the in-game updater (Settings > Updates) finds.
# Updates live in the repository: the updater reads updates/update.json from the
# default branch (raw.githubusercontent.com), so publishing an update means
# running this script, then committing and pushing updates/.
#
#   scripts/release.sh patch   Content update for the installed app (most
#                              releases). Keep project.godot's version (the
#                              "base") and bump only GameVersion.VERSION in
#                              game/version.gd. Rebuilds the base app's files from
#                              its commit, exports only the changed files as small
#                              patch packs into updates/patches/, and rewrites
#                              updates/update.json.
#   scripts/release.sh full    New app (engine upgrade, project or export settings,
#                              autoloads). Set the same version in project.godot,
#                              version.gd and the export presets first. Builds the
#                              APK and Windows zip into build/release-<version>/
#                              (to hand out) and makes this commit the new base.
#
# Release notes come from docs/releases/v<version>.md. game/ must have no
# uncommitted changes, so the base commit matches what was built.
#
# Environment: GODOT, ANDROID_HOME, JAVA_HOME (as for build_android.sh).
set -euo pipefail

MODE="${1:?usage: release.sh patch|full}"
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
BASE="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/game/project.godot")"
VER="$(sed -n 's/^const VERSION := "\(.*\)"/\1/p' "$ROOT/game/version.gd")"
NOTES="$ROOT/docs/releases/v$VER.md"
MAN="$ROOT/updates/update.json"
[ -f "$NOTES" ] || { echo "Missing release notes: $NOTES" >&2; exit 1; }
if [ -n "$(git -C "$ROOT" status --porcelain -- game)" ]; then
  echo "Commit the changes under game/ first." >&2
  exit 1
fi
mkdir -p "$ROOT/updates/patches"
HEAD_SHA="$(git -C "$ROOT" rev-parse HEAD)"
PRESETS="android:Android windows:Windows linux:Linux"

write_manifest() { # base_commit patches_json
  python3 - "$MAN" "$VER" "$BASE" "$1" "$NOTES" "$2" <<'PY'
import json, sys
out, ver, base, commit, notes, patches = sys.argv[1:]
json.dump({"version": ver, "base": base, "base_commit": commit,
           "notes": open(notes).read().strip(), "patches": json.loads(patches), "full": {}},
          open(out, "w"), indent=2)
open(out, "a").write("\n")
PY
}

case "$MODE" in
  full)
    [ "$BASE" = "$VER" ] || { echo "Full release: project.godot ($BASE) and version.gd ($VER) must match" >&2; exit 1; }
    OUT="$ROOT/build/release-$VER"
    rm -rf "$OUT"
    mkdir -p "$OUT"
    bash "$ROOT/scripts/build_android.sh" debug
    cp "$ROOT/build/verdant-debug.apk" "$OUT/verdant.apk"
    bash "$ROOT/scripts/build_windows.sh"
    cp "$ROOT/build/verdant-windows.zip" "$OUT/verdant-windows.zip"
    # A new app has every file: patches for the old base are no longer needed.
    rm -f "$ROOT"/updates/patches/*.pck
    write_manifest "$HEAD_SHA" "{}"
    echo "Built the $VER app in $OUT. It is the new base ($HEAD_SHA)."
    ;;
  patch)
    [ "$BASE" != "$VER" ] || { echo "Patch release: bump GameVersion.VERSION above the base $BASE" >&2; exit 1; }
    BASE_SHA="$(python3 -c 'import json,sys; m=json.load(open(sys.argv[1])); print(m["base_commit"] if m.get("base")==sys.argv[2] else "")' "$MAN" "$BASE")"
    [ -n "$BASE_SHA" ] || { echo "updates/update.json has no commit for base $BASE (make a full release first)" >&2; exit 1; }
    SRC="$ROOT/build/base-src"
    git -C "$ROOT" worktree remove --force "$SRC" 2>/dev/null || rm -rf "$SRC"
    git -C "$ROOT" worktree add -q --detach "$SRC" "$BASE_SHA"
    "$GODOT" --headless --path "$SRC/game" --import >/dev/null 2>&1 || true
    "$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true
    rm -f "$ROOT"/updates/patches/*.pck
    PATCHES="{"
    SEP=""
    for PAIR in $PRESETS; do
      KEY="${PAIR%%:*}"
      PRESET="${PAIR#*:}"
      BASEPCK="$ROOT/build/base-$KEY.pck"
      "$GODOT" --headless --path "$SRC/game" --export-pack "$PRESET" "$BASEPCK" >/dev/null 2>&1
      NAME="patches/$VER-$KEY.pck"
      "$GODOT" --headless --path "$ROOT/game" --export-patch "$PRESET" "$ROOT/updates/$NAME" --patches "$BASEPCK" \
        >"$ROOT/build/patch-$KEY.log" 2>&1 || { cat "$ROOT/build/patch-$KEY.log" >&2; exit 1; }
      SIZE="$(stat -c %s "$ROOT/updates/$NAME")"
      SHA="$(sha256sum "$ROOT/updates/$NAME" | cut -d' ' -f1)"
      PATCHES="$PATCHES$SEP\"$KEY\": {\"name\": \"$NAME\", \"size\": $SIZE, \"sha256\": \"$SHA\"}"
      SEP=", "
      rm -f "$BASEPCK"
      echo "  $KEY patch: $SIZE bytes"
    done
    PATCHES="$PATCHES}"
    git -C "$ROOT" worktree remove --force "$SRC"
    write_manifest "$BASE_SHA" "$PATCHES"
    echo "Built the $VER update for app $BASE."
    ;;
  *) echo "Unknown mode $MODE" >&2; exit 1 ;;
esac
echo "Now commit and push updates/ (and the release notes) to publish it."
