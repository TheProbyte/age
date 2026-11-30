class_name Ground
## Terrain height for everything drawn on the map. It's built once per match
## from the sim's height levels. The ground mesh, units, buildings, scenery,
## effects and picking all read it, so everything stands on the hills.
##
## Heights live on the tile corners, a (w+1) x (h+1) grid. Between corners the
## height is interpolated over the same two triangles the ground mesh uses, so
## things sit exactly on the drawn surface.

const LEVEL_H := 1.5 ## world units per height level
const DEEP := -0.5 ## lake and river bed
const SHALLOW := -0.24 ## ford bed (the water surface is at WATER_Y)
const WATER_Y := -0.13
const DECK_Y := 0.14 ## bridge deck
const BLUR := 3 ## smoothing passes over walkable slopes

static var w := 0
static var h := 0
static var hv := PackedFloat32Array() ## corner heights
static var deck := PackedByteArray() ## 1 where at() returns the bridge deck
static var top := 0.0 ## highest corner, where ray marching starts


static func build(map: SimMap) -> void:
	w = map.width
	h = map.height
	var n := w * h
	var th := PackedFloat32Array()
	th.resize(n)
	var cliff := PackedByteArray()
	cliff.resize(n)
	deck = PackedByteArray()
	deck.resize(n)
	var rock_d := _rock_depth(map)
	for k in n:
		var t := map.terrain[k]
		match t:
			SimMap.T_WATER, SimMap.T_BRIDGE:
				th[k] = DEEP
			SimMap.T_FORD:
				th[k] = SHALLOW
			_:
				th[k] = map.level[k] * LEVEL_H
		if t == SimMap.T_CLIFF:
			cliff[k] = 1
		elif t == SimMap.T_BRIDGE:
			deck[k] = 1
		elif t == SimMap.T_ROCK and rock_d[k] > 0:
			# Mountain spines rise into peaks away from their edges.
			var x := k % w
			var y := k / w
			th[k] += rock_d[k] * 0.75 + _hash01(x, y) * 0.5 * rock_d[k]
	var row := w + 1
	hv = PackedFloat32Array()
	hv.resize(row * (h + 1))
	var fixed := PackedByteArray()
	fixed.resize(hv.size())
	for vy in h + 1:
		for vx in row:
			var sum := 0.0
			var cnt := 0
			var csum := 0.0
			var ccnt := 0
			var wet := false
			var bridge := false
			var land := false
			for oy in [-1, 0]:
				for ox in [-1, 0]:
					var tx: int = vx + ox
					var ty: int = vy + oy
					if tx < 0 or ty < 0 or tx >= w or ty >= h:
						continue
					var k := ty * w + tx
					var t := map.terrain[k]
					if t == SimMap.T_WATER or t == SimMap.T_FORD:
						wet = true
					elif t == SimMap.T_BRIDGE:
						bridge = true
					else:
						land = true
					if cliff[k] == 1:
						csum += th[k]
						ccnt += 1
					else:
						sum += th[k]
						cnt += 1
			var v := vy * row + vx
			# Cliff tiles don't pull on their corners: the corner takes the
			# ground on either side, so a cliff tile spans the whole drop.
			hv[v] = sum / cnt if cnt > 0 else csum / maxi(ccnt, 1)
			if bridge and land:
				hv[v] = maxf(hv[v], DECK_Y - 0.06) # abutments meet the deck
			if ccnt > 0 or wet or bridge:
				fixed[v] = 1
	# Soften walkable slopes; cliff edges and shores stay put.
	var tmp := hv.duplicate()
	for _p in BLUR:
		for vy in range(1, h):
			for vx in range(1, w):
				var v := vy * row + vx
				if fixed[v] == 1:
					continue
				tmp[v] = hv[v] * 0.4 + (hv[v - 1] + hv[v + 1] + hv[v - row] + hv[v + row]) * 0.15
		hv = tmp.duplicate()
	top = 0.0
	for v in hv.size():
		top = maxf(top, hv[v])
	top += 0.5


