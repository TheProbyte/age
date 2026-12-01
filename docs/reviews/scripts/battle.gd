extends SceneTree
func run(sd: int, mt: int, swap: bool, diff: int = -1) -> void:
	var map := MapGen.build(mt, 144, 144, sd)
	var w := SimWorld.new(map, sd * 7 + 3)
	w.use_threads = false
	w.setup_skirmish(2, [0, 1])
	var mx := 72; var my := 72
	var army := [[Defs.U_FUSILIER, 10], [Defs.U_CHASSEUR, 6], [Defs.U_CUIRASSIER, 4], [Defs.U_FIELD_GUN, 2]]
	for p in 2:
		var left := (p == 0) != swap
		var sx := mx - 9 if left else mx + 9
		for k in army.size():
			w.queue_command({"t": "spawn", "p": p, "n": army[k][1], "x": sx + (k - 1) * (2 if left else -2), "y": my - 3 + k * 2, "ut": army[k][0]}, w.tick)
	w.step()
	for p in 2:
		var left := (p == 0) != swap
		var ids: Array[int] = []
		for i in w.entity_count:
			if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == p and not Defs.is_villager(w.e_type[i]) and w.e_type[i] != Defs.U_PATHFINDER:
				ids.append(i)
		w.queue_command({"t": "move", "p": p, "u": ids, "x": (mx + (6 if left else -6)) * 1000, "y": my * 1000, "am": 1}, w.tick)
	var s := "seed %d map %d swap %s:" % [sd, mt, swap]
	var ai: SkirmishAI = SkirmishAI.new(1, w.rng.state ^ 0x5bd1e995, diff) if diff >= 0 else null
	s += ' ai=%d' % diff
	for t in 900:
		if ai != null: ai.think(w)
		w.step()
		if t % 150 == 149:
			var c := [0, 0]
			for i in w.entity_count:
				if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] < 2 and not Defs.is_villager(w.e_type[i]) and w.e_type[i] != Defs.U_PATHFINDER and w.e_hp[i] > 0:
					c[w.e_owner[i]] += 1
			s += " t%d %d-%d" % [t + 1, c[0], c[1]]
	print(s)
func _init() -> void:
	for sd in [7, 3, 11]:
		run(sd, 0, false)
		run(sd, 0, false, 0)
		run(sd, 0, false, 1)
		run(sd, 0, false, 2)
	quit()
