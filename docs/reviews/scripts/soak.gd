extends SceneTree
# args: maptype seed f0 f1 d0 d1 maxticks [size]
func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var mt := int(a[0]); var sd := int(a[1]); var f0 := int(a[2]); var f1 := int(a[3])
	var d0 := int(a[4]); var d1 := int(a[5]); var maxt := int(a[6])
	var size := int(a[7]) if a.size() > 7 else 144
	var map := MapGen.build(mt, size, size, sd)
	var w := SimWorld.new(map, sd * 7 + 3)
	w.use_threads = false
	w.setup_skirmish(2, [f0, f1], [Defs.FACTIONS[f0]["deck"], Defs.FACTIONS[f1]["deck"]])
	var ais := [SkirmishAI.new(0, sd * 3 + 1, d0), SkirmishAI.new(1, sd * 5 + 2, d1)]
	var age_t := [[0, 0, 0, 0], [0, 0, 0, 0]]
	var first_mil := [-1, -1]
	var first_kill := -1
	var idle_acc := [0, 0]; var samples := 0
	var float_acc := [0, 0]
	var peak_army := [0, 0]; var peak_vill := [0, 0]
	var trained := [{}, {}]
	var surged_t := [-1, -1]
	var hall_lost := [-1, -1]
	while w.tick < maxt and not w.game_over:
		for ai in ais: ai.think(w)
		w.step()
		for ev in w.events:
			if ev[0] == "trained" and ev.size() > 1:
				pass
		for p in 2:
			var pl := w.players[p]
			if age_t[p][pl.age] == 0 and pl.age > 1: age_t[p][pl.age] = w.tick
			if surged_t[p] < 0 and pl.surged: surged_t[p] = w.tick
		if first_kill < 0 and w.players[0].kills + w.players[1].kills > 0: first_kill = w.tick
		if w.tick % 100 == 0:
			samples += 1
			for p in 2:
				var idle := 0; var army := 0; var vil := 0
				for i in w.entity_count:
					if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == p and w.e_type[i] != Defs.U_PATHFINDER:
						if Defs.is_villager(w.e_type[i]):
							vil += 1
							if w.e_task[i] == SimWorld.TK_IDLE and w.e_state[i] == 0: idle += 1
						else:
							army += 1
							trained[p][w.e_type[i]] = maxi(int(trained[p].get(w.e_type[i], 0)), 0)
				idle_acc[p] += idle
				if army > 0 and first_mil[p] < 0: first_mil[p] = w.tick
				peak_army[p] = maxi(peak_army[p], army); peak_vill[p] = maxi(peak_vill[p], vil)
				float_acc[p] += int((w.players[p].res[0] + w.players[p].res[1] + w.players[p].res[2]) / 1000)
		if a.size() > 8 and w.tick % 3000 == 0:
			var s := "  t=%d" % (w.tick / 600)
			for p in 2:
				var pl := w.players[p]
				s += " | P%d age%d pop %d/%d res %d/%d/%d k%d l%d comp %s" % [p, pl.age, pl.pop, pl.pop_cap, pl.res[0]/1000, pl.res[1]/1000, pl.res[2]/1000, pl.kills, pl.losses, _comp(w, p)]
			print(s)
	var out := "RESULT map=%d seed=%d f=%d,%d d=%d,%d pers=%s,%s end=%d winner=%d" % [mt, sd, f0, f1, d0, d1,
		SkirmishAI.PERSONALITY_NAMES[ais[0].personality], SkirmishAI.PERSONALITY_NAMES[ais[1].personality], w.tick, w.winner if w.game_over else -9]
	for p in 2:
		var pl := w.players[p]
		out += " || P%d age=%d a2=%d a3=%d mil1=%d peakV=%d peakA=%d k=%d l=%d ships=%d gath=%d/%d/%d idleAvg=%.1f floatAvg=%d techs=%d tribes=%d treas=%d surged=%d aether=%d waves=%d halls=%d bld=%d comp=%s" % [p, pl.age, age_t[p][2], age_t[p][3], first_mil[p], peak_vill[p], peak_army[p], pl.kills, pl.losses, pl.ships_sent,
			pl.gathered[0]/1000, pl.gathered[1]/1000, pl.gathered[2]/1000, float(idle_acc[p]) / maxi(samples, 1), float_acc[p] / maxi(samples, 1), pl.techs.size(), pl.tribes.size(), pl.treasures, surged_t[p], pl.aether / 1000, ais[p].wave, w.count_buildings(p, Defs.B_TOWN_HALL), w.count_owned(p), _comp(w, p)]
	out += " firstkill=%d rail=%d" % [first_kill, w.rail_level]
	print(out)
	quit()

func _comp(w: SimWorld, p: int) -> String:
	var c := {}
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == p:
			var n: String = Defs.UNITS[w.e_type[i]]["short"]
			c[n] = int(c.get(n, 0)) + 1
	var s := ""
	for k in c: s += "%s:%d," % [k, c[k]]
	return "{" + s + "}"
