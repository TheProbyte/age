extends Node3D
## Phase 0 entry point. It wires the deterministic sim to the view, the
## camera, touch input and the HUD.
##
## Optional user args (after `--`), used for automated screenshots:
##   --screenshot=<path.png> --frames=<n> --select=<n> --move-to=<x>,<z>
##   --focus=<x>,<z> --zoom=<size>

const MAP_W := 160
const MAP_H := 160
const MAP_SEED := 20261128
const SIM_SEED := 4242
const LOCAL_PLAYER := 0
const INPUT_DELAY_TICKS := 1
const START_UNITS := 150

var world: SimWorld
var bots: Array[DemoBot] = []
var unit_view: UnitView
var map_view: MapView
var rig: CameraRig
var touch: TouchInput
var hud: Hud
var selected: Dictionary = {} ## unit id -> true (view-side only, not sim state)

var _accum := 0.0
var _tick_dt := 1.0 / SimWorld.TICK_RATE
var _sim_ms := 0.0
var _sim_ms_peak := 0.0
var _marker: MeshInstance3D
var _marker_t := 0.0
var _args: Dictionary = {}
var _frame := 0


func _ready() -> void:
	_parse_args()
	var map := SimMap.generate(MAP_W, MAP_H, MAP_SEED)
	world = SimWorld.new(map, SIM_SEED)
	var s0 := map.starts[0]
	var s1 := map.starts[1]
	world.queue_command({"t": "spawn", "p": 0, "n": START_UNITS, "x": s0.x + 5, "y": s0.y}, 0)
	world.queue_command({"t": "spawn", "p": 1, "n": START_UNITS, "x": s1.x - 5, "y": s1.y}, 0)
	bots.append(DemoBot.new(1, 777))

	_build_environment()
	map_view = MapView.new()
	add_child(map_view)
	map_view.build(map, MAP_SEED)
	unit_view = UnitView.new()
	add_child(unit_view)

	rig = CameraRig.new()
	rig.bounds = Rect2(0, 0, MAP_W, MAP_H)
	add_child(rig)
	rig.focus_on(Vector3(s0.x + 6, 0, s0.y))

	hud = Hud.new()
	add_child(hud)
	touch = TouchInput.new()
	touch.rig = rig
	touch.hud = hud
	add_child(touch)

	touch.tapped.connect(_on_tap)
	touch.double_tapped.connect(_on_double_tap)
	touch.command.connect(_on_command)
	touch.box_changed.connect(func(r: Rect2, a: bool) -> void: hud.show_box(r, a))
	touch.box_finished.connect(_on_box)
	hud.box_mode_toggled.connect(func(on: bool) -> void: touch.box_mode = on)
	hud.select_all_pressed.connect(_select_all)
	hud.clear_pressed.connect(_clear_selection)
	hud.rotate_pressed.connect(func(d: int) -> void: rig.rotate_step(d))
	hud.home_pressed.connect(func() -> void: rig.focus_on(Vector3(s0.x + 6, 0, s0.y)))
	hud.spawn_pressed.connect(_spawn_more)

	_marker = MeshInstance3D.new()
	var mmat := StandardMaterial3D.new()
	mmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mmat.albedo_color = Color(0.55, 1.0, 0.9, 0.9)
	var rm := MeshKit.ring(0.5, 0.7, 20)
	rm.surface_set_material(0, mmat)
	_marker.mesh = rm
	_marker.visible = false
	add_child(_marker)

	# Run tick 0 so the spawns exist before the first frame.
	world.step()
	unit_view.snapshot(world)
	_apply_scripted_args()


func _build_environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("9fc6d9")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("c9d6e8")
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -30, 0)
	sun.light_color = Color("fff1d6")
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	sun.shadow_opacity = 0.55
	sun.shadow_blur = 1.5
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.directional_shadow_max_distance = 80.0
	add_child(sun)


func _process(delta: float) -> void:
	_accum += delta
	var steps := 0
	while _accum >= _tick_dt and steps < 4:
		for b in bots:
			b.think(world)
		var t0 := Time.get_ticks_usec()
		world.step()
		var ms := (Time.get_ticks_usec() - t0) / 1000.0
		_sim_ms = lerpf(_sim_ms, ms, 0.1)
		_sim_ms_peak = maxf(_sim_ms_peak * 0.995, ms)
		unit_view.snapshot(world)
		_accum -= _tick_dt
		steps += 1
	if steps == 4:
		_accum = 0.0
	unit_view.render(clampf(_accum / _tick_dt, 0.0, 1.0), delta, selected)

	if _marker.visible:
		_marker_t += delta
		var k := _marker_t / 0.7
		_marker.scale = Vector3.ONE * (1.0 + k * 0.6)
		(_marker.mesh.surface_get_material(0) as StandardMaterial3D).albedo_color.a = 0.9 * (1.0 - k)
		if k >= 1.0:
			_marker.visible = false

	if _frame % 10 == 0:
		hud.set_stats("FPS %d   units %d   tick %d\nsim %.2f ms (peak %.1f)   hash %08x" % [
			Engine.get_frames_per_second(), world.unit_count, world.tick,
			_sim_ms, _sim_ms_peak, world.state_hash()])
	_frame += 1
	_check_screenshot()


