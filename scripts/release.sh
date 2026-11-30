#!/usr/bin/env bash
# Publishes a GitHub release that the in-game updater (Settings > Updates)
# picks up.
#
#   scripts/release.sh full    New app release. project.godot's version and
#                              GameVersion.VERSION (game/version.gd) must match.
#                              Uploads verdant.apk, verdant-windows.zip and an
#                              update.json with no patches.
#   scripts/release.sh patch   Content update for the installed app. Keep
#                              project.godot's version (the "base") and bump
#                              only GameVersion.VERSION. Rebuilds the base from
#                              its git tag, exports only the changed files as
#                              patch packs, and uploads them with update.json
#                              (plus fresh full builds for new installs).
#   add --dry-run to build everything without publishing.
#
# Release notes come from docs/releases/v<version>.md.
#
# A patch can't change project settings, autoloads, export options or the
# engine version: those need a full release.
#
# Environment: GODOT, ANDROID_HOME, JAVA_HOME (as for build_android.sh);
# `gh` authenticated for the repository.
set -euo pipefail

MODE="${1:?usage: release.sh full|patch [--dry-run]}"
DRY="${2:-}"
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REPO="$(sed -n 's/^const REPO := "\(.*\)".*/\1/p' "$ROOT/game/version.gd")"
BASE="$(sed -n 's/^config\/version="\(.*\)"/\1/p' "$ROOT/game/project.godot")"
VER="$(sed -n 's/^const VERSION := "\(.*\)"/\1/p' "$ROOT/game/version.gd")"
OUT="$ROOT/build/release-$VER"
NOTES="$ROOT/docs/releases/v$VER.md"
[ -f "$NOTES" ] || { echo "Missing release notes: $NOTES" >&2; exit 1; }
rm -rf "$OUT"
mkdir -p "$OUT"

case "$MODE" in
  full)
    [ "$BASE" = "$VER" ] || { echo "Full release: project.godot ($BASE) and version.gd ($VER) must match" >&2; exit 1; } ;;
  patch)
    [ "$BASE" != "$VER" ] || { echo "Patch release: bump GameVersion.VERSION above the base $BASE" >&2; exit 1; } ;;
  *) echo "Unknown mode $MODE" >&2; exit 1 ;;
esac

# Full builds (every release carries them, for new installs).
bash "$ROOT/scripts/build_android.sh" debug
cp "$ROOT/build/verdant-debug.apk" "$OUT/verdant.apk"
bash "$ROOT/scripts/build_windows.sh"
cp "$ROOT/build/verdant-windows.zip" "$OUT/verdant-windows.zip"

PATCHES="{}"
if [ "$MODE" = "patch" ]; then
  # Rebuild the base app's packs from its tag, then export the difference.
  SRC="$ROOT/build/base-src"
  rm -rf "$SRC"
  git -C "$ROOT" worktree remove --force "$SRC" 2>/dev/null || true
  git -C "$ROOT" fetch -q origin "refs/tags/v$BASE:refs/tags/v$BASE" 2>/dev/null || true
  git -C "$ROOT" worktree add -q --detach "$SRC" "v$BASE"
  "$GODOT" --headless --path "$SRC/game" --import >/dev/null 2>&1 || true
  "$GODOT" --headless --path "$ROOT/game" --import >/dev/null 2>&1 || true
  PATCHES="{"
  SEP=""
  for PAIR in "android:Android" "windows:Windows"; do
    KEY="${PAIR%%:*}"
    PRESET="${PAIR#*:}"
    "$GODOT" --headless --path "$SRC/game" --export-pack "$PRESET" "$OUT/base-$KEY.pck" >/dev/null 2>&1
    NAME="verdant-patch-$KEY.pck"
    "$GODOT" --headless --path "$ROOT/game" --export-patch "$PRESET" "$OUT/$NAME" --patches "$OUT/base-$KEY.pck" \
      >"$OUT/$KEY-patch.log" 2>&1 || { cat "$OUT/$KEY-patch.log" >&2; exit 1; }
    SIZE="$(stat -c %s "$OUT/$NAME")"
    SHA="$(sha256sum "$OUT/$NAME" | cut -d' ' -f1)"
    PATCHES="$PATCHES$SEP\"$KEY\": {\"name\": \"$NAME\", \"size\": $SIZE, \"sha256\": \"$SHA\"}"
    SEP=", "
    rm -f "$OUT/base-$KEY.pck"
  done
  PATCHES="$PATCHES}"
  git -C "$ROOT" worktree remove --force "$SRC"
fi

python3 - "$OUT/update.json" "$VER" "$BASE" "$NOTES" "$PATCHES" <<'PY'
import json, sys
out, ver, base, notes, patches = sys.argv[1:]
json.dump({"version": ver, "base": base, "notes": open(notes).read().strip(),
           "patches": json.loads(patches),
           "full": {"android": "verdant.apk", "windows": "verdant-windows.zip"}},
          open(out, "w"), indent=2)
PY
echo "Built release $VER (base $BASE) in $OUT:"
ls -la "$OUT"
[ "$DRY" = "--dry-run" ] && exit 0

SHA_HEAD="$(git -C "$ROOT" rev-parse HEAD)"
REL="$(python3 - "$VER" "$SHA_HEAD" "$NOTES" <<'PY'
import json, sys
ver, sha, notes = sys.argv[1:]
print(json.dumps({"tag_name": "v" + ver, "target_commitish": sha, "name": "Verdant " + ver,
                  "body": open(notes).read().strip(), "draft": False, "prerelease": False}))
PY
)"
ID="$(echo "$REL" | gh api -X POST "repos/$REPO/releases" --input - --jq .id)"
for F in "$OUT"/*; do
  case "$F" in *.log) continue ;; esac
  gh api -X POST "https://uploads.github.com/repos/$REPO/releases/$ID/assets?name=$(basename "$F")" \
    -H "Content-Type: application/octet-stream" --input "$F" --jq .name
done
echo "Published https://github.com/$REPO/releases/tag/v$VER"
