# Verdant — desktop UI review (mouse + keyboard, v0.15.12)

> Kept for reference with the plan in `docs/gameplay-desktop-plan.md`. The screenshots and logs it cites were taken in a temporary workspace and were not kept; paths under `S/` or `$S/` point there. The balance scripts it used are in `docs/reviews/scripts/` (run them with `cd game && ~/tools/godot/godot --headless --path . -s ../docs/reviews/scripts/<name>.gd`).

Code references are relative to `/home/user/age/game/`. Nothing in the repo was edited; every run used `--nosave`.

## 1. Summary

The desktop build has a real PC layout (top strip, full-width bottom panel, hotkey letters on the command tiles) and the basics work: click and box select, double-click select-all-of-type, right-click move/gather/attack/rally, wheel zoom to the cursor, middle-drag and edge panning, Esc step-back, F11.

The main problem is scale. The HUD is a fixed 1280x720 canvas stretched to the window, so 1080p, 1440p and 3440x1440 show exactly the same UI, only larger. Top bar plus bottom panel cover 41.5% of the screen height with a simple selection (measured) and about 55% when a mixed army is selected, which is when you most need to see the map. Forcing `--uiscale=0.75` at 1080p already looks like a proper PC RTS, but the in-game "Interface size" setting stops at 0.85.

The second gap is information on hover: command tiles, top-bar buttons and world objects have no tooltips and the cursor never changes. Stats and descriptions sit behind a 0.55 s hold of the left button, a phone long-press carried over to the mouse. That same hold on the ground issues an attack-move, so a slow click or a hesitant box-drag gives an unintended order.

Third, standard RTS modifiers and keys are missing: no Shift-add or Ctrl-click, no Shift-queue, only three control groups, no pause key, no F-keys, no minimap right-click, no repeat placement, no key rebinding.

There is no "Quit to desktop" anywhere, Settings has no window/fullscreen/VSync options and shows phone-only rows, and much of the text still says "tap" and "long-press". Two bugs were reproduced: a script error when holding the left button on the Town Hall, and the camera panning behind the pause menu.

## 2. Top 10

1. **D1** Scale the desktop UI down by default (about 0.75 at 1080p) and widen "Interface size" to 60–130%.
2. **D2** Give the bottom panel a fixed, compact height; army selections currently push it to about 55% of the screen.
3. **D8** Add hover tooltips to command tiles, with name, hotkey, cost, description and stats.
4. **D9** Remove hold-left-click attack-move/info on mouse; use an attack-move key plus hover or right-click for info.
5. **D10** Add Shift-click and Shift-box to add/remove, and Ctrl-click to select all of a type on screen.
6. **D15** Extend control groups to Ctrl+1..9 (0), with Shift+N to add; the double-tap jump already exists.
7. **D21 / D27** Add "Quit to desktop" to the title and pause menus, and Fullscreen/Borderless/VSync rows to Settings (persisted).
8. **D12** Make the minimap larger and let right-click on it issue move/attack orders.
9. **D11** Shift-queue waypoints and Shift repeat-placement of buildings; drop the Build/Cancel bar on desktop.
10. **D24 / B1 / B2** Replace touch wording on desktop, and fix the Town Hall hold error and the camera moving under dialogs.

## 3. Findings

### Layout & scaling

**D1 — The HUD is a 720p canvas stretched to any window; it never gets denser on bigger screens**
- Impact: High · Effort: S for the default scale, M to tune sizes
- Evidence: `view/main.gd:214-218` sets `content_scale_size` 1280x720, and `auto_ui_scale` returns 1.0 on non-mobile (`main.gd:228-230`). Measured at 1920x1080: visible rect 1280x720, transform x1.5 (`S/drive.log` line 16). `S/05_1080_selhall.png`, `S/20_1440_selhall.png` and `S/23_uw_selhall.png` are the same layout at x1.5 and x2.0. The resource numbers are about 33 px tall at 1080p and 44 px at 1440p. `S/30_1080_uiscale075.png` shows the same scene at 0.75: readable, with far more map.
- Recommendation: Give desktop its own auto-scale, roughly `clamp(window_height / 960, 0.75, …)` so that 1080p lands near 0.75–0.8 of today's size, 1440p/4K keep the same physical size, and 720p stays at 1.0. The exact curve needs tuning by eye.

