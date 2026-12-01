extends Node3D
## Game controller. It wires the deterministic sim to the views, the AI,
## touch input and the HUD, and turns taps into commands.
##
## Optional user args (after `--`), used for automated screenshots:
##   --autostart                skip the start menu
##   --warp=<ticks>             fast-forward the match (an AI plays for you)
##   --ai0                      let an AI keep playing for you
##   --screenshot=<path.png> --frames=<n>
##   --focus=<x>,<z> --zoom=<size> --select=<own unit type id|all>
##   --nohud                    hide the HUD (clean renders)
##   --dumpportraits=<dir>      save unit/building portraits as PNGs
##   --dialog=cards|ministers|menu|newgame|settings|pause|victory|defeat|attack|agebanner|respop

var MAP_W := 144
var MAP_H := 144
const LOCAL := 0
const INPUT_DELAY_TICKS := 1

var world: SimWorld
var ai: SkirmishAI
var ai_self: SkirmishAI = null
var unit_view: UnitView
var structure_view: StructureView
var map_view: MapView
var effects: Effects
var rail_view: RailView
var fog: FogOfWar
var ambient: AmbientLife ## rabbits, birds, butterflies and fish (view only)
var atmosphere: Atmosphere ## the sun's drift through the day, and the weather (view only)
var bench: Bench ## a running performance test, or null
var _far := false ## zoomed far out (low-detail scenery)
var _units_lite := false ## units drawn in low detail (all but close-ups)
var _env: Environment
var rig: CameraRig
var touch: TouchInput
var hud: Hud

var selected: Dictionary = {} ## entity id -> true
var running := false
var placing := -1 ## building type being placed, or -1
var place_tile := Vector2i(-1, -1)
var amove_mode := false

var _accum := 0.0
var _tick_dt := 1.0 / SimWorld.TICK_RATE
var _sim_ms := 0.0
var _marker: MeshInstance3D
var _marker_mat: StandardMaterial3D
var _marker_t := 0.0
var _marker_r := 0.5
var _wall_start := Vector2i(-1, -1)
var _wall_tiles: Array = []
var _badge: IntentBadge
var _badge_at := Vector3.ZERO

const FORMATION_NAMES: Array[String] = ["Line", "Column", "Loose"]
const C_WORK := Color("e2b85c")
const C_ATTACK := Color("e0665a")
const C_MOVE := Color("8fd0c0")
var _args: Dictionary = {}
var _frame := 0
var _ui_t := 0.0
var _idle_cursor := -1
var _alert_t := 0.0
var _attack_what := "" ## what of ours is being hit
var _econ_t := 0.0
var _gathered_hist: Array = [] ## [[time_s, food, wood, gold], ...] for per-minute rates
var _coach_step := -1
var _coach_base := {}
var _last_alert := -100000
var _game_over_shown := false
var _sun: DirectionalLight3D
var _menu_pending := false
var volley_mode := false
var _groups: Array = [[], [], [], [], [], [], [], [], [], []] ## 1..9, then 0
## PC: Shift+right-click waypoints still to walk, per unit (Vector3 points).
var _waypoints: Dictionary = {}
var _group_tap := [-1, 0.0] ## [group, time] for double-tap focus
var _resumed := false
var _low_fps_t := 0.0
var _auto_drop := 0 ## graphics steps taken down automatically this match


func _ready() -> void:
	_parse_args()
	GameConfig.load_all()
	ArtStyle.current = str(_args.get("style", GameConfig.art_style))
	MeshKit.v2 = str(_args.get("models", ArtStyle.val("models", "v1"))) == "v2"
	# The Android back button steps back (deselect, close menus) instead of quitting.
	get_tree().quit_on_go_back = false
	var map_seed := GameConfig.map_seed if GameConfig.map_seed != 0 else int(Time.get_unix_time_from_system()) % 100000
	GameConfig.map_seed = 0 # a rematch's seed is used once
	if _args.has("seed"):
		map_seed = int(_args["seed"])
	if GameConfig.bench:
		# The performance test always plays the same battle on the same map.
		map_seed = 7
		GameConfig.resume = false
	if _args.has("faction"):
		GameConfig.faction = int(_args["faction"])
	if GameConfig.resume and SaveGame.exists():
		var data := SaveGame.read()
		if not data.is_empty():
			var r := SaveGame.restore(data)
			world = r["world"]
			ai = r["ais"][0]
			_resumed = true
			GameConfig.faction = world.players[LOCAL].faction
			map_seed = world.map.map_seed
	GameConfig.resume = false
	if not _resumed:
		var size := GameConfig.map_size
		if _args.has("size"):
			size = int(_args["size"])
		var biome := int(_args.get("biome", GameConfig.biome))
		# Map types from New Campaign; --biome (or --maptype=-1) keeps the old
		# flat generator for scripted screenshots.
		var mtype := int(_args.get("maptype", -1 if _args.has("biome") else GameConfig.map_type))
		if GameConfig.bench:
			size = 144
			mtype = MapGen.EXPANSE
		var map := MapGen.build(mtype, size, size, map_seed) if mtype >= 0 else SimMap.generate(size, size, map_seed, biome)
		world = SimWorld.new(map, map_seed * 7 + 3)
		var f := GameConfig.faction
		# The AI's side: the other one, or the one picked in New Game (mirrors allowed).
		var af := GameConfig.ai_faction if GameConfig.ai_faction >= 0 and not GameConfig.bench else 1 - f
		world.setup_skirmish(2, [f, af], [GameConfig.deck_for(f), Defs.FACTIONS[af]["deck"]])
		if not GameConfig.bench and not _args.has("autostart"):
			world.apply_match_options(GameConfig.start_mode == 1, GameConfig.treaty_min * 60 * SimWorld.TICK_RATE)
	MAP_W = world.map.width
	MAP_H = world.map.height
	var map := world.map

	_build_environment()
	map_view = MapView.new()
	add_child(map_view)
	map_view.build(map, map_seed)
	structure_view = StructureView.new()
	add_child(structure_view)
	structure_view.setup(world)
	unit_view = UnitView.new()
	add_child(unit_view)
	unit_view.setup(world)
	effects = Effects.new()
	add_child(effects)
	rail_view = RailView.new()
	add_child(rail_view)
	rail_view.setup(world)
	fog = FogOfWar.new(MAP_W, MAP_H)
	fog.enabled = not _args.has("nofog")
	if _resumed:
		fog.explored = world.explored[LOCAL].duplicate()
	unit_view.fog = fog
	ambient = AmbientLife.new()
	add_child(ambient)
	ambient.setup(map, world, fog, effects, map_seed)
	structure_view.fog = fog

	rig = CameraRig.new()
	rig.bounds = Rect2(0, 0, MAP_W, MAP_H)
	add_child(rig)
	_focus_home()
	atmosphere = Atmosphere.new()
	add_child(atmosphere)
	atmosphere.setup(_env, _sun, map_view, rig, map.biome, map_seed)
	atmosphere.set_enabled(GameConfig.weather)
	if _args.has("weather") or _args.has("daytime"):
		atmosphere.force(float(_args.get("weather", "0")), float(_args.get("daytime", str(Atmosphere.START))))

	get_tree().root.size_changed.connect(_on_window_resized)
	if Hud.pc_layout() and DisplayServer.get_name() != "headless":
		DisplayServer.window_set_min_size(Vector2i(960, 600))
		# Screenshots and tests keep the size they asked for.
		if not _args.has("screenshot") and not _args.has("nosave"):
			GameConfig.apply_window_mode()
	_on_window_resized()
	var audio := AudioManager.new()
	add_child(audio)
	_load_settings_into_audio(audio)
	hud = Hud.new()
	add_child(hud)
	hud.minimap.setup(world, fog, rig)
	hud.minimap.jump_to.connect(func(p: Vector3) -> void: rig.focus_on(p))
	hud.minimap.order_at.connect(func(p: Vector3) -> void:
		# Right-click on the minimap: move there (Ctrl: attack-move).
		if running and not _own_units().is_empty():
			var gp := Ground.pos(clampf(p.x, 0.5, MAP_W - 0.5), clampf(p.z, 0.5, MAP_H - 0.5))
			_issue({"kind": "ground", "point": gp}, Input.is_key_pressed(KEY_CTRL)))
	fog.update(world, LOCAL)
	Portraits.build(self, UnitView.team_color(LOCAL), GameConfig.faction)
	touch = TouchInput.new()
	touch.rig = rig
	touch.hud = hud
	hud.tip_provider = _command_info
	add_child(touch)
	_connect_signals()

	_marker_mat = StandardMaterial3D.new()
	_marker_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_marker_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_marker_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rm := MeshKit.ring(0.5, 0.7, 20)
	rm.surface_set_material(0, _marker_mat)
	_marker = MeshInstance3D.new()
	_marker.mesh = rm
	_marker.visible = false
	add_child(_marker)
	_badge = IntentBadge.new()
	hud.add_child(_badge)

	unit_view.snapshot()
	structure_view.sync(0.0)
	_apply_settings()
	if _resumed:
		running = true
		GameConfig.difficulty = ai.difficulty
		hud.toast("Welcome back - your game was restored", 3.0)
		AudioManager.set_mode("match")
	elif GameConfig.skip_menu or _args.has("autostart"):
		_begin(GameConfig.difficulty)
	else:
		_menu_pending = true
	_apply_scripted_args()
	if GameConfig.bench and bench == null:
		_start_bench()
		hud.toast("Performance test: about half a minute", 4.0)


## Switches the UI's design resolution and camera framing between landscape
## and portrait.
func _on_window_resized() -> void:
	var win := DisplayServer.window_get_size()
	var pc := Hud.pc_layout()
	# PC keeps its layout until the window is clearly tall, so a window
	# snapped to half a screen still gets the PC panel.
	var tall := win.y * 4 > win.x * 5 if pc else win.y > win.x
	get_tree().root.content_scale_size = Vector2i(720, 1280) if tall else Vector2i(1280, 720)
	get_tree().root.content_scale_factor = auto_ui_scale(win, tall, pc) * GameConfig.ui_scale * float(_args.get("uiscale", "1"))
	rig.set_portrait(tall)


## Physical sizing: the layouts are designed for ~0.1 mm per UI unit (a
## large phone such as a Pixel Pro XL). Smaller or denser phones scale up,
## tablets scale down a little. On PC the interface stays near one size on
## screen instead of growing with the window: about 3/4 of the 720p design
## at 1080p, a little larger in pixels on 1440p and 4K monitors.
const MM_PER_UNIT := 0.1


static func auto_ui_scale(win: Vector2i, tall: bool, pc: bool = false) -> float:
	if pc and not tall:
		var h := minf(win.y, win.x * 9.0 / 16.0)
		return clampf(810.0 / sqrt(1080.0 * maxf(h, 1.0)), 0.5, 1.0)
	if not OS.has_feature("mobile"):
		return 1.0
	var dpi := float(DisplayServer.screen_get_dpi())
	if dpi < 100.0:
		return 1.0
	var base := minf(win.x / 720.0, win.y / 1280.0) if tall else minf(win.x / 1280.0, win.y / 720.0)
	var mm := base / dpi * 25.4
	var k := MM_PER_UNIT / maxf(mm, 0.01)
	# Ignore small differences so a calibrated phone stays at exactly 1.0.
	if absf(k - 1.0) < 0.08:
		return 1.0
	return clampf(k, 0.8, 1.4)


var _last_attack_pos := Vector3.ZERO
var _work_sfx_t := 0.0


func _load_settings_into_audio(audio: AudioManager) -> void:
	audio.sfx_volume = GameConfig.sfx
	audio.music_volume = GameConfig.music
	audio.haptics = GameConfig.haptics
	audio.muted = GameConfig.muted
	audio.apply_volumes()


## Applies the persisted settings: graphics quality, frame cap, UI size,
## handedness and audio.
func _apply_settings(from_menu: bool = false) -> void:
	if from_menu and GameConfig.art_style != ArtStyle.current:
		if not running:
			# From the start menu: rebuild the scene in the new style.
			get_tree().reload_current_scene.call_deferred()
			return
		hud.toast("The new art style applies from the next match")
	_apply_graphics()
	Engine.max_fps = GameConfig.fps_cap
	_on_window_resized()
	hud.set_left_handed(GameConfig.left_handed)
	if AudioManager.inst != null:
		_load_settings_into_audio(AudioManager.inst)


## Applies the graphics details from Settings, less any steps the game took
## down by itself when the phone couldn't keep up (_auto_drop).
func _apply_graphics() -> void:
	var scale := GameConfig.render_scale
	var shadows := GameConfig.shadows
	var cover := GameConfig.ground_cover
	var sky := GameConfig.weather
	if _auto_drop >= 1:
		scale = minf(scale, maxf(scale - 0.15, 0.7))
	if _auto_drop >= 2:
		shadows = maxi(shadows - 1, 0)
	if _auto_drop >= 3:
		cover = false
		sky = false
	var vp := get_viewport()
	vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	vp.scaling_3d_scale = clampf(scale, 0.5, 1.0)
	vp.msaa_3d = Viewport.MSAA_2X if GameConfig.antialias else Viewport.MSAA_DISABLED
	_sun.shadow_enabled = shadows >= 1
	_sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS if shadows >= 2 \
		else DirectionalLight3D.SHADOW_ORTHOGONAL
	map_view.set_decor_visible(cover)
	map_view.set_grass_full(GameConfig.grass_full)
	if ambient != null:
		ambient.visible = GameConfig.wildlife
	RenderingServer.global_shader_parameter_set("cloud_amt", float(ArtStyle.val("clouds", 1.0)) if sky else 0.0)
	effects.quality = 2 if cover else 0
	if atmosphere != null:
		atmosphere.set_enabled(sky)


## Old entry point (tests): a whole preset at once.
func _set_quality(q: int) -> void:
	GameConfig.apply_preset(q)
	_apply_graphics()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
		return
	if what == NOTIFICATION_WM_CLOSE_REQUEST and not _args.has("nosave"):
		GameConfig.remember_window()
		GameConfig.save_settings()
	if what == NOTIFICATION_APPLICATION_PAUSED or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_WM_CLOSE_REQUEST:
		if running and not world.game_over and world != null:
			_autosave()
			if what != NOTIFICATION_WM_CLOSE_REQUEST and hud != null and not hud.dialog_open():
				hud.show_pause_menu(_clock())


func _autosave() -> void:
	if world.game_over or _args.has("nosave") or GameConfig.bench:
		return
	SaveGame.write(SaveGame.capture(world, [ai], {"faction": GameConfig.faction}))


func _connect_signals() -> void:
	touch.tapped.connect(_on_tap)
	touch.double_tapped.connect(_on_double_tap)
	touch.command.connect(_on_right_click)
	touch.box_changed.connect(hud.show_box)
	touch.box_finished.connect(_on_box)
	touch.hovered.connect(_on_hover)
	hud.box_mode_toggled.connect(func(on: bool) -> void: touch.box_mode = on)
	hud.command_pressed.connect(_on_command_button)
	hud.util_pressed.connect(_on_util)
	hud.card_chosen.connect(func(k: int) -> void: _send({"t": "ship", "c": k}))
	hud.minister_chosen.connect(_on_minister)
	hud.start_game.connect(_start)
	hud.restart_pressed.connect(_restart)
	hud.rematch_pressed.connect(_rematch)
	hud.resign_pressed.connect(func() -> void: _send({"t": "resign"}))
	hud.command_long.connect(_on_command_long)
	hud.group_pressed.connect(_on_group)
	hud.group_assign.connect(_on_group_assign)
	hud.settings_changed.connect(func() -> void: _apply_settings(true))
	hud.coach_next.connect(func() -> void: _coach_advance())
	hud.coach_skip.connect(func() -> void:
		GameConfig.coach_done = true
		GameConfig.save_settings()
		_coach_step = -1
		hud.hide_coach())
	hud.update_restart.connect(func() -> void:
		# Keep the match: it resumes after the restart if its save still fits.
		if running:
			_autosave()
		hud.updater().restart())
	# The game started fine, so a freshly installed update counts as good.
	get_tree().create_timer(4.0).timeout.connect(func() -> void:
		var pl := get_node_or_null("/root/PatchLoader")
		if pl != null:
			pl.call("mark_good"))
	hud.bench_requested.connect(func() -> void:
		# Keep the match in the save, then play the test battle.
		if running:
			_autosave()
		GameConfig.bench = true
		GameConfig.skip_menu = true
		GameConfig.resume = false
		get_tree().reload_current_scene.call_deferred())
	hud.continue_pressed.connect(func() -> void:
		GameConfig.resume = true
		get_tree().reload_current_scene())
	hud.quit_to_menu.connect(func(save: bool) -> void:
		if save and running:
			_autosave()
		GameConfig.skip_menu = false
		GameConfig.resume = false
		get_tree().reload_current_scene())
	hud.quit_desktop.connect(func() -> void:
		if running:
			_autosave()
		GameConfig.remember_window()
		GameConfig.save_settings()
		get_tree().quit())
	touch.long_pressed.connect(_on_long_press)
	unit_view.work_strike.connect(_on_work_strike)
	structure_view.collapsed.connect(func(pos: Vector3, size: int) -> void:
		effects.dust(pos, 8 + size * 3, 1.0 + size * 0.5)
		if fog.is_visible(int(pos.x * 1000), int(pos.z * 1000)):
			AudioManager.play("thud", pos, 2.0)
			AudioManager.play("cannon", pos, -8.0))
	structure_view.upgraded.connect(func(pos: Vector3, size: int) -> void:
		if fog.is_visible(int(pos.x * 1000), int(pos.z * 1000)):
			effects.dust(pos + Vector3(0, 0.1, 0), 4 + size * 2, 0.8 + size * 0.3, Color(0.86, 0.8, 0.66, 0.7)))
	touch.place_drag.connect(func(pos: Vector2) -> void:
		if placing >= 0:
			_set_place_tile(rig.ground_point(pos)))


## From the start menu: the world behind the menu was built from the saved
## settings, so rebuild it if the faction, map type or size changed.
func _start(difficulty: int, faction: int = -1) -> void:
	GameConfig.difficulty = difficulty
	if faction >= 0:
		GameConfig.faction = faction
	var want_ai := GameConfig.ai_faction if GameConfig.ai_faction >= 0 else 1 - GameConfig.faction
	var stale := world.players[LOCAL].faction != GameConfig.faction \
			or world.players[1].faction != want_ai \
			or world.treaty_until != GameConfig.treaty_min * 60 * SimWorld.TICK_RATE \
			or (world.players[LOCAL].age == 2) != (GameConfig.start_mode == 1) \
			or world.map.width != GameConfig.map_size \
			or (world.map.map_type >= 0 and world.map.map_type != GameConfig.map_type)
	if stale and not _args.has("maptype") and not _args.has("size"):
		GameConfig.skip_menu = true
		hud.show_loading(MapGen.NAMES[GameConfig.map_type])
		# Let the loading card draw before the (blocking) rebuild.
		await get_tree().process_frame
		await get_tree().process_frame
		get_tree().reload_current_scene()
		return
	_begin(difficulty)


func _begin(difficulty: int) -> void:
	GameConfig.difficulty = difficulty
	AudioManager.set_mode("match")
	ai = SkirmishAI.new(1, world.rng.state ^ 0x5bd1e995, difficulty)
	if GameConfig.ai_style >= 0 and not GameConfig.bench:
		ai.personality = GameConfig.ai_style
	running = true
	SaveGame.delete()
	var opp := "Your opponent plays as a %s (%s)" % [SkirmishAI.PERSONALITY_NAMES[ai.personality],
		["Easy", "Normal", "Hard"][clampi(difficulty, 0, 2)]]
	if world.treaty_until > world.tick:
		opp += " · Treaty for %d minutes" % (world.treaty_until / 600)
	hud.toast("Gather resources, build up, and destroy the enemy Town Hall!", 4.0)
	hud.toast(opp, 5.0)


func _restart() -> void:
	GameConfig.skip_menu = true
	get_tree().reload_current_scene()


## The same land again (same seed, type and size), straight away.
func _rematch() -> void:
	GameConfig.map_seed = world.map.map_seed
	_restart()


static func _thousands_s(n: int) -> String:
	return Hud._thousands(n)


