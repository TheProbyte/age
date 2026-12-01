# Verdant v0.15.12 — gameplay review

> Kept for reference with the plan in `docs/gameplay-desktop-plan.md`. The screenshots and logs it cites were taken in a temporary workspace and were not kept; paths under `S/` or `$S/` point there. The balance scripts it used are in `docs/reviews/scripts/` (run them with `cd game && ~/tools/godot/godot --headless --path . -s ../docs/reviews/scripts/<name>.gd`).

Review only: no tracked file was edited (`git status` is clean). All scripts, logs and screenshots are in
a temporary workspace (called `$S` below).

Method: read `defs.gd`, `sim_world.gd`, `skirmish_ai.gd`, `main.gd`, `hud.gd`, `front_end.gd` and the docs; ran 66 AI-vs-AI matches
(6 map types, both factions, 3 difficulties, 40-minute cap), 12 AI-vs-passive matches, an equal-cost duel matrix of 17 unit types,
mirror-battle and rush probes, and took 25 portrait screenshots (720x1560, touch layout).
Limits: nothing was played by hand on a phone, so control "feel" findings come from code and screenshots; sample sizes for the
difficulty ladder are small (4 per pairing) and are flagged where it matters.

## 1. Summary

Verdant is a complete, polished single-player skirmish loop: economy, three Ages, cards, ministers, hero, treasures, natives, rail,
Aether and Surge, walls, stances, formations, autosave and a good-looking phone HUD all work, and the two factions are evenly
matched in AI-vs-AI play (Kossar 26, Aurelian 23 of 50). Matches end decisively (median 22 minutes; 3 of 66 hit the 40-minute cap).
The biggest problems are not missing systems but four things that undermine the systems that exist.
First, a match is lost the instant the single Town Hall falls and it cannot be rebuilt, while 15 Pikeguards (an Age I unit, 900
resources) destroy it in about 15 seconds — a 4-minute pike force beat the Normal and Hard AI in 6 of 6 tries.
Second, Pikeguards win equal-cost fights against 15 of 16 other units, including the units described as their counters, so the
counter web the game teaches is not what the numbers do.
Third, the AI on Normal and Hard re-targets every ranged unit onto its best counter each think; the player's units pick the nearest
enemy, so an identical 22-unit army loses 22–0 to the AI when attack-moved. A phone player cannot reproduce that by hand.
Fourth, the AI can stall its own economy for minutes (a builder deadlock blocks all construction; it never moves Settlers off wood),
and Hard lost to Normal in 3 of 4 ladder games.
On the phone, the Age III top bar pushes the Menu button off the screen at 720 px width.
Content is thin against the design doc (3 of 5 Ages, 2 of 4 factions, 2 of 4 tribes, no modes besides skirmish, no multiplayer,
campaign or tutorial beyond four first-match cards), and several everyday commands are absent (demolish, cancel a foundation,
return-to-work after building, game speed, a clock).

## 2. Top 10

1. **G1** Stop the Town Hall snipe: let Settlers rebuild a Town Hall, change defeat to "no Town Hall for a while" or "no buildings", and give buildings melee armour.
2. **G2** Rebalance the Pikeguard (cost, building multiplier, loss to ranged infantry) so the counter web matches the unit descriptions.
3. **G3** Move counter-aware targeting from the AI into the sim for every unit, so the player's army fights as well as the AI's.
4. **G20** Fix the Age III portrait top bar that pushes Menu (and part of Ship) off screen.
5. **G21** Fix the builder deadlock (builders stand next to a foundation forever) — it can hit the player too and it freezes the AI's base.
6. **G9** Make the AI rebalance gatherers and stop the one-foundation-at-a-time block; it banks 6,000 wood with 36 food.
7. **G10** Fix difficulty scaling: Hard's small waves feed the enemy; Hard lost 3 of 4 to Normal.
8. **G15** Settlers return to their previous job after building; add Demolish and Cancel foundation (with refund).
9. **G13** Add a real tutorial plus a "How to play" entry, and a way to replay the first-steps cards.
10. **G12** Add match options and modes from the design doc (Quick Frontier start, Treaty, AI faction/personality pickers, handicap, later 2v2/FFA with AI).