**D2 — The bottom panel is too tall and changes height with the selection**
- Impact: High · Effort: M
- Evidence: Measured top 66 + bottom 233 of 720 units, which is 41.5% of the height (`S/drive.log` line 18). With a mixed army, the panel top is at y≈490 of 1080 (`S/07_1080_battle.png`), leaving about 395 px of world, roughly 37%. At 1280x720 the panel starts at y≈388 (`S/03_720_battle.png`). The cause is that the selection panel stacks a job list, a row of small type chips and a second row of large type buttons showing the same counts. The panel edge jumps whenever the selection changes (compare `S/05` with `S/07`).
- Recommendation: Fix the desktop panel at about 150–170 units. Show a multi-selection as one wrap grid of unit portraits with counts (click to narrow, Ctrl-click to remove) and move the per-type job lines into a tooltip. Never let the panel resize.

**D3 — Ultrawide and 1440p: the selection panel just stretches, and the command card stays 6x2 with "More, page 1/2"**
- Impact: Med · Effort: M
- Evidence: `S/23_uw_selhall.png` and `S/27_uw_battle.png` show a selection panel about 1,900 px wide that is mostly empty. `S/06`-equivalent shots (`S/04_768_vills.png`, `S/41_drive_hover_tile.png`) show the settler build list paged behind "More" (H) while blank slots sit beside it. `ui/hud.gd:648-650` sets `_cmd_cap = 12`, 6 columns, 84x82 tiles.
- Recommendation: Cap the selection panel width (about 520 units) and centre the minimap/selection/command cluster, or anchor minimap left and command card right with the world visible between. When there is width, show all build options in a 3x5 or 2x8 grid with no paging.

**D4 — The minimap is small and wastes its own frame**
- Impact: Med · Effort: S–M
- Evidence: `ui/hud.gd:1630` gives it 172 units. The map is drawn as a rotated diamond inside the square, so about half the frame is black (`S/08_1080_town3.png`). It is the smallest of the three bottom blocks.
- Recommendation: On desktop use the full panel height (about 220 units or more) and scale the diamond to touch the frame edges. See also D12.

**D5 — The alert banner and the placement bar cover the action**
- Impact: Med · Effort: S
- Evidence: "Your army under attack / 21 attackers / GO" is about 840x110 px at the top-left, over the fight (`S/07_1080_battle.png`). The "Tap where to build [Build] [Cancel]" bar sits mid-screen over the Town Hall (`S/48_drive_placing.png`).
- Recommendation: On desktop make alerts a slim one-line strip under the top bar or beside the minimap, clickable, with "Space" shown as the jump key. See D11 for the placement bar.

**D6 — A window slightly taller than wide switches to the phone portrait layout**
- Impact: Low–Med · Effort: S
- Evidence: A 1000x1040 window reports `layout=portrait`, visible rect 1230x1280 (`S/drive2.log` line 49, `S/49_drive_win_1000x1040.png`). The README documents this as intended, but snapping a window to half of a 1080p/1440p monitor (960x1040, 1280x1400) triggers it.
- Recommendation: On desktop keep the desktop layout until the window is clearly tall (aspect below about 0.8), or add a narrow desktop variant. Also set a minimum window size; it is currently 64x64 (`S/drive.log` line 19).

**D7 — The camera can show large areas of flat beige void past the map edge**
- Impact: Low · Effort: S–M
- Evidence: `view/camera_rig.gd:135-137` clamps only the focus point to the map bounds. `S/46_drive_zoom_out_max.png` (zoom 60 at a corner) and `S/49_drive_win_1000x1040.png` show more than half the screen empty.
- Recommendation: Clamp so at most about 15% of the view is off-map, or draw a skirt/backdrop. Consider a lower maximum zoom-out on desktop; at 60, units are specks.

### Mouse

