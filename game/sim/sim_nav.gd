class_name SimNav
extends RefCounted
## Short-range navigation helpers: walkable line checks and a bounded integer
## A* toward a target rectangle. Group moves across the map use flow fields;
## these handle villagers walking to work and units chasing targets.

const STEP := 350
## Set by astar(): true when the last search stopped at its expansion limit
## (the goal may still be reachable by a longer way round).
static var last_exhausted := false


## True if a straight walk from (x0, y0) toward (x1, y1) stays on passable
## tiles, ignoring the last `stop_short` milli-tiles (the target itself is
## often a blocked building or tree).
static func line_clear(map: SimMap, x0: int, y0: int, x1: int, y1: int, stop_short: int = 0) -> bool:
	var dx := x1 - x0
	var dy := y1 - y0
	var d := Fx.length(dx, dy)
	var travel := d - stop_short
	if travel <= 0:
		return true
	var steps := travel / STEP + 1
	for s in range(1, steps + 1):
		var t := mini(s * STEP, travel)
		if not map.passable_milli(x0 + dx * t / d, y0 + dy * t / d):
			return false
	return true


static func _heap_push(h: Array[int], v: int) -> void:
	h.append(v)
	var i := h.size() - 1
	while i > 0:
		var p := (i - 1) >> 1
		if h[p] <= h[i]:
			break
		var tmp := h[p]
		h[p] = h[i]
		h[i] = tmp
		i = p


static func _heap_pop(h: Array[int]) -> int:
	var top := h[0]
	var last: int = h.pop_back()
	var n := h.size()
	if n > 0:
		h[0] = last
		var i := 0
		while true:
			var l := i * 2 + 1
			if l >= n:
				break
			var c := l
			if l + 1 < n and h[l + 1] < h[l]:
				c = l + 1
			if h[i] <= h[c]:
				break
			var tmp := h[c]
			h[c] = h[i]
			h[i] = tmp
			i = c
	return top


## A* from tile (sx, sy) to any passable tile touching (or inside) the target
## rect [rx0..rx1] x [ry0..ry1] (inclusive tiles). Returns tile indices from
## the first step to the goal, or an empty array if not found within
## `max_exp` expansions.
static func astar(map: SimMap, sx: int, sy: int, rx0: int, ry0: int, rx1: int, ry1: int,
		max_exp: int = 2500, p_mask: PackedByteArray = PackedByteArray()) -> PackedInt32Array:
	var w := map.width
	var n := w * map.height
	var mask := map.nbr_mask if p_mask.is_empty() else p_mask
	var g := PackedInt32Array()
	g.resize(n)
	g.fill(0x7FFFFFFF)
	var parent := PackedInt32Array()
	parent.resize(n)
	parent.fill(-1)
	var start := sy * w + sx
	g[start] = 0
	var heap: Array[int] = []
	_heap_push(heap, _h(sx, sy, rx0, ry0, rx1, ry1) << 16 | start)
	var found := -1
	var exp := 0
	while not heap.is_empty() and exp < max_exp:
		var key := _heap_pop(heap)
		var cur := key & 0xFFFF
		var cx := cur % w
		var cy := cur / w
		var f := key >> 16
		if f > g[cur] + _h(cx, cy, rx0, ry0, rx1, ry1):
			continue
		exp += 1
		# Goal: within one tile of the target rect.
		var hx := maxi(maxi(rx0 - cx, cx - rx1), 0)
		var hy := maxi(maxi(ry0 - cy, cy - ry1), 0)
		if hx <= 1 and hy <= 1:
			found = cur
			break
		var m := mask[cur]
		for d in 8:
			if (m >> d) & 1 == 0:
				continue
			var nx := cx + FlowField.DX[d]
			var ny := cy + FlowField.DY[d]
			var ni := ny * w + nx
			var ng := g[cur] + FlowField.COST[d]
			if ng < g[ni]:
				g[ni] = ng
				parent[ni] = cur
				_heap_push(heap, (ng + _h(nx, ny, rx0, ry0, rx1, ry1)) << 16 | ni)
	var path := PackedInt32Array()
	last_exhausted = found < 0 and exp >= max_exp
	if found < 0:
		return path
	var t := found
	while t != start and t >= 0:
		path.append(t)
		t = parent[t]
	path.reverse()
	return path


static func _h(x: int, y: int, rx0: int, ry0: int, rx1: int, ry1: int) -> int:
	var dx := maxi(maxi(rx0 - x, x - rx1), 0)
	var dy := maxi(maxi(ry0 - y, y - ry1), 0)
	return 10 * maxi(dx, dy) + 4 * mini(dx, dy)


## Drops waypoints that can be skipped with a straight walk.
static func smooth(map: SimMap, sx: int, sy: int, path: PackedInt32Array) -> PackedInt32Array:
	if path.size() <= 2:
		return path
	var w := map.width
	var out := PackedInt32Array()
	var ax := sx
	var ay := sy
	var i := 0
	while i < path.size():
		var best := i
		var j := mini(i + 8, path.size() - 1)
		while j > i:
			var tx := (path[j] % w) * Fx.ONE + Fx.HALF
			var ty := (path[j] / w) * Fx.ONE + Fx.HALF
			if line_clear(map, ax, ay, tx, ty):
				best = j
				break
			j -= 1
		out.append(path[best])
		ax = (path[best] % w) * Fx.ONE + Fx.HALF
		ay = (path[best] / w) * Fx.ONE + Fx.HALF
		i = best + 1
	return out
