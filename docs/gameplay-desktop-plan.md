# Verdant: gameplay and desktop plan (after v0.15.12)

Two independent reviews were run on v0.15.12. The full reports are in `docs/reviews/`.
- **Gameplay** (`gameplay-review-v0.15.12.md`, IDs **G1–G26**): 66 AI-vs-AI matches on every map, faction and difficulty; an equal-cost duel table of 17 unit types; rush and mirror-battle tests; 25 phone screenshots.
- **Desktop UI** (`desktop-review-v0.15.12.md`, IDs **D1–D32**, bugs **B1–B4**): 1280x720 up to 3440x1440, every dialog, and scripted mouse and keyboard input.

The test scripts are in `docs/reviews/scripts/`, so the balance numbers can be measured again after each change. Each stage below ships as its own in-game update, with tests and screenshots.

Progress: **Stages A and B shipped in v0.16.0**, with most of C, D and E (the PC
scale, panel, tooltips, mouse and keyboard, Quit and window settings). **Stages F
and G shipped in v0.16.1**, with New Game in three columns and Settings in two (D22,
D23). Still open:
- Hard against Normal is about even in AI-vs-AI tests (it used to lose); Hard still
  needs a clearer edge.
- A scripted tutorial map (the eight first-match steps and How to play stand in for
  it), patrol, formation per group, five groups on touch, key rebinding, a faint
  minimap outline before exploring.
- "Later" items as listed.

## The short version

**What works.** The game is complete and polished as a single-player skirmish:
- The two factions are even: Kossar won 26 and Aurelian 23 of 50 AI-vs-AI matches (1 hit the time limit).
- Matches end. The median length is 22 minutes, and only 3 of 66 reached the 40-minute cap.
- Cards, ministers, treasures, natives, rail, walls and Aether all get used.

**Four things undercut it:**
1. **Town Hall snipe.** You lose the moment your one Town Hall falls, and it can't be rebuilt. 15 Pikeguards (900 resources, Age I) kill it in about 15 seconds; this worked 6 of 6 times against the Normal and Hard AI.
2. **Pikeguards beat almost everything** for their cost, including the units described as their counters. They won equal-cost fights against 15 of 16 unit types.
3. **The AI picks counter-targets for its units by hand; yours just hit the nearest enemy.** Two identical 22-unit armies: the AI side wins with 7–16 units left, every time.
4. **The AI's economy stalls and the difficulties are in the wrong order.** One AI sat on 6,000 wood with 36 food, and a builder deadlock froze its base. Hard lost to Normal 3 of 4 times.

**On the phone,** the top bar in Age III pushes the Menu button off screen.

**On PC,** the UI is the 720p layout stretched to the window:
- The bottom panel covers about 55% of the screen when an army is selected.
- There are no hover tooltips, no Shift or Ctrl selection, only 3 control groups, and no Quit button or display settings.
- Holding the left mouse button acts like a phone long-press. It can issue an attack-move by accident.

## Decisions to make before starting