## 3. Findings

Impact: High / Med / Low. Effort: S = hours, M = about a day, L = several days.

### Core loop & pacing

**G1 — Losing the only Town Hall ends the match at once, and it dies in seconds to pikes** · Impact High · Effort M
- Evidence (fact): `sim_world.gd:3080-3093` defeats a player with no Town Hall; the Town Hall has `"age": 99` and is not in
  `Defs.BUILD_MENU` (`defs.gd:415, 483`), so it can never be rebuilt. Buildings take 0% melee resistance (`sim_world.gd:1996-1997`)
  and Pikeguards deal ×2 to buildings (`defs.gd:214`).
- Evidence (probe `$S/rush.gd`, `$S/rush_out.txt`): 15 Pikeguards placed 12 tiles from the AI hall at 4:00 won in 14–17 seconds of
  game time in 6 of 6 runs (Normal and Hard, all three personalities), with 9–14 pikes surviving. 10 Steppe Musketeers at the same
  time failed in 6 of 6. The pikes were spawned, not built, so this shows the kill speed, not a full build order; 900 resources by
  4:00 is within a player's reach (one Barracks, three 20-second batches, or the Pike Levy and Militia Muster cards).
- Evidence (soak): losers still had 10–36 Settlers when the match ended; there is no comeback after the hall falls.
- Recommendation: allow building a Town Hall (a cost already exists: 600 wood 400 gold); defeat on "no Town Hall for N seconds and
  none under construction" or on no buildings; give buildings 30–50% melee resistance or cut the pike building multiplier to about
  ×1.2; make the Town Bell garrison count for more against melee.

**G4 — Age III and the Aether layer are often never reached** · Impact Med · Effort M
- Evidence (soak, 66 matches): Age II median 7:26 (5:03–9:18); Age III median 13:32 (9:31–36:31); 34 of 132 players never reached
  Age III and 13 winners won without it. Only 19 of 132 used the Surge.
- Opinion: Age II at 7.5 minutes is slow for a phone session (AoE3 players age at 4–5 minutes), and the game's signature late-game
  mechanic is seen in roughly one match in four.
- Recommendation: try Colony Age at 600 food and Settler groups in 20 s, or add a "Quick Frontier" start (G12). Lower the AI's Surge
  gate (`skirmish_ai.gd:844` waits for tick 13000) once G1 makes the late game safer to reach.

**G5 — No early pressure at any difficulty** · Impact Med · Effort S
- Evidence (`$S/passive_results.txt`, 12 runs): the first enemy soldier reaches a passive player's base at 7:48–11:26 in 11 of 12
  runs, on Easy, Normal and Hard alike, and it is usually one scout. Easy finished a passive player sooner (10:46–14:23) than Hard
  (13:01–18:22).
- Recommendation: on Hard send a small raid at Settlers (not the hall) by 4–5 minutes; on Easy delay the first wave instead of
  making it larger (Easy's first wave is 16 units, Hard's is 8: `skirmish_ai.gd:603`).

**G6 — Matches end cleanly; a few drag to the cap** · Impact Low · Effort S
- Evidence: 63 of 66 finished; median 22:19, range 15:52–40:00 (cap). The 3 unfinished were on Verdant Expanse and Great Prairie.
- This works well. An optional time-limit or score victory would close the remainder.

### Depth & content

**G7 — Content against the design doc** · Impact Med · Effort L
- Facts: 3 Ages of 5 (`defs.gd:124`); 2 factions of 4; 2 native tribes of 4 (`defs.gd:603`); 6 treasure types; 30-card pool with a
  20-card deck (doc: 25 of 60–80) and one saved deck per faction; 3 ministers per Age (doc: 4). No navy, fort, church/healer,
  mortar, factory or mercenaries.
