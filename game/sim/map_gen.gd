class_name MapGen
extends RefCounted
## Named map types with real terrain: height levels with cliffs and slopes,
## rivers with fords and bridges, lakes, ragged forests. Every map is built
## from integer noise so all devices make the same map from a seed.
##
## Maps are not mirrored. Each side gets the same features and resources,
## aimed at mirrored spots and then nudged onto valid ground, and a fairness
## check (territory, walking distances, wood and room to build) regenerates
## any map that comes out uneven.

const EXPANSE := 0
const RIVER := 1
const HIGHLANDS := 2
const LAKES := 3
const PRAIRIE := 4
const FROZEN := 5
const COUNT := 6
const NAMES: Array[String] = ["Verdant Expanse", "River Crossing", "Highlands", "Great Lakes", "Great Prairie", "Frozen Pass"]
const BLURB: Array[String] = [
	"Rolling hills, two lakes and scattered woods round a central meadow.",
	"A river runs between the bases. Cross at three fords or the bridge.",
	"Each base sits on a plateau with two ramps. Gold lies in the valleys.",
	"Big lakes split the land into lanes, with berry groves on the shores.",
	"Open, gently rolling grassland. Little wood, big herds.",
	"A mountain spine down the middle, crossed by two passes.",
]
const BIOME: Array[int] = [SimMap.BIOME_VERDANT, SimMap.BIOME_VERDANT, SimMap.BIOME_VERDANT,
	SimMap.BIOME_VERDANT, SimMap.BIOME_PRAIRIE, SimMap.BIOME_FROST]
## Height field cut-offs for levels 1, 2 and 3 (field is 0..1023).
const LEVELS: Array = [[430, 620, 820], [450, 650, 880], [400, 560, 760], [430, 640, 880], [470, 740, 1100], [430, 630, 840]]
## How much of a level change is a cliff rather than a slope (0..1024).
const CLIFFS: Array[int] = [330, 300, 1024, 300, 0, 700]
## Forest density cut-off (higher = fewer trees).
const FOREST: Array[int] = [625, 620, 630, 630, 790, 600]
const ATTEMPTS := 12


static func build(type: int, w: int, h: int, seed_value: int) -> SimMap:
	var last: SimMap = null
	for a in ATTEMPTS:
		var m := _make(type, w, h, seed_value * 31 + a * 7919 + type * 104729)
		m.map_seed = seed_value
		var why := fairness(m)
		m.set_meta("fair", why)
		m.set_meta("attempts", a + 1)
		if why == "":
			return m
		last = m
	return last


# --- Integer noise -----------------------------------------------------------------

static func _hash(x: int, y: int, s: int) -> int:
	var v := (x * 374761393 + y * 668265263 + s * 1442695041) & 0x7FFFFFFF
	v = ((v ^ (v >> 13)) * 1274126177) & 0x7FFFFFFF
	v = v ^ (v >> 16)
	return v & 1023


## Smooth value noise, 0..1023, one lattice point every `cell` tiles.
static func _noise(x: int, y: int, cell: int, s: int) -> int:
	var gx := x / cell
	var gy := y / cell
	var fx := (x % cell) * 1024 / cell
	var fy := (y % cell) * 1024 / cell
	var sx := fx * fx * (3072 - 2 * fx) / 1048576
	var sy := fy * fy * (3072 - 2 * fy) / 1048576
	var a := _hash(gx, gy, s)
	var b := _hash(gx + 1, gy, s)
	var c := _hash(gx, gy + 1, s)
	var d := _hash(gx + 1, gy + 1, s)
	var top := a + (b - a) * sx / 1024
	var bot := c + (d - c) * sx / 1024
	return top + (bot - top) * sy / 1024


static func _fbm(x: int, y: int, s: int) -> int:
	return (_noise(x, y, 36, s) * 4 + _noise(x, y, 17, s + 1) * 2 + _noise(x, y, 8, s + 2)) / 7


## Balanced noise: the big shapes match on both sides (mirrored across the
## middle), the detail doesn't, so maps are fair without looking mirrored.
static func _bfbm(x: int, y: int, w: int, s: int) -> int:
	var xm := mini(x, w - 1 - x)
	return (_fbm(xm, y, s) * 3 + _fbm(x, y, s + 77)) / 4


## The same noise as `_noise`, for every tile of a w x h grid at once. The
## lattice hashes are computed once instead of four times per tile, which is
## several times faster (and gives exactly the same values).
static func _noise_grid(w: int, h: int, cell: int, s: int) -> PackedInt32Array:
	var lw := (w - 1) / cell + 2
	var lh := (h - 1) / cell + 2
	var lat := PackedInt32Array()
	lat.resize(lw * lh)
	for gy in lh:
		for gx in lw:
			lat[gy * lw + gx] = _hash(gx, gy, s)
	var gxs := PackedInt32Array()
	var sxs := PackedInt32Array()
	gxs.resize(w)
	sxs.resize(w)
	for x in w:
		gxs[x] = x / cell
		var fx := (x % cell) * 1024 / cell
		sxs[x] = fx * fx * (3072 - 2 * fx) / 1048576
	var out := PackedInt32Array()
	out.resize(w * h)
	for y in h:
		var gy := y / cell
		var fy := (y % cell) * 1024 / cell
		var sy := fy * fy * (3072 - 2 * fy) / 1048576
		var r0 := gy * lw
		var r1 := r0 + lw
		var row := y * w
		for x in w:
			var gx := gxs[x]
			var sx := sxs[x]
			var a := lat[r0 + gx]
			var b := lat[r0 + gx + 1]
			var c := lat[r1 + gx]
			var d := lat[r1 + gx + 1]
			var top := a + (b - a) * sx / 1024
			var bot := c + (d - c) * sx / 1024
			out[row + x] = top + (bot - top) * sy / 1024
	return out