func _build_environment() -> void:
	var env := Environment.new()
	_env = env
	env.background_mode = Environment.BG_COLOR
	env.background_color = MapView.palette(world.map.biome)["sky"]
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
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_max_distance = 60.0
	sun.shadow_normal_bias = 1.2
	sun.shadow_bias = 0.04
	add_child(sun)
	_sun = sun
	ArtStyle.apply_environment(env, sun)


# --- Frame loop ---------------------------------------------------------------

func _process(delta: float) -> void:
	if _args.has("dumpportraits") and Portraits.ready:
		# Dev: save the generated portraits as PNGs (for mockups).
		var dir: String = _args["dumpportraits"]
		DirAccess.make_dir_recursive_absolute(dir)
		for key: String in Portraits.tex:
			(Portraits.tex[key] as Texture2D).get_image().save_png(dir.path_join(key + ".png"))
		_args.erase("dumpportraits")
	if _menu_pending and Portraits.ready:
		_menu_pending = false
		hud.show_start_menu(GameConfig.faction)
	var paused := hud.game_paused()
	_update_hover(delta)
	touch.placing = placing >= 0
	# Menus and the pause screen run at the chosen frame cap too.
	var cap := GameConfig.fps_cap
	if Engine.max_fps != cap:
		Engine.max_fps = cap
	if bench != null:
		Engine.max_fps = 0
	var t_start := Time.get_ticks_usec()
	if running and not paused and (bench == null or not bench.frozen()):
		_accum += delta
		var steps := 0
		while _accum >= _tick_dt and steps < 4:
			_sim_step()
			_accum -= _tick_dt
			steps += 1
		if steps == 4:
			_accum = 0.0
		if steps == 0:
			_between_steps()
	var t_sim := Time.get_ticks_usec()
	var alpha := clampf(_accum / _tick_dt, 0.0, 1.0)
	if atmosphere != null:
		atmosphere.tick(delta if running and not paused else 0.0)
	# Only units on (or just off) screen are drawn.
	var vs := get_viewport().get_visible_rect().size
	var span_w := rig.zoom if rig.portrait else rig.zoom * vs.x / maxf(vs.y, 1.0)
	var span_h := (rig.zoom * vs.y / maxf(vs.x, 1.0) if rig.portrait else rig.zoom) / sin(deg_to_rad(CameraRig.PITCH_DEG))
	unit_view.view_center = Vector2(rig.position.x, rig.position.z)
	unit_view.view_radius = 0.5 * Vector2(span_w, span_h).length() + 8.0
	if ambient != null:
		ambient.view_center = unit_view.view_center
		ambient.view_radius = unit_view.view_radius
	unit_view.render(alpha, delta, selected)
	var t_units := Time.get_ticks_usec()
	structure_view.sync(delta)
	var t_structs := Time.get_ticks_usec()
	rail_view.render(alpha)
	if AudioManager.inst != null:
		AudioManager.inst.listener = rig.position
	var cover := hud.bottom_cover() if hud.visible else 0.0
	if absf(cover - rig.bottom_cover) > 0.005:
		rig.bottom_cover = cover
		rig._update_offset()
	# Keep shadow detail matched to the zoom level.
	_sun.directional_shadow_max_distance = clampf(rig.zoom * 2.6, 24.0, 140.0)
	# Zoomed far out, the small stuff can't be seen: switch to low-detail models.
	var far := rig.zoom > (28.0 if _far else 32.0)
	if far != _far:
		_far = far
		map_view.set_far(far)
	# Units look the same in low detail unless the camera is in close.
	var lite := rig.zoom > (11.0 if _units_lite else 13.0)
	if lite != _units_lite:
		_units_lite = lite
		unit_view.set_far(lite)
	_update_marker(delta)
	if _badge.visible:
		_badge.place(rig.cam.unproject_position(_badge_at))
	_alert_t = maxf(_alert_t - delta, 0.0)
	hud.update_top(world.players[LOCAL], _alert_t > 0.0)
	_update_attack_ui()
	_econ_t -= delta
	if _econ_t <= 0.0:
		_econ_t = 0.5
		_update_econ()
		_update_coach()
		var tl := world.treaty_until - world.tick
		hud.set_clock(_clock() if tl <= 0 else "%s · peace %d:%02d" % [_clock(), tl / 600, (tl / 10) % 60])
		_check_alerts()
	_ui_t -= delta
	if _ui_t <= 0.0:
		_ui_t = 0.25
		_refresh_selection_ui()
	_ambient_fx(delta)
	_adapt_quality(delta)
	if _frame % 15 == 0 and GameConfig.show_fps:
		hud.set_stats("FPS %d  sim %.1f ms  tick %d  #%08x" % [
			Engine.get_frames_per_second(), _sim_ms, world.tick, world.state_hash()])
	elif _frame % 15 == 0:
		hud.set_stats("")
	_frame += 1
	if bench != null:
		var t_end := Time.get_ticks_usec()
		bench.sample(delta, (t_sim - t_start) / 1000.0, (t_units - t_sim) / 1000.0, (t_structs - t_units) / 1000.0,
			(t_end - t_structs) / 1000.0)
		if bench.config_changed:
			bench.config_changed = false
			_bench_apply(bench.overrides())
		if bench.done:
			_bench_finished()
	_check_screenshot()


## Performance test: two full armies clash in the rain under the camera.
var _bench_saved := {}


func _start_bench() -> void:
	bench = Bench.new()
	_bench_saved = GameConfig.graphics()
	var at := Bench.setup(world)
	unit_view.snapshot()
	fog.enabled = false
	rig.set_zoom(18.0)
	rig.focus_on(at)
	if atmosphere != null and atmosphere.enabled:
		atmosphere.force(1.0, Atmosphere.START)


## Draws the frozen test scene with the player's settings plus one change
## (not saved; the player's settings come back when the test ends).
func _bench_apply(over: Dictionary) -> void:
	GameConfig.set_graphics(_bench_saved)
	GameConfig.set_graphics(over)
	_apply_graphics()
	effects.clear() # no leftover gun smoke in the frozen scene
	if atmosphere != null and atmosphere.enabled:
		atmosphere.force(1.0, Atmosphere.START)


func _bench_finished() -> void:
	var text := bench.report()
	bench = null
	GameConfig.set_graphics(_bench_saved)
	_apply_graphics()
	Engine.max_fps = GameConfig.fps_cap
	print("BENCH\n", text)
	if GameConfig.bench:
		GameConfig.bench = false
		hud.show_bench_results(text)
	if _args.has("benchsplit"):
		await _bench_split()
	if _args.has("bench"):
		get_tree().quit()


## Dev: what each part of the scene costs the GPU (triangles and draw calls
## with it hidden).
func _bench_split() -> void:
	var measure := func() -> Vector2:
		for _i in 3:
			await get_tree().process_frame
		var tri := 0.0
		var dc := 0.0
		for _i in 4:
			await get_tree().process_frame
			tri += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
			dc += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		return Vector2(tri / 4.0, dc / 4.0)
	var mmis: Array[Node3D] = []
	for c in map_view.find_children("*", "MultiMeshInstance3D", true, false):
		mmis.append(c)
	# Scenery triangles over the whole map, by mesh.
	var stats := {}
	for m in mmis:
		var mm := (m as MultiMeshInstance3D).multimesh
		if mm == null or mm.mesh == null:
			continue
		var tris := 0
		for si in mm.mesh.get_surface_count():
			tris += mm.mesh.surface_get_array_len(si) / 3
		var key := "%d-tri mesh %s, shadows %s" % [tris, str(mm.mesh.get_instance_id() % 997), "on" if (m as MultiMeshInstance3D).cast_shadow != 0 else "off"]
		if not stats.has(key):
			stats[key] = [0, tris]
		stats[key][0] += mm.instance_count
	var rows: Array = []
	for key: String in stats:
		rows.append([int(stats[key][0]) * int(stats[key][1]), key, stats[key][0]])
	rows.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for r: Array in rows.slice(0, 14):
		print("  scenery %dk tris: %s x %d" % [int(r[0]) / 1000, r[1], r[2]])
	var base: Vector2 = await measure.call()
	print("all: %dk tris, %d draws" % [base.x / 1000, base.y])
	var toggles := [
		["shadows", func(on: bool) -> void: _sun.shadow_enabled = on],
		["units", func(on: bool) -> void: unit_view.visible = on],
		["buildings and nodes", func(on: bool) -> void: structure_view.visible = on],
		["trees and scenery", func(on: bool) -> void:
			for m in mmis:
				m.visible = on],
		["effects and weather", func(on: bool) -> void:
			effects.visible = on
			atmosphere.visible = on],
		["ambient life", func(on: bool) -> void: ambient.visible = on],
	]
	for tg: Array in toggles:
		(tg[1] as Callable).call(false)
		var r: Vector2 = await measure.call()
		print("  %s: %dk tris, %d draws" % [tg[0], (base.x - r.x) / 1000, base.y - r.y])
		(tg[1] as Callable).call(true)


## Android back button / Escape: step back one level, from the innermost state.
func _back() -> void:
	if hud.close_popups():
		return
	if hud.dialog_open():
		hud.close_dialog()
	elif placing >= 0:
		_cancel_place()
	elif amove_mode or volley_mode:
		amove_mode = false
		volley_mode = false
		_ui_t = 0.0
	elif not selected.is_empty():
		_clear_selection()
	elif running:
		hud.show_pause_menu(_clock())


## Keyboard shortcuts for playing on PC.
func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var k := event as InputEventKey
	match k.keycode:
		KEY_F11:
			_toggle_fullscreen()
		KEY_ENTER, KEY_KP_ENTER:
			if k.alt_pressed:
				_toggle_fullscreen()
				return
		KEY_ESCAPE:
			_back()
		KEY_F1:
			if running and hud.is_desktop():
				hud.show_controls()
				return
	if hud.dialog_open() and hud.dialog_key(k):
		return
	if not running or hud.dialog_open():
		return
	var ctrl := k.ctrl_pressed or k.meta_pressed
	match k.keycode:
		KEY_F10, KEY_P, KEY_PAUSE:
			# The pause menu stops the match until it's closed.
			_on_util("menu")
			return
	# While placing a building the letters don't switch to another one.
	if placing >= 0 and OS.get_keycode_string(k.keycode).length() == 1 and hud.tile_keys().contains(OS.get_keycode_string(k.keycode)):
		return
	# Command tiles: Q W E R T Y (U I) / A S D F G H (J K), letters shown on the tiles.
	var ti := hud.tile_keys().find(OS.get_keycode_string(k.keycode))
	if ti >= 0 and not ctrl and OS.get_keycode_string(k.keycode).length() == 1:
		hud.press_tile(ti, k.shift_pressed)
		return
	match k.keycode:
		KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9, KEY_0:
			# Ctrl+number saves a group, Shift+number adds to it, the number
			# selects it (twice quickly to look at it).
			var g := 9 if k.keycode == KEY_0 else int(k.keycode - KEY_1)
			if ctrl:
				_on_group_assign(g)
			elif k.shift_pressed:
				_on_group_add(g)
			else:
				_on_group(g)
		KEY_Z, KEY_PERIOD:
			if k.shift_pressed:
				_on_util("idle_all")
			else:
				_next_idle()
		KEY_X:
			_on_util("army_idle" if k.shift_pressed else "army")
		KEY_C:
			_on_util("hero")
		KEY_V, KEY_HOME:
			_focus_home()
			var hall := world._first_hall(LOCAL)
			if hall >= 0:
				_select([hall])
		KEY_B:
			_on_util("ship")
		KEY_SPACE:
			_on_util("alert_jump")
		KEY_DELETE:
			var b := _selected_building()
			if b >= 0 and not (world.queues.get(b, []) as Array).is_empty():
				_on_command_button("cancel", 0)


## If the phone can't hold the frame rate, steps the graphics down a notch at
## a time: render resolution first, then shadows, then grass and weather.
func _adapt_quality(delta: float) -> void:
	if _auto_drop >= 3 or not running or bench != null or _frame < 300 or hud.game_paused():
		return
	# Aim for 60 (or a lower cap); a higher cap or Max never costs graphics.
	var target := 60 if GameConfig.fps_cap <= 0 else mini(GameConfig.fps_cap, 60)
	if Engine.get_frames_per_second() < target * 0.85:
		_low_fps_t += delta
		if _low_fps_t > 8.0:
			_low_fps_t = 0.0
			_auto_drop += 1
			_apply_graphics()
			hud.toast("Lowered graphics a notch for smoother play")
	else:
		_low_fps_t = maxf(_low_fps_t - delta * 2.0, 0.0)


var _chimney_t := 0.0


var _fx_acc := 0.0
var _fx_tick := 0 ## counts a steady 15 per second, whatever the frame rate


## Chimney smoke, fires on damaged buildings, and work sounds. Runs on a
## steady 15-a-second clock, so 120 fps doesn't mean twice the smoke.
func _ambient_fx(delta: float) -> void:
	_fx_acc += delta
	if _fx_acc < 1.0 / 15.0:
		return
	_fx_acc = minf(_fx_acc - 1.0 / 15.0, 0.2)
	_fx_tick += 1
	for b in world.building_ids:
		if world.e_alive[b] == 1 and world.e_state[b] == SimWorld.BS_FOUNDATION and (b + _fx_tick) % 5 == 0 \
				and world.e_prog[b] > 0 and fog.is_visible(world.e_x[b], world.e_y[b]):
			# Building sites kick up a little dust while work goes on.
			var fs: float = Defs.BUILDINGS[world.e_type[b]]["size"]
			var off := Vector3(randf_range(-0.4, 0.4), 0, randf_range(-0.4, 0.4)) * fs
			effects.dust(Ground.pos(world.e_x[b] / 1000.0, world.e_y[b] / 1000.0, 0.05) + off, 2, 0.6)
		if world.e_alive[b] == 0 or world.e_state[b] != SimWorld.BS_ACTIVE or world.e_owner[b] == Defs.GAIA:
			continue
		# Below half health a damaged building smokes; below a quarter it burns.
		if world.e_hp[b] * 2 < world.e_maxhp[b] and fog.is_visible(world.e_x[b], world.e_y[b]):
			if world.e_hp[b] * 4 < world.e_maxhp[b]:
				effects.fire(structure_view.roof_point(b), world.e_hp[b] * 8 < world.e_maxhp[b])
			else:
				effects.damage_smoke(structure_view.roof_point(b))
	_chimney_t -= 1.0 / 15.0
	if _chimney_t > 0.0:
		return
	_chimney_t = 0.35
	for b in world.building_ids:
		if world.e_alive[b] == 0 or world.e_state[b] != SimWorld.BS_ACTIVE or (b + _fx_tick) % 4 != 0:
			continue
		if not fog.is_visible(world.e_x[b], world.e_y[b]):
			continue
		for p: Vector3 in structure_view.chimneys(b):
			effects.chimney(p)


func _sim_step() -> void:
	_between_steps()
	var t0 := Time.get_ticks_usec()
	world.step()
	_sim_ms = lerpf(_sim_ms, (Time.get_ticks_usec() - t0) / 1000.0, 0.1)
	unit_view.snapshot()
	_handle_events()
	if world.tick % 600 == 0:
		_autosave()
	_fog_due = world.tick % 3 == 0
	_think_due = true
	for id in selected.keys():
		if world.e_alive[id] == 0:
			selected.erase(id)


var _think_due := true ## the AI hasn't thought since the last step
var _fog_due := false


## Work that belongs between two game steps: the fog of war catching up and
## the AI deciding its next moves. It runs on a frame without a step when
## there is one, so step frames don't spike; the order and the state it sees
## are the same either way.
func _between_steps() -> void:
	if _fog_due:
		_fog_due = false
		fog.update(world, LOCAL)
	if _think_due:
		_think_due = false
		if ai != null:
			ai.think(world)
		if ai_self != null:
			ai_self.think(world)


func _handle_events() -> void:
	for ev: Array in world.events:
		match ev[0]:
			"shot":
				_fx_shot(ev[1], ev[2], ev[3] == 1)
			"hunt_shot":
				_fx_hunt(ev[1], ev[2])
			"animal_down":
				var dn: int = ev[1]
				effects.dust(Ground.pos(world.e_x[dn] / 1000.0, world.e_y[dn] / 1000.0, 0.1), 5, 0.8)
			"trained":
				var tu: int = ev[1]
				if world.e_owner[tu] == LOCAL:
					AudioManager.play("trained", null, -8.0, 300)
			"tech":
				if ev[1] == LOCAL:
					AudioManager.play("tech")
					hud.toast("Researched: %s" % Defs.TECHS[ev[2]]["name"])
			"volley":
				var vp := Ground.pos(ev[2] / 1000.0, ev[3] / 1000.0, 0.4)
				for k in 8:
					effects.smoke(vp + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2)), Vector3.UP * 0.2)
				AudioManager.play("musket", vp, 2.0, 0)
				AudioManager.play("cannon", vp, -8.0, 0)
			"surge":
				AudioManager.play("surge")
				AudioManager.combat(0.6)
				var sn: String = Defs.FACTIONS[world.players[ev[1]].faction]["surge_name"]
				hud.toast(("The Aether Surge! Your Settlers rise as the %s" if ev[1] == LOCAL else "The enemy unleashed the Aether Surge - the %s!") % sn, 4.0)
				for i in world.entity_count:
					if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == ev[1] and (i % 3) == 0:
						effects.sparkle(unit_view.world_pos(i, 1.0))
			"unbell":
				if world.e_owner[ev[1]] == LOCAL:
					hud.toast("Settlers return to work")
			"demolished":
				_demolished[ev[1]] = true
			"death":
				var id: int = ev[1]
				var p := Ground.pos(world.e_x[id] / 1000.0, world.e_y[id] / 1000.0)
				match world.e_kind[id]:
					Defs.K_UNIT:
						unit_view.add_corpse(id)
						effects.dust(p, 3, 0.8)
						if fog.is_visible(world.e_x[id], world.e_y[id]):
							AudioManager.play("thud", p, -10.0, 120)
					Defs.K_BUILDING:
						var sz: float = Defs.BUILDINGS[world.e_type[id]]["size"]
						for k in 5:
							effects.dust(p + Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)) * sz * 0.4, 5, sz * 0.7,
								Color(0.6, 0.55, 0.5, 0.85))
						AudioManager.play("cannon", p, 2.0, 0)
						if world.e_owner[id] == LOCAL:
							var bn := Defs.building_name(world.e_type[id], world.players[LOCAL].faction)
							hud.toast(("%s pulled down" if _demolished.has(id) else "%s destroyed!") % bn)
							_demolished.erase(id)
					Defs.K_RESOURCE:
						# A mine or big hunt ground near home running dry is worth a word.
						var h := world._first_hall(LOCAL)
						if h >= 0 and Defs.NODES[world.e_type[id]]["src"] == Defs.SRC_MINE \
								and Fx.length(world.e_x[id] - world.e_x[h], world.e_y[id] - world.e_y[h]) < 30 * Fx.ONE:
							hud.toast("A gold mine near your Town Hall ran out")
			"tree":
				map_view.fell_tree(ev[1], ev[2])
				AudioManager.play("thud", Ground.pos(ev[1] + 0.5, ev[2] + 0.5), -6.0)
				hud.minimap.tree_cut(ev[1], ev[2])
				effects.dust(Ground.pos(ev[1] + 0.5, ev[2] + 0.5, 0.6), 4, 0.8, Color(0.35, 0.6, 0.3, 0.9))
			"field_full":
				if world.e_owner[ev[1]] == LOCAL:
					var bn := Defs.building_name(world.e_type[ev[2]], world.players[LOCAL].faction)
					_hint_once("field_full", "That %s's fields are full (%d farmers) - build another" % [bn, SimWorld.FIELD_CAP])
			"gate":
				var gp := Ground.pos(world.e_x[ev[1]] / 1000.0, world.e_y[ev[1]] / 1000.0)
				AudioManager.play("thud", gp, -2.0)
				effects.dust(gp, 4, 0.8)
			"built":
				var b: int = ev[1]
				effects.dust(Ground.pos(world.e_x[b] / 1000.0, world.e_y[b] / 1000.0), 6, 1.5)
				if world.e_owner[b] == LOCAL:
					AudioManager.play("complete")
					hud.toast("%s completed" % Defs.building_name(world.e_type[b], world.players[LOCAL].faction))
			"ship":
				if ev[1] == LOCAL:
					var hall := world._first_hall(LOCAL)
					if hall >= 0:
						effects.sparkle(Ground.pos(world.e_x[hall] / 1000.0, world.e_y[hall] / 1000.0, 1.0))
					hud.toast("Shipment arrived: %s" % Defs.CARDS[ev[2]]["name"])
					AudioManager.play("ship")
					AudioManager.buzz(30)
			"age":
				if ev[1] == LOCAL:
					var hall := world._first_hall(LOCAL)
					if hall >= 0:
						effects.sparkle(Ground.pos(world.e_x[hall] / 1000.0, world.e_y[hall] / 1000.0, 1.5))
					hud.age_banner("%s Age" % Defs.AGE_NAMES[ev[2]], AGE_UNLOCKS[clampi(ev[2], 0, 3)])
					AudioManager.play("age")
					AudioManager.buzz(40)
				else:
					hud.toast("The enemy has reached the %s Age" % Defs.AGE_NAMES[ev[2]])
			"game_over":
				_on_game_over(ev[1])
			"treasure":
				var tid: int = ev[3]
				var tp := Ground.pos(world.e_x[tid] / 1000.0, world.e_y[tid] / 1000.0, 0.6)
				if ev[1] == LOCAL:
					effects.sparkle(tp)
					var tr: Dictionary = Defs.TREASURES[ev[2]]
					hud.toast("Treasure claimed: %s (%s)" % [tr["name"], tr["desc"]], 3.2)
					AudioManager.play("treasure")
			"ko":
				if world.e_owner[ev[1]] == LOCAL:
					hud.toast("Your Pathfinder is down! Bring a unit close to revive them, or ransom at the Town Hall.", 4.0)
			"revive":
				if world.e_owner[ev[1]] == LOCAL:
					hud.toast("Your Pathfinder is back on their feet")
			"rail":
				hud.toast("The Aether Rail is now a %s" % Defs.RAIL_LEVEL_NAMES[ev[2]], 3.0)
			"rail_pay":
				var b: int = ev[1]
				if world.e_owner[b] == LOCAL:
					effects.sparkle(Ground.pos(world.e_x[b] / 1000.0, world.e_y[b] / 1000.0, 1.0))
					AudioManager.play("coins", Ground.pos(world.e_x[b] / 1000.0, world.e_y[b] / 1000.0), -4.0)


