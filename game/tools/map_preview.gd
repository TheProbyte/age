extends SceneTree
## Draws top-down previews of every map type (or one) and prints fairness
## stats:
##   godot --headless --path game -s res://tools/map_preview.gd -- --out=DIR [--size=144] [--seed=7] [--type=N]

const PX := 4


func _init() -> void:
	var out := "user://map_previews"
	var size := 144
	var seeds: Array[int] = [7]
	var types: Array[int] = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--size="):
			size = int(a.trim_prefix("--size="))
		elif a.begins_with("--seed="):
			seeds = []
			for v in a.trim_prefix("--seed=").split(","):
				seeds.append(int(v))
		elif a.begins_with("--type="):
			types.append(int(a.trim_prefix("--type=")))
	if types.is_empty():
		for t in MapGen.COUNT:
			types.append(t)
	DirAccess.make_dir_recursive_absolute(out)
	for t in types:
		for sd in seeds:
			var t0 := Time.get_ticks_msec()
			var m := MapGen.build(t, size, size, sd)
			var ms := Time.get_ticks_msec() - t0
			var img := draw(m)
			var path := out.path_join("map_%d_%d.png" % [t, sd])
			img.save_png(path)
			var counts := {}
			for k in m.width * m.height:
				counts[m.terrain[k]] = int(counts.get(m.terrain[k], 0)) + 1
			print("%-16s seed %d: %d ms, %d tries, fair: %s | cliffs %d fords %d bridges %d water %d forest %d | nodes %d treasures %d villages %d" % [
				MapGen.NAMES[t], sd, ms, m.get_meta("attempts"), "yes" if m.get_meta("fair") == "" else m.get_meta("fair"),
				counts.get(SimMap.T_CLIFF, 0), counts.get(SimMap.T_FORD, 0), counts.get(SimMap.T_BRIDGE, 0),
				counts.get(SimMap.T_WATER, 0), counts.get(SimMap.T_FOREST, 0), m.node_spawns.size(),
				m.treasure_spawns.size(), m.villages.size()])
	quit()


static func palette(biome: int) -> Dictionary:
	match biome:
		SimMap.BIOME_PRAIRIE:
			return {"grass": Color("c8c46a"), "forest": Color("6f7f3c"), "water": Color("5f8fae")}
		SimMap.BIOME_FROST:
			return {"grass": Color("e6ecef"), "forest": Color("4f6b5c"), "water": Color("7fa6c4")}
	return {"grass": Color("8fbf5a"), "forest": Color("3f6e32"), "water": Color("4f86b0")}


static func draw(m: SimMap) -> Image:
	var w := m.width
	var h := m.height
	var img := Image.create(w * PX, h * PX, false, Image.FORMAT_RGB8)
	var pal := palette(m.biome)
	for y in h:
		for x in w:
			var k := y * w + x
			var L := m.level[k]
			var t := m.terrain[k]
			var c: Color = pal["grass"]
			# Higher ground is lighter; light from the north-west shades slopes.
			c = c.darkened(0.22 - L * 0.11) if L < 2 else c.lightened((L - 2) * 0.16 + 0.06)
			var west := m.level_at(x - 1, y) + m.level_at(x, y - 1)
			var shade := (west - 2 * L) * 0.06
			c = c.darkened(clampf(shade, 0.0, 0.3)) if shade > 0 else c.lightened(clampf(-shade, 0.0, 0.15))
			match t:
				SimMap.T_FOREST:
					c = (pal["forest"] as Color).darkened(0.25).lightened(L * 0.04)
				SimMap.T_ROCK:
					c = Color("8d8a84").lightened(L * 0.04)
				SimMap.T_CLIFF:
					c = Color("4a3420")
				SimMap.T_WATER:
					c = pal["water"]
				SimMap.T_FORD:
					c = Color("9cc9d6")
				SimMap.T_BRIDGE:
					c = Color("9a6a36")
			img.fill_rect(Rect2i(x * PX, y * PX, PX, PX), c)
	for p in m.rail_path.size() - 1:
		_line(img, m.rail_path[p], m.rail_path[p + 1], Color("6b4a2a"))
	for sp: Array in m.node_spawns:
		var col := Color("d8433a") if sp[0] == Defs.N_BERRY else (Color("b98a52") if sp[0] == Defs.N_DEER else Color("f2c14e"))
		var sz: int = Defs.NODES[sp[0]]["size"]
		img.fill_rect(Rect2i(int(sp[1]) * PX, int(sp[2]) * PX, sz * PX, sz * PX), col)
	for tr: Array in m.treasure_spawns:
		img.fill_rect(Rect2i(int(tr[1]) * PX - 2, int(tr[2]) * PX - 2, PX + 4, PX + 4), Color("fff27a"))
	for v: Array in m.villages:
		img.fill_rect(Rect2i(int(v[1]) * PX, int(v[2]) * PX, 3 * PX, 3 * PX), Color("8b4fc4"))
	for s: Vector2i in m.well_sockets:
		img.fill_rect(Rect2i(s.x * PX, s.y * PX, 2 * PX, 2 * PX), Color("5ef2e0"))
	for s: Vector2i in m.rail_sockets:
		img.fill_rect(Rect2i(s.x * PX, s.y * PX, 2 * PX, 2 * PX), Color("3a2414"))
	for st: Vector2i in m.starts:
		for a in 48:
			var ang := TAU * a / 48.0
			var p := Vector2(st) * PX + Vector2(cos(ang), sin(ang)) * 4.5 * PX
			img.fill_rect(Rect2i(int(p.x) - 1, int(p.y) - 1, 3, 3), Color.WHITE)
		img.fill_rect(Rect2i((st.x - 1) * PX, (st.y - 1) * PX, 4 * PX, 4 * PX), Color("2a1a0c"))
	return img


static func _line(img: Image, a: Vector2i, b: Vector2i, col: Color) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y)) * PX
	for i in n + 1:
		var p := (Vector2(a) + Vector2(b - a) * (float(i) / maxi(n, 1))) * PX + Vector2(PX, PX) * 0.5
		if (i / 6) % 2 == 0:
			img.fill_rect(Rect2i(int(p.x) - 1, int(p.y) - 1, 3, 3), col)
