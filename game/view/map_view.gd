class_name MapView
extends Node3D
## Terrain and static scenery: a vertex-colored ground mesh with soft
## painted gradients, plus MultiMesh trees, rocks and the Town Halls.

var map: SimMap
var _tree_mm: Array[MultiMesh] = []
var _tree_slot: Dictionary = {} ## tile index -> [variant, instance]


func build(p_map: SimMap, seed_value: int) -> void:
	map = p_map
	_build_ground(seed_value)
	_build_scenery(seed_value)


## Hides the tree on a tile once it has been cut down.
func hide_tree(x: int, y: int) -> void:
	var key := map.idx(x, y)
	if not _tree_slot.has(key):
		return
	var slot: Array = _tree_slot[key]
	var mm := _tree_mm[slot[0]]
	var xf := mm.get_instance_transform(slot[1])
	mm.set_instance_transform(slot[1], Transform3D(Basis().scaled(Vector3(0.001, 0.001, 0.001)), xf.origin))
	_tree_slot.erase(key)


func _build_ground(seed_value: int) -> void:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value
	noise.frequency = 0.035
	var detail := FastNoiseLite.new()
	detail.seed = seed_value + 1
	detail.frequency = 0.18
	var grass_a := Color("8cbf5b")
	var grass_b := Color("b4cf6e")
	var forest_floor := Color("5d8a45")
	var rock_floor := Color("a09a88")
	var dirt := Color("c9b27a")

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
				SimMap.T_BUILDING:
					c = dirt
				_:
					c = grass_a.lerp(grass_b, n)
					c = c.lerp(c.darkened(0.08), detail.get_noise_2d(x, y) * 0.5 + 0.5)
			tile_col[y * w + x] = c

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for vy in h + 1:
		for vx in w + 1:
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
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(vx, 0, vy))
	var row := w + 1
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
	var mesh := st.commit()
	mesh.surface_set_material(0, world_material())
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


static var _world_mat: ShaderMaterial = null


## Shared vertex-color toon material that respects the fog of war.
static func world_material() -> ShaderMaterial:
	if _world_mat == null:
		_world_mat = ShaderMaterial.new()
		_world_mat.shader = load("res://view/world.gdshader")
	return _world_mat


func _scenery_material() -> ShaderMaterial:
	return world_material()


func _build_scenery(seed_value: int) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var tree_xf: Array = [[], []]
	var rock_xf: Array[Transform3D] = []
	for y in map.height:
		for x in map.width:
			var t := map.get_tile(x, y)
			if t == SimMap.T_FOREST:
				var jitter := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
				var s := rng.randf_range(0.8, 1.25)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.9, 1.15), s))
				var v := rng.randi() % 2
				_tree_slot[map.idx(x, y)] = [v, (tree_xf[v] as Array).size()]
				(tree_xf[v] as Array).append(Transform3D(b, Vector3(x + 0.5, 0, y + 0.5) + jitter))
			elif t == SimMap.T_ROCK:
				var s := rng.randf_range(0.8, 1.3)
				var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s))
				rock_xf.append(Transform3D(b, Vector3(x + 0.5, 0, y + 0.5)))
	var mat := _scenery_material()
	for v in 2:
		var mesh := MeshKit.tree(v)
		mesh.surface_set_material(0, mat)
		_tree_mm.append(_add_multimesh(mesh, tree_xf[v]))
	var rmesh := MeshKit.rock()
	rmesh.surface_set_material(0, mat)
	_add_multimesh(rmesh, rock_xf)
	_build_decor(rng, mat)


## Grass tufts, wildflowers and pebbles scattered over open ground.
func _build_decor(rng: RandomNumberGenerator, mat: Material) -> void:
	var tuft := MeshKit.combine([
		[MeshKit.cyl(0.0, 0.05, 0.28, 3), MeshKit.at(Vector3(0, 0.12, 0), Vector3(0, 0, 12)), Color("6f9e45")],
		[MeshKit.cyl(0.0, 0.05, 0.22, 3), MeshKit.at(Vector3(0.06, 0.1, 0.04), Vector3(10, 0, -18)), Color("82b352")],
		[MeshKit.cyl(0.0, 0.04, 0.2, 3), MeshKit.at(Vector3(-0.05, 0.09, -0.03), Vector3(-12, 0, 8)), Color("5e8c3c")],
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
	for y in map.height:
		for x in map.width:
			if map.get_tile(x, y) != SimMap.T_GRASS:
				continue
			var r := rng.randf()
			var near_forest := map.get_tile(clampi(x + 1, 0, map.width - 1), y) == SimMap.T_FOREST \
					or map.get_tile(clampi(x - 1, 0, map.width - 1), y) == SimMap.T_FOREST
			var kind := -1
			if r < (0.35 if near_forest else 0.12):
				kind = 0
			elif r < 0.16:
				kind = 2 + rng.randi() % 4
			elif r < 0.17:
				kind = 1
			if kind < 0:
				continue
			var sc := rng.randf_range(0.8, 1.3)
			var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(sc, sc, sc))
			(lists[kind] as Array).append(Transform3D(b, Vector3(x + rng.randf(), 0, y + rng.randf())))
	for k in meshes.size():
		meshes[k].surface_set_material(0, mat)
		_add_multimesh(meshes[k], lists[k])
	for c in get_children():
		if c is MultiMeshInstance3D and (c as MultiMeshInstance3D).multimesh.mesh in meshes:
			(c as MultiMeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_decor.append(c)


var _decor: Array[Node3D] = []


func set_decor_visible(on: bool) -> void:
	for d in _decor:
		d.visible = on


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