# --- Selection & orders -------------------------------------------------------

func _unit_at_screen(pos: Vector2, own_only: bool) -> int:
	var best := -1
	var best_d := 34.0 * maxf(1.0, 24.0 / rig.zoom)
	var alpha := clampf(_accum / _tick_dt, 0.0, 1.0)
	for i in unit_view.unit_count():
		if own_only and unit_view.owner_of(i) != LOCAL_PLAYER:
			continue
		var wp := unit_view.world_pos(i, alpha) + Vector3(0, 0.45, 0)
		if rig.cam.is_position_behind(wp):
			continue
		var d := rig.cam.unproject_position(wp).distance_to(pos)
		if d < best_d:
			best_d = d
			best = i
	return best


func _on_tap(pos: Vector2, from_mouse: bool) -> void:
	var u := _unit_at_screen(pos, true)
	if u >= 0:
		selected = {u: true}
	elif from_mouse:
		selected.clear()
	elif not selected.is_empty():
		_issue_move(pos)
	hud.set_selection(selected.size())


func _on_double_tap(pos: Vector2) -> void:
	var u := _unit_at_screen(pos, true)
	if u < 0:
		return
	# Every unit of the same owner and type that's visible on screen.
	var rect := get_viewport().get_visible_rect()
	var alpha := clampf(_accum / _tick_dt, 0.0, 1.0)
	selected.clear()
	for i in unit_view.unit_count():
		if world.u_owner[i] != LOCAL_PLAYER or world.u_type[i] != world.u_type[u]:
			continue
		if rect.has_point(rig.cam.unproject_position(unit_view.world_pos(i, alpha))):
			selected[i] = true
	hud.set_selection(selected.size())


func _on_box(rect: Rect2) -> void:
	var alpha := clampf(_accum / _tick_dt, 0.0, 1.0)
	selected.clear()
	for i in unit_view.unit_count():
		if world.u_owner[i] != LOCAL_PLAYER:
			continue
		var sp := rig.cam.unproject_position(unit_view.world_pos(i, alpha) + Vector3(0, 0.4, 0))
		if rect.grow(6.0).has_point(sp):
			selected[i] = true
	hud.set_selection(selected.size())


func _on_command(pos: Vector2) -> void:
	if not selected.is_empty():
		_issue_move(pos)


func _issue_move(screen_pos: Vector2) -> void:
	var gp := rig.ground_point(screen_pos)
	_issue_move_world(gp)


func _issue_move_world(gp: Vector3) -> void:
	var ids: Array[int] = []
	for k in selected:
		ids.append(int(k))
	ids.sort()
	# Floats become integers here, at the edge of the sim. The command is what
	# would be sent over the network.
	world.queue_command({
		"t": "move", "p": LOCAL_PLAYER, "u": ids,
		"x": clampi(int(gp.x * 1000.0), 0, MAP_W * 1000 - 1),
		"y": clampi(int(gp.z * 1000.0), 0, MAP_H * 1000 - 1),
	}, world.tick + INPUT_DELAY_TICKS)
	_marker.position = Vector3(gp.x, 0.05, gp.z)
	_marker.visible = true
	_marker_t = 0.0


func _select_all() -> void:
	selected.clear()
	for i in world.unit_count:
		if world.u_alive[i] == 1 and world.u_owner[i] == LOCAL_PLAYER:
			selected[i] = true
	hud.set_selection(selected.size())


func _clear_selection() -> void:
	selected.clear()
	hud.set_selection(0)


func _spawn_more() -> void:
	var gp := rig.ground_point(get_viewport().get_visible_rect().size * 0.5)
	world.queue_command({"t": "spawn", "p": LOCAL_PLAYER, "n": 100,
		"x": int(gp.x), "y": int(gp.z)}, world.tick + INPUT_DELAY_TICKS)


# --- Automation (screenshots for CI and docs) ---------------------------------

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"


func _apply_scripted_args() -> void:
	if _args.has("zoom"):
		rig.set_zoom(float(_args["zoom"]))
	if _args.has("focus"):
		var f := (_args["focus"] as String).split(",")
		rig.focus_on(Vector3(float(f[0]), 0, float(f[1])))
	if _args.has("select"):
		var n := int(_args["select"])
		for i in world.unit_count:
			if world.u_owner[i] == LOCAL_PLAYER and selected.size() < n:
				selected[i] = true
		hud.set_selection(selected.size())
	if _args.has("move-to"):
		var m := (_args["move-to"] as String).split(",")
		_issue_move_world(Vector3(float(m[0]), 0, float(m[1])))


func _check_screenshot() -> void:
	if not _args.has("screenshot"):
		return
	if _frame < int(_args.get("frames", "60")):
		return
	_args.erase("frames")
	var path: String = _args["screenshot"]
	_args.erase("screenshot")
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
	print("screenshot saved: ", path)
	get_tree().quit()
