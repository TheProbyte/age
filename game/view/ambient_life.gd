class_name AmbientLife
extends Node3D
## Background life with no effect on the game: rabbits at the forest edges
## that bolt from passing units, small birds that peck on the ground and take
## off when someone comes near, butterflies over the meadows and fish that
## leap in lakes and rivers. Only drawn where the player can see.

var map: SimMap
var world: SimWorld
var fog: FogOfWar
var effects: Effects

var _rng := RandomNumberGenerator.new()
var _time := 0.0
var _scan_t := 0.0
var _units := {} ## Vector2i cell -> unit positions in it (tiles), refreshed a few times a second

var _rabbit_mm: MultiMesh
var _rabbits: Array = [] ## [pos: Vector2, home: Vector2, from: Vector2, to: Vector2, t: float, rest: float, yaw: float, flee: int]
var _sit_mm: MultiMesh
var _fly_mm: MultiMesh
var _flocks: Array = [] ## [spot: Vector2, birds: Array[Vector2], state 0 ground / 1 flying, t, from, to, rest]
var _bfly_mms: Array[MultiMesh] = []
var _bflies: Array = [] ## [anchor: Vector2, phase, color index]
var _fish_mm: MultiMesh
var _water: PackedInt32Array
var _fish: Array = [] ## [start: Vector3, end: Vector3, t: float] while leaping
var _fish_wait := 2.0

const BIRDS_PER_FLOCK := 6


func setup(p_map: SimMap, p_world: SimWorld, p_fog: FogOfWar, p_effects: Effects, seed_value: int) -> void:
	map = p_map
	world = p_world
	fog = p_fog
	effects = p_effects
	_rng.seed = seed_value + 4242
	var mat := MapView.world_material()
	var area := map.width * map.height
	var edges := _tiles(func(x: int, y: int) -> bool: return _grass(x, y) and _forest_near(x, y))
	var meadow := _tiles(func(x: int, y: int) -> bool: return _grass(x, y) and not _forest_near(x, y))
	_water = _tiles(func(x: int, y: int) -> bool: return map.get_tile(x, y) == SimMap.T_WATER and _water_around(x, y) >= 6)
	# Rabbits at forest edges.
	for _k in mini(area / 300, edges.size()):
		var t := edges[_rng.randi() % edges.size()]
		var p := Vector2(t % map.width + 0.5, t / map.width + 0.5)
		_rabbits.append([p, p, p, p, 1.0, _rng.randf_range(0.5, 4.0), _rng.randf() * TAU, 0])
	_rabbit_mm = _multimesh(WildlifeKit.rabbit(), _rabbits.size(), mat)
	# Small flocks of ground birds in the open.
	for _k in mini(area / 4000, meadow.size()):
		var t := meadow[_rng.randi() % meadow.size()]
		var spot := Vector2(t % map.width + 0.5, t / map.width + 0.5)
		var birds: Array[Vector2] = []
		for b in BIRDS_PER_FLOCK:
			birds.append(spot + Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.8, 0.8)))
		_flocks.append([spot, birds, 0, 0.0, spot, spot, _rng.randf_range(20.0, 60.0)])
	_sit_mm = _multimesh(WildlifeKit.ground_bird(), _flocks.size() * BIRDS_PER_FLOCK, mat)
	_fly_mm = _multimesh(WildlifeKit.flying_bird(), _flocks.size() * BIRDS_PER_FLOCK, mat)
	# Butterflies over the meadows (not in the frost).
	if map.biome != SimMap.BIOME_FROST:
		var cols := [Color("f2c230"), Color("f0f0ea"), Color("e8873a"), Color("9ab8f0")]
		for c in cols:
			_bfly_mms.append(_multimesh(WildlifeKit.butterfly(c), 0, mat))
		var counts := [0, 0, 0, 0]
		for _k in mini(area / 250, meadow.size()):
			var t := meadow[_rng.randi() % meadow.size()]
			var ci := _rng.randi() % cols.size()
			counts[ci] += 1
			_bflies.append([Vector2(t % map.width + 0.5, t / map.width + 0.5), _rng.randf() * TAU, ci])
		for i in cols.size():
			_bfly_mms[i].instance_count = counts[i]
	_fish_mm = _multimesh(WildlifeKit.fish(), 3, mat)


