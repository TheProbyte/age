class_name MapView
extends Node3D
## Terrain and static scenery: a vertex-colored ground mesh with soft
## painted gradients, plus MultiMesh trees, rocks and the Town Halls.

var map: SimMap
var _tree_mm: Array[MultiMesh] = []
## Low-detail twins of _tree_mm that only cast the trees' shadows.
var _tree_shadow_mm: Array[MultiMesh] = []
var _tree_slot: Dictionary = {} ## tile index -> [index into _tree_mm, instance]
## [MultiMeshInstance3D, full mesh, low-detail mesh] swapped by zoom.
var _lod: Array = []
var _far := false


func build(p_map: SimMap, seed_value: int) -> void:
	map = p_map
	ArtStyle.tint_scale = 0.1 if map.biome == SimMap.BIOME_FROST else 1.0
	_build_ground(seed_value)
	MeshKit.grading = true
	_build_scenery(seed_value)
	MeshKit.grading = false
	_build_birds(seed_value)


# --- Birds: a few small flocks wheeling over the map -----------------------------

var _birds: MultiMesh
var _flocks: Array = [] ## [center: Vector3, radius, speed, phase, count]
var _bird_t := 0.0


func _build_birds(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 99
	var col := Color("3a3530") if map.biome != SimMap.BIOME_FROST else Color("4a4f57")
	var wing := MeshKit.combine([
		[MeshKit.box(Vector3(0.34, 0.03, 0.1)), MeshKit.at(Vector3(-0.16, 0.04, 0), Vector3(0, 0, 18)), col],
		[MeshKit.box(Vector3(0.34, 0.03, 0.1)), MeshKit.at(Vector3(0.16, 0.04, 0), Vector3(0, 0, -18)), col],
		[MeshKit.box(Vector3(0.07, 0.06, 0.22)), MeshKit.at(Vector3(0, 0.02, 0.02)), col],
	])
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wing.surface_set_material(0, mat)
	var total := 0
	for k in 3:
		var n := rng.randi_range(4, 7)
		_flocks.append([Vector3(rng.randf_range(20, map.width - 20), rng.randf_range(5.5, 7.5) + maxf(Ground.top - 1.5, 0.0), rng.randf_range(20, map.height - 20)),
			rng.randf_range(6.0, 12.0), rng.randf_range(0.12, 0.22) * (1.0 if k % 2 == 0 else -1.0), rng.randf() * TAU, n])
		total += n
	_birds = MultiMesh.new()
	_birds.transform_format = MultiMesh.TRANSFORM_3D
	_birds.mesh = wing
	_birds.instance_count = total
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _birds
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _process(delta: float) -> void:
	if not _shaking.is_empty() or not _falling.is_empty():
		_animate_trees(delta)
	if _birds == null:
		return
	_bird_t += delta
	var idx := 0
	for f: Array in _flocks:
		var c: Vector3 = f[0]
		var r: float = f[1]
		var sp: float = f[2]
		for k in int(f[4]):
			var a: float = float(f[3]) + _bird_t * sp - k * 0.09 * signf(sp)
			var rr := r + (k % 3) * 0.6
			var p := c + Vector3(cos(a) * rr, sin(_bird_t * 0.7 + k) * 0.3, sin(a) * rr)
			var tangent := Vector3(-sin(a), 0, cos(a)) * signf(sp)
			var flap := 0.35 + 0.65 * absf(sin(_bird_t * 9.0 + k * 1.3))
			var b := Basis.looking_at(-tangent, Vector3.UP) * Basis.from_scale(Vector3(0.5 + 0.8 * flap, 1.0 + flap, 1.3))
			_birds.set_instance_transform(idx, Transform3D(b, p))
			idx += 1


## Hides the tree on a tile once it has been cut down.
var _shaking: Array = [] ## [variant, instance, base Transform3D, time]
var _falling: Array = [] ## [variant, instance, base Transform3D, time, axis]


## A quick shiver when an axe bites.
func shake_tree(x: int, y: int) -> void:
	var key := map.idx(x, y)
	if not _tree_slot.has(key):
		return
	var slot: Array = _tree_slot[key]
	for sh: Array in _shaking:
		if sh[0] == slot[0] and sh[1] == slot[1]:
			sh[3] = 0.0
			return
	_shaking.append([slot[0], slot[1], _tree_mm[slot[0]].get_instance_transform(slot[1]), 0.0])


## The tree topples over, then sinks away.
func fell_tree(x: int, y: int) -> void:
	var key := map.idx(x, y)
	if not _tree_slot.has(key):
		return
	var slot: Array = _tree_slot[key]
	var base := _tree_mm[slot[0]].get_instance_transform(slot[1])
	for k in range(_shaking.size() - 1, -1, -1):
		var sh: Array = _shaking[k]
		if sh[0] == slot[0] and sh[1] == slot[1]:
			base = sh[2]
			_shaking.remove_at(k)
	var a := float((x * 73 + y * 31) % 628) / 100.0
	_falling.append([slot[0], slot[1], base, 0.0, Vector3(cos(a), 0, sin(a))])
	_tree_slot.erase(key)


func _animate_trees(delta: float) -> void:
	var keep: Array = []
	for sh: Array in _shaking:
		sh[3] = float(sh[3]) + delta
		var t: float = sh[3]
		var base: Transform3D = sh[2]
		if t > 0.45:
			_tree_set(sh[0], sh[1], base)
			continue
		var wob := sin(t * 38.0) * 0.07 * (1.0 - t / 0.45)
		_tree_set(sh[0], sh[1], Transform3D(Basis(Vector3.RIGHT, wob) * base.basis, base.origin))
		keep.append(sh)
	_shaking = keep
	var keep2: Array = []
	for f: Array in _falling:
		f[3] = float(f[3]) + delta
		var t2: float = f[3]
		var base2: Transform3D = f[2]
		var ang := minf(t2 / 0.9, 1.0)
		ang = ang * ang * PI * 0.48
		var sink := maxf(t2 - 1.6, 0.0) * 0.6
		var xf := Transform3D(Basis(f[4], ang) * base2.basis, base2.origin - Vector3(0, sink, 0))
		if t2 > 3.0:
			xf = Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), base2.origin)
		_tree_set(f[0], f[1], xf)
		if t2 <= 3.0:
			keep2.append(f)
	_falling = keep2


func hide_tree(x: int, y: int) -> void:
	var key := map.idx(x, y)
	if not _tree_slot.has(key):
		return
	var slot: Array = _tree_slot[key]
	var xf := _tree_mm[slot[0]].get_instance_transform(slot[1])
	_tree_set(slot[0], slot[1], Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), xf.origin))
	_tree_slot.erase(key)


