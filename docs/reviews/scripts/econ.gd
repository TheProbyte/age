extends SceneTree
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]); var d0 := int(a[1]); var maxt := int(a[2])
	var map := MapGen.build(0, 144, 144, sd)
	var w := SimWorld.new(map, sd * 7 + 3)
	w.use_threads = false
	w.setup_skirmish(2, [0, 1], [Defs.FACTIONS[0]["deck"], Defs.FACTIONS[1]["deck"]])
	var ais := [SkirmishAI.new(0, 4242, d0), SkirmishAI.new(1, 99, 1)]
	print("pers ", SkirmishAI.PERSONALITY_NAMES[ais[0].personality])
	while w.tick < maxt and not w.game_over:
		for ai in ais: ai.think(w)
		w.step()
		if w.tick % 1000 == 0:
			var c := [0, 0, 0]; var idle := 0; var bld := 0; var n := 0
			for i in w.entity_count:
				if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == 0 and Defs.is_villager(w.e_type[i]):
					n += 1
					if w.e_task[i] == SimWorld.TK_GATHER:
						var src := w._gather_src(i)
						if src >= 0: c[Defs.SRC_RES[src]] += 1
					elif w.e_task[i] == SimWorld.TK_IDLE: idle += 1
					elif w.e_task[i] == SimWorld.TK_BUILD: bld += 1
			var pl := w.players[0]
			print("t=%5d age%d vills=%d F/W/G=%d/%d/%d idle=%d build=%d res=%d/%d/%d mills=%d plant=%d foodnodes=%d army=%d pop %d/%d" % [w.tick, pl.age, n, c[0], c[1], c[2], idle, bld, pl.res[0]/1000, pl.res[1]/1000, pl.res[2]/1000, w.count_buildings(0, Defs.B_MILL), w.count_buildings(0, Defs.B_PLANTATION), ais[0]._food_nodes_left(w) if ais[0]._hall >= 0 else -1, w.count_units(0) - n - 1, pl.pop, pl.pop_cap] + _f(w))
	quit()
func _f(w: SimWorld) -> String:
	var s := ""
	for b in w.building_ids:
		if w.e_alive[b] == 1 and w.e_owner[b] == 0 and w.e_state[b] == SimWorld.BS_FOUNDATION:
			var nb := 0
			for i in w.entity_count:
				if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_task[i] == SimWorld.TK_BUILD and w.e_target[i] == b:
					nb += 1
			s += " [%s prog=%d/%d builders=%d at %d,%d hallDist=%d]" % [Defs.BUILDINGS[w.e_type[b]]["name"], w.e_prog[b], Defs.BUILDINGS[w.e_type[b]]["time"], nb, w.e_tx[b], w.e_ty[b], w.dist_to(b, w.e_x[w._first_hall(0)], w.e_y[w._first_hall(0)]) / 1000]
	return s