## The part of the map on screen (set by the game each frame); creatures
## outside it are left as they are until the camera comes back. Radius 0 = all.
var view_center := Vector2.ZERO
var view_radius := 0.0
var _frame := 0


func _on_screen(p: Vector2, margin: float = 4.0) -> bool:
	if view_radius <= 0.0:
		return true
	var r := view_radius + margin
	return p.distance_squared_to(view_center) <= r * r


func _process(delta: float) -> void:
	if map == null or not visible:
		return
	_frame += 1
	_time += delta
	_scan_t -= delta
	if _scan_t <= 0.0:
		_scan_t = 0.3
		_scan_units()
	_update_rabbits(delta)
	_update_birds(delta)
	_update_butterflies()
	_update_fish(delta)


const UCELL := 4.0 ## meters per cell of the unit lookup grid


func _scan_units() -> void:
	_units.clear()
	for i in world.entity_count:
		if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] != Defs.WILD:
			var u := Vector2(world.e_x[i] / 1000.0, world.e_y[i] / 1000.0)
			var key := Vector2i(floori(u.x / UCELL), floori(u.y / UCELL))
			if not _units.has(key):
				_units[key] = []
			(_units[key] as Array).append(u)


## The closest unit within r (r up to UCELL) of p, or Vector2.INF. Looks only
## in the nearby cells, so a big army doesn't slow the wildlife down.
func _nearest_unit(p: Vector2, r: float) -> Vector2:
	var best := Vector2.INF
	var bd := r * r
	var cx := floori(p.x / UCELL)
	var cy := floori(p.y / UCELL)
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			var cell: Array = _units.get(Vector2i(cx + ox, cy + oy), [])
			for u: Vector2 in cell:
				var d := u.distance_squared_to(p)
				if d < bd:
					bd = d
					best = u
	return best


func _seen(p: Vector2) -> bool:
	return fog == null or fog.is_visible(int(p.x * 1000.0), int(p.y * 1000.0))


func _update_rabbits(delta: float) -> void:
	for k in _rabbits.size():
		var r: Array = _rabbits[k]
		var pos: Vector2 = r[0]
		if not _on_screen(pos):
			continue
		var t: float = r[4]
		if t < 1.0:
			# Mid-hop: a short arc from `from` to `to`.
			t = minf(t + delta / (0.18 if int(r[7]) > 0 else 0.28), 1.0)
			r[4] = t
			pos = (r[2] as Vector2).lerp(r[3], t)
			r[0] = pos
		else:
			var threat := _nearest_unit(pos, 2.6) if (_frame + k) % 3 == 0 else Vector2.INF
			if threat != Vector2.INF:
				r[7] = 6 # bolt: several quick hops away
				var away := (pos - threat).normalized()
				r[1] = pos + away * 4.0
			r[5] = float(r[5]) - delta
			if int(r[7]) > 0 or float(r[5]) <= 0.0:
				var home: Vector2 = r[1]
				var goal := home + Vector2(_rng.randf_range(-1.5, 1.5), _rng.randf_range(-1.5, 1.5))
				var step := (goal - pos).limit_length(0.55 if int(r[7]) > 0 else 0.35)
				var to := pos + step
				if map.passable(int(to.x), int(to.y)):
					r[2] = pos
					r[3] = to
					r[4] = 0.0
					r[6] = atan2(step.x, step.y)
				if int(r[7]) > 0:
					r[7] = int(r[7]) - 1
				else:
					r[5] = _rng.randf_range(0.6, 3.5) if _rng.randf() < 0.7 else _rng.randf_range(4.0, 9.0)
		var hop := sin(t * PI) * (0.14 if int(r[7]) > 0 else 0.09) if t < 1.0 else 0.0
		var show := _seen(pos)
		var xf := Transform3D(Basis(Vector3.UP, r[6]).scaled(Vector3.ONE * (1.0 if show else 0.001)), Ground.pos(pos.x, pos.y, hop))
		_rabbit_mm.set_instance_transform(k, xf)