- Kossar distinctness: own roster, cards, Atamans and an Age I musketeer; but the doc's quirks (buildings that pack up, herds) are
  absent — there is no pack or herd code in `sim_world.gd` — and both factions share every building, tech and economic rule.
- Recommendation: before a third faction, give Kossar one mechanical quirk (packable War Camp, or herdable livestock) and add two
  more tribes; these change how matches play more than extra cards do.

**G8 — Artillery has no area damage; healing exists only at the hall** · Impact Low · Effort M
- Evidence: `_hit` damages one target (`sim_world.gd:1989`); only the Pathfinder's Volley has a radius. Units heal only within 10
  tiles of a Town Hall (`sim_world.gd:3119`).
- Recommendation: a small splash for Field Gun and Ox Gun would make guns read as guns and punish blobs (including pike blobs, G2).

Works well: shipment pacing (median 12 per player per match), treasures (median 5 claimed), rail and lodges are used; long-press
info cards exist for every unit, building, tech and command; auto-repeat training exists.

### AI

**G3 — The AI's counter-targeting micro decides fights the player cannot match** · Impact High · Effort M
- Evidence (`$S/battle.gd`): identical armies (10 Fusiliers, 6 Chasseurs, 4 Cuirassiers, 2 Field Guns each) attack-moved into each
  other. With no AI or the Easy AI on one side the result is even (1–1 left). With the Normal or Hard AI controlling one side, the
  un-microed side is wiped out or nearly so and the AI keeps 7–16 of 22 units, in 6 of 6 runs (3 seeds).
  `$S/shots/08_battle.png` shows the same in the real game: the player has 2 guns left and "21 attackers" remain.
- Cause: `skirmish_ai.gd:851-890` re-targets each ranged unit to the best `multiplier / hp` target every 1–1.5 s and pulls back
  units under 28% HP; player units take the nearest enemy (`find_enemy`).
- Recommendation: put the same scoring into the sim's auto-target choice for all units (prefer a target the unit counters within
  range). Counters then work without micro, which suits touch, and Normal/Hard stop having a hidden combat multiplier.

**G9 — The AI's economy stalls after local food runs out** · Impact High · Effort M
- Evidence (`$S/econ7.txt`, Hard AI, seed 7): from 10:00 to 18:20 it sat at about 10 Settlers on food, 28 on wood, 10 on gold, with
  36–366 food and wood climbing to 6,493, one Mill, population 70/70–76/70 and an army of 2–14.
- Causes: (a) only idle Settlers are ever assigned (`_assign_idle`, `skirmish_ai.gd:215`); nobody is moved off wood. (b) Food falls
  back to wood when Mills are full (`:231-240`). (c) `_build` returns while any foundation exists (`:310-313`), so one stuck
  foundation (G21) or a long palisade blocks Houses and Mills. (d) Mills are capped at `1 + n/14`.
- Recommendation: rebalance gatherers toward the per-Age ratio every think; do not count walls or a foundation older than about
  60 s as "construction in progress"; build Mills on a food deficit, not only when nodes are gone; sell surplus wood (the trade
  rule only fires when gold is under 250).

**G10 — Difficulty levels do not order correctly** · Impact High · Effort M
- Evidence (soak ladder, Verdant Expanse, 4 games per pairing): Hard vs Normal — Normal won 3, 1 unfinished. Normal vs Easy —
  Normal won 2, Easy won 1, 1 unfinished. In all of these the higher-difficulty AI happened to be a Rusher (my seeds), so this is
  Hard-Rusher vs Normal; treat it as a strong hint, not a rate.
- Cause (code): harder means smaller waves sooner — wave size `[16,10,8]`, minus 3 for Rushers, 63 s cooldown (`:603-608`). A Hard
  Rusher attacks with 5 units at a time; its peak army was 8–22 in the three losses against Normal's 49–98.
