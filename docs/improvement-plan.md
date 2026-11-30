# Verdant (then Iron Frontier): Improvement Plan (after v0.4.1)

> **Status (v0.5.0): Sprints A–F are implemented.** What's still open, or was done differently:
> - **B6**: you can drag the ghost with one finger, but rows of Houses and snapping away from
>   resources aren't done.
> - **C2**: saves store the whole simulation state rather than a command log. Restoring is
>   instant and tested by state hash.
> - **C4**: the on-device profiling pass is still needed. The game now throttles the minimap,
>   caps the frame rate in menus and lowers quality automatically.
> - **D1**: there's no visible plume or trim on upgraded units yet.
> - **E1**: there's no "information bonus" option on Hard.
> - **F1**: lakes only, with no rivers or fords.
> - **F3**: herds don't wander yet.
> - **F4**: units vary in size only, not in coat or hat.
> - **F5**: there are no builder sparks.
>
> Next: playtest feedback, then LAN multiplayer.

This plan improves what already exists, before adding big new pillars such as multiplayer or
a campaign. It's grouped into six sprints in recommended order. Each item has:
- a size: **S** (hours), **M** (about a day) or **L** (several days)
- a "done when" line, so progress is checkable

## Where the game stands

| Area | State | Biggest gaps |
|---|---|---|
| Sim / determinism | Solid. 68 tests, lockstep-ready, about 1 ms/tick on desktop | No save/resume. GDScript cost on phones grows with army size. |
| Economy and buildings | Complete loop | **No repairing**; no Market, Arsenal or unit upgrades (planned in the GDD); flat stat curve after Age III |
| Combat | Counters work and are tested | No upgrades, stances or formations. Ranged units don't kite. No garrisoning. |
| Frontier systems | Hero, treasures, natives and the rail all work | No hero ability. Native lodges have no techs. Aether wells and Surge aren't built yet. |
| AI | Plays a full game and beats a passive player in about 9 min | **Sees through the fog.** Stalemates against itself. No retreat, focus fire or kiting. |
| UI | Storybook style; portrait dock | No tooltips or long-press info. No control groups. No settings. |
| Feel | Animations, tracers, smoke | **Silent** (no audio). No haptics. Buildings don't show damage. Weak feedback when you issue orders. |
| Mobile platform | Signed APK; safe area | **Doesn't pause or save when the app is backgrounded** (Android may kill it). No FPS cap or quality settings. |

---

## Sprint A: Feel & feedback (recommended first)

The game works, but it's silent and gives little feedback. This sprint gives the biggest
improvement for the least work.

| # | Item | Size | Done when |
|---|---|---|---|
| A1 | **Sound effects** | M | Every action has a sound: musket and cannon shots, sword hits, chopping, building, construction complete, shipment arrival, Age up, unit trained, treasure claimed and UI taps. Sounds are pooled, with distance attenuation from the camera focus and a cap of about 12 voices. Sources are CC0 packs (e.g. Kenney, Sonniss GDC bundles). |
| A2 | **Music** | S | Two or three CC0 or CC-BY looping tracks: calm while building, and a crossfade to a battle track when fighting is on screen. Volume controls are in Settings (D4). |
| A3 | **Order feedback** | S | When you issue an order: the marker ring pulses, the selected units hop slightly, and an optional short haptic tick plays (`Input.vibrate_handheld`). Attack targets flash red for a moment. |
| A4 | **Hit and damage feedback** | S | Units flash white when hit. Buildings show smoke and flames below 50% HP and heavier fire below 25%. A destroyed building leaves rubble that fades out. |
| A5 | **Attack alerts** | S | When you're under attack, a red ping appears on the minimap where the attack is. Tapping the "UNDER ATTACK" banner jumps the camera there, and a distinct sound plays. |
| A6 | **Readability pass** | S | Selected units get a stronger outline. Team colors are more saturated at long zoom. Units show a small "working" icon (axe, pick, basket) above them while gathering. |

## Sprint B: Controls & quality of life

These items make the full RTS depth easy to handle on a phone without automating anything.

| # | Item | Size | Done when |
|---|---|---|---|
| B1 | **Repair** | S | Settlers tapped onto a damaged friendly building repair it. Repairing costs a share of the build cost, and the AI uses it too. The sim has tests for it. |
| B2 | **Long-press info** | M | Long-pressing any command tile, card, unit, building or resource shows a parchment tooltip: stats, counters ("Strong vs / Weak vs"), costs and descriptions. This replaces guesswork. |
| B3 | **Control groups** | M | Three to five squad slots on the dock or edge: long-press to save the selection, tap to select it, double-tap to jump the camera there. |
| B4 | **Batch train and select-all** | S | Long-pressing a train tile queues 5. Double-tapping a building selects all buildings of that type, so you can queue units across, say, all Barracks at once. |
| B5 | **Attack-move by long-press** | S | Long-pressing the ground with troops selected attack-moves them (as planned in the GDD). The Attack-move tile stays as an alternative. |
| B6 | **Better placement** | M | Drag the building ghost with one finger, with a confirm button. Houses and walls can be placed in a row by dragging a line. Placement snaps away from resources. |
| B7 | **Use the empty dock space** | S | When fewer than 6 commands show, the reserved second row shows the selected building's queue (with cancel buttons) or the unit's stats line. The dock stays the same height. |
| B8 | **Box-select gesture** | S | Besides the Box toggle: hold a finger still for 0.3 s, then drag, to box-select. |

## Sprint C: Mobile platform essentials

