# Verdant

A mobile real-time strategy game for Android, built with Godot 4. It's set in an original
1700s flintlock-fantasy world, and its depth is inspired by Age of Empires III: ages, a card
deck shipped from your Capital, an explorer hero, and hard unit counters.

![Base in the Colony Age](docs/screenshots/phase2-base.png)

## Status: v0.16.1, ready for playtesting

**v0.16.1** (an in-game update) - Stages F and G of `docs/gameplay-desktop-plan.md`:
- Sim: `demolish` command (foundations refunded), `SimWorld.work_prev` (builders go
  back to their gathering job), partial training groups (`"part": 1`), Quick Frontier
  and Treaty (`apply_match_options`, `treaty_until`, `at_peace`).
- New Game options (`GameConfig.ai_faction`, `ai_style`, `start_mode`, `treaty_min`),
  three columns on PC; `Hud.show_how_to_play`; eight first-match steps (`COACH`).
- HUD: minimap clock, housed / idle Town Hall / spent mine reminders, live resource
  pop-over, end-screen comparison table and rematch.
- Accessibility: `GameConfig.team_contrast`, `bars_always`, `pan_speed`.


**v0.16.0** (an in-game update) - the first part of the gameplay and PC plan
(`docs/gameplay-desktop-plan.md`, Stages A-E):
- Town Hall: `SimWorld.HALL_GRACE` (60 s) to rebuild before defeat; the Town Hall is
  in the Settler build menu once lost; buildings resist melee (`Defs.BUILDING_MR`,
  per-building `mr`). Counter-aware retargeting for every army
  (`SimWorld._best_counter`); the AI's own retargeting is gone.
- Balance: Pikeguard 50f/30w, 125 HP; line infantry x1.2-1.3 vs hand infantry;
  ranged cavalry, Chasseur and Long Gun buffs. Builders stuck in a gap build from
  where they stand (`_go_to_spot`).
- AI: `_rebalance` (every 15 s), Age-up saving (`_age_saving`, `_spare_after_age`),
  two constructions at once, early Mills, surplus trading, strength-checked waves,
  raids, Ministers by need (`_pick_minister`).
- Phone: Aether stacks under population upright; `_fit_top_portrait` shrinks the
  top row to fit.
- PC: `auto_ui_scale` for PC, Interface size 60-130%, fixed `_dpanel`, 8x2 command
  card (`tile_keys`), hover tooltips (`tip_provider` / `_command_info`), cursors and
  hover tag, Shift/Ctrl selection, waypoints, groups 1-0, `show_controls` (F1),
  Window / VSync settings (`GameConfig.apply_window_mode`), Quit buttons.


**v0.15.12** (an in-game update)
- Desktop settings labels get a minimum width so none are cut short.