**D8 — No hover tooltips on command tiles or top-bar buttons**
- Impact: High · Effort: M
- Evidence: All 12 tiles have an empty `tooltip_text`; sound, menu and Ship buttons too (`S/drive.log` lines 25-26). Hovering a tile for two seconds shows nothing (`S/41_drive_hover_tile.png`). Right-clicking a tile does nothing (`S/drive2.log` line 45). The info card appears only after holding the left button about 0.55 s (`ui/hud.gd:866`, `S/52_drive_tile_hold_tip.png`), and it opens mid-screen, far from the tile.
- Recommendation: A styled hover tooltip anchored above the tile, shown after about 0.3 s, with name, hotkey, cost icons, build time, population, description and stats, plus the lock reason. Do the same for resource cells, Ship, idle, army and group buttons, and queue chips.
- Related, observed in the existing card: the House card repeats "+10 population." and "+10 population", and costs read "100 W" / "800 F" instead of icons (`main.gd:1711-1716`, `S/10_1080_ministers.png`). The card also hides itself after 6 s (`hud.gd:907`). The few tooltips that exist use Godot's default style and are low-contrast over the tiles (`S/42_drive_hover_util.png`).

**D9 — Holding the left button is a long-press: a slow click on the ground issues attack-move, and a hesitant drag never starts a box**
- Impact: High · Effort: S
- Evidence: `input/touch_input.gd:81-83` fires `long_pressed` after 0.55 s, and line 269 blocks the box once that has fired. Holding 0.75 s on the ground with 7 units selected produced an "Attack-move" order (`S/drive.log` line 29).
- Recommendation: Disable the mouse long-press. Attack-move becomes a key plus click (the tile already exists) and possibly Ctrl+right-click. Info moves to hover (D8) and the selection panel. Box-drag should start however long the button was held.

**D10 — No Shift or Ctrl selection modifiers**
- Impact: High · Effort: S–M
- Evidence: `main.gd:1273-1328` and `_on_box` (`main.gd:1450-1465`) always replace the selection; `tapped`/`box_finished` carry no modifier state. A Shift+box around a second unit left the selection at 1 (`S/drive2.log` line 35). Box-select also silently drops settlers when three or more soldiers make up at least half the box (`main.gd:1464`).
- Recommendation: Shift+click toggles a unit in the selection, Shift+box adds, Ctrl+click selects all of that type on screen (double-click does this already), Ctrl+double-click or Alt selects across the map. Add clicking a type portrait to narrow and Shift+click to remove a type.

**D11 — No command queueing and no repeat placement; placement keeps a phone confirm bar**
- Impact: Med · Effort: M
- Evidence: `_issue` (`main.gd:1346-1406`) ignores Shift. `_confirm_place` always ends with `_cancel_place()` (`main.gd:1976-1979`). The bar reads "Tap where to build [Build] [Cancel]" (`S/48_drive_placing.png`) although a left click places and a right click cancels. While placing, the letter keys still press tiles, so R switched the building being placed (`S/drive.log` line 52).
- Recommendation: Shift+right-click queues waypoints and tasks. Shift+left-click places and keeps the same building armed. On desktop replace the bar with a short hint ("Left-click to place · Shift for more · Right-click/Esc to cancel"). Colour the ghost red or green with the reason.

**D12 — Minimap: left click/drag moves the camera, right click does nothing**
- Impact: Med · Effort: S
- Evidence: `ui/minimap.gd:174-182` handles only the left button. A right-click with units selected gave no order (`S/drive.log` line 48). There is no hover feedback.
- Recommendation: Right-click issues the selection's move order there (attack-move with the modifier); attack pings should stay clickable.

**D13 — No cursor feedback or hover highlight in the world**
- Impact: Med · Effort: M
- Evidence: No `set_custom_mouse_cursor` or cursor-shape code exists in `ui/`, `view/` or `input/`. `_on_hover` only moves the building ghost (`main.gd:1340-1342`). The cursor shape stays 0 (`S/drive.log` line 54).
- Recommendation: Change the cursor by context using the existing `_intent()` verbs (attack over enemies, gather over resources, build/repair, rally, invalid). Outline the unit or building under the cursor and show a small name/HP tag.

