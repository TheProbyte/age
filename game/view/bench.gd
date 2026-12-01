class_name Bench
extends RefCounted
## Performance test: two full armies meet in the middle of the map, in the
## rain, with the camera over the fight. First the battle is measured as it
## plays at the player's settings (frame times, script time per system, what
## the GPU is asked to draw). Then the battle is frozen and the same scene is
## drawn with one graphics option changed at a time, to show which ones buy
## the most frames on this phone.

const WARMUP := 5.0 ## seconds before measuring (the armies close in)
const BATTLE := 8.0 ## seconds of the live battle measured
const SETTLE := 20 ## frames to let a changed setting take effect
const PHASE_FRAMES := 150 ## frames per graphics option
const PHASES := [
	["Your settings", {}],
	["3D resolution 85%", {"render_scale": 0.85}],
	["3D resolution 70%", {"render_scale": 0.7}],
	["Simple shadows", {"shadows": 1}],
	["No shadows", {"shadows": 0}],
	["Smooth edges off", {"antialias": false}],
	["Some grass and flowers", {"grass_full": false}],
	["No grass and flowers", {"ground_cover": false}],
	["No weather and sky", {"weather": false}],
	["No wildlife", {"wildlife": false}],
	["Your settings, again", {}],
]

var frames: Array[float] = []
var units_ms := 0.0
var structs_ms := 0.0
var sim_ms := 0.0
var other_ms := 0.0
var draws := 0.0
var prims := 0.0
var objects := 0.0
var _n := 0
var _frame := 0
var _clock := 0.0
var done := false
## -1 while the battle runs; then the graphics option being drawn.
var phase := -1
var _phase_frame := 0
var _phase_ms: Array = [] ## per option: frame times (ms)
## Set when the graphics option changes, until the caller applies it.
var config_changed := false


## Spawns two hundred-strong armies near the middle and sends them at each other.
static func setup(world: SimWorld) -> Vector3:
	var mx := world.map.width / 2
	var my := world.map.height / 2
	var armies := [
		[[Defs.U_FUSILIER, 40], [Defs.U_PIKEGUARD, 20], [Defs.U_CHASSEUR, 10], [Defs.U_CUIRASSIER, 15], [Defs.U_DRAGOON, 8], [Defs.U_FIELD_GUN, 7]],
		[[Defs.U_K_MUSKET, 40], [Defs.U_K_BOWMAN, 20], [Defs.U_K_SABER, 20], [Defs.U_K_HORSE_ARCHER, 12], [Defs.U_K_OX_GUN, 8]],
	]
	for p in 2:
		var sx := mx - 12 if p == 0 else mx + 12
		var army: Array = armies[p if world.players[p].faction == p else 1 - p]
		for k in army.size():
			var n: int = army[k][1]
			while n > 0:
				var take := mini(n, 10)
				world.queue_command({"t": "spawn", "p": p, "n": take, "x": sx + (k % 3 - 1) * (3 if p == 0 else -3),
					"y": my - 9 + k * 3 + (n / 10) % 2, "ut": army[k][0]}, world.tick)
				n -= take
	world.step()
	for p in 2:
		var ids: Array[int] = []
		for i in world.entity_count:
			if world.e_alive[i] == 1 and world.e_kind[i] == Defs.K_UNIT and world.e_owner[i] == p and not Defs.is_villager(world.e_type[i]):
				ids.append(i)
		world.queue_command({"t": "move", "p": p, "u": ids, "x": (mx + (8 if p == 0 else -8)) * 1000, "y": my * 1000, "am": 1}, world.tick)
	return Vector3(mx, 0, my)


## True while the graphics options are compared: the battle stands still so
## every option draws the same scene.
func frozen() -> bool:
	return phase >= 0


## The settings to change for the current option (on top of the player's).
func overrides() -> Dictionary:
	return PHASES[phase][1] if phase >= 0 and phase < PHASES.size() else {}


## Call once a frame with the frame's time and the script time spent in each system.
func sample(delta: float, t_sim: float, t_units: float, t_structs: float, t_other: float) -> void:
	_frame += 1
	_clock += delta
	if done or _clock <= WARMUP:
		return
	if phase < 0:
		frames.append(delta * 1000.0)
		sim_ms += t_sim
		units_ms += t_units
		structs_ms += t_structs
		other_ms += t_other
		draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
		prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
		objects += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
		_n += 1
		if _clock >= WARMUP + BATTLE:
			_next_phase()
		return
	_phase_frame += 1
	if _phase_frame > SETTLE:
		(_phase_ms[phase] as Array).append(delta * 1000.0)
	if _phase_frame >= SETTLE + PHASE_FRAMES:
		_next_phase()


func _next_phase() -> void:
	phase += 1
	_phase_frame = 0
	if phase >= PHASES.size():
		done = true
		return
	_phase_ms.append([])
	config_changed = true


func progress() -> float:
	if phase < 0:
		return clampf(_clock / (WARMUP + BATTLE), 0.0, 1.0) * 0.5
	return 0.5 + 0.5 * float(phase) / PHASES.size()


static func _avg(list: Array) -> float:
	var t := 0.0
	for f: float in list:
		t += f
	return t / maxf(list.size(), 1.0)


static func _slowest(list: Array, share: float) -> float:
	var sorted := list.duplicate()
	sorted.sort()
	return sorted[clampi(int(sorted.size() * (1.0 - share)), 0, sorted.size() - 1)]


## The results as a few lines of text.
func report() -> String:
	if _n == 0:
		return "No frames measured."
	var avg := _avg(frames)
	var lines: Array[String] = []
	lines.append("Battle: average %.0f fps (%.1f ms a frame)" % [1000.0 / avg, avg])
	lines.append("Slowest 5%%: %.0f fps   slowest 1%%: %.0f fps" % [1000.0 / _slowest(frames, 0.05), 1000.0 / _slowest(frames, 0.01)])
	lines.append("Script per frame: units %.1f ms, buildings %.1f ms, game %.1f ms, other %.1f ms" % [
		units_ms / _n, structs_ms / _n, sim_ms / _n, other_ms / _n])
	lines.append("Drawn per frame: %d draw calls, %dk triangles, %d objects" % [
		roundi(draws / _n), roundi(prims / _n / 1000.0), roundi(objects / _n)])
	if not _phase_ms.is_empty():
		lines.append("Same scene, battle paused:")
		for k in _phase_ms.size():
			var list: Array = _phase_ms[k]
			if list.is_empty():
				continue
			var a := _avg(list)
			lines.append("  %s: %.0f fps (%.1f ms)" % [PHASES[k][0], 1000.0 / a, a])
	lines.append("%s, %s graphics, %s" % [OS.get_model_name(), ["Low", "Medium", "High"][clampi(GameConfig.quality, 0, 2)],
		RenderingServer.get_video_adapter_name()])
	return "\n".join(lines)
