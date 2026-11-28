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
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _scenery_material() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.roughness = 1.0
	mat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	return mat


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
