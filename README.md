# Iron Frontier

A mobile real-time strategy game for Android, built with Godot 4. It's set in an original
1700s flintlock-fantasy world, and its depth is inspired by Age of Empires III: ages, a card
deck shipped from your Capital, an explorer hero, and hard unit counters.

![Base in the Colony Age](docs/screenshots/phase2-base.png)

## Status: Phase 3 (polish + second faction), playable

**Phase 3 adds**
- **Portrait and landscape**: the game follows how you hold the phone.
  - Portrait gets its own control dock: a fixed-height selection strip (tap it to center the
    camera), a 5-column grid of large build and train buttons, and a row of big round
    utility buttons.
  - The camera centers above the dock, and unit taps get a larger target.
- **Second faction, the Kossar Hosts**
  - **Units**: Herders, Steppe Musketeers (available in Age I), Steppe Archers, Saber Riders,
    Horse Archers, Ironhorn Lancers and War-Ox Guns.
  - **Buildings**: yurt camps, including a Great Yurt, War Camp, Horse Corral and Gun Yard.
  - **Atamans**: their age-up leaders, whose boons are lasting bonuses.
  - **Cards**: their own Capital deck.
  - You pick your faction on the start screen, and the AI plays the other one.
- **Animation**
  - Procedural, without skeletons: soldiers walk and swing their arms, Settlers chop and
    build, muskets recoil and horses gallop.
  - Guns roll on spinning wheels and their barrels kick back.
- **Effects**: musket tracers, arcing cannonballs with impact dust, chimney smoke, and grass
  tufts, wildflowers and pebbles on the ground.
- **Quality**
  - Fog of war has soft, rounded edges. Explored land fades to a cool dusk, and unexplored
    land is a deep navy.
  - Soft shadows, kept sharp at every zoom level.
- **Balance**: buildings take realistic damage, and the AI keeps diverse armies and finishes
  off enemy Town Halls.

![Kossar camp](docs/screenshots/phase3-kossar.png)

| | |
|---|---|
| ![Battle](docs/screenshots/phase3-battle.png) | ![Start menu](docs/screenshots/phase3-menu.png) |
| ![Portrait](docs/screenshots/phase3-portrait.png) | ![Hero](docs/screenshots/phase2-hero.png) |

**From Phase 2**
- The Pathfinder hero.
- Guarded treasures.
- Native tribes (Trading Lodges).
- The Aether Rail with Rail Stations.
- Fog of war and a minimap.
- The storybook UI.

**From Phase 1**
- An economy with no drop-off.
- 3 Ages, each with a choice of Ministers.
- 18 Capital cards.
- A hard counter web with 9 trainable military units.
- A deterministic skirmish AI.
- A lockstep-ready simulation.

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
| Tap a treasure | Send units to fight its guards and claim it |
| Tap a free socket (village or rail) | Settlers or the Pathfinder build a Trading Lodge / Rail Station there |
| Tap an enemy | Attack |
| Tap your construction site, Mill or Plantation | Build / work it (with Settlers) |
| Tap a building | Select it: train units, **Age Up** (Town Hall), and tap the map to set a rally point |
| Command card (bottom right) | Build menu for Settlers; **Attack move** / **Stop** for troops |
| **Ship** (top right, glows when ready) | Choose a Capital card |
| Round buttons (bottom right) | Box-select, next idle Settler (with count), army, Pathfinder, home |
| Minimap | Tap or drag to move the camera |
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

## Credits

These fonts are under the SIL Open Font License 1.1. The licenses are in `game/ui/fonts/`.

- **Fredoka** © The Fredoka Project Authors
- **Cinzel Decorative** © Natanael Gama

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