func _update_birds(delta: float) -> void:
	for f in _flocks.size():
		var fl: Array = _flocks[f]
		var spot: Vector2 = fl[0]
		var birds: Array = fl[1]
		var flying := int(fl[2]) == 1
		if not flying and not _on_screen(spot, 8.0):
			continue
		if not flying:
			fl[6] = float(fl[6]) - delta
			var threat := _nearest_unit(spot, 3.2) if (_frame + f) % 3 == 0 else Vector2.INF
			if threat != Vector2.INF or float(fl[6]) <= 0.0:
				# Take off and land somewhere else nearby.
				var away := (spot - threat).normalized() if threat != Vector2.INF else Vector2.from_angle(_rng.randf() * TAU)
				var to := spot + away * _rng.randf_range(10.0, 22.0)
				to = Vector2(clampf(to.x, 4.0, map.width - 4.0), clampf(to.y, 4.0, map.height - 4.0))
				if not map.passable(int(to.x), int(to.y)):
					to = spot + Vector2(_rng.randf_range(-6, 6), _rng.randf_range(-6, 6))
				fl[2] = 1
				fl[3] = 0.0
				fl[4] = spot
				fl[5] = to
		else:
			var dur := maxf((fl[4] as Vector2).distance_to(fl[5]) / 4.0, 2.5)
			fl[3] = float(fl[3]) + delta / dur
			if float(fl[3]) >= 1.0:
				fl[2] = 0
				fl[0] = fl[5]
				fl[6] = _rng.randf_range(25.0, 70.0)
				for b in birds.size():
					birds[b] = (fl[5] as Vector2) + Vector2(_rng.randf_range(-0.8, 0.8), _rng.randf_range(-0.8, 0.8))
		var u: float = fl[3]
		var center: Vector2 = (fl[4] as Vector2).lerp(fl[5], u) if flying else spot
		var show := _seen(center)
		for b in birds.size():
			var i := f * BIRDS_PER_FLOCK + b
			var bp: Vector2 = birds[b]
			if flying:
				var off := Vector2(sin(_time * 1.7 + b * 1.1), cos(_time * 1.3 + b * 0.9)) * 0.7
				var p := center + (bp - spot) * 0.6 + off
				var h := sin(u * PI) * 3.2 + 0.6
				var dir := (fl[5] as Vector2) - (fl[4] as Vector2)
				var flap := 0.4 + 0.6 * absf(sin(_time * 14.0 + b))
				var basis := Basis(Vector3.UP, atan2(dir.x, dir.y)).scaled(Vector3(flap, 1, 1))
				_fly_mm.set_instance_transform(i, Transform3D(basis.scaled(Vector3.ONE * (1.0 if show else 0.001)), Ground.pos(p.x, p.y, h)))
				_sit_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3.ZERO))
			else:
				# Pecking: little hops and head dips.
				var peck := maxf(sin(_time * 5.0 + b * 2.3), 0.0) * 0.04
				var yaw := sin(_time * 0.4 + b * 1.7) * 2.0
				var p := bp + Vector2(sin(_time * 0.3 + b), cos(_time * 0.27 + b)) * 0.15
				_sit_mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, yaw).rotated(Vector3.RIGHT, peck * 4.0).scaled(Vector3.ONE * (1.0 if show else 0.001)),
					Ground.pos(p.x, p.y, 0.0)))
				_fly_mm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3.ZERO))


