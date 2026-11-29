class_name StructureView
extends Node3D
## Buildings and resource nodes, one MeshInstance3D each (there are only a
## few dozen). Construction sites grow out of the ground as they're built.
## Also draws the building placement ghost and the rally flag.

var world: SimWorld
var fog: FogOfWar
var local_player := 0
var _nodes: Dictionary = {} ## entity id -> Node3D
var _mat: ShaderMaterial
var _mesh_cache: Dictionary = {} ## "type:team" -> ArrayMesh
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _ghost_type := -1
var _flag: Node3D
var _blades: Array[Node3D] = []
var _rubble: Array = [] ## [Node3D, age]
var _time := 0.0


func setup(p_world: SimWorld) -> void:
	world = p_world
	_mat = MapView.world_material()
	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.albedo_color = Color(0.4, 1.0, 0.5, 0.45)
	_ghost = MeshInstance3D.new()
	_ghost.visible = false
	_ghost.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_ghost)
	_flag = Node3D.new()
	var pole := MeshInstance3D.new()
	pole.mesh = MeshKit.combine([
		[MeshKit.cyl(0.03, 0.03, 1.2, 4), MeshKit.at(Vector3(0, 0.6, 0)), Color("6b4a2f")],
		[MeshKit.box(Vector3(0.5, 0.32, 0.03)), MeshKit.at(Vector3(0.26, 1.02, 0)), Color("f2c14e")],
	])
	pole.mesh.surface_set_material(0, _mat)
	_flag.add_child(pole)
	_flag.visible = false
	add_child(_flag)


func _mesh(kind: int, type: int, owner: int, variant: int = 0) -> ArrayMesh:
	var key := "%d:%d:%d:%d" % [kind, type, owner, variant]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m: ArrayMesh
	var team := UnitView.team_color(owner)
	if kind == Defs.K_BUILDING:
		if type == Defs.B_LODGE:
			m = MeshKit.lodge(team, variant)
		elif type == Defs.B_VILLAGE:
			m = MeshKit.village(variant)
		else:
			var fac := world.players[owner].faction if owner < world.players.size() else 0
			m = MeshKit.building_mesh_for(type, team, fac)
	elif kind == Defs.K_RESOURCE:
		m = MeshKit.node_mesh(type)
	elif kind == Defs.K_TREASURE:
		m = MeshKit.treasure(type)
	elif kind == Defs.K_SOCKET:
		m = MeshKit.socket_marker(type == Defs.SOCKET_RAIL, type == Defs.SOCKET_WELL)
	else:
		m = MeshKit.foundation(type)
	m.surface_set_material(0, _mat)
	_mesh_cache[key] = m
	return m


var _jolt: Dictionary = {} ## node id -> seconds of shake / hop left
var _dt := 0.0


## Rustles a bush, jolts a mine or makes an animal jump.
func jolt(id: int) -> void:
	_jolt[id] = 0.35


## Animals near a gunshot jump.
func startle(pos: Vector3, radius: float = 5.0) -> void:
	for n in world.node_ids:
		if world.e_alive[n] == 1 and world.e_type[n] == Defs.N_DEER and world.e_state[n] < SimWorld.HUNT_DOWN:
			if Vector2(world.e_x[n] / 1000.0 - pos.x, world.e_y[n] / 1000.0 - pos.z).length() < radius:
				_jolt[n] = 0.2 + fmod(n * 0.37, 0.15)


## Creates, updates and removes nodes to match the sim. Call once per frame.
func sync(delta: float) -> void:
	_time += delta
	_dt = delta
	var w := world
	for list: Array[int] in [w.building_ids, w.node_ids, w.treasure_ids, w.socket_ids]:
		for id in list:
			var alive := w.e_alive[id] == 1
			if alive and w.e_kind[id] == Defs.K_SOCKET and w.e_target[id] != SimWorld.NO_ID:
				alive = false # occupied sockets hide their marker
			if not alive:
				if _nodes.has(id):
					var old := _nodes[id] as Node3D
					if w.e_alive[id] == 0 and w.e_kind[id] == Defs.K_BUILDING and old.visible:
						_add_rubble(old.position, int(Defs.BUILDINGS[w.e_type[id]]["size"]))
					old.queue_free()
					_nodes.erase(id)
				continue
			# Only show what the local player has scouted.
			if fog != null and w.e_owner[id] != local_player and not fog.is_explored(w.e_x[id], w.e_y[id]):
				if _nodes.has(id):
					(_nodes[id] as Node3D).visible = false
				continue
			if not _nodes.has(id):
				_nodes[id] = _create(id)
			(_nodes[id] as Node3D).visible = true
			_update(id, _nodes[id])
	for b in _blades:
		if is_instance_valid(b) and b.is_visible_in_tree():
			b.rotation.z = _time * 0.8
	var keep: Array = []
	for r in _rubble:
		r[1] = float(r[1]) + delta
		var node: Node3D = r[0]
		if float(r[1]) > 30.0:
			node.queue_free()
			continue
		if float(r[1]) > 24.0:
			node.position.y = -(float(r[1]) - 24.0) * 0.08
		keep.append(r)
	_rubble = keep


