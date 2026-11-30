class_name SimMap
extends RefCounted
## Tile grid used by the simulation: terrain, passability, and wood in trees.
## Maps are mirrored left/right so both players get a fair start.

const T_GRASS := 0
const T_FOREST := 1
const T_ROCK := 2
const T_BUILDING := 3
const T_NODE := 4 ## blocked by a resource node (berry bush, mine)
const T_WATER := 5
const T_GATE := 6 ## a gate: open to its owner only (see SimWorld.gate_tiles)
const T_CLIFF := 7 ## the drop between two height levels: blocks movement
const T_FORD := 8 ## shallow river crossing: walkable, but units move at 60%
const T_BRIDGE := 9 ## a bridge over deep water: walkable
## Tiles units can walk on (gates are handled by SimWorld per player).
const OPEN := [true, false, false, false, false, false, false, false, true, true]
const FORD_SPEED_PCT := 60

const BIOME_VERDANT := 0
const BIOME_PRAIRIE := 1
const BIOME_FROST := 2
const BIOME_NAMES: Array[String] = ["Verdant Forest", "Great Prairie", "Frost Pines"]

const START_CLEAR_RADIUS := 12

var width: int
var height: int
var terrain: PackedByteArray
var wood: PackedInt32Array ## milli-wood left in each forest tile
var starts: Array[Vector2i] = []
## Resource spawns: [node type, tile x, tile y] (top-left tile).
var node_spawns: Array = []
## Treasure spawns: [treasure type, tile x, tile y].
var treasure_spawns: Array = []
## Wild predators: [unit type, tile x, tile y, patrol route (Array[Vector2i],
## empty for a lair-keeper)].
var predators: Array = []
## Native villages: [tribe, village tx, ty, socket tx, ty].
var villages: Array = []
## Aether Rail polyline (tile coordinates) and station sockets (top-left).
var rail_path: Array[Vector2i] = []
var rail_sockets: Array[Vector2i] = []
## Aether well sockets (top-left of the 2x2 Well Tower footprint).
var well_sockets: Array[Vector2i] = []
var biome := BIOME_VERDANT
var map_seed := 0
## Map type from MapGen (-1: the original mirrored generator).
var map_type := -1
## Height level of each tile, 0 (lowest) to 3. Cliffs sit between levels.
var level := PackedByteArray()
## Bumped every time passability changes. Flow fields built on an older
## version are rebuilt.
var version: int = 0
## Per-tile bitmask of allowed moves (bit d = direction d of FlowField.DX/DY).
## Diagonals are only allowed when both adjacent straight tiles are open.
var nbr_mask := PackedByteArray()

const _DX: Array[int] = [1, 1, 0, -1, -1, -1, 0, 1]
const _DY: Array[int] = [0, 1, 1, 1, 0, -1, -1, -1]


func _init(w: int, h: int) -> void:
	width = w
	height = h
	terrain = PackedByteArray()
	terrain.resize(w * h)
	wood = PackedInt32Array()
	wood.resize(w * h)
	level = PackedByteArray()
	level.resize(w * h)


func idx(x: int, y: int) -> int:
	return y * width + x


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height