## A Settler shoots at game: tracer or arrow, smoke, the animal jumps.
func _fx_hunt(hunter: int, animal: int) -> void:
	if not fog.is_visible(world.e_x[hunter], world.e_y[hunter]):
		return
	unit_view.on_shot(hunter)
	var a := unit_view.world_pos(hunter, 1.0) + Vector3(0, 0.75, 0)
	var b := structure_view.visual_pos(animal) + Vector3(0, 0.5, 0)
	var bow := world.players[world.e_owner[hunter]].faction == Defs.F_KOSSAR
	effects.tracer(a, b)
	if not bow:
		effects.smoke(a + (b - a).normalized() * 0.4, (b - a).normalized())
	AudioManager.play("whoosh" if bow else "musket", a, -6.0)
	structure_view.startle(b)
	structure_view.calm(animal)
	structure_view.jolt(animal)


## A tool lands: chips, sparks or dust, a sound, and the target reacts.
func _on_work_strike(i: int, job: int, pos: Vector3) -> void:
	if not fog.is_visible(world.e_x[i], world.e_y[i]):
		return
	var tg := world.e_target[i]
	var tp := pos + Vector3(sin(unit_view.yaw_of(i)), 0, cos(unit_view.yaw_of(i))) * 0.45
	match job:
		1:
			if tg < 0:
				map_view.shake_tree(world.e_tx[i], world.e_ty[i])
				tp = Ground.pos(world.e_tx[i] + 0.5, world.e_ty[i] + 0.5)
			effects.chips(tp + Vector3(0, 0.45, 0), Color(0.86, 0.7, 0.45, 1.0), 4)
			AudioManager.play("chop", pos, -10.0, 70)
		2:
			effects.sparks(tp + Vector3(0, 0.3, 0))
			effects.chips(tp + Vector3(0, 0.25, 0), Color(0.6, 0.58, 0.52, 1.0), 3)
			if tg >= 0:
				structure_view.jolt(tg)
			AudioManager.play("steel", pos, -16.0, 90)
		3:
			if tg >= 0:
				structure_view.jolt(tg)
		4:
			effects.chips(tp + Vector3(0, 0.15, 0), Color(0.5, 0.18, 0.14, 1.0), 2, 0.5)
		5:
			effects.dust(tp, 2, 0.4, Color(0.55, 0.42, 0.28, 0.8))
			AudioManager.play("thud", pos, -18.0, 120)
		6:
			effects.dust(tp + Vector3(0, 0.2, 0), 1, 0.4)
			AudioManager.play("hammer", pos, -12.0, 80)


func _fx_shot(a: int, t: int, ranged: bool) -> void:
	if a >= world.entity_count or t >= world.entity_count:
		return
	if world.e_kind[a] == Defs.K_UNIT:
		unit_view.on_shot(a, ranged)
	if not fog.is_visible(world.e_x[a], world.e_y[a]) and not fog.is_visible(world.e_x[t], world.e_y[t]):
		return
	var tp := Ground.pos(world.e_x[t] / 1000.0, world.e_y[t] / 1000.0, 0.5)
	if world.e_kind[t] == Defs.K_UNIT:
		unit_view.on_hit(t)
	if world.e_owner[t] == LOCAL and world.e_owner[a] != LOCAL and world.e_owner[a] < world.players.size() \
			and not _own_offensive(t):
		_alert_t = 4.0
		_last_attack_pos = Ground.pos(world.e_x[t] / 1000.0, world.e_y[t] / 1000.0)
		if world.e_kind[t] == Defs.K_BUILDING:
			_attack_what = Defs.building_name(world.e_type[t], world.players[LOCAL].faction)
		else:
			_attack_what = "Settlers" if Defs.is_villager(world.e_type[t]) else "Your army"
		if world.tick - _last_alert > 300:
			_last_alert = world.tick
			AudioManager.play("alert")
			AudioManager.buzz(60)
			hud.minimap.ping(_last_attack_pos)
	AudioManager.combat(0.025)
	if world.e_kind[a] == Defs.K_BUILDING:
		var bp := Ground.pos(world.e_x[a] / 1000.0, world.e_y[a] / 1000.0, 2.4)
		effects.smoke(bp, (tp - bp).normalized())
		AudioManager.play("musket", bp, -4.0)
		return
	if not ranged:
		if randf() < 0.4:
			effects.dust(tp + Vector3(0, -0.4, 0), 1, 0.5)
		AudioManager.play("steel", tp, -6.0, 70)
		return
	var ap := unit_view.world_pos(a, 1.0)
	var dir := (tp - ap)
	dir.y = 0
	dir = dir.normalized()
	var arty := (int(Defs.UNITS[world.e_type[a]]["tags"]) & Defs.T_ARTILLERY) != 0
	var cav := (int(Defs.UNITS[world.e_type[a]]["tags"]) & Defs.T_CAVALRY) != 0
	var muzzle := ap + dir * (0.9 if arty else 0.45) + Vector3(0, 0.55 if arty else (1.4 if cav else 0.75), 0)
	effects.smoke(muzzle, dir, arty)
	AudioManager.play("cannon" if arty else "musket", muzzle, 0.0 if arty else -3.0, 90 if arty else 45)
	if arty:
		effects.cannonball(muzzle, tp + Vector3(0, -0.4, 0))
	else:
		effects.tracer(muzzle, tp + Vector3(0, 0.1, 0))


# --- Picking ------------------------------------------------------------------

func _pick(pos: Vector2) -> Dictionary:
	var alpha := clampf(_accum / _tick_dt, 0.0, 1.0)
	var best := -1
	var best_d := 30.0 * maxf(1.0, 20.0 / rig.zoom) * (1.45 if rig.portrait else 1.0)
	for i in world.entity_count:
		if world.e_alive[i] == 0 or world.e_kind[i] != Defs.K_UNIT:
			continue
		if world.e_owner[i] != LOCAL and not fog.is_visible(world.e_x[i], world.e_y[i]):
			continue
		var big := world.e_radius[i] > 350
		var wp := unit_view.world_pos(i, alpha) + Vector3(0, 0.8 if big else 0.5, 0)
		var d := rig.cam.unproject_position(wp).distance_to(pos)
		if d < best_d * (1.4 if big else 1.0):
			best_d = d
			best = i
	if best >= 0:
		return {"kind": "unit", "id": best, "point": rig.ground_point(pos)}
	var g := rig.ground_point(pos)
	# Buildings: test the footprint at its ground level and at roof height.
	for h in [0.0, 1.2]:
		for b in world.building_ids:
			if world.e_alive[b] == 0:
				continue
			var gp := _plane_point(pos, structure_view.ground_y(b) + h)
			if world.dist_to(b, int(gp.x * 1000), int(gp.z * 1000)) == 0 \
					and (world.e_owner[b] == LOCAL or fog.is_explored(world.e_x[b], world.e_y[b])):
				return {"kind": "building", "id": b, "point": g}
	var gx := int(g.x * 1000)
	var gz := int(g.z * 1000)
	# Fingers are blunter than cursors: wider reach for touch picks.
	var reach := 1.0 if hud._desktop else 1.8
	for t in world.treasure_ids:
		if world.e_alive[t] == 1 and world.dist_to(t, gx, gz) < int(600 * minf(reach, 1.4)) and fog.is_explored(world.e_x[t], world.e_y[t]):
			return {"kind": "treasure", "id": t, "point": g}
	for n in world.node_ids:
		if world.e_alive[n] == 1 and world.dist_to(n, gx, gz) < int(350 * reach) and fog.is_explored(world.e_x[n], world.e_y[n]):
			return {"kind": "node", "id": n, "point": g}
	for sk in world.socket_ids:
		if world.e_target[sk] == SimWorld.NO_ID and world.dist_to(sk, gx, gz) == 0 and fog.is_explored(world.e_x[sk], world.e_y[sk]):
			return {"kind": "socket", "id": sk, "point": g}
	for h in [0.0, 0.8]:
		var tp := _plane_point(pos, g.y + h)
		var tx := int(floor(tp.x))
		var ty := int(floor(tp.z))
		if world.map.is_tree(tx, ty):
			return {"kind": "tree", "tile": Vector2i(tx, ty), "point": g}
	return {"kind": "ground", "point": g}


func _plane_point(screen: Vector2, h: float) -> Vector3:
	var o := rig.cam.project_ray_origin(screen)
	var d := rig.cam.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return o
	return o + d * ((h - o.y) / d.y)


# --- Selection helpers ----------------------------------------------------------

func _own_units() -> Array[int]:
	var out: Array[int] = []
	for id in selected:
		if world.e_alive[id] == 1 and world.e_kind[id] == Defs.K_UNIT and world.e_owner[id] == LOCAL:
			out.append(id)
	out.sort()
	return out


## True for a soldier of ours already fighting on purpose far from home: an
## attack we sent isn't news.
func _own_offensive(t: int) -> bool:
	if world.e_kind[t] != Defs.K_UNIT or Defs.is_villager(world.e_type[t]):
		return false
	var task := world.e_task[t]
	if task != SimWorld.TK_ATTACK and task != SimWorld.TK_AMOVE:
		return false
	var h := world._first_hall(LOCAL)
	if h == SimWorld.NO_ID:
		return false
	var dx := (world.e_x[t] - world.e_x[h]) / 1000
	var dy := (world.e_y[t] - world.e_y[h]) / 1000
	return dx * dx + dy * dy > 30 * 30


## The Town Hall is gone: show the new one going up, or pick up the
## Settlers and start placing one.
func _rebuild_hall() -> void:
	var f := world._first_hall_any(LOCAL)
	if f != SimWorld.NO_ID:
		_select([f])
		rig.focus_on(Ground.pos(world.e_x[f] / 1000.0, world.e_y[f] / 1000.0))
		return
	var vills := _own_villagers()
	if vills.is_empty():
		hud.toast("No Settlers left to build a Town Hall")
		return
	_select(vills)
	var c := Vector3.ZERO
	for id in vills:
		c += unit_view.world_pos(id, 1.0)
	rig.focus_on(c / vills.size())
	_on_command_button("build", Defs.B_TOWN_HALL)


func _own_villagers() -> Array[int]:
	var out: Array[int] = []
	for id in _own_units():
		if Defs.is_villager(world.e_type[id]):
			out.append(id)
	return out


func _selected_building() -> int:
	for id in selected:
		if world.e_alive[id] == 1 and world.e_kind[id] == Defs.K_BUILDING:
			return id
	return -1


func _select(ids: Array) -> void:
	selected.clear()
	for i in ids:
		selected[i] = true
	placing = -1
	amove_mode = false
	structure_view.hide_ghost()
	hud.show_placement(false)
	_ui_t = 0.0


func _send(cmd: Dictionary) -> void:
	cmd["p"] = LOCAL
	if cmd.has("u") and cmd["t"] in ["move", "attack", "gather", "repair", "build"]:
		unit_view.ack(cmd["u"])
		AudioManager.buzz(12)
	world.queue_command(cmd, world.tick + INPUT_DELAY_TICKS)


func _marker_at(p: Vector3, col: Color, radius: float = 0.5) -> void:
	_marker.position = Ground.pos(p.x, p.z, 0.05)
	_marker.visible = true
	_marker_t = 0.0
	_marker_r = radius
	_marker_mat.albedo_color = col


## The ring around the target: a quick snap-in, two gentle pulses, then fade.
func _update_marker(delta: float) -> void:
	if not _marker.visible:
		return
	_marker_t += delta
	var k := _marker_t / 1.1
	var snap := 1.0 + 0.5 * maxf(0.0, 1.0 - _marker_t / 0.15)
	var pulse := 1.0 + 0.08 * sin(_marker_t * 14.0)
	_marker.scale = Vector3.ONE * (_marker_r / 0.5) * snap * pulse
	_marker_mat.albedo_color.a = 0.95 * clampf((1.0 - k) / 0.35, 0.0, 1.0)
	if k >= 1.0:
		_marker.visible = false


## Shows the ring and the floating action label for a command just given.
func _show_intent(it: Dictionary) -> void:
	if it.is_empty():
		return
	var at: Vector3 = it["at"]
	_marker_at(at, it["col"], it["r"])
	_badge_at = at + Vector3(0, float(it.get("h", 1.0)), 0)
	_badge.show_intent(it["verb"], it["icon"], it["col"])


## Size of the highlight ring for an entity (world units).
func _ring_r(e: int) -> float:
	match world.e_kind[e]:
		Defs.K_BUILDING:
			return float(Defs.BUILDINGS[world.e_type[e]]["size"]) * 0.62
		Defs.K_RESOURCE:
			return float(Defs.NODES[world.e_type[e]]["size"]) * 0.62
	return world.e_radius[e] / 1000.0 + 0.3


## What gathering at a source looks like, as a verb.
func _gather_verb(src: int, node: int = -1, present := true) -> String:
	match src:
		Defs.SRC_BERRY:
			return "Picking berries" if present else "Pick berries"
		Defs.SRC_HUNT:
			var down := node >= 0 and world.e_state[node] >= SimWorld.HUNT_DOWN
			var animal := "game"
			if node >= 0 and world.e_kind[node] == Defs.K_RESOURCE:
				animal = str(Defs.NODES[world.e_type[node]]["name"]).to_lower()
			if down:
				return ("Butchering " if present else "Butcher ") + animal
			return ("Hunting " if present else "Hunt ") + animal
		Defs.SRC_MILL:
			return "Farming" if present else "Farm"
		Defs.SRC_TREE:
			return "Chopping wood" if present else "Chop wood"
		Defs.SRC_MINE:
			return "Mining gold" if present else "Mine gold"
		Defs.SRC_PLANT:
			return "Tending the plantation" if present else "Tend plantation"
	return "Gathering" if present else "Gather"


const SRC_ICON := ["food", "food", "food", "wood", "gold", "gold"]


## Predicts what the current selection will do for a tap at a pick result,
## following the same rules as _issue(). Empty when nothing would happen.
## Returns {verb, icon, col, at, r, h, short}.
func _intent(hit: Dictionary, attack_move: bool = false) -> Dictionary:
	var units := _own_units()
	var kind: String = hit["kind"]
	var p: Vector3 = hit["point"]
	var e: int = hit.get("id", -1)
	var at := p if e < 0 else Ground.pos(world.e_x[e] / 1000.0, world.e_y[e] / 1000.0)
	if kind == "tree":
		var t: Vector2i = hit["tile"]
		at = Ground.pos(t.x + 0.5, t.y + 0.5)
	var r := _ring_r(e) if e >= 0 else 0.5
	var h := 1.0 + r * 0.6
	if units.is_empty():
		var b := _selected_building()
		if b >= 0 and world.e_owner[b] == LOCAL:
			return {"verb": "Rally here", "icon": "flag", "col": C_WORK, "at": at, "r": r, "h": h}
		return {}
	var vills := _own_villagers()
	var bld := _builders()
	match kind:
		"unit", "building":
			if world.is_enemy(LOCAL, world.e_owner[e]):
				return {"verb": "Attack", "icon": "attack", "col": C_ATTACK, "at": at, "r": r, "h": h}
			if kind == "building" and not bld.is_empty() and world.e_owner[e] == LOCAL:
				var bt := world.e_type[e]
				var bname := Defs.building_name(bt, world.players[LOCAL].faction)
				if world.e_state[e] == SimWorld.BS_FOUNDATION:
					return {"verb": "Build " + bname, "icon": "upgrade", "col": C_WORK, "at": at, "r": r, "h": h}
				if world.e_hp[e] < world.e_maxhp[e]:
					return {"verb": "Repair " + bname, "icon": "upgrade", "col": C_WORK, "at": at, "r": r, "h": h}
				if Defs.BUILDINGS[bt].has("src") and not vills.is_empty():
					var src: int = Defs.BUILDINGS[bt]["src"]
					return {"verb": _gather_verb(src, -1, false), "icon": SRC_ICON[src], "col": C_WORK, "at": at, "r": r, "h": h}
				return {}
		"node":
			if not vills.is_empty():
				var src: int = Defs.NODES[world.e_type[e]]["src"]
				return {"verb": _gather_verb(src, e, false), "icon": SRC_ICON[src], "col": C_WORK, "at": at, "r": r, "h": h}
		"tree":
			if not vills.is_empty():
				return {"verb": "Chop wood", "icon": "wood", "col": C_WORK, "at": at, "r": 0.6, "h": 1.9}
		"socket":
			if not bld.is_empty():
				var ks := world.socket_kind(e)
				var sbt := Defs.B_STATION if ks == "rail" else (Defs.B_WELL_TOWER if ks == "well" else Defs.B_LODGE)
				if not world.players[LOCAL].can_afford(Defs.BUILDINGS[sbt]["cost"]):
					return {}
				return {"verb": "Build " + str(Defs.BUILDINGS[sbt]["name"]), "icon": "upgrade", "col": C_WORK, "at": at, "r": r, "h": h}
		"treasure":
			return {"verb": "Claim treasure", "icon": "treasure", "col": C_WORK, "at": at, "r": 0.7, "h": 1.0}
	if attack_move:
		return {"verb": "Attack-move", "icon": "attack", "col": C_ATTACK, "at": p, "r": 0.5, "h": 0.6}
	return {"verb": "Move", "icon": "flag", "col": C_MOVE, "at": p, "r": 0.45, "h": 0.6}


# --- Input --------------------------------------------------------------------

func _builders() -> Array[int]:
	var out: Array[int] = []
	for id in _own_units():
		if Defs.is_villager(world.e_type[id]) or world.e_type[id] == Defs.U_PATHFINDER:
			out.append(id)
	return out


