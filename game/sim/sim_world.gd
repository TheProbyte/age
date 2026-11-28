class_name SimWorld
extends RefCounted
## The deterministic simulation. It advances in fixed ticks and only changes
## through commands, so the same seed plus the same command log always gives
## the same state. That's what makes lockstep multiplayer and replays work.

const TICK_RATE := 10
const UNIT_RADIUS := 280
const UNIT_SPEED := 130 ## milli-tiles per tick (1.3 tiles/s)
const MAX_PUSH := 140
const FLOW_CACHE_SIZE := 24

const ST_IDLE := 0
const ST_MOVE := 1

const UNIT_INFANTRY := 0


class MoveOrder:
	var id: int
	var goal_x: int
	var goal_y: int
	var field: FlowField
	var arrive_r: int
	var refs: int


var map: SimMap
var tick: int = 0
var rng: DetRng

# Unit storage as parallel arrays (index = unit id).
var unit_count: int = 0
var u_alive := PackedByteArray()
var u_owner := PackedByteArray()
var u_type := PackedByteArray()
var u_state := PackedByteArray()
var u_x := PackedInt32Array()
var u_y := PackedInt32Array()
var u_order := PackedInt32Array()

var orders: Dictionary = {} ## order id -> MoveOrder
var next_order_id: int = 1
var flow_cache: Dictionary = {} ## goal tile index -> FlowField
var flow_cache_fifo: Array[int] = []
## Fields being built on worker threads: goal tile index -> [FlowField, task id].
var _inflight: Dictionary = {}
## Build flow fields on worker threads as soon as a move is queued. The field
## depends only on terrain and goal, so threading can't change the results.
var use_threads := true

var pending: Dictionary = {} ## tick -> Array[Dictionary]
var _seq: int = 0

# Spatial hash: one cell per tile, stored as linked lists.
var _cell_head := PackedInt32Array()
var _cell_next := PackedInt32Array()
var _nx := PackedInt32Array()
var _ny := PackedInt32Array()

## Stats for the HUD and benchmarks.
var last_flow_builds: int = 0


func _init(p_map: SimMap, seed_value: int) -> void:
	map = p_map
	rng = DetRng.new(seed_value)
	_cell_head.resize(map.width * map.height)


# --- Commands -----------------------------------------------------------------

## Schedules a command for the given tick. Commands are plain Dictionaries so
## they can be serialized and sent over the network as-is.
func queue_command(cmd: Dictionary, at_tick: int) -> void:
	if at_tick < tick:
		at_tick = tick
	if not cmd.has("seq"):
		cmd["seq"] = _seq
		_seq += 1
	if not pending.has(at_tick):
		pending[at_tick] = []
	(pending[at_tick] as Array).append(cmd)
	if cmd.get("t", "") == "move":
		var gt := map.nearest_passable(int(cmd["x"]) / Fx.ONE, int(cmd["y"]) / Fx.ONE)
		if gt.x >= 0:
			prefetch_flow(gt)


func _sort_cmd(a: Dictionary, b: Dictionary) -> bool:
	if a["p"] != b["p"]:
		return a["p"] < b["p"]
	return a["seq"] < b["seq"]


func _apply(cmd: Dictionary) -> void:
	match cmd.get("t", ""):
		"spawn":
			_cmd_spawn(int(cmd["p"]), int(cmd["n"]), int(cmd["x"]), int(cmd["y"]))
		"move":
			_cmd_move(int(cmd["p"]), cmd["u"], int(cmd["x"]), int(cmd["y"]))


func _cmd_spawn(player: int, count: int, tx: int, ty: int) -> void:
	# Lay units out in a square spiral of passable tiles around (tx, ty).
	var placed := 0
	var r := 0
	var spacing := 750
	var cx := tx * Fx.ONE + Fx.HALF
	var cy := ty * Fx.ONE + Fx.HALF
	while placed < count and r < 40:
		for gy in range(-r, r + 1):
			for gx in range(-r, r + 1):
				if absi(gx) != r and absi(gy) != r:
					continue
				if placed >= count:
					break
				var px := cx + gx * spacing
				var py := cy + gy * spacing
				if map.passable_milli(px, py):
					add_unit(player, UNIT_INFANTRY, px, py)
					placed += 1
		r += 1


