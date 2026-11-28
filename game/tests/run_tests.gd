extends SceneTree
## Headless test runner:
##   godot --headless --path game -s res://tests/run_tests.gd
## The exit code is non-zero if any test fails.

var _failures := 0
var _passes := 0


func _init() -> void:
	var t0 := Time.get_ticks_msec()
	_test_fx()
	_test_rng()
	_test_map()
	_test_flow_field()
	_test_movement_arrives()
	_test_determinism()
	_bench()
	print("\n%d passed, %d failed (%d ms)" % [_passes, _failures, Time.get_ticks_msec() - t0])
	quit(1 if _failures > 0 else 0)


func check(cond: bool, label: String) -> void:
	if cond:
		_passes += 1
		print("  ok   ", label)
	else:
		_failures += 1
		printerr("  FAIL ", label)


func _test_fx() -> void:
	print("Fx")
	var ok := true
	for n in [0, 1, 2, 3, 4, 15, 16, 17, 999999, 1000000, 25600000000, 2147483647]:
		var r := Fx.isqrt(n)
		if r * r > n or (r + 1) * (r + 1) <= n:
			ok = false
	check(ok, "isqrt exact floor")
	check(Fx.length(3000, 4000) == 5000, "length 3-4-5")
	check(Fx.hash_mix(0, -1) == Fx.hash_mix(0, 0xFFFFFFFF), "hash masks negatives")


func _test_rng() -> void:
	print("DetRng")
	var a := DetRng.new(42)
	var b := DetRng.new(42)
	var same := true
	var in_range := true
	for _i in 1000:
		var va := a.next_u32()
		if va != b.next_u32():
			same = false
		if va < 0 or va > Fx.M32:
			in_range = false
	check(same, "same seed -> same sequence")
	check(in_range, "values stay in u32 range")
	# Golden value: guards against any platform-dependent change.
	var g := DetRng.new(1)
	check(g.next_u32() == 270369, "golden first value")


func _test_map() -> void:
	print("SimMap")
	var m1 := SimMap.generate(160, 160, 7)
	var m2 := SimMap.generate(160, 160, 7)
	check(m1.terrain == m2.terrain, "same seed -> same map")
	check(m1.passable(m1.starts[0].x, m1.starts[0].y + 4), "start area is clear")
	var blocked := 0
	for v in m1.terrain:
		if v != SimMap.T_GRASS:
			blocked += 1
	var pct := blocked * 100 / (160 * 160)
	check(pct > 10 and pct < 60, "obstacle coverage reasonable (%d%%)" % pct)


func _test_flow_field() -> void:
	print("FlowField")
	var m := SimMap.generate(160, 160, 7)
	var goal := m.starts[1] + Vector2i(0, 5)
	var t0 := Time.get_ticks_usec()
	var f := FlowField.new()
	f.build(m, goal)
	var us := Time.get_ticks_usec() - t0
	print("       build 160x160 in %.1f ms" % (us / 1000.0))
	var from := m.starts[0] + Vector2i(0, 5)
	check(f.dist[m.idx(from.x, from.y)] != FlowField.UNREACHABLE, "start reachable from goal")
	# Follow the field from start to goal.
	var p := from
	var steps := 0
	while p != goal and steps < 1000:
		var d := f.dir_at(p.x, p.y)
		if d == FlowField.DIR_NONE:
			break
		p += Vector2i(FlowField.DX[d], FlowField.DY[d])
		if not m.passable(p.x, p.y):
			break
		steps += 1
	check(p == goal, "following the field reaches the goal (%d steps)" % steps)


func _make_world(seed_value: int) -> SimWorld:
	var m := SimMap.generate(160, 160, seed_value)
	var w := SimWorld.new(m, seed_value * 31 + 1)
	var s0 := m.starts[0]
	var s1 := m.starts[1]
	w.queue_command({"t": "spawn", "p": 0, "n": 150, "x": s0.x, "y": s0.y + 6}, 0)
	w.queue_command({"t": "spawn", "p": 1, "n": 150, "x": s1.x, "y": s1.y + 6}, 0)
	return w


func _test_movement_arrives() -> void:
	print("Movement")
	var w := _make_world(11)
	w.step()
	var ids: Array[int] = []
	for i in w.unit_count:
		if w.u_owner[i] == 0 and ids.size() < 30:
			ids.append(i)
	var goal := w.map.nearest_passable(80, 80)
	var gx := goal.x * Fx.ONE + Fx.HALF
	var gy := goal.y * Fx.ONE + Fx.HALF
	w.queue_command({"t": "move", "p": 0, "u": ids, "x": gx, "y": gy}, w.tick)
	for _t in 900:
		w.step()
	var arrived := 0
	var near := 0
	for id in ids:
		if w.u_state[id] == SimWorld.ST_IDLE:
			arrived += 1
		if Fx.length(w.u_x[id] - gx, w.u_y[id] - gy) < 4500:
			near += 1
	check(arrived == ids.size(), "all 30 units stopped (%d)" % arrived)
	check(near >= 27, "units gathered near the goal (%d/30)" % near)
	var inside_blocked := 0
	for i in w.unit_count:
		if not w.map.passable_milli(w.u_x[i], w.u_y[i]):
			inside_blocked += 1
	check(inside_blocked == 0, "no unit inside blocked terrain")
	check(w.count_owned(1) == 150, "spawned 150 enemy units")


func _run_scenario(seed_value: int, extra_cmd: bool, threads: bool = true) -> int:
	var w := _make_world(seed_value)
	w.use_threads = threads
	var bot0 := DemoBot.new(0, 99)
	var bot1 := DemoBot.new(1, 77)
	for _t in 600:
		bot0.think(w)
		bot1.think(w)
		if extra_cmd and w.tick == 300:
			w.queue_command({"t": "move", "p": 0, "u": [0, 1, 2], "x": 80500, "y": 80500}, w.tick + 1)
		w.step()
	return w.state_hash()


func _test_determinism() -> void:
	print("Determinism")
	var h1 := _run_scenario(5, false)
	var h2 := _run_scenario(5, false)
	print("       hash %08x / %08x" % [h1, h2])
	check(h1 == h2, "identical runs give identical hashes")
	var h3 := _run_scenario(5, true)
	check(h1 != h3, "a different command log changes the hash")
	var h4 := _run_scenario(5, false, false)
	check(h1 == h4, "threaded and single-threaded flow fields match")


func _bench() -> void:
	print("Benchmark")
	var w := _make_world(3)
	var bot0 := DemoBot.new(0, 1)
	var bot1 := DemoBot.new(1, 2)
	var worst := 0
	var total := 0
	var ticks := 300
	for _t in ticks:
		bot0.think(w)
		bot1.think(w)
		# In a real match a tick is 100 ms apart; give the worker threads that
		# time so the benchmark measures the main-thread cost.
		OS.delay_msec(20)
		var t0 := Time.get_ticks_usec()
		w.step()
		var dt := Time.get_ticks_usec() - t0
		total += dt
		worst = maxi(worst, dt)
	print("       300 units: avg %.2f ms/tick, worst %.2f ms, flow builds %d" % [
		total / 1000.0 / ticks, worst / 1000.0, w.last_flow_builds])
	var f := FlowField.new()
	var t1 := Time.get_ticks_usec()
	f.build(w.map, w.map.starts[1] + Vector2i(0, 6))
	print("       one flow field build: %.1f ms" % ((Time.get_ticks_usec() - t1) / 1000.0))
	check(true, "benchmark ran")
