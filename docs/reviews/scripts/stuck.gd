extends SceneTree
func _init() -> void:
	var sd := 7
	var map := MapGen.build(0, 144, 144, sd)
	var w := SimWorld.new(map, sd * 7 + 3)
	w.use_threads = false
	w.setup_skirmish(2, [0, 1], [Defs.FACTIONS[0]["deck"], Defs.FACTIONS[1]["deck"]])
	var ais := [SkirmishAI.new(0, 4242, 2), SkirmishAI.new(1, 99, 1)]
	while w.tick < 8000:
		for ai in ais: ai.think(w)
		w.step()
		if w.tick in [6600, 6800, 7000, 7500, 8000]:
			for b in w.building_ids:
				if w.e_alive[b] == 1 and w.e_owner[b] == 0 and w.e_state[b] == SimWorld.BS_FOUNDATION and w.e_type[b] == Defs.B_HOUSE:
					print("t=", w.tick, " house at ", w.e_tx[b], ",", w.e_ty[b], " prog ", w.e_prog[b], " hp ", w.e_hp[b])
					for i in w.entity_count:
						if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_task[i] == SimWorld.TK_BUILD and w.e_target[i] == b:
							print("   builder ", i, " at ", w.e_x[i], ",", w.e_y[i], " mv=", w.e_mv[i], " dist=", w.dist_to(b, w.e_x[i], w.e_y[i]), " spot=", w.work_spot.get(i), " navfail=", w.nav_fail.get(i), " state=", w.e_state[i])
					if w.tick == 8000:
						for y in range(w.e_ty[b] - 4, w.e_ty[b] + 6):
							var row := ""
							for x in range(w.e_tx[b] - 5, w.e_tx[b] + 7):
								var t := w.map.get_tile(x, y)
								var ch := str(t)
								for i in w.entity_count:
									if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_x[i] / 1000 == x and w.e_y[i] / 1000 == y:
										ch = "u" if w.e_owner[i] == 0 else "E"
								row += ch
							print("   ", row)
	quit()