- Recommendation: scale difficulty by economy and reaction, not by smaller waves; never attack with less than the defender's known
  army; add a fourth level only after the order is right.

**G11 — The AI is one-dimensional** · Impact Med · Effort M
- Facts from `skirmish_ai.gd`: it never raids Settlers, never expands, sends the whole army at the enemy hall each wave
  (`:613-617`), takes one lodge, never changes stance or formation, picks ministers at random (`:483`), and its personality
  (Rusher/Boomer/Turtle) is hidden from the player and cannot be chosen.
- Works: fair fog and scouting, card ranking, counter-training against the seen army mix, Town Bell, repair, walls on Hard, Surge.
- Recommendation: show the opponent's personality on the New Campaign screen and let the player pick it; add a harassment squad.

### Balance

**G2 — Pikeguards beat almost everything for their cost** · Impact High · Effort S
- Evidence (`$S/duel_out.txt`, 3,000 resources per side, open ground, attack-move): Pikeguards win against 15 of 16 other types,
  including Fusiliers (+59), Chasseurs (+44, described as "Shreds infantry"), Field Guns (+71, described as "Blasts infantry") and
  every cavalry type. Only Steppe Archers edge them (−12). Row sums: Pikeguard +1091, Saber +603, Cuirassier +400 … Dragoon −657,
  Chasseur −715.
- Cause: 60 resources for 140 HP and 9.3 melee damage per second, faster than a Fusilier, no gold cost, available in Age I.
- Caveat: equal resources, not equal population — 50 pikes against 30 Fusiliers. At the 120 population cap the gap narrows.
- Seen in play: the AI ends matches with 19–37 Pikeguards as its largest group (`$S/shots/19_late_warp14000.png`, soak comps).
- Recommendation: raise to about 50 food 35 wood, lower HP to about 120, and give ranged infantry and guns a real edge (for example
  pikes take +25% from ranged). Re-run `$S/duel.gd` after each change; it takes a few minutes.

**G14 — Specialists that do not pay off** · Impact Med · Effort S
- Evidence (same matrix): Dragoon beats only Chasseur, Cuirassier, Ironhorn and Archer and is −22 against Long Guns; Horse Archer
  −447 overall; Chasseur loses to every cavalry and gun type and to pikes; Long Gun loses to everything but guns (by design) yet
  the Master Founder minister and a card hand them out.
- Recommendation: give ranged cavalry the stated edge over hand infantry (they lose −80 / −77 to pikes despite a ×1.5 multiplier),
  and give Long Guns a second job (for example ×1.5 against buildings).

Works well: faction balance (26–23), seat balance (25–24), every map type produced wins for both factions, and the
line / skirmisher / heavy-cavalry triangle behaves as described once pikes are set aside.

### Missing features

**G12 — One mode, one opponent, few match options** · Impact High · Effort M–L
- Exists: skirmish 1v1 vs AI, 6 map types, 3 sizes, 3 difficulties, faction choice, deck builder (`$S/shots/02_newgame.png`).
- Missing: Quick Frontier / Treaty / Deathmatch / King of the Hill from the doc; more than 2 players (the sim takes `num_players`,
  but `main.gd:123` and the HUD assume 2); teams; handicap or starting-resource options; map seed entry or "replay this map";
  choosing the AI's faction (it is always the other one, so no mirror matches) or personality.
- Recommendation: cheapest first — AI faction and personality pickers, starting Age/resources presets, a Treaty timer (S–M each).

**G13 — Onboarding is four cards** · Impact High · Effort M
- Exists: four first-match step cards (`main.gd:2204`), long-press tips, one-time hints, a start toast.
- Missing: anything on military, counters, cards, the Pathfinder, treasures, lodges, rail, walls or the bell. Once finished or
  skipped the cards cannot be shown again (`coach_done` has no reset in Settings). The title screen has no "How to play"
  (`$S/shots/01_title.png`); the control table lives only in the README.
- Recommendation: a scripted 10-minute tutorial map, a "How to play" sheet with the gesture table, and a Settings switch to replay
  first steps.

