extends SceneTree
## Drives the real game scene through taps and buttons, headless:
##   godot --headless --path game -s res://tests/ui_flow_test.gd
## Checks that picking, context commands and HUD actions reach the sim.

var _fail := 0
var _main: Node


func _init() -> void:
	GameConfig.skip_menu = true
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
	return m.rig.cam.unproject_position(Vector3(m.world.e_x[id] / 1000.0, h, m.world.e_y[id] / 1000.0))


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
	var berry := -1
	for n in w.node_ids:
		if w.e_type[n] == Defs.N_BERRY and w.e_x[n] < 72000:
			berry = n
			break
	m.rig.focus_on(Vector3(w.e_x[berry] / 1000.0, 0, w.e_y[berry] / 1000.0))
	await _frames(1)
	var hit: Dictionary = m._pick(_screen_of(berry))
	check(hit["kind"] == "node" and hit["id"] == berry, "picking finds the berry bush (%s)" % hit["kind"])
	m._on_tap(_screen_of(berry), false)
	await _ticks(3)
	var gathering := 0
	for v in vills:
		if w.e_task[v] == SimWorld.TK_GATHER:
			gathering += 1
	check(gathering == vills.size(), "tapping berries sets settlers gathering (%d)" % gathering)
	# Select the Town Hall and train a settler with the command card.
	var hall := w._first_hall(0)
	m._focus_home()
	await _frames(1)
	m._on_tap(_screen_of(hall), false)
	check(m.selected.has(hall), "tap selects the Town Hall")
	m._on_command_button("train", Defs.U_VILLAGER)
	await _ticks(2)
	check((w.queues[hall] as Array).size() == 1, "Settler queued from the command card")
	# Place a House with a settler.
	m._select([vills[1]])
	m._on_command_button("build", Defs.B_HOUSE)
	check(m.placing == Defs.B_HOUSE, "placement mode starts")
	var spot := Vector3(w.e_x[hall] / 1000.0 - 7.0, 0, w.e_y[hall] / 1000.0 + 6.0)
	m._set_place_tile(spot)
	m._confirm_place()
	await _ticks(3)
	check(w.count_buildings(0, Defs.B_HOUSE) == 1, "House foundation placed")
	check(w.e_task[vills[1]] == SimWorld.TK_BUILD, "settler is building")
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
		if w.e_type[sid] != Defs.SOCKET_RAIL and w.e_x[sid] < 72000:
			sock = sid
	w.players[0].res[1] = 1000 * Fx.ONE
	m._issue({"kind": "socket", "id": sock, "point": Vector3(w.e_x[sock] / 1000.0, 0, w.e_y[sock] / 1000.0)})
	await _ticks(3)
	check(w.e_target[sock] >= 0 and w.e_task[hero] == SimWorld.TK_BUILD, "Pathfinder starts a Trading Lodge on the socket")
	print("\nUI flow: %s" % ("all passed" if _fail == 0 else "%d failed" % _fail))
	quit(1 if _fail > 0 else 0)