func _add_rubble(pos: Vector3, size: int) -> void:
	var parts: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = int(pos.x * 131 + pos.z * 17)
	for k in 6 + size * 3:
		var p := Vector3(rng.randf_range(-0.45, 0.45), 0, rng.randf_range(-0.45, 0.45)) * size
		var c := Color("8d877a") if k % 3 else Color("5a4632")
		parts.append([MeshKit.box(Vector3(rng.randf_range(0.2, 0.5), rng.randf_range(0.1, 0.3), rng.randf_range(0.2, 0.5))),
			MeshKit.at(p + Vector3(0, 0.08, 0), Vector3(rng.randf_range(-20, 20), rng.randf_range(0, 90), rng.randf_range(-20, 20))), c])
	parts.append([MeshKit.box(Vector3(size * 0.9, 0.05, size * 0.9)), MeshKit.at(Vector3(0, 0.02, 0)), Color("4a4038")])
	var m := MeshKit.combine(parts)
	m.surface_set_material(0, _mat)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.position = pos
	add_child(mi)
	_rubble.append([mi, 0.0])


func _create(id: int) -> Node3D:
	var w := world
	var root := Node3D.new()
	root.position = Vector3(w.e_x[id] / 1000.0, 0, w.e_y[id] / 1000.0)
	add_child(root)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	var variant: int = w.lodge_tribe.get(id, w.village_tribe.get(id, 0))
	mi.mesh = _mesh(w.e_kind[id], w.e_type[id], w.e_owner[id], variant)
	root.add_child(mi)
	if w.e_kind[id] == Defs.K_TREASURE:
		var tr: int = w.e_type[id]
		if tr == 3 or tr == 5:
			mi.set_instance_shader_parameter("glow", 0.35)
	if w.e_kind[id] == Defs.K_BUILDING:
		# Doors face the middle of the map.
		root.rotation.y = PI * 0.5 if w.e_x[id] < w.map.width * Fx.HALF else -PI * 0.5
		var sz: int = Defs.BUILDINGS[w.e_type[id]]["size"]
		var f := MeshInstance3D.new()
		f.name = "Site"
		f.mesh = _mesh(-1, sz, 0)
		root.add_child(f)
		if w.e_type[id] == Defs.B_MILL:
			var blades := MeshInstance3D.new()
			blades.mesh = MeshKit.mill_blades()
			blades.mesh.surface_set_material(0, _mat)
			blades.position = Vector3(0, 1.65, 0.95)
			mi.add_child(blades)
			_blades.append(blades)
	else:
		# Deterministic but varied facing for scenery.
		root.rotation.y = float((id * 2654435761) % 628) / 100.0
	return root


func _update(id: int, root: Node3D) -> void:
	var w := world
	if w.e_kind[id] == Defs.K_BUILDING:
		var body: MeshInstance3D = root.get_node("Body")
		var site: MeshInstance3D = root.get_node("Site")
		if w.e_state[id] == SimWorld.BS_FOUNDATION:
			var frac := float(w.e_prog[id]) / float(Defs.BUILDINGS[w.e_type[id]]["time"])
			site.visible = true
			body.visible = frac > 0.02
			body.scale = Vector3(1, maxf(frac, 0.02), 1)
		else:
			site.visible = false
			body.visible = true
			body.scale = Vector3.ONE
	elif w.e_kind[id] == Defs.K_TREASURE:
		var body: Node3D = root.get_node("Body")
		body.position.y = 0.06 + sin(_time * 2.0 + id) * 0.04
	elif w.e_kind[id] == Defs.K_RESOURCE:
		var amount: float = float(Defs.NODES[w.e_type[id]]["amount"]) * 1000.0
		var frac := clampf(w.e_prog[id] / amount, 0.0, 1.0)
		var jt: float = _jolt.get(id, 0.0)
		if w.e_type[id] == Defs.N_BERRY:
			root.scale = Vector3.ONE * (0.6 + 0.4 * frac) * (1.0 + sin(jt * 40.0) * 0.06 * jt / 0.35)
		elif w.e_type[id] == Defs.N_MINE:
			root.position.y = sin(jt * 60.0) * 0.015 * jt / 0.35
		elif w.e_type[id] == Defs.N_DEER:
			var body: Node3D = root.get_node("Body")
			if w.e_state[id] >= SimWorld.HUNT_DOWN:
				# A carcass lies on its side and shrinks as it's butchered.
				body.rotation = Vector3(0, 0, PI * 0.5)
				body.position.y = 0.12
				root.scale = Vector3.ONE * (0.55 + 0.45 * frac)
			else:
				# Grazing: lower the head now and then; jump when startled or hit.
				var g := maxf(sin(_time * 0.6 + id * 1.7), 0.0)
				body.rotation = Vector3(g * 0.25, 0, 0)
				body.position.y = absf(sin(jt * 9.0)) * 0.35 * jt / 0.35
		if jt > 0.0:
			_jolt[id] = maxf(jt - _dt, 0.0)


# --- Placement ghost & rally flag ---------------------------------------------

func show_ghost(btype: int, tx: int, ty: int, valid: bool, owner: int) -> void:
	if btype != _ghost_type:
		_ghost_type = btype
		var m := (MeshKit.lodge(UnitView.team_color(owner), 0) if btype == Defs.B_LODGE \
				else MeshKit.building_mesh_for(btype, UnitView.team_color(owner), world.players[owner].faction)).duplicate() as ArrayMesh
		m.surface_set_material(0, _ghost_mat)
		_ghost.mesh = m
	var sz: int = Defs.BUILDINGS[btype]["size"]
	_ghost.position = Vector3(tx + sz * 0.5, 0.02, ty + sz * 0.5)
	_ghost.rotation.y = PI * 0.5 if tx < world.map.width / 2 else -PI * 0.5
	_ghost_mat.albedo_color = Color(0.4, 1.0, 0.5, 0.5) if valid else Color(1.0, 0.3, 0.25, 0.5)
	_ghost.visible = true


func hide_ghost() -> void:
	_ghost.visible = false


func show_flag(p: Vector3) -> void:
	_flag.position = p
	_flag.visible = true


func hide_flag() -> void:
	_flag.visible = false
