class_name SaveGame
extends RefCounted
## Save/restore of a whole match: the full simulation state plus the AI's
## memory. Restoring is instant (no replay), and a restored game continues
## exactly as the original would have (tests check this with state hashes).

const VERSION := 4
const PATH := "user://autosave.save"

const WORLD_FIELDS: Array[String] = [
	"tick", "winner", "game_over", "entity_count",
	"e_alive", "e_kind", "e_owner", "e_type", "e_x", "e_y", "e_hp", "e_maxhp", "e_task", "e_mv",
	"e_state", "e_flags", "e_target", "e_tx", "e_ty", "e_cd", "e_order", "e_gx", "e_gy", "e_reach",
	"e_ax", "e_ay", "e_prog", "e_repath", "e_radius", "e_stance",
	"paths", "path_i", "queues", "rally", "repeat", "wall_tiles", "gate_tiles", "wall_seg", "next_wall_line", "breaching", "work_spot", "field_tiles", "face_dir", "hold_at", "nav_fail", "town_halls", "node_ids", "building_ids", "treasure_ids",
	"socket_ids", "treasure_guards", "prowl", "lodge_tribe", "village_tribe", "garrison", "garrison_prev", "work_prev", "treaty_until",
	"rail_level", "next_order_id", "pending", "_seq", "_deferred", "_snap_mask", "_snap_ver", "_snap_tick",
	"vis", "explored", "seen_buildings",
]
const PLAYER_FIELDS: Array[String] = [
	"id", "faction", "res", "age", "aging_left", "aging_minister", "aging_hall", "pop", "pop_cap",
	"renown", "ships_sent", "deck", "used", "ship_card", "ship_tick", "gather_pct", "buffs", "bstat", "formation",
	"bld_hp_pct", "defeated", "kills", "losses", "gathered", "tribes", "treasures", "hero", "aether",
	"techs", "prices", "surged", "volley_cd", "repair_acc", "hall_gone", "hall_prog",
]
const AI_FIELDS: Array[String] = ["p", "difficulty", "period", "wave", "last_attack", "personality",
	"scout", "known_enemy_hall", "retreating", "seen_mix", "belled", "art_bonus", "hall_hp_at_wave", "wall_state",
	"found_seen", "raid_n", "food_fail", "_rebalanced"]


static func _set_prop(obj: Object, name: String, value: Variant) -> void:
	var cur: Variant = obj.get(name)
	if cur is Array and value is Array:
		(cur as Array).assign(value)
	else:
		obj.set(name, value)


static func capture(w: SimWorld, ais: Array, extra: Dictionary = {}) -> Dictionary:
	var d := {"version": VERSION}
	var m := w.map
	d["map"] = {"w": m.width, "h": m.height, "seed": m.map_seed, "biome": m.biome, "type": m.map_type,
		"terrain": m.terrain, "wood": m.wood, "version": m.version}
	var wd := {}
	for f in WORLD_FIELDS:
		wd[f] = w.get(f)
	wd["rng"] = w.rng.state
	# Only the last few map snapshots matter (moves use tick - 1).
	var masks: Array = (wd["_snap_mask"] as Array).duplicate()
	var ticks: PackedInt32Array = (wd["_snap_tick"] as PackedInt32Array).duplicate()
	for k in ticks.size():
		if ticks[k] < w.tick - 4:
			ticks[k] = -1
			masks[k] = null
	wd["_snap_mask"] = masks
	wd["_snap_tick"] = ticks
	var orders := {}
	for oid in w.orders:
		var o: SimWorld.MoveOrder = w.orders[oid]
		var ox := {"slots": o.slots, "face": o.face, "speed": o.speed, "front": o.front_d,
			"march": [o.marching, o.ax, o.ay, o.mspeed, o.wait]}
		if o.breach != null:
			ox["breach"] = [o.breach.goal, o.breach.dir, o.breach.version]
		var od := [o.goal_x, o.goal_y, o.arrive_r, o.refs, o.field.goal, o.field.dir, o.field.version, o.player, ox]
		orders[oid] = od
	wd["orders"] = orders
	d["world"] = wd
	var pls: Array = []
	for pl in w.players:
		var pd := {}
		for f in PLAYER_FIELDS:
			pd[f] = pl.get(f)
		pls.append(pd)
	d["players"] = pls
	var ad: Array = []
	for ai in ais:
		if ai == null:
			ad.append(null)
			continue
		var a := {"rng": (ai as SkirmishAI).rng.state}
		for f in AI_FIELDS:
			a[f] = (ai as Object).get(f)
		ad.append(a)
	d["ais"] = ad
	d["extra"] = extra
	return d