**D14 — Smaller mouse items**
- Impact: Low · Effort: S each
- Evidence and recommendation:
  - The "Box select" toggle (first utility button) is pointless with a mouse, since drag always boxes (`hud.gd:1763`); hide it on desktop.
  - The edge-scroll band is 6 UI units, the cursor is not confined to the window, and pan speed is fixed (`touch_input.gd:101`, 109). Add "confine cursor" and "scroll speed" settings.
  - Wheel zoom uses 10% steps with no smoothing, and camera rotation is keys only (`touch_input.gd:250-254`). Consider smoothing and Alt+middle-drag or Q/E-style rotation.
  - Right-clicking one of your own units falls through to a plain move to that point (`main.gd:1368-1378`).

### Keyboard

What exists (`main.gd:679-722`, `touch_input.gd:86-93`, 127-131): Q W E R T Y / A S D F G H press tiles (letters shown), Shift+key trains a batch, 1–3 and Ctrl+1–3 groups (double-press jumps), Z or . idle settler, X army, C Pathfinder, V/Home Town Hall, B shipment, Space last alert, Delete cancel queue, arrows pan, PgUp/PgDn or [ ] rotate, Esc step-back, F11 fullscreen.

**D15 — Only three control groups, no add-to-group**
- Impact: High · Effort: S
- Evidence: `_groups` has three entries (`main.gd:76`); the key match covers only `KEY_1..KEY_3` (`main.gd:698`). Ctrl+4 does nothing (`S/drive.log` line 32). An empty group shows "Long-press 1 to save your selection as group 1" (`main.gd:1775`).
- Recommendation: Ctrl+0..9 to set, Shift+N to add, N to select, double-N to centre. Show group numbers on desktop only once assigned, and fix the toast to say "Ctrl+1".

**D16 — No pause key, no F-key shortcuts, no speed control**
- Impact: Med · Effort: S
- Evidence: P, Pause and F10 do nothing (`S/drive.log` lines 38-40). The game pauses only while the pause or settings dialog is open (`hud.gd:2147`).
- Recommendation: Pause/P toggles a pause with a visible "Paused" strip (single-player could allow orders while paused). F10 opens the menu. Consider F1 for a hotkey sheet and +/- for game speed if the sim supports it.

**D17 — Global hotkeys are shown only in default-styled tooltips; there is no key list or rebinding**
- Impact: Med · Effort: S for a list, L for rebinding
- Evidence: `hud.gd:672-676` puts the key in the utility buttons' tooltip only. B (Ship), Space, Delete, PgUp/PgDn and F11 appear nowhere in the game.
- Recommendation: Draw small key caps on the utility buttons and Ship, like the tiles. Add a "Controls" page listing every key, later with rebinding.

**D18 — Tile hotkeys are positional**
- Impact: Med · Effort: M
- Evidence: `hud.gd:1865-1869` assigns `TILE_KEYS[k]` by index, so the same building's key depends on what is unlocked and on the page. R is Market for settlers and Stone Halls on the Town Hall. A tile past the twelfth needs H ("More") first. Tile keys are also swallowed when Ctrl is held, with nothing bound there.
- Recommendation: Keeping the grid is a legitimate choice, but then give every action a fixed slot (locked ones greyed in place) so muscle memory holds, and remove paging on desktop (D3).

**D19 — Camera keys: arrows only**
- Impact: Low–Med · Effort: S
- Evidence: W held for 20 frames moves nothing (`S/drive.log` line 36); letters are tile keys by design.
- Recommendation: Fine as a default. Offer a "WASD camera" option that moves tile keys, or at least add Backspace/F5-style camera bookmarks and a "follow selection" key.

**D20 — Menus and dialogs have no keyboard navigation**
- Impact: Low–Med · Effort: M
- Evidence: Every button uses `FOCUS_NONE` (`front_end.gd:474`, `hud.gd:988-3232`); no key handling exists in `front_end.gd`. Esc closes dialogs, but Enter, Tab and arrows do nothing. Shipment cards and Minister choices have no number keys.
- Recommendation: Enter activates the primary button; 1–9 pick cards and ministers; Tab/arrows move focus.

### Dialogs & menus

