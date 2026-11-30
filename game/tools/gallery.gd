extends SceneTree
## Renders a model sheet (units or buildings, old vs Golden Frontier set) to
## a PNG. Run under a display:
##   godot --path game -s res://tools/gallery.gd -- --what=units --out=/tmp/units.png

var _args := {}
var _frames := 0


func _init() -> void:
	_setup.call_deferred()


func _setup() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"
	ArtStyle.current = str(_args.get("style", "golden"))
	var rootn := Node3D.new()
	root.add_child(rootn)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	rootn.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	rootn.add_child(sun)
	ArtStyle.apply_environment(env, sun)
	env.background_color = Color("d9c9a0")
	RenderingServer.global_shader_parameter_set("cloud_amt", 0.0)
	if _args.has("transparent"):
		root.transparent_bg = true
		env.background_mode = Environment.BG_CLEAR_COLOR
		RenderingServer.set_default_clear_color(Color(0, 0, 0, 0))
	# Ground.
	var g := MeshInstance3D.new()
	g.visible = not _args.has("transparent")
	var pm := PlaneMesh.new()
	pm.size = Vector2(60, 30)
	g.mesh = pm
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color("c9bd7c")
	g.material_override = gm
	rootn.add_child(g)
	var what := str(_args.get("what", "units"))
	var umat := ShaderMaterial.new()
	umat.shader = load("res://view/unit.gdshader")
	var pal := UnitView.team_palette()
	if _args.has("team"):
		# Paint team 0 in another team's colors (for single-faction shots).
		var tk := int(_args["team"])
		var tmp := pal[0]
		pal[0] = pal[tk]
		pal[tk] = tmp
	UnitView.setup_unit_material(umat)
	umat.set_shader_parameter("team_colors", pal)
	var wmat := MapView.world_material()
	var team := UnitView.team_color(0)
	var rows := [false, true]
	var spacing: float = 1.35 if what == "units" else 5.2
	var types: Array = [Defs.U_VILLAGER, Defs.U_FUSILIER, Defs.U_PIKEGUARD, Defs.U_CHASSEUR, Defs.U_PATHFINDER,
		Defs.U_CUIRASSIER, Defs.U_FIELD_GUN, Defs.U_K_BOWMAN, Defs.U_K_SABER]
	if what == "buildings":
		types = [Defs.B_HOUSE, Defs.B_TOWN_HALL, Defs.B_BARRACKS]
	var faction := int(_args.get("faction", "0"))
	if _args.has("types"):
		types = []
		for t in str(_args["types"]).split(","):
			types.append(int(t))
	spacing = float(_args.get("spacing", str(spacing)))
	if _args.has("row"):
		rows = [str(_args["row"]) == "v2"]
	# --ages: one v2 row per Age (1-3) instead of old vs new.
	var ages: Array = [2, 2]
	if _args.has("ages"):
		rows = [true, true, true]
		ages = [1, 2, 3]
	elif _args.has("age"):
		ages = [int(_args["age"]), int(_args["age"])]
	for r in rows.size():
		MeshKit.v2 = rows[r]
		for k in types.size():
			var mi := MeshInstance3D.new()
			var m: ArrayMesh
			if what == "units":
				m = MeshKit.unit_mesh(types[k])
				m.surface_set_material(0, umat)
				mi.scale = Vector3.ONE * 1.15
			else:
				if types[k] == Defs.B_LODGE:
					m = MeshKit.lodge(team, faction)
				elif types[k] == Defs.B_VILLAGE:
					m = MeshKit.village(faction)
				else:
					m = MeshKit.building_mesh_for(types[k], team, faction, ages[r])
				m.surface_set_material(0, wmat)
			mi.mesh = m
			var x := (k - (types.size() - 1) * 0.5) * spacing
			var z := (r - (rows.size() - 1) * 0.5) * (2.2 if what == "units" else float(_args.get("rowgap", "6.0")))
			mi.position = Vector3(x, 0, z + float(str(_args.get("stagger", "0"))) * (k % 2))
			mi.rotation.y = float(str(_args.get("yaw", "0.45")))
			rootn.add_child(mi)
	var cam := Camera3D.new()
	cam.fov = 24
	var dist: float = float(_args.get("dist", "15.5" if what == "units" else "26.0"))
	var pitch := deg_to_rad(float(_args.get("pitch", "22")))
	cam.position = Vector3(0, sin(pitch) * dist + 0.6, cos(pitch) * dist)
	rootn.add_child(cam)
	cam.look_at(Vector3(0, 0.7 if what == "units" else 1.4, 0), Vector3.UP)
	cam.current = true
	process_frame.connect(_tick)


func _tick() -> void:
	_frames += 1
	if _frames == 12:
		await RenderingServer.frame_post_draw
		root.get_viewport().get_texture().get_image().save_png(str(_args.get("out", "/tmp/gallery.png")))
		print("saved ", _args.get("out"))
		quit()