| # | Item | Size | Done when |
|---|---|---|---|
| C1 | **Pause and resume** | S | The game pauses when the app goes to the background and shows a "Resume" overlay on return. |
| C2 | **Save and resume** | M | The game autosaves every 60 s and when backgrounded. A save is the match seed plus the command log, which the deterministic sim replays quickly. "Continue" appears on the start menu. A test checks that a replayed save gives the same state hash. |
| C3 | **Settings menu** | M | Options: graphics quality (shadows, MSAA, fog blur and decorations: Low/Med/High), FPS cap (30/60), UI scale, a left-handed mirrored dock, sound/music volume and haptics. Settings persist in `user://settings.cfg`. |
| C4 | **Device performance pass** | M | Profile on a mid-range phone with 2×120 units in a battle. Then reduce per-frame work: unit buffers update only units that moved, fog updates on a cheaper schedule, and command and HUD rebuilds are already limited to real changes. Target: 60 fps on a mid-range phone in a 200-unit battle, and 30 fps on low-end. |
| C5 | **Battery and heat** | S | Lower the frame rate while menus are open or nothing moves, and reduce shadow quality when the frame rate stays low. |

## Sprint D: Deepen existing systems

The design document already calls for these. They add strategic choices to the screens you
already have.

| # | Item | Size | Done when |
|---|---|---|---|
| D1 | **Arsenal and unit upgrades** | M | A new Arsenal building researches **Veteran** (Age II), **Guard** (Age III) and line-specific techs (+20% HP/attack per tier). Upgraded units show a visible change: a plume or a gold trim. |
| D2 | **Market** | M | Buy and sell resources (prices drift with trades), and economic techs such as better axes, mining and farming. |
| D3 | **Town Hall garrison** | M | A "Ring the bell" button sends nearby Settlers into the Town Hall, which then fires more arrows the more Settlers are inside. Ungarrisoning puts them back to work. This is the main defense against early raids. |
| D4 | **Pathfinder ability** | S | One active ability with a cooldown, e.g. **Volley** (an area-damage shot, good against guardians), plus a small bonus for each treasure claimed. |
| D5 | **Native lodge techs** | S | Each tribe has two techs at its Lodge, such as the Hillforge "Masterwork Barrels" (artillery range) and the Antlered Nomads' "Elk Speed". |
| D6 | **Deck building** | M | Each faction gets a pool of 30+ cards and you choose a 20-card deck before the match. The game remembers your decks. The AI uses preset decks. |
| D7 | **Aether wells and Aether Surge** | L | Finishes the GDD: contested Aether Wells from Age III, Well Towers, aether units (Aurelian Aether Battery, Kossar Thunder Wagon), and the one-time **Aether Surge**. |
| D8 | **Stances** | S | Aggressive, Defensive (holds a short leash) or Stand Ground, set from the dock. Ranged units on Defensive back off slightly from melee units. |

## Sprint E: Smarter AI

| # | Item | Size | Done when |
|---|---|---|---|
| E1 | **Fair fog** | M | The AI only knows what its units and buildings can see. It scouts with its Pathfinder or a cheap rider early, and remembers enemy buildings it has seen. On Hard, an "information bonus" option can restore perfect knowledge. |
| E2 | **Army micro** | M | The AI focuses fire on the best counter target within range, pulls badly damaged units back, keeps artillery behind its infantry, and has ranged units kite melee ones. |
| E3 | **Personalities** | S | Rusher, Boomer and Turtle build orders with different age-up timing and army timing. Difficulty scales how fast it reacts and how well it executes. |
| E4 | **Finishing power** | S | The AI brings siege or artillery once its attacks stall and focuses enemy production buildings. This fixes the AI-vs-AI stalemate. Target: an AI-vs-AI match on Normal ends within 25 min in most seeds. |

## Sprint F: World & visuals

| # | Item | Size | Done when |
|---|---|---|---|
| F1 | **Water** | M | Lakes and rivers as impassable terrain, with a stylized animated water shader, shoreline foam and fords. Fish become a food source later. |
| F2 | **Map types** | M | Three biomes with their own palettes and props: Verdant Forest (the current one), Great Prairie and Frost Pines. Map size options: Small and Normal. |
| F3 | **Living world** | S | Trees sway in the wind (vertex shader), birds circle above forests, herds graze and wander a little, and dirt roads link bases to villages. |
| F4 | **Unit variety** | S | Small random variations per unit (hat tilt, coat shade, beard) so blobs read as crowds rather than clones, plus a few death poses. |
| F5 | **Construction visuals** | S | Scaffolding that fills in as the building rises, with dust puffs and builder sparks. |

---

## Recommended order

1. **Sprint A + B1/B2 + C1:** sound, feedback, repairing, tooltips and pause. This makes the
   game feel finished in hand. *About 1 week.*
2. **Rest of B + C2–C5:** controls polish, save/resume, settings and a device performance
   pass. *About 1 week.*
3. **E1, E2, E4:** a fair and better-fighting AI, because a single-player game lives or dies
   by its AI. *About 1 week.*
4. **Sprint D:** strategic depth (upgrades, Market, garrison, deck building, aether).
   *About 2 weeks.*
5. **Sprint F:** world visuals. *Ongoing, alongside the other sprints.*

After this plan come the next pillars: **LAN multiplayer** (the lockstep sim is ready for
it), a **tutorial and Campaign Act 1**, and then online play.

## How we'll check it

- Each sim change ships with headless tests (determinism included). Each UI change extends
  `ui_flow_test.gd`.
- Portrait and landscape screenshots for every visual change.
- A short device test after each sprint: frame rate in a 200-unit battle, battery drain over
  10 minutes, and any taps that didn't register.
