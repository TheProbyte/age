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
var _beast_mat: ShaderMaterial ## game animals: the world look plus the animal rig
var _mesh_cache: Dictionary = {} ## "type:team" -> ArrayMesh
var _ghost: MeshInstance3D
var _ghost_mat: StandardMaterial3D
var _ghost_type := -1
var _flag: Node3D
var _blades: Array[Node3D] = []
var _rubble: Array = [] ## [Node3D, age]
var _falling: Array = [] ## [Node3D, age, size]: buildings collapsing
var _time := 0.0
var _sail_angle := 0.0
var _wild: Dictionary = {} ## elk id -> {off, goal, wait, speed}
var _fields: Dictionary = {} ## Mill/Plantation id -> its field plots
var _field_mat: ShaderMaterial

## A building fell (for dust and sound in main).
signal collapsed(pos: Vector3, size: int)
## A building was rebuilt for its owner's new Age (for a puff of dust).
signal upgraded(pos: Vector3, size: int)


func setup(p_world: SimWorld) -> void:
	world = p_world
	_mat = MapView.world_material()
	_beast_mat = ShaderMaterial.new()
	_beast_mat.shader = load("res://view/beast.gdshader")
	_field_mat = ShaderMaterial.new()
	_field_mat.shader = _mat.shader
	_field_mat.set_shader_parameter("sway", 0.09)
	MapView.windy(_field_mat)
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


## The Age a player's buildings are drawn for (Gaia and unknown owners: 2).
func age_of(owner: int) -> int:
	return world.players[owner].age if owner >= 0 and owner < world.players.size() else 2


func _mesh(kind: int, type: int, owner: int, variant: int = 0) -> ArrayMesh:
	var age := age_of(owner) if kind == Defs.K_BUILDING else 0
	var key := "%d:%d:%d:%d:%d" % [kind, type, owner, variant, age]
	if _mesh_cache.has(key):
		return _mesh_cache[key]
	var m: ArrayMesh
	var team := UnitView.team_color(owner)
	if kind == Defs.K_BUILDING:
		if type == Defs.B_WALL:
			m = MeshKit2.wall_piece(variant, team)
		elif type == Defs.B_LODGE:
			m = MeshKit.lodge(team, variant)
		elif type == Defs.B_VILLAGE:
			m = MeshKit.village(variant)
		else:
			var fac := world.players[owner].faction if owner < world.players.size() else 0
			m = MeshKit.building_mesh_for(type, team, fac, age)
	elif kind == Defs.K_RESOURCE:
		m = MeshKit.node_mesh(type)
		if Defs.is_hunt(type):
			m.surface_set_material(0, _beast_mat)
			_mesh_cache[key] = m
			return m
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
		if world.e_alive[n] == 1 and Defs.is_hunt(world.e_type[n]) and world.e_state[n] < SimWorld.HUNT_DOWN:
			var away := Vector2(world.e_x[n] / 1000.0 - pos.x, world.e_y[n] / 1000.0 - pos.z)
			if away.length() < radius:
				_jolt[n] = 0.2 + fmod(n * 0.37, 0.15)
				var st := _wild_state(n)
				var d := away.normalized() if away.length() > 0.01 else Vector2.RIGHT
				st["goal"] = Vector3(d.x, 0, d.y) * 1.6
				st["speed"] = 2.6
				st["wait"] = 2.5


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
					if w.e_alive[id] == 0 and w.e_kind[id] == Defs.K_BUILDING and old.visible \
							and w.e_state[id] != SimWorld.BS_FOUNDATION:
						# Collapse: lean, sink and shake for a second, then rubble.
						var sz := int(Defs.BUILDINGS[w.e_type[id]]["size"])
						_falling.append([old, 0.0, sz])
						collapsed.emit(old.position, sz)
					else:
						old.queue_free()
					_wild.erase(id)
					_nodes.erase(id)
				if _fields.has(id):
					(_fields[id] as Node3D).queue_free()
					_fields.erase(id)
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
			if w.e_kind[id] == Defs.K_BUILDING and w.e_state[id] == SimWorld.BS_ACTIVE \
					and Defs.BUILDINGS[w.e_type[id]].has("src") and not _fields.has(id):
				_fields[id] = _make_fields(id)
	# Sails turn faster in a stronger wind.
	_sail_angle += delta * (0.35 + MapView.wind_now * 1.0)
	for b in _blades:
		if is_instance_valid(b) and b.is_visible_in_tree():
			b.rotation.z = _sail_angle
	var still: Array = []
	for f in _falling:
		var node: Node3D = f[0]
		f[1] = float(f[1]) + delta
		var t: float = f[1]
		if t > 1.3:
			_add_rubble(node.position, int(f[2]))
			node.queue_free()
			continue
		var body := node.get_node("Body") as Node3D
		var k := t / 1.3
		body.position = Vector3(sin(t * 47.0) * 0.04 * (1.0 - k), -k * k * 1.6, 0)
		body.rotation = Vector3(k * k * 0.35, 0, k * k * 0.22)
		still.append(f)
	_falling = still
	var keep: Array = []
	for r in _rubble:
		r[1] = float(r[1]) + delta
		var node: Node3D = r[0]
		if float(r[1]) > 30.0:
			node.queue_free()
			continue
		if float(r[1]) > 24.0:
			node.position.y = float(r[2]) - (float(r[1]) - 24.0) * 0.08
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
	_rubble.append([mi, 0.0, pos.y])


