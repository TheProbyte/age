class_name SimMap
extends RefCounted
## Tile grid used by the simulation: terrain types and passability.

const T_GRASS := 0
const T_FOREST := 1
const T_ROCK := 2
const T_BUILDING := 3

const START_CLEAR_RADIUS := 13
const HALL_SIZE := 4

var width: int
var height: int
var terrain: PackedByteArray
var starts: Array[Vector2i] = []
## Top-left tile of each player's Town Hall footprint.
var halls: Array[Vector2i] = []
## Per-tile bitmask of allowed moves (bit d = direction d of FlowField.DX/DY).
## Diagonals are only allowed when both adjacent straight tiles are open.
var nbr_mask := PackedByteArray()


func _init(w: int, h: int) -> void:
	width = w
	height = h
	terrain = PackedByteArray()
	terrain.resize(w * h)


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


func _fill_circle(cx: int, cy: int, r: int, kind: int, rng: DetRng) -> void:
	for y in range(cy - r - 1, cy + r + 2):
		for x in range(cx - r - 1, cx + r + 2):
			if not in_bounds(x, y):
				continue
			var dx := x - cx
			var dy := y - cy
			var jitter := rng.range_int(0, r + 1) if rng != null else 0
			if dx * dx + dy * dy <= r * r + jitter:
				terrain[idx(x, y)] = kind


## Builds a deterministic 2-player map from a seed.
static func generate(w: int, h: int, seed_value: int) -> SimMap:
	var m := SimMap.new(w, h)
	var rng := DetRng.new(seed_value)
	m.starts = [Vector2i(26, h / 2), Vector2i(w - 27, h / 2)]

	# Forest blobs and rock outcrops.
	var blob_count := (w * h) / 380
	for _b in blob_count:
		var cx := rng.range_int(0, w)
		var cy := rng.range_int(0, h)
		var is_rock := rng.chance(14)
		var r := rng.range_int(1, 3) if is_rock else rng.range_int(2, 7)
		m._fill_circle(cx, cy, r, T_ROCK if is_rock else T_FOREST, rng)

	# A thick forest border around the map edge.
	for y in h:
		for x in w:
			var edge := mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			if edge < 2 or (edge < 4 and rng.chance(45)):
				m.terrain[m.idx(x, y)] = T_FOREST

	# Clear the start areas and the middle of the map.
	for s in m.starts:
		m._fill_circle(s.x, s.y, START_CLEAR_RADIUS, T_GRASS, null)
	m._fill_circle(w / 2, h / 2, 7, T_GRASS, null)

	# Town Hall footprints.
	for s in m.starts:
		var hall := Vector2i(s.x - HALL_SIZE / 2, s.y - HALL_SIZE / 2)
		m.halls.append(hall)
		for y in range(hall.y, hall.y + HALL_SIZE):
			for x in range(hall.x, hall.x + HALL_SIZE):
				m.terrain[m.idx(x, y)] = T_BUILDING

	m._remove_unreachable(m.starts[0] + Vector2i(0, SimMap.HALL_SIZE))
	m.rebuild_neighbors()
	return m


## Recomputes `nbr_mask`. Call it whenever the terrain changes.
func rebuild_neighbors() -> void:
	nbr_mask.resize(width * height)
	var dxs := [1, 1, 0, -1, -1, -1, 0, 1]
	var dys := [0, 1, 1, 1, 0, -1, -1, -1]
	for y in height:
		for x in width:
			var mask := 0
			if passable(x, y):
				for d in 8:
					var nx: int = x + dxs[d]
					var ny: int = y + dys[d]
					if not passable(nx, ny):
						continue
					if (d & 1) == 1 and (not passable(nx, y) or not passable(x, ny)):
						continue
					mask |= 1 << d
			nbr_mask[y * width + x] = mask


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