## Moves one tree (and its shadow).
func _tree_set(k: int, i: int, xf: Transform3D) -> void:
	_tree_mm[k].set_instance_transform(i, xf)
	if k < _tree_shadow_mm.size() and _tree_shadow_mm[k] != null:
		_tree_shadow_mm[k].set_instance_transform(i, xf)


## Zoomed far out, trees and rocks switch to their low-detail models and the
## smallest ground cover is left out.
func set_far(far: bool) -> void:
	if far == _far:
		return
	_far = far
	for e: Array in _lod:
		var mmi := e[0] as MultiMeshInstance3D
		if is_instance_valid(mmi):
			mmi.multimesh.mesh = e[2] if far else e[1]
	for d in _decor:
		if is_instance_valid(d):
			d.visible = _decor_on and not far


func _build_ground(seed_value: int) -> void:
	Ground.build(map)
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.035
	var detail := FastNoiseLite.new()
	detail.seed = seed_value + 1
	detail.frequency = 0.18
	var pal := palette(map.biome)
	var grass_a: Color = pal["grass_a"]
	var grass_b: Color = pal["grass_b"]
	var forest_floor: Color = pal["forest"]
	var rock_floor: Color = pal["rock"]
	var dirt: Color = pal["dirt"]
	var sand: Color = pal["sand"]
	var lakebed: Color = pal["lakebed"]
	var roads := _road_tiles()

	var w := map.width
	var h := map.height
	# Tile colors first, then each vertex averages its four neighboring tiles,
	# which gives soft painted edges.
	var tile_col: Array[Color] = []
	tile_col.resize(w * h)
	for y in h:
		for x in w:
			var t := map.get_tile(x, y)
			var n := noise.get_noise_2d(x, y) * 0.5 + 0.5
			var c: Color
			match t:
				SimMap.T_FOREST:
					c = forest_floor.lerp(grass_a, 0.25 * n)
				SimMap.T_ROCK:
					c = rock_floor
					if map.biome == SimMap.BIOME_FROST and Ground.at(x + 0.5, y + 0.5) > 3.6:
						c = Color("f4f8fa")
				SimMap.T_BUILDING:
					c = dirt
				SimMap.T_WATER, SimMap.T_BRIDGE:
					c = lakebed
				SimMap.T_FORD:
					c = sand.darkened(0.18).lerp(rock_floor, 0.4)
				SimMap.T_CLIFF:
					c = rock_floor.darkened(0.12)
				_:
					c = grass_a.lerp(grass_b, n)
					c = c.lerp(c.darkened(0.08), detail.get_noise_2d(x, y) * 0.5 + 0.5)
					if _near_water(x, y):
						c = c.lerp(sand, 0.75)
					elif roads.has(y * w + x):
						c = c.lerp(dirt.darkened(0.08), 0.82)
			# High ground is a touch lighter and drier.
			if map.level[y * w + x] > 0 and t != SimMap.T_ROCK:
				c = c.lightened(0.035 * map.level[y * w + x])
			tile_col[y * w + x] = c

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var row := w + 1
	for vy in h + 1:
		for vx in row:
			var acc := Color(0, 0, 0)
			var cnt := 0
			for oy in [-1, 0]:
				for ox in [-1, 0]:
					var tx: int = vx + ox
					var ty: int = vy + oy
					if tx >= 0 and ty >= 0 and tx < w and ty < h:
						acc += tile_col[ty * w + tx]
						cnt += 1
			acc /= float(cnt)
			# Town Hall plazas get a dirt apron.
			for sp in map.starts:
				var d := Vector2(vx - sp.x, vy - sp.y).length()
				if d < 5.0:
					acc = acc.lerp(dirt, clampf((5.0 - d) / 2.0, 0.0, 0.8))
			st.set_color(acc.srgb_to_linear())
			var vp := Vector3(vx, Ground.hv[vy * row + vx], vy)
			# Corners on a cliff are nudged off the grid so cliff lines wander
			# instead of stepping tile by tile. Walkable ground next to a cliff
			# is level, so this doesn't change the height anything stands at.
			if vx > 0 and vy > 0 and vx < w and vy < h and _touches_cliff(vx, vy):
				vp.x += (Ground._hash01(vx, vy) - 0.5) * 0.7
				vp.z += (Ground._hash01(vy + 977, vx + 31) - 0.5) * 0.7
			st.add_vertex(vp)
	for y in h:
		for x in w:
			var i0 := y * row + x
			var i1 := i0 + 1
			var i2 := i0 + row
			var i3 := i2 + 1
			st.add_index(i0)
			st.add_index(i1)
			st.add_index(i2)
			st.add_index(i1)
			st.add_index(i3)
			st.add_index(i2)
	st.generate_normals()
	var mesh := st.commit()
	mesh.surface_set_material(0, ground_material(map.biome))
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	# No terrain shadows: hill shading in the shader darkens the far sides of
	# slopes, which reads cleaner on cliff faces and is cheaper on phones.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	mi.set_instance_shader_parameter("ground", 1.0)
	_build_water()
	_build_bridges()


func _touches_cliff(vx: int, vy: int) -> bool:
	for oy in [-1, 0]:
		for ox in [-1, 0]:
			if map.get_tile(vx + ox, vy + oy) == SimMap.T_CLIFF:
				return true
	return false


static var _ground_mat: ShaderMaterial = null


## The ground shares the world shader, but its steep faces turn to layered
## rock (cliffs, banks and mountain sides).
static func ground_material(biome: int) -> ShaderMaterial:
	if _ground_mat == null:
		_ground_mat = ShaderMaterial.new()
		_ground_mat.shader = world_material().shader
		_ground_mat.set_shader_parameter("slope_rock", 1.0)
	# Cool grey stone, so cliffs never read as dirt tracks.
	var a := Color("9a978f")
	var b := Color("615d58")
	if biome == SimMap.BIOME_PRAIRIE:
		a = Color("b0957a")
		b = Color("7a5d48")
	elif biome == SimMap.BIOME_FROST:
		a = Color("8f98a3")
		b = Color("565f6b")
	a = ArtStyle.grade_palette(a)
	b = ArtStyle.grade_palette(b)
	# Hill shading lights the slopes from the style's sun.
	var sr: Vector3 = ArtStyle.val("sun_rot", Vector3(-55, -30, 0))
	var to_sun := Basis.from_euler(Vector3(deg_to_rad(sr.x), deg_to_rad(sr.y), deg_to_rad(sr.z))) * Vector3(0, 0, 1)
	_ground_mat.set_shader_parameter("sun_dir", to_sun)
	_ground_mat.set_shader_parameter("rock_a", a)
	_ground_mat.set_shader_parameter("rock_b", b)
	return _ground_mat


