class_name GameConfig
extends RefCounted
## Settings that survive a scene reload (restart / play again).

static var difficulty := SkirmishAI.NORMAL
static var skip_menu := false
static var map_seed := 0
static var faction := 0
static var biome := 0 ## legacy: the land of the old generator (map types now set it)
static var map_type := 0 ## MapGen type chosen in New Campaign
static var map_size := 144
static var resume := false
static var bench := false ## the next match is the performance test
## Match options (New Game): the AI's side (-1 = the other one), its style
## (-1 random, else SkirmishAI.RUSHER / BOOMER / TURTLE), how the match starts
## (0 standard, 1 Quick Frontier) and a Treaty (minutes with no fighting).
static var ai_faction := -1
static var ai_style := -1
static var start_mode := 0
static var treaty_min := 0
## Saved decks per faction (Array of card ids); empty = default deck.
static var decks: Dictionary = {}
## Settings (persisted in user://settings.cfg).
static var quality := 2 ## 0 low, 1 medium, 2 high (a preset for the details below)
## Graphics details (each can be changed on its own; the preset sets them all).
static var render_scale := 1.0 ## 3D resolution: 1.0, 0.85 or 0.7 (the interface stays sharp)
static var shadows := 2 ## 0 off, 1 simple, 2 soft
static var antialias := true
static var ground_cover := true ## grass, flowers and small scenery
static var grass_full := true ## all of it (true) or about half (false)
static var weather := true ## rain, snow and the sun's drift through the day
static var wildlife := true ## rabbits, birds, butterflies and fish
static var fps_cap := 60
static var ui_scale := 1.0
static var left_handed := false
static var sfx := 0.8
static var music := 0.55
static var haptics := true
static var muted := false
static var art_style := "golden"
## Tap on open ground with units selected: true = move them, false = deselect.
static var tap_ground_moves := true
## Settlers let go of the selection after you give them a job.
static var deselect_after_job := true
static var show_fps := false
static var coach_done := false ## first-match step cards dismissed or finished
static var size_check := false ## debug: outline touch targets with their size in mm
## PC display: 0 windowed, 1 borderless (fills the screen), 2 fullscreen.
## Accessibility: blue against amber instead of blue against red; health
## bars over every unit, not just hurt or selected ones; camera pan speed.
static var team_contrast := false
static var bars_always := false
static var pan_speed := 1.0
static var window_mode := 0
static var vsync := true
static var window_rect := Rect2i() ## last windowed size and position (empty = default)
static var _loaded := false

const SETTINGS_PATH := "user://settings.cfg"
const DECKS_PATH := "user://decks.cfg"


static func load_all() -> void:
	if _loaded:
		return
	_loaded = true
	var cfg := ConfigFile.new()
	if cfg.load(SETTINGS_PATH) == OK:
		quality = int(cfg.get_value("video", "quality", quality))
		apply_preset(quality)
		render_scale = float(cfg.get_value("video", "render_scale", render_scale))
		shadows = int(cfg.get_value("video", "shadows", shadows))
		antialias = bool(cfg.get_value("video", "antialias", antialias))
		ground_cover = bool(cfg.get_value("video", "ground_cover", ground_cover))
		grass_full = bool(cfg.get_value("video", "grass_full", grass_full))
		weather = bool(cfg.get_value("video", "weather", weather))
		wildlife = bool(cfg.get_value("video", "wildlife", wildlife))
		fps_cap = int(cfg.get_value("video", "fps", fps_cap))
		ui_scale = float(cfg.get_value("video", "ui_scale", ui_scale))
		left_handed = bool(cfg.get_value("input", "left_handed", left_handed))
		haptics = bool(cfg.get_value("input", "haptics", haptics))
		muted = bool(cfg.get_value("audio", "muted", muted))
		tap_ground_moves = bool(cfg.get_value("input", "tap_ground_moves", tap_ground_moves))
		deselect_after_job = bool(cfg.get_value("input", "deselect_after_job", deselect_after_job))
		show_fps = bool(cfg.get_value("video", "show_fps", show_fps))
		coach_done = bool(cfg.get_value("input", "coach_done", coach_done))
		size_check = bool(cfg.get_value("debug", "size_check", size_check))
		art_style = str(cfg.get_value("video", "art_style", art_style))
		# v0.6: Golden Frontier became the default look.
		if int(cfg.get_value("meta", "version", 1)) < 2:
			art_style = "golden"
		sfx = float(cfg.get_value("audio", "sfx", sfx))
		music = float(cfg.get_value("audio", "music", music))
		faction = int(cfg.get_value("game", "faction", faction))
		biome = int(cfg.get_value("game", "biome", biome))
		map_size = int(cfg.get_value("game", "map_size", map_size))
		map_type = clampi(int(cfg.get_value("game", "map_type", map_type)), 0, MapGen.COUNT - 1)
		ai_faction = clampi(int(cfg.get_value("game", "ai_faction", ai_faction)), -1, 1)
		ai_style = clampi(int(cfg.get_value("game", "ai_style", ai_style)), -1, 2)
		start_mode = clampi(int(cfg.get_value("game", "start_mode", start_mode)), 0, 1)
		treaty_min = clampi(int(cfg.get_value("game", "treaty_min", treaty_min)), 0, 20)
		difficulty = clampi(int(cfg.get_value("game", "difficulty", difficulty)), 0, 2)
		window_mode = clampi(int(cfg.get_value("display", "window_mode", window_mode)), 0, 2)
		team_contrast = bool(cfg.get_value("video", "team_contrast", team_contrast))
		bars_always = bool(cfg.get_value("video", "bars_always", bars_always))
		pan_speed = clampf(float(cfg.get_value("input", "pan_speed", pan_speed)), 0.4, 2.0)
		vsync = bool(cfg.get_value("display", "vsync", vsync))
		window_rect = cfg.get_value("display", "window_rect", window_rect)
	elif OS.has_feature("pc") and not OS.has_feature("mobile"):
		# A first run on PC follows the monitor's refresh rate.
		fps_cap = 0
	var dc := ConfigFile.new()
	if dc.load(DECKS_PATH) == OK:
		for f in 2:
			var d: Array = dc.get_value("decks", str(f), [])
			if d.size() == Defs.DECK_SIZE:
				decks[f] = d


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("video", "quality", quality)
	cfg.set_value("video", "render_scale", render_scale)
	cfg.set_value("video", "shadows", shadows)
	cfg.set_value("video", "antialias", antialias)
	cfg.set_value("video", "ground_cover", ground_cover)
	cfg.set_value("video", "grass_full", grass_full)
	cfg.set_value("video", "weather", weather)
	cfg.set_value("video", "wildlife", wildlife)
	cfg.set_value("video", "fps", fps_cap)
	cfg.set_value("video", "ui_scale", ui_scale)
	cfg.set_value("input", "left_handed", left_handed)
	cfg.set_value("input", "haptics", haptics)
	cfg.set_value("audio", "sfx", sfx)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "muted", muted)
	cfg.set_value("input", "tap_ground_moves", tap_ground_moves)
	cfg.set_value("video", "show_fps", show_fps)
	cfg.set_value("input", "coach_done", coach_done)
	cfg.set_value("debug", "size_check", size_check)
	cfg.set_value("input", "deselect_after_job", deselect_after_job)
	cfg.set_value("video", "art_style", art_style)
	cfg.set_value("meta", "version", 2)
	cfg.set_value("game", "faction", faction)
	cfg.set_value("game", "biome", biome)
	cfg.set_value("game", "map_size", map_size)
	cfg.set_value("game", "map_type", map_type)
	cfg.set_value("game", "ai_faction", ai_faction)
	cfg.set_value("game", "ai_style", ai_style)
	cfg.set_value("game", "start_mode", start_mode)
	cfg.set_value("game", "treaty_min", treaty_min)
	cfg.set_value("game", "difficulty", difficulty)
	cfg.set_value("display", "window_mode", window_mode)
	cfg.set_value("video", "team_contrast", team_contrast)
	cfg.set_value("video", "bars_always", bars_always)
	cfg.set_value("input", "pan_speed", pan_speed)
	cfg.set_value("display", "vsync", vsync)
	cfg.set_value("display", "window_rect", window_rect)
	cfg.save(SETTINGS_PATH)


