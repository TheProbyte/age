extends SceneTree
# Synthetic early rush: at tick T, N Steppe Musketeers (a plausible Age I force) appear 12 tiles from the AI hall and attack it.
func run(sd: int, d: int, t_rush: int, n: int, ut: int) -> void:
	var map := MapGen.build(0, 144, 144, sd)
	var w := SimWorld.new(map, sd * 7 + 3)
	w.use_threads = false
	w.setup_skirmish(2, [1, 0], [Defs.FACTIONS[1]["deck"], Defs.FACTIONS[0]["deck"]])
	var ai := SkirmishAI.new(1, w.rng.state ^ 0x5bd1e995, d)
	var hall := w._first_hall(1)
	var ids: Array[int] = []
	var vills_at := 0
	while w.tick < t_rush + 3000 and not w.game_over:
		ai.think(w); w.step()
		if w.tick == t_rush:
			var hx := w.e_x[hall] / 1000; var hy := w.e_y[hall] / 1000
			var t := w.map.nearest_passable(hx - 12, hy)
			w.queue_command({"t": "spawn", "p": 0, "n": n, "x": t.x, "y": t.y, "ut": ut}, w.tick)
			vills_at = w.count_units(1, Defs.U_VILLAGER)
		if w.tick == t_rush + 2:
			for i in w.entity_count:
				if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == 0 and w.e_type[i] == ut:
					ids.append(i)
			w.queue_command({"t": "attack", "p": 0, "u": ids, "e": hall}, w.tick)
	var alive := 0
	for i in ids:
		if w.e_alive[i] == 1 and w.e_hp[i] > 0: alive += 1
	print("RUSH seed=%d diff=%d pers=%s t=%d n=%d %s -> over=%s winner=%d at %d, rushers alive %d, AI vills %d->%d, hall hp %d" % [sd, d, SkirmishAI.PERSONALITY_NAMES[ai.personality], t_rush, n, Defs.UNITS[ut]["short"], w.game_over, w.winner, w.tick, alive, vills_at, w.count_units(1, Defs.U_VILLAGER), w.e_hp[hall] if w.e_alive[hall] == 1 else 0])
func _init() -> void:
	for sd in [3, 11, 42]:
		for d in [1, 2]:
			run(sd, d, 2400, 10, Defs.U_K_MUSKET)
			run(sd, d, 2400, 15, Defs.U_PIKEGUARD)
	quit()