func _cmd_move(player: int, ids: Array, gx: int, gy: int) -> void:
	var goal_tile := map.nearest_passable(gx / Fx.ONE, gy / Fx.ONE)
	if goal_tile.x < 0:
		return
	if not map.passable_milli(gx, gy):
		gx = goal_tile.x * Fx.ONE + Fx.HALF
		gy = goal_tile.y * Fx.ONE + Fx.HALF
	var members: Array[int] = []
	for v in ids:
		var id := int(v)
		if id >= 0 and id < unit_count and u_alive[id] == 1 and u_owner[id] == player:
			members.append(id)
	if members.is_empty():
		return
	var o := MoveOrder.new()
	o.id = next_order_id
	next_order_id += 1
	o.goal_x = gx
	o.goal_y = gy
	o.field = _get_flow(goal_tile)
	o.arrive_r = 350 + Fx.isqrt(members.size()) * 330
	orders[o.id] = o
	for id in members:
		_release_order(id)
		u_order[id] = o.id
		u_state[id] = ST_MOVE
		o.refs += 1


func _release_order(id: int) -> void:
	var oid := u_order[id]
	if oid <= 0:
		return
	u_order[id] = 0
	if orders.has(oid):
		var o: MoveOrder = orders[oid]
		o.refs -= 1
		if o.refs <= 0:
			orders.erase(oid)


## Starts building a flow field in the background, unless one is already
## cached or in flight.
## TODO(phase 1): cancel in-flight builds when terrain changes (buildings).
func prefetch_flow(goal_tile: Vector2i) -> void:
	if not use_threads:
		return
	var key := map.idx(goal_tile.x, goal_tile.y)
	if flow_cache.has(key) or _inflight.has(key):
		return
	var f := FlowField.new()
	var tid := WorkerThreadPool.add_task(f.build.bind(map, goal_tile), false, "flow_field")
	_inflight[key] = [f, tid]


func _get_flow(goal_tile: Vector2i) -> FlowField:
	var key := map.idx(goal_tile.x, goal_tile.y)
	if flow_cache.has(key):
		return flow_cache[key]
	var f: FlowField
	if _inflight.has(key):
		var entry: Array = _inflight[key]
		_inflight.erase(key)
		f = entry[0]
		WorkerThreadPool.wait_for_task_completion(entry[1])
	else:
		f = FlowField.new()
		f.build(map, goal_tile)
	last_flow_builds += 1
	flow_cache[key] = f
	flow_cache_fifo.append(key)
	if flow_cache_fifo.size() > FLOW_CACHE_SIZE:
		flow_cache.erase(flow_cache_fifo.pop_front())
	return f


# --- Units --------------------------------------------------------------------

func add_unit(owner: int, type: int, x: int, y: int) -> int:
	var id := unit_count
	unit_count += 1
	u_alive.append(1)
	u_owner.append(owner)
	u_type.append(type)
	u_state.append(ST_IDLE)
	u_x.append(x)
	u_y.append(y)
	u_order.append(0)
	_cell_next.append(-1)
	_nx.append(0)
	_ny.append(0)
	return id


# --- Tick ---------------------------------------------------------------------

func step() -> void:
	if pending.has(tick):
		var list: Array = pending[tick]
		list.sort_custom(_sort_cmd)
		for c: Dictionary in list:
			_apply(c)
		pending.erase(tick)
	_rebuild_spatial()
	_move_units()
	tick += 1


func _rebuild_spatial() -> void:
	_cell_head.fill(-1)
	var w := map.width
	for i in unit_count:
		if u_alive[i] == 0:
			continue
		var c := (u_y[i] / Fx.ONE) * w + (u_x[i] / Fx.ONE)
		_cell_next[i] = _cell_head[c]
		_cell_head[c] = i