**v0.15.11** (an in-game update)
- Frame cap 30 / 60 / 90 / 120 / Max (0 = the display's refresh, vsync stays on).
- `_ambient_fx` runs on a fixed 15 Hz clock (`_fx_tick`) instead of frame counts.


**v0.15.10** (an in-game update)
- `MeshKit.combine` drops zero-area triangles (cone tips, sphere poles).
- Grass and flowers: Off / Some / Lots (`GameConfig.grass_full`; decor chunks are
  ordered evens-then-odds so half can be drawn evenly).
- Performance test clears effects before the frozen phases and repeats the baseline.


**v0.15.9** (an in-game update)
- Cloud shading runs per vertex (`v_cloud`) in the world, unit and water shaders.
- Ambient wildlife skips creatures off screen and finds nearby units through a 4 m
  grid (`AmbientLife._nearest_unit`). The test splits grass, weather and wildlife.


**v0.15.8** (an in-game update)
- Units draw their low-detail models except in close-up (zoom under ~12); off-screen
  units are skipped (`UnitView.view_radius`). AI thinking and fog updates run on
  frames between game steps (`_between_steps`, same order and state).
- `find_enemy` inlines its checks (identical results); auto step-down at 85% of 60.
- The performance test (`view/bench.gd`) measures the live battle, then freezes it
  and redraws the scene under each graphics option (`Bench.PHASES`).


**v0.15.7** (an in-game update)
- Sheets fit narrow and high-density screens: settings rows stack their label above
  the control when needed, card grids pick their column count from the width
  (`Hud._sheet_avail`, `_fit_columns`), subtitles and update text wrap.
  `--layout=touch --uiscale=1.34 --debugwidth` reports any sheet wider than the screen.


**v0.15.6: phone performance** (an in-game update)
- Shadow stand-ins: trees, rocks and units cast shadows from low-detail twins
  (`MeshKit.lite_of`, shadow-only MultiMeshes), so the shadow pass draws far less.
- Settlers and Herders batch per look (`MeshKit.only_look`, `UnitView._slot`).
- Zoomed out past ~30 m, trees and units swap to the low-detail models and ground
  cover hides (`MapView.set_far`, `UnitView.set_far`); scenery chunks are 16 tiles.
- Per-detail graphics settings (`GameConfig.render_scale`, `shadows`, `antialias`,
  `ground_cover`, `weather`, `wildlife`; presets via `apply_preset`). Automatic
  step-downs go one notch at a time (`_auto_drop`). Menus no longer cap at 30 fps.
- Performance test (`view/bench.gd`): Settings > Performance test, or `--bench`
  (`--benchsplit` also prints what each part of the scene costs). With two hundred-
  strong armies in the rain the frame went from 518k to about 336k triangles.


**v0.15.5: animation and atmosphere** (an in-game update)
- Combat: musketeers reload (the musket is its own part, `MeshKit.P_GUN`, stood
  upright while the hands ram), archers draw from the quiver, foot soldiers thrust
  with bayonets and pikes, cavalry charge with blades levelled. The shader gets
  3 + reload share for shots (timed by each unit's fire rate) and 4 + time for blows.
- Field guns (anim class 9) carry a two-man crew (`MeshKit2._crew`, body part
  `P_CREW`): the gun recoils and is run up, the rammer rams, the gunner aims.
- Flags (part 30) and banners (31) ripple in the world shader; trees and crops bend
  in rolling gusts. Wind is a material uniform set through `MapView.set_wind`
  (shader globals live in project settings, which an in-game update can't change).
- Water: waves lapping at the shore, ripples in gusts, rain rings.
- `view/atmosphere.gd`: the sun drifts from morning to evening and back; rain,
  snow or gusts per biome dim the light and raise the wind (`view/weather.gdshader`
  draws the drops). Off on Low graphics. `--weather=0..1 --daytime=0..1` force it
  for screenshots; `tools/beast_sheet.gd --combat` renders each attack cycle.


**v0.15.4: architecture by faction and Age** (an in-game update)
- Aurelian buildings go from rough timber, fieldstone and thatch (Expedition), to
  plaster, half-timber and shingle (Colony), to dressed stone and slate with a clock
  tower, portico, keep and turrets (Citadel). Shared colors are restyled per Age in
  `MeshKit2._done`, plus per-Age geometry in each builder.
- Kossar camps go from felt yurts to log halls with carved gables, horse-head ridge
  ends and painted window frames, then to two-storey halls with galleries, tented
  watchtowers and aspen-shingle roofs (`view/kossar_kit.gd`). Every building type has
  a Kossar version.
- Buildings are rebuilt when their owner ages up (`StructureView` keys meshes by Age).
- Damage: smoke below half health, fire and embers below a quarter, and soot patches
  (the `scorch` instance uniform in `world_body.gdshaderinc`). Chimney smoke comes from
  each model's own chimney tops (the mesh's `smoke` meta).
- `game/tools/gallery.gd --what=buildings --ages` renders every building in each Age.


**v0.15.3: settler variety** (an in-game update)
- Settlers and Herders come as men (breeches) and women (long skirts and aprons),
  in eight looks per side: wide-brimmed hats, tricorns, knitted caps, bonnets, mob
  caps, headscarves, fur papakhas, coin-banded scarves, bare heads and buns, some
  with beards.
- Coats, skirts and scarves take muted dyes picked per settler (64 looks in all),
  kept clear of the team colors; every settler still wears a team sash or belt.
- One mesh per unit type still: parts carry a look mask the unit shader uses to show
  only that settler's hat and clothes (`MeshKit.combine`, `UnitView.look_of`).

**v0.15.2: animals rebuilt** (an in-game update)
- Elk, caribou, moose, bison, turkeys, wolves, bears, the Glowstag, the Crystalback
  and every cavalry horse share one rig: four legs that bend at the knee and hock, a
  neck and head, and a tail (`view/beast_kit.gd`, `view/beast_rig.gdshaderinc`).
- They walk with a four-beat step, trot on diagonal pairs and gallop when they bolt
  or charge. Grazing animals lower their heads, turkeys peck, tails swish, and wolves
  and bears lunge to bite. A shot animal stumbles and falls onto its side.
- `game/tools/beast_sheet.gd` renders every animal in each gait (and a stride
  filmstrip with `--strip`).

**v0.15.1**
- In-game updates now come straight from this repository (`updates/`), so no GitHub
  Release is needed to publish one. Install 0.15.1 by hand once; after that, updates
  arrive through Settings.

**v0.15.0: wildlife, and in-game updates**
- **Updates from inside the game:** Settings > Updates checks for a newer version.
  When the installed app can take the update, only the changed files are downloaded
  (often a few KB to a few MB) and they load the next time Verdant starts. Updates
  that need a new app (engine or Android settings) say so instead. A broken update
  can't lock you out: if it fails to start twice, the installed version runs.
  Updates are made with `scripts/release.sh`.
- **Game animals per biome**, each with its own food: turkeys (200) and elk (300) in
  the Verdant lands, bison (800) on the Great Prairie, caribou (300) and moose (400)
  in the frost. Each species grazes its own way; a herd drifts slowly together,
  scatters at gunshots and regroups.
- **Predators:** wolf packs patrol a loop out in the wilds (two per side on Frozen
  Pass) and attack anyone who comes near, then go back to their rounds. A bear keeps
  a wild berry grove on each side. Both stay well away from the bases.
- **Aether-touched guardians:** a Glowstag guards the Ancient Shrine (now 200
  Renown) and a Crystalback guards the Relic of the Ancients.
- **Background life:** rabbits at the forest edges that bolt from passing units,
  small birds that peck on the ground and take off as you approach, butterflies over
  the meadows and fish leaping in lakes and rivers.
- Saves from older versions can't be resumed (the save format changed).

| | |
|---|---|
| ![Wildlife](docs/screenshots/v15-wildlife.png) | ![Updates in Settings](docs/screenshots/v15-updates.png) |

**v0.14.0: scenery**
- **Trees per biome:** broad oaks join the birches and firs in Verdant forests;
  tall cottonwoods fill the Prairie groves; snow lies on every tier of the Frost
  firs, among bare winter trees. A tree standing alone in the open grows big and
  spreading.
- **Ground cover in patches:** meadows of tall grass and wildflowers that bloom in
  drifts of one colour, ferns along the forest edge, golden prairie grass with sage
  and sunflowers, and in the frost, snow drifts, dead shrubs and grey tufts.
- **Paths:** worn dirt paths run from each Town Hall to the middle of the map and from
  every native village to the nearest path. They follow walkable ground, so they wind
  through fords, over the bridge and up the ramps.
- **Fences:** split-rail paddocks behind the native villages, some with a fallen rail.
- **Faster drawing:** scenery is split into map chunks, so what's off screen isn't
  drawn. A typical frame draws about a third of the triangles it did in v0.13.0,
  even with the extra ground cover. Ground cover still hides on low graphics.

| | |
|---|---|
| ![Village and oaks](docs/screenshots/v14-village.png) | ![Paths to the ford](docs/screenshots/v14-paths.png) |

![Ground cover: Verdant, Prairie, Frost](docs/screenshots/v14-ground-cover.png)

**v0.13.0: the land itself**
- **Six map types**, chosen in New Campaign with a painted chip for each:
  - **Verdant Expanse:** rolling hills, two lakes, scattered woods round a central
    meadow (the default).
  - **River Crossing:** a river between the bases, crossed at three fords or the rail
    bridge.
  - **Highlands:** each base on a plateau with two ramps down; gold in the valleys.
  - **Great Lakes:** big lakes split the land into lanes, with berry groves on the
    shores.
  - **Great Prairie:** open, gently rolling grassland with little wood and big herds.
  - **Frozen Pass:** a snowy mountain spine down the middle, crossed by two passes.
- **Terrain that matters:** hills up to three levels high. Cliffs block movement and
  ramps lead up. Units standing on high ground see 2 tiles further. Deep water blocks
  movement; fords can be waded at 60% speed.
- **Fair without mirroring:** each map is checked for equal territory, wood, building
  room and walking distance to resources for both sides, and remade if it fails.
  Starting berries and the home herd are always within sight of the Town Hall.
- **3D terrain:** the ground follows the hills, with layered rock on cliff faces and
  hill shading. Rivers flow, fords show shallow water and stepping stones, and timber
  bridges carry the rail. Units, buildings (on a stone plinth where the ground slopes),
  trees and effects all stand on the slopes, and tapping works on hills.
- Snow stays white under the Golden Frontier light; forest edges fringe with young
  trees; the minimap shows cliffs, fords, bridges and high ground.
- Fixed: changing the land or map size in New Campaign now always takes effect (it
  only did if you also changed faction). Map generation is about 2.6× faster.

| | |
|---|---|
| ![Highlands](docs/screenshots/v13-highlands.png) | ![River Crossing](docs/screenshots/v13-river.png) |
| ![Frozen Pass](docs/screenshots/v13-frozen-pass.png) | ![New Campaign](docs/screenshots/v13-new-campaign.png) |

**v0.12.1**
- Selecting something no longer nudges the camera up or down: the view is framed
  above the bottom bar whether or not the tray is open.
- The Town Hall's tile row scrolls all the way back to the first tile.
- Things with nothing to do (elk, berries, enemy units) get a compact card instead of
  an empty tray.
- More room above the bottom row of buttons.

**v0.12.0**
- **Groups march together:** a selected army first forms up where it stands, then the
  whole formation moves along the path at the slowest unit's pace, waiting for
  stragglers, and keeps its shape on the way. On contact it breaks up to fight.
- **Settlers:** a group of three now takes 25 seconds in total.
- **Hunting:** when every spot round a deer or bush is taken, the extra Settlers go to
  the next one nearby instead of jostling on the spot. "Send idle Settlers" spreads
  them over several sources.
- **New music:** six pieces composed for the game. A waltz, a jig and a slow campfire
  piece rotate during a match; two battle pieces fade in when fighting starts; and
  there's a title theme on the menus. They are made by `game/tools/compose_music.py`.
- **Selection:** a gold chevron floats over selected units, and selected buildings get
  gold corner marks, instead of a circle on the ground.
- **Town Hall tray:** two rows of bigger tiles with larger cost numbers. Whatever is
  training or researching shows a blue progress bar and time left on its tile.
- **Pause:** drag the pause sheet down to resume (any sheet closes the same way).
- **Phones:** the top bar keeps clear of rounded screen corners; the bottom buttons
  and every grey panel are now walnut and brass; health-bar numbers are centred.
- **Balance:** Fusiliers deal ×2.5 to heavy cavalry (was ×2), so they stay the
  counter to Cuirassiers now that both march in formation.

**v0.11.0**
- **Economy closer to Age of Empires III:**
  - Gathering per Settler: hunting 1.0 food/s, berries and Mill fields 0.67/s,
    trees 0.5 wood/s, mines 0.6 gold/s, Plantations 0.55 gold/s.
  - Settlers take 25 s to train (up from 16 s), as in AoE3.
  - Fusiliers cost 75 food 25 gold, Pikeguards 35 food 25 wood, Chasseurs 65 food
    50 gold, Cuirassiers 120 food 80 gold. Soldiers take 20–45 s to train.
  - The Colony Age costs 800 food (40 s), the Citadel Age 1200 food and 1000 gold (60 s).
- **Match HUD in the war-table style:** dark walnut bars with brass edges, plaque tiles
  and a brass-framed minimap.
- **Top bar:** each resource shows how many Settlers are on it. Tap one for its income
  per minute, who is gathering where, and a button that sends idle Settlers to it.
  In portrait the Age is a ring that fills while aging up, and the shipment button
  sits in the bar.
- **Tiles:** a cost you can't pay turns red, locked tiles say which Age they need,
  and Age Up is polished brass.
- **Training queue:** a strip under the selection shows each group with progress and
  time left. Tap one to cancel it.
- **Mixed groups:** one chip per unit type. Tap to keep only that type, hold to drop it.
- **Labels** under the bottom buttons (Idle, Army, Pathfinder, Home, Select, Groups).
- **Alerts:** messages are small pills under the top bar. An attack shows a red pill
  ("Mill under attack · 4 riders") with Go, and an arrow on the screen edge when the
  fight is off screen.
- **Age reached:** a ribbon banner says what the new Age opens up.
- **First steps:** four cards in your first match (gather food, build a House, train
  Settlers, reach the Colony Age). Each one ticks off when you do it. Skip hides them
  for good.

**v0.10.0**
- **New name: Verdant**, with a new app icon (a compass rose with a leaf) and a
  splash screen. The Android package ID is unchanged, so the update installs over the
  old app and keeps your saves and settings.
- **Title screen:** a painted campaign map on a table, with markers, brass dividers and
  candlelight. The game's HUD is hidden behind it. Continue (showing the saved game's
  faction, difficulty and time), New Campaign, Decks and Settings sit low on the screen
  where your thumb is.
- **New Campaign:** big faction cards with each side's own troops and three traits.
  The names take the same space on both cards, so the trait rows line up. Pick the land
  from painted map chips, the size and opponent from switches, and check your deck.
  Begin Campaign stays at the bottom.
- **Menus slide up from the bottom** on phones, with a grab handle, a title and ✕.
  The PC version keeps centred windows.
- **Settings** are grouped into Display, Sound and Controls, with on/off switches,
  segmented choices and sliders instead of buttons you tap through.
- **Pause:** a big Resume, then Settings, Restart and Save & quit to menu. Resign is a
  small text link so it's hard to hit by accident.
- **Victory and Defeat:** a ribbon and wax seal, four stats (time, enemies beaten,
  resources gathered, units lost), Play again and Main menu.
- On PC, settings and saves now live in a `Verdant` folder (see below), so they start
  fresh once.

![Title screen](docs/screenshots/v10-title.png) ![New Campaign](docs/screenshots/v10-new-campaign.png)

**v0.9.1**
- **Diagonal walls:** walls drawn at an angle run as clean diagonal lines (palisade, stone
  and gates) instead of a zigzag. Units can't slip between diagonal pieces.
- **Training groups:** one tap trains a fixed group, and the ×5 strip is gone. Settlers
  come in threes, infantry in fives, cavalry in threes, artillery one at a time. Tiles
  show the group ("Settler ×3") and its full cost; a group only starts when you can
  pay for all of it.
- **Top bar:** on phones with a camera hole at the top centre, the bar moves up beside
  it instead of leaving an empty band. Resources sit left of the hole; population, Age,
  sound and menu sit right.
- **Bottom tray:** one row of tiles you drag sideways, with momentum. It settles on a
  tile, the next tile peeks in, and a bar shows where you are. This replaces the "More"
  pages. Long names shrink or end in "…" instead of running past their box, and the
  status line is short ("Idle", "4 / 10 farmers").

**v0.9.0**
- **Formations:**
  - Armies form up when they move: musket and bow infantry in front ranks, pikes behind,
    cavalry on the wings, guns at the back, Settlers last. They face the way they
    marched.
  - A mixed group marches at the pace of its slowest unit, so cavalry no longer runs
    ahead. Stragglers can catch up.
  - Units step back into place when jostled.
  - The Formation button on army cards switches between Line, Column and Loose (the old
    free movement).
- **Working around resources:**
  - Settlers spread out around mines (12 spots), berry bushes, carcasses and
    foundations instead of bunching on one side.
  - A group sent to one tree goes two to a tree and spreads to the trees around it.
- **Fields:**
  - Mills are surrounded by wheat fields and Plantations by rows of berry bushes.
    Farmers work out in the plots: hoeing at Mills, picking into baskets at
    Plantations.
  - Fields are walkable but can't be built on, and the placement ghost shows them.
  - Ten farmers per Mill or Plantation. Extra farmers go to the next one with room, and
    the AI builds more when its fields are full.
- **Animations:** tools now sit in the hand and swing with the arm (axe, pickaxe, hoe,
  hammer, knife), including while bending into the work.
- **Upgrade icons** by family: sickle, axe, pickaxe, bow, musket, horseshoe, cannon,
  watchtower and palisade.
- **Performance:** fixed units that retried an unreachable path every tick. Late-game
  ticks are several times faster.
- Saves from older versions don't carry over (new save format).

**v0.8.1**
- **New painted icons** for every button and resource: shaded brass, steel, oak and felt
  with ink outlines (wheat for food, logs for wood, a coin stack for gold, a compass for
  the Pathfinder, an anvil for upgrades, a ship for shipments, a gate for Make Gate, and
  so on). They are SVG files in `game/ui/painted`, generated by
  `game/tools/paint_icons.py`.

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
  - Six map types (Verdant Expanse, River Crossing, Highlands, Great Lakes, Great
    Prairie, Frozen Pass) over three biomes, and three map sizes.
  - Hills, cliffs and ramps, rivers with fords and bridges, high-ground sight.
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

- [Game design](docs/verdant-gdd.md)
- [Technical plan](docs/technical-plan.md)
- [AoE3 research](docs/aoe3-research.md)

## Install on Android

1. Get `verdant-debug.apk` from the latest *Android build* run on the **Actions** tab
   (or an APK shared with you). After that, **Settings > Updates** in the game
   installs new versions for you.
2. On the phone, allow *Install unknown apps* for your browser or file manager.
3. Open the APK and install it. You need Android 7+ and a 64-bit ARM device.

## Play on PC (Windows)

1. Get `verdant-windows.zip`. It's in the *Android build* run's artifacts on the
   **Actions** tab, or you can build it with `scripts/build_windows.sh`.
2. Unzip it and run `Verdant.exe`. Windows SmartScreen may warn because the file is
   unsigned: choose *More info*, then *Run anyway*.
3. Saves, settings and decks are kept in `%APPDATA%\Godot\app_userdata\Verdant`.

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

### Releasing updates

The in-game updater reads `updates/update.json` from this repository's default
branch. `scripts/release.sh` writes it (release notes come from
`docs/releases/v<version>.md`); commit and push `updates/` to publish:

- **Content update** (most releases): bump only `GameVersion.VERSION` in
  `game/version.gd`, commit, then run `scripts/release.sh patch`. It rebuilds the
  installed app's files from its base commit and exports just the changed files as
  small patch packs into `updates/patches/`.
- **New app** (engine upgrade, project or export settings, new autoloads): set the
  same version in `game/project.godot`, `game/version.gd` and the export presets,
  commit, then run `scripts/release.sh full`. It builds the APK and Windows zip into
  `build/release-<version>/` and makes that commit the new base.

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