**G16 — No multiplayer, campaign, scenarios, replays or profile** · Impact Med now, High long term · Effort L
- Facts: `game/net/` is empty. One autosave slot (`save_game.gd:8`), deleted when the match ends. No match history, statistics,
  achievements or unlocks. The title button says "New Campaign" but starts a skirmish.
- The sim is deterministic and command-driven, so replays (seed plus command log) are the cheapest of these and also give bug
  reports a repro file. Recommendation: replays first, then a match-history page, then LAN.

**G17 — The end screen shows four numbers** · Impact Low · Effort S
- Evidence: `$S/shots/12_victory.png` — time, enemies beaten, gathered, units lost. The sim already tracks per-resource gathered,
  kills, losses, treasures, shipments and techs for both players.
- Recommendation: a you-vs-enemy table and an army/economy timeline; add "Rematch on the same map".

**G18 — No game speed, no clock on the HUD** · Impact Med · Effort S
- Facts: the tick length is fixed (`main.gd:46`); the match time appears only in the pause sheet (`$S/shots/11_pause.png`). Orders
  cannot be given while paused.
- Recommendation: 1× / 1.5× / 2× as a HUD chip or in the pause sheet, and a small clock beside the Age chip. Orders while paused
  would be a strong accessibility option for touch.

**G19 — Accessibility and settings gaps** · Impact Low · Effort S–M
- Exists: interface size, left-handed layout, vibration, volumes, graphics detail, art styles (`$S/shots/13_settings.png`).
- Missing: colour-blind team colours, camera pan/zoom sensitivity, always-show health bars, language.

### QoL & controls

**G15 — Missing everyday commands** · Impact High · Effort M
- Facts from the command list (`sim_world.gd:631-692`): no demolish for buildings or units; a misplaced foundation cannot be
  cancelled or refunded; no patrol, guard or queued waypoints; soldiers cannot garrison; the bell shelters all nearby Settlers,
  not a chosen few.
- Builders go idle after any building that is not a Mill or Plantation unless another foundation is within 10 tiles
  (`sim_world.gd:2345-2361`); they do not return to what they were doing.
- Recommendation: demolish and cancel-foundation with refund (S); remember the previous gather target and resume it (S); patrol (M).

**G22 — Selection tools are thin for armies** · Impact Med · Effort S–M
- Facts: three control groups (`main.gd:76`); "Army" selects every soldier on the map, with no "idle soldiers" or "on screen"
  variant; "Idle" cycles one Settler at a time (`main.gd:1897`) — the only all-idle action is inside the resource pop-over; a tap
  replaces the selection, with no add-to-selection on touch; Formation is one setting for the whole player (`sim_world.gd:665`),
  while stance is per unit.
- Recommendation: long-press Idle selects all idle Settlers; long-press Army selects idle soldiers only; five groups; formation
  per group.

**G23 — Alerts cover attacks only** · Impact Med · Effort S
- Exists: attack pill with Go and edge arrow, minimap ping, toasts for built / researched / shipment arrived / enemy aged up.
- Missing: idle Town Hall or production building, population capped (shown only when you press Train, `main.gd:1499`), resource
  node exhausted, Settlers being killed away from buildings. "Your army under attack" also fires for your own attack far from
  home (`$S/shots/23_warp9000_ai0.png`).
- Recommendation: a "Housed — build a House" pill and an idle-Town-Hall badge give the most value.

**G24 — Information the player has to hunt for** · Impact Low · Effort S
- Unit info cards show base stats, not upgraded ones (`main.gd:1691` reads `Defs.UNITS`), and give counters as prose only.
- Renown needed for the next shipment appears only as a fill on the crate icon and in a toast after tapping it.
- Units train only in fixed groups (Settlers ×3 for 300 food, `sim_world.gd:976`); with 299 food nothing can be queued. A
  single-unit fallback when the group is unaffordable would remove a dead moment in the opening.
