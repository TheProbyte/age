extends SceneTree
## Drives the real game scene through taps and buttons, headless:
##   godot --headless --path game -s res://tests/ui_flow_test.gd
## Checks that picking, context commands and HUD actions reach the sim.

var _fail := 0
var _main: Node


func _init() -> void:
	GameConfig.skip_menu = true
	GameConfig.map_seed = 4242 # deterministic layout for screen-space picks
	var scene: PackedScene = load("res://main.tscn")
	_main = scene.instantiate()
	root.add_child(_main)
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", label])
	if not cond:
		_fail += 1


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _ticks(n: int) -> void:
	var m = _main
	for _i in n:
		m._sim_step()
	await process_frame


func _screen_of(id: int) -> Vector2:
	var m = _main
	var h := 0.5
	if m.world.e_kind[id] != Defs.K_UNIT:
		h = 0.0
	return m.rig.cam.unproject_position(Ground.pos(m.world.e_x[id] / 1000.0, m.world.e_y[id] / 1000.0, h))


func _run() -> void:
	await _frames(3)
	var m = _main
	var w: SimWorld = m.world
	m.running = true
	print("UI flow")
	# Tap a settler.
	var vills: Array[int] = []
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == 0 and w.e_type[i] == Defs.U_VILLAGER:
			vills.append(i)
	m._on_tap(_screen_of(vills[0]), false)
	check(m.selected.has(vills[0]) and m.selected.size() == 1, "tap selects a settler")
	# Double-tap selects all settlers on screen.
	m._on_double_tap(_screen_of(vills[0]))
	check(m.selected.size() == vills.size(), "double-tap selects all %d settlers" % vills.size())
	# Tap berries -> gather.
	# The berry bush nearest the base (always explored).
	var berry := -1
	var bd := 1 << 60
	var home := w._first_hall(0)
	for n in w.node_ids:
		if w.e_type[n] == Defs.N_BERRY:
			var dx := w.e_x[n] - w.e_x[home]
			var dy := w.e_y[n] - w.e_y[home]
			if dx * dx + dy * dy < bd:
				bd = dx * dx + dy * dy
				berry = n
	m.rig.focus_on(Ground.pos(w.e_x[berry] / 1000.0, w.e_y[berry] / 1000.0))
	await _frames(1)
	var hit: Dictionary = m._pick(_screen_of(berry))
	check(hit["kind"] == "node" and hit["id"] == berry, "picking finds the berry bush (%s)" % hit["kind"])
	var it: Dictionary = m._intent(hit)
	check(it.get("verb", "") == "Pick berries", "intent predicts 'Pick berries' (%s)" % it.get("verb", ""))
	m._on_tap(_screen_of(berry), false)
	check(m._badge.visible and m._badge.verb == "Pick berries", "tapping berries shows the action badge")
	await _ticks(3)
	check(m._task_text(vills[0]) == "Picking berries", "selection text names the job (%s)" % m._task_text(vills[0]))
	check(m._jobs_summary(vills).begins_with("%d Settlers → Picking berries" % vills.size()), "group summary: %s" % m._jobs_summary(vills).split("\n")[0])
	var gathering := 0
	for v in vills:
		if w.e_task[v] == SimWorld.TK_GATHER:
			gathering += 1
	check(gathering == vills.size(), "tapping berries sets settlers gathering (%d)" % gathering)
	check(m.selected.is_empty(), "Settlers let go of the selection after getting a job")
	# Tapping open ground with busy Settlers selected deselects; they keep working.
	m._select(vills)
	var gpos := Vector2.ZERO
	for k in 40:
		var cand: Vector2 = m.rig.cam.unproject_position(Ground.pos(w.e_x[vills[0]] / 1000.0 + 3.0 + k * 0.3, w.e_y[vills[0]] / 1000.0 - 3.0))
		if m._pick(cand)["kind"] == "ground":
			gpos = cand
			break
	m._on_tap(gpos, false)
	await _ticks(2)
	var still := 0
	for v in vills:
		if w.e_task[v] == SimWorld.TK_GATHER:
			still += 1
	check(m.selected.is_empty() and still == vills.size(), "tapping ground deselects busy Settlers without moving them")
	# Select the Town Hall and train a settler with the command card.
	var hall := w._first_hall(0)
	m._focus_home()
	await _frames(1)
	m._on_tap(_screen_of(hall), false)
	check(m.selected.has(hall), "tap selects the Town Hall")
	m._on_command_button("train", Defs.U_VILLAGER)
	await _ticks(2)
	check((w.queues[hall] as Array).size() == 1, "Settler queued from the command card")
	# Each Settler tap trains a group of three.
	var hq0: Array = w.queues[hall]
	check(Defs.q_count(hq0[0]) == 3, "a Settler tap queues 3 Settlers")
	w.queues[hall] = []
	w.e_prog[hall] = 0
	# Place a House with a settler.
	m._select([vills[1]])
	m._on_command_button("build", Defs.B_HOUSE)
	check(m.placing == Defs.B_HOUSE, "placement mode starts")
	var spot := Ground.pos(w.e_x[hall] / 1000.0 - 7.0, w.e_y[hall] / 1000.0 + 6.0)
	m._set_place_tile(spot)
	m._confirm_place()
	await _ticks(3)
	check(w.count_buildings(0, Defs.B_HOUSE) == 1, "House foundation placed")
	check(w.e_task[vills[1]] == SimWorld.TK_BUILD, "settler is building")
	# Lay a wall: tap the start, tap the end, Build. Then gate a stretch.
	m._select([vills[5]])
	w.players[0].res[1] = 1000 * Fx.ONE
	m._on_command_button("build", Defs.B_WALL)
	var ws := Ground.pos(w.e_x[hall] / 1000.0 + 6.0, w.e_y[hall] / 1000.0 - 6.0)
	m._set_place_tile(ws)
	m._confirm_place()
	m._set_place_tile(ws + Vector3(6.0, 0, 0))
	check(m._wall_tiles.size() == 7, "the wall preview follows the end tap (%d tiles)" % m._wall_tiles.size())
	var wall_before := w.wall_tiles.size()
	m._confirm_place()
	await _ticks(3)
	check(w.wall_tiles.size() - wall_before >= 6 and m.placing < 0, "the wall is laid (%d pieces)" % (w.wall_tiles.size() - wall_before))
	check(SimWorld.F_POST & w.e_flags[w.wall_tiles[w.map.idx(int(floor(ws.x)), int(floor(ws.z)))]] != 0, "the wall starts with a post")
	var mid_tile: int = w.wall_tiles.get(w.map.idx(int(floor(ws.x)) + 2, int(floor(ws.z))), -1)
	for id in w.wall_segment(mid_tile):
		w.e_state[id] = SimWorld.BS_ACTIVE
		w.e_hp[id] = w.e_maxhp[id]
	m._select([])
	m._focus_home()
	m.rig.focus_on(Ground.pos(w.e_x[mid_tile] / 1000.0, w.e_y[mid_tile] / 1000.0))
	await _frames(1)
	m._on_tap(_screen_of(mid_tile), true)
	check(m.selected.size() == 3 and m.selected.has(mid_tile), "tapping a wall selects the stretch between posts (%d)" % m.selected.size())
	m._refresh_selection_ui()
	var has_gate := false
	for c: Dictionary in m.hud._cmd_last:
		has_gate = has_gate or c["action"] == "gate"
	check(has_gate, "the wall card offers Make Gate")
	m._on_command_button("gate", 1)
	await _ticks(2)
	check(w.e_flags[mid_tile] & SimWorld.F_GATE != 0, "Make Gate turns the stretch into a gate")
	m._select([])
	# Ship a card once renown is available.
	w.players[0].renown = w.players[0].ship_cost()
	m._on_util("ship")
	check(m.hud.dialog_open(), "Ship opens the card dialog")
	m.hud.close_dialog()
	m.hud.card_chosen.emit(2)
	await _ticks(Defs.SHIP_DELAY + 3)
	check(w.players[0].ships_sent == 1, "card shipped")
	# Hero button selects the Pathfinder; tapping a socket with it builds there.
	m._on_util("hero")
	var hero := w.players[0].hero
	check(m.selected.has(hero), "hero button selects the Pathfinder")
	var sock := -1
	for sid in w.socket_ids:
		if w.socket_kind(sid) == "native" and w.e_x[sid] < 72000:
			sock = sid
	w.players[0].res[1] = 1000 * Fx.ONE
	m._issue({"kind": "socket", "id": sock, "point": Ground.pos(w.e_x[sock] / 1000.0, w.e_y[sock] / 1000.0)})
	await _ticks(3)
	check(w.e_target[sock] >= 0 and w.e_task[hero] == SimWorld.TK_BUILD, "Pathfinder starts a Trading Lodge on the socket")
	# Control groups: assign then recall.
	m._select([vills[2], vills[3]])
	m._on_group_assign(0)
	m._select([])
	m._on_group(0)
	check(m.selected.size() == 2 and m.selected.has(vills[2]), "control group 1 saves and recalls")
	# PC hotkeys: Ctrl+2 saves a group, 2 recalls it.
	m._select([vills[4]])
	var ke := InputEventKey.new()
	ke.pressed = true
	ke.keycode = KEY_2
	ke.ctrl_pressed = true
	m._unhandled_input(ke)
	m._select([])
	var ke2 := InputEventKey.new()
	ke2.pressed = true
	ke2.keycode = KEY_2
	m._unhandled_input(ke2)
	check(m.selected.size() == 1 and m.selected.has(vills[4]), "Ctrl+2 / 2 hotkeys save and recall a group")
	# Touch layouts: one Groups button pops up 1/2/3; picking one recalls it.
	if m.hud.layout != "desktop":
		m._select([])
		m.hud._groups_btn.pressed.emit()
		check(m.hud._groups_pop.visible and m.hud._groups_row.get_child_count() == 3, "Groups button pops up groups 1-3")
		m.hud._group_btns[1].pressed.emit()
		check(not m.hud._groups_pop.visible and m.selected.has(vills[4]), "picking a group recalls it and closes the pop-up")
		check(m.hud._util_btns[1].custom_minimum_size.x >= 72.0, "touch bar buttons are large (%d)" % m.hud._util_btns[1].custom_minimum_size.x)
	# Formation button on an army card cycles Line -> Column -> Loose.
	var sol := w.add_unit(0, Defs.U_FUSILIER, w.e_x[vills[0]] + 1500, w.e_y[vills[0]])
	m._select([sol])
	m._refresh_selection_ui()
	var has_form := false
	for c: Dictionary in m.hud._cmd_last:
		has_form = has_form or c["action"] == "formation"
	check(has_form, "army card offers Formation")
	var f0: int = w.players[0].formation
	m._on_command_button("formation", 0)
	await _ticks(2)
	check(w.players[0].formation == (f0 + 1) % 3, "Formation switches to %s" % m.FORMATION_NAMES[w.players[0].formation])
	m._select([])
	# Deselect: the X button and the Android back button clear the selection.
	m._select([vills[4]])
	m._on_util("deselect")
	check(m.selected.is_empty(), "deselect button clears the selection")
	m._select([vills[4]])
	m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(m.selected.is_empty() and not m.hud.dialog_open(), "back button deselects first")
	m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(m.hud.dialog_open(), "back again opens the pause menu")
	m._notification(Node.NOTIFICATION_WM_GO_BACK_REQUEST)
	check(not m.hud.dialog_open(), "back closes the pause menu")
	# Quick volume popup.
	m.hud.toggle_volume_popup()
	check(m.hud._vol_pop != null and m.hud._vol_pop.visible, "sound button opens the volume popup")
	m.hud.close_popups()
	# Desktop tile hotkeys: Q is the first command tile (House for Settlers).
	m._select([vills[4]])
	m._refresh_selection_ui()
	var kq := InputEventKey.new()
	kq.pressed = true
	kq.keycode = KEY_Q
	m._unhandled_input(kq)
	check(m.placing == Defs.BUILDINGS.find(Defs.BUILDINGS[Defs.BUILD_MENU[0]]) or m.placing == Defs.BUILD_MENU[0], "Q hotkey presses the first command tile")
	m._cancel_place()
	m._select([])
	# Long-press a unit shows its info card.
	m._focus_home()
	await _frames(1)
	m._on_long_press(_screen_of(vills[2]))
	await _frames(2)
	check(m.hud._tip != null and m.hud._tip.visible, "long-press shows the unit tooltip")
	m.hud.hide_tip()
	# Market: build one instantly, then research and trade from its command card.
	var mk := w.add_building(0, Defs.B_MARKET, w.e_tx[hall] - 9, w.e_ty[hall] - 8, true)
	for r in 3:
		w.players[0].res[r] = 2000 * Fx.ONE
	m._select([mk])
	m._refresh_selection_ui()
	var has_tech := false
	var has_trade := false
	for c in m.hud._cmd_last:
		has_tech = has_tech or c["action"] == "research"
		has_trade = has_trade or c["action"] == "buy"
	check(has_tech and has_trade, "Market card offers techs and trades")
	var gold0: int = w.players[0].res[Defs.R_GOLD]
	var price0: int = w.players[0].prices[0]
	m._on_command_button("buy", 0)
	await _ticks(2)
	# Gold paid and the price went up (food itself also moves with gathering).
	check(w.players[0].res[Defs.R_GOLD] == gold0 - price0 * Fx.ONE and w.players[0].prices[0] > price0, "buying food at the Market")
	m._on_command_button("research", Defs.TECHS.find(Defs.TECHS.filter(func(t: Dictionary) -> bool: return t["at"] == Defs.B_MARKET and t["age"] == 1)[0]))
	await _ticks(2)
	check((w.queues[mk] as Array).size() == 1 and int(w.queues[mk][0]) >= Defs.TECH_BASE, "research queued at the Market")
	m._refresh_selection_ui()
	check(m.hud._queue_row.visible and m.hud._queue_row.get_child_count() >= 1, "queue strip shows the research")
	(m.hud._queue_row.get_child(0) as BaseButton).pressed.emit()
	await _ticks(2)
	check((w.queues[mk] as Array).is_empty(), "cancelling the research from the queue strip")
	# A mixed group shows a chip per type; tapping one keeps only that type.
	var mixed: Array = []
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_owner[i] == 0 and w.e_kind[i] == Defs.K_UNIT:
			mixed.append(i)
	var kinds := {}
	for i in mixed:
		kinds[w.e_type[i]] = true
	if kinds.size() > 1:
		m._select(mixed)
		m._refresh_selection_ui()
		check(m.hud._chips_flow.visible and m.hud._chips_flow.get_child_count() == mini(kinds.size(), 6), "a chip per unit type")
		var first_type: int = w.e_type[mixed[0]]
		m._on_command_button("keep_type", first_type)
		var only := true
		for id in m.selected:
			only = only and w.e_type[id] == first_type
		check(only and not m.selected.is_empty(), "tapping a type chip keeps only that type")
	m._update_econ()
	check(m.hud._res_subs[0].text.ends_with("on it"), "resources show how many Settlers are on them")
	# Town bell from the Town Hall card.
	m._select([hall])
	m._on_command_button("bell", 0)
	await _ticks(3)
	check(w.garrison.has(hall), "Town Bell rings from the command card")
	m._on_command_button("unbell", 0)
	await _ticks(3)
	# Reaching a new Age rebuilds the town grander; damage scorches walls.
	var hall_node: Node3D = m.structure_view._nodes[hall]
	var hall_body := hall_node.get_node("Body") as MeshInstance3D
	var old_mesh := hall_body.mesh
	var age0: int = w.players[0].age
	w.players[0].age = 3 if age0 < 3 else 2
	await _frames(20)
	check(hall_body.mesh != old_mesh and int(hall_body.get_meta("age")) == w.players[0].age, "a new Age rebuilds the Town Hall")
	check((hall_body.mesh.get_meta("smoke", []) as Array).size() > 0 and m.structure_view.chimneys(hall).size() > 0, "the Town Hall model has a smoking chimney")
	w.players[0].age = age0
	await _frames(20)
	var hp0: int = w.e_hp[hall]
	w.e_hp[hall] = w.e_maxhp[hall] / 5
	await _frames(3)
	check(float(hall_body.get_meta("scorch", 0.0)) > 0.5, "a badly damaged building is scorched")
	w.e_hp[hall] = hp0
	await _frames(3)
	check(float(hall_body.get_meta("scorch", 1.0)) == 0.0, "repairs clear the scorch")
	# Weather dims the sun and raises the wind; low graphics turns it off.
	var atm: Atmosphere = m.atmosphere
	var e0 := float(atm._base["energy"])
	atm.force(1.0, Atmosphere.START)
	check(m._sun.light_energy < e0 * 0.9 and MapView.wind_now > 0.6, "a shower dims the sun and the wind gets up")
	m._set_quality(0)
	check(not atm.visible and is_equal_approx(m._sun.light_energy, e0), "low graphics turns the weather off")
	m._set_quality(GameConfig.quality)
	atm.force(0.0, Atmosphere.START)
	# Pause menu pauses the sim; settings open from it.
	var t0: int = w.tick
	m.hud.show_pause_menu()
	await _frames(5)
	check(w.tick == t0, "pause menu pauses the match")
	m.hud.show_settings(false)
	check(m.hud.dialog_open() and m.hud.game_paused(), "settings dialog opens paused")
	m.hud.close_dialog()
	# Dragging the pause sheet down resumes (touch layouts use sheets).
	if not m.hud._desktop:
		m.hud.show_pause_menu()
		await _frames(3)
		var sheet: Control = m.hud._sheet_slide.get_child(0)
		var press := InputEventMouseButton.new()
		press.button_index = MOUSE_BUTTON_LEFT
		press.pressed = true
		press.global_position = Vector2(300, 600)
		m.hud._sheet_drag(press, m.hud._sheet_slide, sheet)
		var drag := InputEventMouseMotion.new()
		drag.button_mask = MOUSE_BUTTON_MASK_LEFT
		drag.global_position = Vector2(300, 600 + sheet.size.y * 0.6)
		m.hud._sheet_drag(drag, m.hud._sheet_slide, sheet)
		var rel := press.duplicate()
		rel.pressed = false
		rel.global_position = drag.global_position
		m.hud._sheet_drag(rel, m.hud._sheet_slide, sheet)
		await _frames(30)
		check(not m.hud.dialog_open() and not m.hud.game_paused(), "dragging the pause sheet down resumes")
	# The end screen and the war-table front end.
	m.hud.show_game_over(true, {"time": "1:00", "kills": 3, "losses": 1, "gathered": 1200, "enemy": "Kossar Hosts"})
	check(m.hud.dialog_open(), "the end screen opens")
	m.hud.close_dialog()
	m.hud.show_start_menu(0)
	await _frames(2)
	check(m.hud.front_end_open() and m.hud.is_over_ui(Vector2(10, 10)), "the title screen covers the HUD")
	m.hud.show_settings(true)
	check(m.hud.dialog_open() and m.hud.front_end_open(), "settings open over the title screen")
	m.hud.show_start_menu(0, "new")
	check(not m.hud.dialog_open() and m.hud._front.page == "new", "back from settings keeps the title screen")
	var began := [false]
	m.hud.start_game.connect(func(_d: int, _f: int) -> void: began[0] = true, CONNECT_ONE_SHOT)
	m.hud.start_game.disconnect(m._start)
	m.hud._front.begin.emit(1, GameConfig.faction)
	await _frames(2)
	check(began[0] and not m.hud.front_end_open(), "Begin Campaign starts the match and leaves the table")
	m.hud.start_game.connect(m._start)
	check(AudioManager.inst != null and AudioManager.inst._music.size() == 6, "all six music pieces load")
	# Autosave round-trips through the scene's own save path.
	var data: Dictionary = SaveGame.capture(w, [m.ai])
	var r: Dictionary = SaveGame.restore(bytes_to_var(var_to_bytes(data)))
	check((r["world"] as SimWorld).state_hash() == w.state_hash(), "autosave restores the same state")
	print("\nUI flow: %s" % ("all passed" if _fail == 0 else "%d failed" % _fail))
	quit(1 if _fail > 0 else 0)