func _move_units() -> void:
	var w := map.width
	var h := map.height
	var diam := UNIT_RADIUS * 2
	var diam2 := diam * diam
	var max_x := w * Fx.ONE - 1
	var max_y := h * Fx.ONE - 1

	for i in unit_count:
		var x := u_x[i]
		var y := u_y[i]
		_nx[i] = x
		_ny[i] = y
		if u_alive[i] == 0:
			continue
		var tx := x / Fx.ONE
		var ty := y / Fx.ONE
		var moving := u_state[i] == ST_MOVE
		var vx := 0
		var vy := 0
		var o: MoveOrder = null
		var goal_d := 0

		if moving:
			o = orders.get(u_order[i])
			if o == null:
				u_state[i] = ST_IDLE
				moving = false
			else:
				var gdx := o.goal_x - x
				var gdy := o.goal_y - y
				goal_d = Fx.length(gdx, gdy)
				if goal_d <= o.arrive_r:
					u_state[i] = ST_IDLE
					moving = false
				else:
					var aim_x := o.goal_x
					var aim_y := o.goal_y
					if goal_d > 2200:
						var d1 := o.field.dir_at(tx, ty)
						if d1 != FlowField.DIR_NONE:
							var ax_t := tx + FlowField.DX[d1]
							var ay_t := ty + FlowField.DY[d1]
							# Look two tiles ahead when the path continues straight,
							# which smooths out zig-zags.
							var d2 := o.field.dir_at(ax_t, ay_t)
							if d2 == d1:
								ax_t += FlowField.DX[d2]
								ay_t += FlowField.DY[d2]
							aim_x = ax_t * Fx.ONE + Fx.HALF
							aim_y = ay_t * Fx.ONE + Fx.HALF
					var adx := aim_x - x
					var ady := aim_y - y
					var al := Fx.length(adx, ady)
					if al > 0:
						var spd := mini(UNIT_SPEED, goal_d)
						vx = adx * spd / al
						vy = ady * spd / al

		# Separation from nearby units, with bump-arrival for group moves.
		var px := 0
		var py := 0
		for cy in range(ty - 1, ty + 2):
			if cy < 0 or cy >= h:
				continue
			for cx in range(tx - 1, tx + 2):
				if cx < 0 or cx >= w:
					continue
				var j := _cell_head[cy * w + cx]
				while j != -1:
					if j != i:
						var ddx := x - u_x[j]
						var ddy := y - u_y[j]
						if ddx < diam and ddx > -diam and ddy < diam and ddy > -diam:
							var dd2 := ddx * ddx + ddy * ddy
							if dd2 < diam2:
								var dd := Fx.isqrt(dd2)
								if dd == 0:
									ddx = 1 if i > j else -1
									ddy = 0
									dd = 1
								var overlap := diam - dd
								var j_moving := u_state[j] == ST_MOVE
								var f := overlap / 2
								if moving and not j_moving:
									f = overlap / 4
								elif j_moving and not moving:
									f = overlap * 3 / 4
								px += ddx * f / dd
								py += ddy * f / dd
								if moving and not j_moving and u_order[j] == u_order[i] \
										and goal_d < o.arrive_r * 2:
									u_state[i] = ST_IDLE
									moving = false
					j = _cell_next[j]

		var pl := Fx.length(px, py)
		if pl > MAX_PUSH:
			px = px * MAX_PUSH / pl
			py = py * MAX_PUSH / pl

		var nx := clampi(x + vx + px, 0, max_x)
		var ny := clampi(y + vy + py, 0, max_y)
		if map.passable_milli(nx, ny):
			pass
		elif map.passable_milli(nx, y):
			ny = y
		elif map.passable_milli(x, ny):
			nx = x
		else:
			nx = x
			ny = y
		_nx[i] = nx
		_ny[i] = ny

	for i in unit_count:
		u_x[i] = _nx[i]
		u_y[i] = _ny[i]


# --- Determinism --------------------------------------------------------------

func state_hash() -> int:
	var hsh := 2166136261
	hsh = Fx.hash_mix(hsh, tick)
	hsh = Fx.hash_mix(hsh, unit_count)
	for i in unit_count:
		hsh = Fx.hash_mix(hsh, u_alive[i])
		hsh = Fx.hash_mix(hsh, u_x[i])
		hsh = Fx.hash_mix(hsh, u_y[i])
		hsh = Fx.hash_mix(hsh, u_state[i])
		hsh = Fx.hash_mix(hsh, u_order[i])
	hsh = Fx.hash_mix(hsh, rng.state)
	return hsh


func count_owned(player: int) -> int:
	var n := 0
	for i in unit_count:
		if u_alive[i] == 1 and u_owner[i] == player:
			n += 1
	return n
