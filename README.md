# Iron Frontier

A mobile real-time strategy game for Android, built with Godot 4. It's set in an original
1700s flintlock-fantasy world, and its depth is inspired by Age of Empires III: ages, a card
deck shipped from your Capital, an explorer hero, and hard unit counters.

![Base in the Colony Age](docs/screenshots/phase2-base.png)

## Status: Phase 2 (frontier systems), playable

You play a skirmish against an AI (Easy, Normal or Hard). Both sides are the Aurelian Empire.

**Phase 2 adds**
- **Pathfinder hero**: scouts, fights treasure guardians and builds Trading Lodges and Rail
  Stations. A hero is never killed, only knocked out. A friendly unit standing close revives
  them, or you can ransom them at the Town Hall.
- **Treasures**: 12 per map, guarded by wolves, grizzlies and bandits. Rewards include
  resources, Renown, settlers or a gathering relic.
- **Native tribes**: build a **Trading Lodge** beside a village.
  - The **Antlered Nomads** give you Elk Lancer raiders.
  - The **Hillforge Guild** gives you Ironbeard Gunners.
  - Each tribe also grants an economic bonus.
- **Aether Rail**: a trade route with caravans. A **Rail Station** earns gold and Renown each
  time a caravan passes. You can upgrade the line to Steam Rail and then the Aether Express.
- **Fog of war**: unexplored land is dark and enemies hide outside your sight. There's also
  a **minimap** that rotates with the camera; tap or drag it to jump.
- **New UI**:
  - Parchment and wood panels, with Fredoka and Cinzel Decorative fonts
  - Vector icons, plus portraits rendered from the game's own 3D models
  - A Renown ring around the Ship button
  - Layout that respects the safe area of phones with notches or rounded corners
- **Faster pace**: units move about 60% faster. AI-vs-AI games reach Age II at about 4 min
  and usually end within 15-20 min.

**From Phase 1**
- An economy with no drop-off.
- 3 Ages, each with a choice of Ministers.
- 18 Capital cards.
- A hard counter web with 9 trainable military units.
- A deterministic skirmish AI.
- A lockstep-ready simulation.

| | |
|---|---|
| ![Hero](docs/screenshots/phase2-hero.png) | ![Cards](docs/screenshots/phase2-cards.png) |
| ![Native village](docs/screenshots/phase2-village.png) | ![Battle](docs/screenshots/phase1-battle.png) |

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