func _create(id: int) -> Node3D:
	var w := world
	var root := Node3D.new()
	root.position = Vector3(w.e_x[id] / 1000.0, ground_y(id), w.e_y[id] / 1000.0)
	add_child(root)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	var variant: int = w.lodge_tribe.get(id, w.village_tribe.get(id, 0))
	if w.e_type[id] == Defs.B_WALL and w.e_kind[id] == Defs.K_BUILDING:
		variant = wall_variant(id)
		mi.set_meta("wv", variant)
	mi.mesh = _mesh(w.e_kind[id], w.e_type[id], w.e_owner[id], variant)
	if w.e_kind[id] == Defs.K_BUILDING:
		mi.set_meta("age", age_of(w.e_owner[id]))
	root.add_child(mi)
	if w.e_kind[id] == Defs.K_TREASURE:
		var tr: int = w.e_type[id]
		if tr == 3 or tr == 5:
			mi.set_instance_shader_parameter("glow", 0.35)
	if w.e_kind[id] == Defs.K_BUILDING:
		# Doors face the middle of the map (walls keep the grid).
		var is_wall := w.e_type[id] == Defs.B_WALL
		if not is_wall:
			root.rotation.y = PI * 0.5 if w.e_x[id] < w.map.width * Fx.HALF else -PI * 0.5
		var sz: int = Defs.BUILDINGS[w.e_type[id]]["size"]
		# On a slope, a stone plinth fills in under the low side.
		var drop := Ground.unevenness(root.position.x, root.position.z, sz * 0.5)
		if drop > 0.05:
			var depth := drop + 0.25
			var pl := MeshInstance3D.new()
			pl.name = "Plinth"
			var pm := MeshKit.combine([
				[MeshKit.box(Vector3(sz * 0.98, depth, sz * 0.98)), MeshKit.at(Vector3(0, -depth * 0.5 + 0.03, 0)), Color("8a8174")],
				[MeshKit.box(Vector3(sz * 1.02, 0.08, sz * 1.02)), MeshKit.at(Vector3(0, 0.0, 0)), Color("9c9284")],
			])
			pm.surface_set_material(0, _mat)
			pl.mesh = pm
			root.add_child(pl)
		var f := MeshInstance3D.new()
		f.name = "Site"
		if not is_wall:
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
		if w.e_type[id] == Defs.B_WALL and (Engine.get_process_frames() + id) % 6 == 0:
			# Re-join with neighbors, and show gates and stone as they change.
			var wv := wall_variant(id)
			if int(body.get_meta("wv", -1)) != wv:
				body.set_meta("wv", wv)
				body.mesh = _mesh(Defs.K_BUILDING, Defs.B_WALL, w.e_owner[id], wv)
				body.remove_meta("top")
		elif w.e_type[id] != Defs.B_WALL and (Engine.get_process_frames() + id) % 15 == 0 \
				and int(body.get_meta("age", 0)) != age_of(w.e_owner[id]):
			# The owner reached a new Age: the building is rebuilt grander.
			body.set_meta("age", age_of(w.e_owner[id]))
			var variant: int = w.lodge_tribe.get(id, w.village_tribe.get(id, 0))
			body.mesh = _mesh(w.e_kind[id], w.e_type[id], w.e_owner[id], variant)
			body.remove_meta("top")
			if w.e_state[id] == SimWorld.BS_ACTIVE and root.visible:
				upgraded.emit(root.position, int(Defs.BUILDINGS[w.e_type[id]]["size"]))
		# Damage darkens the walls with soot and char.
		var scorch := 0.0
		if w.e_state[id] == SimWorld.BS_ACTIVE and w.e_maxhp[id] > 0:
			scorch = clampf((0.6 - float(w.e_hp[id]) / w.e_maxhp[id]) / 0.45, 0.0, 1.0)
		if absf(float(body.get_meta("scorch", 0.0)) - scorch) > 0.02:
			body.set_meta("scorch", scorch)
			body.set_instance_shader_parameter("scorch", scorch)
		if w.e_state[id] == SimWorld.BS_FOUNDATION:
			# Stages: footing and scaffold first, then the walls rise in place
			# with a fresh-timber line on top, and the roof closes last.
			var frac := float(w.e_prog[id]) / float(Defs.BUILDINGS[w.e_type[id]]["time"])
			if not body.has_meta("top"):
				body.set_meta("top", body.mesh.get_aabb().end.y)
			var top: float = body.get_meta("top")
			var k := clampf((frac - 0.08) / 0.92, 0.0, 1.0)
			site.visible = true
			body.visible = k > 0.0
			body.scale = Vector3.ONE
			if not body.has_meta("building"):
				body.set_meta("building", true)
				for c in body.get_children():
					(c as Node3D).visible = false
			body.set_instance_shader_parameter("cut_y", 0.04 + (top + 0.05) * k)
		elif body.has_meta("building") or site.visible:
			site.visible = false
			body.visible = true
			body.scale = Vector3.ONE
			body.remove_meta("building")
			body.set_instance_shader_parameter("cut_y", 100.0)
			for c in body.get_children():
				(c as Node3D).visible = true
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
			root.position.y = ground_y(id) + sin(jt * 60.0) * 0.015 * jt / 0.35
		elif Defs.is_hunt(w.e_type[id]):
			var body: Node3D = root.get_node("Body")
			if w.e_state[id] >= SimWorld.HUNT_DOWN:
				# Shot: it stumbles and falls onto its side, then the carcass
				# shrinks as it's butchered.
				var st := _wild_state(id)
				var ft: float = st.get("fall", 0.0)
				ft = minf(ft + _dt, 1.0)
				st["fall"] = ft
				var k := ft / 0.55
				var tip := 1.0 if k >= 1.0 else k * k * (3.0 - 2.0 * k)
				var settle := sin(clampf((ft - 0.55) / 0.3, 0.0, 1.0) * PI) * 0.06
				body.rotation = Vector3(0, 0, PI * 0.5 * tip - settle)
				body.position.y = 0.12 * tip
				body.set_instance_shader_parameter("beast", Vector4(0.0, 0.0, 0.0, fmod(id * 0.618, 1.0)))
				root.scale = Vector3.ONE * (0.55 + 0.45 * frac)
			else:
				# Grazing herd: amble between spots near the sim position, lower
				# the head while standing, bolt away from gunshots. Visual only -
				# the sim (and picking) use the node's real position.
				var st := _wild_state(id)
				var off: Vector3 = st["off"]
				var goal: Vector3 = st["goal"]
				var to := goal - off
				var moving := to.length() > 0.05
				if moving:
					var step := minf(float(st["speed"]) * _dt, to.length())
					off += to.normalized() * step
					st["off"] = off
					var yaw := atan2(to.x, to.z)
					root.rotation.y = lerp_angle(root.rotation.y, yaw, minf(_dt * 6.0, 1.0))
				else:
					st["wait"] = float(st["wait"]) - _dt
					if float(st["wait"]) <= 0.0:
						var rng := RandomNumberGenerator.new()
						rng.seed = hash(id * 7919 + int(_time * 10.0))
						var a := rng.randf() * TAU
						var sp: Vector3 = GRAZE.get(w.e_type[id], GRAZE[Defs.N_DEER])
						st["goal"] = Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.0, sp.x)
						st["speed"] = sp.y
						st["wait"] = rng.randf_range(4.0, 11.0) * sp.z
				# The whole herd drifts slowly together, unless it's being hunted.
				var free: float = st.get("free", 1.0)
				free = move_toward(free, 0.0 if st.has("calm") else 1.0, _dt * 0.6)
				st["free"] = free
				var drift := _herd_drift(id) * free
				root.position = Ground.pos(w.e_x[id] / 1000.0 + off.x + drift.x, w.e_y[id] / 1000.0 + off.z + drift.z)
				# The rig walks it while it ambles and gallops when it bolts; it
				# grazes head-down while it stands (turkeys peck quickly).
				var peck := 2.6 if w.e_type[id] == Defs.N_TURKEY else 0.5
				var graze := 0.0 if moving else smoothstep(0.1, 0.6, sin(_time * peck + id * 1.7))
				var gait := clampf(float(st["speed"]) * 1.15, 0.25, 2.9) if moving else 0.0
				body.set_instance_shader_parameter("beast", Vector4(gait, graze, 0.0, fmod(id * 0.618, 1.0)))
				body.rotation = Vector3.ZERO
				body.position.y = absf(sin(jt * 9.0)) * 0.35 * jt / 0.35
		if jt > 0.0:
			_jolt[id] = maxf(jt - _dt, 0.0)