static func restore(d: Dictionary) -> Dictionary:
	var md: Dictionary = d["map"]
	var mtype := int(md.get("type", -1))
	var m: SimMap
	if mtype >= 0:
		m = MapGen.build(mtype, int(md["w"]), int(md["h"]), int(md["seed"]))
	else:
		m = SimMap.generate(int(md["w"]), int(md["h"]), int(md["seed"]), int(md["biome"]))
	m.terrain = md["terrain"]
	m.wood = md["wood"]
	m.version = int(md["version"])
	m.rebuild_neighbors()
	var wd: Dictionary = d["world"]
	var w := SimWorld.new(m, 1)
	w.rng.state = int(wd["rng"])
	for f in WORLD_FIELDS:
		if wd.has(f): # saves from older versions lack newer fields
			_set_prop(w, f, wd[f])
	for pd: Dictionary in d["players"]:
		var pl := SimWorld.Player.new()
		for f in PLAYER_FIELDS:
			if pd.has(f): # saves from older versions lack newer fields
				_set_prop(pl, f, pd[f])
		w.players.append(pl)
	for oid in wd["orders"]:
		var od: Array = wd["orders"][oid]
		var o := SimWorld.MoveOrder.new()
		o.id = int(oid)
		o.goal_x = od[0]
		o.goal_y = od[1]
		o.arrive_r = od[2]
		o.refs = od[3]
		var f := FlowField.new()
		f.goal = od[4]
		f.dir = od[5]
		f.version = od[6]
		f.width = m.width
		f.height = m.height
		f.ready = true
		o.field = f
		o.player = int(od[7])
		var ex: Dictionary = od[8]
		o.slots = ex["slots"]
		o.face = ex["face"]
		o.speed = int(ex["speed"])
		o.front_d = int(ex["front"])
		if ex.has("march"):
			var mr: Array = ex["march"]
			o.marching = bool(mr[0])
			o.ax = int(mr[1])
			o.ay = int(mr[2])
			o.mspeed = int(mr[3])
			o.wait = int(mr[4])
		if ex.has("breach"):
			var bd: Array = ex["breach"]
			var bf := FlowField.new()
			bf.goal = bd[0]
			bf.dir = bd[1]
			bf.version = bd[2]
			bf.width = m.width
			bf.height = m.height
			bf.ready = true
			o.breach = bf
		w.orders[o.id] = o
	w.restore_runtime()
	var ais: Array = []
	for a in d["ais"]:
		if a == null:
			ais.append(null)
			continue
		var ai := SkirmishAI.new(int(a["p"]), 1, int(a["difficulty"]))
		ai.rng.state = int(a["rng"])
		for f in AI_FIELDS:
			if a.has(f):
				_set_prop(ai, f, a[f])
		ais.append(ai)
	return {"world": w, "ais": ais, "extra": d.get("extra", {})}


static func write(data: Dictionary, path: String = PATH) -> bool:
	var fa := FileAccess.open(path, FileAccess.WRITE)
	if fa == null:
		return false
	fa.store_var(data)
	fa.close()
	return true


static func read(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var fa := FileAccess.open(path, FileAccess.READ)
	if fa == null:
		return {}
	var v: Variant = fa.get_var()
	fa.close()
	if v is Dictionary and int((v as Dictionary).get("version", 0)) == VERSION:
		return v
	return {}


static func exists(path: String = PATH) -> bool:
	return not read(path).is_empty()


static func delete(path: String = PATH) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
