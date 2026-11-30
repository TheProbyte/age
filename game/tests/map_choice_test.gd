extends SceneTree
## Picking a map in New Campaign builds that map:
##   godot --headless --path game -s res://tests/map_choice_test.gd
## Opens the menu on one map type, chooses another, presses Begin and checks
## the rebuilt world.

var _fail := 0


func _init() -> void:
	GameConfig.load_all()
	GameConfig.skip_menu = false
	GameConfig.map_type = MapGen.EXPANSE
	GameConfig.map_seed = 777
	change_scene_to_file.call_deferred("res://main.tscn")
	_run.call_deferred()


func check(cond: bool, label: String) -> void:
	print("  %s %s" % ["ok  " if cond else "FAIL", label])
	if not cond:
		_fail += 1


func _frames(n: int) -> void:
	for _i in n:
		await process_frame


func _run() -> void:
	print("Map choice")
	await _frames(4)
	var m = current_scene
	check(m != null and m.world.map.map_type == MapGen.EXPANSE, "the menu opens over the saved map type")
	check(m.hud.front_end_open(), "the front end is showing")
	var saved_type := GameConfig.map_type
	# Choose Highlands the way the chip does, then begin.
	GameConfig.map_type = MapGen.HIGHLANDS
	m._start(GameConfig.difficulty, GameConfig.faction)
	await _frames(8)
	var m2 = current_scene
	check(m2 != m, "the scene was rebuilt for the new map")
	check(m2 != null and m2.world.map.map_type == MapGen.HIGHLANDS, "the match is on Highlands (%s)" % (MapGen.NAMES[m2.world.map.map_type] if m2 != null and m2.world.map.map_type >= 0 else "legacy"))
	check(m2 != null and not m2.hud.front_end_open(), "the rebuilt match skips the menu")
	check(m2 != null and m2.world.map.level_at(m2.world.map.starts[0].x, m2.world.map.starts[0].y) == 2, "the base stands on its plateau")
	# Starting again with nothing changed keeps the same world.
	m2._start(GameConfig.difficulty, GameConfig.faction)
	await _frames(3)
	check(current_scene == m2 and m2.running, "nothing changed: the match starts at once")
	GameConfig.map_type = saved_type
	GameConfig.skip_menu = false
	print("Map choice: %s" % ("all passed" if _fail == 0 else "%d failed" % _fail))
	quit(1 if _fail > 0 else 0)