func _on_tap(pos: Vector2, from_mouse: bool) -> void:
	if not running:
		return
	var hit := _pick(pos)
	if placing >= 0:
		_set_place_tile(hit["point"])
		if from_mouse or (placing == Defs.B_WALL and _wall_start.x < 0):
			var again := placing if from_mouse and Input.is_key_pressed(KEY_SHIFT) and placing != Defs.B_WALL else -1
			_confirm_place()
			# Shift: place another of the same.
			if again >= 0 and placing < 0 and world.players[LOCAL].can_afford(Defs.BUILDINGS[again]["cost"]):
				_on_command_button("build", again)
				_set_place_tile(hit["point"])
		return
	if volley_mode:
		volley_mode = false
		_fire_volley(hit["point"])
		return
	if amove_mode and not _own_units().is_empty():
		amove_mode = false
		_issue(hit, true)
		return
	var has_units := not _own_units().is_empty()
	# PC: Shift+click adds or removes a unit, Ctrl+click takes every one of
	# its type on screen.
	if from_mouse and hit["kind"] == "unit" and world.e_owner[hit["id"]] == LOCAL:
		if Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META):
			_on_double_tap(pos)
			return
		if Input.is_key_pressed(KEY_SHIFT):
			var ids: Array = []
			for i in selected:
				if world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == LOCAL:
					ids.append(i)
			if ids.has(hit["id"]):
				ids.erase(hit["id"])
			else:
				ids.append(hit["id"])
			_select(ids)
			return
	match hit["kind"]:
		"unit":
			var id: int = hit["id"]
			if world.e_owner[id] == LOCAL or from_mouse or not has_units:
				_select([id])
			else:
				_issue(hit)
		"building":
			var b: int = hit["id"]
			var own := world.e_owner[b] == LOCAL
			var works := world.e_state[b] == SimWorld.BS_FOUNDATION or Defs.BUILDINGS[world.e_type[b]].has("src")
			if own and works and not _builders().is_empty() and not from_mouse:
				_issue(hit)
			elif not own and world.is_enemy(LOCAL, world.e_owner[b]) and has_units and not from_mouse:
				_issue(hit)
			elif world.e_type[b] == Defs.B_WALL:
				# A wall tap picks the whole stretch between two posts.
				_select(world.wall_segment(b))
			else:
				_select([b])
		"node", "tree", "treasure", "socket":
			if from_mouse or (not has_units and _selected_building() < 0):
				if hit["kind"] == "node" or hit["kind"] == "treasure":
					_select([hit["id"]])
				elif from_mouse:
					_select([])
			else:
				_issue(hit)
		"ground":
			if from_mouse:
				_select([])
			elif has_units and (not GameConfig.tap_ground_moves or _only_busy_settlers()):
				# Tapping open ground just lets go of the selection; busy
				# Settlers keep working. Long-press the ground to move them.
				_clear_selection()
				_hint_once("tapoff", "Selection cleared - long-press the ground to move units there")
			elif has_units or _selected_building() >= 0:
				_issue(hit)


func _on_right_click(pos: Vector2) -> void:
	if not running:
		return
	if placing >= 0:
		_cancel_place()
		return
	var hit := _pick(pos)
	if Input.is_key_pressed(KEY_SHIFT) and hit["kind"] == "ground" and not _own_units().is_empty():
		_queue_waypoint(hit["point"])
		return
	_issue(hit, Input.is_key_pressed(KEY_CTRL) or Input.is_key_pressed(KEY_META))


## Shift+right-click: units already walking add the point to their route;
## idle ones set off now.
func _queue_waypoint(p: Vector3) -> void:
	var now: Array = []
	for u in _own_units():
		var busy := world.e_mv[u] != SimWorld.MV_NONE or _waypoints.has(u)
		if busy:
			if not _waypoints.has(u):
				_waypoints[u] = []
			(_waypoints[u] as Array).append(p)
		else:
			now.append(u)
	if not now.is_empty():
		_send({"t": "move", "u": now, "x": int(p.x * 1000), "y": int(p.z * 1000)})
	_show_intent(_intent({"kind": "ground", "point": p}, false))


## Sends units with queued waypoints on to the next one once they stop.
func _advance_waypoints() -> void:
	if _waypoints.is_empty():
		return
	var go := {} ## point -> units
	for u in _waypoints.keys():
		if world.e_alive[u] == 0 or world.e_hp[u] <= 0:
			_waypoints.erase(u)
			continue
		if world.e_mv[u] != SimWorld.MV_NONE or world.e_task[u] != SimWorld.TK_IDLE:
			continue
		var q: Array = _waypoints[u]
		var p: Vector3 = q.pop_front()
		if q.is_empty():
			_waypoints.erase(u)
		if not go.has(p):
			go[p] = []
		(go[p] as Array).append(u)
	for p: Vector3 in go:
		_send({"t": "move", "u": go[p], "x": int(p.x * 1000), "y": int(p.z * 1000)})


func _on_hover(pos: Vector2) -> void:
	if placing >= 0:
		_set_place_tile(rig.ground_point(pos))
	_hover_pos = pos
	_hover_dirty = true


var _hover_pos := Vector2.ZERO
var _hover_dirty := false
var _hover_cd := 0.0
var _cursor := -1

## PC: the cursor shows what a right-click would do there (attack, work,
## can't build), and a small tag names what's under it.
func _update_hover(delta: float) -> void:
	_hover_cd -= delta
	if not hud.is_desktop() or not running or _hover_cd > 0.0 or not _hover_dirty:
		return
	_hover_cd = 0.08
	_hover_dirty = false
	var shape := Input.CURSOR_ARROW
	var tag := ""
	if not hud.is_over_ui(_hover_pos):
		if placing >= 0:
			if place_tile.x >= 0 and placing != Defs.B_WALL and not world.can_place(LOCAL, placing, place_tile.x, place_tile.y):
				shape = Input.CURSOR_FORBIDDEN
		else:
			var hit := _pick(_hover_pos)
			var e: int = hit.get("id", -1)
			var it := _intent(hit, amove_mode)
			var verb: String = it.get("verb", "")
			if amove_mode or verb.begins_with("Attack"):
				shape = Input.CURSOR_CROSS
			elif verb != "" and verb != "Move" and not verb.begins_with("Rally"):
				shape = Input.CURSOR_POINTING_HAND
			if e >= 0 and (hit["kind"] == "unit" or hit["kind"] == "building"):
				var who := "" if world.e_owner[e] == LOCAL else ("Enemy " if world.e_owner[e] < world.players.size() else "")
				var nm: String = Defs.UNITS[world.e_type[e]]["name"] if hit["kind"] == "unit" \
					else Defs.building_name(world.e_type[e], world.players[mini(world.e_owner[e], world.players.size() - 1)].faction)
				tag = "%s%s  %d/%d" % [who, nm, maxi(world.e_hp[e], 0), world.e_maxhp[e]]
	if shape != _cursor:
		_cursor = shape
		Input.set_default_cursor_shape(shape)
	hud.set_hover_tag(tag, _hover_pos)


## Issues the context command for the current selection at a pick result.
func _issue(hit: Dictionary, attack_move: bool = false) -> void:
	_show_intent(_intent(hit, attack_move))
	var units := _own_units()
	for u in units:
		_waypoints.erase(u)
	var p: Vector3 = hit["point"]
	var kind: String = hit["kind"]
	if units.is_empty():
		var b := _selected_building()
		if b >= 0 and world.e_owner[b] == LOCAL:
			var rp := p
			if kind == "node" or kind == "building":
				var e: int = hit["id"]
				rp = Ground.pos(world.e_x[e] / 1000.0, world.e_y[e] / 1000.0)
			elif kind == "tree":
				var t: Vector2i = hit["tile"]
				rp = Ground.pos(t.x + 0.5, t.y + 0.5)
			_send({"t": "rally", "e": b, "x": int(rp.x * 1000), "y": int(rp.z * 1000)})
		return
	var vills := _own_villagers()
	match kind:
		"unit", "building":
			var e: int = hit["id"]
			if world.is_enemy(LOCAL, world.e_owner[e]):
				_send({"t": "attack", "u": units, "e": e})
				return
			var bld := _builders()
			if kind == "building" and not bld.is_empty() and world.e_owner[e] == LOCAL:
				_send({"t": "repair", "u": bld, "e": e})
				_after_job(bld)
				return
		"node":
			if not vills.is_empty():
				_send({"t": "gather", "u": vills, "e": hit["id"]})
				_move_rest(units, vills, p)
				_after_job(vills)
				return
		"tree":
			if not vills.is_empty():
				var t: Vector2i = hit["tile"]
				_send({"t": "gather", "u": vills, "tx": t.x, "ty": t.y})
				_move_rest(units, vills, p)
				_after_job(vills)
				return
		"socket":
			var sk: int = hit["id"]
			var kind_s := world.socket_kind(sk)
			var bt := Defs.B_STATION if kind_s == "rail" else (Defs.B_WELL_TOWER if kind_s == "well" else Defs.B_LODGE)
			var bld := _builders()
			if not bld.is_empty():
				var d: Dictionary = Defs.BUILDINGS[bt]
				if world.players[LOCAL].can_afford(d["cost"]):
					_send({"t": "build", "u": bld, "b": bt, "tx": world.e_tx[sk], "ty": world.e_ty[sk]})
					hud.toast("Building a %s" % d["name"])
				else:
					hud.toast("A %s needs %s" % [d["name"], Defs.cost_text(d["cost"])])
				return
		"treasure":
			var tr: int = hit["id"]
			p = Ground.pos(world.e_x[tr] / 1000.0, world.e_y[tr] / 1000.0)
			attack_move = true
	_send({"t": "move", "u": units, "x": clampi(int(p.x * 1000), 0, MAP_W * 1000 - 1),
		"y": clampi(int(p.z * 1000), 0, MAP_H * 1000 - 1), "am": 1 if attack_move else 0})


## Moves the non-villagers of a mixed selection.
func _move_rest(units: Array[int], vills: Array[int], p: Vector3) -> void:
	var rest: Array[int] = []
	for u in units:
		if not vills.has(u):
			rest.append(u)
	if not rest.is_empty():
		_send({"t": "move", "u": rest, "x": int(p.x * 1000), "y": int(p.z * 1000)})


func _on_double_tap(pos: Vector2) -> void:
	var hit := _pick(pos)
	if hit["kind"] == "building" and world.e_owner[hit["id"]] == LOCAL:
		var bt := world.e_type[hit["id"]]
		var all: Array = []
		for b in world.building_ids:
			if world.e_alive[b] == 1 and world.e_owner[b] == LOCAL and world.e_type[b] == bt \
					and world.e_state[b] == SimWorld.BS_ACTIVE:
				all.append(b)
		if hit["id"] not in all:
			all.append(hit["id"])
		_select(all)
		if all.size() > 1:
			hud.toast("Selected all %d %s" % [all.size(), Defs.building_name(bt, world.players[LOCAL].faction)])
		return
	if hit["kind"] != "unit":
		return
	var u: int = hit["id"]
	if world.e_owner[u] != LOCAL:
		return
	var rect := get_viewport().get_visible_rect()
	var alpha := clampf(_accum / _tick_dt, 0.0, 1.0)
	var ids: Array = []
	for i in world.entity_count:
		if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == LOCAL \
				and world.e_type[i] == world.e_type[u]:
			if rect.has_point(rig.cam.unproject_position(unit_view.world_pos(i, alpha))):
				ids.append(i)
	_select(ids)


func _on_box(rect: Rect2) -> void:
	var alpha := clampf(_accum / _tick_dt, 0.0, 1.0)
	var ids: Array = []
	var military: Array = []
	for i in world.entity_count:
		if world.e_alive[i] == 0 or world.e_kind[i] != Defs.K_UNIT or world.e_owner[i] != LOCAL:
			continue
		var sp := rig.cam.unproject_position(unit_view.world_pos(i, alpha) + Vector3(0, 0.4, 0))
		if rect.grow(8.0).has_point(sp):
			ids.append(i)
			if not Defs.is_villager(world.e_type[i]):
				military.append(i)
	# PC: Shift+drag adds the box to what's already selected.
	if Input.is_key_pressed(KEY_SHIFT) and hud.is_desktop():
		for i in selected:
			if world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == LOCAL and not ids.has(i):
				ids.append(i)
		_select(ids)
		return
	# Boxing an army with a few villagers in it selects just the army.
	_select(military if military.size() >= 3 and military.size() * 2 >= ids.size() else ids)


# --- HUD actions ----------------------------------------------------------------

func _on_command_button(action: String, arg: int) -> void:
	var pl := world.players[LOCAL]
	match action:
		"demolish":
			var ids: Array = []
			var fnd := true
			for id in selected:
				if world.e_alive[id] == 1 and world.e_kind[id] == Defs.K_BUILDING and world.e_owner[id] == LOCAL:
					ids.append(id)
					fnd = fnd and world.e_state[id] == SimWorld.BS_FOUNDATION
			if ids.is_empty():
				return
			if fnd:
				# A foundation comes down at once, with everything refunded.
				_send({"t": "demolish", "e": ids})
				_clear_selection()
				return
			var what := Defs.building_name(world.e_type[ids[0]], pl.faction)
			hud.show_tip("Demolish %s?" % (what if ids.size() == 1 else "%d buildings" % ids.size()),
				["It comes down for good, and nothing is refunded."], "Demolish", func() -> void:
					_send({"t": "demolish", "e": ids})
					_clear_selection())
			return
		"build":
			var d: Dictionary = Defs.BUILDINGS[arg]
			if not pl.can_afford(d["cost"]):
				hud.toast("Not enough resources for a %s (%s)" % [d["name"], Defs.cost_text(d["cost"])])
				return
			placing = arg
			place_tile = Vector2i(-1, -1)
			_wall_start = Vector2i(-1, -1)
			hud.show_placement(true)
			hud.set_place_text(_w("Tap where to build", "Left-click to place · Shift+click places more · right-click or Esc cancels"))
			if d.has("socket"):
				hud.toast(_w("Tap", "Click") + " a free %s socket" % ("rail" if d["socket"] == "rail" else "native village"))
			var c := rig.ground_point(get_viewport().get_visible_rect().size * 0.5)
			_set_place_tile(c)
		"train":
			# One tap trains the unit's group (Settlers come in threes).
			var b := _selected_building()
			var ud: Dictionary = Defs.UNITS[arg]
			var gn := Defs.batch_size(arg)
			var gcost := [int(ud["cost"][0]) * gn, int(ud["cost"][1]) * gn, int(ud["cost"][2]) * gn]
			var what: String = ud["name"] if gn == 1 else "%d %s" % [gn, _plural(ud["name"], gn)]
			if not pl.can_afford(gcost):
				# Can't pay for the whole group: train the ones we can pay for.
				var one: Array = ud["cost"]
				var can := 0
				while can < gn - 1 and pl.can_afford([int(one[0]) * (can + 1), int(one[1]) * (can + 1), int(one[2]) * (can + 1)]):
					can += 1
				if gn > 1 and can >= 1 and pl.pop + int(ud["pop"]) * can <= pl.pop_cap:
					_send({"t": "train", "e": _shortest_queue(b), "ut": arg, "n": can, "part": 1})
					hud.toast("Training %d %s (a full group needs %s)" % [can, _plural(ud["name"], can), Defs.cost_text(gcost)])
					return
				hud.toast("%s need %s" % [what, Defs.cost_text(gcost)] if gn > 1 else "A %s needs %s" % [what, Defs.cost_text(gcost)])
				return
			if Defs.aether_cost(arg) * gn > pl.aether / Fx.ONE:
				hud.toast("%s need %d Aether - build Well Towers" % [what, Defs.aether_cost(arg) * gn])
				return
			if pl.pop + int(ud["pop"]) * gn > pl.pop_cap:
				hud.toast("Not enough room for %s - build Houses" % what)
			_send({"t": "train", "e": _shortest_queue(b), "ut": arg, "n": gn})
		"cancel":
			_send({"t": "cancel", "e": _selected_building()})
		"cancel_i":
			_send({"t": "cancel", "e": _selected_building(), "i": arg})
		"keep_type":
			var keep: Array = []
			for id in selected:
				if world.e_kind[id] == Defs.K_UNIT and world.e_type[id] == arg:
					keep.append(id)
			if not keep.is_empty():
				_select(keep)
		"formation":
			var nf := (pl.formation + 1) % 3
			_send({"t": "formation", "f": nf})
			var tips := ["Line: muskets in front, pikes behind, cavalry on the wings, guns at the back",
				"Column: a narrow marching column, good for paths through forest",
				"Loose: everyone moves at their own pace, no set places"]
			hud.toast(tips[nf], 3.0)
		"gate":
			var gb := _selected_building()
			if gb >= 0:
				_send({"t": "gate", "e": gb, "on": arg})
				hud.toast("Gate built - only your units can pass" if arg == 1 else "Gate closed into wall")
		"research":
			var t: Dictionary = Defs.TECHS[arg]
			if not pl.can_afford(t["cost"]):
				hud.toast("%s needs %s" % [t["name"], Defs.cost_text(t["cost"])])
				return
			_send({"t": "research", "e": _selected_building(), "k": arg})
			hud.toast("Researching %s" % t["name"])
		"buy", "sell":
			var price := pl.prices[arg]
			if action == "buy" and pl.res[Defs.R_GOLD] < price * Fx.ONE:
				hud.toast("Buying 100 %s costs %d gold" % [Defs.RES_NAMES[arg], price])
				return
			if action == "sell" and pl.res[arg] < 100 * Fx.ONE:
				hud.toast("You need 100 %s to sell" % Defs.RES_NAMES[arg])
				return
			_send({"t": "trade", "r": arg, "buy": 1 if action == "buy" else 0})
			AudioManager.play("coins")
		"bell":
			_send({"t": "bell", "e": _selected_building()})
			hud.toast("Town bell! Settlers take shelter and shoot from the Town Hall")
		"unbell":
			_send({"t": "unbell", "e": _selected_building()})
		"surge":
			if pl.aether < Defs.SURGE_AETHER * Fx.ONE or not pl.can_afford(Defs.SURGE_COST):
				hud.toast("The Surge needs %s and %d Aether" % [Defs.cost_text(Defs.SURGE_COST), Defs.SURGE_AETHER])
				return
			var fac: Dictionary = Defs.FACTIONS[pl.faction]
			hud.show_tip(fac["surge_name"], [
				"Every Settler becomes a %s." % Defs.UNITS[fac["surge_unit"]]["name"],
				"You can't train Settlers afterwards - this is an all-in final push.",
				"Cost: %s + %d Aether" % [Defs.cost_text(Defs.SURGE_COST), Defs.SURGE_AETHER]],
				"Unleash", func() -> void: _send({"t": "surge"}))
		"stance":
			var mil := _own_military()
			if not mil.is_empty():
				var next := (world.e_stance[mil[0]] + 1) % 3
				_send({"t": "stance", "u": mil, "s": next})
				hud.toast("Stance: %s" % Defs.STANCE_NAMES[next])
		"volley":
			if pl.volley_cd > 0:
				hud.toast("Volley ready in %ds" % ceili(pl.volley_cd / 10.0))
				return
			volley_mode = not volley_mode
			amove_mode = false
			if volley_mode:
				hud.toast(_w("Tap", "Click") + " enemies near your Pathfinder to fire")
		"age":
			if pl.aging_left > 0 or pl.age >= Defs.MAX_AGE:
				return
			if not pl.can_afford(Defs.AGE_COST[pl.age + 1]):
				hud.toast("Advancing needs %s" % Defs.cost_text(Defs.AGE_COST[pl.age + 1]))
				return
			hud.show_ministers(pl.age + 1, pl.faction)
		"ransom":
			if not pl.can_afford([0, 0, 200]):
				hud.toast("Ransom costs 200 gold")
				return
			_send({"t": "ransom"})
		"rail_upgrade":
			var next := world.rail_level + 1
			if pl.age < next:
				hud.toast("Needs the %s Age" % Defs.AGE_NAMES[next])
				return
			if not pl.can_afford(Defs.RAIL_UPGRADE_COST[next]):
				hud.toast("Upgrading needs %s" % Defs.cost_text(Defs.RAIL_UPGRADE_COST[next]))
				return
			_send({"t": "rail_upgrade"})
		"stop":
			_send({"t": "stop", "u": _own_units()})
		"amove":
			volley_mode = false
			amove_mode = not amove_mode
			if amove_mode:
				hud.toast(_w("Tap where to attack-move", "Click where to attack-move (Ctrl+right-click does it in one go)"))
	_ui_t = 0.0


