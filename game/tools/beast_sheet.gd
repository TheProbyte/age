extends SceneTree
## Renders the rigged animals in their gaits to a PNG (one row per animal:
## standing/grazing, walking, trotting, galloping or attacking). Run under a
## display:
##   godot --path game -s res://tools/beast_sheet.gd -- --out=/tmp/beasts.png [--t=0.3]

var _args := {}
var _frames := 0
const ROW := 2.4 ## spacing between rows (meters)


func _init() -> void:
	_setup.call_deferred()


func _setup() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	ArtStyle.current = "golden"
	MeshKit.v2 = true
	var rootn := Node3D.new()
	root.add_child(rootn)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	var we := WorldEnvironment.new()
	we.environment = env
	rootn.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	rootn.add_child(sun)
	ArtStyle.apply_environment(env, sun)
	env.background_color = Color("d9c9a0")
	RenderingServer.global_shader_parameter_set("cloud_amt", 0.0)
	var g := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(40, 40)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("b9b070")
	g.material_override = gm
	rootn.add_child(g)
	var beast_mat := ShaderMaterial.new()
	beast_mat.shader = load("res://view/beast.gdshader")
	var umat := ShaderMaterial.new()
	umat.shader = load("res://view/unit.gdshader")
	UnitView.setup_unit_material(umat)
	if _args.has("strip"):
		_strip(rootn, beast_mat, umat)
		return
	if _args.has("settlers"):
		_settlers(rootn, umat)
		return
	if _args.has("combat"):
		_combat(rootn, umat)
		return
	# Game animals: [mesh, scale]. Columns: graze, walk, trot, gallop.
	var nodes := [[BeastKit.elk(), 1.0], [BeastKit.caribou(), 1.0], [BeastKit.moose(), 1.0], [BeastKit.bison(), 1.0], [BeastKit.turkey(), 1.4]]
	var gaits := [Vector2(0, 0.9), Vector2(0.6, 0), Vector2(1.5, 0), Vector2(2.6, 0)]
	var row := 0
	for nd: Array in nodes:
		var m: ArrayMesh = nd[0]
		m.surface_set_material(0, beast_mat)
		for c in gaits.size():
			var mi := MeshInstance3D.new()
			mi.mesh = m
			mi.scale = Vector3.ONE * float(nd[1])
			mi.position = Vector3(c * 1.9, 0, row * ROW)
			mi.rotation.y = PI * 0.5
			rootn.add_child(mi)
			var gv: Vector2 = gaits[c]
			mi.set_instance_shader_parameter("beast", Vector4(gv.x, gv.y, 0, 0.1 * c))
		row += 1
	# Unit animals and cavalry: states idle, walk, run, attack.
	var units := [Defs.U_WOLF, Defs.U_BEAR, Defs.U_GLOWSTAG, Defs.U_CRYSTALBACK, Defs.U_CUIRASSIER, Defs.U_K_HORSE_ARCHER]
	var states := [0.0, 1.15, 1.95, 3.12]
	for t in units:
		var mesh := MeshKit.unit_mesh(t)
		mesh.surface_set_material(0, umat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = states.size()
		for c in states.size():
			mm.set_instance_transform(c, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(c * 1.9, 0, row * ROW)))
			mm.set_instance_custom_data(c, Color(0, 0.3 + c * 0.1, states[c], 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		rootn.add_child(mmi)
		row += 1
	# Side-on, a little from above: the animals face +X, rows go back in Z.
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var tall := row * ROW * 0.5 + 1.2
	cam.size = tall
	rootn.add_child(cam)
	var center := Vector3(2.85, 0.5, (row - 1) * ROW * 0.5)
	cam.look_at_from_position(center + Vector3(0, 7.0, -12.0), center)
	root.size = Vector2i(1000, int(1000.0 * tall / 8.0))


## One stride frozen at eight moments, for an elk (walk, trot, gallop) and a
## cuirassier's horse (walk, gallop): checks the gaits read right.
func _strip(rootn: Node3D, beast_mat: ShaderMaterial, umat: ShaderMaterial) -> void:
	var elk := BeastKit.elk()
	elk.surface_set_material(0, beast_mat)
	var row := 0
	for gait in [0.6, 1.5, 2.6]:
		for c in 8:
			var mi := MeshInstance3D.new()
			mi.mesh = elk
			mi.position = Vector3(c * 1.2, 0, row * ROW)
			mi.rotation.y = PI * 0.5
			rootn.add_child(mi)
			# Same moment, phase offsets of 1/8 stride: one stride left to right.
			mi.set_instance_shader_parameter("beast", Vector4(gait, 0, 0, 1.0 - c / 8.0))
		row += 1
	RenderingServer.global_shader_parameter_set("cloud_amt", 0.0)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var tall := row * ROW * 0.5 + 1.0
	cam.size = tall
	rootn.add_child(cam)
	var center := Vector3(4.2, 0.5, (row - 1) * ROW * 0.5)
	cam.look_at_from_position(center + Vector3(0, 7.0, -12.0), center)
	root.size = Vector2i(1200, int(1200.0 * tall / 10.0))


## Every Settler look (columns) for each team and faction (rows), facing the
## camera, with a different set of clothing dyes per row.
func _settlers(rootn: Node3D, umat: ShaderMaterial) -> void:
	var rows := [[Defs.U_VILLAGER, 0, 0], [Defs.U_VILLAGER, 1, 3], [Defs.U_K_HERDER, 0, 5], [Defs.U_K_HERDER, 1, 6]]
	for r in rows.size():
		var mesh := MeshKit.unit_mesh(int(rows[r][0]))
		mesh.surface_set_material(0, umat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		mm.instance_count = 8
		for v in 8:
			var look: int = v + 8 * ((int(rows[r][2]) + v) % 8)
			mm.set_instance_transform(v, Transform3D(Basis(Vector3.UP, PI + 0.35), Vector3(v * 0.75, 0, r * 1.6)))
			mm.set_instance_custom_data(v, Color(int(rows[r][1]) + 8 * look, 0.2, 0.0, 0))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		rootn.add_child(mmi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows.size() * 1.6 * 0.55 + 1.2
	rootn.add_child(cam)
	var center := Vector3(2.6, 0.55, (rows.size() - 1) * 0.8)
	cam.look_at_from_position(center + Vector3(0, 5.0, -10.0), center)
	root.size = Vector2i(1200, int(1200.0 * cam.size / 6.6))


## Each soldier's attack frozen at six moments, left to right: a musket's
## shot and reload, a bayonet thrust, a pike thrust, a bow's reload, a field
## gun's recoil and crew drill, and a cavalry charge. --view=front turns
## them three-quarters to the camera.
func _combat(rootn: Node3D, umat: ShaderMaterial) -> void:
	MeshKit.v2 = true
	# [unit, states (shader custom data b), tool code]
	var rows := [
		[Defs.U_FUSILIER, [3.01, 3.1, 3.3, 3.45, 3.8, 3.99], 0],
		[Defs.U_FUSILIER, [4.0, 4.08, 4.16, 4.22, 4.5, 4.99], 0],
		[Defs.U_PIKEGUARD, [4.0, 4.08, 4.16, 4.22, 4.5, 4.99], 0],
		[Defs.U_K_BOWMAN, [3.01, 3.12, 3.22, 3.5, 3.75, 3.99], 8],
		[Defs.U_FIELD_GUN, [3.01, 3.04, 3.2, 3.55, 3.9, 3.99], 0],
		[Defs.U_CUIRASSIER, [0.0, 1.97, 1.97, 4.12, 4.2, 4.99], 9],
		[Defs.U_DRAGOON, [3.01, 3.1, 3.3, 3.45, 3.8, 3.99], 0],
	]
	var front := str(_args.get("view", "side")) == "front"
	var gap := 2.2
	for r in rows.size():
		var z := (rows.size() - 1 - r) * ROW
		var mesh := MeshKit.unit_mesh(int(rows[r][0]))
		mesh.surface_set_material(0, umat)
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = mesh
		var states: Array = rows[r][1]
		mm.instance_count = states.size()
		for c in states.size():
			var yaw := PI * 0.5 if not front else 1.1
			mm.set_instance_transform(c, Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * 1.15), Vector3(c * gap, 0, z)))
			var tool := int(rows[r][2])
			if tool == 9 and float(states[c]) >= 3.0:
				tool = 0
			mm.set_instance_custom_data(c, Color(0, 0.3, float(states[c]), 2.0 * tool))
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		rootn.add_child(mmi)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	var tall := rows.size() * ROW * 0.5 + 1.2
	cam.size = tall
	rootn.add_child(cam)
	var center := Vector3(2.5 * gap, 0.6, (rows.size() - 1) * ROW * 0.5)
	# From the soldiers' right-hand side, a little above: time runs left to right.
	cam.look_at_from_position(center + Vector3(0, 5.0, 12.0), center)
	root.size = Vector2i(1500, int(1500.0 * tall / (6.0 * gap)))
	RenderingServer.global_shader_parameter_set("cloud_amt", 0.0)


func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == int(float(_args.get("frames", "40"))):
		var img := root.get_texture().get_image()
		img.save_png(str(_args.get("out", "user://beasts.png")))
		quit()
	return false