## Ground colors per biome, graded by the art style.
static func palette(biome: int) -> Dictionary:
	var raw := _raw_palette(biome)
	var out := {}
	for k in raw:
		out[k] = raw[k] if k == "sky" else ArtStyle.grade_palette(raw[k])
	return out


static func _raw_palette(biome: int) -> Dictionary:
	match biome:
		SimMap.BIOME_PRAIRIE:
			return {"grass_a": Color("b8bf62"), "grass_b": Color("d6cc7c"), "forest": Color("7d8a45"),
				"rock": Color("a89c86"), "dirt": Color("c9a874"), "sand": Color("dccb92"), "lakebed": Color("6f8a6a"),
				"sky": Color("b8d4e0")}
		SimMap.BIOME_FROST:
			return {"grass_a": Color("e4ecf0"), "grass_b": Color("f4f8fa"), "forest": Color("c3d1d6"),
				"rock": Color("9aa3ad"), "dirt": Color("b9b1a2"), "sand": Color("d8dde0"), "lakebed": Color("7d9bb0"),
				"sky": Color("c9d8e4")}
	return {"grass_a": Color("8cbf5b"), "grass_b": Color("b4cf6e"), "forest": Color("5d8a45"),
		"rock": Color("a09a88"), "dirt": Color("c9b27a"), "sand": Color("d9c98f"), "lakebed": Color("5e8a7a"),
		"sky": Color("9fc6d9")}


func _near_water(x: int, y: int) -> bool:
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			var tx: int = x + ox
			var ty: int = y + oy
			if map.in_bounds(tx, ty) and _wet(map.get_tile(tx, ty)):
				return true
	return false


## Tiles with water on them: lakes, rivers, fords and under bridges.
static func _wet(t: int) -> bool:
	return t == SimMap.T_WATER or t == SimMap.T_FORD or t == SimMap.T_BRIDGE


## How deep a tile reads in the water shader: open water 1, a ford 0.3.
static func _depth(t: int) -> float:
	if t == SimMap.T_WATER or t == SimMap.T_BRIDGE:
		return 1.0
	if t == SimMap.T_FORD:
		return 0.18
	return 0.0


var _roads: Dictionary = {} ## tile index -> true for worn paths


## Worn dirt paths: from each Town Hall to the middle of the map, and from
## each native village to the nearest path. They're routed over walkable
## ground, so they wind through fords, over the bridge and up the ramps.
func _road_tiles() -> Dictionary:
	var out := {}
	var center := _nearest_open(Vector2i(map.width / 2, map.height / 2))
	for sp in map.starts:
		var from := _nearest_open(Vector2i(sp.x + (4 if sp.x < map.width / 2 else -4), sp.y + 3))
		if from.x < 0 or center.x < 0:
			continue
		var path := SimNav.astar(map, from.x, from.y, center.x, center.y, center.x, center.y, 60000)
		_paint_path(out, path)
	for v: Array in map.villages:
		var gate := _nearest_open(Vector2i(int(v[1]) + 1, int(v[2]) + 4))
		if gate.x >= 0 and not out.is_empty():
			_paint_path(out, _path_to_any(gate, out))
	_roads = out
	return out


## The walkable tile nearest to p (searched in growing rings), or (-1, -1).
func _nearest_open(p: Vector2i) -> Vector2i:
	for r in 8:
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if maxi(absi(dx), absi(dy)) != r:
					continue
				var q := p + Vector2i(dx, dy)
				if map.in_bounds(q.x, q.y) and map.passable(q.x, q.y) and map.get_tile(q.x, q.y) != SimMap.T_BRIDGE:
					return q
	return Vector2i(-1, -1)


## Tiles of the shortest walk from `from` to any tile in `targets`.
func _path_to_any(from: Vector2i, targets: Dictionary) -> PackedInt32Array:
	var w := map.width
	var parent := PackedInt32Array()
	parent.resize(w * map.height)
	parent.fill(-2)
	var start := from.y * w + from.x
	parent[start] = -1
	var queue := PackedInt32Array([start])
	var head := 0
	var found := -1
	while head < queue.size():
		var cur := queue[head]
		head += 1
		if targets.has(cur):
			found = cur
			break
		var m := map.nbr_mask[cur]
		for d in 8:
			if (m >> d) & 1 == 0:
				continue
			var ni := cur + FlowField.DY[d] * w + FlowField.DX[d]
			if parent[ni] == -2:
				parent[ni] = cur
				queue.append(ni)
	var path := PackedInt32Array()
	while found >= 0 and found != start:
		path.append(found)
		found = parent[found]
	return path