## Of the selected buildings of one type, the one with the shortest queue.
func _shortest_queue(b: int) -> int:
	var best := b
	var best_n := 1 << 30
	for id in selected:
		if world.e_kind[id] == Defs.K_BUILDING and world.e_type[id] == world.e_type[b] \
				and world.e_owner[id] == LOCAL and world.e_state[id] == SimWorld.BS_ACTIVE:
			var q: Array = world.queues.get(id, [])
			var n := q.size() * 1000 + (1000 - mini(world.e_prog[id], 999) if not q.is_empty() else 0)
			if n < best_n:
				best_n = n
				best = id
	return best


func _own_military() -> Array[int]:
	var out: Array[int] = []
	for id in _own_units():
		if not Defs.is_villager(world.e_type[id]):
			out.append(id)
	return out


func _fire_volley(p: Vector3) -> void:
	var h := world.players[LOCAL].hero
	if h < 0 or world.e_alive[h] == 0 or world.e_hp[h] <= 0:
		return
	var x := int(p.x * 1000)
	var y := int(p.z * 1000)
	if Fx.length(world.e_x[h] - x, world.e_y[h] - y) > Defs.VOLLEY_RANGE:
		hud.toast("Too far - the Volley reaches %d tiles from your Pathfinder" % (Defs.VOLLEY_RANGE / 1000))
		return
	_send({"t": "volley", "x": x, "y": y})
	_marker_at(p, Color(1.0, 0.5, 0.2))


# --- Long-press, tooltips, control groups -----------------------------------------

func _on_long_press(pos: Vector2) -> void:
	if not running or placing >= 0:
		return
	_long_press_hit(_pick(pos))


func _long_press_hit(hit: Dictionary) -> void:
	if hit["kind"] == "ground" or hit["kind"] == "tree":
		if not _own_military().is_empty() and GameConfig.tap_ground_moves:
			_issue(hit, true)
			hud.toast("Attack-move")
		elif not _own_units().is_empty():
			# Plain move (also how Settlers are sent somewhere on purpose).
			var g: Dictionary = {"kind": "ground", "point": hit["point"]}
			_issue(g)
			hud.toast("Move")
		return
	var id: int = hit.get("id", -1)
	if id < 0:
		return
	# Preview: what the selection would do here, with a button to do it.
	var act: Array = ["", Callable()]
	var it := _intent(hit) if not _own_units().is_empty() else {}
	var who := ""
	if not it.is_empty() and it["verb"] != "Move":
		var n := _own_units().size()
		who = "Tapping it sends your %d selected to: %s" % [n, it["verb"]]
		act = [it["verb"], func() -> void: _issue(hit)]
	match hit["kind"]:
		"unit":
			_unit_tip(world.e_type[id], world.e_owner[id], act)
		"building":
			_building_tip(world.e_type[id], world.e_owner[id], act)
		"node":
			var nd: Dictionary = Defs.NODES[world.e_type[id]]
			var nl: Array = ["%d %s left" % [world.e_prog[id] / Fx.ONE, Defs.RES_NAMES[Defs.SRC_RES[nd["src"]]]]]
			if int(nd["src"]) == Defs.SRC_HUNT:
				nl.append("Settlers shoot it from range, then butcher it.")
			if who != "":
				nl.append(who)
			hud.show_tip(nd["name"], nl, act[0], act[1])
		"treasure":
			hud.show_tip(Defs.TREASURES[world.e_type[id]]["name"], ["Reward: %s" % Defs.TREASURES[world.e_type[id]]["desc"],
				"Defeat its guardians, then walk any unit onto it."], act[0], act[1])
		"socket":
			var k := world.socket_kind(id)
			var lines := {"rail": "Aether Rail socket - a Station here earns gold and Renown from every caravan.",
				"well": "Aether Well - a Well Tower here (Industrial Age) yields Aether for powered units and the Surge.",
				"native": "Native trading post - a Trading Lodge here lets you hire the tribe's warriors and research their lore."}
			hud.show_tip("Socket", [lines[k]])


## Description and stats of a unit type, with the owner's upgrades counted.
func _unit_lines(ut: int, owner: int = LOCAL) -> Array:
	var d: Dictionary = Defs.UNITS[ut]
	var lines: Array = [d["desc"]]
	var atk := "Attack %d" % world.unit_attack(ut, owner, false)
	if int(d["rng"]) > 0:
		atk += " (range %d)" % (int(d["rng"]) / 1000)
	if int(d.get("mdmg", 0)) > 0 and int(d["rng"]) > 0:
		atk += ", melee %d" % world.unit_attack(ut, owner, true)
	lines.append("HP %d   %s   Speed %.1f" % [world.unit_max_hp(ut, owner), atk, int(d["speed"]) / 100.0])
	if int(d.get("rr", 0)) > 0 or int(d.get("mr", 0)) > 0:
		lines.append("Armor: %d%% ranged, %d%% melee" % [d.get("rr", 0), d.get("mr", 0)])
	return lines


func _unit_tip(ut: int, owner: int = LOCAL, act: Array = ["", Callable()]) -> void:
	var d: Dictionary = Defs.UNITS[ut]
	var lines := _unit_lines(ut, owner)
	var cost := "Cost: %s, %d pop" % [Defs.cost_text(d["cost"]), d["pop"]]
	if Defs.aether_cost(ut) > 0:
		cost += ", %d Aether" % Defs.aether_cost(ut)
	lines.append(cost)
	if owner != LOCAL:
		lines.push_front("Enemy" if owner < world.players.size() else "Wild")
	hud.show_tip(d["name"], lines, act[0], act[1])


func _building_tip(bt: int, owner: int = LOCAL, act: Array = ["", Callable()]) -> void:
	var d: Dictionary = Defs.BUILDINGS[bt]
	var fac := world.players[owner].faction if owner < world.players.size() else 0
	var lines: Array = [d["desc"], "HP %d   Cost: %s" % [d["hp"], Defs.cost_text(d["cost"])]]
	if int(d.get("pop", 0)) > 0:
		lines.append("+%d population" % d["pop"])
	if int(d["age"]) > 1 and int(d["age"]) < Defs.AGE_NAMES.size():
		lines.append("Requires the %s Age" % Defs.AGE_NAMES[d["age"]])
	hud.show_tip(Defs.building_name(bt, fac), lines, act[0], act[1])


## PC hover tooltip for a command tile: {title, lines} (empty for none).
## `tile` is the tile's own data (label, key, lock, afford).
func _command_info(action: String, arg: int, tile: Dictionary) -> Dictionary:
	var pl := world.players[LOCAL]
	var title: String = tile.get("label", "")
	var lines: Array = []
	match action:
		"train":
			var ud: Dictionary = Defs.UNITS[arg]
			var n := Defs.batch_size(arg)
			title = ud["name"]
			lines = _unit_lines(arg)
			var c: Array = ud["cost"]
			lines.append("%s: %s · %d pop · %d s" % ["One" if n == 1 else "Group of %d" % n,
				Defs.cost_text([int(c[0]) * n, int(c[1]) * n, int(c[2]) * n]), int(ud["pop"]) * n, Defs.batch_time(arg, n) / 10])
			lines.append("Shift + key or click: a bigger batch · Right-click: auto-repeat")
		"build":
			var bd: Dictionary = Defs.BUILDINGS[arg]
			title = Defs.building_name(arg, pl.faction)
			lines = [bd["desc"], "Cost %s · HP %d · builds in %d s" % [Defs.cost_text(bd["cost"]), bd["hp"], int(bd["time"]) / 10]]
			if int(bd.get("pop", 0)) > 0:
				lines.append("+%d population" % bd["pop"])
		"research":
			var t: Dictionary = Defs.TECHS[arg]
			title = t["name"]
			lines = [t["desc"], "Cost %s · %d s" % [Defs.cost_text(t["cost"]), int(t["time"]) / 10]]
		"age":
			var next := pl.age + 1
			if next <= Defs.MAX_AGE:
				title = "Advance to the %s Age" % Defs.AGE_NAMES[next]
				lines = ["Cost %s · %d s" % [Defs.cost_text(Defs.AGE_COST[next]), Defs.AGE_TIME[next] / 10],
					AGE_UNLOCKS[clampi(next, 0, 3)] + ".", "You'll choose a Minister when it's done."]
		_:
			var tips := {
				"formation": "Line puts muskets in front, pikes behind, cavalry on the wings and guns at the back; the group marches at the pace of its slowest unit. Column is narrow for forest paths. Loose lets everyone move freely.",
				"surge": "Turn every Settler into a powerful Aether soldier. Final-age all-in.",
				"volley": "A ranged blast that damages every enemy in a small area. Long cooldown.",
				"stance": "Aggressive: chase enemies.  Defensive: fight, then return.  Stand Ground: hold position.",
				"bell": "Nearby Settlers shelter in the Town Hall, which shoots harder for each one.",
				"unbell": "Sheltered Settlers come out and go back to work.",
				"amove": "Press, then click the map: your troops walk there and fight anything met on the way. Ctrl+right-click does the same in one go.",
				"stop": "Stop what they're doing.",
			}
			if tips.has(action):
				lines = [tips[action]]
	var lock: String = tile.get("lock", "")
	if lock != "":
		lines.append("Locked: needs %s" % lock)
	elif not bool(tile.get("afford", true)):
		lines.append("Not enough resources yet")
	if title == "" and lines.is_empty():
		return {}
	return {"title": title, "lines": lines, "key": tile.get("key", "")}


func _on_command_long(action: String, arg: int) -> void:
	var pl := world.players[LOCAL]
	match action:
		"drop_type":
			var rest: Array = []
			for id in selected:
				if not (world.e_kind[id] == Defs.K_UNIT and world.e_type[id] == arg):
					rest.append(id)
			_select(rest)
			hud.toast("Dropped the %s" % _plural(Defs.UNITS[arg]["short"], 2))
		"train":
			# Long-press: details plus auto-repeat (keeps a batch in production).
			var ud: Dictionary = Defs.UNITS[arg]
			var n := Defs.batch_size(arg)
			var b := _selected_building()
			var on: bool = int(world.repeat.get(b, -1)) == arg
			var lines: Array = [ud["desc"], "%s: %s, trains in %ds" % ["Trains one at a time" if n == 1 else "Trains %d at a time" % n,
				Defs.cost_text([int(ud["cost"][0]) * n, int(ud["cost"][1]) * n, int(ud["cost"][2]) * n]),
				Defs.batch_time(arg, n) / 10]]
			lines.append("Auto-repeat is ON: this building keeps training them." if on
				else "Auto-repeat keeps this building training them while you can pay.")
			hud.show_tip(ud["name"], lines, "Stop auto-repeat" if on else "Auto-repeat", func() -> void:
				for id in selected:
					if world.e_kind[id] == Defs.K_BUILDING and world.e_type[id] == world.e_type[b]:
						_send({"t": "repeat", "e": id, "ut": -1 if on else arg})
				hud.toast("Auto-repeat off" if on else "Auto-repeat: %s ×%d" % [_plural(ud["name"], n), n]))
		"build":
			_building_tip(arg)
		"research":
			var t: Dictionary = Defs.TECHS[arg]
			hud.show_tip(t["name"], [t["desc"], "Cost: %s   Time %ds" % [Defs.cost_text(t["cost"]), int(t["time"]) / 10],
				"Requires the %s Age" % Defs.AGE_NAMES[t["age"]]])
		"surge", "volley", "stance", "bell", "unbell", "amove", "formation":
			var tips := {
				"formation": "Formation: Line puts muskets in front, pikes behind, cavalry on the wings and guns at the back; the group marches at the pace of its slowest unit. Column is narrow for forest paths. Loose lets everyone move freely.",
				"surge": "Aether Surge: turn every Settler into a powerful Aether soldier. Final-age all-in.",
				"volley": "Pathfinder's Volley: a ranged blast that damages every enemy in a small area. Long cooldown.",
				"stance": "Aggressive: chase enemies.  Defensive: fight, then return.  Stand Ground: hold position.",
				"bell": "Ring the bell: nearby Settlers shelter in the Town Hall, which shoots harder for each one.",
				"unbell": "All clear: sheltered Settlers come out and go back to work.",
				"amove": "Attack-move: walk to a spot, fighting anything met on the way. Tip: long-press the ground."}
			hud.show_tip("Tip", [tips[action]])
		_:
			_on_command_button(action, arg)


func _on_group(g: int) -> void:
	var ids: Array = []
	for id in _groups[g]:
		if world.e_alive[id] == 1 and world.e_owner[id] == LOCAL:
			ids.append(id)
	_groups[g] = ids
	if ids.is_empty():
		if hud.is_desktop():
			hud.toast("Press Ctrl+%d to save your selection as group %d" % [(g + 1) % 10, (g + 1) % 10])
		else:
			hud.toast("Long-press %d to save your selection as group %d" % [g + 1, g + 1])
		return
	_select(ids)
	var now := Time.get_ticks_msec() / 1000.0
	if int(_group_tap[0]) == g and now - float(_group_tap[1]) < 0.45:
		_on_util("focus_sel")
	_group_tap = [g, now]


func _toggle_fullscreen() -> void:
	var fs := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN \
		or DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	GameConfig.window_mode = 0 if fs else 2
	GameConfig.apply_window_mode()
	GameConfig.save_settings()


func _on_group_add(g: int) -> void:
	var n := 0
	for id in selected:
		if world.e_owner[id] == LOCAL and not (_groups[g] as Array).has(id):
			(_groups[g] as Array).append(id)
			n += 1
	hud.toast("Added %d to group %d" % [n, (g + 1) % 10])


func _on_group_assign(g: int) -> void:
	var ids: Array = []
	for id in selected:
		if world.e_owner[id] == LOCAL:
			ids.append(id)
	if ids.is_empty():
		hud.toast("Select units or buildings first")
		return
	_groups[g] = ids
	hud.toast("Group %d saved (%d)" % [(g + 1) % 10, ids.size()])


func _on_minister(idx: int) -> void:
	var hall := _selected_building()
	if hall < 0 or world.e_type[hall] != Defs.B_TOWN_HALL:
		hall = world._first_hall(LOCAL)
	_send({"t": "age", "e": hall, "m": idx})


func _on_util(action: String) -> void:
	if action.begins_with("idle_res_"):
		_idle_to(int(action.trim_prefix("idle_res_")))
		return
	match action:
		"ship":
			var pl := world.players[LOCAL]
			if pl.ship_card != SimWorld.NO_ID:
				hud.toast("A shipment is already on its way")
			elif pl.renown >= pl.ship_cost():
				hud.show_cards(pl)
			else:
				hud.toast("Earn %d more Renown for the next shipment" % ((pl.ship_cost() - pl.renown) / Fx.ONE + 1))
		"menu":
			hud.show_pause_menu(_clock())
		"idle":
			_next_idle()
		"idle_all":
			# Every idle Settler at once (long-press Idle, or Shift+Z).
			var idle := _idle_villagers()
			_select(idle)
			if idle.is_empty():
				hud.toast("No idle Settlers")
			else:
				hud.toast("%d idle Settlers" % idle.size())
				_on_util("focus_sel")
		"army_idle":
			# Only soldiers with nothing to do (long-press Army, or Shift+X).
			var ids: Array = []
			for i in world.entity_count:
				if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == LOCAL \
						and not Defs.is_villager(world.e_type[i]) and world.e_type[i] != Defs.U_PATHFINDER \
						and world.e_task[i] == SimWorld.TK_IDLE:
					ids.append(i)
			_select(ids)
			hud.toast("%d idle soldiers" % ids.size() if not ids.is_empty() else "No idle soldiers")
		"army":
			var ids: Array = []
			for i in world.entity_count:
				if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == LOCAL \
						and not Defs.is_villager(world.e_type[i]) and world.e_type[i] != Defs.U_PATHFINDER:
					ids.append(i)
			_select(ids)
			if ids.is_empty():
				hud.toast("No army yet - build a Barracks")
		"hero":
			var h := world.players[LOCAL].hero
			if h >= 0 and world.e_alive[h] == 1:
				_select([h])
				rig.focus_on(unit_view.world_pos(h, 1.0))
		"home":
			_focus_home()
		"alert_jump":
			if world.hall_time_left(LOCAL) >= 0:
				_rebuild_hall()
			else:
				rig.focus_on(_last_attack_pos)
		"focus_sel":
			if not selected.is_empty():
				var c := Vector3.ZERO
				for id in selected:
					c += unit_view.world_pos(id, 1.0) if world.e_kind[id] == Defs.K_UNIT else Ground.pos(world.e_x[id] / 1000.0, world.e_y[id] / 1000.0)
				rig.focus_on(c / selected.size())
		"deselect":
			_clear_selection()
		"place_ok":
			_confirm_place()
		"place_cancel":
			_cancel_place()


## True if the selection is only Settlers who are busy gathering or building.
func _only_busy_settlers() -> bool:
	var units := _own_units()
	if units.is_empty():
		return false
	for u in units:
		if not Defs.is_villager(world.e_type[u]):
			return false
		var t := world.e_task[u]
		if t != SimWorld.TK_GATHER and t != SimWorld.TK_BUILD:
			return false
	return true


var _hints_shown: Dictionary = {}


func _hint_once(key: String, text: String) -> void:
	if _hints_shown.has(key):
		return
	_hints_shown[key] = true
	hud.toast(text, 3.5)


## After Settlers get a job they let go of the selection, so a stray tap
## can't pull them off it (optional, on by default).
func _after_job(_units: Array) -> void:
	if not GameConfig.deselect_after_job:
		return
	for id in selected:
		if world.e_kind[id] == Defs.K_UNIT and not Defs.is_villager(world.e_type[id]):
			return
	_select([])


## Drops the selection and any pending targeting mode.
func _clear_selection() -> void:
	amove_mode = false
	volley_mode = false
	if placing >= 0:
		_cancel_place()
	_select([])
	hud.hide_tip()


func _next_idle() -> void:
	var idle := _idle_villagers()
	if idle.is_empty():
		hud.toast("No idle Settlers")
		return
	var pick := idle[0]
	for i in idle:
		if i > _idle_cursor:
			pick = i
			break
	_idle_cursor = pick
	_select([pick])
	rig.focus_on(unit_view.world_pos(pick, 1.0))


func _idle_villagers() -> Array[int]:
	var idle: Array[int] = []
	for i in world.entity_count:
		if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == LOCAL \
				and Defs.is_villager(world.e_type[i]) and world.e_task[i] == SimWorld.TK_IDLE:
			idle.append(i)
	return idle


func _focus_home() -> void:
	var hall := world._first_hall(LOCAL)
	if hall >= 0:
		var side := 4.0 if world.e_x[hall] < MAP_W * 500 else -4.0
		rig.focus_on(Ground.pos(world.e_x[hall] / 1000.0 + side, world.e_y[hall] / 1000.0))


func _set_place_tile(p: Vector3) -> void:
	if placing == Defs.B_WALL:
		var t := Vector2i(int(floor(p.x)), int(floor(p.z)))
		place_tile = t
		_wall_tiles = [[t.x, t.y]] if _wall_start.x < 0 else wall_line(_wall_start, t)
		_show_wall_preview()
		return
	var sz: int = Defs.BUILDINGS[placing]["size"]
	place_tile = Vector2i(int(floor(p.x - sz * 0.5 + 0.5)), int(floor(p.z - sz * 0.5 + 0.5)))
	if Defs.BUILDINGS[placing].has("socket"):
		# Socket buildings snap to the nearest free socket.
		var sk := world.nearest_socket(placing, int(p.x), int(p.z), 10)
		if sk >= 0:
			place_tile = Vector2i(world.e_tx[sk], world.e_ty[sk])
	structure_view.show_ghost(placing, place_tile.x, place_tile.y,
		world.can_place(LOCAL, placing, place_tile.x, place_tile.y), LOCAL)


