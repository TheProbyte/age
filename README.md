# Iron Frontier

A mobile real-time strategy game for Android, built with Godot 4. It's set in an original
1700s flintlock-fantasy world, and its depth is inspired by Age of Empires III: ages, a card
deck shipped from your Capital, an explorer hero, and hard unit counters.

![Phase 1 base](docs/screenshots/phase1-base.png)

## Status: Phase 1 (core loop) is playable

You play a skirmish against an AI (Easy, Normal or Hard). Both sides are the Aurelian Empire.

- **Economy**
  - Food, Wood and Gold come from berries, elk, trees, gold mines, Mills and Plantations.
  - Gathering needs no drop-off, as in AoE3.
  - Forests recede as they're cut.
- **Construction**: Settlers build Houses, Mills, Plantations, Barracks, Stables,
  Foundries and Outposts. Sites rise from the ground as they're built.
- **Military**: 7 unit types with a hard counter web.
  - Fusilier, Chasseur and Pikeguard (infantry)
  - Cuirassier and Dragoon (cavalry)
  - Field Gun and Long Gun (artillery)
- **Ages**: Expedition, then Colony, then Citadel. At each advance you choose one of three
  **Ministers** for a reward.
- **Capital shipments**: everything earns **Renown**. Spend it to ship 18 cards: resources,
  settlers, troops, and economic or military upgrades.
- **Skirmish AI**: it booms, times its age-ups, ships cards, builds counter-armies, defends
  and attacks in waves.
- **Win condition**: destroy the enemy Town Hall.
- **Deterministic lockstep sim**: integer math, threaded flow fields built from map
  snapshots, and state hashing. It's ready for multiplayer.

| | |
|---|---|
| ![Battle](docs/screenshots/phase1-battle.png) | ![Cards](docs/screenshots/phase1-cards.png) |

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

### How to play

| Touch | Action |
|---|---|
| Tap your unit | Select it |
| Double-tap your unit | Select all of that type on screen |
| **Box** button, then drag | Box-select |
| Tap ground / berries / elk / trees / mine | Move / gather (with Settlers) |
| Tap an enemy | Attack |
| Tap your construction site, Mill or Plantation | Build / work it (with Settlers) |
| Tap a building | Select it: train units, **Age Up** (Town Hall), and tap the map to set a rally point |
| Command card (bottom right) | Build menu for Settlers; **Attack move** / **Stop** for troops |
| **Ship** (top right, glows when ready) | Choose a Capital card |
| **Idle** / **Army** / **Home** | Next idle Settler / select the army / jump to your base |
| One finger / pinch / twist | Pan / zoom / rotate the camera |

On desktop: left-click selects, right-click commands, the mouse wheel zooms, WASD pans, and
Q/E rotate.

**Tips**
- Keep the Town Hall training Settlers.
- Build Houses before you hit the population cap.
- Advance to the Colony Age for troops.
- Counter what the enemy fields:
  - Pikes and Fusiliers vs cavalry
  - Chasseurs vs infantry
  - Cuirassiers vs Chasseurs and guns

## Develop

The project needs Godot **4.7.2**.

```bash
# Open in the editor
godot --path game -e

# Headless tests: sim (determinism, economy, counters, AI match) and UI flow
GODOT=godot scripts/run_tests.sh          # add --quick to skip the AI match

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
  data/   game data: units, buildings, resources, cards, ministers
  ai/     skirmish AI: issues commands like a player
  view/   3D rendering, camera, procedural low-poly meshes, effects, game controller
  input/  touch and mouse gestures
  ui/     HUD
  tests/  headless test runner
scripts/  build and test scripts (used by CI)
docs/     design and technical docs
```