- The resource pop-over is a snapshot: stock and income do not update while it is open (`hud.gd:1451-1519`;
  `$S/shots/17_respop.png` shows "Food 347, +0/min" under a top bar reading 477 with 10 gatherers).
- The minimap is nearly black until explored (`$S/shots/03_start.png`); a faint terrain outline would help orientation.

Works well: tap-to-gather with spreading over nodes, automatic move to the next node within 14 tiles, a rally point on a resource
puts new Settlers to work, double-tap a building to select all of its type with shortest-queue training, auto-repeat, queue strip
with tap-to-cancel, busy Settlers ignoring stray taps, Android back-button stepping, long-press order preview.

### Bugs

**G20 — Age III top bar overflows in portrait; Menu button off screen** · Impact High · Effort S
- Repro: `--autostart --town=3 --layout=touch` at 720x1560, or any match once Aether shows (Age III, or aether above 0).
- Evidence: `$S/shots/22_town3_hall.png`, `18_kossar_town.png`, `19_late_warp14000.png`, `23_warp9000_ai0.png` — the Menu button is
  clipped or gone and the Ship button is cut at 3-digit population. `25_age3_uiscale134.png` (interface scale 1.34) also loses the
  Age chip and the Groups button. The Aether icon and label are added to the row (`hud.gd:1164-1169, 1240`) with no width
  handling.
- Caveat: under xvfb the automatic scale is 1.0; real phones differ in density, so confirm on the device. The Android back button
  still opens the pause sheet.
- Recommendation: drop the "N on it" sub-labels or stack Aether under population when the row exceeds the safe width.

**G21 — Builders stand beside a foundation and never build** · Impact High · Effort S–M
- Repro: `$S/stuck.gd` (map type 0, seed 7, Hard AI as player 0): the House foundation at tile 17,76 stays at progress 0 from
  11:00 to at least 16:40 with two builders 0.007 and 0.115 tiles from it, both still "moving" to work spots 7 and 8
  (`$S/stuck.txt`). The site has a building one tile to its west.
- Cause: `_go_to_spot` (`sim_world.gd:2288-2328`) keeps walking while the unit is more than 0.16 tiles from its claimed spot; the
  spot cannot be reached in the one-tile gap, the path search does not report failure, so there is no fallback.
- Effect: the same can happen to a player's builders; for the AI it blocks all construction (G9).
- Recommendation: if a builder is within reach of the footprint and has not got closer to its spot for about 3 s, build from where
  it stands.

**G25 — Population can exceed the cap** · Impact Low · Effort S
- Evidence: `$S/econ7.txt` shows 76/70; `$S/shots/20_zoomout.png` shows 71/70. Shipments, ministers and treasures add units with
  no cap check. Probably intended for shipments (as in AoE3); say so in a tooltip.

**G26 — Minor** · Impact Low · Effort S
- `README.md` says "Status: v0.15.11"; the title screen shows v0.15.12.
- `--battle` leaves the player at 12/10 population (debug path only).

## 4. Data

### AI vs AI, Normal vs Normal, Aurelian vs Kossar (50 matches, both seatings, seeds 3/11/23/42)

| Map | Aurelian wins | Kossar wins | Unfinished | Length min / median / max |
|---|---|---|---|---|
| 0 Verdant Expanse (10) | 5 | 5 | 0 | 17:38 / 22:06 / 26:51 |
| 1 River Crossing (8) | 3 | 5 | 0 | 16:14 / 22:37 / 26:46 |
| 2 Highlands (8) | 5 | 3 | 0 | 15:52 / 20:47 / 35:59 |
| 3 Great Lakes (8) | 3 | 5 | 0 | 19:36 / 24:15 / 34:29 |
| 4 Great Prairie (8) | 3 | 4 | 1 | 16:24 / 25:34 / 40:00 |
| 5 Frozen Pass (8) | 4 | 4 | 0 | 18:20 / 22:17 / 37:50 |
| **All (50)** | **23** | **26** | **1** | 15:52 / 22:19 / 40:00 |