**D21 — No way to quit to desktop**
- Impact: High · Effort: S
- Evidence: The only `get_tree().quit()` calls are the updater, the benchmark and the screenshot path. The title shows New Campaign / Decks / Settings (`S/11_1080_menu.png`); the pause menu shows Resume / Settings / Restart / Save & quit to menu / Resign (`S/44_drive_esc_pause.png`). In fullscreen the only exit is Alt+F4.
- Recommendation: Add "Quit" on the title screen and "Save & quit to desktop" in the pause menu, on PC only.

**D22 — New Campaign scrolls its right column while a third of the page is empty**
- Impact: Med · Effort: S–M
- Evidence: `S/12_1080_newgame.png` and `S/25_uw_newgame.png`: "Opponent" is cut off at the fold with a scrollbar, the difficulty description is half-clipped on ultrawide, and there is empty space under the two faction cards.
- Recommendation: On desktop lay it out in three columns (side · land and size · opponent), or let the panel use the full height, so nothing scrolls at 720p or above.

**D23 — Dialogs are phone-sized and scroll when the screen has room**
- Impact: Med · Effort: M
- Evidence: Settings is a narrow card showing about 8 of roughly 25 rows (`S/15_1080_settings.png`, `S/22_1440_settings.png`). Capital Shipment cuts its fourth row (`S/09_1080_cards.png`). The deck builder shows 3.5 rows with unused space under its buttons (`S/16_1080_deck.png`). Pause and title buttons are up to 1,200x115 px at 1080p (`S/11`, `S/44`).
- Recommendation: After D1 most of this shrinks. In addition, give Settings tabs or two columns on desktop, size cards to their content up to about 90% of the height, and use normal PC button sizes.

**D24 — Touch wording on desktop**
- Impact: Med · Effort: S
- Evidence, all visible in the desktop layout:
  - "Tap the map to set a rally point" (`S/05_1080_selhall.png`)
  - "Attack-move / then tap" (`main.gd:2440`, `S/07`)
  - "Tap where to build", "Tap where the wall starts/ends" (`main.gd:1480`, 1956, 2059-2061)
  - "Tap where to attack-move", "Tap enemies near your Pathfinder…" (`main.gd:1597`, 1569)
  - "Tapping it sends your N selected…" (`main.gd:1665`)
  - "Tip: long-press the ground" (`main.gd:1762`)
  - the first-match coach steps (`main.gd:2205-2208`)
  - "tap to cancel" on queue chips (`hud.gd:1419-1423`)
  - "tap cards to add or remove them" (`hud.gd:2788`, `S/16`)
  - "UNDER ATTACK! (tap)" (`hud.gd:1203`)
- Recommendation: Route these through one helper that swaps the verbs ("Click", "Right-click the map to set a rally point", "Ctrl+1"). The coach needs a desktop script that teaches right-click and box-select.

**D25 — Settings shows phone-only rows on PC**
- Impact: Low · Effort: S
- Evidence: `hud.gd:2688-2695` lists "Vibration", "Tap on ground", "Left-handed" and "Touch size check" regardless of platform.
- Recommendation: Hide them on desktop and use the space for the PC rows in D27 and D14.

### Windowing

**D26 — "Interface size" cannot go below 0.85**
- Impact: High, together with D1 · Effort: S
- Evidence: `hud.gd:2664-2667` offers S/Auto/L/XL = 0.85/1.0/1.15/1.3. `--uiscale=0.75` works well (`S/30_1080_uiscale075.png`).
- Recommendation: On desktop offer about 60–130% in 10% steps (a slider or more segments), applied live.

**D27 — No window or display settings; fullscreen is F11 only and not remembered**
- Impact: Med · Effort: S–M
- Evidence: `main.gd:684-686` is the only window-mode code. `game_config.gd` has no window state. `project.godot` starts a 1280x720 window with no mode set. The frame cap defaults to 60 with no VSync row. F11 itself does switch mode (`S/drive.log` line 56, mode 3).
- Recommendation: Add Settings → Display rows for Windowed / Borderless / Fullscreen and VSync. Remember mode and window size/position. Add Alt+Enter. Start maximised or borderless on first run. Default the frame cap to the monitor refresh rate on PC.

