# Iron Frontier

A mobile real-time strategy game for Android, built with Godot 4. It's set in an original
1700s flintlock-fantasy world, and its depth is inspired by Age of Empires III: ages, a card
deck shipped from your Capital, an explorer hero, and hard unit counters.

![Base in the Colony Age](docs/screenshots/phase2-base.png)

## Status: v0.8.0, ready for playtesting

**v0.8.0**
- **Batch training:**
  - Unit tiles have a ×N strip: tap the tile for one, tap the strip for a batch.
  - Batch sizes: Settlers and infantry in fives, light cavalry in fives, heavy cavalry in
    threes, artillery in twos.
  - A batch takes one queue slot, costs the same as buying them separately, trains 20%
    faster per unit, waits until there's room for all of it, and arrives together.
  - On PC, Shift + the tile's key trains a batch.
  - Long-press a unit tile for **Auto-repeat**, which keeps that building training
    batches while you can pay.
- **Upgrades at each building:**
  - Mill: Seed Drill → Crop Rotation → Fertilizer.
  - Plantation: Irrigation → Terraced Rows.
  - Market: three tiers each for wood, hunting and gold.
  - Town Hall: Sturdy Settlers, Town Watch, Stone Halls, Stone Walls.
  - Outpost: Blockhouse.
  - Barracks, Stable and Foundry: Veteran and Guard upgrades for each unit they train.
- **Walls and gates:**
  - Build → Palisade, then tap where the wall starts and where it ends. A live preview
    shows the cost (8 wood a piece), with blocked tiles in red. Settlers build it piece
    by piece.
  - Posts stand at the ends and every 4 tiles. Tap a wall to select the stretch between
    two posts, then **Make Gate**. Only your units can pass a gate; **Make Wall** shuts
    it again.
  - Stone Walls (Town Hall, Age II) turns palisades into crenellated stone with towers,
    +150% HP.
  - Soldiers ordered past an enemy wall knock a hole in it. Units don't attack walls on
    their own.
  - The Hard AI lays a gated palisade across the approach to its base.
- Saves from older versions don't carry over (new save format).

**v0.7.0**
- **Clear orders:**
  - Every command shows a label over its target ("Mine gold", "Hunt elk", "Chop wood",
    "Build House", "Attack", "Move") with a ring sized to it.
  - Long-press a target to preview what your selection would do, with a button to do it.
  - The selection panel names each unit's job ("Picking berries", "Building a House").
    Groups list it per job: "6 Settlers → Mining gold".
- **Every job looks different:**
  - Settlers carry the right tool for each job: axe, pick, basket, knife, hoe, hammer.
  - Chopping makes trees shake and fall. Mining throws sparks and chips. Bushes rustle.
    Farmers hoe, builders hammer. Each job has its own sounds.
  - Hunting: Settlers shoot an elk from range, walk up once it's down, and kneel to
    butcher it. Nearby elk bolt at the shot.
- **Bigger touch targets (portrait first):**
  - Taller top bar with bigger resource numbers.
  - Six large bottom buttons: Idle, Army, Pathfinder, Town Hall, Box and Groups. Groups
    pops up 1, 2 and 3; long-press a number to save.
  - A tray with four large tiles per page, a bigger Done ✕, larger text and minimap.
  - Phone landscape is scaled up the same way.
  - Taps on resources reach further.
- **Sizing settings:**
  - The UI sizes itself from the screen density. Interface size is now an adjustment
    from Auto.
  - The FPS readout moved to Settings › Show FPS.
  - Settings › Touch size check outlines every button with its size in millimetres.
- **World:**
  - Buildings rise in place under construction: scaffold, then walls going up, then roof.
  - Destroyed buildings shake, lean and collapse into rubble.
  - Elk wander around their grazing spot.
  - Idle units look around.

**v0.6.1****v0.6.1**
- **Animation overhaul:**
  - Knees bend, and stride speed matches how fast each unit moves, so feet don't slide.
  - Runners lean forward.
  - Riflemen shoulder their muskets and hold aim, kicking back on each shot. Pikes level
    for the charge.
  - Swords and sabers wind up, strike and recover.
  - Horses rock as they gallop, and everyone breathes when idle.
- **Less accidental moving:**
  - Tapping open ground while busy Settlers are selected just deselects them; they keep
    working.
  - Settlers drop the selection after you give them a job.
  - Long-press the ground to move units on purpose.
  - Both behaviors can be changed in Settings.
- **Shipment menu:** fits phones (4 columns in portrait). Every dialog scrolls when
  taller than the screen.
- **Readability:**
  - A soft team-colored disc under every unit.
  - Slightly larger body text.
  - Small props no longer cast shadows (cheaper on phones).


