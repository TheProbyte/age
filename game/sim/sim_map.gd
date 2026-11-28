class_name SimMap
extends RefCounted
## Tile grid used by the simulation: terrain, passability, and wood in trees.
## Maps are mirrored left/right so both players get a fair start.

const T_GRASS := 0
const T_FOREST := 1
const T_ROCK := 2
const T_BUILDING := 3
const T_NODE := 4 ## blocked by a resource node (berry bush, mine)

const START_CLEAR_RADIUS := 12

var width: int
var height: int
var terrain: PackedByteArray
var wood: PackedInt32Array ## milli-wood left in each forest tile
var starts: Array[Vector2i] = []
## Resource spawns: [node type, tile x, tile y] (top-left tile).
var node_spawns: Array = []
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


func idx(x: int, y: int) -> int:
	return y * width + x


func in_bounds(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height


func passable(x: int, y: int) -> bool:
	return x >= 0 and y >= 0 and x < width and y < height and terrain[y * width + x] == T_GRASS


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
	var was_open := terrain[i] == T_GRASS
	terrain[i] = t
	if t == T_FOREST:
		wood[i] = Defs.TREE_WOOD * Fx.ONE
	elif t != T_FOREST:
		wood[i] = 0
	if was_open != (t == T_GRASS):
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


func rebuild_neighbors() -> void:
	nbr_mask.resize(0)
	refresh_neighbors(0, 0, width - 1, height - 1)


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


## Builds a deterministic, mirrored 2-player map from a seed.
static func generate(w: int, h: int, seed_value: int) -> SimMap:
	var m := SimMap.new(w, h)
	var rng := DetRng.new(seed_value)
	var half := w / 2
	var s0 := Vector2i(20, h / 2)
	m.starts = [s0, Vector2i(w - 1 - s0.x, s0.y)]

	# Forests and rocks on the left half; the right half is a mirror image.
	var blob_count := (half * h) / 330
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
	# Clear the middle and a lane between the bases.
	for x in range(s0.x, half):
		for y in range(h / 2 - 3, h / 2 + 4):
			if m.terrain[m.idx(x, y)] == T_FOREST and (x + y) % 5 != 0:
				m.terrain[m.idx(x, y)] = T_GRASS
	m._circle(half, h / 2, 8, T_GRASS, null, half)

	# Resources (left half; mirrored below).
	var spawns: Array = []
	# Berries near the base.
	for i in 5:
		spawns.append([Defs.N_BERRY, s0.x + 6 + (i % 3) * 2, s0.y - 8 - (i / 3) * 2])
	# Home herd.
	for i in 8:
		spawns.append([Defs.N_DEER, s0.x + 8 + (i % 4) * 2, s0.y + 8 + (i / 4) * 2])
	# Home mine and a second one further out.
	spawns.append([Defs.N_MINE, s0.x - 7, s0.y - 4])
	spawns.append([Defs.N_MINE, s0.x + 16, s0.y + 22])
	spawns.append([Defs.N_MINE, s0.x + 18, s0.y - 24])
	# Outer herds and mines.
	for k in 3:
		var hx := rng.range_int(s0.x + 12, half - 6)
		var hy := rng.range_int(8, h - 8)
		for i in 6:
			spawns.append([Defs.N_DEER, hx + (i % 3) * 2, hy + (i / 3) * 2])
	for k in 2:
		spawns.append([Defs.N_MINE, rng.range_int(s0.x + 20, half - 6), rng.range_int(10, h - 12)])
	spawns.append([Defs.N_MINE, half - 2, h / 2 - 10])

	# Clear land under and around each node.
	for sp in spawns:
		var nd: Dictionary = Defs.NODES[sp[0]]
		var sz: int = nd["size"]
		for y in range(sp[2] - 1, sp[2] + sz + 1):
			for x in range(sp[1] - 1, mini(sp[1] + sz + 1, half)):
				if m.in_bounds(x, y):
					m.terrain[m.idx(x, y)] = T_GRASS

	# Mirror the left half onto the right half.
	for y in h:
		for x in range(half, w):
			m.terrain[m.idx(x, y)] = m.terrain[m.idx(w - 1 - x, y)]

	m.node_spawns = []
	for sp in spawns:
		var sz: int = Defs.NODES[sp[0]]["size"]
		m.node_spawns.append([sp[0], sp[1], sp[2]])
		m.node_spawns.append([sp[0], w - sp[1] - sz, sp[2]])

	for i in w * h:
		if m.terrain[i] == T_FOREST:
			m.wood[i] = Defs.TREE_WOOD * Fx.ONE

	m._remove_unreachable(s0 + Vector2i(3, 3))
	m.rebuild_neighbors()
	return m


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
