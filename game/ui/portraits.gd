class_name Portraits
extends RefCounted
## Renders the game's own 3D models into small portrait textures (units,
## buildings, resources, treasures) for the HUD, command card and cards.

static var tex: Dictionary = {} ## key -> Texture2D
static var ready := false

const SIZE := 160


static func get_tex(key: String) -> Texture2D:
	return tex.get(key, null)


## Renders all portraits. Call once; it takes a couple of frames.
static func build(host: Node, team: Color, faction: int = 0) -> void:
	if ready:
		return
	if DisplayServer.get_name() == "headless":
		ready = true
		return
	var jobs: Array = []
	var unit_mat := ShaderMaterial.new()
	unit_mat.shader = load("res://view/unit.gdshader")
	UnitView.setup_unit_material(unit_mat)
	var vmat := StandardMaterial3D.new()
	vmat.vertex_color_use_as_albedo = true
	vmat.roughness = 1.0
	vmat.diffuse_mode = BaseMaterial3D.DIFFUSE_TOON
	vmat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	for t in Defs.UNITS.size():
		jobs.append(["u%d" % t, MeshKit.unit_mesh(t), true])
	for b in Defs.BUILDINGS.size():
		var m: ArrayMesh
		if b == Defs.B_LODGE:
			m = MeshKit.lodge(team, 0)
		elif b == Defs.B_VILLAGE:
			m = MeshKit.village(0)
		else:
			# Drawn as first built: in the Age the building unlocks.
			var unlock := int(Defs.BUILDINGS[b]["age"])
			m = MeshKit.building_mesh_for(b, team, faction, unlock if unlock <= 3 else 1)
		jobs.append(["b%d" % b, m, false])
	jobs.append(["lodge1", MeshKit.lodge(team, 1), false])
	for n in Defs.NODES.size():
		jobs.append(["n%d" % n, MeshKit.node_mesh(n), false])
	for t in Defs.TREASURES.size():
		jobs.append(["t%d" % t, MeshKit.treasure(t), false])

	var vps: Array = []
	for job in jobs:
		var vp := SubViewport.new()
		vp.size = Vector2i(SIZE, SIZE)
		vp.transparent_bg = true
		vp.own_world_3d = true
		vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		vp.msaa_3d = Viewport.MSAA_4X
		host.add_child(vp)
		var mesh: ArrayMesh = (job[1] as ArrayMesh).duplicate()
		var holder: GeometryInstance3D
		if job[2]:
			mesh.surface_set_material(0, unit_mat)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			mm.mesh = mesh
			mm.instance_count = 1
			mm.set_instance_transform(0, Transform3D.IDENTITY)
			mm.set_instance_custom_data(0, Color(0.0, 0.0, 0.0, -1.0))
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			holder = mmi
		else:
			mesh.surface_set_material(0, vmat)
			var mi := MeshInstance3D.new()
			mi.mesh = mesh
			holder = mi
		vp.add_child(holder)
		var aabb := mesh.get_aabb()
		var center := aabb.get_center()
		var radius := aabb.size.length() * 0.5
		var cam := Camera3D.new()
		cam.fov = 30.0
		var dir := Vector3(0.75, 0.55, 1.0).normalized()
		var dist := radius / sin(deg_to_rad(cam.fov * 0.5)) * 0.92
		cam.position = center + dir * dist
		vp.add_child(cam)
		cam.look_at(center, Vector3.UP)
		var sun := DirectionalLight3D.new()
		sun.rotation_degrees = Vector3(-45, 35, 0)
		sun.light_energy = 1.2
		vp.add_child(sun)
		var env := Environment.new()
		env.background_mode = Environment.BG_CLEAR_COLOR
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color("d9e2f0")
		env.ambient_light_energy = 0.65
		var we := WorldEnvironment.new()
		we.environment = env
		vp.add_child(we)
		vps.append([job[0], vp])
	await host.get_tree().process_frame
	await host.get_tree().process_frame
	await RenderingServer.frame_post_draw
	for pair in vps:
		var vp: SubViewport = pair[1]
		var img := vp.get_texture().get_image()
		if img != null:
			tex[pair[0]] = ImageTexture.create_from_image(img)
		vp.queue_free()
	ready = true