**v0.6.0: the Golden Frontier look**
- **New models for every unit and building:**
  - Soldiers have realistic proportions, uniform coats with facings and crossbelts, and
    tricorns, shakos and steel helmets.
  - Horses, ox teams and spoked-wheel gun carriages are rebuilt.
  - Buildings are half-timbered, with stone footings and shingle or slate roofs. Team
    color now shows on banners, shutters and ridges rather than whole roofs.
  - The Kossar camp is felt yurts with lattice bands and horsetail standards, and the
    native villages and lodges are rebuilt too.
- **Golden Frontier lighting** is now the default: a warm, low sun with long shadows and a
  muted palette. The older looks remain under Settings, then **Art style**.
- **Iron & Oxblood UI:**
  - Dark iron frames, oxblood leather cards and gold hairlines.
  - Cinzel titles and Spectral text.
  - Monochrome gold icons and square corners.
  - Gold hotkey tabs on the PC command grid.

![Golden Frontier, PC layout](docs/screenshots/v06-desktop.png)

| | |
|---|---|
| ![Portrait](docs/screenshots/v06-portrait.png) | ![Phone landscape](docs/screenshots/v06-phone.png) |


**v0.5.3**
- **HUD polish:**
  - Panels keep a fixed size, so nothing jumps when you select things.
  - The top and bottom bars run edge to edge with square corners.
  - Icons sit centered in their buttons.
  - Empty command slots show as frames.
- **Art styles** (Settings, then **Art style**): Toybox, Golden Frontier, Old World, Storybook
  Ink and Aether Dusk. A style changes the lighting, color grading, ground palette, team
  colors and figure proportions. Pick one from the start menu.


**v0.5.2: new HUD layouts** (chosen from the mockups)
- **Portrait phone:** a top strip, then a slide-up tray with one row of big buttons. Swipe
  or tap **More** for the next page. The tray hides when nothing is selected. Round buttons
  sit along the bottom.
- **Landscape phone:** one slim bar along the bottom with the minimap, selection and
  commands. The round buttons float just above it.
- **PC:** a classic RTS layout, with a top strip and a full-width bottom panel. Command
  buttons show their hotkey letters (Q–Y, A–H). The camera now pans with the arrow keys.

**v0.5.1**
- **Deselecting:**
  - An **✕** button on the selection panel.
  - The Android **back** button steps back: it cancels placement, then deselects, then opens
    the pause menu.
- **Sound:** a quick **Sound** button (top right) with Music and Effects sliders and Mute.
  The same sliders are in Settings.
- **Command cards:** long cards page with a **More** tile in portrait instead of overflowing.
- **World:**
  - Drifting cloud shadows, painterly ground and mixed forests (birch, fir, bare winter
    trees).
  - Bushes, logs, stumps and mushrooms at forest edges, plus reeds and lily pads at lakes.
- **Buildings and units:**
  - Town Halls get a porch, bell cupola and barrels. Houses get fences and flower boxes.
    Barracks get a practice target.
  - Soldiers get belts and cuffs, and Settlers get packs.


**v0.5.0 added** (the full [improvement plan](docs/improvement-plan.md), Sprints A–F):
- **Sound and music**
  - Synthesized sound effects for every action, with calm and battle music that crossfade.
  - Vibration feedback.
  - Hit flashes, burning and rubble for buildings, and attack alerts with a minimap ping
    (tap the alert to jump there).
- **Controls**
  - **Long-press** anything for an info card, or long-press the ground to attack-move.
  - Long-press a train button for **Train 5**.
  - Control groups **1–3** (long-press to save, tap to select, double-tap to jump the camera).
  - Double-tap a building to select all of its type.
  - Hold still, then drag, to box-select.
  - Drag to move the building ghost.
  - Tap a queue entry to cancel it.
- **New systems**
  - Repair.
  - The **Arsenal** (Veteran and Guard upgrades) and the **Market** (trading and economy
    techs).
  - Native lodge techs.
  - The **Town Bell** (Settlers garrison and shoot from the Town Hall).
  - The Pathfinder's **Volley**.
  - Unit stances.
  - A **deck builder** (choose 20 of 30 cards per faction).
  - **Aether Wells**, Well Towers, aether units, and the one-time **Aether Surge**.
- **Smarter AI**
  - Plays fair under the fog of war and scouts.
  - Has three personalities (Rusher, Boomer, Turtle).
  - Focuses fire, retreats wounded units and uses every new system.
