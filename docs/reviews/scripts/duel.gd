extends SceneTree
# Equal-cost duels on open ground: 3000 resources of A vs 3000 of B. Prints % of A's army value surviving minus B's.
const TYPES := [1, 2, 3, 4, 5, 6, 7, 15, 16, 17, 18, 19, 20, 9, 10, 21, 22]
func cost(ut: int) -> int:
	var c: Array = Defs.UNITS[ut]["cost"]
	return int(c[0]) + int(c[1]) + int(c[2]) + Defs.aether_cost(ut)
func duel(a: int, b: int) -> int:
	var map := SimMap.generate(144, 144, 7)
	var w := SimWorld.new(map, 5)
	w.use_threads = false
	w.setup_skirmish(2, [0, 1])
	var na := maxi(1, 3000 / cost(a)); var nb := maxi(1, 3000 / cost(b))
	w.queue_command({"t": "spawn", "p": 0, "n": na, "x": 64, "y": 72, "ut": a}, w.tick)
	w.queue_command({"t": "spawn", "p": 1, "n": nb, "x": 80, "y": 72, "ut": b}, w.tick)
	w.step()
	var ids := [[], []]
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] < 2 and (w.e_type[i] == a or w.e_type[i] == b) and not Defs.is_villager(w.e_type[i]) and w.e_type[i] != Defs.U_PATHFINDER:
			ids[w.e_owner[i]].append(i)
	w.queue_command({"t": "move", "p": 0, "u": ids[0], "x": 80000, "y": 72000, "am": 1}, w.tick)
	w.queue_command({"t": "move", "p": 1, "u": ids[1], "x": 64000, "y": 72000, "am": 1}, w.tick)
	var hp := [0, 0]
	for t in 1500:
		w.step()
		hp = [0, 0]
		for p in 2:
			for i in ids[p]:
				if w.e_alive[i] == 1 and w.e_hp[i] > 0: hp[p] += w.e_hp[i]
		if hp[0] == 0 or hp[1] == 0: break
	var ma: int = na * int(Defs.UNITS[a]["hp"]); var mb: int = nb * int(Defs.UNITS[b]["hp"])
	return hp[0] * 100 / ma - hp[1] * 100 / mb
func _init() -> void:
	var hdr := "%-10s" % "A\\B"
	for b in TYPES: hdr += "%7s" % (Defs.UNITS[b]["short"] as String).substr(0, 6)
	print(hdr + "    sum")
	for a in TYPES:
		var row := "%-10s" % (Defs.UNITS[a]["short"] as String).substr(0, 10)
		var sum := 0
		for b in TYPES:
			var r := 0 if a == b else duel(a, b)
			sum += r
			row += "%7d" % r
		print(row + "%7d" % sum)
	quit()
