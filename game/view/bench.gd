class_name Bench
extends RefCounted
## Performance test: two full armies meet in the middle of the map, in the
## rain, with the camera over the fight. Measures frame times, script time
## per system and what the GPU is asked to draw, then reports.

const WARMUP := 240 ## frames before measuring (armies close in, the fight starts)
const FRAMES := 600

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
var done := false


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


## Call once a frame with the frame's time and the script time spent in each system.
func sample(delta: float, t_sim: float, t_units: float, t_structs: float, t_other: float) -> void:
	_frame += 1
	if done or _frame <= WARMUP:
		return
	frames.append(delta * 1000.0)
	sim_ms += t_sim
	units_ms += t_units
	structs_ms += t_structs
	other_ms += t_other
	draws += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)
	prims += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)
	objects += RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME)
	_n += 1
	if _n >= FRAMES:
		done = true


func progress() -> float:
	return clampf(float(_frame) / float(WARMUP + FRAMES), 0.0, 1.0)


## The results as a few lines of text.
func report() -> String:
	if _n == 0:
		return "No frames measured."
	var sorted := frames.duplicate()
	sorted.sort()
	var avg := 0.0
	for f in frames:
		avg += f
	avg /= frames.size()
	var p99: float = sorted[int(sorted.size() * 0.99) - 1]
	var p95: float = sorted[int(sorted.size() * 0.95) - 1]
	var lines: Array[String] = []
	lines.append("Average %.0f fps (%.1f ms a frame)" % [1000.0 / avg, avg])
	lines.append("Slowest 5%%: %.0f fps   slowest 1%%: %.0f fps" % [1000.0 / p95, 1000.0 / p99])
	lines.append("Script per frame: units %.1f ms, buildings %.1f ms, game %.1f ms, other %.1f ms" % [
		units_ms / _n, structs_ms / _n, sim_ms / _n, other_ms / _n])
	lines.append("Drawn per frame: %d draw calls, %dk triangles, %d objects" % [
		roundi(draws / _n), roundi(prims / _n / 1000.0), roundi(objects / _n)])
	lines.append("%s, %s graphics, %s" % [OS.get_model_name(), ["Low", "Medium", "High"][clampi(GameConfig.quality, 0, 2)],
		RenderingServer.get_video_adapter_name()])
	return "\n".join(lines)