## Where an entity is drawn (elk wander a little off their sim position).
func visual_pos(id: int) -> Vector3:
	if _nodes.has(id):
		return (_nodes[id] as Node3D).position
	return Vector3(world.e_x[id] / 1000.0, ground_y(id), world.e_y[id] / 1000.0)


## Height an entity's model stands at: buildings on the highest point of
## their footprint, everything else on the ground under its center.
## World positions of a building's chimney tops (empty if it has none or
## isn't shown).
func chimneys(id: int) -> Array:
	var root: Node3D = _nodes.get(id)
	if root == null or not root.visible:
		return []
	var body := root.get_node("Body") as MeshInstance3D
	var out: Array = []
	for p: Vector3 in (body.mesh.get_meta("smoke", []) as Array):
		out.append(root.transform * p)
	return out


## A random point high on a building, where smoke and flames rise from.
func roof_point(id: int) -> Vector3:
	var root: Node3D = _nodes.get(id)
	var sz := float(Defs.BUILDINGS[world.e_type[id]]["size"])
	if root == null:
		return Vector3(world.e_x[id] / 1000.0, ground_y(id) + sz * 0.4, world.e_y[id] / 1000.0)
	var body := root.get_node("Body") as MeshInstance3D
	var bb := body.mesh.get_aabb()
	var top := minf(bb.end.y, 3.0)
	var local := Vector3(randf_range(-0.22, 0.22) * sz, top * randf_range(0.8, 0.98), randf_range(-0.22, 0.22) * sz)
	return root.transform * local