1. **How you lose.** Recommended: the Town Hall can be rebuilt (600 wood, 400 gold). You lose when you have no Town Hall and none under construction for 60 seconds, or no buildings at all. Buildings also get armour against melee. *(The alternative is to keep the instant loss but make the hall much tougher.)*
2. **Smarter targeting for everyone.** Recommended: every unit automatically prefers an enemy it counters within reach, which is what the AI now does by hand. Army mix then decides fights without micro, which suits touch. *(The alternative, removing the AI's micro, only makes the AI dumber.)*
3. **Game speed and pausing.** Recommended for single player: 1×, 1.5× and 2× speed, and giving orders while paused.
4. **PC interface size.** Recommended: about 75% of today's size at 1080p by default, adjustable from 60% to 130%.
5. **Order.** Recommended: A → B → C → D → E → F → G. The desktop stages (C–E) don't depend on A or B and can move up if you're playing more on PC.

## Stage A: Fixes and fair fights

**Bugs**
- **G20** Phone: in Age III the Aether count pushes the Menu button (and part of Ship) off the top bar. Fit the row by stacking Aether under population, or dropping the "N on it" lines when it's tight. Check at interface size 1.34.
- **B1** Holding on your Town Hall throws a script error and shows no info card (a bad Age-name lookup at `main.gd:1718`).
- **B2** Arrow keys and edge scrolling move the camera behind the pause menu and other dialogs.
- **G21** Builders can stand beside a foundation forever without building. Fix: if they make no progress for about 3 s, build from where they stand. This affects the player too.
- The House info card says "+10 population" twice.
- **G23** "Your army under attack" fires when *you* are the one attacking, far from home.

**Fairness**
- **G1** The Town Hall rule, as decided above.
- **G2** Pikeguard:
  - cost about 50 food 35 wood (now 35/25);
  - HP about 120 (now 140);
  - bonus against buildings ×2 down to ×1.5;
  - they take extra damage from ranged infantry, as their description says.
- **G14** Specialists that don't pay off:
  - ranged cavalry gets a real edge over pikes;
  - the Long Gun gets ×1.5 against buildings;
  - the Chasseur and Dragoon get a second look.
- **G3** Counter-aware auto-targeting in the sim for all units, as decided above.

**Done when:**
- No unit wins more than 12 of its 16 equal-cost duels.
- 15 Pikeguards at 4:00 no longer win the match.
- Two identical armies fight to within a few units of each other, whether or not the AI is micro-managing one side.
- Every test passes and the sim stays deterministic.

## Stage B: An opponent that plays properly

- **G9** Economy:
  - Move Settlers between jobs every think, toward a target ratio for each Age.
  - Walls and foundations older than about 60 s no longer block other building.
  - Build Mills when food runs short.
  - Sell surplus at the Market.
- **G10** Difficulty: harder levels get a better economy and faster reactions, not smaller waves sent sooner. The AI never attacks with less than the army it has seen you field.
- **G5** Early pressure: Hard sends a small raid at your Settlers by minute 4–5. Easy attacks later rather than bigger.
- **G11** Variety:
  - a harassment squad;
  - sensible Minister choices (they are picked at random today);
  - the opponent's style (Rusher, Boomer or Turtle) shown on the New Campaign screen.
- **G4** The AI uses the Surge earlier, once the late game is safer to reach.

**Done when** the 66-match test run is repeated and:
- No AI sits on more than 3,000 of one resource for more than 3 minutes.
- Hard beats Normal, and Normal beats Easy, in at least 3 of 4 matches across every style.
- The median match length stays between 18 and 25 minutes.

## Stage C: PC scale and layout

- **D1, D26** Interface size:
  - on PC, scale to the window height (about 75% at 1080p, the same physical size at 1440p and 4K);
  - the Interface size setting goes from 60% to 130% in 10% steps.
- **D2** A fixed, compact bottom panel:
  - it never changes height;
  - a mixed selection shows as one grid of unit portraits with counts;
  - the per-type job lines move into a tooltip.
- **D3** Wide and ultrawide screens:
  - the selection panel has a maximum width;
  - the minimap, selection and command card sit together;
  - every build option shows at once, without the "More" page.
- **D4** A bigger minimap, with the map filling its frame.
- **D5** Alerts become a slim, clickable strip that doesn't cover the fight.
- **D6** The PC layout is kept until the window is clearly tall, so half-screen snapped windows still get it. Set a minimum window size.
- **D7** The camera shows at most about 15% beyond the map edge, and zooms out less far on PC.
- **D22, D23** Dialogs:
  - Settings gets tabs or two columns;
  - New Campaign uses three columns so it never scrolls;
  - cards size to their content;
  - buttons are PC-sized.
- **D29–D32** Polish:
  - two-line tile names, so "Sturdy Sett…" isn't cut off;
  - an icon for "on it";
  - no big empty tile slots;
  - the "nothing selected" panel shows the clock, idle Settlers and army count.

**Done when:**
- At 1280x720, 1366x768, 1920x1080, 2560x1440 and 3440x1440, at least 70% of the screen is map with an army selected.
- No dialog scrolls at 1080p except long lists.

## Stage D: PC mouse and keyboard

**Mouse**
- **D8** Hover tooltips everywhere:
  - command tiles show name, key, cost icons, time, population, stats and why a tile is locked;
  - top-bar buttons and queue chips get them too;
  - info cards stay open until the mouse leaves (**B4**).
- **D9** No long-press on the mouse. A box-drag always starts. Attack-move uses its key then a click, or Ctrl+right-click.
- **D10** Selection modifiers:
  - Shift+click adds or removes a unit;
  - Shift+drag adds a box;
  - Ctrl+click selects every unit of that type on screen;
  - clicking a portrait narrows the selection to that type, and Shift+click removes the type.
- **D11** Queues and placement:
  - Shift+right-click queues waypoints and tasks;
  - Shift+left-click keeps placing the same building;
  - a short hint replaces the phone Build/Cancel bar;
  - the ghost turns red or green and says why.
- **D12** Right-click on the minimap gives an order.
- **D13** The cursor changes by context (attack, gather, build, rally, can't). The thing under the mouse gets an outline and a name/HP tag.
- **D14** Mouse settings:
  - hide the Box-select button on PC;
  - edge-scroll speed setting;
  - keep the cursor in the window setting;
  - smoother wheel zoom.

**Keyboard**
- **D15** Control groups:
  - groups 1–9 and 0;
  - Ctrl+number sets, Shift+number adds, double-press centres the camera;
  - touch gets 5 groups (**G22**).
- **D16** P or Pause pauses with a "Paused" strip. F10 opens the menu, F1 shows the controls, and + and − change speed (if chosen).
- **D17** Key labels on the utility and Ship buttons, plus a Controls page listing every key. Rebinding comes later.
- **D18** Each building's actions keep a fixed slot, so a key always means the same action.
- **D19** An optional WASD camera, and camera bookmarks.
- **D20** In dialogs, Enter presses the main button and 1–9 pick cards and Ministers.
- **B3** While placing, other building keys are ignored (this keeps R free for rotate later).

## Stage E: PC menus, windows and wording

- **D21** Quit on the title screen, and "Save & quit to desktop" in the pause menu (PC only).
- **D27** Display settings:
  - Windowed, Borderless or Fullscreen, and VSync;
  - remember the window mode, size and position;
  - Alt+Enter toggles fullscreen;
  - the frame cap defaults to the monitor's refresh rate.
- **D24** On PC, "tap" and "long-press" become click words throughout. The first-match steps teach right-click and box select.
- **D25** Hide the phone-only settings on PC: Vibration, Tap on ground, Left-handed and Touch size check.
- **D28** Check high-DPI Windows displays (150% and 200%).

## Stage F: Everyday commands and information (phone and PC)

- **G15** Commands:
  - Demolish (with a confirm);
  - cancel a foundation with a full refund;
  - Settlers go back to their previous job after building.
- **G22** Selection:
  - long-press Idle selects all idle Settlers;
  - long-press Army selects idle soldiers only;
  - formation can be set per group.
- **G23** More alerts:
  - "Housed: build a House";
  - an idle Town Hall or Barracks badge;
  - Settlers attacked away from base;
  - a resource running out.
- **G18** A clock next to the Age chip. Game speed and orders while paused, if chosen.
- **G24** Information:
  - info cards show upgraded stats, and strong/weak-against as icons;
  - the resource pop-over updates live;
  - renown to the next shipment is shown;
  - train a single unit when a full group isn't affordable;
  - the minimap shows a faint outline of the land before it's explored.
- **G17** A fuller end screen (you against the enemy, plus an army and economy timeline) and "Rematch on this map".
- **G25** A tooltip explaining why shipments can go over the population cap.

## Stage G: Learning the game, and match options

- **G13** A short tutorial map covering:
  - economy;
  - army and counters;
  - cards;
  - the Pathfinder;
  - treasures.

  Also a "How to play" page with the touch and key tables, and "Show first steps again" in Settings.
- **G12** New Campaign options:
  - the AI's faction (mirror matches allowed);
  - the AI's style (Rusher, Boomer, Turtle or Random);
  - starting resources or Age (a "Quick Frontier" start);
  - a Treaty timer (no attacks for N minutes);
  - a map seed, for replaying a map.
- **G4** Faster pacing: Age II arrives around 7½ minutes now; aim for 5–6, then measure again with the test run.
- **G19** Accessibility: colour-blind team colours, pan and zoom sensitivity, and always-on health bars.
- Rename "New Campaign" to "New Game" until there is a campaign.

## Later (each needs its own plan)

- **G16** In this order:
  1. Replays: the sim is deterministic, so a replay is just the seed plus the commands. They also make good bug reports.
  2. Match history and statistics.
  3. Multiplayer.
- **G12** More players: 2v2 and free-for-all against AI. The HUD, minimap and AI assume two players today.
- **G7** Content:
  - a Kossar quirk (a War Camp that packs up, or herds);
  - two more native tribes;
  - Ages IV and V;
  - a third faction;
  - a bigger card pool;
  - a 4th Minister per Age.
- **G8** Splash damage for guns, and a field healer.
- Key rebinding.

## What already works well (keep it)

- **Economy controls:** tap-to-gather spreads Settlers over nodes, and Settlers move on to the next node automatically. A rally point on a resource puts new Settlers to work.
- **Training:** double-tap a building selects all of its type; auto-repeat; Shift+key trains a batch; the queue strip with tap-to-cancel.
- **Matches:** faction and seat balance; every map produces wins for both sides; matches finish.
- **AI:** fair fog and scouting, card ranking, training to counter your army, Town Bell, repair, walls on Hard.
- **PC:**
  - click and box select;
  - double-click selects all of a type;
  - right-click to move, gather, attack and set rally;
  - wheel zoom to the cursor, middle-drag and edge panning;
  - Esc steps back, F11 toggles fullscreen;
  - hotkey letters on the tiles.

## How each stage is checked

- The unit tests, the UI flow test and the determinism hash, as usual.
- Balance stages (A, B, G): run the duel, rush, mirror-battle and 66-match test scripts in `docs/reviews/scripts/` again and compare.
- UI stages: screenshots at phone portrait (720x1560, interface size 1.0 and 1.34) and at the five PC sizes.
- Every update is checked live through the in-game updater, as before.
- A match saved before an update continues under the new rules.
