extends SceneTree
## Headless test runner:
##   godot --headless --path game -s res://tests/run_tests.gd
## The exit code is non-zero if any test fails. Pass `-- --quick` to skip the
## long AI-vs-AI match.

const MAP_W := 144
const MAP_H := 144

var _failures := 0
var _passes := 0
var _quick := false


func _init() -> void:
	_quick = OS.get_cmdline_user_args().has("--quick")
	var t0 := Time.get_ticks_msec()
	_test_fx()
	_test_rng()
	_test_map()
	_test_flow_field()
	_test_astar()
	_test_movement_arrives()
	_test_gather()
	_test_build_and_train()
	_test_age_and_cards()
	_test_counters()
	_test_town_hall_rule()
	_test_everyday()
	_test_frontier()
	_test_kossar()
	_test_systems()
	_test_hunting()
	_test_walls()
	_test_work_spots()
	_test_formations()
	_test_map_types()
	_test_ground()
	_test_wildlife()
	_test_save_load()
	_test_determinism()
	if not _quick:
		_test_ai_match()
		_test_ai_finishes()
	print("\n%d passed, %d failed (%d ms)" % [_passes, _failures, Time.get_ticks_msec() - t0])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("  ok   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _world(seed_value: int = 7, factions: Array = []) -> SimWorld:
	var m := SimMap.generate(MAP_W, MAP_H, seed_value)
	var w := SimWorld.new(m, seed_value * 31 + 1)
	w.setup_skirmish(2, factions)
	return w


func _run(w: SimWorld, ticks: int, ais: Array = []) -> void:
	for _t in ticks:
		for ai in ais:
			(ai as SkirmishAI).think(w)
		w.step()


func _units_of(w: SimWorld, p: int, type: int) -> Array[int]:
	var out: Array[int] = []
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == p and w.e_type[i] == type:
			out.append(i)
	return out


# --- Core math ------------------------------------------------------------------

func _test_fx() -> void:
	print("Fx")
	var ok := true
	for n in [0, 1, 2, 3, 4, 15, 16, 17, 999999, 1000000, 25600000000, 2147483647]:
		var r := Fx.isqrt(n)
		if r * r > n or (r + 1) * (r + 1) <= n:
			ok = false
	check(ok, "isqrt exact floor")
	check(Fx.length(3000, 4000) == 5000, "length 3-4-5")
	check(Fx.hash_mix(0, -1) == Fx.hash_mix(0, 0xFFFFFFFF), "hash masks negatives")
	check(Defs.mult_vs(Defs.UNITS[Defs.U_FUSILIER]["mult"], Defs.UNITS[Defs.U_CUIRASSIER]["tags"]) == 250,
		"Fusilier x2.5 vs Cuirassier")
	check(Defs.mult_vs(Defs.UNITS[Defs.U_CHASSEUR]["mult"], Defs.UNITS[Defs.U_DRAGOON]["tags"]) == 60,
		"Chasseur x0.6 vs cavalry")


func _test_rng() -> void:
	print("DetRng")
	var a := DetRng.new(42)
	var b := DetRng.new(42)
	var same := true
	for _i in 1000:
		if a.next_u32() != b.next_u32():
			same = false
	check(same, "same seed -> same sequence")
	check(DetRng.new(1).next_u32() == 270369, "golden first value")


func _test_map() -> void:
	print("SimMap")
	var m1 := SimMap.generate(MAP_W, MAP_H, 7)
	var m2 := SimMap.generate(MAP_W, MAP_H, 7)
	check(m1.terrain == m2.terrain, "same seed -> same map")
	var mirrored := true
	for y in MAP_H:
		for x in MAP_W / 2:
			if m1.get_tile(x, y) != m1.get_tile(MAP_W - 1 - x, y):
				mirrored = false
	check(mirrored, "map is mirrored left/right")
	check(m1.node_spawns.size() % 2 == 0 and m1.node_spawns.size() > 20,
		"resource nodes spawned in pairs (%d)" % m1.node_spawns.size())
	var w := _world()
	check(w.town_halls.size() == 2, "two Town Halls placed")
	check(w.count_units(0, Defs.U_VILLAGER) == Defs.START_VILLAGERS, "starting villagers")
	check(w.players[0].pop_cap == 10, "Town Hall gives 10 pop")


func _test_flow_field() -> void:
	print("FlowField")
	var m := SimMap.generate(MAP_W, MAP_H, 7)
	var goal := m.nearest_passable(m.starts[1].x, m.starts[1].y + 6)
	var t0 := Time.get_ticks_usec()
	var f := FlowField.new()
	f.build(m, goal)
	print("       build %dx%d in %.1f ms" % [MAP_W, MAP_H, (Time.get_ticks_usec() - t0) / 1000.0])
	var p := m.nearest_passable(m.starts[0].x, m.starts[0].y + 6)
	var steps := 0
	while p != goal and steps < 1000:
		var d := f.dir_at(p.x, p.y)
		if d == FlowField.DIR_NONE:
			break
		p += Vector2i(FlowField.DX[d], FlowField.DY[d])
		steps += 1
	check(p == goal, "following the field reaches the goal (%d steps)" % steps)


func _test_astar() -> void:
	print("SimNav")
	var m := SimMap.generate(MAP_W, MAP_H, 7)
	var s := m.nearest_passable(m.starts[0].x + 4, m.starts[0].y)
	var t0 := Time.get_ticks_usec()
	var path := SimNav.astar(m, s.x, s.y, s.x + 25, s.y + 10, s.x + 25, s.y + 10, 4000)
	print("       A* 25 tiles in %.2f ms (%d steps)" % [(Time.get_ticks_usec() - t0) / 1000.0, path.size()])
	check(path.size() > 0, "A* finds a path")
	var ok := true
	for t in path:
		if not m.passable(t % MAP_W, t / MAP_W):
			ok = false
	check(ok, "path stays on passable tiles")


# --- Gameplay -----------------------------------------------------------------

func _test_movement_arrives() -> void:
	print("Movement")
	var w := _world(11)
	var mid := w.map.nearest_passable(MAP_W / 2, MAP_H / 2)
	w.queue_command({"t": "spawn", "p": 0, "n": 30, "x": w.map.starts[0].x + 6, "y": w.map.starts[0].y, "ut": Defs.U_FUSILIER}, 0)
	w.step()
	var ids := _units_of(w, 0, Defs.U_FUSILIER)
	var gx := mid.x * Fx.ONE + Fx.HALF
	var gy := mid.y * Fx.ONE + Fx.HALF
	w.queue_command({"t": "move", "p": 0, "u": ids, "x": gx, "y": gy}, w.tick)
	_run(w, 700)
	var near := 0
	for id in ids:
		if Fx.length(w.e_x[id] - gx, w.e_y[id] - gy) < 6500:
			near += 1
	check(near >= 27, "group gathered near the goal (%d/30)" % near)
	var bad := 0
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and not w.map.passable_milli(w.e_x[i], w.e_y[i]):
			bad += 1
	check(bad == 0, "no unit inside blocked terrain")


func _test_gather() -> void:
	print("Economy")
	var w := _world()
	var vills := _units_of(w, 0, Defs.U_VILLAGER)
	var berry := -1
	for n in w.node_ids:
		if w.e_type[n] == Defs.N_BERRY and w.e_x[n] < MAP_W * Fx.HALF:
			berry = n
			break
	var tree := Vector2i(-1, -1)
	var ai := SkirmishAI.new(0, 1)
	ai._hall = w._first_hall(0)
	tree = ai._nearest_tree(w, w.map.starts[0].x, w.map.starts[0].y)
	var mine := -1
	for n in w.node_ids:
		if w.e_type[n] == Defs.N_MINE and w.e_x[n] < MAP_W * Fx.HALF:
			mine = n
			break
	w.queue_command({"t": "gather", "p": 0, "u": [vills[0], vills[1]], "e": berry}, 0)
	w.queue_command({"t": "gather", "p": 0, "u": [vills[2], vills[3]], "tx": tree.x, "ty": tree.y}, 0)
	w.queue_command({"t": "gather", "p": 0, "u": [vills[4], vills[5]], "e": mine}, 0)
	var before := w.players[0].res.duplicate()
	_run(w, 600)
	var after := w.players[0].res
	print("       +%d food, +%d wood, +%d gold in 60s with 2 villagers each" % [
		(after[0] - before[0]) / 1000, (after[1] - before[1]) / 1000, (after[2] - before[2]) / 1000])
	check(after[0] - before[0] > 40000, "berries gathered")
	check(after[1] - before[1] > 30000, "wood gathered")
	check(after[2] - before[2] > 30000, "gold gathered")
	check(w.players[0].renown > 0, "renown earned from gathering")


func _test_build_and_train() -> void:
	print("Build & train")
	var w := _world()
	var vills := _units_of(w, 0, Defs.U_VILLAGER)
	var ai := SkirmishAI.new(0, 1)
	ai._hall = w._first_hall(0)
	var spot := ai._find_spot(w, Defs.B_HOUSE)
	check(spot.x >= 0, "found a house spot")
	w.queue_command({"t": "build", "p": 0, "u": [vills[0], vills[1]], "b": Defs.B_HOUSE, "tx": spot.x, "ty": spot.y}, 0)
	_run(w, 400)
	check(w.players[0].pop_cap == 20, "house built -> pop cap 20 (got %d)" % w.players[0].pop_cap)
	check(w.players[0].res[1] == (Defs.START_RES[1] - 100) * Fx.ONE, "house cost 100 wood")
	var hall := w._first_hall(0)
	w.queue_command({"t": "train", "p": 0, "e": hall, "ut": Defs.U_VILLAGER, "n": 3}, w.tick)
	_run(w, 10)
	check(w.count_units(0, Defs.U_VILLAGER) == Defs.START_VILLAGERS, "training takes time")
	_run(w, Defs.batch_time(Defs.U_VILLAGER, 3))
	check(w.count_units(0, Defs.U_VILLAGER) == Defs.START_VILLAGERS + 3, "trained 3 villagers")
	w.queue_command({"t": "train", "p": 0, "e": hall, "ut": Defs.U_FUSILIER, "n": 1}, w.tick)
	_run(w, 5)
	check(w.queues[hall].is_empty(), "Town Hall can't train Fusiliers")


func _test_age_and_cards() -> void:
	print("Ages & cards")
	var w := _world()
	var pl := w.players[0]
	pl.res[0] = 2000 * Fx.ONE
	w.queue_command({"t": "age", "p": 0, "e": w._first_hall(0), "m": 0}, 0)
	_run(w, Defs.AGE_TIME[2] + 3)
	check(pl.age == 2, "advanced to Age II")
	check(pl.res[1] >= (Defs.START_RES[1] + 600) * Fx.ONE, "Quartermaster gave 600 wood")
	pl.renown = pl.ship_cost()
	var idx := -1
	for k in pl.deck.size():
		if Defs.CARDS[pl.deck[k]]["name"] == "Fusilier Company":
			idx = k
	w.queue_command({"t": "ship", "p": 0, "c": idx}, w.tick)
	_run(w, Defs.SHIP_DELAY + 3)
	check(w.count_units(0, Defs.U_FUSILIER) == 5, "Fusilier Company arrived")
	check(pl.ships_sent == 1 and pl.used[idx] == 1, "card marked used")
	w.queue_command({"t": "ship", "p": 0, "c": idx}, w.tick)
	pl.renown = 10000 * Fx.ONE
	_run(w, Defs.SHIP_DELAY + 3)
	check(w.count_units(0, Defs.U_FUSILIER) == 5, "a used card can't be shipped again")


func _test_kossar() -> void:
	print("Kossar Hosts")
	var w := _world(7, [Defs.F_KOSSAR, Defs.F_AURELIAN])
	check(w.count_units(0, Defs.U_K_HERDER) == Defs.START_VILLAGERS, "Kossar start with Herders")
	check(w.count_units(1, Defs.U_VILLAGER) == Defs.START_VILLAGERS, "Aurelians start with Settlers")
	var hall := w._first_hall(0)
	check(w.trains_of(hall) == [Defs.U_K_HERDER], "Great Yurt trains Herders")
	var bar := w.add_building(0, Defs.B_BARRACKS, w.map.starts[0].x + 4, w.map.starts[0].y + 6, true)
	check(w.trains_of(bar).has(Defs.U_K_MUSKET) and not w.trains_of(bar).has(Defs.U_FUSILIER), "War Camp has the Kossar roster")
	check(Defs.building_name(Defs.B_BARRACKS, Defs.F_KOSSAR) == "War Camp", "faction building names")
	var deck_ok := true
	for c in w.players[0].deck:
		if Defs.CARDS[c].has("units"):
			var ut: int = Defs.CARDS[c]["units"][0][0]
			if ut == Defs.U_FUSILIER or ut == Defs.U_CUIRASSIER or ut == Defs.U_VILLAGER:
				deck_ok = false
	check(deck_ok and w.players[0].deck.size() == Defs.DECK_SIZE, "Kossar deck ships Kossar units")
	var pl := w.players[0]
	pl.res[0] = 2000 * Fx.ONE
	w.queue_command({"t": "age", "p": 0, "e": hall, "m": 0}, 0)
	_run(w, Defs.AGE_TIME[2] + 3)
	check(pl.age == 2 and pl.gather_pct[Defs.SRC_HUNT] == 15, "Ataman of the Herds: lasting +15% food")
	var r := _battle(Defs.U_K_HORSE_ARCHER, 6, Defs.U_K_IRONHORN, 4)
	check(r[0] > 0 and r[1] == 0, "Horse Archers beat Ironhorns (%d vs %d left)" % [r[0], r[1]])
	r = _battle(Defs.U_K_SABER, 4, Defs.U_FIELD_GUN, 2)
	check(r[0] > 0 and r[1] == 0, "Saber Riders overrun Field Guns (%d vs %d left)" % [r[0], r[1]])
	r = _battle(Defs.U_K_MUSKET, 10, Defs.U_K_SABER, 5)
	check(r[0] > 0 and r[1] == 0, "Steppe Musketeers beat Saber Riders (%d vs %d left)" % [r[0], r[1]])


func _test_systems() -> void:
	print("Sprint systems")
	var w := _world(7)
	var pl := w.players[0]
	for r in 3:
		pl.res[r] = 20000 * Fx.ONE
	var s0 := w.map.starts[0]
	var hall := w._first_hall(0)
	var vills := _units_of(w, 0, Defs.U_VILLAGER)
	# Repair.
	var house := w.add_building(0, Defs.B_HOUSE, s0.x + 4, s0.y + 6, true)
	w.e_hp[house] = 300
	var wood0 := pl.res[1]
	w.queue_command({"t": "repair", "p": 0, "u": [vills[0]], "e": house}, w.tick)
	_run(w, 400)
	check(w.e_hp[house] == w.e_maxhp[house], "villager repairs a damaged House")
	var spent := (wood0 - pl.res[1]) / Fx.ONE
	check(spent > 0 and spent <= 100 * Defs.REPAIR_COST_PCT / 100 + 2, "repair costs a share of the build cost (%d wood)" % spent)
	# Research at a Market and an Arsenal.
	pl.age = 2
	var market := w.add_building(0, Defs.B_MARKET, s0.x - 6, s0.y + 6, true)
	var arsenal := w.add_building(0, Defs.B_ARSENAL, s0.x - 6, s0.y - 8, true)
	check(w.techs_of(market).has(7), "Market offers Steel Axes")
	w.queue_command({"t": "research", "p": 0, "e": market, "k": 7}, w.tick)
	w.queue_command({"t": "research", "p": 0, "e": arsenal, "k": 0}, w.tick)
	_run(w, 2)
	check(not w.techs_of(market).has(7), "a queued tech isn't offered twice")
	_run(w, 300)
	check(pl.techs.has(7) and pl.gather_pct[Defs.SRC_TREE] >= 15, "Steel Axes researched")
	check(pl.techs.has(0) and w.unit_max_hp(Defs.U_FUSILIER, 0) == 160 * 115 / 100, "Veteran Infantry buffs HP")
	w.queue_command({"t": "research", "p": 0, "e": arsenal, "k": 2}, w.tick)
	_run(w, 2)
	check(w.techs_of(arsenal).has(2) and (w.queues[arsenal] as Array).is_empty(), "Guard is listed but needs Age III")
	# Upgrades at the buildings they affect.
	var tk := func(nm: String) -> int:
		for k in Defs.TECHS.size():
			if Defs.TECHS[k]["name"] == nm:
				return k
		return -1
	var mill := w.add_building(0, Defs.B_MILL, s0.x + 8, s0.y - 8, true)
	var barracks := w.add_building(0, Defs.B_BARRACKS, s0.x + 10, s0.y + 2, true)
	var outpost := w.add_building(0, Defs.B_OUTPOST, s0.x - 10, s0.y + 2, true)
	check(w.techs_of(mill).has(tk.call("Seed Drill")) and not w.techs_of(market).has(tk.call("Seed Drill")), "Seed Drill is at the Mill")
	check(not w.techs_of(mill).has(tk.call("Crop Rotation")), "Crop Rotation needs Seed Drill first")
	check(w.techs_of(barracks).has(tk.call("Veteran Pikeguards")) and not w.techs_of(barracks).has(tk.call("Veteran Steppe Musketeers")),
		"Barracks offers upgrades only for units it trains")
	var mill0: int = pl.gather_pct[Defs.SRC_MILL]
	var ohp := w.e_maxhp[outpost]
	w.queue_command({"t": "research", "p": 0, "e": mill, "k": tk.call("Seed Drill")}, w.tick)
	w.queue_command({"t": "research", "p": 0, "e": barracks, "k": tk.call("Veteran Pikeguards")}, w.tick)
	w.queue_command({"t": "research", "p": 0, "e": outpost, "k": tk.call("Blockhouse")}, w.tick)
	_run(w, 300)
	check(pl.gather_pct[Defs.SRC_MILL] == mill0 + 15, "Seed Drill speeds up Mill farming")
	check(w.techs_of(mill).has(tk.call("Crop Rotation")), "then Crop Rotation unlocks")
	var pk: int = Defs.UNITS[Defs.U_PIKEGUARD]["hp"]
	check(w.unit_max_hp(Defs.U_PIKEGUARD, 0) == pk * 135 / 100, "Veteran Pikeguards stack with Veteran Infantry (%d)" % w.unit_max_hp(Defs.U_PIKEGUARD, 0))
	check(w.unit_max_hp(Defs.U_FUSILIER, 0) == 160 * 115 / 100, "...and leave Fusiliers alone")
	check(w.e_maxhp[outpost] == ohp * 160 / 100 and w.building_attack(Defs.B_OUTPOST, 0) == int(Defs.BUILDINGS[Defs.B_OUTPOST]["atk"]) * 150 / 100,
		"Blockhouse toughens Outposts")
	# Market trading.
	var f0 := pl.res[0]
	var g0 := pl.res[2]
	w.queue_command({"t": "trade", "p": 0, "r": 0, "buy": 1}, w.tick)
	w.queue_command({"t": "trade", "p": 0, "r": 0, "buy": 1}, w.tick)
	_run(w, 2)
	check(pl.res[0] - f0 == 200 * Fx.ONE and (g0 - pl.res[2]) / Fx.ONE == 100 + 108, "buying food raises its price")
	# Cancel a specific queue entry.
	for _k in 3:
		w.queue_command({"t": "train", "p": 0, "e": hall, "ut": Defs.U_VILLAGER, "n": 1}, w.tick)
	_run(w, 2)
	w.queue_command({"t": "cancel", "p": 0, "e": hall, "i": 1}, w.tick)
	_run(w, 2)
	check((w.queues[hall] as Array).size() == 2, "cancel removes the chosen queue slot")
	w.queues[hall] = []
	w.e_prog[hall] = 0
	# Groups: Settlers train three at a time in one slot and arrive together.
	pl.res = [5000 * Fx.ONE, 5000 * Fx.ONE, 5000 * Fx.ONE]
	pl.pop_cap = 200
	var f1 := pl.res[0]
	var vt := Defs.U_VILLAGER
	w.queue_command({"t": "train", "p": 0, "e": hall, "ut": vt, "n": 1}, w.tick)
	_run(w, 2)
	var bq: Array = w.queues[hall]
	check(bq.size() == 1 and Defs.q_count(bq[0]) == 3 and Defs.q_unit(bq[0]) == vt, "one order trains 3 Settlers in one slot")
	check((f1 - pl.res[0]) / Fx.ONE == 3 * int(Defs.UNITS[vt]["cost"][0]), "and costs three")
	var before := _count_units(w, 0, vt)
	_run(w, Defs.batch_time(vt, 3) - 6)
	check(_count_units(w, 0, vt) == before, "nobody leaves before the group is done")
	_run(w, 10)
	check(_count_units(w, 0, vt) == before + 3, "all three arrive together (%d)" % (_count_units(w, 0, vt) - before))
	check(Defs.batch_size(Defs.U_FUSILIER) == 5 and Defs.batch_size(Defs.U_CUIRASSIER) == 3 and Defs.batch_size(Defs.U_FIELD_GUN) == 1,
		"infantry in fives, cavalry in threes, guns one at a time")
	w.queue_command({"t": "train", "p": 0, "e": hall, "ut": vt, "n": 1}, w.tick)
	_run(w, 2)
	var f2 := pl.res[0]
	w.queue_command({"t": "cancel", "p": 0, "e": hall, "i": 0}, w.tick)
	_run(w, 2)
	check((pl.res[0] - f2) / Fx.ONE == 3 * int(Defs.UNITS[vt]["cost"][0]), "cancelling a group refunds all of it")
	var poor := pl.res.duplicate()
	pl.res = [200 * Fx.ONE, 0, 0]
	w.queue_command({"t": "train", "p": 0, "e": hall, "ut": vt, "n": 1}, w.tick)
	_run(w, 2)
	check((w.queues[hall] as Array).is_empty(), "no partial groups: 200 food can't start 3 Settlers")
	pl.res = poor
	# Auto-repeat keeps the queue topped up, and can be switched off.
	w.queue_command({"t": "repeat", "p": 0, "e": hall, "ut": vt}, w.tick)
	_run(w, 12)
	check(not (w.queues[hall] as Array).is_empty(), "auto-repeat queues a batch")
	w.queue_command({"t": "repeat", "p": 0, "e": hall, "ut": -1}, w.tick)
	_run(w, 2)
	w.queues[hall] = []
	check(not w.repeat.has(hall), "auto-repeat switches off")
	# Town bell.
	w.queue_command({"t": "bell", "p": 0, "e": hall}, w.tick)
	_run(w, 120)
	check(w.garrison_count(hall) >= 4, "villagers shelter in the Town Hall (%d)" % w.garrison_count(hall))
	var sheltered: Array = (w.garrison[hall] as Array).duplicate()
	w.queue_command({"t": "unbell", "p": 0, "e": hall}, w.tick)
	_run(w, 3)
	var out_ok := w.garrison_count(hall) == 0
	for u: int in sheltered:
		if w.e_state[u] != SimWorld.US_NORMAL or not w.map.passable_milli(w.e_x[u], w.e_y[u]):
			out_ok = false
	check(out_ok, "ringing again sends them back out")
	# Volley.
	var hero := pl.hero
	var mid := w.map.nearest_passable(MAP_W / 2, MAP_H / 2)
	w.queue_command({"t": "spawn", "p": 1, "n": 4, "x": mid.x, "y": mid.y, "ut": Defs.U_CHASSEUR}, w.tick)
	_run(w, 1)
	w.e_x[hero] = mid.x * Fx.ONE - 5000
	w.e_y[hero] = mid.y * Fx.ONE
	var foes := _units_of(w, 1, Defs.U_CHASSEUR)
	var hp_before := 0
	for f in foes:
		hp_before += w.e_hp[f]
	w.queue_command({"t": "volley", "p": 0, "x": mid.x * Fx.ONE + Fx.HALF, "y": mid.y * Fx.ONE + Fx.HALF}, w.tick)
	_run(w, 1)
	var hp_after := 0
	for f in foes:
		hp_after += maxi(w.e_hp[f], 0)
	check(hp_after < hp_before and pl.volley_cd > 0, "Volley hits a group and goes on cooldown")
	# Stances: Stand Ground never walks off.
	w.queue_command({"t": "spawn", "p": 0, "n": 1, "x": mid.x - 12, "y": mid.y, "ut": Defs.U_FUSILIER}, w.tick)
	_run(w, 1)
	var guard := _units_of(w, 0, Defs.U_FUSILIER)[0]
	w.queue_command({"t": "stance", "p": 0, "u": [guard], "s": Defs.ST_STAND}, w.tick)
	var gx := w.e_x[guard]
	_run(w, 60)
	check(absi(w.e_x[guard] - gx) < 800, "Stand Ground holds position")
	# Aether: a Well Tower, an aether unit and the Surge.
	pl.age = 3
	var ws := -1
	for sid in w.socket_ids:
		if w.socket_kind(sid) == "well" and w.e_x[sid] < MAP_W * Fx.HALF:
			ws = sid
	check(w.can_place(0, Defs.B_WELL_TOWER, w.e_tx[ws], w.e_ty[ws]), "Well Tower fits a well socket")
	var tower := w.add_building(0, Defs.B_WELL_TOWER, w.e_tx[ws], w.e_ty[ws], true)
	w.e_target[ws] = tower
	_run(w, 100)
	check(pl.aether >= 99 * Defs.AETHER_RATE, "Well Tower draws Aether")
	var foundry := w.add_building(0, Defs.B_FOUNDRY, s0.x + 7, s0.y - 9, true)
	pl.aether = 0
	w.queue_command({"t": "train", "p": 0, "e": foundry, "ut": Defs.U_AETHER_BATTERY, "n": 1}, w.tick)
	_run(w, 2)
	check((w.queues[foundry] as Array).is_empty(), "aether units need Aether")
	pl.aether = 1000 * Fx.ONE
	var vcount := w.count_units(0, Defs.U_VILLAGER)
	w.queue_command({"t": "surge", "p": 0}, w.tick)
	_run(w, 2)
	check(pl.surged and w.count_units(0, Defs.U_VILLAGER) == 0 and w.count_units(0, Defs.U_IRON_LEGION) == vcount,
		"the Surge turns every Settler into an Iron Legionnaire")
	check(w.trains_of(hall) == [Defs.U_IRON_LEGION], "after the Surge the Town Hall trains Legionnaires")
	# Visibility: the enemy base starts unexplored.
	var w2 := _world(7)
	var eh := w2._first_hall(1)
	check(not w2.explored_by(0, w2.e_x[eh], w2.e_y[eh]) and w2.visible_to(0, w2.e_x[w2._first_hall(0)], w2.e_y[w2._first_hall(0)]),
		"players only see around their own base at the start")
	# Maps: lakes and biomes.
	var water := 0
	for t in w2.map.terrain:
		if t == SimMap.T_WATER:
			water += 1
	check(water > 10, "maps have lakes (%d water tiles)" % water)
	var frost := SimMap.generate(120, 120, 3, SimMap.BIOME_FROST)
	var prairie := SimMap.generate(MAP_W, MAP_H, 3, SimMap.BIOME_PRAIRIE)
	var fw := SimWorld.new(frost, 5)
	fw.setup_skirmish(2)
	check(fw.town_halls.size() == 2 and prairie.node_spawns.size() > w2.map.node_spawns.size() - 30,
		"small Frost and Prairie maps generate and set up")
	# Custom deck.
	var deck: Array = (Defs.FACTIONS[0]["cards"] as Array).slice(10, 30)
	var w3 := SimWorld.new(SimMap.generate(MAP_W, MAP_H, 7), 1)
	w3.setup_skirmish(2, [], [deck, []])
	check(w3.players[0].deck.size() == 20 and w3.players[0].deck[0] == deck[0], "players bring their own deck")


func _test_hunting() -> void:
	print("Hunting")
	var w := _world(9)
	var v := _units_of(w, 0, Defs.U_VILLAGER)[0]
	var deer := -1
	var best := 1 << 30
	for n in w.node_ids:
		if w.e_type[n] == Defs.N_DEER:
			var d := w.dist_to(n, w.e_x[v], w.e_y[v])
			if d < best:
				best = d
				deer = n
	w.queue_command({"t": "gather", "p": 0, "u": [v], "e": deer}, w.tick)
	var shot_at := -1
	var shot_dist := 0
	var down_tick := -1
	var food0: int = w.players[0].res[0]
	for _t in 600:
		w.step()
		for ev: Array in w.events:
			if ev[0] == "hunt_shot" and shot_at < 0:
				shot_at = w.tick
				shot_dist = w.dist_to(deer, w.e_x[v], w.e_y[v])
			if ev[0] == "animal_down":
				down_tick = w.tick
		if down_tick > 0 and w.players[0].res[0] > food0:
			break
	check(shot_at > 0 and shot_dist > 1500, "Settler shoots the elk from range (%.1f tiles)" % (shot_dist / 1000.0))
	check(down_tick > shot_at and w.e_state[deer] == SimWorld.HUNT_DOWN, "the elk goes down after its shots")
	check(w.players[0].res[0] > food0, "then the Settler walks in and butchers it for food")


func _test_save_load() -> void:
	print("Save & load")
	var w := _world(5)
	var ais := [SkirmishAI.new(0, 11, SkirmishAI.NORMAL), SkirmishAI.new(1, 22, SkirmishAI.NORMAL)]
	_run(w, 1500, ais)
	var data := SaveGame.capture(w, ais)
	var bytes := var_to_bytes(data)
	var restored := SaveGame.restore(bytes_to_var(bytes))
	var w2: SimWorld = restored["world"]
	var ais2: Array = restored["ais"]
	check(w2.state_hash() == w.state_hash(), "restored state matches (%08x)" % w.state_hash())
	_run(w, 900, ais)
	_run(w2, 900, ais2)
	check(w2.state_hash() == w.state_hash(), "a restored game continues identically (%08x / %08x)" % [w.state_hash(), w2.state_hash()])
	print("       save size %d KB" % (bytes.size() / 1024))


## Two armies of equal cost fight in the open; returns survivors [a, b].
func _battle(type_a: int, n_a: int, type_b: int, n_b: int) -> Array[int]:
	var w := _world(3)
	var mid := w.map.nearest_passable(MAP_W / 2, MAP_H / 2)
	w.queue_command({"t": "spawn", "p": 0, "n": n_a, "x": mid.x - 6, "y": mid.y, "ut": type_a}, 0)
	w.queue_command({"t": "spawn", "p": 1, "n": n_b, "x": mid.x + 6, "y": mid.y, "ut": type_b}, 0)
	w.step()
	var a := _units_of(w, 0, type_a)
	var b := _units_of(w, 1, type_b)
	w.queue_command({"t": "move", "p": 0, "u": a, "x": (mid.x + 6) * Fx.ONE, "y": mid.y * Fx.ONE, "am": 1}, w.tick)
	w.queue_command({"t": "move", "p": 1, "u": b, "x": (mid.x - 6) * Fx.ONE, "y": mid.y * Fx.ONE, "am": 1}, w.tick)
	_run(w, 1200)
	return [w.count_units(0, type_a), w.count_units(1, type_b)]


func _test_counters() -> void:
	print("Combat counters")
	var r := _battle(Defs.U_FUSILIER, 10, Defs.U_CUIRASSIER, 6)
	check(r[0] > 0 and r[1] == 0, "Fusiliers beat Cuirassiers (%d vs %d left)" % [r[0], r[1]])
	r = _battle(Defs.U_CHASSEUR, 10, Defs.U_FUSILIER, 10)
	check(r[0] > 0 and r[1] == 0, "Chasseurs beat Fusiliers (%d vs %d left)" % [r[0], r[1]])
	r = _battle(Defs.U_CUIRASSIER, 6, Defs.U_CHASSEUR, 12)
	check(r[0] > 0 and r[1] == 0, "Cuirassiers beat Chasseurs (%d vs %d left)" % [r[0], r[1]])
	r = _battle(Defs.U_PIKEGUARD, 10, Defs.U_CUIRASSIER, 5)
	check(r[0] > 0 and r[1] == 0, "Pikeguards beat Cuirassiers (%d vs %d left)" % [r[0], r[1]])
	r = _battle(Defs.U_DRAGOON, 6, Defs.U_CUIRASSIER, 5)
	check(r[0] > 0 and r[1] == 0, "Dragoons beat Cuirassiers (%d vs %d left)" % [r[0], r[1]])
	r = _battle(Defs.U_LONG_GUN, 3, Defs.U_FIELD_GUN, 3)
	check(r[0] > 0 and r[1] == 0, "Long Guns beat Field Guns (%d vs %d left)" % [r[0], r[1]])


func _test_town_hall_rule() -> void:
	print("Losing the Town Hall")
	var w := _world(4)
	var hall := w._first_hall(1)
	check(not w.can_place(1, Defs.B_TOWN_HALL, 10, 10), "a second Town Hall can't be placed while one stands")
	w.e_hp[hall] = 0
	_run(w, 20)
	check(not w.players[1].defeated and not w.game_over, "losing the Town Hall doesn't end the match at once")
	var left := w.hall_time_left(1)
	check(left > 0 and left <= SimWorld.HALL_GRACE, "a 60 s countdown starts (%d ticks left)" % left)
	# A foundation going up stops the clock; one left alone doesn't.
	var o := _open_square(w, w.map.starts[1].x - 12, w.map.starts[1].y, 6)
	check(w.can_place(1, Defs.B_TOWN_HALL, o.x + 1, o.y + 1), "a new Town Hall can be placed once the old one is gone")
	var f := w.add_building(1, Defs.B_TOWN_HALL, o.x + 1, o.y + 1, false)
	_run(w, 50)
	check(w.hall_time_left(1) == left - 50, "a foundation nobody builds doesn't stop the clock")
	var vills: Array[int] = []
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_owner[i] == 1 and w.e_kind[i] == Defs.K_UNIT and Defs.is_villager(w.e_type[i]):
			vills.append(i)
	w.queue_command({"t": "repair", "p": 1, "u": vills, "e": f}, w.tick)
	_run(w, 120)
	var mid := w.hall_time_left(1)
	_run(w, 40)
	check(w.e_prog[f] > 0 and w.hall_time_left(1) == mid, "building it does (%d ticks left)" % mid)
	# Left without one, the player is out when the clock runs down.
	w._kill(f)
	_run(w, SimWorld.HALL_GRACE)
	check(w.players[1].defeated and w.game_over and w.winner == 0, "no Town Hall for 60 s loses the match")
	# Buildings shrug off some of a melee blow.
	var w2 := _world(4)
	var h2 := w2._first_hall(1)
	var pike := w2.add_unit(0, Defs.U_PIKEGUARD, w2.e_x[h2] + 3000, w2.e_y[h2])
	var hp0 := w2.e_hp[h2]
	w2._hit(pike, h2, 14, Defs.UNITS[Defs.U_PIKEGUARD]["mult"], false)
	check(hp0 - w2.e_hp[h2] == 14 * 150 / 100 * 50 / 100, "a Town Hall takes half of a melee blow (%d)" % (hp0 - w2.e_hp[h2]))
	# Shooters pick the enemy they counter: a Chasseur prefers pikes to horsemen.
	var w3 := _world(3)
	var mid3 := w3.map.nearest_passable(MAP_W / 2, MAP_H / 2)
	var ch := w3.add_unit(0, Defs.U_CHASSEUR, mid3.x * Fx.ONE, mid3.y * Fx.ONE)
	var cav := w3.add_unit(1, Defs.U_CUIRASSIER, mid3.x * Fx.ONE + 3000, mid3.y * Fx.ONE)
	var pk := w3.add_unit(1, Defs.U_PIKEGUARD, mid3.x * Fx.ONE + 5000, mid3.y * Fx.ONE + 1000)
	for u in [cav, pk]:
		w3.e_stance[u] = Defs.ST_STAND
	w3.e_task[ch] = SimWorld.TK_ATTACK
	w3.e_target[ch] = cav
	w3.e_flags[ch] = SimWorld.F_AUTO_TARGET
	_run(w3, 12)
	check(w3.e_target[ch] == pk, "a Chasseur switches from a Cuirassier to a Pikeguard it counters")
	w3.queue_command({"t": "attack", "p": 0, "u": [ch], "e": cav}, w3.tick)
	_run(w3, 12)
	check(w3.e_target[ch] == cav, "but a target the player picks is kept")


func _test_everyday() -> void:
	print("Everyday commands")
	var w := _world(6)
	var s0 := w.map.starts[0]
	var vills: Array[int] = []
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_owner[i] == 0 and w.e_kind[i] == Defs.K_UNIT and Defs.is_villager(w.e_type[i]):
			vills.append(i)
	var hall := w._first_hall(0)
	var mine := -1
	var best := 1 << 40
	for n in w.node_ids:
		if w.e_alive[n] == 1 and Defs.NODES[w.e_type[n]]["src"] == Defs.SRC_MINE:
			var d := w.dist_to(n, w.e_x[hall], w.e_y[hall])
			if d < best:
				best = d
				mine = n
	var v := vills[0]
	w.queue_command({"t": "gather", "p": 0, "u": [v], "e": mine}, w.tick)
	_run(w, 30)
	var o := _open_square(w, s0.x + 6, s0.y + 8, 4)
	w.players[0].res[1] += 500 * Fx.ONE
	var wood0 := w.players[0].res[1]
	w.queue_command({"t": "build", "p": 0, "u": [v], "b": Defs.B_HOUSE, "tx": o.x + 1, "ty": o.y + 1}, w.tick)
	_run(w, 2)
	check(w.players[0].res[1] == wood0 - 100 * Fx.ONE, "placing a House takes its wood")
	var house := -1
	for b in w.building_ids:
		if w.e_alive[b] == 1 and w.e_owner[b] == 0 and w.e_type[b] == Defs.B_HOUSE:
			house = b
	_run(w, 700)
	check(house >= 0 and w.e_state[house] == SimWorld.BS_ACTIVE, "the Settler builds it")
	check(w.e_task[v] == SimWorld.TK_GATHER and w.e_target[v] == mine, "and goes back to the gold mine afterwards")
	# Cancel a foundation: everything back.
	var o2 := _open_square(w, s0.x - 8, s0.y + 8, 4)
	var wood1 := w.players[0].res[1]
	w.queue_command({"t": "build", "p": 0, "u": [vills[1]], "b": Defs.B_HOUSE, "tx": o2.x + 1, "ty": o2.y + 1}, w.tick)
	_run(w, 2)
	var f := -1
	for b in w.building_ids:
		if w.e_alive[b] == 1 and w.e_owner[b] == 0 and w.e_type[b] == Defs.B_HOUSE and w.e_state[b] == SimWorld.BS_FOUNDATION:
			f = b
	w.queue_command({"t": "demolish", "p": 0, "e": [f]}, w.tick)
	_run(w, 2)
	check(f >= 0 and w.e_alive[f] == 0 and w.players[0].res[1] == wood1, "cancelling a foundation refunds it in full")
	# Demolishing a standing building gives nothing back.
	var wood2 := w.players[0].res[1]
	w.queue_command({"t": "demolish", "p": 0, "e": [house]}, w.tick)
	_run(w, 2)
	check(w.e_alive[house] == 0 and w.players[0].res[1] == wood2, "demolishing a House pulls it down with no refund")
	# Two Settlers when three can't be paid for.
	w.players[0].res[0] = 220 * Fx.ONE
	w.queue_command({"t": "train", "p": 0, "e": hall, "ut": Defs.U_VILLAGER, "n": 2, "part": 1}, w.tick)
	_run(w, 2)
	var q: Array = w.queues[hall]
	check(q.size() == 1 and Defs.q_count(q[0]) == 2, "a smaller group can be trained when asked for")
	# Match options: Quick Frontier and a Treaty.
	var w2 := _world(8)
	var food0 := w2.players[1].res[0]
	w2.apply_match_options(true, 300)
	check(w2.players[0].age == 2 and w2.players[1].age == 2 and w2.players[1].res[0] > food0, "Quick Frontier starts in the Colony Age with supplies")
	var mid := w2.map.nearest_passable(MAP_W / 2, MAP_H / 2)
	var a := w2.add_unit(0, Defs.U_FUSILIER, mid.x * Fx.ONE, mid.y * Fx.ONE)
	var b := w2.add_unit(1, Defs.U_FUSILIER, mid.x * Fx.ONE + 2000, mid.y * Fx.ONE)
	check(w2.find_enemy(0, w2.e_x[a], w2.e_y[a], 5000, true) == SimWorld.NO_ID, "during a Treaty, units don't look for enemies")
	var hp := w2.e_hp[b]
	w2._hit(a, b, 20, {}, true)
	check(w2.e_hp[b] == hp, "and can't hurt them")
	_run(w2, 310)
	check(w2.find_enemy(0, w2.e_x[a], w2.e_y[a], 5000, true) == b, "once it ends, they fight")


func _test_frontier() -> void:
	print("Frontier systems")
	var w := _world(5)
	check(w.treasure_ids.size() >= 8 and w.treasure_ids.size() % 2 == 0, "treasures placed in pairs (%d)" % w.treasure_ids.size())
	check(w.socket_ids.size() == 12, "4 lodge + 4 rail + 4 well sockets")
	var hero := w.players[0].hero
	check(hero >= 0 and w.e_type[hero] == Defs.U_PATHFINDER, "each player starts with a Pathfinder")
	# Treasure: kill the guards with a strike force, then the hero claims it.
	var t := w.treasure_ids[0]
	for g in w.treasure_guards[t]:
		w.e_hp[g] = 0
	w.step()
	var before := w.players[0].res.duplicate()
	var ren0 := w.players[0].renown
	w.e_x[hero] = w.e_x[t] + 300
	w.e_y[hero] = w.e_y[t]
	_run(w, 10)
	check(w.e_alive[t] == 0 and w.players[0].treasures == 1, "hero claims an unguarded treasure")
	var gained := w.players[0].res[0] - before[0] + w.players[0].res[1] - before[1] + w.players[0].res[2] - before[2]
	check(gained > 0 or w.players[0].renown > ren0 or w.count_units(0, Defs.U_VILLAGER) > Defs.START_VILLAGERS
		or w.players[0].gather_pct[Defs.SRC_TREE] > 0, "treasure reward granted")
	# Knockout and revive.
	w.e_hp[hero] = -5
	_run(w, 2)
	check(w.e_alive[hero] == 1 and w.e_hp[hero] == 0, "hero is knocked out, not killed")
	var v := _units_of(w, 0, Defs.U_VILLAGER)[0]
	w.e_x[v] = w.e_x[hero] + 500
	w.e_y[v] = w.e_y[hero]
	_run(w, 70)
	check(w.e_hp[hero] > 0, "a friendly unit nearby revives the hero")
	# Trading Lodge on a native socket.
	var sock := -1
	for sid in w.socket_ids:
		if w.e_type[sid] != Defs.SOCKET_RAIL and w.e_x[sid] < MAP_W * Fx.HALF:
			sock = sid
			break
	var tribe := w.e_type[sock]
	check(w.can_place(0, Defs.B_LODGE, w.e_tx[sock], w.e_ty[sock]), "lodge fits its socket")
	check(not w.can_place(0, Defs.B_LODGE, w.e_tx[sock] + 3, w.e_ty[sock]), "lodge can't be built off-socket")
	var lodge := w.add_building(0, Defs.B_LODGE, w.e_tx[sock], w.e_ty[sock], false)
	w.e_target[sock] = lodge
	w.lodge_tribe[lodge] = tribe
	w.queue_command({"t": "repair", "p": 0, "u": [v], "e": lodge}, w.tick)
	w.e_x[v] = w.e_x[lodge] + 1500
	w.e_y[v] = w.e_y[lodge]
	_run(w, 330)
	check(w.e_state[lodge] == SimWorld.BS_ACTIVE and w.players[0].tribes.has(tribe), "lodge built, tribe allied")
	var native: int = Defs.TRIBES[tribe]["unit"]
	w.players[0].age = 2
	w.players[0].res[0] = 5000 * Fx.ONE
	w.players[0].res[2] = 5000 * Fx.ONE
	w.add_building(0, Defs.B_HOUSE, w.map.starts[0].x + 4, w.map.starts[0].y + 6, true)
	_run(w, 1)
	w.queue_command({"t": "train", "p": 0, "e": lodge, "ut": native, "n": 1}, w.tick)
	_run(w, Defs.batch_time(native, Defs.batch_size(native)) + 5)
	check(w.count_units(0, native) == Defs.batch_size(native), "lodge trains %s" % Defs.UNITS[native]["name"])
	# Rail Station income.
	var rs := -1
	for sid in w.socket_ids:
		if w.e_type[sid] == Defs.SOCKET_RAIL and w.e_x[sid] < MAP_W * Fx.HALF:
			rs = sid
			break
	var st := w.add_building(0, Defs.B_STATION, w.e_tx[rs], w.e_ty[rs], true)
	w.e_target[rs] = st
	var gold0 := w.players[0].res[2]
	_run(w, w.rail_len * 2 / Defs.RAIL_SPEED + 5)
	var earned := (w.players[0].res[2] - gold0) / Fx.ONE
	check(earned >= Defs.RAIL_GOLD[1] * Defs.RAIL_CARTS * 2 - Defs.RAIL_GOLD[1], "station earns from passing caravans (+%d gold per cycle)" % earned)
	w.players[0].res[1] = 5000 * Fx.ONE
	w.queue_command({"t": "rail_upgrade", "p": 0}, w.tick)
	_run(w, 2)
	check(w.rail_level == 2, "rail upgraded to %s" % Defs.RAIL_LEVEL_NAMES[2])


func _scenario_hash(seed_value: int, ticks: int, threads: bool, extra: bool) -> int:
	var w := _world(seed_value)
	w.use_threads = threads
	var ais := [SkirmishAI.new(0, 11, SkirmishAI.NORMAL), SkirmishAI.new(1, 22, SkirmishAI.NORMAL)]
	for _t in ticks:
		for ai in ais:
			(ai as SkirmishAI).think(w)
		if extra and w.tick == 100:
			w.queue_command({"t": "move", "p": 0, "u": _units_of(w, 0, Defs.U_VILLAGER), "x": 70000, "y": 70000}, w.tick + 1)
		w.step()
	return w.state_hash()


func _test_determinism() -> void:
	print("Determinism")
	var h1 := _scenario_hash(5, 1500, true, false)
	var h2 := _scenario_hash(5, 1500, true, false)
	print("       hash %08x / %08x" % [h1, h2])
	check(h1 == h2, "identical AI-vs-AI runs give identical hashes")
	check(_scenario_hash(5, 1500, false, false) == h1, "threaded and single-threaded flow fields match")
	check(_scenario_hash(5, 1500, true, true) != h1, "a different command log changes the hash")


## The fog-fair AI has to scout before it can attack, but it must still be
## able to find and destroy a passive opponent.
func _test_ai_finishes() -> void:
	print("AI vs passive opponent")
	var w := _world(4, [Defs.F_AURELIAN, Defs.F_KOSSAR])
	var ai := SkirmishAI.new(0, 5, SkirmishAI.NORMAL)
	var t := 0
	while t < 18 * 600 and not w.game_over:
		ai.think(w)
		w.step()
		t += 1
	check(w.game_over and w.winner == 0, "Normal AI finds and destroys a passive base (%d:%02d)" % [t / 600, (t / 10) % 60])


func _test_ai_match() -> void:
	print("AI vs AI match (Kossar vs Aurelian)")
	var w := _world(9, [Defs.F_KOSSAR, Defs.F_AURELIAN])
	var ais := [SkirmishAI.new(0, 1, SkirmishAI.NORMAL), SkirmishAI.new(1, 2, SkirmishAI.NORMAL)]
	var worst := 0
	var total := 0
	var ticks := 0
	var limit := 30 * 60 * SimWorld.TICK_RATE
	var milestones := {}
	while ticks < limit and not w.game_over:
		for ai in ais:
			(ai as SkirmishAI).think(w)
		var t0 := Time.get_ticks_usec()
		w.step()
		var dt := Time.get_ticks_usec() - t0
		total += dt
		worst = maxi(worst, dt)
		ticks += 1
		for p in 2:
			var age := w.players[p].age
			var key := "p%d_age%d" % [p, age]
			if not milestones.has(key):
				milestones[key] = ticks / 10
		if ticks % 3000 == 0:
			print("       %2d min: P0 age %d, %d vills, %d army, pop %d/%d | P1 age %d, %d vills, %d army  (avg %.2f ms/tick)" % [
				ticks / 600, w.players[0].age, w.count_units(0, Defs.U_K_HERDER),
				w.count_units(0) - w.count_units(0, Defs.U_K_HERDER), w.players[0].pop, w.players[0].pop_cap,
				w.players[1].age, w.count_units(1, Defs.U_VILLAGER),
				w.count_units(1) - w.count_units(1, Defs.U_VILLAGER), total / 1000.0 / ticks])
	print("       milestones (s): ", milestones)
	print("       ended at %d:%02d, winner %d, avg %.2f ms/tick, worst %.1f ms" % [
		ticks / 600, (ticks / 10) % 60, w.winner, total / 1000.0 / maxi(ticks, 1), worst / 1000.0])
	check(milestones.has("p0_age2") and milestones.has("p1_age2"), "both AIs reached Age II")
	check(w.players[0].ships_sent > 2 and w.players[1].ships_sent > 2, "both AIs shipped cards")
	check(w.players[0].kills + w.players[1].kills > 10, "the AIs fought (%d kills)" % (w.players[0].kills + w.players[1].kills))


func _count_units(w: SimWorld, p: int, ut: int) -> int:
	var n := 0
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == p and w.e_type[i] == ut:
			n += 1
	return n


## A clear square of side n (all grass), searched outward from (cx, cy).
func _open_square(w: SimWorld, cx: int, cy: int, n: int) -> Vector2i:
	for r in range(0, 40):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				var ok := true
				for y in range(cy + dy, cy + dy + n):
					for x in range(cx + dx, cx + dx + n):
						if not w.map.passable(x, y):
							ok = false
							break
					if not ok:
						break
				if ok:
					return Vector2i(cx + dx, cy + dy)
	return Vector2i(-1, -1)


func _ring_tiles(o: Vector2i, n: int) -> Array:
	# Perimeter of an n x n square, in walking order.
	var t: Array = []
	for x in range(o.x, o.x + n):
		t.append([x, o.y])
	for y in range(o.y + 1, o.y + n):
		t.append([o.x + n - 1, y])
	for x in range(o.x + n - 2, o.x - 1, -1):
		t.append([x, o.y + n - 1])
	for y in range(o.y + n - 2, o.y, -1):
		t.append([o.x, y])
	return t


func _test_walls() -> void:
	print("Walls and gates")
	var w := _world(7)
	var pl := w.players[0]
	pl.res = [5000 * Fx.ONE, 5000 * Fx.ONE, 5000 * Fx.ONE]
	var vills := _units_of(w, 0, Defs.U_VILLAGER)
	var mid := Vector2i(w.map.width / 2, w.map.height / 2)
	var o := _open_square(w, mid.x - 6, mid.y - 6, 13)
	check(o.x >= 0, "found open ground for a walled square")
	# Lay a straight wall first: posts and segments.
	var line: Array = []
	for x in range(o.x + 2, o.x + 11):
		line.append([x, o.y + 1])
	var w0 := pl.res[1]
	w.queue_command({"t": "wall", "p": 0, "u": [vills[0]], "tiles": line}, w.tick)
	_run(w, 2)
	var placed: Array[int] = []
	for t: Array in line:
		var k := w.map.idx(int(t[0]), int(t[1]))
		if w.wall_tiles.has(k):
			placed.append(w.wall_tiles[k])
	check(placed.size() == 9, "a 9-tile wall line is laid (%d)" % placed.size())
	check((w0 - pl.res[1]) / Fx.ONE == 9 * 8, "walls cost 8 wood a tile")
	var posts := 0
	for b in placed:
		if w.e_flags[b] & SimWorld.F_POST:
			posts += 1
	check(posts == 3, "posts at both ends and every 4th tile (%d)" % posts)
	check(w.wall_segment(placed[1]).size() == 3, "the stretch between two posts is one segment")
	_run(w, 9 * 32 + 500)
	var built := 0
	for b in placed:
		if w.e_alive[b] == 1 and w.e_state[b] == SimWorld.BS_ACTIVE:
			built += 1
	check(built == 9, "one Settler builds the whole line, tile after tile (%d)" % built)
	for b in placed:
		w._kill(b)
	w._cleanup_dead()
	# A finished ring of wall around a pen, with one unit of each side.
	var ring := _ring_tiles(Vector2i(o.x + 2, o.y + 2), 9)
	w.queue_command({"t": "wall", "p": 0, "u": [vills[0]], "tiles": ring}, w.tick)
	_run(w, 2)
	var ring_ids: Array[int] = []
	for t: Array in ring:
		var k := w.map.idx(int(t[0]), int(t[1]))
		if w.wall_tiles.has(k):
			var b: int = w.wall_tiles[k]
			ring_ids.append(b)
			w.e_state[b] = SimWorld.BS_ACTIVE
			w.e_hp[b] = w.e_maxhp[b]
	check(ring_ids.size() == ring.size(), "the ring is complete (%d tiles)" % ring_ids.size())
	var inside := Vector2i(o.x + 6, o.y + 6)
	var outside := Vector2i(o.x + 6, o.y + 14)
	var mine := w.add_unit(0, Defs.U_FUSILIER, inside.x * Fx.ONE + Fx.HALF, inside.y * Fx.ONE + Fx.HALF)
	w.queue_command({"t": "move", "p": 0, "u": [mine], "x": outside.x * Fx.ONE, "y": outside.y * Fx.ONE}, w.tick)
	_run(w, 120)
	check(w.e_y[mine] / Fx.ONE < o.y + 11, "a closed wall keeps units in")
	# Make a gate on the south side and walk out through it.
	var south := w.wall_tiles[w.map.idx(o.x + 5, o.y + 10)] as int
	w.queue_command({"t": "gate", "p": 0, "e": south}, w.tick)
	_run(w, 2)
	check(w.e_flags[south] & SimWorld.F_GATE and w.wall_segment(south).size() == 3, "the stretch between posts became a gate")
	w.queue_command({"t": "move", "p": 0, "u": [mine], "x": outside.x * Fx.ONE, "y": outside.y * Fx.ONE}, w.tick)
	_run(w, 160)
	check(w.e_y[mine] / Fx.ONE >= o.y + 11, "your units walk through your gate (y=%d)" % (w.e_y[mine] / Fx.ONE))
	# The enemy can't use it: a plain move stops outside.
	var foe := w.add_unit(1, Defs.U_FUSILIER, outside.x * Fx.ONE + Fx.HALF, (outside.y + 2) * Fx.ONE + Fx.HALF)
	w.e_stance[foe] = Defs.ST_STAND
	w.queue_command({"t": "move", "p": 1, "u": [foe], "x": inside.x * Fx.ONE, "y": inside.y * Fx.ONE}, w.tick)
	_run(w, 160)
	check(w.e_y[foe] / Fx.ONE > o.y + 10, "enemies can't walk through your gate")
	# Close it again; then an enemy attack-move breaks through the wall.
	w.queue_command({"t": "gate", "p": 0, "e": south, "on": 0}, w.tick)
	_run(w, 2)
	check(not (w.e_flags[south] & SimWorld.F_GATE) and not w.gate_tiles.has(w.map.idx(o.x + 5, o.y + 10)), "the gate turns back into wall")
	w._kill(mine)
	var army: Array[int] = []
	for k in 4:
		army.append(w.add_unit(1, Defs.U_PIKEGUARD, (outside.x + k - 2) * Fx.ONE + Fx.HALF, (outside.y + 3) * Fx.ONE + Fx.HALF))
	w.queue_command({"t": "move", "p": 1, "u": army, "x": inside.x * Fx.ONE + Fx.HALF, "y": inside.y * Fx.ONE + Fx.HALF, "am": 1}, w.tick)
	var walls0 := ring_ids.size()
	var got_in := false
	for _s in 60:
		_run(w, 20)
		for a in army:
			if w.e_alive[a] == 1 and absi(w.e_x[a] / Fx.ONE - inside.x) <= 3 and absi(w.e_y[a] / Fx.ONE - inside.y) <= 3:
				got_in = true
		if got_in:
			break
	var left := 0
	for b in ring_ids:
		if w.e_alive[b] == 1:
			left += 1
	check(left < walls0, "attackers knock down part of the wall (%d of %d left)" % [left, walls0])
	check(got_in, "and get inside")
	# Units on auto-attack ignore walls.
	# Diagonal walls: a diamond of corner-to-corner pieces still holds.
	var w3 := _world(7)
	w3.players[0].res = [5000 * Fx.ONE, 5000 * Fx.ONE, 5000 * Fx.ONE]
	var v3 := _units_of(w3, 0, Defs.U_VILLAGER)
	var c3 := _open_square(w3, w3.map.width / 2 - 6, w3.map.height / 2 - 6, 13) + Vector2i(6, 6)
	var diamond: Array = []
	for k in 4:
		var a0 := [Vector2i(0, -5), Vector2i(5, 0), Vector2i(0, 5), Vector2i(-5, 0)][k] as Vector2i
		var b0 := [Vector2i(5, 0), Vector2i(0, 5), Vector2i(-5, 0), Vector2i(0, -5)][k] as Vector2i
		for t: Array in load("res://view/main.gd").wall_line(c3 + a0, c3 + b0):
			if diamond.is_empty() or diamond[diamond.size() - 1] != t:
				diamond.append(t)
	diamond.pop_back()
	w3.queue_command({"t": "wall", "p": 0, "u": [v3[0]], "tiles": diamond}, w3.tick)
	_run(w3, 2)
	var dn := 0
	for k in w3.wall_tiles:
		var b: int = w3.wall_tiles[k]
		w3.e_state[b] = SimWorld.BS_ACTIVE
		w3.e_hp[b] = w3.e_maxhp[b]
		dn += 1
	check(dn == 20, "a diamond of diagonal wall is 20 pieces (%d)" % dn)
	var pen := w3.add_unit(0, Defs.U_FUSILIER, c3.x * Fx.ONE + Fx.HALF, c3.y * Fx.ONE + Fx.HALF)
	for target in [Vector2i(8, 8), Vector2i(-8, 8), Vector2i(8, -8), Vector2i(0, 9)]:
		w3.queue_command({"t": "move", "p": 0, "u": [pen], "x": (c3.x + target.x) * Fx.ONE, "y": (c3.y + target.y) * Fx.ONE}, w3.tick)
		_run(w3, 120)
	var out3 := absi(w3.e_x[pen] / Fx.ONE - c3.x) + absi(w3.e_y[pen] / Fx.ONE - c3.y)
	check(out3 < 5, "units can't slip between diagonal pieces (%d tiles from the middle)" % out3)
	# A Hard AI lays a palisade across the approach and gates it.
	var w2 := _world(9)
	var ai := SkirmishAI.new(1, 5, SkirmishAI.HARD)
	var p1 := w2.players[1]
	p1.age = 2
	p1.res = [3000 * Fx.ONE, 3000 * Fx.ONE, 3000 * Fx.ONE]
	_run(w2, 900, [ai])
	var aiw := 0
	var aig := 0
	for k in w2.wall_tiles:
		var b: int = w2.wall_tiles[k]
		if w2.e_owner[b] == 1:
			aiw += 1
			if w2.e_flags[b] & SimWorld.F_GATE:
				aig += 1
	check(aiw >= 8, "a Hard AI builds a palisade line (%d pieces)" % aiw)
	check(aig >= 1, "and puts a gate in it (%d)" % aig)
	check(w.find_enemy(1, w.e_x[ring_ids[0]], w.e_y[ring_ids[0]], 2000) == SimWorld.NO_ID or w.e_type[w.find_enemy(1, w.e_x[ring_ids[0]], w.e_y[ring_ids[0]], 2000)] != Defs.B_WALL,
		"idle units don't auto-target walls")


func _test_work_spots() -> void:
	print("Work spots")
	var w := _world(7)
	var vills := _units_of(w, 0, Defs.U_VILLAGER)
	var hall := w._first_hall(0)
	var mine := -1
	var md := 1 << 30
	for n in w.node_ids:
		if w.e_type[n] == Defs.N_MINE and w.dist_to(n, w.e_x[hall], w.e_y[hall]) < md:
			md = w.dist_to(n, w.e_x[hall], w.e_y[hall])
			mine = n
	w.queue_command({"t": "gather", "p": 0, "u": vills, "e": mine}, w.tick)
	_run(w, 400)
	var spots := {}
	var closest := 1 << 30
	for a in vills.size():
		var ws: Array = w.work_spot.get(vills[a], [])
		if not ws.is_empty():
			spots[int(ws[1])] = true
		for b in range(a + 1, vills.size()):
			closest = mini(closest, Fx.length(w.e_x[vills[a]] - w.e_x[vills[b]], w.e_y[vills[a]] - w.e_y[vills[b]]))
	check(spots.size() == vills.size(), "each of %d miners takes their own spot (%d)" % [vills.size(), spots.size()])
	check(closest > 400, "miners spread around the mine (closest pair %d milli-tiles apart)" % closest)
	var g0 := w.players[0].res[Defs.R_GOLD]
	_run(w, 20)
	check(w.players[0].res[Defs.R_GOLD] - g0 >= vills.size() * 20 * 40, "all of them are mining")

	# Ten Settlers sent to one deer don't all crowd it: once its spots are
	# taken, the rest move on to other deer nearby.
	var wd := _world(7)
	var deer := -1
	var hall_d := wd._first_hall(0)
	var dd := 1 << 30
	for n in wd.node_ids:
		if wd.e_type[n] == Defs.N_DEER and wd.dist_to(n, wd.e_x[hall_d], wd.e_y[hall_d]) < dd:
			dd = wd.dist_to(n, wd.e_x[hall_d], wd.e_y[hall_d])
			deer = n
	var hunters: Array[int] = []
	for k in 10:
		hunters.append(wd.add_unit(0, Defs.U_VILLAGER, wd.e_x[deer] + (k % 5 - 2) * 500, wd.e_y[deer] + 2500 + (k / 5) * 500))
	wd.queue_command({"t": "gather", "p": 0, "u": hunters, "e": deer}, wd.tick)
	_run(wd, 500)
	var on_first := 0
	var targets := {}
	var food0 := wd.players[0].res[Defs.R_FOOD]
	for hid in hunters:
		if wd.e_target[hid] == deer:
			on_first += 1
		if wd.e_task[hid] == SimWorld.TK_GATHER:
			targets[wd.e_target[hid]] = true
	check(on_first <= 5, "at most 5 Settlers on one deer (%d)" % on_first)
	check(targets.size() >= 2, "the rest spread to other deer (%d sources)" % targets.size())
	_run(wd, 100)
	check(wd.players[0].res[Defs.R_FOOD] - food0 > 10 * 1000 * 3, "and they all bring in food (+%d)" % ((wd.players[0].res[Defs.R_FOOD] - food0) / Fx.ONE))

	# Fields: ten farmers per Mill; the rest move on to a second Mill.
	var hall2 := w._first_hall(0)
	var s0 := w.map.starts[0]
	var o := _open_square(w, s0.x + 8, s0.y - 12, 5)
	var o2 := _open_square(w, s0.x - 14, s0.y + 8, 5)
	var mill := w.add_building(0, Defs.B_MILL, o.x + 1, o.y + 1, true)
	var mill2 := w.add_building(0, Defs.B_MILL, o2.x + 1, o2.y + 1, true)
	check(not w.can_place(0, Defs.B_HOUSE, o.x, o.y), "nothing can be built on a Mill's fields")
	var farmers: Array[int] = []
	for k in 12:
		farmers.append(w.add_unit(0, Defs.U_VILLAGER, w.e_x[hall2] + (k % 4) * 600, w.e_y[hall2] + 3000 + (k / 4) * 600))
	w.queue_command({"t": "gather", "p": 0, "u": farmers, "e": mill}, w.tick)
	_run(w, 300)
	check(w.workers_on(mill) == SimWorld.FIELD_CAP, "a Mill takes ten farmers (%d)" % w.workers_on(mill))
	check(w.workers_on(mill2) == 2, "the other two go to the next Mill (%d)" % w.workers_on(mill2))
	var out := 0
	for f in farmers:
		if w.e_target[f] == mill and w.dist_to(mill, w.e_x[f], w.e_y[f]) >= 200:
			out += 1
	check(out == SimWorld.FIELD_CAP, "farmers work out in the fields, not against the walls (%d)" % out)


func _test_formations() -> void:
	print("Formations")
	var w := _world(7)
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == Defs.WILD:
			w._kill(i)
	var mid := Vector2i(w.map.width / 2, w.map.height / 2)
	var o := _open_square(w, mid.x - 10, mid.y - 10, 20)
	var base := Vector2i((o.x + 3) * Fx.ONE, (o.y + 3) * Fx.ONE)
	var army: Array[int] = []
	var kinds := [Defs.U_FUSILIER, Defs.U_FUSILIER, Defs.U_FUSILIER, Defs.U_FUSILIER, Defs.U_PIKEGUARD, Defs.U_PIKEGUARD,
		Defs.U_CUIRASSIER, Defs.U_CUIRASSIER, Defs.U_FIELD_GUN]
	for k in kinds.size():
		army.append(w.add_unit(0, kinds[k], base.x + (k % 3) * 700, base.y + (k / 3) * 700))
	var goal := Vector2i((o.x + 14) * Fx.ONE + Fx.HALF, (o.y + 14) * Fx.ONE + Fx.HALF)
	w.queue_command({"t": "move", "p": 0, "u": army, "x": goal.x, "y": goal.y}, w.tick)
	_run(w, 2)
	var od: SimWorld.MoveOrder = w.orders[w.e_order[army[0]]]
	check(od.slots.size() == army.size(), "every unit gets a place in the formation")
	check(od.speed == int(Defs.UNITS[Defs.U_FIELD_GUN]["speed"]), "the group marches at its slowest member's pace")
	# Half way, the cavalry is still with the infantry.
	_run(w, 40)
	var lead := Fx.length(w.e_x[army[6]] - w.e_x[army[0]], w.e_y[army[6]] - w.e_y[army[0]])
	check(lead < 3000, "cavalry keeps pace with the infantry (%d apart)" % lead)
	# On the way they hold the formation's shape around the marching point.
	check(od.marching, "the group marches as one (formed up first)")
	var in_place := 0
	for id in army:
		var sp2: Vector2i = od.slots[id]
		if Fx.length(od.ax + sp2.x - od.goal_x - w.e_x[id], od.ay + sp2.y - od.goal_y - w.e_y[id]) < 1500:
			in_place += 1
	check(in_place * 10 >= army.size() * 7, "most keep their place in the formation while marching (%d of %d)" % [in_place, army.size()])
	var travelled := Fx.length(od.ax - base.x, od.ay - base.y)
	check(travelled > 2 * Fx.ONE, "and the formation is on its way (%d milli-tiles)" % travelled)
	_run(w, 400)
	var at_slot := 0
	for id in army:
		var sp: Vector2i = od.slots[id]
		if Fx.length(w.e_x[id] - sp.x, w.e_y[id] - sp.y) < 300:
			at_slot += 1
	check(at_slot >= army.size() - 1, "units end up in their places (%d of %d)" % [at_slot, army.size()])
	var f := od.face
	var depth := func(id: int) -> int:
		var sp: Vector2i = od.slots[id]
		return (sp.x - goal.x) * f.x / 1000 + (sp.y - goal.y) * f.y / 1000
	var lat := func(id: int) -> int:
		var sp: Vector2i = od.slots[id]
		return absi((sp.x - goal.x) * -f.y / 1000 + (sp.y - goal.y) * f.x / 1000)
	check(depth.call(army[0]) > depth.call(army[4]), "musket line in front of the pikes")
	check(depth.call(army[8]) < depth.call(army[4]), "the gun at the back")
	check(lat.call(army[6]) > lat.call(army[0]) and lat.call(army[7]) > lat.call(army[1]), "cavalry on the wings")
	check(w.face_dir.has(army[0]), "units face the way they marched")
	# Loose: no places, everyone at their own pace.
	w.queue_command({"t": "formation", "p": 0, "f": 2}, w.tick)
	w.queue_command({"t": "move", "p": 0, "u": army, "x": base.x, "y": base.y}, w.tick)
	_run(w, 2)
	var od2: SimWorld.MoveOrder = w.orders[w.e_order[army[0]]]
	check(od2.slots.is_empty() and od2.speed == 0, "Loose formation keeps the old free movement")


func _test_map_types() -> void:
	print("Map types")
	for t in MapGen.COUNT:
		var m := MapGen.build(t, 112, 112, 5)
		var why: String = m.get_meta("fair")
		check(why == "", "%s comes out fair (%d tries%s)" % [MapGen.NAMES[t], m.get_meta("attempts"), "" if why == "" else ": " + why])
		var d := MapGen._dist(m, m.starts[0])
		check(d[m.starts[1].y * m.width + m.starts[1].x] >= 0, "%s: the bases are connected" % MapGen.NAMES[t])
		var w := SimWorld.new(m, 11)
		w.setup_skirmish(2, [])
		for _k in 20:
			w.step()
		check(w._first_hall(0) >= 0 and w._first_hall(1) >= 0, "%s: both Town Halls stand" % MapGen.NAMES[t])
	var a := MapGen.build(MapGen.RIVER, 112, 112, 9)
	var b := MapGen.build(MapGen.RIVER, 112, 112, 9)
	check(a.terrain == b.terrain and a.level == b.level and str(a.node_spawns) == str(b.node_spawns), "the same seed makes the same map")
	# Fords are slow, bridges and grass are not; cliffs block.
	var cliffs := 0
	var ford := Vector2i(-1, -1)
	for k in a.width * a.height:
		if a.terrain[k] == SimMap.T_CLIFF:
			cliffs += 1
		if a.terrain[k] == SimMap.T_FORD and ford.x < 0:
			ford = Vector2i(k % a.width, k / a.width)
	var hl := MapGen.build(MapGen.HIGHLANDS, 112, 112, 5)
	var hc := 0
	for k in hl.width * hl.height:
		if hl.terrain[k] == SimMap.T_CLIFF:
			hc += 1
			check(not hl.passable(k % hl.width, k / hl.width), "cliffs block movement") if hc == 1 else null
	check(hc > 100, "Highlands has cliffs round the plateaus (%d)" % hc)
	check(ford.x >= 0 and a.passable(ford.x, ford.y) and a.speed_pct(ford.x, ford.y) == SimMap.FORD_SPEED_PCT, "River Crossing has walkable, slow fords")
	var wr := SimWorld.new(a, 3)
	wr.setup_skirmish(2, [])
	var u := wr.add_unit(0, Defs.U_FUSILIER, ford.x * Fx.ONE + Fx.HALF, ford.y * Fx.ONE + Fx.HALF)
	var x0 := wr.e_x[u]
	var y0 := wr.e_y[u]
	wr.queue_command({"t": "move", "p": 0, "u": [u], "x": x0, "y": y0 + 3 * Fx.ONE}, wr.tick)
	wr.step()
	wr.step()
	var moved := Fx.length(wr.e_x[u] - x0, wr.e_y[u] - y0)
	check(moved > 0 and moved <= int(Defs.UNITS[Defs.U_FUSILIER]["speed"]) * 2 * 65 / 100, "units wade slowly through a ford (%d in 2 ticks)" % moved)
	# High ground: +2 tiles of sight.
	var hi := -1
	for k in hl.width * hl.height:
		if hl.level[k] >= 2 and hl.terrain[k] == SimMap.T_GRASS:
			hi = k
			break
	var wh := SimWorld.new(hl, 4)
	wh.setup_skirmish(2, [])
	var scout := wh.add_unit(0, Defs.U_FUSILIER, (hi % hl.width) * Fx.ONE + Fx.HALF, (hi / hl.width) * Fx.ONE + Fx.HALF)
	check(wh.sight_bonus(scout) == SimWorld.HIGH_GROUND_SIGHT, "units on high ground see further")


func _test_ground() -> void:
	print("Terrain heights and picking")
	var m := MapGen.build(MapGen.HIGHLANDS, 112, 112, 5)
	var t0 := Time.get_ticks_msec()
	Ground.build(m)
	var ms := Time.get_ticks_msec() - t0
	check(ms < 1500, "terrain heights build quickly (%d ms)" % ms)
	# Each base sits on its plateau, two levels up.
	var st: Vector2i = m.starts[0]
	var hy := Ground.at(st.x + 0.5, st.y + 0.5)
	check(absf(hy - m.level_at(st.x, st.y) * Ground.LEVEL_H) < 0.05, "a base stands at its plateau height (%.2f)" % hy)
	check(m.level_at(st.x, st.y) == 2, "Highlands bases are on level 2")
	# A ray from the camera lands back on the point it was aimed at, or on
	# a hill in front of it.
	var dir := Vector3(0.35, -0.8, 0.45).normalized()
	var rng := RandomNumberGenerator.new()
	rng.seed = 3
	var bad := 0
	for _k in 300:
		var p := Ground.pos(rng.randf_range(4, 108), rng.randf_range(4, 108))
		var o := p - dir * 60.0
		var hit := Ground.ray(o, dir)
		var near := hit.distance_to(p) < 0.08
		var before := (hit - o).length() < (p - o).length() and absf(hit.y - Ground.at(hit.x, hit.z)) < 0.05
		if not (near or before):
			bad += 1
	check(bad == 0, "picking rays land on the ground (%d misses)" % bad)
	# Bridges carry units over the river at deck height.
	var r := MapGen.build(MapGen.RIVER, 112, 112, 5)
	Ground.build(r)
	var deck_ok := false
	for k in r.width * r.height:
		if r.terrain[k] == SimMap.T_BRIDGE:
			deck_ok = absf(Ground.at(k % r.width + 0.5, k / r.width + 0.5) - Ground.DECK_Y) < 0.001
			break
	check(deck_ok, "bridge tiles stand at deck height")
	var ford_low := true
	for k in r.width * r.height:
		if r.terrain[k] == SimMap.T_FORD and Ground.at(k % r.width + 0.5, k / r.width + 0.5) > Ground.WATER_Y:
			ford_low = false
	check(ford_low, "units in a ford wade below the water line")
	# Flat legacy maps stay flat away from water.
	var flat := SimMap.generate(64, 64, 9, SimMap.BIOME_VERDANT)
	Ground.build(flat)
	var st2: Vector2i = flat.starts[0]
	check(absf(Ground.at(st2.x + 0.5, st2.y + 0.5)) < 0.001, "flat maps keep the ground at zero")
	Ground.w = 0


func _test_wildlife() -> void:
	print("Wildlife")
	var want := {MapGen.EXPANSE: [Defs.N_DEER, Defs.N_TURKEY], MapGen.PRAIRIE: [Defs.N_BISON, Defs.N_TURKEY],
		MapGen.FROZEN: [Defs.N_CARIBOU, Defs.N_MOOSE]}
	for t: int in want:
		var m := MapGen.build(t, 112, 112, 5)
		var kinds := {}
		for sp: Array in m.node_spawns:
			kinds[int(sp[0])] = true
		var ok := true
		for k: int in want[t]:
			ok = ok and kinds.has(k)
		check(ok, "%s has its own game animals" % MapGen.NAMES[t])
	check(int(Defs.NODES[Defs.N_BISON]["amount"]) == 800 and int(Defs.NODES[Defs.N_TURKEY]["amount"]) == 200,
		"a bison carries 800 food, a turkey 200")
	# A Settler hunts a bison like an elk: shoots it, then butchers it.
	var m2 := MapGen.build(MapGen.PRAIRIE, 112, 112, 5)
	var w := SimWorld.new(m2, 7)
	w.setup_skirmish(2, [0, 1], [Defs.FACTIONS[0]["deck"], Defs.FACTIONS[1]["deck"]])
	var hall := w._first_hall(0)
	var bison := -1
	var bd := 1 << 60
	for n in w.node_ids:
		if w.e_type[n] == Defs.N_BISON and w.dist_to(n, w.e_x[hall], w.e_y[hall]) < bd:
			bd = w.dist_to(n, w.e_x[hall], w.e_y[hall])
			bison = n
	var v := -1
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_owner[i] == 0 and w.e_kind[i] == Defs.K_UNIT and Defs.is_villager(w.e_type[i]):
			v = i
			break
	w.queue_command({"t": "gather", "p": 0, "u": [v], "e": bison}, w.tick)
	var food0: int = w.players[0].res[0]
	for _k in 900:
		w.step()
	check(w.e_state[bison] == SimWorld.HUNT_DOWN and w.players[0].res[0] > food0, "a Settler hunts a bison and brings back food")
	# Wolf packs patrol their loop; bears keep to their grove.
	var wolves: Array = w.prowl.keys()
	check(wolves.size() >= 6, "wolf packs roam the map (%d wolves)" % wolves.size())
	var bears := 0
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_owner[i] == Defs.WILD and w.e_type[i] == Defs.U_BEAR and not w.prowl.has(i):
			bears += 1
	check(bears >= 2, "a bear guards a berry grove on each side")
	var wf: int = wolves[0]
	var x0 := w.e_x[wf]
	var y0 := w.e_y[wf]
	var far := 0
	for _k in 1500:
		w.step()
		far = maxi(far, Fx.length(w.e_x[wf] - x0, w.e_y[wf] - y0))
	check(far > 6000, "a wolf pack moves along its loop (%.1f tiles)" % (far / 1000.0))
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_owner[i] == Defs.WILD and w.prowl.has(i):
			var dmin := 1 << 60
			for st: Vector2i in w.map.starts:
				dmin = mini(dmin, Fx.length(w.e_x[i] - st.x * Fx.ONE, w.e_y[i] - st.y * Fx.ONE))
			if dmin < 18000:
				far = -1
	check(far >= 0, "wolves keep well away from the bases")
	# A wolf attacks a Settler that wanders into its range.
	var lone := w.e_x[wf] / Fx.ONE
	var spot := w.map.nearest_passable(lone + 2, w.e_y[wf] / Fx.ONE)
	w.queue_command({"t": "spawn", "p": 0, "n": 1, "x": spot.x, "y": spot.y, "ut": Defs.U_VILLAGER}, w.tick)
	var bitten := false
	for _k in 120:
		w.step()
		for ev: Array in w.events:
			if ev[0] == "shot" and w.e_owner[int(ev[1])] == Defs.WILD and w.e_kind[int(ev[2])] == Defs.K_UNIT and w.e_owner[int(ev[2])] == 0:
				bitten = true
	check(bitten, "a wolf attacks a Settler that comes too close")
	# Aether-touched guardians keep the richest treasures.
	var found := false
	for t in [MapGen.EXPANSE, MapGen.HIGHLANDS, MapGen.FROZEN]:
		var m3 := MapGen.build(t, 144, 144, 3)
		var w3 := SimWorld.new(m3, 3)
		w3.setup_skirmish(2, [0, 1], [Defs.FACTIONS[0]["deck"], Defs.FACTIONS[1]["deck"]])
		for i in w3.entity_count:
			if w3.e_alive[i] == 1 and (w3.e_type[i] == Defs.U_GLOWSTAG or w3.e_type[i] == Defs.U_CRYSTALBACK) and w3.e_kind[i] == Defs.K_UNIT:
				found = true
	check(found, "Glowstags and Crystalbacks guard the richest treasures")
	# Saves keep the packs on their loops.
	var data := SaveGame.capture(w, [])
	var w2: SimWorld = SaveGame.restore(bytes_to_var(var_to_bytes(data)))["world"]
	for _k in 600:
		w.step()
		w2.step()
	check(w2.state_hash() == w.state_hash(), "a restored game keeps the wolves on the same loops")