func _confirm_place() -> void:
	if placing < 0 or place_tile.x < 0:
		return
	if placing == Defs.B_WALL:
		if _wall_start.x < 0:
			_wall_start = place_tile
			_wall_tiles = [[place_tile.x, place_tile.y]]
			_show_wall_preview()
			return
		if _wall_tiles.size() < 2:
			hud.toast(_w("Tap", "Click") + " where the wall ends")
			return
		var vills := _own_villagers()
		if vills.is_empty():
			_cancel_place()
			return
		_send({"t": "wall", "u": vills, "tiles": _wall_tiles})
		var last: Array = _wall_tiles[_wall_tiles.size() - 1]
		_show_intent({"verb": "Build wall", "icon": "upgrade", "col": C_WORK,
			"at": Vector3(int(last[0]) + 0.5, 0, int(last[1]) + 0.5), "r": 0.5, "h": 1.6})
		_cancel_place()
		_after_job(vills)
		return
	if not world.can_place(LOCAL, placing, place_tile.x, place_tile.y):
		hud.toast("Can't build there")
		return
	var bld := _builders() if Defs.BUILDINGS[placing].has("socket") else _own_villagers()
	if bld.is_empty():
		_cancel_place()
		return
	_send({"t": "build", "u": bld, "b": placing, "tx": place_tile.x, "ty": place_tile.y})
	var sz: int = Defs.BUILDINGS[placing]["size"]
	_marker_at(Ground.pos(place_tile.x + sz * 0.5, place_tile.y + sz * 0.5), Color(1.0, 0.85, 0.3))
	_cancel_place()
	_after_job(bld)


func _cancel_place() -> void:
	placing = -1
	_wall_start = Vector2i(-1, -1)
	_wall_tiles = []
	structure_view.hide_wall_ghost()
	structure_view.hide_ghost()
	hud.show_placement(false)


## Picture for an upgrade, by what it improves.
static func _tech_icon(td: Dictionary) -> String:
	if td.get("walls", false):
		return "wall"
	if td.has("bstat"):
		return "tower"
	if td.has("gather"):
		var g: Dictionary = td["gather"]
		if g.has(Defs.SRC_TREE):
			return "axe"
		if g.has(Defs.SRC_MINE):
			return "pick"
		if g.has(Defs.SRC_HUNT) or g.has(Defs.SRC_BERRY):
			return "hunt"
		return "farm"
	if td.has("buff"):
		var b: Dictionary = td["buff"]
		var tags := int(b.get("tags", 0))
		if b.has("unit"):
			tags = int(Defs.UNITS[int(b["unit"])]["tags"])
		if tags & Defs.T_VILLAGER:
			return "pop"
		if tags & Defs.T_ARTILLERY:
			return "cannon"
		if tags & Defs.T_CAVALRY:
			return "horse"
		return "musket"
	return "upgrade"


## Tiles of a wall from a to b.
static func wall_line(a: Vector2i, b: Vector2i) -> Array:
	# Straight Bresenham: diagonal runs stay diagonal (pieces join corner to
	# corner, and the sim keeps units from slipping between them).
	var out: Array = []
	var dx := absi(b.x - a.x)
	var dy := -absi(b.y - a.y)
	var sx := 1 if b.x > a.x else -1
	var sy := 1 if b.y > a.y else -1
	var err := dx + dy
	var x := a.x
	var y := a.y
	while true:
		out.append([x, y])
		if (x == b.x and y == b.y) or out.size() >= Defs.WALL_MAX:
			break
		var e2 := 2 * err
		if e2 >= dy:
			err += dy
			x += sx
		if e2 <= dx:
			err += dx
			y += sy
	return out


func _show_wall_preview() -> void:
	var ok: Array = []
	var n := 0
	for t: Array in _wall_tiles:
		var good := world.map.passable(int(t[0]), int(t[1]))
		ok.append(good)
		if good:
			n += 1
	structure_view.show_wall_ghost(_wall_tiles, ok)
	var cost: int = int(Defs.BUILDINGS[Defs.B_WALL]["cost"][1])
	if _wall_start.x < 0:
		hud.set_place_text(_w("Tap", "Click") + " where the wall starts")
	elif _wall_tiles.size() < 2:
		hud.set_place_text(_w("Now tap where it ends", "Now click where it ends"))
	else:
		var short := " (max)" if _wall_tiles.size() >= Defs.WALL_MAX else ""
		hud.set_place_text("Wall: %d pieces%s · %d wood" % [n, short, n * cost])


const AGE_UNLOCKS := ["", "", "Stables, Markets and Colony shipments are open", "Foundries, guns and Citadel shipments are open"]


## The attack pill and the edge arrow pointing at an off-screen fight.
func _update_attack_ui() -> void:
	# Losing the Town Hall outranks every other alert: 60 s to raise a new one.
	var left := world.hall_time_left(LOCAL)
	if left >= 0:
		var f := world._first_hall_any(LOCAL)
		var sub := "Raise a new one: %d s left" % ceili(left / 10.0)
		if f != SimWorld.NO_ID:
			sub = "New one going up: %d s left" % ceili(left / 10.0)
		hud.set_attack(true, "Town Hall lost", sub)
		return
	if _alert_t <= 0.0:
		hud.set_attack(false)
		return
	var n := 0
	var kinds := {}
	var px := int(_last_attack_pos.x * 1000)
	var py := int(_last_attack_pos.z * 1000)
	for i in world.entity_count:
		if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] != LOCAL \
				and world.e_owner[i] < world.players.size() and world.e_hp[i] > 0:
			var dx := (world.e_x[i] - px) / 1000
			var dy := (world.e_y[i] - py) / 1000
			if dx * dx + dy * dy < 144:
				n += 1
				kinds[world.e_type[i]] = int(kinds.get(world.e_type[i], 0)) + 1
	var sub := "Enemies at your base"
	if n > 0:
		var top: int = kinds.keys()[0]
		for t in kinds:
			if kinds[t] > kinds[top]:
				top = t
		sub = "%d %s" % [n, _plural(Defs.UNITS[top]["short"], n) if kinds.size() == 1 else "attackers"]
	var title := ("%s under attack" % _attack_what) if _attack_what != "" else "Under attack"
	var sp := Vector2.INF
	if not rig.cam.is_position_behind(_last_attack_pos):
		sp = rig.cam.unproject_position(_last_attack_pos)
	hud.set_attack(true, title, sub, sp, n)


## Settlers per resource, income per minute, and the breakdown for the
## resource pop-over.
func _update_econ() -> void:
	var pl := world.players[LOCAL]
	var on := [0, 0, 0]
	var by_src := {}
	var idle := 0
	for i in world.entity_count:
		if world.e_alive[i] != 1 or world.e_owner[i] != LOCAL or world.e_kind[i] != Defs.K_UNIT:
			continue
		if not Defs.is_villager(world.e_type[i]):
			continue
		if world.e_task[i] == SimWorld.TK_GATHER:
			var src := world._gather_src(i)
			if src >= 0:
				on[Defs.SRC_RES[src]] += 1
				by_src[src] = int(by_src.get(src, 0)) + 1
		elif world.e_task[i] == SimWorld.TK_IDLE:
			idle += 1
	var rows := [[], [], []]
	var names := {Defs.SRC_BERRY: "Picking berries", Defs.SRC_HUNT: "Hunting", Defs.SRC_MILL: "Farming at Mills",
		Defs.SRC_TREE: "Chopping wood", Defs.SRC_MINE: "Mining gold", Defs.SRC_PLANT: "Tending Plantations"}
	var icons := {Defs.SRC_BERRY: "food", Defs.SRC_HUNT: "hunt", Defs.SRC_MILL: "farm", Defs.SRC_TREE: "axe",
		Defs.SRC_MINE: "pick", Defs.SRC_PLANT: "gold"}
	for src in by_src:
		(rows[Defs.SRC_RES[src]] as Array).append([icons[src], names[src], by_src[src]])
	# Income per minute over the last minute of gathering.
	var now := world.tick / 10.0
	_gathered_hist.append([now, pl.gathered[0], pl.gathered[1], pl.gathered[2]])
	while _gathered_hist.size() > 2 and now - float(_gathered_hist[0][0]) > 60.0:
		_gathered_hist.pop_front()
	var rate := [0, 0, 0]
	var span := now - float(_gathered_hist[0][0])
	if span >= 5.0:
		for r in 3:
			rate[r] = int(float(int(pl.gathered[r]) - int(_gathered_hist[0][r + 1])) / Fx.ONE * 60.0 / span)
	hud.set_econ({"on": on, "rate": rate, "rows": rows, "idle": idle,
		"res": [pl.res[0] / Fx.ONE, pl.res[1] / Fx.ONE, pl.res[2] / Fx.ONE]})


## Sends every idle Settler to the nearest source of a resource.
func _idle_to(r: int) -> void:
	var idle := _idle_villagers()
	if idle.is_empty():
		return
	var cx := 0
	var cy := 0
	for i in idle:
		cx += world.e_x[i] / idle.size()
		cy += world.e_y[i] / idle.size()
	if r == Defs.R_WOOD:
		var t := _nearest_tree(cx / 1000, cy / 1000)
		if t.x >= 0:
			_send({"t": "gather", "u": idle, "tx": t.x, "ty": t.y})
			hud.toast("%d Settlers off to chop wood" % idle.size())
		return
	# Nearest sources first, a few Settlers each so nobody crowds one deer.
	var cands: Array = []
	for i in world.entity_count:
		if world.e_alive[i] != 1:
			continue
		var src := -1
		if world.e_kind[i] == Defs.K_RESOURCE and world.e_prog[i] > 0:
			src = Defs.NODES[world.e_type[i]]["src"]
		elif world.e_kind[i] == Defs.K_BUILDING and world.e_owner[i] == LOCAL and world.e_state[i] == SimWorld.BS_ACTIVE:
			src = Defs.BUILDINGS[world.e_type[i]].get("src", -1)
		if src < 0 or src == Defs.SRC_TREE or Defs.SRC_RES[src] != r:
			continue
		var dx := (world.e_x[i] - cx) / 100
		var dy := (world.e_y[i] - cy) / 100
		var room := 3 if src == Defs.SRC_HUNT else world._spot_count(i) - world.workers_on(i)
		if room > 0:
			cands.append([dx * dx + dy * dy, i, room])
	if cands.is_empty():
		hud.toast("No %s source nearby" % Defs.RES_NAMES[r].to_lower())
		return
	cands.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0] if a[0] != b[0] else a[1] < b[1])
	var left: Array = idle.duplicate()
	var k := 0
	while not left.is_empty() and k < cands.size():
		var n: int = mini(int(cands[k][2]), left.size())
		_send({"t": "gather", "u": left.slice(0, n), "e": cands[k][1]})
		left = left.slice(n)
		k += 1
	if not left.is_empty():
		_send({"t": "gather", "u": left, "e": cands[0][1]})
	hud.toast("%d Settlers off to gather %s" % [idle.size(), Defs.RES_NAMES[r].to_lower()])


func _nearest_tree(x: int, y: int) -> Vector2i:
	for rad in range(1, 40):
		for dy in range(-rad, rad + 1):
			var xs: Array = range(-rad, rad + 1) if absi(dy) == rad else [-rad, rad]
			for dx: int in xs:
				var tx: int = x + dx
				var ty: int = y + dy
				if tx >= 0 and ty >= 0 and tx < world.map.width and ty < world.map.height and world.map.is_tree(tx, ty):
					return Vector2i(tx, ty)
	return Vector2i(-1, -1)


# --- First-match step cards ----------------------------------------------------

## Touch wording, or the mouse wording on PC.
func _w(touch_text: String, pc_text: String) -> String:
	return pc_text if hud != null and hud.is_desktop() else touch_text


const COACH_PC := [
	["Gather food", "Drag a box around your Settlers by the Town Hall, then right-click the elk or a berry bush. Food trains more Settlers."],
	["Build a House", "Select a Settler, press House (Q) and left-click a spot. Each House makes room for 10 more people."],
	["Train Settlers", "Click your Town Hall, then Settler ×3 (Q). More Settlers means a faster economy."],
	["Reach the Colony Age", "Gather 800 food, then advance to the Colony Age on the Town Hall. New buildings and shipments open up."],
	["Raise an army", "Build a Barracks (A on the Settlers' card) and train five soldiers. Hover a unit's tile to see what it beats."],
	["Ship from the Capital", "Gathering earns Renown. When the crate at the top right fills, click it (or press B) and pick a card."],
	["Send your Pathfinder", "Press C for your hero. Clear the guards around a treasure on the map, then walk the Pathfinder onto it."],
	["Guard the Town Hall", "If it falls you have 60 seconds to raise a new one. Ring the Town Bell when raiders come: Settlers shelter inside."],
]

const COACH := [
	["Gather food", "Tap your Settlers by the Town Hall, then tap the elk or a berry bush. Food trains more Settlers."],
	["Build a House", "Select a Settler and tap House in the tray. Each House makes room for 10 more people."],
	["Train Settlers", "Tap your Town Hall, then Settler ×3. More Settlers means a faster economy."],
	["Reach the Colony Age", "Gather 800 food, then tap Colony Age on the Town Hall. New buildings and shipments open up."],
	["Raise an army", "Build a Barracks and train five soldiers. Muskets beat horsemen, skirmishers beat muskets, cavalry ride down skirmishers and guns."],
	["Ship from the Capital", "Gathering earns Renown. When the crate at the top fills, tap it and pick a card - help sails in from home."],
	["Send your Pathfinder", "Tap Pathfinder below. Clear the guards around a treasure on the map, then walk your hero onto it."],
	["Guard the Town Hall", "If it falls you have 60 seconds to raise a new one. Ring the Town Bell when raiders come: Settlers shelter inside."],
]


func _update_coach() -> void:
	var off := GameConfig.coach_done or not running or (_args.has("autostart") and not _args.has("coach"))
	if off:
		if _coach_step >= 0:
			hud.hide_coach()
			_coach_step = -1
		return
	var pl := world.players[LOCAL]
	if _coach_step < 0:
		_coach_step = 0
		_coach_base = {"houses": _count_own(Defs.B_HOUSE), "pop": pl.pop}
		_show_coach()
	var done := false
	match _coach_step:
		0:
			var food := 0
			for i in world.entity_count:
				if world.e_alive[i] == 1 and world.e_owner[i] == LOCAL and world.e_kind[i] == Defs.K_UNIT \
						and world.e_task[i] == SimWorld.TK_GATHER and Defs.is_villager(world.e_type[i]):
					var src := world._gather_src(i)
					if src >= 0 and Defs.SRC_RES[src] == Defs.R_FOOD:
						food += 1
			done = food >= 3
		1:
			done = _count_own(Defs.B_HOUSE) > int(_coach_base["houses"])
		2:
			var hall := world._first_hall(LOCAL)
			done = pl.pop >= int(_coach_base["pop"]) + 3 or (hall >= 0 and not (world.queues.get(hall, []) as Array).is_empty())
		3:
			done = pl.aging_left > 0 or pl.age >= 2
		4:
			done = _military_count() >= 5
		5:
			done = pl.ships_sent >= 1
		6:
			done = pl.treasures >= 1
		7:
			# The last card just needs reading: it goes on its own after a while.
			if not _coach_base.has("t7"):
				_coach_base["t7"] = world.tick
			done = world.tick - int(_coach_base["t7"]) > 250
	if done:
		_coach_advance()


func _military_count() -> int:
	var n := 0
	for i in world.entity_count:
		if world.e_alive[i] == 1 and world.e_owner[i] == LOCAL and world.e_kind[i] == Defs.K_UNIT \
				and not Defs.is_villager(world.e_type[i]) and world.e_type[i] != Defs.U_PATHFINDER:
			n += 1
	return n


func _coach_advance() -> void:
	_coach_step += 1
	if _coach_step >= COACH.size():
		GameConfig.coach_done = true
		GameConfig.save_settings()
		_coach_step = -1
		hud.hide_coach()
		hud.toast("Nicely done. The rest is yours to discover.", 3.0)
		return
	_coach_base["pop"] = world.players[LOCAL].pop
	_show_coach()


func _show_coach() -> void:
	var c: Array = (COACH_PC if hud.is_desktop() else COACH)[_coach_step]
	hud.show_coach(_coach_step, COACH.size(), c[0], c[1])


func _count_own(bt: int) -> int:
	var n := 0
	for i in world.entity_count:
		if world.e_alive[i] == 1 and world.e_owner[i] == LOCAL and world.e_kind[i] == Defs.K_BUILDING and world.e_type[i] == bt:
			n += 1
	return n


## Match time as m:ss.
var _alert_next := {} ## alert kind -> earliest time (s) it may show again
var _demolished := {} ## buildings pulled down by their owner (for the toast)

## Gentle reminders for things that quietly stall a colony: out of houses,
## an idle Town Hall.
func _check_alerts() -> void:
	if not running or world.game_over:
		return
	var pl := world.players[LOCAL]
	var now := Time.get_ticks_msec() / 1000.0
	if pl.pop >= pl.pop_cap and pl.pop_cap < Defs.POP_MAX and now >= float(_alert_next.get("housed", 0.0)):
		_alert_next["housed"] = now + 40.0
		hud.toast("Housed - build a House for more people")
	var hall := world._first_hall(LOCAL)
	if hall >= 0 and world.tick > 600 and (world.queues.get(hall, []) as Array).is_empty() and pl.aging_left == 0 \
			and pl.pop < pl.pop_cap and pl.can_afford_unit(world.villager_type(LOCAL)) \
			and now >= float(_alert_next.get("hall", 0.0)) and _own_villagers_total() < 60:
		_alert_next["hall"] = now + 60.0
		hud.toast("Your Town Hall is idle")


func _own_villagers_total() -> int:
	var n := 0
	for i in world.entity_count:
		if world.e_alive[i] == 1 and world.e_owner[i] == LOCAL and world.e_kind[i] == Defs.K_UNIT and Defs.is_villager(world.e_type[i]):
			n += 1
	return n


func _clock() -> String:
	return "%d:%02d" % [world.tick / 600, (world.tick / 10) % 60]


func _on_game_over(winner: int) -> void:
	if _game_over_shown:
		return
	_game_over_shown = true
	var pl := world.players[LOCAL]
	var enemy := world.players[1 - LOCAL] if world.players.size() > 1 else pl
	var stats := {"time": _clock(), "kills": pl.kills, "losses": pl.losses,
		"gathered": (pl.gathered[0] + pl.gathered[1] + pl.gathered[2]) / Fx.ONE,
		"enemy": Defs.FACTIONS[enemy.faction]["name"]}
	# You against the enemy, line by line.
	var rows: Array = []
	for pp: SimWorld.Player in [pl, enemy]:
		rows.append([
			Defs.AGE_NAMES[pp.age], _thousands_s(pp.gathered[0] / Fx.ONE), _thousands_s(pp.gathered[1] / Fx.ONE),
			_thousands_s(pp.gathered[2] / Fx.ONE), str(pp.kills), str(pp.losses), str(pp.ships_sent),
			str(pp.techs.size()), str(pp.treasures)])
	stats["table"] = {"labels": ["Age reached", "Food gathered", "Wood gathered", "Gold gathered", "Enemies beaten",
		"Units lost", "Shipments", "Upgrades", "Treasures"], "you": rows[0], "them": rows[1]}
	hud.show_game_over(winner == LOCAL, stats)
	SaveGame.delete()
	AudioManager.play("victory" if winner == LOCAL else "defeat")


# --- Selection panel & command card -------------------------------------------

func _task_text(i: int) -> String:
	if world.e_hp[i] <= 0:
		return "Knocked out - waiting for help"
	match world.e_task[i]:
		SimWorld.TK_IDLE:
			return "Idle"
		SimWorld.TK_MOVE:
			return "Moving"
		SimWorld.TK_AMOVE:
			return "Attack-moving"
		SimWorld.TK_ATTACK:
			return "Attacking"
		SimWorld.TK_BUILD:
			var t := world.e_target[i]
			if t >= 0 and world.e_alive[t] == 1:
				var nm := Defs.building_name(world.e_type[t], world.players[world.e_owner[t]].faction)
				return ("Building a %s" if world.e_state[t] == SimWorld.BS_FOUNDATION else "Repairing the %s") % nm
			return "Building"
		SimWorld.TK_GATHER:
			var src := world._gather_src(i)
			return _gather_verb(src, world.e_target[i]) if src >= 0 else "Gathering"
		SimWorld.TK_GARRISON:
			return "Sheltering"
	return ""