## `_bfbm` for every tile of a w x h grid (identical values, much faster).
static func _bfbm_grid(w: int, h: int, s: int) -> PackedInt32Array:
	var f: Array[PackedInt32Array] = []
	for ss in [s, s + 77]:
		var n1 := _noise_grid(w, h, 36, ss)
		var n2 := _noise_grid(w, h, 17, ss + 1)
		var n3 := _noise_grid(w, h, 8, ss + 2)
		var g := PackedInt32Array()
		g.resize(w * h)
		for k in w * h:
			g[k] = (n1[k] * 4 + n2[k] * 2 + n3[k]) / 7
		f.append(g)
	var mir := f[0]
	var free := f[1]
	var out := PackedInt32Array()
	out.resize(w * h)
	for y in h:
		var row := y * w
		for x in w:
			out[row + x] = (mir[row + mini(x, w - 1 - x)] * 3 + free[row + x]) / 4
	return out


# --- Building a map ------------------------------------------------------------------

class Ctx:
	var m: SimMap
	var type := 0
	var w := 0
	var h := 0
	var rng: DetRng
	var hf := PackedInt32Array() ## height field 0..1023 (and more for mountains)
	var soft := PackedByteArray() ## 1 = level changes here are slopes, never cliffs
	var reach := PackedByteArray() ## 1 = walkable and connected to the bases
	var reserved: Array[Vector3i] = []
	var s0 := Vector2i()
	var s1 := Vector2i()

	func sc(v: int) -> int:
		return v * w / 144

	func i(x: int, y: int) -> int:
		return y * w + x

	func inb(x: int, y: int) -> bool:
		return x >= 0 and y >= 0 and x < w and y < h

	## Player 1's counterpart of a point placed for player 0.
	func mirror(p: Vector2i, size: int = 1) -> Vector2i:
		return Vector2i(w - p.x - size, p.y)

	func soften(cx: int, cy: int, r: int) -> void:
		for y in range(cy - r, cy + r + 1):
			for x in range(cx - r, cx + r + 1):
				if inb(x, y) and (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
					soft[i(x, y)] = 1

	## Sets the height field in a disc to `v`, blending out over `blend` tiles.
	func flatten(cx: int, cy: int, r: int, v: int, blend: int = 4) -> void:
		var rr := r + blend
		for y in range(cy - rr, cy + rr + 1):
			for x in range(cx - rr, cx + rr + 1):
				if not inb(x, y):
					continue
				var d := Fx.isqrt((x - cx) * (x - cx) + (y - cy) * (y - cy))
				if d <= r:
					hf[i(x, y)] = v
				elif d <= rr:
					var t := (d - r) * 1024 / maxi(blend, 1)
					hf[i(x, y)] = (v * (1024 - t) + hf[i(x, y)] * t) / 1024


static func _make(type: int, w: int, h: int, s: int) -> SimMap:
	var c := Ctx.new()
	c.m = SimMap.new(w, h)
	c.m.map_type = type
	c.m.biome = BIOME[type]
	c.type = type
	c.w = w
	c.h = h
	c.rng = DetRng.new(s)
	c.hf.resize(w * h)
	c.soft.resize(w * h)
	c.hf = _bfbm_grid(w, h, s)
	c.s0 = Vector2i(c.sc(20), h / 2)
	c.s1 = c.mirror(c.s0)
	c.m.starts = [c.s0, c.s1]
	_shape(c, s)
	_features_heights(c)
	_levels(c)
	_water(c, s)
	_cliffs(c, s)
	_forests(c, s)
	_clear_sites(c)
	_connect(c)
	_mark_reach(c)
	_place_things(c)
	_connect(c)
	for k in w * h:
		if c.m.terrain[k] == SimMap.T_FOREST:
			c.m.wood[k] = Defs.TREE_WOOD * Fx.ONE
	c.m.rebuild_neighbors()
	return c.m


## Type-specific changes to the height field.
static func _shape(c: Ctx, s: int) -> void:
	var w := c.w
	var h := c.h
	match c.type:
		HIGHLANDS:
			# Valleys between the bases, plateaus under them.
			for y in h:
				for x in w:
					var k := c.i(x, y)
					var mid := absi(x - w / 2) * 1024 / (w / 2)
					c.hf[k] = c.hf[k] * 6 / 10 + mid * 3 / 10
		FROZEN:
			# A mountain spine down the middle with two passes.
			for y in h:
				var wob := (_noise(0, y, 14, s + 40) - 512) * c.sc(5) / 512
				var in_pass := absi(y - h * 40 / 100) <= c.sc(3) or absi(y - h * 74 / 100) <= c.sc(3)
				for x in w:
					var dx := absi(x - (w / 2 + wob))
					if dx <= c.sc(4) and y > c.sc(20) and y < h - c.sc(6):
						if in_pass:
							c.hf[c.i(x, y)] = 560 # a pass over the ridge
							c.soft[c.i(x, y)] = 1
						else:
							c.hf[c.i(x, y)] = 2000 # rock
					elif dx <= c.sc(8) and not in_pass:
						c.hf[c.i(x, y)] = maxi(c.hf[c.i(x, y)], 700) # foothills
		PRAIRIE:
			for k in w * h:
				c.hf[k] = 300 + c.hf[k] * 6 / 10 # gentle swells


## Flat ground under the bases and features; slopes (not cliffs) around them.
static func _features_heights(c: Ctx) -> void:
	var lv: Array = LEVELS[c.type]
	var base_v: int = int(lv[1]) + 40 if c.type == HIGHLANDS else (int(lv[0]) - 60)
	for st in [c.s0, c.s1]:
		c.flatten(st.x, st.y, SimMap.START_CLEAR_RADIUS + 2, base_v, 2 if c.type == HIGHLANDS else 6)
		if c.type != HIGHLANDS:
			c.soften(st.x, st.y, SimMap.START_CLEAR_RADIUS + 6)
	# The rail along the north edge and the lane between the bases stay walkable.
	for p in _rail_points(c):
		c.soften(p.x, p.y, 3)
	if c.type != HIGHLANDS:
		for x in range(c.s0.x, c.s1.x + 1):
			for dy in range(-2, 3):
				if c.inb(x, c.h / 2 + dy):
					c.soft[c.i(x, c.h / 2 + dy)] = 1


static func _levels(c: Ctx) -> void:
	var lv: Array = LEVELS[c.type]
	for k in c.w * c.h:
		var v := c.hf[k]
		var L := 0
		if v >= 2000:
			c.m.terrain[k] = SimMap.T_ROCK
			L = 3
		elif v >= int(lv[2]):
			L = 3
		elif v >= int(lv[1]):
			L = 2
		elif v >= int(lv[0]):
			L = 1
		c.m.level[k] = L


static func _water(c: Ctx, s: int) -> void:
	var w := c.w
	var h := c.h
	var lakes: Array = [] # [x, y, r] for player 0's side, mirrored
	match c.type:
		EXPANSE, HIGHLANDS:
			lakes = [[c.sc(48), h / 2 - c.sc(26), c.sc(4)], [c.sc(44), h / 2 + c.sc(28), c.sc(5)]]
		LAKES:
			lakes = [[c.sc(44), h / 2 - c.sc(22), c.sc(8)], [c.sc(40), h / 2 + c.sc(24), c.sc(9)], [w / 2, h / 2 - c.sc(46), c.sc(7)], [w / 2, h / 2 + c.sc(44), c.sc(7)]]
		FROZEN:
			lakes = [[c.sc(40), h / 2 + c.sc(30), c.sc(4)]]
		PRAIRIE:
			lakes = [[c.sc(50), h / 2 + c.sc(30), c.sc(4)]]
	for lk: Array in lakes:
		var pts := [Vector2i(lk[0], lk[1])]
		if int(lk[0]) != w / 2:
			pts.append(c.mirror(Vector2i(lk[0], lk[1])))
		for p: Vector2i in pts:
			_lake(c, p.x, p.y, int(lk[2]), s + p.x * 3 + p.y)
	if c.type == RIVER:
		var rail_y := c.sc(10)
		for y in h:
			var cx := w / 2 + (_noise(0, y, 18, s + 50) - 512) * c.sc(9) / 512
			for x in range(cx - 6, cx + 7):
				if not c.inb(x, y):
					continue
				var k := c.i(x, y)
				var dx := absi(x - cx)
				c.m.level[k] = 0
				c.soft[k] = 1 if dx > 1 else c.soft[k]
				if dx <= 1:
					c.m.terrain[k] = SimMap.T_WATER
			# Three fords and a bridge where the rail crosses.
			var ford := absi(y - h * 32 / 100) <= 2 or absi(y - h / 2) <= 2 or absi(y - h * 72 / 100) <= 2
			var bridge := absi(y - rail_y) <= 1
			if ford or bridge:
				for x in range(cx - 1, cx + 2):
					if c.inb(x, y):
						c.m.terrain[c.i(x, y)] = SimMap.T_BRIDGE if bridge else SimMap.T_FORD


static func _lake(c: Ctx, cx: int, cy: int, r: int, s: int) -> void:
	for y in range(cy - r - 3, cy + r + 4):
		for x in range(cx - r - 3, cx + r + 4):
			if not c.inb(x, y):
				continue
			var k := c.i(x, y)
			var d2 := (x - cx) * (x - cx) + (y - cy) * (y - cy)
			var wob := (_noise(x, y, 4, s) - 512) * r / 900
			var rr := r + wob
			if d2 <= rr * rr:
				c.m.terrain[k] = SimMap.T_WATER
				c.m.level[k] = 0
			elif d2 <= (rr + 3) * (rr + 3):
				c.m.level[k] = mini(c.m.level[k], 1)
				c.soft[k] = 1


## A tile on a higher level next to a lower one is a cliff, unless the cliff
## noise (or a soft area) makes that stretch a walkable slope.
static func _cliffs(c: Ctx, s: int) -> void:
	var thr: int = CLIFFS[c.type]
	var w := c.w
	var h := c.h
	var terrain := c.m.terrain
	var level := c.m.level
	var soft := c.soft
	# Decide every tile against the map as it was before this pass (a tile
	# turning to cliff doesn't change its neighbors' decisions: cliffs keep
	# their level and the water test only looks for water).
	var cliffs := PackedInt32Array()
	for y in h:
		for x in w:
			var k := y * w + x
			if terrain[k] != SimMap.T_GRASS or soft[k] == 1:
				continue
			var L := level[k]
			var low := 99
			if x + 1 < w and terrain[k + 1] != SimMap.T_WATER:
				low = mini(low, level[k + 1])
			if x > 0 and terrain[k - 1] != SimMap.T_WATER:
				low = mini(low, level[k - 1])
			if y + 1 < h and terrain[k + w] != SimMap.T_WATER:
				low = mini(low, level[k + w])
			if y > 0 and terrain[k - w] != SimMap.T_WATER:
				low = mini(low, level[k - w])
			if low >= L:
				continue
			if L - low >= 2 or _noise(x, y, 11, s + 5) < thr:
				cliffs.append(k)
	for k in cliffs:
		terrain[k] = SimMap.T_CLIFF
	c.m.terrain = terrain
	if c.type == HIGHLANDS:
		_plateau_ramps(c)


## Highlands: two ramps down from each plateau, toward the middle and the flank.
static func _plateau_ramps(c: Ctx) -> void:
	var r := SimMap.START_CLEAR_RADIUS + 2
	for p in 2:
		var st: Vector2i = c.s0 if p == 0 else c.s1
		var dir := 1 if p == 0 else -1
		for target: Vector2i in [Vector2i(st.x + dir * (r + 8), st.y), Vector2i(st.x + dir * 4, st.y + r + 8)]:
			_carve(c, st, target, 2)


## Clears a walkable path (width 2r+1) from a to b through cliffs, rock and
## forest; water stays water.
static func _carve(c: Ctx, a: Vector2i, b: Vector2i, r: int) -> void:
	var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
	for t in n + 1:
		var p := a + (b - a) * t / maxi(n, 1)
		for y in range(p.y - r, p.y + r + 1):
			for x in range(p.x - r, p.x + r + 1):
				if c.inb(x, y):
					var k := c.i(x, y)
					var tt := c.m.terrain[k]
					if tt == SimMap.T_CLIFF or tt == SimMap.T_ROCK or tt == SimMap.T_FOREST:
						c.m.terrain[k] = SimMap.T_GRASS
						c.soft[k] = 1


static func _forests(c: Ctx, s: int) -> void:
	var thr: int = FOREST[c.type]
	var w := c.w
	var h := c.h
	var fn := _bfbm_grid(w, h, s + 20)
	var rock := _noise_grid(w, h, 5, s + 30)
	var bank_x := PackedInt32Array()
	if c.type == RIVER:
		bank_x.resize(h)
		for y in h:
			bank_x[y] = w / 2 + (_noise(0, y, 18, s + 50) - 512) * c.sc(9) / 512
	for y in h:
		for x in w:
			var k := c.i(x, y)
			if c.m.terrain[k] != SimMap.T_GRASS:
				continue
			var d := fn[k]
			var edge := mini(mini(x, y), mini(w - 1 - x, h - 1 - y))
			if edge < 4:
				d += (4 - edge) * 90
			if c.type == RIVER:
				var bank := absi(x - bank_x[y])
				if bank >= 3 and bank <= 6:
					d += 110
			if d > thr or (d > thr - 70 and c.rng.chance(5)):
				c.m.terrain[k] = SimMap.T_FOREST
			elif c.m.level[k] >= 1 and rock[k] > 985:
				c.m.terrain[k] = SimMap.T_ROCK


static func _rail_points(c: Ctx) -> Array[Vector2i]:
	var half := c.w / 2
	var left: Array[Vector2i] = [Vector2i(3, c.sc(15)), Vector2i(c.sc(26), c.sc(10)), Vector2i(half - 1, c.sc(10))]
	return left


## Opens the bases, the lane, the rail and the feature sites.
static func _clear_sites(c: Ctx) -> void:
	var m := c.m
	var w := c.w
	var h := c.h
	for p in 2:
		var st: Vector2i = c.s0 if p == 0 else c.s1
		var dir := 1 if p == 0 else -1
		_clear_disc(c, st.x, st.y, SimMap.START_CLEAR_RADIUS)
		c.reserved.append(Vector3i(st.x, st.y, SimMap.START_CLEAR_RADIUS + 4))
		# A few woodlines close to home.
		for wl: Vector3i in [Vector3i(-13, 9, 4), Vector3i(-12, -10, 3), Vector3i(4, 15, 3)]:
			_forest_disc(c, st.x + wl.x * dir, st.y + wl.y, wl.z)
	# Lane between the bases (forest only: rock, cliffs and water stay).
	for x in range(c.s0.x, c.s1.x + 1):
		for y in range(h / 2 - 3, h / 2 + 4):
			var k := c.i(x, y)
			if m.terrain[k] == SimMap.T_FOREST and (x + y) % 5 != 0:
				m.terrain[k] = SimMap.T_GRASS
	_clear_disc(c, w / 2, h / 2, c.sc(7), true)
	# The Aether Rail along the north edge; bridges where it meets water.
	var left := _rail_points(c)
	var path: Array[Vector2i] = left.duplicate()
	for k in range(left.size() - 1, -1, -1):
		path.append(c.mirror(left[k]))
	for k in path.size() - 1:
		var a := path[k]
		var b := path[k + 1]
		var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for t in n + 1:
			var q := a + (b - a) * t / maxi(n, 1)
			for y in range(q.y - 2, q.y + 3):
				for x in range(q.x - 2, q.x + 3):
					if c.inb(x, y):
						var kk := c.i(x, y)
						var tt := m.terrain[kk]
						if tt == SimMap.T_WATER or tt == SimMap.T_FORD:
							m.terrain[kk] = SimMap.T_BRIDGE
						elif tt != SimMap.T_BRIDGE:
							m.terrain[kk] = SimMap.T_GRASS
		c.reserved.append(Vector3i(a.x, a.y, 3))
	m.rail_path = path


static func _clear_disc(c: Ctx, cx: int, cy: int, r: int, forest_only: bool = false) -> void:
	for y in range(cy - r, cy + r + 1):
		for x in range(cx - r, cx + r + 1):
			if c.inb(x, y) and (x - cx) * (x - cx) + (y - cy) * (y - cy) <= r * r:
				var k := c.i(x, y)
				var t := c.m.terrain[k]
				if t == SimMap.T_FOREST or (not forest_only and (t == SimMap.T_ROCK or t == SimMap.T_CLIFF)):
					c.m.terrain[k] = SimMap.T_GRASS


static func _forest_disc(c: Ctx, cx: int, cy: int, r: int) -> void:
	for y in range(cy - r - 1, cy + r + 2):
		for x in range(cx - r - 1, cx + r + 2):
			if c.inb(x, y) and c.m.terrain[c.i(x, y)] == SimMap.T_GRASS:
				var d2 := (x - cx) * (x - cx) + (y - cy) * (y - cy)
				if d2 <= r * r + c.rng.range_int(0, r + 1):
					c.m.terrain[c.i(x, y)] = SimMap.T_FOREST


## Marks the walkable tiles connected to player 0's base.
static func _mark_reach(c: Ctx) -> void:
	c.reach.resize(c.w * c.h)
	c.reach.fill(0)
	var start := c.i(c.s0.x, c.s0.y)
	var q := PackedInt32Array([start])
	c.reach[start] = 1
	var head := 0
	var n4 := [1, -1, c.w, -c.w]
	while head < q.size():
		var t := q[head]
		head += 1
		for d in 4:
			var nk: int = t + n4[d]
			if (d == 0 and t % c.w == c.w - 1) or (d == 1 and t % c.w == 0) or nk < 0 or nk >= c.w * c.h:
				continue
			if c.reach[nk] == 0 and SimMap.OPEN[c.m.terrain[nk]]:
				c.reach[nk] = 1
				q.append(nk)


## A footprint (size x size, plus a one-tile margin) on dry, level ground away
## from reserved areas, that the bases can walk to. Forest in the way is fine
## (it gets cleared).
static func _fits(c: Ctx, x: int, y: int, size: int, gap: int, near_home: bool = false) -> bool:
	if not c.inb(x - 1, y - 1) or not c.inb(x + size, y + size):
		return false
	var L := c.m.level[c.i(x, y)]
	var reachable := false
	for yy in range(y - 1, y + size + 1):
		for xx in range(x - 1, x + size + 1):
			var k := c.i(xx, yy)
			var t := c.m.terrain[k]
			if t != SimMap.T_GRASS and t != SimMap.T_FOREST:
				return false
			if c.m.level[k] != L:
				return false
			if c.reach[k] == 1:
				reachable = true
	if not reachable:
		return false
	for ri in c.reserved.size():
		var r: Vector3i = c.reserved[ri]
		var dx := x - r.x
		var dy := y - r.y
		var rad := maxi(r.z + gap, 0)
		# The first two reserves are the bases. Starting berries and the home
		# herd may sit inside that clearing, within sight of the Town Hall.
		if near_home and ri < 2:
			rad = SimMap.START_CLEAR_RADIUS - 4
		if dx * dx + dy * dy < rad * rad:
			return false
	return true


## The nearest spot to `want` where a footprint fits, searched in rings.
static func _snap(c: Ctx, want: Vector2i, size: int, gap: int, max_r: int = 14, near_home: bool = false) -> Vector2i:
	for r in max_r + 1:
		var best := Vector2i(-1, -1)
		var bd := 1 << 30
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				var p := want + Vector2i(dx, dy)
				if _fits(c, p.x, p.y, size, gap, near_home):
					var d := dx * dx + dy * dy
					if d < bd:
						bd = d
						best = p
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


static func _clear_rect(c: Ctx, x0: int, y0: int, x1: int, y1: int) -> void:
	for y in range(y0, y1 + 1):
		for x in range(x0, x1 + 1):
			if c.inb(x, y) and c.m.terrain[c.i(x, y)] == SimMap.T_FOREST:
				c.m.terrain[c.i(x, y)] = SimMap.T_GRASS


## Places one thing for each player: aimed at mirrored spots, then snapped.
## Returns [p0 spot, p1 spot] (either may be (-1, -1)).
static func _pair(c: Ctx, want: Vector2i, size: int, gap: int, reserve_r: int, near_home: bool = false) -> Array:
	var out: Array = []
	for p in 2:
		var aim := want if p == 0 else c.mirror(want, size)
		var at := _snap(c, aim, size, gap, 14, near_home)
		if at.x >= 0:
			_clear_rect(c, at.x - 1, at.y - 1, at.x + size, at.y + size)
			c.reserved.append(Vector3i(at.x + size / 2, at.y + size / 2, reserve_r))
		out.append(at)
	return out


static func _place_things(c: Ctx) -> void:
	var m := c.m
	var w := c.w
	var h := c.h
	var s0 := c.s0
	var half := w / 2
	# Rail stations and Aether wells.
	var socks: Array = [[], []]
	for want in [Vector2i(c.sc(16), c.sc(14)), Vector2i(c.sc(46), c.sc(12))]:
		var pr := _pair(c, want, 2, 1, 4)
		for p in 2:
			if (pr[p] as Vector2i).x >= 0:
				(socks[p] as Array).append(pr[p])
	m.rail_sockets = []
	for sk in socks[0]:
		m.rail_sockets.append(sk)
	var s1r: Array = socks[1]
	s1r.reverse()
	for sk in s1r:
		m.rail_sockets.append(sk)
	var wells: Array = [[], []]
	for want in [Vector2i(half - c.sc(10), h / 2 + c.sc(16)), Vector2i(c.sc(30), h / 2 - c.sc(30))]:
		var pr := _pair(c, want, 2, 2, 5)
		for p in 2:
			if (pr[p] as Vector2i).x >= 0:
				(wells[p] as Array).append(pr[p])
	m.well_sockets = []
	for wl in wells[0]:
		m.well_sockets.append(wl)
	var w1r: Array = wells[1]
	w1r.reverse()
	for wl in w1r:
		m.well_sockets.append(wl)
	# Native villages: Antlered Nomads to the south, Hillforge Guild north.
	m.villages = []
	for v in [[0, c.sc(34), h - c.sc(40)], [1, c.sc(42), c.sc(32)]]:
		var pr := _pair(c, Vector2i(v[1], v[2]), 6, 2, 8)
		for p in 2:
			var at: Vector2i = pr[p]
			if at.x >= 0:
				# Village (3 wide) at the left of the footprint, socket at +4.
				m.villages.append([v[0], at.x, at.y + 1, at.x + 4, at.y + 1])
	# Resources, the same set for each side.
	var spawns: Array = []
	var add_group := func(kind: int, aims: Array, gap: int, near_home: bool = false) -> void:
		var sz: int = Defs.NODES[kind]["size"]
		for aim: Vector2i in aims:
			var pr := _pair(c, aim, sz, gap, sz + 1, near_home)
			for p in 2:
				var at: Vector2i = pr[p]
				if at.x >= 0:
					spawns.append([kind, at.x, at.y])
	var berries: Array = []
	for k in 5:
		berries.append(Vector2i(s0.x + 6 + (k % 3) * 2, s0.y - 8 - (k / 3) * 2))
	add_group.call(Defs.N_BERRY, berries, 0, true)
	# Game animals per biome: elk and turkeys (Verdant), bison (Prairie),
	# caribou and moose (Frost).
	var home_kind := Defs.N_DEER
	var home_n := 8
	var herd_kinds: Array = [Defs.N_DEER, Defs.N_TURKEY, Defs.N_DEER]
	var herd_n: Array = [6, 7, 6]
	if c.type == PRAIRIE:
		home_kind = Defs.N_BISON
		home_n = 4
		herd_kinds = [Defs.N_BISON, Defs.N_BISON, Defs.N_TURKEY, Defs.N_BISON, Defs.N_BISON]
		herd_n = [5, 5, 7, 5, 5]
	elif c.type == FROZEN:
		home_kind = Defs.N_CARIBOU
		herd_kinds = [Defs.N_MOOSE, Defs.N_CARIBOU, Defs.N_MOOSE]
		herd_n = [4, 6, 4]
	var deer: Array = []
	for k in home_n:
		deer.append(Vector2i(s0.x + 8 + (k % 4) * 2, s0.y + 8 + (k / 4) * 2))
	add_group.call(home_kind, deer, 0, true)
	var mines: Array = [Vector2i(s0.x - 7, s0.y - 4), Vector2i(s0.x + 16, s0.y + 22), Vector2i(s0.x + 18, s0.y - 24), Vector2i(half - c.sc(6), h / 2 - c.sc(10))]
	if c.type == HIGHLANDS:
		mines.append_array([Vector2i(half - c.sc(14), h / 2 + c.sc(8)), Vector2i(half - c.sc(10), h / 2 - c.sc(24))])
	add_group.call(Defs.N_MINE, mines, 2)
	for k in herd_kinds.size():
		var aim := Vector2i(c.rng.range_int(s0.x + 14, half - 6), c.rng.range_int(c.sc(14), h - c.sc(14)))
		var cells: Array = []
		for j in int(herd_n[k]):
			cells.append(aim + Vector2i((j % 3) * 2, (j / 3) * 2))
		add_group.call(int(herd_kinds[k]), cells, 0)
	if c.type == LAKES:
		for k in 2:
			var aim := Vector2i(c.sc(44) + c.sc(10), h / 2 + (c.sc(-14) if k == 0 else c.sc(14)))
			var cells: Array = []
			for j in 3:
				cells.append(aim + Vector2i(j * 2, 0))
			add_group.call(Defs.N_BERRY, cells, 0)
	m.node_spawns = spawns
	# Treasures: easier near home, richer further out (the same for both sides).
	m.treasure_spawns = []
	for k in 6:
		var aim := Vector2i(c.rng.range_int(8, half - 6), c.rng.range_int(c.sc(10), h - c.sc(10)))
		var d := Vector2(aim - s0).length()
		var t: int
		if d < 34:
			t = c.rng.range_int(0, 2)
		elif d < 52:
			t = [2, 4][c.rng.range_int(0, 2)]
		else:
			t = [3, 5, 2][c.rng.range_int(0, 3)]
		var pr := _pair(c, aim, 1, 4, 5)
		for p in 2:
			var at: Vector2i = pr[p]
			if at.x >= 0:
				_clear_disc(c, at.x, at.y, 2, true)
				m.treasure_spawns.append([t, at.x, at.y])
	_place_predators(c, add_group)


## Wolf packs that patrol a loop out in the wilds (two per side on Frozen
## Pass), and a bear guarding a wild berry grove on each side. Everything is
## mirrored for fairness and kept well away from both bases.
static func _place_predators(c: Ctx, add_group: Callable) -> void:
	var m := c.m
	var h := c.h
	var half := c.w / 2
	m.predators = []
	var dens: Array = [Vector2i(half - c.sc(12), h / 2 - c.sc(34))]
	if c.type == FROZEN:
		dens.append(Vector2i(half - c.sc(16), h / 2 + c.sc(36)))
	for den: Vector2i in dens:
		var loop: Array[Vector2i] = []
		for off: Vector2i in [Vector2i(0, 0), Vector2i(c.sc(10), c.sc(6)), Vector2i(c.sc(4), c.sc(16)), Vector2i(-c.sc(8), c.sc(8))]:
			var p := _reachable_near(c, den + off)
			if p.x >= 0 and _far_from_bases(c, p, 30):
				loop.append(p)
		if loop.size() < 2:
			continue
		for side in 2:
			var route: Array[Vector2i] = []
			for p: Vector2i in loop:
				route.append(p if side == 0 else c.mirror(p))
			for k in 3:
				m.predators.append([Defs.U_WOLF, route[0].x, route[0].y, route])
	# A wild berry grove with its bear (Great Lakes already has shore groves).
	var grove := Vector2i(c.sc(44) + c.sc(10), h / 2 - c.sc(14)) if c.type == LAKES \
			else Vector2i(half - c.sc(20), h / 2 + c.sc(18))
	if c.type != LAKES:
		var before := m.node_spawns.size()
		var cells: Array = []
		for j in 4:
			cells.append(grove + Vector2i((j % 2) * 2, (j / 2) * 2))
		add_group.call(Defs.N_BERRY, cells, 0)
		if m.node_spawns.size() > before:
			var first: Array = m.node_spawns[before]
			grove = Vector2i(int(first[1]), int(first[2]))
	var lair := _reachable_near(c, grove + Vector2i(1, 1))
	if lair.x >= 0 and _far_from_bases(c, lair, 26):
		for side in 2:
			var at := lair if side == 0 else c.mirror(lair)
			var none: Array[Vector2i] = []
			m.predators.append([Defs.U_BEAR, at.x, at.y, none])


## The nearest walkable tile joined to the bases, within 6 tiles, or (-1, -1).
static func _reachable_near(c: Ctx, p: Vector2i) -> Vector2i:
	for r in 7:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var q := p + Vector2i(dx, dy)
				if c.inb(q.x, q.y) and c.reach[c.i(q.x, q.y)] == 1 and c.m.terrain[c.i(q.x, q.y)] == SimMap.T_GRASS:
					return q
	return Vector2i(-1, -1)


static func _far_from_bases(c: Ctx, p: Vector2i, d: int) -> bool:
	for st: Vector2i in [c.s0, c.s1]:
		if (p.x - st.x) * (p.x - st.x) + (p.y - st.y) * (p.y - st.y) < d * d:
			return false
	return true


## Every walkable area joins the bases: small pockets become forest, bigger
## ones get a path carved to the main area (shortest route, through cliffs,
## rock and forest but never water).
static func _connect(c: Ctx) -> void:
	var m := c.m
	var w := c.w
	var h := c.h
	var n4 := [1, -1, w, -w]
	for _round in 4:
		var comp := PackedInt32Array()
		comp.resize(w * h)
		comp.fill(-1)
		var tiles: Array = [] # component -> PackedInt32Array of its tiles
		for k in w * h:
			if comp[k] != -1 or not SimMap.OPEN[m.terrain[k]]:
				continue
			var id := tiles.size()
			var list := PackedInt32Array([k])
			comp[k] = id
			var head := 0
			while head < list.size():
				var t := list[head]
				head += 1
				var tx := t % w
				for d in 4:
					var nk: int = t + n4[d]
					if (d == 0 and tx == w - 1) or (d == 1 and tx == 0) or nk < 0 or nk >= w * h:
						continue
					if comp[nk] == -1 and SimMap.OPEN[m.terrain[nk]]:
						comp[nk] = id
						list.append(nk)
			tiles.append(list)
		var main := comp[c.i(c.s0.x, c.s0.y)]
		var other := comp[c.i(c.s1.x, c.s1.y)]
		var big := {}
		for id in tiles.size():
			if id == main:
				continue
			var list: PackedInt32Array = tiles[id]
			if list.size() < 40 and id != other:
				for t in list:
					if m.terrain[t] == SimMap.T_GRASS:
						m.terrain[t] = SimMap.T_FOREST
			else:
				big[id] = true
		if big.is_empty():
			return
		# Breadth-first out from the main area until each big pocket is reached.
		var parent := PackedInt32Array()
		parent.resize(w * h)
		parent.fill(-2)
		var q: PackedInt32Array = (tiles[main] as PackedInt32Array).duplicate()
		for t in q:
			parent[t] = -1
		var hit := {}
		var head2 := 0
		while head2 < q.size() and hit.size() < big.size():
			var t := q[head2]
			head2 += 1
			var tx := t % w
			for d in 4:
				var nk: int = t + n4[d]
				if (d == 0 and tx == w - 1) or (d == 1 and tx == 0) or nk < 0 or nk >= w * h:
					continue
				if parent[nk] != -2 or m.terrain[nk] == SimMap.T_WATER:
					continue
				parent[nk] = t
				var cid := comp[nk]
				if cid >= 0 and big.has(cid) and not hit.has(cid):
					hit[cid] = nk
				q.append(nk)
		for cid in hit:
			var t: int = hit[cid]
			while t >= 0 and parent[t] != -1:
				_carve(c, Vector2i(t % w, t / w), Vector2i(t % w, t / w), 1)
				t = parent[t]


# --- Fairness -------------------------------------------------------------------------

## Walking distance (in tile steps) from a tile to every other one.
static func _dist(m: SimMap, from: Vector2i) -> PackedInt32Array:
	var w := m.width
	var d := PackedInt32Array()
	d.resize(w * m.height)
	d.fill(-1)
	var q: Array[int] = [from.y * w + from.x]
	d[q[0]] = 0
	var head := 0
	while head < q.size():
		var t: int = q[head]
		head += 1
		var mask := m.nbr_mask[t]
		for dir in 8:
			if mask & (1 << dir):
				var nt := t + FlowField.DY[dir] * w + FlowField.DX[dir]
				if d[nt] == -1:
					d[nt] = d[t] + 1
					q.append(nt)
	return d


## "" when the map is fair, else the reason it isn't.
static func fairness(m: SimMap) -> String:
	var a := m.starts[0]
	var b := m.starts[1]
	var da := _dist(m, a)
	var db := _dist(m, b)
	var w := m.width
	if da[b.y * w + b.x] < 0:
		return "the bases aren't connected"
	# Territory: tiles each side reaches first.
	var ta := 0
	var tb := 0
	for k in w * m.height:
		if da[k] >= 0 and db[k] >= 0:
			if da[k] < db[k]:
				ta += 1
			elif db[k] < da[k]:
				tb += 1
	if absi(ta - tb) * 100 > (ta + tb) * 12:
		return "territory %d vs %d" % [ta, tb]
	# Wood and room to build near each base.
	var wood := [0, 0]
	var room := [0, 0]
	for k in w * m.height:
		var t := m.terrain[k]
		for p in 2:
			var st: Vector2i = m.starts[p]
			var dx := k % w - st.x
			var dy := k / w - st.y
			var d2 := dx * dx + dy * dy
			if t == SimMap.T_FOREST and d2 <= 22 * 22:
				wood[p] += 1
			elif t == SimMap.T_GRASS and d2 <= 15 * 15:
				room[p] += 1
	if mini(wood[0], wood[1]) < 60 or absi(wood[0] - wood[1]) * 100 > maxi(wood[0], wood[1]) * 35:
		return "wood %d vs %d" % [wood[0], wood[1]]
	if mini(room[0], room[1]) < 420:
		return "room to build %d vs %d" % [room[0], room[1]]
	# Resources: each side's set must be about as far away (on foot).
	var sum := [0, 0]
	var cnt := [0, 0]
	for sp: Array in m.node_spawns:
		var k: int = int(sp[2]) * w + int(sp[1])
		var p := 0 if int(sp[1]) < w / 2 else 1
		var dist: PackedInt32Array = da if p == 0 else db
		var dd := dist[k]
		# Nodes sit on blocked tiles: use the nearest open neighbour.
		if dd < 0:
			for off: Vector2i in [Vector2i(-1, 0), Vector2i(0, -1), Vector2i(2, 0), Vector2i(0, 2), Vector2i(-1, -1), Vector2i(3, 0), Vector2i(0, 3)]:
				var nk: int = (int(sp[2]) + off.y) * w + int(sp[1]) + off.x
				if nk >= 0 and nk < dist.size():
					var v := dist[nk]
					if v >= 0:
						dd = v
						break
		if dd < 0:
			return "a resource can't be reached"
		sum[p] += dd
		cnt[p] += 1
	if cnt[0] != cnt[1]:
		return "resources %d vs %d" % [cnt[0], cnt[1]]
	if absi(sum[0] - sum[1]) * 100 > maxi(sum[0], sum[1]) * 15:
		return "resource distance %d vs %d" % [sum[0], sum[1]]
	return ""
