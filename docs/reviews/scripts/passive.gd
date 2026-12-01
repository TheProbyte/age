extends SceneTree
# AI as P1 against a player who does nothing. args: seed difficulty aifaction
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[0]); var d := int(a[1]); var f := int(a[2])
	var map := MapGen.build(0, 144, 144, sd)
	var w := SimWorld.new(map, sd * 7 + 3)
	w.use_threads = false
	w.setup_skirmish(2, [1 - f, f], [Defs.FACTIONS[1 - f]["deck"], Defs.FACTIONS[f]["deck"]])
	var ai := SkirmishAI.new(1, w.rng.state ^ 0x5bd1e995, d)
	var hall := w._first_hall(0)
	var first := -1; var n_first := 0
	var hx := w.e_x[hall]; var hy := w.e_y[hall]
	while w.tick < 30000 and not w.game_over:
		ai.think(w); w.step()
		if first < 0 and w.tick % 20 == 0:
			var n := 0
			for i in w.entity_count:
				if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == 1 and w.e_type[i] != Defs.U_PATHFINDER and not Defs.is_villager(w.e_type[i]) and Fx.length(w.e_x[i] - hx, w.e_y[i] - hy) < 20000:
					n += 1
			if n > 0: first = w.tick; n_first = n
	var pl := w.players[1]
	print("PASSIVE seed=%d diff=%d aifaction=%d pers=%s firstEnemyAtBase=%d (%d units) end=%d winner=%d aiAge=%d aiVills=%d aiWaves=%d" % [sd, d, f, SkirmishAI.PERSONALITY_NAMES[ai.personality], first, n_first, w.tick, w.winner if w.game_over else -9, pl.age, w.count_units(1, w.villager_type(1)), ai.wave])
	quit()