func passable(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height and OPEN[terrain[y * width + x]]


## Movement speed on a tile, in percent (fords are slow).
func speed_pct(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= width or y >= height:
		return 100
	return FORD_SPEED_PCT if terrain[y * width + x] == T_FORD else 100


func level_at(x: int, y: int) -> int:
	if x < 0 or y < 0 or x >= width or y >= height:
		return 0
	return level[y * width + x]


func passable_milli(px: int, py: int) -> bool:
	if px < 0 or py < 0:
		return false
	return passable(px / Fx.ONE, py / Fx.ONE)


func get_tile(x: int, y: int) -> int:
	return terrain[y * width + x]


func is_tree(x: int, y: int) -> bool:
	return in_bounds(x, y) and terrain[y * width + x] == T_FOREST and wood[y * width + x] > 0


## Changes a tile's terrain and keeps the neighbor masks and version current.
func set_tile(x: int, y: int, t: int) -> void:
	var i := idx(x, y)
	if terrain[i] == t:
		return
	var was_open: bool = OPEN[terrain[i]]
	terrain[i] = t
	if t == T_FOREST:
		wood[i] = Defs.TREE_WOOD * Fx.ONE
	elif t != T_FOREST:
		wood[i] = 0
	if was_open != OPEN[t]:
		refresh_neighbors(x - 1, y - 1, x + 1, y + 1)
		version += 1


## Sets every tile in a rect (inclusive) and refreshes once.
func set_rect(x0: int, y0: int, x1: int, y1: int, t: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if in_bounds(x, y):
				terrain[idx(x, y)] = t
				if t != T_FOREST:
					wood[idx(x, y)] = 0
	refresh_neighbors(x0 - 1, y0 - 1, x1 + 1, y1 + 1)
	version += 1


func rect_is(x0: int, y0: int, size: int, t: int) -> bool:
	for y in range(y0, y0 + size):
		for x in range(x0, x0 + size):
			if not in_bounds(x, y) or terrain[idx(x, y)] != t:
				return false
	return true


## Nearest passable tile to (x, y), searched in rings. Returns (-1, -1) if none.
func nearest_passable(x: int, y: int, max_r: int = 24) -> Vector2i:
	x = clampi(x, 0, width - 1)
	y = clampi(y, 0, height - 1)
	if passable(x, y):
		return Vector2i(x, y)
	for r in range(1, max_r + 1):
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				if passable(x + dx, y + dy):
					return Vector2i(x + dx, y + dy)
	return Vector2i(-1, -1)


func random_passable(rng: DetRng) -> Vector2i:
	for _i in 64:
		var x := rng.range_int(0, width)
		var y := rng.range_int(0, height)
		if passable(x, y):
			return Vector2i(x, y)
	return nearest_passable(width / 2, height / 2)


func refresh_neighbors(x0: int, y0: int, x1: int, y1: int) -> void:
	if nbr_mask.size() != width * height:
		nbr_mask.resize(width * height)
		x0 = 0
		y0 = 0
		x1 = width - 1
		y1 = height - 1
	for y in range(maxi(y0, 0), mini(y1, height - 1) + 1):
		for x in range(maxi(x0, 0), mini(x1, width - 1) + 1):
			var mask := 0
			if passable(x, y):
				for d in 8:
					var nx := x + _DX[d]
					var ny := y + _DY[d]
					if not passable(nx, ny):
						continue
					if (d & 1) == 1 and (not passable(nx, y) or not passable(x, ny)):
						continue
					mask |= 1 << d
			nbr_mask[y * width + x] = mask


## Rebuilds the whole neighbor table. Same result as refresh_neighbors over
## the full map, but works on a padded walkable grid with plain index math,
## which is several times faster (it runs once per generated map).
func rebuild_neighbors() -> void:
	var w := width
	var h := height
	var pw := w + 2
	var walk := PackedByteArray()
	walk.resize(pw * (h + 2))
	for y in h:
		var row := y * w
		var prow := (y + 1) * pw + 1
		for x in w:
			if OPEN[terrain[row + x]]:
				walk[prow + x] = 1
	var off := PackedInt32Array()
	for d in 8:
		off.append(_DY[d] * pw + _DX[d])
	nbr_mask.resize(w * h)
	for y in h:
		var row := y * w
		var prow := (y + 1) * pw + 1
		for x in w:
			var p := prow + x
			var mask := 0
			if walk[p] == 1:
				for d in 8:
					if walk[p + off[d]] == 0:
						continue
					if (d & 1) == 1 and (walk[p + _DX[d]] == 0 or walk[p + _DY[d] * pw] == 0):
						continue
					mask |= 1 << d
			nbr_mask[row + x] = mask


# --- Generation ---------------------------------------------------------------

func _circle(cx: int, cy: int, r: int, kind: int, rng: DetRng, max_x: int) -> void:
	for y in range(cy - r - 1, cy + r + 2):
		for x in range(cx - r - 1, mini(cx + r + 2, max_x)):
			if not in_bounds(x, y):
				continue
			var dx := x - cx
			var dy := y - cy
			var jitter := rng.range_int(0, r + 1) if rng != null else 0
			if dx * dx + dy * dy <= r * r + jitter:
				terrain[idx(x, y)] = kind


static func _mirror_x(x: int, size: int, w: int) -> int:
	return w - x - size


## Builds a deterministic, mirrored 2-player map from a seed.
static func generate(w: int, h: int, seed_value: int, p_biome: int = BIOME_VERDANT) -> SimMap:
	var m := SimMap.new(w, h)
	m.biome = p_biome
	m.map_seed = seed_value
	var rng := DetRng.new(seed_value)
	var half := w / 2
	var s0 := Vector2i(20, h / 2)
	m.starts = [s0, Vector2i(w - 1 - s0.x, s0.y)]
	var reserved: Array[Vector3i] = [Vector3i(s0.x, s0.y, START_CLEAR_RADIUS + 4)]

	# Forests and rocks on the left half; the right half is a mirror image.
	var blob_count := (half * h) / 330
	if p_biome == BIOME_PRAIRIE:
		blob_count = blob_count * 45 / 100
	for _b in blob_count:
		var cx := rng.range_int(0, half)
		var cy := rng.range_int(0, h)
		var is_rock := rng.chance(12)
		var r := rng.range_int(1, 3) if is_rock else rng.range_int(2, 6)
		m._circle(cx, cy, r, T_ROCK if is_rock else T_FOREST, rng, half)
	for y in h:
		for x in half:
			var edge := mini(mini(x, y), h - 1 - y)
			if edge < 2 or (edge < 4 and rng.chance(45)):
				m.terrain[m.idx(x, y)] = T_FOREST

	# Clear the base and keep a few woodlines close to it.
	m._circle(s0.x, s0.y, START_CLEAR_RADIUS, T_GRASS, null, half)
	m._circle(s0.x - 13, s0.y + 9, 4, T_FOREST, rng, half)
	m._circle(s0.x - 12, s0.y - 10, 3, T_FOREST, rng, half)
	m._circle(s0.x + 4, s0.y + 15, 3, T_FOREST, rng, half)
	# A lane between the bases and an open middle.
	for x in range(s0.x, half):
		for y in range(h / 2 - 3, h / 2 + 4):
			if m.terrain[m.idx(x, y)] == T_FOREST and (x + y) % 5 != 0:
				m.terrain[m.idx(x, y)] = T_GRASS
	m._circle(half, h / 2, 8, T_GRASS, null, half)

	# Aether Rail along the north edge, with two station sockets per side.
	var rail_left: Array[Vector2i] = [Vector2i(3, 15), Vector2i(26, 10), Vector2i(half - 1, 10)]
	m._clear_polyline(rail_left, 2, half)
	var socks_left: Array[Vector2i] = [Vector2i(16, 14), Vector2i(46, 12)]
	for sk in socks_left:
		m._clear_rect(sk.x - 1, sk.y - 1, sk.x + 2, sk.y + 2, half)
		reserved.append(Vector3i(sk.x + 1, sk.y + 1, 4))
	for pt in rail_left:
		reserved.append(Vector3i(pt.x, pt.y, 3))

	# Aether wells: one toward the middle, one on the flank.
	var wells_left: Array[Vector2i] = [Vector2i(half - 10, h / 2 + 16), Vector2i(30, h / 2 - 30)]
	for wl in wells_left:
		m._circle(wl.x + 1, wl.y + 1, 3, T_GRASS, null, half)
		reserved.append(Vector3i(wl.x + 1, wl.y + 1, 5))

	# Native villages: Antlered Nomads to the south, Hillforge Guild north.
	var vill_left := [[0, 34, h - 40], [1, 42, 32]]
	for v in vill_left:
		var vx: int = v[1]
		var vy: int = v[2]
		m._circle(vx + 2, vy + 1, 6, T_GRASS, null, half)
		m.villages.append([v[0], vx, vy, vx + 4, vy])
		reserved.append(Vector3i(vx + 2, vy + 1, 8))

	# Resources (left half; mirrored below).
	var spawns: Array = []
	var spawns_extra: Array = []
	for i in 5:
		spawns.append([Defs.N_BERRY, s0.x + 6 + (i % 3) * 2, s0.y - 8 - (i / 3) * 2])
	for i in 8:
		spawns.append([Defs.N_DEER, s0.x + 8 + (i % 4) * 2, s0.y + 8 + (i / 4) * 2])
	spawns.append([Defs.N_MINE, s0.x - 7, s0.y - 4])
	spawns.append([Defs.N_MINE, s0.x + 16, s0.y + 22])
	spawns.append([Defs.N_MINE, s0.x + 18, s0.y - 24])
	spawns.append([Defs.N_MINE, half - 2, h / 2 - 10])
	for k in 3:
		var pos := m._free_spot(rng, s0.x + 12, half - 8, 10, h - 10, reserved, 6)
		if pos.x < 0:
			continue
		reserved.append(Vector3i(pos.x + 2, pos.y + 1, 5))
		for i in 6:
			spawns.append([Defs.N_DEER, pos.x + (i % 3) * 2, pos.y + (i / 3) * 2])
	for k in 2:
		var pos := m._free_spot(rng, s0.x + 20, half - 6, 12, h - 14, reserved, 5)
		if pos.x >= 0:
			reserved.append(Vector3i(pos.x + 1, pos.y + 1, 4))
			spawns.append([Defs.N_MINE, pos.x, pos.y])

	# Lakes (impassable water), kept clear of lanes and features.
	var lakes := 2 if p_biome != BIOME_PRAIRIE else 1
	var lake_tiles: Array[Vector3i] = []
	for k in lakes:
		var pos := m._free_spot(rng, s0.x + 14, half - 6, 12, h - 12, reserved, 5)
		if pos.x < 0 or absi(pos.y - h / 2) < 7:
			continue
		var r := rng.range_int(3, 5)
		lake_tiles.append(Vector3i(pos.x, pos.y, r))
		reserved.append(Vector3i(pos.x, pos.y, r + 2))
	if p_biome == BIOME_PRAIRIE:
		for k in 2:
			var pos := m._free_spot(rng, s0.x + 12, half - 8, 10, h - 10, reserved, 6)
			if pos.x < 0:
				continue
			reserved.append(Vector3i(pos.x + 2, pos.y + 1, 5))
			for i in 6:
				spawns_extra.append([Defs.N_DEER, pos.x + (i % 3) * 2, pos.y + (i / 3) * 2])

	# Treasures: easier ones near home, richer ones further out.
	var tspawns: Array = []
	for k in 6:
		var pos := m._free_spot(rng, 6, half - 4, 8, h - 8, reserved, 6)
		if pos.x < 0:
			continue
		reserved.append(Vector3i(pos.x, pos.y, 5))
		var d := Vector2(pos - s0).length()
		var t: int
		if d < 34:
			t = rng.range_int(0, 2)
		elif d < 52:
			t = [2, 4][rng.range_int(0, 2)]
		else:
			t = [3, 5, 2][rng.range_int(0, 3)]
		tspawns.append([t, pos.x, pos.y])
		m._circle(pos.x, pos.y, 2, T_GRASS, null, half)

	spawns.append_array(spawns_extra)
	for lk in lake_tiles:
		for y in range(lk.y - lk.z - 1, lk.y + lk.z + 2):
			for x in range(lk.x - lk.z - 1, mini(lk.x + lk.z + 2, half)):
				if not m.in_bounds(x, y):
					continue
				var dx := x - lk.x
				var dy := y - lk.y
				if dx * dx + dy * dy <= lk.z * lk.z + rng.range_int(0, lk.z):
					m.terrain[m.idx(x, y)] = T_WATER

	# Clear land under and around each node.
	for sp in spawns:
		var nd: Dictionary = Defs.NODES[sp[0]]
		var sz: int = nd["size"]
		m._clear_rect(sp[1] - 1, sp[2] - 1, sp[1] + sz, sp[2] + sz, half)
	for v in m.villages:
		m._clear_rect(v[1] - 1, v[2] - 1, v[3] + 2, v[4] + 3, half)

	# Mirror the left half onto the right half.
	for y in h:
		for x in range(half, w):
			m.terrain[m.idx(x, y)] = m.terrain[m.idx(w - 1 - x, y)]

	m.node_spawns = []
	for sp in spawns:
		var sz: int = Defs.NODES[sp[0]]["size"]
		m.node_spawns.append([sp[0], sp[1], sp[2]])
		m.node_spawns.append([sp[0], _mirror_x(sp[1], sz, w), sp[2]])
	for t in tspawns:
		m.treasure_spawns.append([t[0], t[1], t[2]])
		m.treasure_spawns.append([t[0], w - 1 - t[1], t[2]])
	var vl := m.villages.duplicate()
	m.villages = []
	for v in vl:
		m.villages.append(v)
		m.villages.append([v[0], _mirror_x(v[1], 3, w), v[2], _mirror_x(v[3], 2, w), v[4]])
	m.rail_path = rail_left.duplicate()
	for k in range(rail_left.size() - 1, -1, -1):
		m.rail_path.append(Vector2i(w - 1 - rail_left[k].x, rail_left[k].y))
	m.well_sockets = wells_left.duplicate()
	for k in range(wells_left.size() - 1, -1, -1):
		m.well_sockets.append(Vector2i(_mirror_x(wells_left[k].x, 2, w), wells_left[k].y))
	m.rail_sockets = socks_left.duplicate()
	for k in range(socks_left.size() - 1, -1, -1):
		m.rail_sockets.append(Vector2i(_mirror_x(socks_left[k].x, 2, w), socks_left[k].y))

	for i in w * h:
		if m.terrain[i] == T_FOREST:
			m.wood[i] = Defs.TREE_WOOD * Fx.ONE

	m._remove_unreachable(s0 + Vector2i(3, 3))
	m.rebuild_neighbors()
	return m


func _clear_rect(x0: int, y0: int, x1: int, y1: int, max_x: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, mini(x1 + 1, max_x)):
			if in_bounds(x, y):
				terrain[idx(x, y)] = T_GRASS


func _clear_polyline(pts: Array[Vector2i], r: int, max_x: int) -> void:
	for k in pts.size() - 1:
		var a := pts[k]
		var b := pts[k + 1]
		var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for s in n + 1:
			var p := a + (b - a) * s / maxi(n, 1)
			_clear_rect(p.x - r, p.y - r, p.x + r, p.y + r, max_x)


## A random spot in a box that keeps `gap` tiles from every reserved circle.
func _free_spot(rng: DetRng, x0: int, x1: int, y0: int, y1: int, reserved: Array[Vector3i], gap: int) -> Vector2i:
	for _try in 40:
		var x := rng.range_int(x0, x1)
		var y := rng.range_int(y0, y1)
		var ok := true
		for r in reserved:
			var dx := x - r.x
			var dy := y - r.y
			if dx * dx + dy * dy < (r.z + gap) * (r.z + gap):
				ok = false
				break
		if ok:
			return Vector2i(x, y)
	return Vector2i(-1, -1)


## Fills grass that can't be reached from `from` with forest, so every open
## tile is connected and move orders always resolve.
func _remove_unreachable(from: Vector2i) -> void:
	var seen := PackedByteArray()
	seen.resize(width * height)
	var stack: Array[int] = [idx(from.x, from.y)]
	seen[idx(from.x, from.y)] = 1
	while not stack.is_empty():
		var t: int = stack.pop_back()
		var tx := t % width
		var ty := t / width
		for d in 4:
			var nx := tx + (1 if d == 0 else (-1 if d == 1 else 0))
			var ny := ty + (1 if d == 2 else (-1 if d == 3 else 0))
			if passable(nx, ny):
				var ni := idx(nx, ny)
				if seen[ni] == 0:
					seen[ni] = 1
					stack.append(ni)
	for i in width * height:
		if terrain[i] == T_GRASS and seen[i] == 0:
			terrain[i] = T_FOREST
			wood[i] = Defs.TREE_WOOD * Fx.ONE