## "6 Settlers → Mining gold" lines for a group selection, biggest first.
func _jobs_summary(ids: Array) -> String:
	var tally := {}
	for i in ids:
		var key := "%d|%s" % [world.e_type[i], _task_text(i)]
		tally[key] = int(tally.get(key, 0)) + 1
	var keys := tally.keys()
	keys.sort_custom(func(a: String, b: String) -> bool: return int(tally[a]) > int(tally[b]))
	var lines: PackedStringArray = []
	for k in keys.slice(0, 4):
		var parts: PackedStringArray = (k as String).split("|", true, 1)
		var n := int(tally[k])
		var nm: String = Defs.UNITS[int(parts[0])]["name"]
		lines.append("%d %s → %s" % [n, _plural(nm, n), parts[1]])
	if keys.size() > 4:
		lines.append("…and more")
	return "\n".join(lines)


func _plural(nm: String, n: int) -> String:
	if n == 1:
		return nm
	if nm.ends_with("man"):
		return nm.substr(0, nm.length() - 3) + "men"
	if nm.ends_with("s") or nm.ends_with("x"):
		return nm + "es"
	return nm + "s"


func _afford(cost: Array) -> Array:
	var pl := world.players[LOCAL]
	return [pl.res[0] >= int(cost[0]) * Fx.ONE, pl.res[1] >= int(cost[1]) * Fx.ONE, pl.res[2] >= int(cost[2]) * Fx.ONE]


func _bportrait(b: int) -> String:
	if world.e_type[b] == Defs.B_LODGE and int(world.lodge_tribe.get(b, 0)) == 1:
		return "lodge1"
	return "b%d" % world.e_type[b]


func _refresh_selection_ui() -> void:
	var pl := world.players[LOCAL]
	_advance_waypoints()
	var idle_n := _idle_villagers().size()
	hud.set_idle_count(idle_n)
	if selected.is_empty() and hud.is_desktop():
		var vills := 0
		var soldiers := 0
		for i in world.entity_count:
			if world.e_alive[i] == 1 and world.e_owner[i] == LOCAL and world.e_kind[i] == Defs.K_UNIT and world.e_hp[i] > 0:
				if Defs.is_villager(world.e_type[i]):
					vills += 1
				elif world.e_type[i] != Defs.U_PATHFINDER:
					soldiers += 1
		hud.set_overview("%d Settlers (%d idle) · %d soldiers · %s played\nClick a unit or building, or drag to box-select." % [
			vills, idle_n, soldiers, _clock()])
	var hero := pl.hero
	hud.set_hero_state(hero >= 0 and world.e_alive[hero] == 1 and world.e_hp[hero] <= 0)
	var gc: Array = []
	for g in 3:
		var n := 0
		for id in _groups[g]:
			if world.e_alive[id] == 1:
				n += 1
		gc.append(n)
	hud.set_group_counts(gc)
	var cmds: Array = []
	structure_view.hide_flag()
	if selected.is_empty():
		hud.show_selection({})
		hud.set_commands(cmds)
		return
	var ids: Array = selected.keys()
	ids.sort()
	var first: int = ids[0]
	var kind := world.e_kind[first]
	if kind == Defs.K_UNIT:
		var own := world.e_owner[first] == LOCAL
		if ids.size() == 1:
			var d: Dictionary = Defs.UNITS[world.e_type[first]]
			var info := "%s\n%s" % [_task_text(first), d["desc"]]
			if world.e_owner[first] == Defs.WILD:
				info = "Wild guardian - " + info
			elif not own:
				info = "Enemy - " + info
			hud.show_selection({"title": d["name"], "portrait": "u%d" % world.e_type[first],
				"hp": float(maxi(world.e_hp[first], 0)) / world.e_maxhp[first],
				"hp_text": "%d / %d" % [maxi(world.e_hp[first], 0), world.e_maxhp[first]], "info": info})
		else:
			var counts := {}
			var hp := 0
			var mhp := 0
			for i in ids:
				counts[world.e_type[i]] = int(counts.get(world.e_type[i], 0)) + 1
				hp += maxi(world.e_hp[i], 0)
				mhp += world.e_maxhp[i]
			var groups: Array = []
			var main_type: int = counts.keys()[0]
			for t in counts:
				groups.append(["u%d" % t, counts[t]])
				if counts[t] > counts[main_type]:
					main_type = t
			var gtitle := "%d units" % ids.size()
			if counts.size() == 1:
				gtitle = "%d %s" % [ids.size(), _plural(Defs.UNITS[main_type]["name"], ids.size())]
			var types: Array = []
			if counts.size() > 1 and own:
				var ts: Array = counts.keys()
				ts.sort_custom(func(a: int, b2: int) -> bool: return int(counts[a]) > int(counts[b2]))
				for t in ts.slice(0, 6):
					types.append({"portrait": "u%d" % t, "count": counts[t], "type": t,
						"name": _plural(Defs.UNITS[t]["short"], counts[t])})
			var sdata := {"title": gtitle, "portrait": "u%d" % main_type,
				"hp": float(hp) / maxf(mhp, 1), "hp_text": "%d / %d" % [hp, mhp], "groups": groups.slice(0, 6),
				"info": _jobs_summary(ids)}
			if not types.is_empty():
				sdata["types"] = types
				sdata["status"] = _jobs_summary(ids).split("\n")[0]
			hud.show_selection(sdata)
		if own:
			if not _own_villagers().is_empty():
				var menu: Array[int] = Defs.BUILD_MENU.duplicate()
				if world._first_hall_any(LOCAL) == SimWorld.NO_ID:
					menu.push_front(Defs.B_TOWN_HALL) # lost it: raise a new one
				for bt in menu:
					var bd: Dictionary = Defs.BUILDINGS[bt]
					var age_ok := int(bd["age"]) <= pl.age
					cmds.append({"label": Defs.building_name(bt, pl.faction), "portrait": "b%d" % bt, "cost": bd["cost"],
						"afford": _afford(bd["cost"]), "action": "build", "arg": bt, "enabled": age_ok,
						"lock": "" if age_ok else "Age " + ["", "I", "II", "III"][bd["age"]]})
			elif ids.size() == 1 and world.e_type[first] == Defs.U_PATHFINDER:
				for bt in [Defs.B_LODGE, Defs.B_STATION]:
					var bd: Dictionary = Defs.BUILDINGS[bt]
					cmds.append({"label": bd["name"], "portrait": "b%d" % bt, "cost": bd["cost"],
						"afford": _afford(bd["cost"]), "action": "build", "arg": bt})
			var mil := _own_military()
			if not mil.is_empty():
				cmds.append({"label": "Attack-move", "icon": "attack", "action": "amove", "toggled": amove_mode, "sub": _w("then tap", "then click")})
				cmds.append({"label": "Stance", "icon": "stance", "action": "stance",
					"sub": Defs.STANCE_NAMES[world.e_stance[mil[0]]]})
				cmds.append({"label": "Formation", "icon": "group", "action": "formation",
					"sub": FORMATION_NAMES[world.players[LOCAL].formation]})
			if hero >= 0 and selected.has(hero) and world.e_hp[hero] > 0:
				cmds.append({"label": "Volley", "icon": "volley", "action": "volley", "toggled": volley_mode,
					"enabled": pl.volley_cd == 0, "lock": "" if pl.volley_cd == 0 else "%ds" % ceili(pl.volley_cd / 10.0)})
			cmds.append({"label": "Stop", "icon": "stop", "action": "stop", "sub": ""})
	elif kind == Defs.K_BUILDING:
		var b := first
		var bd: Dictionary = Defs.BUILDINGS[world.e_type[b]]
		var own := world.e_owner[b] == LOCAL
		var info := ""
		var title: String = Defs.building_name(world.e_type[b], world.players[world.e_owner[b]].faction if world.e_owner[b] < world.players.size() else 0)
		if ids.size() > 1:
			title = "%d x %s" % [ids.size(), title]
		var progress := false
		var hp_frac := float(world.e_hp[b]) / world.e_maxhp[b]
		var hp_text := "%d / %d" % [world.e_hp[b], world.e_maxhp[b]]
		if world.e_type[b] == Defs.B_VILLAGE:
			var tribe: Dictionary = Defs.TRIBES[world.village_tribe.get(b, 0)]
			title = tribe["name"]
			info = "Free-folk village. %s\nBuild a Trading Lodge on the socket beside it." % tribe["desc"]
			hp_frac = -1.0
		elif world.e_type[b] == Defs.B_LODGE and world.lodge_tribe.has(b):
			title = "%s Lodge" % Defs.TRIBES[world.lodge_tribe[b]]["name"]
			info = Defs.TRIBES[world.lodge_tribe[b]]["desc"]
		elif world.e_type[b] == Defs.B_STATION:
			info = "%s: +%d gold and +%d Renown per caravan." % [Defs.RAIL_LEVEL_NAMES[world.rail_level],
				Defs.RAIL_GOLD[world.rail_level], Defs.RAIL_RENOWN[world.rail_level]]
		elif world.e_type[b] == Defs.B_WALL:
			var gate := world.e_flags[b] & SimWorld.F_GATE != 0
			var post := world.e_flags[b] & SimWorld.F_POST != 0
			title = "Gate" if gate else ("Wall post" if post else "Wall")
			if ids.size() > 1:
				title += " (%d pieces)" % ids.size()
			var hp := 0
			var mhp := 0
			for id in ids:
				hp += maxi(world.e_hp[id], 0)
				mhp += world.e_maxhp[id]
			hp_frac = float(hp) / maxf(mhp, 1)
			hp_text = "%d / %d" % [hp, mhp]
			info = "Opens for your units only. Make it a wall again to shut it." if gate else \
				("Posts hold the wall together. Select a stretch between two posts to make a gate." if post \
				else "Make this stretch a gate to let your units through.")
		else:
			info = bd["desc"]
		if world.e_state[b] == SimWorld.BS_FOUNDATION:
			var f := float(world.e_prog[b]) / int(bd["time"])
			info = "Under construction"
			hp_frac = f
			hp_text = "%d%%" % int(f * 100)
			progress = true
		else:
			var q: Array = world.queues.get(b, [])
			if not q.is_empty() and int(q[0]) >= Defs.TECH_BASE:
				var td: Dictionary = Defs.TECHS[int(q[0]) - Defs.TECH_BASE]
				info = "Researching %s  %d%%" % [td["name"], world.e_prog[b] * 100 / int(td["time"])]
			elif not q.is_empty():
				var qu := Defs.q_unit(q[0])
				var qn := Defs.q_count(q[0])
				var ud: Dictionary = Defs.UNITS[qu]
				var what: String = ud["name"] if qn == 1 else "%d %s" % [qn, _plural(ud["name"], qn)]
				info = "Training %s  %d%%" % [what, world.e_prog[b] * 100 / Defs.batch_time(qu, qn)]
				if world.e_prog[b] == 0 and pl.pop + int(ud["pop"]) * qn > pl.pop_cap and own:
					info += "  - need Houses!"
				if q.size() > 1:
					info += "  (+%d queued)" % (q.size() - 1)
			if own and world.rally.has(b):
				var rp: Vector2i = world.rally[b]
				structure_view.show_flag(Ground.pos(rp.x / 1000.0, rp.y / 1000.0))
			if own and not world.trains_of(b).is_empty() and q.is_empty():
				info += _w("\nTap the map to set a rally point.", "\nRight-click the map to set a rally point.")
			if world.e_type[b] == Defs.B_TOWN_HALL and world.garrison.has(b) and not (world.garrison[b] as Array).is_empty():
				info += "\n%d Settlers sheltering" % (world.garrison[b] as Array).size()
			if world.e_type[b] == Defs.B_MARKET and own:
				info = "Food %d  Wood %d gold per 100 (sell for 80%%)" % [pl.prices[0], pl.prices[1]]
		if not own and world.e_owner[b] != Defs.GAIA:
			info = "Enemy - " + info
		# One short line for the phone strip; the full text stays in "info".
		var status := info.split("\n")[0]
		if not progress and world.queues.get(b, []).is_empty() and world.e_type[b] != Defs.B_WALL \
				and world.e_type[b] != Defs.B_MARKET and world.e_type[b] != Defs.B_STATION:
			status = "Idle" if own and (not world.trains_of(b).is_empty() or not world.techs_of(b).is_empty()) else ""
			if world.e_type[b] in [Defs.B_MILL, Defs.B_PLANTATION] and own:
				status = "%d / %d farmers" % [world.workers_on(b), SimWorld.FIELD_CAP]
		var qdata: Array = []
		if own and world.e_state[b] == SimWorld.BS_ACTIVE:
			var qq: Array = world.queues.get(b, [])
			for k in mini(qq.size(), 5):
				var e: int = qq[k]
				var ent := {}
				if e >= Defs.TECH_BASE:
					var td2: Dictionary = Defs.TECHS[e - Defs.TECH_BASE]
					ent = {"icon": _tech_icon(td2), "text": "Research"}
					if k == 0:
						var left := (int(td2["time"]) - world.e_prog[b]) / 10
						ent["prog"] = float(world.e_prog[b]) / int(td2["time"])
						ent["text"] = "%d:%02d" % [left / 60, left % 60]
				else:
					var qu2 := Defs.q_unit(e)
					var qn2 := Defs.q_count(e)
					ent = {"portrait": "u%d" % qu2, "text": "×%d" % qn2}
					if k == 0:
						var tt := Defs.batch_time(qu2, qn2)
						var left2 := (tt - world.e_prog[b]) / 10
						ent["prog"] = float(world.e_prog[b]) / tt
						ent["text"] = "×%d · %d:%02d" % [qn2, left2 / 60, left2 % 60]
				qdata.append(ent)
		hud.show_selection({"title": title, "portrait": _bportrait(b), "hp": hp_frac, "hp_text": hp_text,
			"info": info, "progress": progress, "status": status, "queue": qdata})
		if own and world.e_state[b] == SimWorld.BS_ACTIVE:
			var q: Array = world.queues.get(b, [])
			var badge := {}
			# What this building is making right now, for the tiles.
			var cur_unit := -1
			var cur_tech := -1
			var cur_prog := 0.0
			var cur_left := 0
			var queued_techs := {}
			if not q.is_empty():
				var e0: int = q[0]
				if e0 >= Defs.TECH_BASE:
					cur_tech = e0 - Defs.TECH_BASE
					var tt0 := int(Defs.TECHS[cur_tech]["time"])
					cur_prog = float(world.e_prog[b]) / tt0
					cur_left = (tt0 - world.e_prog[b]) / 10
				else:
					cur_unit = Defs.q_unit(e0)
					var bt0 := Defs.batch_time(cur_unit, Defs.q_count(e0))
					cur_prog = float(world.e_prog[b]) / bt0
					cur_left = (bt0 - world.e_prog[b]) / 10
				for e2: int in q:
					if e2 >= Defs.TECH_BASE:
						queued_techs[e2 - Defs.TECH_BASE] = true
			for id in ids:
				for e: int in world.queues.get(id, []):
					if e < Defs.TECH_BASE:
						badge[Defs.q_unit(e)] = int(badge.get(Defs.q_unit(e), 0)) + Defs.q_count(e)
			for ut: int in world.trains_of(b):
				var ud: Dictionary = Defs.UNITS[ut]
				var age_ok := int(ud["age"]) <= pl.age
				var ae := Defs.aether_cost(ut)
				var gn := Defs.batch_size(ut)
				var gcost := [int(ud["cost"][0]) * gn, int(ud["cost"][1]) * gn, int(ud["cost"][2]) * gn]
				cmds.append({"label": ud["short"] if gn == 1 else "%s ×%d" % [ud["short"], gn], "portrait": "u%d" % ut,
					"cost": gcost, "afford": _afford(gcost),
					"action": "train", "arg": ut, "enabled": age_ok, "badge": badge.get(ut, 0),
					"repeat": int(world.repeat.get(b, -1)) == ut,
					"aether": ae * gn, "aether_ok": pl.aether >= ae * gn * Fx.ONE,
					"lock": "" if age_ok else "Age " + ["", "I", "II", "III"][ud["age"]]})
				if ut == cur_unit:
					cmds[-1]["prog"] = cur_prog
					cmds[-1]["busy"] = "Training %d:%02d" % [cur_left / 60, cur_left % 60]
			for k in world.techs_of(b):
				var td: Dictionary = Defs.TECHS[k]
				var age_ok := int(td["age"]) <= pl.age
				cmds.append({"label": td["name"], "icon": _tech_icon(td), "cost": td["cost"], "afford": _afford(td["cost"]),
					"action": "research", "arg": k, "enabled": age_ok,
					"lock": "" if age_ok else "Age " + ["", "I", "II", "III"][td["age"]]})
				if k == cur_tech:
					cmds[-1]["prog"] = cur_prog
					cmds[-1]["busy"] = "Researching %d:%02d" % [cur_left / 60, cur_left % 60]
				elif queued_techs.has(k):
					cmds[-1]["busy"] = "Queued"
			if world.e_type[b] == Defs.B_MARKET:
				for r in 2:
					var nm: String = Defs.RES_NAMES[r]
					cmds.append({"label": "Buy " + nm, "icon": "food" if r == 0 else "wood", "cost": [0, 0, pl.prices[r]],
						"afford": _afford([0, 0, pl.prices[r]]), "action": "buy", "arg": r, "sub": "+100"})
					cmds.append({"label": "Sell " + nm, "icon": "gold", "action": "sell", "arg": r,
						"sub": "+%d gold" % (pl.prices[r] * 80 / 100), "enabled": pl.res[r] >= 100 * Fx.ONE})
			if world.e_type[b] == Defs.B_TOWN_HALL:
				if pl.age < Defs.MAX_AGE:
					var cost: Array = Defs.AGE_COST[pl.age + 1]
					cmds.append({"label": "Age Up", "icon": "age", "cost": cost, "afford": _afford(cost),
						"action": "age", "enabled": pl.aging_left == 0, "lock": "advancing" if pl.aging_left > 0 else ""})
				if hero >= 0 and world.e_alive[hero] == 1 and world.e_hp[hero] <= 0:
					cmds.append({"label": "Ransom Hero", "icon": "ransom", "cost": [0, 0, 200], "afford": _afford([0, 0, 200]),
						"action": "ransom"})
				if world.garrison.has(b) and not (world.garrison[b] as Array).is_empty():
					cmds.append({"label": "All Clear", "icon": "bell", "action": "unbell", "sub": "back to work"})
				elif not pl.surged:
					cmds.append({"label": "Town Bell", "icon": "bell", "action": "bell", "sub": "shelter"})
				if pl.age >= Defs.MAX_AGE and not pl.surged:
					cmds.append({"label": "Aether Surge", "icon": "surge", "cost": Defs.SURGE_COST, "afford": _afford(Defs.SURGE_COST),
						"aether": Defs.SURGE_AETHER, "aether_ok": pl.aether >= Defs.SURGE_AETHER * Fx.ONE, "action": "surge"})
			if world.e_type[b] == Defs.B_WALL and world.wall_seg.has(b):
				var is_gate := world.e_flags[b] & SimWorld.F_GATE != 0
				cmds.append({"label": "Make Wall" if is_gate else "Make Gate", "icon": "wall" if is_gate else "gate",
					"action": "gate", "arg": 0 if is_gate else 1, "sub": "close it up" if is_gate else "let your units through"})
			if world.e_type[b] == Defs.B_STATION and world.rail_level < 3:
				var next := world.rail_level + 1
				var cost: Array = Defs.RAIL_UPGRADE_COST[next]
				cmds.append({"label": Defs.RAIL_LEVEL_NAMES[next], "icon": "rail", "cost": cost, "afford": _afford(cost),
					"action": "rail_upgrade", "enabled": pl.age >= next,
					"lock": "" if pl.age >= next else "Age " + ["", "I", "II", "III"][next]})
			# The queue sits in its own strip now (tap an entry to cancel it).
			for k in 0:
				var e: int = q[k]
				var entry := {"label": "Cancel", "action": "cancel_i", "arg": k, "sub": "in progress" if k == 0 else "queued #%d" % k}
				if e >= Defs.TECH_BASE:
					entry["icon"] = "upgrade"
				else:
					entry["portrait"] = "u%d" % Defs.q_unit(e)
					if Defs.q_count(e) > 1:
						entry["label"] = "Cancel ×%d" % Defs.q_count(e)
				entry["cancel"] = true
				cmds.append(entry)
		# Pull down your own buildings; an unfinished foundation is refunded in full.
		if own and world.e_type[b] != Defs.B_VILLAGE and not (world.e_type[b] == Defs.B_TOWN_HALL and world.e_state[b] == SimWorld.BS_ACTIVE):
			if world.e_state[b] == SimWorld.BS_FOUNDATION:
				cmds.append({"label": "Cancel", "icon": "stop", "action": "demolish", "sub": "full refund"})
			else:
				cmds.append({"label": "Demolish", "icon": "stop", "action": "demolish", "sub": "no refund"})
	elif kind == Defs.K_RESOURCE:
		var nd: Dictionary = Defs.NODES[world.e_type[first]]
		hud.show_selection({"title": nd["name"], "portrait": "n%d" % world.e_type[first],
			"info": "%d %s left" % [world.e_prog[first] / Fx.ONE, Defs.RES_NAMES[Defs.SRC_RES[nd["src"]]]]})
	elif kind == Defs.K_TREASURE:
		var tr: Dictionary = Defs.TREASURES[world.e_type[first]]
		var guards := 0
		for g in world.treasure_guards[first]:
			if world.e_alive[g] == 1:
				guards += 1
		var info := "Reward: %s\n" % tr["desc"]
		info += "Guarded by %d - defeat them, then step onto it." % guards if guards > 0 else "Unguarded - send any unit to claim it!"
		hud.show_selection({"title": tr["name"], "portrait": "t%d" % world.e_type[first], "info": info})
	hud.set_commands(cmds)


