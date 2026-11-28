# Iron Frontier

A mobile real-time strategy game for Android, built with Godot 4. It's set in an original
1700s flintlock-fantasy world, and its depth is inspired by Age of Empires III: ages, a card
deck shipped from your Capital, an explorer hero, and hard unit counters.

![Phase 0 group move](docs/screenshots/phase0-group-move.png)

## Status: Phase 0 (tech spike)

The current build proves the risky technical parts:

- **Deterministic lockstep-ready simulation** (`game/sim/`)
  - Integer-only math with a fixed 10 Hz tick
  - Every change goes through a command; state hashes detect desyncs
- **Flow-field pathfinding**
  - Built on worker threads; group moves with separation and bump arrival
  - 300 units on a 160×160 map
- **Low-poly "chunky storybook" rendering**
  - MultiMesh instancing, toon shading, team colors through instance data
- **Touch controls**
  - Tap to select or move, double-tap to select a type, drag to pan
  - Pinch to zoom, twist to rotate, and a Box toggle for box-select
- **Headless tests**: determinism, pathing and a benchmark
- **APK export from the command line**, plus a GitHub Actions workflow

See the docs for the full plan:

- [Game design](docs/iron-frontier-gdd.md)
- [Technical plan](docs/technical-plan.md)
- [AoE3 research](docs/aoe3-research.md)

## Install on Android

1. Get `iron-frontier-debug.apk`:
   - From the **Actions** tab: open the latest *Android build* run and download its
     artifact.
   - Or from a **Release** (version tags).
2. On the phone, allow *Install unknown apps* for your browser or file manager.
3. Open the APK and install it. You need Android 7+ and a 64-bit ARM device.

### Controls (Phase 0)

| Touch | Action |
|---|---|
| Tap a blue soldier | Select it |
| Double-tap a soldier | Select all your soldiers on screen |
| Tap ground (with a selection) | Move there |
| One-finger drag | Pan |
| **Box** button, then drag | Box-select |
| Pinch / two-finger drag | Zoom / pan |
| Two-finger twist, or **Rot** buttons | Rotate the camera 90° |
| **All** / **Clear** / **Home** / **+100** | Select all / deselect / jump to base / spawn 100 more units |

On desktop: left-click or drag to select, right-click to move, the mouse wheel zooms, WASD
pans, and Q/E rotate.

The red army is a placeholder bot that keeps marching around the map to stress-test
pathfinding. The top-left panel shows FPS, sim cost and the determinism hash.

## Develop

The project needs Godot **4.7.2**.

```bash
# Open in the editor
godot --path game -e

# Headless tests (determinism, pathing, benchmark)
GODOT=godot scripts/run_tests.sh

# Build a debug APK. Needs an Android SDK with build-tools and platform-tools,
# plus JDK 17 and the Godot export templates.
GODOT=godot ANDROID_HOME=~/Android/Sdk JAVA_HOME=/path/to/jdk17 scripts/build_android.sh debug
```

### Release signing

A signed release APK is built when you push a version tag (`v*`). It needs these repository
secrets:

- `ANDROID_RELEASE_KEYSTORE_BASE64`: run `base64 -w0 release.keystore`
- `ANDROID_RELEASE_KEYSTORE_ALIAS`
- `ANDROID_RELEASE_KEYSTORE_PASSWORD`

Never commit keystores.

## Layout

```
game/
  sim/    deterministic simulation (no engine nodes, integers only)
  ai/     bots: issue commands like players
  view/   3D rendering, camera, meshes
  input/  touch and mouse gestures
  ui/     HUD
  tests/  headless test runner
scripts/  build and test scripts (used by CI)
docs/     design and technical docs
```