**D28 — High-DPI not verified**
- Impact: unknown · Effort: S to check
- Evidence: Could not be tested under Xvfb. On desktop the UI scale ignores DPI (`auto_ui_scale` returns 1.0), which is fine because the canvas scales with window pixels; whether the Windows export is DPI-aware was not checked.
- Recommendation: Verify on a 150%/200% Windows display that the window is not bitmap-scaled by the OS.

### Polish

**D29 — Tile labels truncate while space is free**
- Impact: Low · Effort: S
- Evidence: "Sturdy Sett…" and "Trading Lod…" (`S/05`, `S/41`).
- Recommendation: Two-line labels or wider tiles on desktop.

**D30 — "0 on it" under each resource is cryptic**
- Impact: Low · Effort: S
- Evidence: `S/01_1080_start.png`. The click popover is good (`S/19_1080_respop.png`) but is click-only.
- Recommendation: Show a settler icon plus the count, with a hover tooltip giving the rate. Population over the cap is red with no explanation.

**D31 — Mixed visual language in the bottom panel**
- Impact: Low · Effort: M
- Evidence: Large empty dark slots for unused tiles, round utility buttons under square tiles, and a big red X deselect button in the middle of the selection panel (Esc does this already) (`S/01`, `S/05`).
- Recommendation: Remove or shrink the deselect button on desktop, hide empty slots or draw them subtler, and align the utility row with the grid.

**D32 — "Nothing selected" takes a full panel**
- Impact: Low · Effort: S
- Evidence: `S/01_1080_start.png`.
- Recommendation: Use it for something useful on desktop: idle count, army count, game clock (currently only in the pause menu), score or objectives.

**What already works well (observed):** left-click select and right-click move ("Move" intent badge shown, `S/drive.log` line 27); drag-box (`S/43_drive_boxdrag.png`); double-click selects all 6 settlers; group double-tap centres; V selects the Town Hall and jumps home; Esc step-back order; wheel zoom anchored at the cursor (limits 6–60); minimap click-drag; edge scrolling; right-click cancels placement; action badges and markers on orders; hotkey letters on tiles; Shift+key batch training; the resource popover with "Send idle Settlers to food"; the Minister and Victory cards read cleanly.

### Bugs

**B1 — Script error when holding the left button (or long-pressing) on the Town Hall; no info card appears**
- Impact: Med · Effort: S
- Repro: Start a match, press and hold the left button on your Town Hall for about 0.6 s.
- Evidence: `SCRIPT ERROR: Invalid access of index '99' on a base object of type 'Array[String]' at _building_tip (res://view/main.gd:1718)` (`S/drive2.log` lines 37-43). The Town Hall has `"age": 99` (`data/defs.gd:416`), as does the native settlement (line 461), and `Defs.AGE_NAMES[d["age"]]` is indexed whenever `age > 1`.
- Recommendation: Guard with `age < AGE_NAMES.size()`. This affects touch as well.

**B2 — The camera still pans under dialogs and while paused**
- Impact: Low–Med · Effort: S
- Repro: Press Esc for the pause menu, then hold an arrow key or rest the mouse at a screen edge.
- Evidence: Camera moved 33 units on Left with "Paused" open (`S/drive.log` line 42) and 16 units by edge scroll (`S/drive2.log` line 48). `touch_input.gd:_process` (lines 84-109) does not check `hud.dialog_open()` or the front end. By the same code path the title screen and New Campaign should drift too; that was not run.
- Recommendation: Skip keyboard and edge panning while a dialog or the front end is open, and while the cursor is over a scrolling dialog.

**B3 — While placing a building, letter keys switch to another building**
- Impact: Low · Effort: S
- Repro: Select settlers, press Q (House), then press R.
- Evidence: `placing` changed from 1 to 12 (`S/drive.log` lines 49-52).
- Recommendation: Arguably intended, but it blocks any future "R to rotate" and causes surprises; decide deliberately.

**B4 — The info card disappears after 6 s**
- Impact: Low · Effort: S
- Evidence: `hud.gd:907` sets `_tip_t = 6.0`; `--dialog=tip` shows no card by the time of the screenshot (`S/17_1080_tip.png`).
- Recommendation: On desktop keep it until the mouse moves away or clicks.