# --- Automation (screenshots for CI and docs) ---------------------------------

func _parse_args() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=", true, 1)
		_args[kv[0]] = kv[1] if kv.size() > 1 else "1"


func _apply_scripted_args() -> void:
	if _args.has("grass"):
		GameConfig.grass_full = _args["grass"] != "some" # dev: compare grass levels
		_apply_graphics()
	if _args.has("nohud"):
		hud.visible = false
	if _args.has("warp"):
		var helper := SkirmishAI.new(LOCAL, 4242, SkirmishAI.HARD)
		for _t in int(_args["warp"]):
			helper.think(world)
			if ai != null:
				ai.think(world)
			world.step()
			for ev: Array in world.events:
				if ev[0] == "tree":
					map_view.hide_tree(ev[1], ev[2])
		unit_view.snapshot()
		unit_view.snapshot()
		if _args.has("ai0"):
			ai_self = helper
	elif _args.has("ai0"):
		ai_self = SkirmishAI.new(LOCAL, 4242, SkirmishAI.HARD)
	if _args.has("bench"):
		_start_bench()
	if _args.has("battle"):
		var mx := MAP_W / 2
		var my := MAP_H / 2
		var army := [[Defs.U_FUSILIER, 10], [Defs.U_CHASSEUR, 6], [Defs.U_CUIRASSIER, 4], [Defs.U_FIELD_GUN, 2]]
		for p in 2:
			var sx := mx - 9 if p == 0 else mx + 9
			for k in army.size():
				world.queue_command({"t": "spawn", "p": p, "n": army[k][1], "x": sx + (k - 1) * (2 if p == 0 else -2), "y": my - 3 + k * 2, "ut": army[k][0]}, world.tick)
		world.step()
		for p in 2:
			var ids: Array[int] = []
			for i in world.entity_count:
				if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == p and not Defs.is_villager(world.e_type[i]):
					ids.append(i)
			world.queue_command({"t": "move", "p": p, "u": ids, "x": (mx + (6 if p == 0 else -6)) * 1000, "y": my * 1000, "am": 1}, world.tick)
		unit_view.snapshot()
		rig.focus_on(Vector3(mx, 0, my))
	if _args.has("jobs"):
		# Staged scene: Settlers at every kind of job (for animation checks).
		var vs: Array[int] = []
		for vi in world.entity_count:
			if world.e_alive[vi] == 1 and world.e_kind[vi] == Defs.K_UNIT and world.e_owner[vi] == LOCAL \
					and Defs.is_villager(world.e_type[vi]):
				vs.append(vi)
		var hall := world._first_hall(LOCAL)
		var hx := world.e_x[hall]
		var hy := world.e_y[hall]
		var near := func(kind_type: int) -> int:
			var best := -1
			var bd := 1 << 30
			for n in world.node_ids:
				if world.e_alive[n] == 1 and world.e_type[n] == kind_type:
					var d := world.dist_to(n, hx, hy)
					if d < bd:
						bd = d
						best = n
			return best
		if _args.get("jobs", "") == "farm":
			# A finished Mill and Plantation, three farmers each.
			var mt := Vector2i(world.e_tx[hall] - 7, world.e_ty[hall])
			var pt := Vector2i(world.e_tx[hall] + 6, world.e_ty[hall] + 7)
			for tt: Vector2i in [mt, pt]:
				for yy in range(tt.y - 1, tt.y + 4):
					for xx in range(tt.x - 1, tt.x + 4):
						if world.map.get_tile(xx, yy) == SimMap.T_FOREST:
							world.map.set_tile(xx, yy, SimMap.T_GRASS)
			var mill := world.add_building(LOCAL, Defs.B_MILL, mt.x, mt.y, true)
			var plant := world.add_building(LOCAL, Defs.B_PLANTATION, pt.x, pt.y, true)
			world.queue_command({"t": "gather", "p": LOCAL, "u": vs.slice(0, 3), "e": mill}, world.tick)
			world.queue_command({"t": "gather", "p": LOCAL, "u": vs.slice(3, 6), "e": plant}, world.tick)
		if _args.get("jobs", "") == "army":
			# A mixed army marching in Line formation.
			# Find open ground (26 x 12 tiles) near the Town Hall.
			var hs := Vector2i(-1, -1)
			for r in range(4, 40):
				for dy in range(-r, r + 1, 2):
					for dx in range(-r, r + 1, 2):
						if hs.x >= 0:
							continue
						var ok := true
						for yy in range(12):
							for xx in range(26):
								if ok and not world.map.passable(world.e_tx[hall] + dx + xx, world.e_ty[hall] + dy + yy):
									ok = false
						if ok:
							hs = Vector2i(world.e_tx[hall] + dx + 2, world.e_ty[hall] + dy + 3)
			var arm: Array = []
			var kinds := [Defs.U_FUSILIER, Defs.U_FUSILIER, Defs.U_FUSILIER, Defs.U_FUSILIER, Defs.U_FUSILIER, Defs.U_FUSILIER,
				Defs.U_PIKEGUARD, Defs.U_PIKEGUARD, Defs.U_PIKEGUARD, Defs.U_CUIRASSIER, Defs.U_CUIRASSIER,
				Defs.U_DRAGOON, Defs.U_DRAGOON, Defs.U_FIELD_GUN, Defs.U_FIELD_GUN]
			for k in kinds.size():
				arm.append(world.add_unit(LOCAL, kinds[k], (hs.x + k % 5) * 1000, (hs.y + k / 5) * 1000))
			world.queue_command({"t": "move", "p": LOCAL, "u": arm, "x": (hs.x + 16) * 1000, "y": (hs.y + 4) * 1000}, world.tick)
			vs = []
			for a in arm:
				vs.append(a)
		if _args.get("jobs", "") == "mine":
			# Everyone on the nearest gold mine (work spot check).
			world.queue_command({"t": "gather", "p": LOCAL, "u": vs, "e": near.call(Defs.N_MINE)}, world.tick)
		var cmds := [
			{"t": "gather", "e": near.call(Defs.N_BERRY)},
			{"t": "gather", "e": near.call(Defs.N_DEER)},
			{"t": "gather", "e": near.call(Defs.N_MINE)},
			{"t": "build", "b": Defs.B_HOUSE, "tx": world.e_tx[hall] - 4, "ty": world.e_ty[hall] + 5},
		]
		var mine_mode: bool = _args.get("jobs", "") in ["mine", "farm", "army"]
		for k in (0 if mine_mode else mini(vs.size(), cmds.size())):
			var c: Dictionary = cmds[k]
			c["p"] = LOCAL
			c["u"] = [vs[k]]
			world.queue_command(c, world.tick)
		# The rest go chop the nearest wood.
		for k in range(cmds.size(), 0 if mine_mode else vs.size()):
			var tx := world.e_x[vs[k]] / 1000
			var ty := world.e_y[vs[k]] / 1000
			for r in range(1, 30):
				var found := false
				for dy in range(-r, r + 1):
					for dx in range(-r, r + 1):
						if not found and world.map.is_tree(tx + dx, ty + dy):
							world.queue_command({"t": "gather", "p": LOCAL, "u": [vs[k]], "tx": tx + dx, "ty": ty + dy}, world.tick)
							found = true
				if found:
					break
		world.players[LOCAL].res[1] = 2000 * Fx.ONE
		for _t in int(_args.get("jobticks", "150")):
			world.step()
		unit_view.snapshot()
		unit_view.snapshot()
		if _args.has("focusjob"):
			var fj := vs[clampi(int(_args["focusjob"]), 0, vs.size() - 1)]
			rig.focus_on(Ground.pos(world.e_x[fj] / 1000.0, world.e_y[fj] / 1000.0))
		if _args.has("intentdemo"):
			# Select every Settler and tap the gold mine: shows the badge.
			_select(vs)
			var mine: int = near.call(Defs.N_MINE)
			var mp := Ground.pos(world.e_x[mine] / 1000.0, world.e_y[mine] / 1000.0)
			rig.focus_on(mp)
			if _args["intentdemo"] == "preview":
				_long_press_hit({"kind": "node", "id": mine, "point": mp})
			else:
				_issue({"kind": "node", "id": mine, "point": mp})
	if _args.has("selhall"):
		var h0 := world._first_hall(LOCAL)
		world.players[LOCAL].res = [3000 * Fx.ONE, 3000 * Fx.ONE, 3000 * Fx.ONE]
		_select([h0])
		_focus_home()
		if _args["selhall"] == "drag":
			# Simulate a finger flicking the tile row to the left.
			await get_tree().process_frame
			await get_tree().process_frame
			var r: Rect2 = hud._cmd_clip.get_global_rect()
			var p0 := r.get_center() + Vector2(150, 0)
			hud._drag_begin(p0)
			for k in 8:
				await get_tree().process_frame
				hud._drag_move(p0 - Vector2(30 * (k + 1), 0))
			hud._drag_end()
		if _args["selhall"] == "batch":
			for _k in 3:
				_on_command_button("train", world.villager_type(LOCAL))
			for _k in 40:
				_sim_step()
	if _args.has("wallsdemo"):
		# An L of finished wall with a gate, plus a wall being laid.
		var h1 := world._first_hall(LOCAL)
		var hx := world.e_tx[h1]
		var hy := world.e_ty[h1]
		world.players[LOCAL].res = [3000 * Fx.ONE, 3000 * Fx.ONE, 3000 * Fx.ONE]
		var vl := _own_villagers()
		for i in world.entity_count:
			if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == LOCAL and Defs.is_villager(world.e_type[i]):
				vl.append(i)
		var tiles := wall_line(Vector2i(hx - 12, hy - 3), Vector2i(hx - 3, hy + 6))
		world.queue_command({"t": "wall", "p": LOCAL, "u": [vl[0]], "tiles": tiles}, world.tick)
		world.step()
		tiles = wall_line(Vector2i(hx + 9, hy - 5), Vector2i(hx + 9, hy + 8))
		tiles.append_array(wall_line(Vector2i(hx + 8, hy + 8), Vector2i(hx - 4, hy + 8)))
		world.queue_command({"t": "wall", "p": LOCAL, "u": [vl[0]], "tiles": tiles}, world.tick)
		world.step()
		for k in world.wall_tiles:
			var wb: int = world.wall_tiles[k]
			world.e_state[wb] = SimWorld.BS_ACTIVE
			world.e_hp[wb] = world.e_maxhp[wb]
		var gt: int = world.wall_tiles[world.map.idx(hx + 9, hy + 2)]
		world.queue_command({"t": "gate", "p": LOCAL, "e": gt}, world.tick)
		var dg: int = world.wall_tiles.get(world.map.idx(hx - 10, hy - 1), -1)
		if dg >= 0:
			world.queue_command({"t": "gate", "p": LOCAL, "e": dg}, world.tick)
		if _args["wallsdemo"] == "stone":
			for k in Defs.TECHS.size():
				if Defs.TECHS[k].get("walls", false):
					world.players[LOCAL].techs[k] = true
		world.queue_command({"t": "wall", "p": LOCAL, "u": [vl[1], vl[2]],
			"tiles": wall_line(Vector2i(hx - 5, hy - 6), Vector2i(hx + 3, hy - 9))}, world.tick)
		for _t in 40:
			world.step()
		unit_view.snapshot()
		unit_view.snapshot()
		rig.focus_on(Vector3(hx - 2 if _args["wallsdemo"] != "place" else hx + 4, 0, hy + 2))
		if _args["wallsdemo"] == "place":
			_select([vl[3]])
			_on_command_button("build", Defs.B_WALL)
			_set_place_tile(Vector3(hx - 3, 0, hy + 12))
			_confirm_place()
			_set_place_tile(Vector3(hx + 7, 0, hy + 15))
	if _args.has("sizecheck"):
		GameConfig.size_check = true
	if _args.has("groupspop"):
		hud.open_groups_popup()
	if _args.has("lineup"):
		var hall := world._first_hall(LOCAL)
		var hx := world.e_tx[hall] + 5
		var hy := world.e_ty[hall] + 4
		var k := 0
		for ut in [Defs.U_VILLAGER, Defs.U_FUSILIER, Defs.U_PIKEGUARD, Defs.U_CHASSEUR, Defs.U_CUIRASSIER,
				Defs.U_FIELD_GUN, Defs.U_K_SABER, Defs.U_K_BOWMAN]:
			world.queue_command({"t": "spawn", "p": LOCAL, "n": 1, "x": hx + k, "y": hy + (k % 2), "ut": ut}, world.tick)
			k += 1
		world.step()
		unit_view.snapshot()
		unit_view.snapshot()
		# Face the camera for portraits of the lineup.
		for i in world.entity_count:
			if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT:
				unit_view.face(i, rig.rotation.y + float(_args.get("face", "0")))
		rig.focus_on(Vector3(hx + 3, 0, hy))
	if _args.has("showcase"):
		var hall := world._first_hall(LOCAL)
		var hx := world.e_tx[hall]
		var hy := world.e_ty[hall]
		world.add_building(LOCAL, Defs.B_ARSENAL, hx + 6, hy - 1, true)
		world.add_building(LOCAL, Defs.B_MARKET, hx + 6, hy + 4, true)
		world.add_building(LOCAL, Defs.B_WELL_TOWER, hx + 1, hy + 6, true)
		var k := 0
		for ut in [Defs.U_AETHER_BATTERY, Defs.U_THUNDER_WAGON, Defs.U_IRON_LEGION, Defs.U_STORM_RIDER]:
			world.queue_command({"t": "spawn", "p": LOCAL, "n": 2, "x": hx + 4 + k * 2, "y": hy + 9, "ut": ut}, world.tick)
			k += 1
		world.step()
		unit_view.snapshot()
		unit_view.snapshot()
		rig.focus_on(Vector3(hx + 6, 0, hy + 5))
	if _args.has("town"):
		# Debug: a built-up town in the given Age, two buildings damaged
		# (smoking below half health, burning below a quarter).
		var hall := world._first_hall(LOCAL)
		var hx := world.e_tx[hall]
		var hy := world.e_ty[hall]
		world.players[LOCAL].age = clampi(int(_args["town"]), 1, 3)
		var spots := [[Defs.B_HOUSE, 5, -1], [Defs.B_HOUSE, 5, 2], [Defs.B_BARRACKS, -5, -1], [Defs.B_MILL, -1, 5],
			[Defs.B_STABLE, 3, 5], [Defs.B_MARKET, -5, 3], [Defs.B_OUTPOST, 8, 4]]
		var made: Array[int] = []
		for sp: Array in spots:
			made.append(world.add_building(LOCAL, sp[0], hx + sp[1], hy + sp[2], true))
		if made[2] >= 0:
			world.e_hp[made[2]] = world.e_maxhp[made[2]] * 2 / 5
		if made[1] >= 0:
			world.e_hp[made[1]] = world.e_maxhp[made[1]] / 6
		world.step()
		rig.focus_on(Vector3(hx + 2, 0, hy + 2))
	if _args.has("nohud"):
		hud.visible = false
		hud.set_process(false)
	if _args.has("zoom"):
		rig.set_zoom(float(_args["zoom"]))
	if _args.has("focus"):
		var f := (_args["focus"] as String).split(",")
		rig.focus_on(Ground.pos(float(f[0]), float(f[1])))
	if _args.has("select"):
		var want: String = _args["select"]
		var ids: Array = []
		for i in world.entity_count:
			if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == LOCAL:
				if want == "all" or (want == "army" and not Defs.is_villager(world.e_type[i])) or str(world.e_type[i]) == want:
					ids.append(i)
		if want == "hall":
			ids = [world._first_hall(LOCAL)]
		if want == "deer":
			var h := world._first_hall(LOCAL)
			var best := -1
			var bd := 1 << 40
			for n in world.node_ids:
				if world.e_alive[n] == 1 and Defs.is_hunt(world.e_type[n]) and world.dist_to(n, world.e_x[h], world.e_y[h]) < bd:
					bd = world.dist_to(n, world.e_x[h], world.e_y[h])
					best = n
			ids = [best]
		_select(ids)
	if _args.get("dialog", "") == "bench":
		hud.show_bench_results("Battle: average 49 fps (20.5 ms a frame)\nSlowest 5%: 36 fps   slowest 1%: 28 fps\nScript per frame: units 2.6 ms, buildings 0.8 ms, game 1.5 ms, other 0.4 ms\nDrawn per frame: 314 draw calls, 592k triangles, 640 objects\nSame scene, battle paused:\n  Your settings: 52 fps (19.2 ms)\n  3D resolution 85%: 58 fps (17.2 ms)\n  3D resolution 70%: 60 fps (16.7 ms)\n  Simple shadows: 55 fps (18.2 ms)\n  No shadows: 59 fps (16.9 ms)\n  Smooth edges off: 53 fps (18.9 ms)\n  No grass, weather or wildlife: 56 fps (17.9 ms)\nPixel 10 Pro XL, High graphics, PowerVR D-Series DXT-48-1536 MC1")
	match _args.get("dialog", ""):
		"cards":
			world.players[LOCAL].renown = world.players[LOCAL].ship_cost()
			hud.show_cards(world.players[LOCAL])
		"ministers":
			hud.show_ministers(world.players[LOCAL].age + 1, world.players[LOCAL].faction)
		"menu":
			hud.show_start_menu(GameConfig.faction)
		"newgame":
			hud.show_start_menu(GameConfig.faction, "new")
		"pause":
			hud.show_pause_menu(_clock())
		"controls":
			hud.show_controls()
		"howto":
			hud.show_how_to_play()
		"attack":
			_alert_t = 9999.0
			_attack_what = "Mill"
			var hall := world._first_hall(LOCAL)
			_last_attack_pos = Vector3(world.e_x[hall] / 1000.0 - 30.0, 0, world.e_y[hall] / 1000.0)
		"agebanner":
			hud.age_banner("Colony Age", AGE_UNLOCKS[2])
		"respop":
			_update_econ()
			hud.show_res_popover(0)
		"victory", "defeat":
			hud.show_game_over(_args["dialog"] == "victory", {"time": "24:10", "kills": 86, "losses": 12,
				"gathered": 14820, "enemy": Defs.FACTIONS[1]["name"], "table": {"labels": ["Age reached", "Food gathered",
				"Wood gathered", "Gold gathered", "Enemies beaten", "Units lost", "Shipments", "Upgrades", "Treasures"],
				"you": ["Citadel", "8,240", "4,110", "2,470", "86", "12", "11", "14", "5"],
				"them": ["Colony", "6,020", "3,880", "1,910", "12", "86", "8", "9", "3"]}})
		"settings":
			hud.show_settings(true)
		"updates":
			# Settings scrolled down to the Updates section.
			hud.show_settings(true)
			await get_tree().process_frame
			await get_tree().process_frame
			for sc in hud.find_children("*", "ScrollContainer", true, false):
				(sc as ScrollContainer).scroll_vertical = 100000
		"deck":
			hud.show_deck_builder(GameConfig.faction)
		"tip":
			_unit_tip(Defs.U_FUSILIER)
		"volume":
			hud.toggle_volume_popup.call_deferred()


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