## Paints a path two tiles wide, swaying gently so it doesn't look ruled.
func _paint_path(out: Dictionary, path: PackedInt32Array) -> void:
	var w := map.width
	for k in path.size():
		var x := path[k] % w
		var y := path[k] / w
		var sway := int(round(sin(k * 0.21 + x * 0.05) * 1.2))
		for o: Vector2i in [Vector2i(0, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(sway, 0), Vector2i(0, sway)]:
			var tx := x + o.x
			var ty := y + o.y
			if map.in_bounds(tx, ty) and map.get_tile(tx, ty) == SimMap.T_GRASS:
				out[ty * w + tx] = true


## One water surface over every lake, river and ford tile and its shore
## ring. Vertex color: red = depth, green = river current.
func _build_water() -> void:
	var w := map.width
	var h := map.height
	var river := map.map_type == MapGen.RIVER
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	for y in h:
		for x in w:
			if not _near_water(x, y):
				continue
			any = true
			var corners := [Vector2i(x, y), Vector2i(x + 1, y), Vector2i(x + 1, y + 1), Vector2i(x, y + 1)]
			var depth: Array[float] = []
			for c: Vector2i in corners:
				var wet := 0.0
				for oy in [-1, 0]:
					for ox in [-1, 0]:
						wet += _depth(map.get_tile(clampi(c.x + ox, 0, w - 1), clampi(c.y + oy, 0, h - 1)))
				depth.append(wet / 4.0)
			for k in [0, 1, 2, 0, 2, 3]:
				var c: Vector2i = corners[k]
				st.set_color(Color(depth[k], 1.0 if river else 0.0, 0))
				st.set_normal(Vector3.UP)
				st.add_vertex(Vector3(c.x, Ground.WATER_Y, c.y))
	if not any:
		return
	var mesh := st.commit()
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/water.gdshader")
	if map.biome == SimMap.BIOME_FROST and not river:
		mat.set_shader_parameter("ice", 1.0)
	mesh.surface_set_material(0, mat)
	windy(mat)
	water_mats.append(mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Timber bridges over the river: a plank deck on every bridge tile, rails
## along the sides and short ramps down to the banks at the ends.
func _build_bridges() -> void:
	var parts: Array = []
	var beam := Color("5a4230")
	var post := Color("4a3626")
	for y in map.height:
		for x in map.width:
			if map.get_tile(x, y) != SimMap.T_BRIDGE:
				continue
			var c := Vector3(x + 0.5, Ground.DECK_Y, y + 0.5)
			# Which way the bridge runs: along the axis with land at its ends.
			var along_x := _bridge_axis_x(x, y)
			var travel := Vector2i(1, 0) if along_x else Vector2i(0, 1)
			parts.append([MeshKit.box(Vector3(1.0, 0.05, 1.0)), MeshKit.at(c + Vector3(0, -0.06, 0)), beam])
			for k in 4:
				var off := -0.375 + k * 0.25
				var plank := Vector3(0.21, 0.05, 0.98) if along_x else Vector3(0.98, 0.05, 0.21)
				var pp := c + (Vector3(off, -0.02, 0) if along_x else Vector3(0, -0.02, off))
				var shade := 0.9 + Ground._hash01(x * 4 + k, y) * 0.2
				parts.append([MeshKit.box(plank), MeshKit.at(pp), Color(0.52 * shade, 0.39 * shade, 0.27 * shade)])
			# Piers stand in the water under every other tile.
			if (x + y) % 2 == 0:
				parts.append([MeshKit.box(Vector3(0.16, 0.8, 0.16)), MeshKit.at(c + Vector3(0, -0.45, 0)), post])
			for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var nx := x + d.x
				var ny := y + d.y
				if not map.in_bounds(nx, ny) or map.get_tile(nx, ny) == SimMap.T_BRIDGE:
					continue
				var edge := c + Vector3(d.x, 0, d.y) * 0.46
				var lengthwise := absi(d.x) == travel.x and absi(d.y) == travel.y
				var nt := map.get_tile(nx, ny)
				if not lengthwise and (nt == SimMap.T_WATER or nt == SimMap.T_FORD):
					# A railing along the water side.
					var rail := Vector3(0.06, 0.06, 1.0) if d.x != 0 else Vector3(1.0, 0.06, 0.06)
					parts.append([MeshKit.box(rail), MeshKit.at(edge + Vector3(0, 0.3, 0)), beam])
					parts.append([MeshKit.box(rail * Vector3(1, 0.7, 1)), MeshKit.at(edge + Vector3(0, 0.16, 0)), beam])
					parts.append([MeshKit.box(Vector3(0.08, 0.38, 0.08)), MeshKit.at(edge + Vector3(0, 0.13, 0)), post])
				elif lengthwise and map.passable(nx, ny):
					# A ramp down to the bank.
					var far := Vector3(nx + 0.5, 0, ny + 0.5) - Vector3(d.x, 0, d.y) * 0.1
					var gh := Ground.at(far.x, far.z)
					var mid := (c + Vector3(d.x, 0, d.y) * 0.5 + Vector3(far.x, gh, far.z)) * 0.5
					var run := 0.4
					var drop := Ground.DECK_Y - gh
					var ang := rad_to_deg(atan2(drop, run))
					var rot := Vector3(0, 0, -ang * signf(d.x)) if d.x != 0 else Vector3(ang * signf(d.y), 0, 0)
					var slope_len := sqrt(run * run + drop * drop) + 0.06
					var size := Vector3(slope_len, 0.06, 0.96) if d.x != 0 else Vector3(0.96, 0.06, slope_len)
					parts.append([MeshKit.box(size), MeshKit.at(mid + Vector3(0, -0.03, 0), rot), beam])
	if parts.is_empty():
		return
	var mesh := MeshKit.combine(parts)
	mesh.surface_set_material(0, world_material())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	add_child(mi)


## Stepping stones poke out of the fords so crossings read at a glance.
func _build_ford_stones(mat: Material) -> void:
	var stone := MeshKit.combine([[MeshKit.ball(0.14, 6, 2), MeshKit.at(Vector3.ZERO, Vector3.ZERO, Vector3(1.3, 0.45, 1.0)), Color("a6a39c")]])
	stone.surface_set_material(0, mat)
	var xfs: Array = []
	for y in map.height:
		for x in map.width:
			if map.get_tile(x, y) != SimMap.T_FORD:
				continue
			for k in 2:
				var hx := Ground._hash01(x * 3 + k, y * 5)
				var hz := Ground._hash01(y * 7 + k, x * 11)
				var sc := 0.7 + Ground._hash01(x + k * 13, y + 17) * 0.6
				xfs.append(Transform3D(Basis(Vector3.UP, hx * TAU).scaled(Vector3.ONE * sc),
						Vector3(x + 0.15 + hx * 0.7, Ground.WATER_Y + 0.02, y + 0.15 + hz * 0.7)))
	if not xfs.is_empty():
		_add_chunked(stone, xfs, false)


func _bridge_axis_x(x: int, y: int) -> bool:
	# Walk along each axis through bridge tiles and see which reaches land.
	for d in [1, -1]:
		var nx: int = x + d
		while map.in_bounds(nx, y) and map.get_tile(nx, y) == SimMap.T_BRIDGE:
			nx += d
		if map.in_bounds(nx, y) and map.passable(nx, y):
			return true
	return false


static var _world_mat: ShaderMaterial = null
## Materials on the world shader that feel the wind (flags, trees, crops).
static var _wind_mats: Array[ShaderMaterial] = []
static var wind_now := 0.5
## The water surfaces (rain rings land on these).
var water_mats: Array[ShaderMaterial] = []


## Shared vertex-color toon material that respects the fog of war.
static func world_material() -> ShaderMaterial:
	if _world_mat == null:
		_world_mat = ShaderMaterial.new()
		_world_mat.shader = load("res://view/world.gdshader")
		windy(_world_mat)
	return _world_mat


## Lets a world-shader material move with the wind.
static func windy(mat: ShaderMaterial) -> void:
	if not _wind_mats.has(mat):
		_wind_mats.append(mat)
	mat.set_shader_parameter("wind", wind_now)


## How hard the wind blows (0 calm .. 1 a gale) for flags, trees and crops.
static func set_wind(w: float) -> void:
	wind_now = w
	var keep: Array[ShaderMaterial] = []
	for m in _wind_mats:
		if is_instance_valid(m):
			m.set_shader_parameter("wind", w)
			keep.append(m)
	_wind_mats = keep


## Rain on the water (0..1).
func set_rain(r: float) -> void:
	for m in water_mats:
		m.set_shader_parameter("rain", r)


## Hill shading follows the sun as it moves (a direction toward the sun).
func set_sun_dir(to_sun: Vector3) -> void:
	if _ground_mat != null:
		_ground_mat.set_shader_parameter("sun_dir", to_sun)


var _sway_mat: ShaderMaterial = null


## Scenery shares the world shader but sways gently in the wind.
func _scenery_material() -> ShaderMaterial:
	if _sway_mat == null:
		_sway_mat = ShaderMaterial.new()
		_sway_mat.shader = world_material().shader
		_sway_mat.set_shader_parameter("sway", 0.035)
		windy(_sway_mat)
	return _sway_mat


func _build_scenery(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	# Tree mixes per biome (7 oak, 8 cottonwood, 9 snowy fir come from
	# SceneryKit). The first variant also stands alone in the open, bigger.
	var variants: Array = [TREE_OAK, 1, 4, 5, 0]
	var weights: Array = [4, 2, 3, 2, 1]
	if map.biome == SimMap.BIOME_FROST:
		variants = [2, TREE_SNOWY_FIR, 6]
		weights = [5, 3, 2]
	elif map.biome == SimMap.BIOME_PRAIRIE:
		variants = [TREE_COTTONWOOD, 3, 4]
		weights = [4, 4, 1]
	var wsum := 0
	for wv in weights:
		wsum += int(wv)
	var tree_xf: Array = []
	for _v in variants:
		tree_xf.append([])
	var rock_xf: Array[Transform3D] = []
	for y in map.height:
		for x in map.width:
			var t := map.get_tile(x, y)
			if t == SimMap.T_FOREST:
				var jitter := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
				var s := rng.randf_range(0.8, 1.25)
				# Young trees fringe the forest, leaning out into the open.
				var open := Vector3.ZERO
				for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
					if map.in_bounds(x + d.x, y + d.y) and map.passable(x + d.x, y + d.y):
						open += Vector3(d.x, 0, d.y)
				var lone := _forest_around(x, y) == 0
				if lone:
					# A lone tree in the open grows big and spreading.
					s *= rng.randf_range(1.25, 1.55)
				elif open != Vector3.ZERO:
					jitter += open.normalized() * rng.randf_range(0.05, 0.3)
					s *= rng.randf_range(0.62, 0.92)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s))
				var roll := rng.randi() % wsum
				var v := 0
				while roll >= int(weights[v]):
					roll -= int(weights[v])
					v += 1
				if lone:
					v = 0
				var tp := Vector3(x + 0.5, 0, y + 0.5) + jitter
				tp.y = Ground.at(tp.x, tp.z) - 0.05
				(tree_xf[v] as Array).append([Transform3D(b, tp), map.idx(x, y)])
			elif t == SimMap.T_ROCK and rng.randf() < (0.5 if Ground.at(x + 0.5, y + 0.5) < map.level[y * map.width + x] * Ground.LEVEL_H + 0.3 else 0.1):
				# Scattered boulders along a mountain's foot and a few crags
				# higher up: the slopes themselves are drawn as rock.
				var s := rng.randf_range(0.6, 1.5)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
				rock_xf.append(Transform3D(b, Ground.pos(x + 0.5, y + 0.5, -0.05)))
			elif t == SimMap.T_CLIFF and rng.randf() < 0.3:
				# Fallen boulders break up the cliff faces.
				var s := rng.randf_range(0.45, 0.8)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.8, s))
				var bp := Vector3(x + rng.randf_range(0.2, 0.8), 0, y + rng.randf_range(0.2, 0.8))
				rock_xf.append(Transform3D(b, Ground.pos(bp.x, bp.z, -0.08)))
	var mat := _scenery_material()
	for v in variants.size():
		var mesh := _tree_mesh(variants[v])
		mesh.surface_set_material(0, mat)
		var lite := MeshKit.lite_of(func() -> ArrayMesh: return _tree_mesh(variants[v]), 0.58)
		lite.surface_set_material(0, mat)
		# One MultiMesh per map chunk; a tree's slot is [multimesh, instance].
		var buckets := {}
		for e: Array in tree_xf[v]:
			var o: Vector3 = (e[0] as Transform3D).origin
			var key := Vector2i(int(o.x) / CHUNK, int(o.z) / CHUNK)
			if not buckets.has(key):
				buckets[key] = []
			(buckets[key] as Array).append(e)
		for key: Vector2i in buckets:
			var entries: Array = buckets[key]
			var xfs: Array = []
			for j in entries.size():
				xfs.append(entries[j][0])
				_tree_slot[int(entries[j][1])] = [_tree_mm.size(), j]
			var mm := _add_multimesh(mesh, xfs)
			var mmi := get_child(get_child_count() - 1) as MultiMeshInstance3D
			_tree_mm.append(mm)
			_tree_shadow_mm.append(_shadow_twin(mmi, lite))
			_lod.append([mmi, mesh, lite])
	var rmesh := MeshKit.rock()
	rmesh.surface_set_material(0, mat)
	var rlite := MeshKit.lite_of(func() -> ArrayMesh: return MeshKit.rock(), 0.2)
	rlite.surface_set_material(0, mat)
	for mmi in _add_chunked(rmesh, rock_xf):
		_shadow_twin(mmi, rlite)
	_build_decor(rng, mat)
	_build_props(rng, mat)
	_build_ford_stones(mat)
	_build_cover(rng, mat)
	_build_fences(mat)


