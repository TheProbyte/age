class_name FlowField
extends RefCounted
## Integer flow field toward one goal tile, built with Dial's algorithm
## (a bucket-queue Dijkstra). Costs: 10 for straight moves, 14 for diagonals.
## Allowed moves come from SimMap.nbr_mask, so diagonals never cut corners.
##
## The result depends only on the terrain and the goal tile, so it can be
## built on a worker thread ahead of time without breaking determinism.

const UNREACHABLE := 0x7FFFFFFF
const DIR_NONE := 255
const DX: Array[int] = [1, 1, 0, -1, -1, -1, 0, 1]
const DY: Array[int] = [0, 1, 1, 1, 0, -1, -1, -1]
const COST: Array[int] = [10, 14, 10, 14, 10, 14, 10, 14]
const RING := 15

var goal: Vector2i
var width: int
var height: int
var dist: PackedInt32Array
var dir: PackedByteArray
var ready := false
## The SimMap.version this field was built against.
var version: int = -1


## Builds from the map's current state (main thread).
func build(map: SimMap, goal_tile: Vector2i) -> void:
	build_from(map.nbr_mask, map.width, map.height, goal_tile, map.version)


## Builds from a snapshot of the neighbor masks. Packed arrays are
## copy-on-write, so a worker thread can safely build from a snapshot while
## the main thread keeps changing the map.
func build_from(mask: PackedByteArray, w: int, h: int, goal_tile: Vector2i, ver: int) -> void:
	goal = goal_tile
	width = w
	height = h
	version = ver
	var n := width * height
	var off := PackedInt32Array()
	for d in 8:
		off.append(DY[d] * width + DX[d])
	var cost := PackedInt32Array(COST)

	var dist_l := PackedInt32Array()
	dist_l.resize(n)
	dist_l.fill(UNREACHABLE)
	var dir_l := PackedByteArray()
	dir_l.resize(n)
	dir_l.fill(DIR_NONE)

	# Plain Arrays have reference semantics, so appending in place is cheap.
	var buckets: Array[Array] = []
	for _i in RING:
		buckets.append([])
	var settled := PackedInt32Array()
	var g := goal.y * width + goal.x
	dist_l[g] = 0
	buckets[0].append(g)
	var pending := 1
	var cur := 0
	while pending > 0:
		var si := cur % RING
		var slot: Array = buckets[si]
		if slot.is_empty():
			cur += 1
			continue
		buckets[si] = []
		for t: int in slot:
			pending -= 1
			if dist_l[t] != cur:
				continue
			settled.append(t)
			var m := mask[t]
			if m == 0:
				continue
			for d in 8:
				if (m >> d) & 1 == 0:
					continue
				var ni := t + off[d]
				var nd := cur + cost[d]
				if nd < dist_l[ni]:
					dist_l[ni] = nd
					buckets[nd % RING].append(ni)
					pending += 1
		cur += 1

	# Each settled tile points to its cheapest neighbor.
	for t in settled:
		var best := dist_l[t]
		if best == 0:
			continue
		var best_d := DIR_NONE
		var m := mask[t]
		for d in 8:
			if (m >> d) & 1 == 0:
				continue
			var nd := dist_l[t + off[d]]
			if nd < best:
				best = nd
				best_d = d
		dir_l[t] = best_d

	dist = dist_l
	dir = dir_l
	ready = true


func dir_at(tx: int, ty: int) -> int:
	if tx < 0 or ty < 0 or tx >= width or ty >= height:
		return DIR_NONE
	return dir[ty * width + tx]