func ground_y(id: int) -> float:
	var x := world.e_x[id] / 1000.0
	var z := world.e_y[id] / 1000.0
	if world.e_kind[id] == Defs.K_BUILDING:
		return Ground.base(x, z, float(Defs.BUILDINGS[world.e_type[id]]["size"]) * 0.5)
	return Ground.at(x, z)


## The animal being shot stops where it is instead of bolting.
func calm(id: int) -> void:
	var st := _wild_state(id)
	st["goal"] = st["off"]
	st["wait"] = 3.0
	st["calm"] = true # hunted: it stops drifting with the herd


## How each species grazes: x = how far it ambles (tiles), y = speed,
## z = how long it stands (scale).
const GRAZE := {
	Defs.N_DEER: Vector3(0.8, 0.35, 1.0),
	Defs.N_TURKEY: Vector3(0.6, 0.5, 0.6),
	Defs.N_BISON: Vector3(0.9, 0.22, 1.4),
	Defs.N_MOOSE: Vector3(0.8, 0.3, 1.2),
	Defs.N_CARIBOU: Vector3(0.9, 0.4, 0.9),
}

var _herd: Dictionary = {} ## animal id -> herd leader id


## A slow wander shared by a herd (animals of one kind within 5 tiles).
func _herd_drift(id: int) -> Vector3:
	if not _herd.has(id):
		var lead := id
		for n in world.node_ids:
			if n < lead and world.e_type[n] == world.e_type[id] \
					and world.dist_to(n, world.e_x[id], world.e_y[id]) < 5000:
				lead = n
		_herd[id] = lead
	var h: int = _herd[id]
	var t := _time * 0.045
	return Vector3(sin(t + h * 1.31) + 0.5 * sin(t * 2.7 + h), 0, cos(t * 0.9 + h * 0.77) + 0.5 * cos(t * 2.3 + h * 2.1)) * 0.4