const TREE_OAK := 7
const TREE_COTTONWOOD := 8
const TREE_SNOWY_FIR := 9


func _tree_mesh(variant: int) -> ArrayMesh:
	match variant:
		TREE_OAK:
			return SceneryKit.oak()
		TREE_COTTONWOOD:
			return SceneryKit.cottonwood()
		TREE_SNOWY_FIR:
			return SceneryKit.snowy_fir()
	return MeshKit.tree(variant)


## Forest tiles among the eight around (x, y).
func _forest_around(x: int, y: int) -> int:
	var n := 0
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			if (ox != 0 or oy != 0) and map.in_bounds(x + ox, y + oy) and map.get_tile(x + ox, y + oy) == SimMap.T_FOREST:
				n += 1
	return n


## Ground cover that comes in patches, per biome: meadows of tall grass,
## ferns under the forest edge, prairie grass with sage and sunflowers, snow
## drifts and dead shrubs in the frost. Hidden on low graphics.
func _build_cover(rng: RandomNumberGenerator, mat: Material) -> void:
	var patch := FastNoiseLite.new()
	patch.seed = rng.randi()
	patch.frequency = 0.07
	var bloom := FastNoiseLite.new()
	bloom.seed = rng.randi()
	bloom.frequency = 0.11
	var biome := map.biome
	var meshes: Array[ArrayMesh] = []
	match biome:
		SimMap.BIOME_PRAIRIE:
			meshes = [SceneryKit.tall_grass(Color("dcc47c"), Color("c4a862"), 0.6), SceneryKit.sage(),
				SceneryKit.sunflower(), SceneryKit.tall_grass(Color("b3ad5c"), Color("9c964e"), 0.42)]
		SimMap.BIOME_FROST:
			meshes = [SceneryKit.snow_drift(palette(biome)["grass_b"]), SceneryKit.dead_shrub(),
				SceneryKit.tall_grass(Color("a8ad9a"), Color("8f9684"), 0.34)]
		_:
			meshes = [SceneryKit.tall_grass(Color("9cc257"), Color("80a845"), 0.55), SceneryKit.fern(Color("4f8a3a")),
				SceneryKit.tall_grass(Color("a9c862"), Color("8db04e"), 0.38)]
	var lists: Array = []
	for _m in meshes:
		lists.append([])
	var starts: Array = map.starts
	for y in map.height:
		for x in map.width:
			var t := map.get_tile(x, y)
			var k := y * map.width + x
			var r := rng.randf()
			var p := patch.get_noise_2d(x, y)
			var edge := t == SimMap.T_FOREST and _forest_around(x, y) < 8
			if t != SimMap.T_GRASS and not edge:
				continue
			if t == SimMap.T_GRASS and (_roads.has(k) or _near_water(x, y)):
				continue
			var near_base := false
			for sp: Vector2i in starts:
				if absi(sp.x - x) < 4 and absi(sp.y - y) < 4:
					near_base = true
			if near_base:
				continue
			var kind := -1
			match biome:
				SimMap.BIOME_PRAIRIE:
					if edge:
						kind = 1 if r < 0.25 else -1
					elif p > -0.05 and r < 0.38:
						kind = 0
					elif bloom.get_noise_2d(x, y) > 0.4 and r < 0.25:
						kind = 2
					elif r < 0.05:
						kind = 1
					elif r < 0.16:
						kind = 3
				SimMap.BIOME_FROST:
					if edge:
						kind = 0 if r < 0.3 else -1
					elif r < 0.04 + maxf(p, 0.0) * 0.08:
						kind = 0
					elif r < 0.08:
						kind = 1
					elif p > 0.1 and r < 0.18:
						kind = 2
				_:
					if edge:
						kind = 1 if r < 0.4 else -1
					elif p > 0.0 and r < 0.32:
						kind = 0
					elif _near_forest(x, y) and r < 0.2:
						kind = 1
					elif p > -0.25 and r < 0.14:
						kind = 2
			if kind < 0:
				continue
			if biome == SimMap.BIOME_FROST and kind == 0 and Ground.normal(x + 0.5, y + 0.5).y < 0.96:
				continue # drifts settle on level ground
			# Thick patches get two clumps a tile, and bigger ones.
			var dense := kind == 0 and p > 0.22 and not edge
			for _c in (2 if dense else 1):
				var pos := Vector3(x + rng.randf_range(0.1, 0.9), 0, y + rng.randf_range(0.1, 0.9))
				if edge:
					# Undergrowth sits on the open side of the edge tree.
					pos = Vector3(x + 0.5, 0, y + 0.5) + _open_side(x, y) * 0.38
				pos.y = Ground.at(pos.x, pos.z) - 0.01
				var sc := rng.randf_range(1.1, 1.7) if dense else rng.randf_range(0.85, 1.35)
				(lists[kind] as Array).append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc)), pos))
	for i in meshes.size():
		meshes[i].surface_set_material(0, mat)
		_add_chunked(meshes[i], lists[i], false, true)