## PC: puts the window in the chosen mode (and, windowed, back where it was).
static func apply_window_mode() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	match window_mode:
		2:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		1:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, true)
			var sc := DisplayServer.window_get_current_screen()
			DisplayServer.window_set_position(DisplayServer.screen_get_position(sc))
			DisplayServer.window_set_size(DisplayServer.screen_get_size(sc))
		_:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			DisplayServer.window_set_flag(DisplayServer.WINDOW_FLAG_BORDERLESS, false)
			if window_rect.size.x >= 960 and window_rect.size.y >= 600:
				# Only somewhere a screen still shows it.
				for sc in DisplayServer.get_screen_count():
					var r := Rect2i(DisplayServer.screen_get_position(sc), DisplayServer.screen_get_size(sc))
					if r.has_point(window_rect.position + Vector2i(40, 40)):
						DisplayServer.window_set_size(window_rect.size)
						DisplayServer.window_set_position(window_rect.position)
						break
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if vsync else DisplayServer.VSYNC_DISABLED)


## PC: notes the windowed size and position, for next time.
static func remember_window() -> void:
	if DisplayServer.get_name() == "headless" or OS.has_feature("mobile"):
		return
	if window_mode == 0 and DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_WINDOWED:
		window_rect = Rect2i(DisplayServer.window_get_position(), DisplayServer.window_get_size())


## The graphics details, to save and put back (the performance test).
static func graphics() -> Dictionary:
	return {"render_scale": render_scale, "shadows": shadows, "antialias": antialias,
		"ground_cover": ground_cover, "grass_full": grass_full, "weather": weather, "wildlife": wildlife}


## Sets the graphics details given (keys as in graphics()); not saved.
static func set_graphics(d: Dictionary) -> void:
	render_scale = float(d.get("render_scale", render_scale))
	shadows = int(d.get("shadows", shadows))
	antialias = bool(d.get("antialias", antialias))
	ground_cover = bool(d.get("ground_cover", ground_cover))
	grass_full = bool(d.get("grass_full", grass_full))
	weather = bool(d.get("weather", weather))
	wildlife = bool(d.get("wildlife", wildlife))


## Sets every graphics detail from a preset (0 Low, 1 Medium, 2 High).
static func apply_preset(q: int) -> void:
	quality = clampi(q, 0, 2)
	render_scale = [0.7, 0.85, 1.0][quality]
	shadows = quality
	antialias = quality >= 1
	ground_cover = quality >= 1
	grass_full = quality >= 2
	weather = quality >= 1
	wildlife = quality >= 1


static func save_deck(f: int, deck: Array) -> void:
	decks[f] = deck
	var dc := ConfigFile.new()
	dc.load(DECKS_PATH)
	dc.set_value("decks", str(f), deck)
	dc.save(DECKS_PATH)


static func deck_for(f: int) -> Array:
	return decks.get(f, Defs.FACTIONS[f]["deck"])
