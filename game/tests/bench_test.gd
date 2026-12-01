extends SceneTree
## The in-game performance test runs its battle and shows the results:
##   godot --path game -s res://tests/bench_test.gd   (needs a display)

var _fail := 0


func _init() -> void:
	GameConfig.load_all()
	GameConfig.bench = true
	GameConfig.skip_menu = true
	change_scene_to_file.call_deferred("res://main.tscn")
	_run.call_deferred()


func check(ok: bool, what: String) -> void:
	print(("  ok   " if ok else "  FAIL ") + what)
	if not ok:
		_fail += 1


func _run() -> void:
	print("Performance test")
	for _i in 5:
		await process_frame
	var m = current_scene
	check(m != null and m.bench != null and m.running, "the test battle starts")
	var save_before := SaveGame.exists()
	var waited := 0
	while m.bench != null and waited < 6000:
		await process_frame
		waited += 1
	check(m.bench == null and m.hud.dialog_open(), "the results are shown when it ends")
	check(not GameConfig.bench, "the next match is a normal one")
	check(SaveGame.exists() == save_before, "the test doesn't touch the saved game")
	print("Performance test: " + ("all passed" if _fail == 0 else "%d failed" % _fail))
	quit(1 if _fail > 0 else 0)