## Unit vector toward the open neighbors of a forest tile.
func _open_side(x: int, y: int) -> Vector3:
	var v := Vector3.ZERO
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if map.in_bounds(x + d.x, y + d.y) and map.passable(x + d.x, y + d.y):
			v += Vector3(d.x, 0, d.y)
	return v.normalized() if v != Vector3.ZERO else Vector3.ZERO


## Split-rail paddock fences on the far side of each native village.
func _build_fences(mat: Material) -> void:
	var whole := SceneryKit.fence(false)
	var broken := SceneryKit.fence(true)
	var lists: Array = [[], []]
	var n := 0
	for v: Array in map.villages:
		var vx := int(v[1])
		var vy := int(v[2])
		var west := vx < map.width / 2
		# Along the side away from the trading post, then round the top.
		var fx := vx - 2 if west else vx + 4
		var runs: Array = []
		for k in 4:
			runs.append([Vector2(fx + 0.5, vy - 1 + k + 0.5), true])
		for k in 3:
			var cx := vx - 1 + k if west else vx + 1 + k
			runs.append([Vector2(cx + 0.5, vy - 1.5), false])
		for r: Array in runs:
			var c: Vector2 = r[0]
			if not map.in_bounds(int(c.x), int(c.y)) or map.get_tile(int(c.x), int(c.y)) != SimMap.T_GRASS:
				continue
			n += 1
			var along_z: bool = r[1]
			var basis := Basis(Vector3.UP, PI * 0.5) if along_z else Basis()
			var pos := Vector3(c.x, 0, c.y)
			pos.y = Ground.at(pos.x, pos.z) - 0.02
			(lists[1 if n % 5 == 3 else 0] as Array).append(Transform3D(basis, pos))
	whole.surface_set_material(0, mat)
	broken.surface_set_material(0, mat)
	for i in 2:
		_add_chunked(whole if i == 0 else broken, lists[i], false)


func _near_forest(x: int, y: int) -> bool:
	for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		if map.in_bounds(x + d.x, y + d.y) and map.get_tile(x + d.x, y + d.y) == SimMap.T_FOREST:
			return true
	return false