**Not verified:** Shift+click during placement and plain single clicks were tested by injected events on a slow software renderer, where frames ran longer than the 0.55 s long-press threshold. Those results (`S/drive.log` lines 21-23 and 50) are harness artefacts and are not reported as bugs; the related findings rest on the code. Real-GPU frame pacing, audio, Windows-specific windowing and DPI were not tested.

**Side effect to flag:** while restarting my own screenshot batch I ran a broad `pkill -f godot`. Another session was rendering 720x1560 touch-layout screenshots on the same machine at the time and may have lost in-flight runs; they may need re-running.

## 4. Screenshots

All in `S/`.

| File | What it shows |
|---|---|
| `01_1080_start.png` | 1080p, nothing selected: baseline HUD proportions |
| `02_720_selhall.png` | 1280x720, Town Hall selected |
| `03_720_battle.png` | 1280x720 battle, army selected: panel starts at 54% of the height |
| `04_768_vills.png` | 1366x768, settlers selected: build grid with "More page 1/2" |
| `05_1080_selhall.png` | 1080p Town Hall: "Tap the map…", truncated tile labels |
| `07_1080_battle.png` | 1080p battle: bottom panel about 55% of the screen, large alert banner |
| `08_1080_town3.png` | 1080p Age III town, settlers selected, minimap with content |
| `09_1080_cards.png` | Capital Shipment card, scrolling |
| `10_1080_ministers.png` | Age-up Minister choice |
| `11_1080_menu.png` | Title screen: no Quit |
| `12_1080_newgame.png` | New Campaign: right column scrolls, left half empty |
| `13_1080_pause.png` | Pause menu (same as 44) |
| `14_1080_victory.png` | Victory card |
| `15_1080_settings.png` | Settings: narrow scrolling card |
| `16_1080_deck.png` | Deck builder: "tap cards", scrolls |
| `17_1080_tip.png` | `--dialog=tip`: the card had already auto-hidden |
| `18_1080_attack.png` | Attack alert state (captured, not viewed in detail) |
| `19_1080_respop.png` | Resource popover |
| `20_1440_selhall.png` | 2560x1440: identical layout at x2 |
| `22_1440_settings.png` | 1440p Settings |
| `23_uw_selhall.png` | 3440x1440: stretched selection panel |
| `24_uw_menu.png` | Ultrawide title |
| `25_uw_newgame.png` | Ultrawide New Campaign: still scrolls |
| `26_uw_cards.png` | Ultrawide shipment card (captured, not viewed in detail) |
| `27_uw_battle.png` | Ultrawide battle |
| `28_4x3_vills.png` | 1024x768 (4:3): best proportions, smallest text |
| `30_1080_uiscale075.png` | 1080p with `--uiscale=0.75`: the suggested desktop density |
| `32_1080_updates.png` | Settings scrolled to Updates (captured, not viewed in detail) |
| `40_drive_vills_selected.png` | Driver: settlers selected |
| `41_drive_hover_tile.png` | Mouse resting on the House tile for 2 s: no tooltip |
| `42_drive_hover_util.png` | Default-style tooltip "Next idle Settler (Z)" |
| `43_drive_boxdrag.png` | Drag-box in progress |
| `44_drive_esc_pause.png` | Esc → pause menu |
| `45_drive_zoom_in_max.png` | Wheel zoom-in limit |
| `46_drive_zoom_out_max.png` | Wheel zoom-out limit at a map corner: void |
| `47_drive_after_Q.png` | After Q with settlers: House placement |
| `48_drive_placing.png` | Placement ghost with the "Tap where to build / Build / Cancel" bar |
| `49_drive_win_1000x1040.png` | 1000x1040 window: phone portrait layout |
| `50_drive_win_800x600.png` | Invalid: the window did not resize in that run |
| `51_drive_hold_tip.png` | After holding on the Town Hall: no card (bug B1) |
| `52_drive_tile_hold_tip.png` | Info card after holding the left button on a tile |

Logs: `S/drive.log`, `S/drive2.log`. Scripts: `S/drive.gd`, `S/drive2.gd`, `S/shot.sh`.