func _update_butterflies() -> void:
	var idx := [0, 0, 0, 0]
	for bf: Array in _bflies:
		var a: Vector2 = bf[0]
		var ph: float = bf[1]
		var ci: int = bf[2]
		if not _on_screen(a):
			idx[ci] += 1
			continue
		var t := _time * 0.6 + ph
		var p := a + Vector2(sin(t) * 0.9 + sin(t * 2.3) * 0.3, cos(t * 0.8) * 0.9 + cos(t * 1.9) * 0.3)
		var h := 0.45 + 0.2 * sin(t * 3.1) + 0.1 * sin(_time * 9.0 + ph)
		var flap := 0.25 + 0.75 * absf(sin(_time * 16.0 + ph * 3.0))
		var dir := Vector2(cos(t) * 0.9, -sin(t * 0.8) * 0.72)
		var show := _seen(p)
		var basis := Basis(Vector3.UP, atan2(dir.x, dir.y)).scaled(Vector3(flap, 1, 1) * (1.0 if show else 0.001))
		_bfly_mms[ci].set_instance_transform(idx[ci], Transform3D(basis, Ground.pos(p.x, p.y, h)))
		idx[ci] += 1


func _update_fish(delta: float) -> void:
	if _water.is_empty():
		return
	_fish_wait -= delta
	if _fish_wait <= 0.0 and _fish.size() < 3:
		_fish_wait = _rng.randf_range(0.8, 2.5)
		var t := _water[_rng.randi() % _water.size()]
		var p := Vector2(t % map.width + _rng.randf(), t / map.width + _rng.randf())
		if _seen(p):
			var d := Vector2.from_angle(_rng.randf() * TAU) * 0.6
			_fish.append([Vector3(p.x, Ground.WATER_Y, p.y), Vector3(p.x + d.x, Ground.WATER_Y, p.y + d.y), 0.0])
			if effects != null:
				effects.dust(Vector3(p.x, Ground.WATER_Y + 0.02, p.y), 2, 0.35, Color(0.86, 0.93, 0.98, 0.8))
	var keep: Array = []
	for fs: Array in _fish:
		fs[2] = float(fs[2]) + delta / 0.7
		if float(fs[2]) < 1.0:
			keep.append(fs)
		elif effects != null:
			effects.dust(fs[1] + Vector3(0, 0.02, 0), 2, 0.3, Color(0.86, 0.93, 0.98, 0.8))
	_fish = keep
	for k in 3:
		if k < _fish.size():
			var fs: Array = _fish[k]
			var u: float = fs[2]
			var a: Vector3 = fs[0]
			var b: Vector3 = fs[1]
			var pos := a.lerp(b, u) + Vector3(0, sin(u * PI) * 0.45, 0)
			var dir := b - a
			var pitch := lerpf(-0.9, 0.9, u)
			var basis := Basis(Vector3.UP, atan2(dir.x, dir.z)) * Basis(Vector3.RIGHT, pitch)
			_fish_mm.set_instance_transform(k, Transform3D(basis, pos))
		else:
			_fish_mm.set_instance_transform(k, Transform3D(Basis().scaled(Vector3.ONE * 0.001), Vector3.ZERO))


func _multimesh(mesh: ArrayMesh, count: int, mat: Material) -> MultiMesh:
	mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = count
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Covers the whole map: instances move anywhere.
	mmi.custom_aabb = AABB(Vector3(0, -2, 0), Vector3(map.width, 12, map.height))
	add_child(mmi)
	return mm


func _tiles(pred: Callable) -> PackedInt32Array:
	var out := PackedInt32Array()
	for y in range(4, map.height - 4):
		for x in range(4, map.width - 4):
			if pred.call(x, y):
				var near_base := false
				for st: Vector2i in map.starts:
					if absi(st.x - x) < 9 and absi(st.y - y) < 9:
						near_base = true
				if not near_base:
					out.append(y * map.width + x)
	return out


func _grass(x: int, y: int) -> bool:
	return map.get_tile(x, y) == SimMap.T_GRASS


func _forest_near(x: int, y: int) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if map.in_bounds(x + d.x, y + d.y) and map.get_tile(x + d.x, y + d.y) == SimMap.T_FOREST:
			return true
	return false


func _water_around(x: int, y: int) -> int:
	var n := 0
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			if map.in_bounds(x + ox, y + oy) and map.get_tile(x + ox, y + oy) == SimMap.T_WATER:
				n += 1
	return n