## Bushes, logs, stumps and mushrooms at forest edges; reeds and lily pads at
## lakes. Purely visual (the sim never sees them).
func _build_props(rng: RandomNumberGenerator, mat: Material) -> void:
	var frost := map.biome == SimMap.BIOME_FROST
	var leaf := Color("4f8a3c") if map.biome == SimMap.BIOME_VERDANT else (Color("7f8f42") if not frost else Color("6f8a78"))
	var bush := MeshKit.combine([
		[MeshKit.ball(0.26, 6, 3), MeshKit.at(Vector3(0, 0.2, 0)), leaf],
		[MeshKit.ball(0.2, 6, 3), MeshKit.at(Vector3(0.22, 0.15, 0.08)), leaf.lightened(0.12)],
		[MeshKit.ball(0.18, 6, 3), MeshKit.at(Vector3(-0.2, 0.13, -0.06)), leaf.darkened(0.1)],
	] + ([[MeshKit.ball(0.16, 6, 2), MeshKit.at(Vector3(0, 0.36, 0), Vector3.ZERO, Vector3(1.3, 0.5, 1.3)), Color("f4f8fa")]] if frost else []))
	var log := MeshKit.combine([
		[MeshKit.cyl(0.1, 0.1, 0.9, 7), MeshKit.at(Vector3(0, 0.1, 0), Vector3(0, 0, 90)), Color("6b4a2f")],
		[MeshKit.cyl(0.085, 0.085, 0.02, 7), MeshKit.at(Vector3(0.455, 0.1, 0), Vector3(0, 0, 90)), Color("c9a46a")],
		[MeshKit.cyl(0.085, 0.085, 0.02, 7), MeshKit.at(Vector3(-0.455, 0.1, 0), Vector3(0, 0, 90)), Color("c9a46a")],
		[MeshKit.ball(0.07, 5, 2), MeshKit.at(Vector3(0.1, 0.2, 0.04)), Color("6f9e45") if not frost else Color("f4f8fa")],
	])
	var stump := MeshKit.combine([
		[MeshKit.cyl(0.13, 0.16, 0.2, 7), MeshKit.at(Vector3(0, 0.1, 0)), Color("6b4a2f")],
		[MeshKit.cyl(0.11, 0.11, 0.02, 7), MeshKit.at(Vector3(0, 0.21, 0)), Color("d1ac70")],
	])
	var shroom := MeshKit.combine([
		[MeshKit.cyl(0.02, 0.025, 0.08, 5), MeshKit.at(Vector3(0, 0.04, 0)), Color("f0e8d8")],
		[MeshKit.cyl(0.0, 0.06, 0.05, 6), MeshKit.at(Vector3(0, 0.1, 0)), Color("c8442e")],
		[MeshKit.cyl(0.015, 0.02, 0.06, 5), MeshKit.at(Vector3(0.08, 0.03, 0.04)), Color("f0e8d8")],
		[MeshKit.cyl(0.0, 0.045, 0.04, 6), MeshKit.at(Vector3(0.08, 0.07, 0.04)), Color("c8442e")],
	])
	var reed_col := Color("6f9a4a") if not frost else Color("c9c1a6")
	var reed_parts: Array = []
	for k in 6:
		var a := k * 1.05
		var p := Vector3(cos(a) * 0.12 * (k % 3), 0, sin(a) * 0.12 * (k % 3))
		var h := 0.45 + (k % 3) * 0.12
		reed_parts.append([MeshKit.cyl(0.012, 0.02, h, 3), MeshKit.at(p + Vector3(0, h * 0.5, 0), Vector3(randf_range(-8, 8), 0, randf_range(-8, 8))), reed_col])
		if k % 2 == 0:
			reed_parts.append([MeshKit.cyl(0.03, 0.03, 0.1, 5), MeshKit.at(p + Vector3(0, h - 0.02, 0)), Color("6b4528")])
	var reeds := MeshKit.combine(reed_parts)
	var lily := MeshKit.combine([
		[MeshKit.cyl(0.16, 0.16, 0.01, 8), MeshKit.at(Vector3(0, 0, 0)), Color("4f8f45")],
		[MeshKit.cyl(0.11, 0.11, 0.01, 7), MeshKit.at(Vector3(0.25, 0, 0.12)), Color("5ea04f")],
		[MeshKit.ball(0.045, 5, 2), MeshKit.at(Vector3(0.02, 0.03, 0.02)), Color("f2a6c8")],
	])
	var meshes: Array[ArrayMesh] = [bush, log, stump, shroom, reeds, lily]
	var lists: Array = [[], [], [], [], [], []]
	for y in map.height:
		for x in map.width:
			var t := map.get_tile(x, y)
			var r := rng.randf()
			var pos := Vector3(x + rng.randf_range(0.2, 0.8), 0, y + rng.randf_range(0.2, 0.8))
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * rng.randf_range(0.8, 1.25))
			if t == SimMap.T_WATER:
				if not frost and r < 0.35 and _near_water_count(x, y) >= 7 and map.map_type != MapGen.RIVER:
					lists[5].append(Transform3D(b, pos + Vector3(0, Ground.WATER_Y + 0.015, 0)))
				continue
			pos.y = Ground.at(pos.x, pos.z)
			if t != SimMap.T_GRASS:
				continue
			if _near_water(x, y):
				if r < 0.45:
					lists[4].append(Transform3D(b, pos))
			elif _near_forest(x, y):
				if r < 0.16:
					lists[0].append(Transform3D(b, pos))
				elif r < 0.19:
					lists[1].append(Transform3D(b, pos))
				elif r < 0.22:
					lists[2].append(Transform3D(b, pos))
				elif r < 0.25 and not frost:
					lists[3].append(Transform3D(b, pos))
			elif r < 0.006:
				lists[0].append(Transform3D(b, pos))
	for k in meshes.size():
		meshes[k].surface_set_material(0, mat)
		# Small props don't need shadows (cheaper on phones).
		_add_chunked(meshes[k], lists[k], false, k >= 3)


func _near_water_count(x: int, y: int) -> int:
	var n := 0
	for oy in [-1, 0, 1]:
		for ox in [-1, 0, 1]:
			var tx: int = x + ox
			var ty: int = y + oy
			if map.in_bounds(tx, ty) and map.get_tile(tx, ty) == SimMap.T_WATER:
				n += 1
	return n