var _stone_tech := -1


## Field plots on the free tiles around a Mill (wheat) or Plantation (rows
## of berry bushes). The tiles stay walkable; farmers work out here.
func _make_fields(id: int) -> Node3D:
	var w := world
	var mill := w.e_type[id] == Defs.B_MILL
	var parts: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919
	var soil_a := Color("6a4f33")
	var soil_b := Color("5a4129")
	for k: int in w.field_tiles:
		if w.field_tiles[k] != id:
			continue
		var x: int = k % w.map.width
		var y: int = k / w.map.width
		if not w.map.passable(x, y):
			continue
		var c := Ground.pos(x + 0.5, y + 0.5)
		parts.append([MeshKit.box(Vector3(0.98, 0.04, 0.98)), MeshKit.at(c + Vector3(0, 0.02, 0)),
			soil_a if (x + y) % 2 == 0 else soil_b])
		# Furrows.
		for r in 3:
			parts.append([MeshKit.box(Vector3(0.9, 0.03, 0.08)), MeshKit.at(c + Vector3(0, 0.05, -0.3 + r * 0.3)), Color("4a3420")])
		if mill:
			for r in 3:
				for q in 4:
					var p := c + Vector3(-0.33 + q * 0.22 + rng.randf_range(-0.03, 0.03), 0, -0.3 + r * 0.3)
					var h := rng.randf_range(0.3, 0.42)
					parts.append([MeshKit.box(Vector3(0.05, h, 0.05)), MeshKit.at(p + Vector3(0, h * 0.5 + 0.04, 0),
						Vector3(rng.randf_range(-8, 8), 0, rng.randf_range(-8, 8))), Color("b9a14a").lerp(Color("8a9a3e"), rng.randf() * 0.4)])
					parts.append([MeshKit.box(Vector3(0.07, 0.11, 0.07)), MeshKit.at(p + Vector3(0, h + 0.08, 0)), Color("e3c25a")])
		else:
			for r in 2:
				for q in 3:
					var p := c + Vector3(-0.3 + q * 0.3, 0, -0.18 + r * 0.36)
					var sz := rng.randf_range(0.14, 0.19)
					parts.append([MeshKit.ball(sz, 6, 3), MeshKit.at(p + Vector3(0, sz + 0.03, 0)), Color("3f6a2e").lerp(Color("2e5226"), rng.randf())])
					parts.append([MeshKit.ball(0.035, 4, 2), MeshKit.at(p + Vector3(sz * 0.6, sz * 1.3, 0.05)), Color("a8402e")])
					parts.append([MeshKit.ball(0.035, 4, 2), MeshKit.at(p + Vector3(-sz * 0.5, sz * 1.1, -0.06)), Color("a8402e")])
	var mi := MeshInstance3D.new()
	if not parts.is_empty():
		var m := MeshKit.combine(parts)
		m.surface_set_material(0, _field_mat)
		mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi


## Mesh variant for a wall piece: which neighbors it joins, post, gate, stone.
func wall_variant(id: int) -> int:
	var w := world
	var v := 0
	var tx := w.e_tx[id]
	var ty := w.e_ty[id]
	var o0 := w.e_owner[id]
	var is_wall := func(dx: int, dy: int) -> bool:
		var nx: int = tx + dx
		var ny: int = ty + dy
		if not w.map.in_bounds(nx, ny):
			return false
		var nb: int = w.wall_tiles.get(w.map.idx(nx, ny), -1)
		return nb >= 0 and w.e_owner[nb] == o0
	var d8 := [Vector2i(0, -1), Vector2i(1, 0), Vector2i(0, 1), Vector2i(-1, 0),
		Vector2i(1, -1), Vector2i(1, 1), Vector2i(-1, 1), Vector2i(-1, -1)]
	for k in 8:
		var dv: Vector2i = d8[k]
		if not is_wall.call(dv.x, dv.y):
			continue
		# A diagonal joins only where no straight piece already turns the corner.
		if k >= 4 and (is_wall.call(dv.x, 0) or is_wall.call(0, dv.y)):
			continue
		v |= 1 << k
	if w.e_flags[id] & SimWorld.F_POST:
		v |= MeshKit2.WALL_POST
	if w.e_flags[id] & SimWorld.F_GATE:
		v |= MeshKit2.WALL_GATE
	if _stone_tech < 0:
		for k in Defs.TECHS.size():
			if Defs.TECHS[k].get("walls", false):
				_stone_tech = k
	var o := w.e_owner[id]
	if o < w.players.size() and w.players[o].techs.has(_stone_tech):
		v |= MeshKit2.WALL_STONE
	return v