- **Mobile**
  - Pauses when the app goes to the background.
  - **Autosaves** every minute, with **Continue** on the start screen.
  - Settings: graphics, 30/60 FPS, UI size, left-handed layout, volumes and vibration.
  - Saves battery in menus and lowers graphics automatically on slow phones.
- **World**
  - Three biomes (Verdant Forest, Great Prairie, Frost Pines) and three map sizes.
  - Animated lakes, swaying trees, bird flocks and dirt roads.
  - Construction scaffolding, size variety among units, and varied death poses.

| | |
|---|---|
| ![Aether age](docs/screenshots/v05-aether.png) | ![Frost Pines](docs/screenshots/v05-frost.png) |
| ![Portrait Town Hall](docs/screenshots/v05-portrait-hall.png) | ![Deck builder](docs/screenshots/v05-deck.png) |

**From Phase 3**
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

## Play on PC (Windows)

1. Get `iron-frontier-windows.zip`. It's in the *Android build* run's artifacts on the
   **Actions** tab, or you can build it with `scripts/build_windows.sh`.
2. Unzip it and run `IronFrontier.exe`. Windows SmartScreen may warn because the file is
   unsigned: choose *More info*, then *Run anyway*.
3. Saves, settings and decks are kept in `%APPDATA%\Godot\app_userdata\Iron Frontier`.

The PC and Android versions are the same game. Resize the window to any shape: a tall
window switches to the portrait layout.

| Mouse / key | Action |
|---|---|
| Left click / drag | Select / box-select |
| Hold left click | Info card (on the ground with troops: attack-move) |
| Double-click | Select all of that type |
| Right click | Move, gather, attack, build on a socket, set a rally point |
| Wheel / middle drag / screen edges / arrow keys | Zoom / pan |
| Page Up / Page Down (or [ ]) | Rotate the camera |
| Q W E R T Y / A S D F G H | Press the command buttons (each shows its letter) |
| 1 2 3, Ctrl+1 2 3 | Select / save control groups |
| Z or . (period) | Next idle Settler |
| X | Select the army |
| C | Select the Pathfinder |
| V or Home | Town Hall (select and jump to it) |
| B | Ship a card |
| Space | Jump to the last attack |
| Delete | Cancel the last unit in the queue |
| Esc | Step back: close popups and dialogs, cancel placement or targeting, deselect, then open the pause menu |
| F11 | Fullscreen |

### How to play

| Touch | Action |
|---|---|
| Tap your unit | Select it |
| Double-tap your unit | Select all of that type on screen |
| **Box** button, then drag | Box-select |
| Tap berries / elk / trees / mine | Gather (with Settlers) |
| Tap ground | Move troops; with busy Settlers selected it just deselects (Settings can change this) |
| Long-press ground | Move units there (attack-move for troops) |
| Tap a treasure | Send units to fight its guards and claim it |
| Tap a free socket (village or rail) | Settlers or the Pathfinder build a Trading Lodge / Rail Station there |
| Tap an enemy | Attack |
| Tap your construction site, Mill or Plantation | Build / work it (with Settlers) |
| Tap a building | Select it: train units, research, trade, **Age Up** and **Town Bell** (Town Hall), and tap the map to set a rally point |
| Double-tap a building | Select all your buildings of that type (training goes to the shortest queue) |
| **Long-press** a unit, building, resource or button | Info card (stats, counters, costs); on a train button, **Train 5** |
| **Long-press** the ground with troops selected | Attack-move |
| Hold still, then drag | Box-select |
| **1 / 2 / 3** buttons | Control groups: long-press saves the selection, tap selects, double-tap jumps there |
| Command card (bottom right, or the dock in portrait) | Build menu for Settlers; **Attack move**, **Stance**, **Volley** (Pathfinder) and **Stop** for troops |
| **Ship** (top right, glows when ready) | Choose a Capital card |
| Round buttons | Box-select, next idle Settler (with count), army, Pathfinder, home, control groups |
| Menu (top right) | Pause, settings, restart, resign |
| Minimap | Tap or drag to move the camera |
| One finger / pinch / twist | Pan / zoom / rotate the camera |

On PC, see the mouse and keyboard table above.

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

- **Spectral** © The Spectral Project Authors
- **Cinzel** © The Cinzel Project Authors

## Layout

```
game/
  sim/    deterministic simulation (no engine nodes, integers only)
  data/   game data: units, buildings, resources, cards, ministers
  ai/     skirmish AI: issues commands like a player
  audio/  synthesized sound effects and music, audio manager
  view/   3D rendering, camera, procedural low-poly meshes, effects, game controller
  input/  touch and mouse gestures
  ui/     HUD
  tests/  headless test runner
scripts/  build and test scripts (used by CI)
docs/     design and technical docs
```