## Grass tufts, wildflowers and pebbles scattered over open ground.
func _build_decor(rng: RandomNumberGenerator, mat: Material) -> void:
	var tc := [Color("6f9e45"), Color("82b352"), Color("5e8c3c")]
	if map.biome == SimMap.BIOME_PRAIRIE:
		tc = [Color("a6a24e"), Color("c2b660"), Color("8f8c42")]
	elif map.biome == SimMap.BIOME_FROST:
		tc = [Color("9aaa98"), Color("b4c0b0"), Color("8a9a8a")]
	var tuft := MeshKit.combine([
		[MeshKit.cyl(0.0, 0.05, 0.28, 3), MeshKit.at(Vector3(0, 0.12, 0), Vector3(0, 0, 12)), tc[0]],
		[MeshKit.cyl(0.0, 0.05, 0.22, 3), MeshKit.at(Vector3(0.06, 0.1, 0.04), Vector3(10, 0, -18)), tc[1]],
		[MeshKit.cyl(0.0, 0.04, 0.2, 3), MeshKit.at(Vector3(-0.05, 0.09, -0.03), Vector3(-12, 0, 8)), tc[2]],
	])
	var flowers: Array[ArrayMesh] = []
	for c in [Color("f2e46a"), Color("f0f0ea"), Color("d86ab8"), Color("e8873a")]:
		flowers.append(MeshKit.combine([
			[MeshKit.box(Vector3(0.02, 0.16, 0.02)), MeshKit.at(Vector3(0, 0.08, 0)), Color("5e8c3c")],
			[MeshKit.ball(0.05, 5, 2), MeshKit.at(Vector3(0, 0.17, 0)), c],
			[MeshKit.box(Vector3(0.02, 0.12, 0.02)), MeshKit.at(Vector3(0.08, 0.06, 0.05)), Color("5e8c3c")],
			[MeshKit.ball(0.045, 5, 2), MeshKit.at(Vector3(0.08, 0.13, 0.05)), c],
		]))
	var pebble := MeshKit.combine([[MeshKit.ball(0.08, 5, 2), MeshKit.at(Vector3(0, 0.02, 0), Vector3.ZERO, Vector3(1.4, 0.6, 1)), Color("a8a191")]])
	var meshes: Array[ArrayMesh] = [tuft, pebble]
	meshes.append_array(flowers)
	var lists: Array = []
	for _m in meshes:
		lists.append([])
	# Wildflowers bloom in patches, each patch mostly one color.
	var bloom := FastNoiseLite.new()
	bloom.seed = rng.randi()
	bloom.frequency = 0.09
	for y in map.height:
		for x in map.width:
			if map.get_tile(x, y) != SimMap.T_GRASS:
				continue
			var r := rng.randf()
			if _roads.has(y * map.width + x) and r < 0.85:
				continue # paths are worn bare
			var near_forest := map.get_tile(clampi(x + 1, 0, map.width - 1), y) == SimMap.T_FOREST \
					or map.get_tile(clampi(x - 1, 0, map.width - 1), y) == SimMap.T_FOREST
			var bl := bloom.get_noise_2d(x, y)
			var kind := -1
			if r < (0.35 if near_forest else 0.12):
				kind = 0
			elif map.biome != SimMap.BIOME_FROST and r < (0.34 if bl > 0.3 else 0.135):
				var hue := int(floor((bloom.get_noise_2d(x * 0.3 + 50, y * 0.3) * 0.5 + 0.5) * 4.0))
				kind = 2 + (clampi(hue, 0, 3) if rng.randf() < 0.8 else rng.randi() % 4)
			elif r < 0.17:
				kind = 1
			if kind < 0:
				continue
			var sc := rng.randf_range(0.8, 1.3) * (1.35 if kind >= 2 and bl > 0.3 else 1.0)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
			var dp := Vector3(x + rng.randf(), 0, y + rng.randf())
			dp.y = Ground.at(dp.x, dp.z)
			(lists[kind] as Array).append(Transform3D(b, dp))
	for k in meshes.size():
		meshes[k].surface_set_material(0, mat)
		_add_chunked(meshes[k], lists[k], false, true)


var _decor: Array[Node3D] = []


var _decor_on := true
var _grass_full := true


## All the grass and flowers, or about half of them, evenly thinned.
func set_grass_full(full: bool) -> void:
	_grass_full = full
	for d in _decor:
		if is_instance_valid(d):
			var mm := (d as MultiMeshInstance3D).multimesh
			mm.visible_instance_count = -1 if full else mm.instance_count / 2


func set_decor_visible(on: bool) -> void:
	_decor_on = on
	for d in _decor:
		d.visible = on and not _far


const CHUNK := 16 ## tiles per side of a scenery chunk


## Adds instances split into map chunks, one MultiMeshInstance3D each, so the
## renderer skips the chunks that are off screen. Returns the instances made.
func _add_chunked(mesh: Mesh, xfs: Array, shadows: bool = true, decor: bool = false) -> Array[MultiMeshInstance3D]:
	var buckets := {}
	for xf: Transform3D in xfs:
		var key := Vector2i(int(xf.origin.x) / CHUNK, int(xf.origin.z) / CHUNK)
		if not buckets.has(key):
			buckets[key] = []
		(buckets[key] as Array).append(xf)
	var out: Array[MultiMeshInstance3D] = []
	for key: Vector2i in buckets:
		var list: Array = buckets[key]
		if decor:
			# Every other one first, so drawing the first half thins the
			# patch evenly ("Some" grass) instead of dropping half of it.
			var even: Array = []
			var odd: Array = []
			for j in list.size():
				(even if j % 2 == 0 else odd).append(list[j])
			list = even + odd
		_add_multimesh(mesh, list)
		var mmi := get_child(get_child_count() - 1) as MultiMeshInstance3D
		if not shadows:
			mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if decor:
			_decor.append(mmi)
			if not _grass_full:
				mmi.multimesh.visible_instance_count = mmi.multimesh.instance_count / 2
		out.append(mmi)
	return out


## Moves a scenery multimesh's shadow onto a low-detail twin that only casts
## shadows, so the shadow pass draws far fewer triangles. Returns the twin.
func _shadow_twin(mmi: MultiMeshInstance3D, lite: Mesh) -> MultiMesh:
	var src := mmi.multimesh
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = lite
	mm.instance_count = src.instance_count
	for i in src.instance_count:
		mm.set_instance_transform(i, src.get_instance_transform(i))
	var twin := MultiMeshInstance3D.new()
	twin.multimesh = mm
	twin.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	add_child(twin)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mm


func _add_multimesh(mesh: Mesh, xfs: Array) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	add_child(mmi)
	return mm