Seat wins: player 0 25, player 1 24. Wins by personality (wins / appearances): Rusher 30/64, Boomer 13/24, Turtle 6/12.
Two of the 10 Expanse games were meant as map-size runs (96 and 192), but those are not sizes the game offers (112/144/176), so no
map-size conclusion is drawn from them.

### All 66 matches (132 players)

| Measure | Value |
|---|---|
| Age II reached | median 7:26, range 5:03–9:18 |
| Age III reached | median 13:32, range 9:31–36:31; never by 34 of 132 players |
| Winners who never reached Age III | 13 |
| Players who used the Surge | 19 |
| Shipments per player | median 12 |
| Techs researched per player | median 16 |
| Treasures per player | median 5 |
| Tribes allied per player | median 1 |
| Average banked resources (F+W+G) | median 1,152; worst 4,185 |
| Idle Settlers (AI) | about 0.1 on average |
| Unfinished at 40:00 | 3 |

### Difficulty ladder (Verdant Expanse; player 0 is the higher difficulty and was a Rusher in every run)

| Pairing | Seed | Factions (P0, P1) | Winner | Length | Peak army P0 / P1 |
|---|---|---|---|---|---|
| Hard vs Normal | 3 | Aur, Kos | Normal | 20:11 | 8 / 57 |
| Hard vs Normal | 3 | Kos, Aur | Normal | 23:06 | 22 / 98 |
| Hard vs Normal | 11 | Kos, Aur | Normal | 18:17 | 12 / 49 |
| Hard vs Normal | 11 | Aur, Kos | unfinished | 40:00 | 53 / 56 |
| Normal vs Easy | 3 | Kos, Aur | Easy | 19:40 | 13 / 47 |
| Normal vs Easy | 3 | Aur, Kos | Normal | 21:26 | 58 / 17 |
| Normal vs Easy | 11 | Kos, Aur | Normal | 25:19 | 68 / 59 |
| Normal vs Easy | 11 | Aur, Kos | unfinished | 40:00 | 68 / 66 |

Hard vs Hard (4 games): all finished, 22:04–34:03. Mirror matches (Normal): Aurelian vs Aurelian 24:50 and 20:47; Kossar vs
Kossar 31:55 and 28:15.

### AI vs a player who does nothing (`$S/passive_results.txt`)

| Difficulty | First enemy soldier at base | Match over |
|---|---|---|
| Easy (4 runs) | 9:08 – 11:06 | 10:46 – 14:23 |
| Normal (4) | 7:48 – 11:18 | 11:33 – 16:43 |
| Hard (4) | 3:24 (one Rusher unit), otherwise 10:28 – 11:26 | 13:01 – 18:22 |

### Mirror battle, 22 vs 22, attack-move (`$S/battle.gd`) — units left, un-microed side – AI side

| Seed | No AI | Easy | Normal | Hard |
|---|---|---|---|---|
| 7 | 1 – 1 | 1 – 1 | 0 – 11 | 0 – 12 |
| 3 | 1 – 1 | 1 – 1 | 0 – 14 | 0 – 16 |
| 11 | 1 – 1 | 1 – 1 | 0 – 8 | 2 – 7 |

### Rush probe at 4:00 (`$S/rush_out.txt`), 3 seeds × Normal and Hard

| Force | Result |
|---|---|
| 15 Pikeguards (900 resources) | Town Hall destroyed and match won in 14–17 s, 6 of 6; 9–14 pikes survive |
| 10 Steppe Musketeers (900 resources) | all killed, hall left at 1,886–2,372 of 2,600 HP, 6 of 6 |

### Equal-cost duels (3,000 resources each; value = % of own army HP left minus the enemy's; positive = row wins)

Full 17×17 table: `$S/duel_out.txt`. Row sums over the 16 opponents:

| Unit | Sum | Unit | Sum |
|---|---|---|---|
| Pikeguard | +1091 | Steppe Musketeer | −42 |
| Saber Rider | +603 | Ironbeard Gunner | −50 |
| Cuirassier | +400 | Field Gun | −52 |
| Elk Lancer | +305 | Thunder Wagon | −278 |
| Ironhorn Lancer | +265 | Long Gun | −376 |
| Fusilier | +192 | Steppe Archer | −401 |
| Aether Battery | +168 | Horse Archer | −447 |
| War-Ox Gun | +27 | Dragoon | −657 |
| | | Chasseur | −715 |

### Hard AI economy trace, seed 7 (`$S/econ7.txt`)

| Time | Age | Settlers F / W / G | Stock F / W / G | Mills | Army | Pop |
|---|---|---|---|---|---|---|
| 8:20 | II | 22 / 11 / 8 | 1058 / 194 / 583 | 0 | 2 | 45/50 |
| 10:00 | II | 3 / 34 / 12 | 1155 / 399 / 1357 | 1 | 15 | 69/70 |
| 13:20 | III | 9 / 28 / 12 | 53 / 1290 / 497 | 1 | 12 | 70/70 |
| 16:40 | III | 10 / 29 / 10 | 317 / 5053 / 479 | 1 | 14 | 76/70 |
| 20:00 | III | 15 / 21 / 10 | 366 / 6493 / 349 | 4 | 13 | 65/80 |

### Screenshots (all in `$S/shots/`, 720x1560 touch layout, seed 7)

| File | Shows |
|---|---|
| 01_title.png | Title: New Campaign, Decks, Settings; no help entry |
| 02_newgame.png | New Campaign: faction, land, size, opponent |
| 03_start.png | Match start: 6 idle Settlers, dark minimap, no clock |
| 04_hall.png | Town Hall tray (Settler ×3, techs, Age Up, Bell) |
| 05_settlers.png | Settler build tray with Age locks |
| 06_mid_warp6000.png | 10:00 with the Hard AI playing: 0 on food, 36 on wood; attack pill |
| 08_battle.png | Mirror battle vs Normal AI: player has 2 guns left, 21 attackers |
| 09_cards.png | Shipment sheet |
| 10_ministers.png | Age-up minister choice |
| 11_pause.png | Pause sheet (the only place the clock shows) |
| 12_victory.png | Victory screen with four stats |
| 13_settings.png | Settings |
| 14_deck.png | Deck builder, 20 of 30 |
| 15_tip.png | This argument opened no tip; same as the start view |
| 16_attack.png | Attack pill and edge arrow |
| 17_respop.png | Food pop-over stale against the top bar |
| 18_kossar_town.png | Kossar Age III: Menu button clipped |
| 19_late_warp14000.png | 23:20 army (20 Pikeguards of 34); Ship cut, Menu gone |
| 20_zoomout.png | Furthest zoom, fog, palisade, 71/70 population |
| 21_town3_aur.png | Aurelian Age III town (not opened for this report) |
| 22_town3_hall.png | Age III hall tray with Surge; Menu clipped |
| 23_warp9000_ai0.png | 15:00: Menu off screen at 74/90 with Aether shown |
| 24_barracks_tip.png | Age II town (not opened for this report) |
| 25_age3_uiscale134.png | Interface scale 1.34: Age chip, Ship, Menu and Groups off screen |
| 26_age3_uiscale08.png | Interface scale 0.8 (not opened for this report) |

`07_town3_hall` was lost to a process kill and was retaken as `22_town3_hall.png`.

### Scripts (re-run with `cd /home/user/age/game && ~/tools/godot/godot --headless --path . -s <script> -- <args>`)

`$S/soak.gd` (args: maptype seed f0 f1 d0 d1 maxticks), `$S/passive.gd`, `$S/duel.gd`, `$S/battle.gd`, `$S/rush.gd`, `$S/econ.gd`,
`$S/stuck.gd`; raw results in `$S/soak_results.txt`.