func _wild_state(id: int) -> Dictionary:
	if not _wild.has(id):
		_wild[id] = {"off": Vector3.ZERO, "goal": Vector3.ZERO, "wait": 2.0 + fmod(id * 1.37, 6.0), "speed": 0.35}
	return _wild[id]


# --- Placement ghost & rally flag ---------------------------------------------

func show_ghost(btype: int, tx: int, ty: int, valid: bool, owner: int) -> void:
	if btype != _ghost_type:
		_ghost_type = btype
		var m := (MeshKit.lodge(UnitView.team_color(owner), 0) if btype == Defs.B_LODGE \
				else MeshKit.building_mesh_for(btype, UnitView.team_color(owner), world.players[owner].faction, age_of(owner))).duplicate() as ArrayMesh
		m.surface_set_material(0, _ghost_mat)
		_ghost.mesh = m
	var sz: int = Defs.BUILDINGS[btype]["size"]
	_ghost.position = Vector3(tx + sz * 0.5, Ground.base(tx + sz * 0.5, ty + sz * 0.5, sz * 0.5) + 0.02, ty + sz * 0.5)
	var ring: MeshInstance3D = _ghost.get_node_or_null("Fields")
	if ring == null:
		ring = MeshInstance3D.new()
		ring.name = "Fields"
		ring.mesh = MeshKit.box(Vector3(1, 0.03, 1))
		ring.material_override = _ghost_mat
		_ghost.add_child(ring)
	ring.visible = Defs.BUILDINGS[btype].has("src")
	ring.scale = Vector3(sz + 2, 1, sz + 2)
	_ghost.rotation.y = PI * 0.5 if tx < world.map.width / 2 else -PI * 0.5
	_ghost_mat.albedo_color = Color(0.4, 1.0, 0.5, 0.5) if valid else Color(1.0, 0.3, 0.25, 0.5)
	_ghost.visible = true


func hide_ghost() -> void:
	_ghost.visible = false


var _wall_ghosts: Array[MeshInstance3D] = []
var _wall_ok_mat: StandardMaterial3D
var _wall_bad_mat: StandardMaterial3D


## Preview of a wall line: a translucent post per tile, red where blocked.
func show_wall_ghost(tiles: Array, ok: Array) -> void:
	if _wall_ok_mat == null:
		_wall_ok_mat = _ghost_mat.duplicate()
		_wall_ok_mat.albedo_color = Color(0.4, 1.0, 0.5, 0.5)
		_wall_bad_mat = _ghost_mat.duplicate()
		_wall_bad_mat.albedo_color = Color(1.0, 0.3, 0.25, 0.5)
	var box := MeshKit.box(Vector3(0.8, 1.1, 0.8))
	while _wall_ghosts.size() < tiles.size():
		var mi := MeshInstance3D.new()
		mi.mesh = box
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		_wall_ghosts.append(mi)
	for k in _wall_ghosts.size():
		var mi := _wall_ghosts[k]
		mi.visible = k < tiles.size()
		if mi.visible:
			var t: Array = tiles[k]
			mi.position = Ground.pos(int(t[0]) + 0.5, int(t[1]) + 0.5, 0.55)
			mi.material_override = _wall_ok_mat if ok[k] else _wall_bad_mat
			var post := k == 0 or k == tiles.size() - 1 or k % 4 == 0
			mi.scale = Vector3(1.0, 1.3, 1.0) if post else Vector3(0.7, 1.0, 0.7)


func hide_wall_ghost() -> void:
	for mi in _wall_ghosts:
		mi.visible = false


func show_flag(p: Vector3) -> void:
	_flag.position = p
	_flag.visible = true


func hide_flag() -> void:
	_flag.visible = false