## Ground height at a world position (x, z), in world units.
static func at(x: float, z: float) -> float:
	if w == 0:
		return 0.0
	x = clampf(x, 0.0, w - 0.001)
	z = clampf(z, 0.0, h - 0.001)
	var tx := int(x)
	var tz := int(z)
	if deck[tz * w + tx] == 1:
		return DECK_Y
	var fx := x - tx
	var fz := z - tz
	var i0 := tz * (w + 1) + tx
	var h0 := hv[i0]
	var h1 := hv[i0 + 1]
	var h2 := hv[i0 + w + 1]
	var h3 := hv[i0 + w + 2]
	if fx + fz <= 1.0:
		return h0 + (h1 - h0) * fx + (h2 - h0) * fz
	return h3 + (h2 - h3) * (1.0 - fx) + (h1 - h3) * (1.0 - fz)


## A point on the ground at (x, z), lifted by `lift`.
static func pos(x: float, z: float, lift: float = 0.0) -> Vector3:
	return Vector3(x, at(x, z) + lift, z)


## Ground under a building: the highest point of its footprint, so it never
## hangs over a slope (a stone plinth fills the gap on the low side).
static func base(cx: float, cz: float, half: float) -> float:
	var hi := at(cx, cz)
	if half <= 0.0:
		return hi
	var r := half * 0.92
	for d: Vector2 in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r),
			Vector2(0, -r), Vector2(0, r), Vector2(-r, 0), Vector2(r, 0)]:
		hi = maxf(hi, at(cx + d.x, cz + d.y))
	return hi


## How much the ground varies under a footprint (0 on flat ground).
static func unevenness(cx: float, cz: float, half: float) -> float:
	var lo := at(cx, cz)
	var r := half * 0.92
	for d: Vector2 in [Vector2(-r, -r), Vector2(r, -r), Vector2(-r, r), Vector2(r, r)]:
		lo = minf(lo, at(cx + d.x, cz + d.y))
	return base(cx, cz, half) - lo


## Where a ray first meets the ground (for picking on hills).
static func ray(o: Vector3, d: Vector3) -> Vector3:
	if absf(d.y) < 0.0001:
		return Vector3(o.x, 0, o.z)
	if w == 0 or d.y > 0.0:
		return o + d * (-o.y / d.y)
	# Start where the ray drops below the highest ground and march down.
	var t := maxf((top - o.y) / d.y, 0.0)
	var t_end := (DEEP - 1.0 - o.y) / d.y
	var step := 0.25
	var prev := t
	while t <= t_end:
		var p := o + d * t
		if p.y <= at(p.x, p.z):
			# Refine between the last point above ground and this one.
			var lo := prev
			var hi := t
			for _i in 8:
				var mid := (lo + hi) * 0.5
				var q := o + d * mid
				if q.y <= at(q.x, q.z):
					hi = mid
				else:
					lo = mid
			return o + d * hi
		prev = t
		t += step
	return o + d * t_end


## The ground's slope normal at (x, z).
static func normal(x: float, z: float) -> Vector3:
	var e := 0.35
	var dx := at(x + e, z) - at(x - e, z)
	var dz := at(x, z + e) - at(x, z - e)
	return Vector3(-dx, 2.0 * e, -dz).normalized()


## Distance (in tiles, capped at 4) from each rock tile to the nearest
## non-rock tile: interior rock rises into peaks.
static func _rock_depth(map: SimMap) -> PackedInt32Array:
	var n := map.width * map.height
	var d := PackedInt32Array()
	d.resize(n)
	for k in n:
		d[k] = 9 if map.terrain[k] == SimMap.T_ROCK else 0
	for _p in 4:
		for y in map.height:
			for x in map.width:
				var k := y * map.width + x
				if d[k] == 0:
					continue
				var m := 9
				for o: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					var nx := x + o.x
					var ny := y + o.y
					if nx < 0 or ny < 0 or nx >= map.width or ny >= map.height:
						continue
					m = mini(m, d[ny * map.width + nx])
				d[k] = mini(m + 1, d[k])
	for k in n:
		if d[k] > 0:
			d[k] = mini(d[k] - 1, 4)
	return d


static func _hash01(x: int, y: int) -> float:
	var v := (x * 374761393 + y * 668265263) & 0x7fffffff
	v = ((v ^ (v >> 13)) * 1274126177) & 0x7fffffff
	return float(v % 1000) / 1000.0
