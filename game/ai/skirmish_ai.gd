class_name SkirmishAI
extends RefCounted
## Skirmish opponent. Like a human player it acts only through commands, and
## it reads only simulation state with its own seeded RNG, so it's fully
## deterministic. That means it also works in lockstep multiplayer.

const EASY := 0
const NORMAL := 1
const HARD := 2

var p: int
var rng: DetRng
var difficulty: int
var period: int
var wave := 0
var last_attack := -100000
## Rusher, Boomer or Turtle (set from the seed).
var personality := 0
var scout := -1 ## unit sent to find the enemy base
var known_enemy_hall := -1
var retreating: Dictionary = {} ## unit id -> true while pulling back
var seen_mix: Dictionary = {} ## last seen enemy army: tags -> count
var belled := false
var art_bonus := 0 ## grows when attacks fail to break the enemy base
var hall_hp_at_wave := 0
var wall_state := 0 ## 0 none yet, 1 laid, 2 gated
var found_seen: Dictionary = {} ## foundation -> tick we first saw it
var raid_n := 0 ## raids sent at Settlers so far
var food_fail := -100000 ## last tick a Settler found no food to work
var _rebalanced := -100000 ## last tick Settlers were moved between resources

const RUSHER := 0
const BOOMER := 1
const TURTLE := 2
const PERSONALITY_NAMES: Array[String] = ["Rusher", "Boomer", "Turtle"]
var _hall := -1
var _enemy_hall := -1

## Gatherer share targets (percent) per age: food, wood, gold.
const RATIOS := {1: [60, 32, 8], 2: [45, 30, 25], 3: [38, 25, 37]}


func _init(player: int, seed_value: int, p_difficulty: int = NORMAL) -> void:
	p = player
	rng = DetRng.new(seed_value)
	difficulty = p_difficulty
	period = [30, 15, 10][clampi(difficulty, 0, 2)]
	personality = rng.range_int(0, 3)


func think(w: SimWorld) -> void:
	if w.game_over or p >= w.players.size() or w.players[p].defeated:
		return
	if (w.tick + p * 7) % period != 0:
		return
	_hall = w._first_hall(p)
	# Fair fog: only Town Halls we've actually seen are known targets.
	_enemy_hall = -1
	for h in w.town_halls:
		if w.e_alive[h] == 1 and w.e_owner[h] != p and w.seen_buildings[p].has(h):
			_enemy_hall = h
			break
	if _hall < 0:
		_rebuild_hall(w, _units(w, true))
		_military(w)
		return
	var vills := _units(w, true)
	_saving_vills = vills.size()
	_hero(w)
	_train_villagers(w, vills.size())
	_assign_idle(w, vills)
	_rebalance(w, vills)
	_build(w, vills)
	_age_up(w, vills.size())
	_rail(w)
	_ship(w)
	_research(w, vills.size())
	_walls(w, vills)
	_trade(w)
	_repair(w, vills)
	_bell(w)
	_surge(w, vills.size())
	_military(w)
	_micro(w)


## Where we believe the enemy base is: a seen Town Hall, or (on these
## mirrored maps) the opposite start.
func _enemy_base(w: SimWorld) -> Vector2i:
	if _enemy_hall >= 0:
		return Vector2i(w.e_x[_enemy_hall], w.e_y[_enemy_hall])
	var s: Vector2i = w.map.starts[1 - p if w.map.starts.size() > 1 else 0]
	return Vector2i(s.x * Fx.ONE + Fx.HALF, s.y * Fx.ONE + Fx.HALF)


func _cmd(w: SimWorld, c: Dictionary) -> void:
	c["p"] = p
	# Two ticks ahead gives flow fields time to build on a worker thread.
	w.queue_command(c, w.tick + 2)


func _units(w: SimWorld, villagers: bool) -> Array[int]:
	var out: Array[int] = []
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.e_owner[i] == p \
				and w.e_type[i] != Defs.U_PATHFINDER and w.e_hp[i] > 0:
			if (Defs.is_villager(w.e_type[i])) == villagers:
				out.append(i)
	return out


# --- Hero ---------------------------------------------------------------------

func _hero(w: SimWorld) -> void:
	var pl := w.players[p]
	var h := pl.hero
	if h < 0 or w.e_alive[h] == 0:
		return
	if w.e_hp[h] <= 0:
		if difficulty >= NORMAL and pl.res[Defs.R_GOLD] >= 450 * Fx.ONE:
			_cmd(w, {"t": "ransom"})
		return
	var hx := w.e_x[_hall]
	var hy := w.e_y[_hall]
	if w.e_hp[h] * 100 < w.e_maxhp[h] * 35:
		if Fx.length(w.e_x[h] - hx, w.e_y[h] - hy) > 8 * Fx.ONE and w.e_task[h] != SimWorld.TK_MOVE:
			_cmd(w, {"t": "move", "u": [h], "x": hx, "y": hy})
		return
	# Volley the densest enemy cluster in reach.
	if pl.volley_cd == 0:
		var best_c := -1
		var best_n := 0
		for i in w.entity_count:
			if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.is_enemy(p, w.e_owner[i]) and w.e_hp[i] > 0 \
					and Fx.length(w.e_x[i] - w.e_x[h], w.e_y[i] - w.e_y[h]) < Defs.VOLLEY_RANGE - 500:
				var n := 0
				for j in w.entity_count:
					if w.e_alive[j] == 1 and w.e_kind[j] == Defs.K_UNIT and w.is_enemy(p, w.e_owner[j]) and w.e_hp[j] > 0 \
							and Fx.length(w.e_x[j] - w.e_x[i], w.e_y[j] - w.e_y[i]) < Defs.VOLLEY_RADIUS:
						n += 1
				if n > best_n:
					best_n = n
					best_c = i
		if best_c >= 0 and best_n >= 2:
			_cmd(w, {"t": "volley", "x": w.e_x[best_c], "y": w.e_y[best_c]})
	if w.e_task[h] != SimWorld.TK_IDLE:
		return
	# Nearest treasure whose guards the hero can handle.
	var best := -1
	var best_d := 60 * Fx.ONE
	for t in w.treasure_ids:
		if w.e_alive[t] == 0:
			continue
		var threat := 0
		for g in w.treasure_guards[t]:
			if w.e_alive[g] == 1:
				var gd: Dictionary = Defs.UNITS[w.e_type[g]]
				threat += int(gd["hp"]) * int(gd["atk"]) / 10
		if threat > w.e_hp[h] * 3:
			continue
		if not w.explored_by(p, w.e_x[t], w.e_y[t]) and Fx.length(w.e_x[t] - w.e_x[h], w.e_y[t] - w.e_y[h]) > 14 * Fx.ONE:
			continue
		var d := Fx.length(w.e_x[t] - hx, w.e_y[t] - hy)
		if d < best_d:
			best_d = d
			best = t
	if best >= 0:
		_cmd(w, {"t": "move", "u": [h], "x": w.e_x[best], "y": w.e_y[best], "am": 1})
		return
	# Nothing known: scout an unexplored spot on our side of the map.
	for _try in 6:
		var tx := rng.range_int(4, w.map.width - 4)
		var ty := rng.range_int(4, w.map.height - 4)
		var mine := (tx < w.map.width / 2) == (w.e_x[_hall] < w.map.width * Fx.HALF)
		if mine and not w.explored_by(p, tx * Fx.ONE, ty * Fx.ONE) and w.map.passable(tx, ty):
			_cmd(w, {"t": "move", "u": [h], "x": tx * Fx.ONE + Fx.HALF, "y": ty * Fx.ONE + Fx.HALF})
			return


func _villager_cap() -> int:
	var base: int = [24, 38, 50][difficulty]
	if personality == RUSHER:
		base -= 6
	elif personality == BOOMER:
		base += 6
	return mini(base, 60)


# --- Economy ------------------------------------------------------------------

func _train_villagers(w: SimWorld, count: int) -> void:
	if count >= _villager_cap():
		return
	var q: Array = w.queues[_hall]
	var pl := w.players[p]
	# Stop booming briefly to bank food for the next Age, and never spend
	# the food the Age-up is about to take.
	var vt := w.villager_type(p)
	if pl.aging_left == 0 and pl.age < Defs.MAX_AGE and count >= _age_need(pl.age + 1):
		if count >= _age_need(pl.age + 1) + 3 and not pl.can_afford(Defs.AGE_COST[pl.age + 1]):
			return
		if not _spare_after_age(pl, _group_cost(vt)):
			return
	if q.size() < 2 and pl.can_afford(_group_cost(vt)):
		_cmd(w, {"t": "train", "e": _hall, "ut": vt, "n": Defs.batch_size(vt)})


## What one training order of `ut` costs (a whole group).
static func _group_cost(ut: int) -> Array:
	var c: Array = Defs.UNITS[ut]["cost"]
	var n := Defs.batch_size(ut)
	return [int(c[0]) * n, int(c[1]) * n, int(c[2]) * n]


func _gatherer_counts(w: SimWorld, vills: Array[int]) -> Array[int]:
	var c: Array[int] = [0, 0, 0]
	for v in vills:
		if w.e_task[v] == SimWorld.TK_GATHER:
			var src := w._gather_src(v)
			if src >= 0:
				c[Defs.SRC_RES[src]] += 1
	return c


func _assign_idle(w: SimWorld, vills: Array[int]) -> void:
	var idle: Array[int] = []
	for v in vills:
		if w.e_task[v] == SimWorld.TK_IDLE:
			idle.append(v)
	if idle.is_empty():
		return
	var counts := _gatherer_counts(w, vills)
	var ratio: Array = RATIOS[w.players[p].age]
	var total := vills.size()
	for v in idle:
		# Pick the resource furthest below its target share.
		var best := 0
		var best_gap := -100000
		for r in 3:
			var gap := int(ratio[r]) * total / 100 - counts[r]
			if gap > best_gap:
				best_gap = gap
				best = r
		if _send_gather(w, v, best):
			counts[best] += 1
		else:
			for r in 3:
				if r != best and _send_gather(w, v, r):
					counts[r] += 1
					break


## Every few seconds, moves a few Settlers from the resource with the most
## workers over its share to the one furthest under it. Shares lean away
## from a resource piling up in the bank and toward one running dry.
func _rebalance(w: SimWorld, vills: Array[int]) -> void:
	# Every 15 s whatever the level: moving Settlers costs them walking time.
	if w.tick - _rebalanced < 150 or vills.size() < 8:
		return
	_rebalanced = w.tick
	var pl := w.players[p]
	var ratio: Array = RATIOS[pl.age]
	var want: Array[int] = [0, 0, 0]
	var sum := 0
	# Saving for the next Age: what it costs isn't surplus.
	var need := _age_saving(pl)
	var need_sum := int(need[0]) + int(need[1]) + int(need[2])
	for r in 3:
		var stock := pl.res[r] / Fx.ONE - int(need[r])
		var k := int(ratio[r]) * 100
		if need_sum > 0:
			# Lean the shares a third of the way toward what the next Age costs.
			k = (k * 2 + int(need[r]) * 10000 / need_sum) / 3
		if stock > 2000:
			k = k * 2 / 5
		elif stock > 1200:
			k = k * 7 / 10
		elif stock < 150:
			k = k * 3 / 2
		want[r] = k
		sum += k
	var counts := _gatherer_counts(w, vills)
	var total := counts[0] + counts[1] + counts[2]
	var over := -1
	var under := -1
	var most := 1
	var least := -1
	for r in 3:
		var gap := counts[r] - want[r] * total / maxi(sum, 1)
		if gap > most:
			most = gap
			over = r
		if gap < least:
			least = gap
			under = r
	if over < 0 or under < 0 or over == under:
		return
	var n := mini(2, mini(most, -least))
	for v in vills:
		if n <= 0:
			break
		if w.e_task[v] != SimWorld.TK_GATHER:
			continue
		var src := w._gather_src(v)
		if src < 0 or Defs.SRC_RES[src] != over:
			continue
		if not _send_gather(w, v, under):
			break
		n -= 1


func _send_gather(w: SimWorld, v: int, res: int) -> bool:
	var hx := w.e_x[_hall]
	var hy := w.e_y[_hall]
	if res == Defs.R_WOOD:
		var t := _nearest_tree(w, hx / Fx.ONE, hy / Fx.ONE)
		if t.x < 0:
			return false
		_cmd(w, {"t": "gather", "u": [v], "tx": t.x, "ty": t.y})
		return true
	var best := -1
	var best_d := 26 * Fx.ONE if res == Defs.R_FOOD else 40 * Fx.ONE
	for n in w.node_ids:
		if w.e_alive[n] == 0:
			continue
		var src: int = Defs.NODES[w.e_type[n]]["src"]
		if Defs.SRC_RES[src] != res:
			continue
		var d := w.dist_to(n, hx, hy)
		if d < best_d:
			best_d = d
			best = n
	if best < 0:
		var want := Defs.B_MILL if res == Defs.R_FOOD else Defs.B_PLANTATION
		for b in w.building_ids:
			if w.e_alive[b] == 1 and w.e_owner[b] == p and w.e_type[b] == want \
					and w.e_state[b] == SimWorld.BS_ACTIVE and w.workers_on(b) < SimWorld.FIELD_CAP:
				best = b
				break
	if best < 0:
		if res == Defs.R_FOOD:
			food_fail = w.tick
		return false
	_cmd(w, {"t": "gather", "u": [v], "e": best})
	return true


## True if one of our Mills (or Plantations) still has a free plot, or one
## is going up.
func _field_room(w: SimWorld, bt: int) -> bool:
	for b in w.building_ids:
		if w.e_alive[b] == 1 and w.e_owner[b] == p and w.e_type[b] == bt:
			if w.e_state[b] != SimWorld.BS_ACTIVE or w.workers_on(b) < SimWorld.FIELD_CAP:
				return true
	return false


func _nearest_tree(w: SimWorld, cx: int, cy: int) -> Vector2i:
	for r in range(3, 40):
		var best := Vector2i(-1, -1)
		var best_d := 0x7FFFFFFF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				if w.map.is_tree(cx + dx, cy + dy) and w._tree_open(cx + dx, cy + dy):
					var d := dx * dx + dy * dy
					if d < best_d:
						best_d = d
						best = Vector2i(cx + dx, cy + dy)
		if best.x >= 0:
			return best
	return Vector2i(-1, -1)


# --- Construction -------------------------------------------------------------

func _build(w: SimWorld, vills: Array[int]) -> void:
	var pl := w.players[p]
	var n := vills.size()
	# A construction or two at a time keeps the economy flowing. Walls, and
	# foundations stuck for a minute, don't hold up the rest.
	var going := 0
	var houses := 0
	for b in w.building_ids:
		if w.e_alive[b] == 1 and w.e_owner[b] == p and w.e_state[b] == SimWorld.BS_FOUNDATION:
			if w.e_type[b] == Defs.B_WALL:
				continue
			if not found_seen.has(b):
				found_seen[b] = w.tick
			_ensure_builder(w, b, vills)
			if w.tick - int(found_seen[b]) < 600:
				going += 1
				if w.e_type[b] == Defs.B_HOUSE:
					houses += 1
	for b in found_seen.keys():
		if w.e_alive[b] == 0 or w.e_state[b] != SimWorld.BS_FOUNDATION:
			found_seen.erase(b)
	var housed := pl.pop_cap < Defs.POP_MAX and pl.pop_cap - pl.pop < 5 + pl.age * 2
	if going >= (1 if n < 20 else 2) and not (housed and houses == 0 and going < 3):
		return
	# Mills go up before the hunts and berries near home run dry.
	var food_short := (w.tick - food_fail < 300 or _food_left_near(w) < 400 * maxi(_gatherer_counts(w, vills)[0], 4)) \
			and not _field_room(w, Defs.B_MILL)
	var want := -1
	if housed and houses == 0:
		want = Defs.B_HOUSE
	elif food_short and pl.age >= 1 and n >= 12:
		want = Defs.B_MILL
	elif n >= (7 if personality == RUSHER else 10) and w.count_buildings(p, Defs.B_BARRACKS) == 0:
		want = Defs.B_BARRACKS
	elif n >= 17 and w.count_buildings(p, Defs.B_MARKET) == 0:
		want = Defs.B_MARKET
	elif pl.age >= 2 and n >= 22 and w.count_buildings(p, Defs.B_ARSENAL) == 0:
		want = Defs.B_ARSENAL
	elif pl.age >= 3 and w.count_buildings(p, Defs.B_WELL_TOWER) < 2 and _free_socket(w, Defs.B_WELL_TOWER) >= 0:
		want = Defs.B_WELL_TOWER
	elif personality == TURTLE and pl.age >= 2 and w.count_buildings(p, Defs.B_OUTPOST) < 3 and n >= 18:
		want = Defs.B_OUTPOST
	elif _food_nodes_left(w) <= 1 and (w.count_buildings(p, Defs.B_MILL) < 1 + n / 14 or not _field_room(w, Defs.B_MILL)):
		want = Defs.B_MILL
	elif pl.age >= 2 and w.count_buildings(p, Defs.B_STABLE) == 0 and n >= 16:
		want = Defs.B_STABLE
	elif pl.age >= 2 and _gold_nodes_left(w) == 0 and (w.count_buildings(p, Defs.B_PLANTATION) < 1 + n / 16 or not _field_room(w, Defs.B_PLANTATION)):
		want = Defs.B_PLANTATION
	elif pl.age >= 3 and w.count_buildings(p, Defs.B_FOUNDRY) == 0:
		want = Defs.B_FOUNDRY
	elif pl.age >= 2 and difficulty == HARD and w.count_buildings(p, Defs.B_BARRACKS) < 2 and n >= 30:
		want = Defs.B_BARRACKS
	elif difficulty >= NORMAL and pl.age >= 2 and w.count_buildings(p, Defs.B_OUTPOST) < 1 and n >= 20:
		want = Defs.B_OUTPOST
	elif n >= 13 and _owned_sockets(w, false) == 0 and _free_socket(w, Defs.B_LODGE) >= 0:
		want = Defs.B_LODGE
	elif n >= 16 and _owned_sockets(w, true) < 1 + pl.age / 2 and _free_socket(w, Defs.B_STATION) >= 0:
		want = Defs.B_STATION
	elif pl.age >= 2 and _floating(pl) > 900:
		# Banking too much: add production.
		if w.count_buildings(p, Defs.B_BARRACKS) < 3:
			want = Defs.B_BARRACKS if w.count_buildings(p, Defs.B_BARRACKS) <= w.count_buildings(p, Defs.B_STABLE) else Defs.B_STABLE
		elif w.count_buildings(p, Defs.B_STABLE) < 3:
			want = Defs.B_STABLE
	if want < 0:
		return
	var d: Dictionary = Defs.BUILDINGS[want]
	if int(d["age"]) > pl.age or not pl.can_afford(d["cost"]):
		return
	var spot := _find_spot(w, want)
	if Defs.BUILDINGS[want].has("socket"):
		var sid := _free_socket(w, want)
		spot = Vector2i(w.e_tx[sid], w.e_ty[sid]) if sid >= 0 else Vector2i(-1, -1)
	if spot.x < 0:
		return
	var builders := _pick_builders(w, vills, 2 if want == Defs.B_HOUSE else 3)
	if builders.is_empty():
		return
	_cmd(w, {"t": "build", "u": builders, "b": want, "tx": spot.x, "ty": spot.y})


func _owned_sockets(w: SimWorld, rail: bool) -> int:
	var n := 0
	for sid in w.socket_ids:
		var b := w.e_target[sid]
		if b >= 0 and w.e_alive[b] == 1 and w.e_owner[b] == p \
				and w.socket_kind(sid) == ("rail" if rail else "native"):
			n += 1
	return n


## Nearest free socket for a lodge/station/tower within reach of our base.
func _free_socket(w: SimWorld, btype: int) -> int:
	var kind: String = Defs.BUILDINGS[btype]["socket"]
	var best := -1
	var best_d := (64 if kind == "well" else 50) * Fx.ONE
	for sid in w.socket_ids:
		if w.e_target[sid] != SimWorld.NO_ID or w.socket_kind(sid) != kind:
			continue
		var d := Fx.length(w.e_x[sid] - w.e_x[_hall], w.e_y[sid] - w.e_y[_hall])
		if d < best_d:
			best_d = d
			best = sid
	return best


## Resources banked beyond what the next Age-up needs (once we're saving for it).
func _floating(pl: SimWorld.Player) -> int:
	var t := 0
	var need := _age_saving(pl)
	for r in 3:
		t += maxi(0, int(pl.res[r] / Fx.ONE) - int(need[r]))
	return t


var _saving_vills := 0 ## Settler count at the last think, for _age_saving

## What the next Age costs while we're saving for it, else nothing.
func _age_saving(pl: SimWorld.Player) -> Array:
	if pl.aging_left == 0 and pl.age < Defs.MAX_AGE and _saving_vills >= _age_need(pl.age + 1) - 4:
		return Defs.AGE_COST[pl.age + 1]
	return [0, 0, 0]


## The Town Hall fell: every Settler helps raise a new one (60 s or the match is lost).
func _rebuild_hall(w: SimWorld, vills: Array[int]) -> void:
	if vills.is_empty():
		return
	var f := w._first_hall_any(p)
	if f != SimWorld.NO_ID:
		var idle: Array[int] = []
		for v in vills:
			if not (w.e_task[v] == SimWorld.TK_BUILD and w.e_target[v] == f):
				idle.append(v)
		if not idle.is_empty():
			_cmd(w, {"t": "repair", "u": idle, "e": f})
		return
	var d: Dictionary = Defs.BUILDINGS[Defs.B_TOWN_HALL]
	if not w.players[p].can_afford(d["cost"]):
		return
	var c := Vector2i.ZERO
	for v in vills:
		c += Vector2i(w.e_x[v] / Fx.ONE, w.e_y[v] / Fx.ONE)
	c /= vills.size()
	var spot := _find_spot(w, Defs.B_TOWN_HALL, c)
	if spot.x >= 0:
		_cmd(w, {"t": "build", "u": vills, "b": Defs.B_TOWN_HALL, "tx": spot.x, "ty": spot.y})


func _ensure_builder(w: SimWorld, b: int, vills: Array[int]) -> void:
	for v in vills:
		if w.e_task[v] == SimWorld.TK_BUILD and w.e_target[v] == b:
			return
	var builders := _pick_builders(w, vills, 2)
	if not builders.is_empty():
		_cmd(w, {"t": "repair", "u": builders, "e": b})


func _pick_builders(w: SimWorld, vills: Array[int], n: int) -> Array[int]:
	var out: Array[int] = []
	# Prefer woodcutters, then anyone not already building.
	for pass_i in 2:
		for v in vills:
			if out.size() >= n:
				return out
			if out.has(v) or w.e_task[v] == SimWorld.TK_BUILD:
				continue
			var src := w._gather_src(v) if w.e_task[v] == SimWorld.TK_GATHER else -1
			if pass_i == 0 and src != Defs.SRC_TREE:
				continue
			out.append(v)
	return out


## Food still on the hunts and bushes near our Town Hall.
func _food_left_near(w: SimWorld) -> int:
	var n := 0
	for i in w.node_ids:
		if w.e_alive[i] == 1 and Defs.SRC_RES[Defs.NODES[w.e_type[i]]["src"]] == Defs.R_FOOD \
				and w.dist_to(i, w.e_x[_hall], w.e_y[_hall]) < 26 * Fx.ONE:
			n += w.e_prog[i] / Fx.ONE
	return n


func _food_nodes_left(w: SimWorld) -> int:
	var n := 0
	for i in w.node_ids:
		if w.e_alive[i] == 1 and Defs.SRC_RES[Defs.NODES[w.e_type[i]]["src"]] == Defs.R_FOOD \
				and w.dist_to(i, w.e_x[_hall], w.e_y[_hall]) < 26 * Fx.ONE:
			n += 1
	return n


func _gold_nodes_left(w: SimWorld) -> int:
	var n := 0
	for i in w.node_ids:
		if w.e_alive[i] == 1 and w.e_type[i] == Defs.N_MINE \
				and w.dist_to(i, w.e_x[_hall], w.e_y[_hall]) < 40 * Fx.ONE:
			n += 1
	return n


## Ring search around the Town Hall for a footprint with a 1-tile margin.
func _find_spot(w: SimWorld, btype: int, around := Vector2i(-1, -1)) -> Vector2i:
	var sz: int = Defs.BUILDINGS[btype]["size"]
	var cx := around.x if around.x >= 0 else w.e_x[_hall] / Fx.ONE
	var cy := around.y if around.x >= 0 else w.e_y[_hall] / Fx.ONE
	var side := 1 if cx < w.map.width / 2 else -1
	var start := rng.range_int(0, 8)
	for r in range(0 if around.x >= 0 else 5, 22):
		var ring: Array[Vector2i] = []
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) == r or absi(dy) == r:
					ring.append(Vector2i(cx + dx * side, cy + dy))
		var n := ring.size()
		for k in n:
			var c: Vector2i = ring[(k + start * n / 8) % n]
			var tx := c.x - sz / 2
			var ty := c.y - sz / 2
			if w.can_place(p, btype, tx, ty) and _margin_ok(w, tx, ty, sz):
				return Vector2i(tx, ty)
	return Vector2i(-1, -1)


func _margin_ok(w: SimWorld, tx: int, ty: int, sz: int) -> bool:
	for y in range(ty - 1, ty + sz + 1):
		for x in range(tx - 1, tx + sz + 1):
			if not w.map.in_bounds(x, y):
				return false
			var t := w.map.get_tile(x, y)
			if t == SimMap.T_BUILDING or t == SimMap.T_NODE:
				return false
	return true


# --- Ages and cards -----------------------------------------------------------

func _age_up(w: SimWorld, vills: int) -> void:
	var pl := w.players[p]
	if pl.aging_left > 0 or pl.age >= Defs.MAX_AGE:
		return
	if vills < _age_need(pl.age + 1):
		return
	if not pl.can_afford(Defs.AGE_COST[pl.age + 1]):
		return
	_cmd(w, {"t": "age", "e": _hall, "m": _pick_minister(w, pl.age + 1)})


## Ministers by need: soldiers when under attack, otherwise what suits our
## style (a Boomer takes Settlers and gold, a Rusher troops), now and then
## a surprise. 0 resources, 1 Settlers or guns, 2 soldiers.
func _pick_minister(w: SimWorld, next_age: int) -> int:
	if _threat(w) != -1:
		return 2
	if difficulty == EASY or rng.range_int(0, 4) == 0:
		return rng.range_int(0, 3)
	match personality:
		RUSHER:
			return 2
		BOOMER:
			return 1 if next_age == 2 else 0
		_:
			return 1 if next_age == 2 else 0


func _rail(w: SimWorld) -> void:
	var pl := w.players[p]
	if w.rail_level < 3 and pl.age > w.rail_level and _owned_sockets(w, true) > 0 \
			and pl.can_afford(Defs.RAIL_UPGRADE_COST[w.rail_level + 1]) and _floating(pl) > 1500:
		_cmd(w, {"t": "rail_upgrade"})


func _age_need(next_age: int) -> int:
	var shift := -1 if personality == RUSHER else (2 if personality == BOOMER else 0)
	# Harder levels build a bigger economy before each Age (and, no longer
	# blocked by their own Settler queue, still age up sooner).
	if next_age == 2:
		return [16, 16, 18][difficulty] + shift
	return [30, 28, 30][difficulty] + shift


func _ship(w: SimWorld) -> void:
	var pl := w.players[p]
	if pl.ship_card != SimWorld.NO_ID or pl.renown < pl.ship_cost():
		return
	var under_attack := _threat(w) != -1
	var best := -1
	var best_rank := -1000
	for k in pl.deck.size():
		var card: Dictionary = Defs.CARDS[pl.deck[k]]
		if pl.used[k] == 1 or int(card["age"]) > pl.age:
			continue
		var rank := _card_rank(card, pl.age, under_attack) + rng.range_int(0, 8)
		if rank > best_rank:
			best_rank = rank
			best = k
	if best >= 0:
		_cmd(w, {"t": "ship", "c": best})


## How much the AI wants a card right now.
func _card_rank(card: Dictionary, age: int, under_attack: bool) -> int:
	var rank := 0
	if card.has("units"):
		var ut: int = card["units"][0][0]
		if Defs.is_villager(ut):
			rank = 100 if age <= 2 else 40
		else:
			rank = 60 + int(card["age"]) * 10
			if under_attack:
				rank += 80
	elif card.has("gather"):
		rank = 90 if age == 1 else 55
	elif card.has("res"):
		var res: Array = card["res"]
		rank = 70 if int(res[0]) + int(res[1]) > 0 else 50 + int(res[2]) / 50
	elif card.has("buff"):
		rank = 45 + int(card["age"]) * 10
	else:
		rank = 30
	if under_attack and not card.has("units"):
		rank -= 60
	return rank


# --- Military -----------------------------------------------------------------

## An enemy unit close to our base, or -1.
func _threat(w: SimWorld) -> int:
	if _hall < 0:
		return -1
	var t := w.find_enemy(p, w.e_x[_hall], w.e_y[_hall], 22 * Fx.ONE, true)
	if t >= 0 and (w.e_owner[t] >= w.players.size() or not w.visible_to(p, w.e_x[t], w.e_y[t])):
		return -1
	return t


func _military(w: SimWorld) -> void:
	var pl := w.players[p]
	var army := _units(w, false)
	_train_army(w, pl)
	var threat := _threat(w)
	if threat != -1:
		var ids: Array[int] = []
		var tx := w.e_x[threat]
		var ty := w.e_y[threat]
		for u in army:
			if w.e_task[u] == SimWorld.TK_ATTACK:
				continue
			# Only troops near home answer a raid; an attack in progress continues.
			if Fx.length(w.e_x[u] - w.e_x[_hall], w.e_y[u] - w.e_y[_hall]) > 45 * Fx.ONE:
				continue
			# Already heading to the fight.
			if w.e_task[u] == SimWorld.TK_AMOVE and Fx.length(w.e_ax[u] - tx, w.e_ay[u] - ty) < 10 * Fx.ONE:
				continue
			ids.append(u)
		if not ids.is_empty():
			_cmd(w, {"t": "move", "u": ids, "x": tx, "y": ty, "am": 1})
		return
	var base := _enemy_base(w)
	var idle: Array[int] = []
	for u in army:
		if w.e_task[u] == SimWorld.TK_IDLE and not retreating.has(u):
			idle.append(u)
	# Scout the enemy base once we have a rider to spare.
	if _enemy_hall < 0 and (scout < 0 or w.e_alive[scout] == 0) and w.tick > 2400:
		for u in idle:
			if int(Defs.UNITS[w.e_type[u]]["tags"]) & Defs.T_CAVALRY:
				scout = u
				_cmd(w, {"t": "move", "u": [u], "x": base.x, "y": base.y})
				break
	# Raids: a few fast troops go after the enemy's Settlers (Hard early, Normal later).
	var raid_at: Array = [[], [6600, 12000], [5400, 9000, 12600]][difficulty]
	if difficulty == HARD and personality == RUSHER:
		raid_at = [3000, 6600, 10800]
	# A Treaty holds the peace: raids and waves wait for it to end.
	if w.tick < w.treaty_until:
		return
	if raid_n < raid_at.size() and w.tick >= int(raid_at[raid_n]) and idle.size() >= 4:
		var squad: Array[int] = []
		for pass_i in 2:
			for u in idle:
				if squad.size() >= 6 or squad.has(u):
					continue
				if pass_i == 0 and not (int(Defs.UNITS[w.e_type[u]]["tags"]) & Defs.T_CAVALRY):
					continue
				squad.append(u)
		raid_n += 1
		_cmd(w, {"t": "move", "u": squad, "x": base.x, "y": base.y, "am": 1})
		for u in squad:
			idle.erase(u)
	# Harder levels grow a stronger army and attack in force; none of them
	# attacks with fewer troops than it has seen the enemy field.
	var wave_size: int = [10, 14, 16][difficulty] + wave * [3, 4, 5][difficulty]
	var cooldown: int = [3000, 1500, 1200][difficulty]
	var earliest: int = [7200, 4200, 3600][difficulty]
	if personality == RUSHER:
		wave_size -= 3
		cooldown = cooldown * 7 / 10
		earliest = earliest * 3 / 4
	elif personality == TURTLE:
		wave_size += 4
		cooldown = cooldown * 3 / 2
	var seen := 0
	for k in seen_mix:
		seen += int(seen_mix[k])
	wave_size = maxi(wave_size, seen * [10, 11, 12][difficulty] / 10)
	if idle.size() >= mini(wave_size, 50) and w.tick - last_attack > cooldown and w.tick >= earliest:
		# Attacks that keep failing to dent the base call for heavier guns.
		if _enemy_hall >= 0:
			if wave >= 2 and w.e_hp[_enemy_hall] >= hall_hp_at_wave:
				art_bonus = mini(art_bonus + 40, 160)
			hall_hp_at_wave = w.e_hp[_enemy_hall]
		wave += 1
		last_attack = w.tick
		var attackers: Array[int] = []
		for u in army:
			if not retreating.has(u):
				attackers.append(u)
		_cmd(w, {"t": "move", "u": attackers, "x": base.x, "y": base.y, "am": 1})
	elif _enemy_hall >= 0 and not idle.is_empty() and _near(w, idle, _enemy_hall, 26 * Fx.ONE).size() >= 3:
		# Troops that made it to the enemy base finish the job.
		_cmd(w, {"t": "attack", "u": _near(w, idle, _enemy_hall, 26 * Fx.ONE), "e": _enemy_hall})
	elif not idle.is_empty() and w.tick - last_attack > 300:
		# Gather idle troops in front of the base.
		var fx := w.e_x[_hall] + (6000 if w.e_x[_hall] < w.map.width * Fx.HALF else -6000)
		var far: Array[int] = []
		for u in idle:
			if Fx.length(w.e_x[u] - fx, w.e_y[u] - w.e_y[_hall]) > 6000:
				far.append(u)
		if far.size() >= 3:
			_cmd(w, {"t": "move", "u": far, "x": fx, "y": w.e_y[_hall]})


## While saving for the next Age: true if we can pay `cost` and still keep
## what the Age costs (with a little to spare).
func _spare_after_age(pl: SimWorld.Player, cost: Array) -> bool:
	var need: Array = Defs.AGE_COST[pl.age + 1]
	for r in 3:
		if int(cost[r]) > 0 and pl.res[r] / Fx.ONE - int(cost[r]) < int(need[r]) + 200:
			return false
	return true


func _near(w: SimWorld, units: Array[int], target: int, dist: int) -> Array[int]:
	var out: Array[int] = []
	for u in units:
		if Fx.length(w.e_x[u] - w.e_x[target], w.e_y[u] - w.e_y[target]) < dist:
			out.append(u)
	return out


func _train_army(w: SimWorld, pl: SimWorld.Player) -> void:
	if pl.age < 2 and _threat(w) == -1 and personality != RUSHER:
		return
	# Save for the next age when close to it.
	var saving: bool = pl.aging_left == 0 and pl.age < Defs.MAX_AGE \
			and _units(w, true).size() >= _age_need(pl.age + 1)
	var enemy_tags := _enemy_mix(w)
	# Our own mix, to keep the army varied.
	var own := {}
	var own_n := 0
	for u in _units(w, false):
		own[w.e_type[u]] = int(own.get(w.e_type[u], 0)) + 1
		own_n += 1
	for b in w.building_ids:
		if w.e_alive[b] == 0 or w.e_owner[b] != p or w.e_state[b] != SimWorld.BS_ACTIVE:
			continue
		var trains: Array = w.trains_of(b)
		if trains.is_empty() or w.e_type[b] == Defs.B_TOWN_HALL:
			continue
		var q: Array = w.queues[b]
		if q.size() >= 2:
			continue
		var best := -1
		var best_score := -1000000
		for ut: int in trains:
			var ud: Dictionary = Defs.UNITS[ut]
			if int(ud["age"]) > pl.age or not pl.can_afford(_group_cost(ut)):
				continue
			if saving and not _spare_after_age(pl, _group_cost(ut)):
				continue
			var score := _counter_score(ut, enemy_tags) + rng.range_int(0, 60)
			# Armies need something that can knock down buildings.
			score += (Defs.mult_vs(ud["mult"], Defs.T_BUILDING) - 100) / 3
			if int(ud["tags"]) & Defs.T_ARTILLERY:
				score += art_bonus
			if own_n >= 6:
				score -= int(own.get(ut, 0)) * 120 / own_n
			if score > best_score:
				best_score = score
				best = ut
		if best >= 0:
			_cmd(w, {"t": "train", "e": b, "ut": best, "n": Defs.batch_size(best)})


## Enemy army composition we can see (or last saw): tag -> count.
func _enemy_mix(w: SimWorld) -> Dictionary:
	var mix := {}
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT and w.is_enemy(p, w.e_owner[i]) \
				and w.e_owner[i] < w.players.size() and w.visible_to(p, w.e_x[i], w.e_y[i]) \
				and not Defs.is_villager(w.e_type[i]):
			var tags: int = Defs.UNITS[w.e_type[i]]["tags"]
			mix[tags] = int(mix.get(tags, 0)) + 1
	if not mix.is_empty():
		seen_mix = mix
	return seen_mix


# --- Walls ----------------------------------------------------------------------

## Hard, and Turtles on Normal: one palisade line across the approach from
## the enemy, open at both ends so our Settlers never get shut in, with a
## gate in the middle once it stands.
func _walls(w: SimWorld, vills: Array[int]) -> void:
	if wall_state >= 2 or vills.size() < 3:
		return
	if difficulty != HARD and not (difficulty == NORMAL and personality == TURTLE):
		return
	var pl := w.players[p]
	if wall_state == 0:
		if pl.age < 2 or pl.res[Defs.R_WOOD] < 450 * Fx.ONE or _threat(w) != -1:
			return
		var eb := _enemy_base(w)
		var hx := w.e_x[_hall]
		var hy := w.e_y[_hall]
		var dx := eb.x - hx
		var dy := eb.y - hy
		var dl := Fx.length(dx, dy)
		if dl <= 0:
			return
		# Center 11 tiles toward the enemy; run 13 tiles across.
		var cx := (hx + dx * 11 * Fx.ONE / dl) / Fx.ONE
		var cy := (hy + dy * 11 * Fx.ONE / dl) / Fx.ONE
		var px := -dy * 6 * Fx.ONE / dl / Fx.ONE
		var py := dx * 6 * Fx.ONE / dl / Fx.ONE
		var tiles := _line(Vector2i(cx - px, cy - py), Vector2i(cx + px, cy + py))
		_cmd(w, {"t": "wall", "u": [vills[0], vills[1]], "tiles": tiles})
		wall_state = 1
		return
	# Once the middle stretch stands, make it a gate.
	for b in w.building_ids:
		if w.e_alive[b] == 1 and w.e_owner[b] == p and w.e_type[b] == Defs.B_WALL \
				and w.e_state[b] == SimWorld.BS_ACTIVE and w.wall_seg.has(b) and int(w.wall_seg[b]) % 256 == 1:
			_cmd(w, {"t": "gate", "e": b})
			wall_state = 2
			return


## Tiles of a wall from a to b.
static func _line(a: Vector2i, b: Vector2i) -> Array:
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


# --- Research, trade, repair, defense ------------------------------------------

func _research(w: SimWorld, vills: int) -> void:
	var pl := w.players[p]
	if _threat(w) != -1 and pl.age >= 2:
		return
	# Don't starve the next age-up.
	if pl.aging_left == 0 and pl.age < Defs.MAX_AGE and vills >= _age_need(pl.age + 1) - 2:
		return
	for b in w.building_ids:
		if w.e_alive[b] == 0 or w.e_owner[b] != p or w.e_state[b] != SimWorld.BS_ACTIVE:
			continue
		# Any building with upgrades, once it's idle (the Town Hall only
		# when the Settler queue is empty).
		if not (w.queues[b] as Array).is_empty():
			continue
		# Upgrades come out of spare resources once there's an army to upgrade.
		var spare := 600 if _units(w, false).size() >= 12 + pl.age * 4 else 1500
		for k in w.techs_of(b):
			var tech: Dictionary = Defs.TECHS[k]
			if int(tech["age"]) <= pl.age and pl.can_afford(tech["cost"]) and _floating(pl) > spare:
				_cmd(w, {"t": "research", "e": b, "k": k})
				return


func _trade(w: SimWorld) -> void:
	var pl := w.players[p]
	if w.count_buildings(p, Defs.B_MARKET, false) == 0:
		return
	var f := pl.res[0] / Fx.ONE
	var wd := pl.res[1] / Fx.ONE
	var g := pl.res[2] / Fx.ONE
	var need := _age_saving(pl)
	if int(need[2]) > 0 and g < int(need[2]) and f > int(need[0]) + 700:
		# Saving for the Age: spare food buys the gold it still needs.
		_cmd(w, {"t": "trade", "r": 0, "buy": 0})
	elif f < 300 and g > 500 + int(need[2]):
		_cmd(w, {"t": "trade", "r": 0, "buy": 1})
	elif wd < 200 and g > 500 + int(need[2]):
		_cmd(w, {"t": "trade", "r": 1, "buy": 1})
	elif g < 250 and f > 1200:
		_cmd(w, {"t": "trade", "r": 0, "buy": 0})
	elif g < 250 and wd > 1200:
		_cmd(w, {"t": "trade", "r": 1, "buy": 0})
	elif wd > 2000:
		# Banking wood nobody needs: turn it into gold for the army.
		_cmd(w, {"t": "trade", "r": 1, "buy": 0})
	elif f > 2500:
		_cmd(w, {"t": "trade", "r": 0, "buy": 0})


func _repair(w: SimWorld, vills: Array[int]) -> void:
	if _threat(w) != -1:
		return
	for b in w.building_ids:
		if w.e_alive[b] == 1 and w.e_owner[b] == p and w.e_state[b] == SimWorld.BS_ACTIVE \
				and w.e_hp[b] * 100 < w.e_maxhp[b] * 65:
			for v in vills:
				if w.e_task[v] == SimWorld.TK_BUILD and w.e_target[v] == b:
					return
			var who := _pick_builders(w, vills, 1)
			if not who.is_empty():
				_cmd(w, {"t": "repair", "u": who, "e": b})
			return


## Rings the town bell when a real army hits the base, and recalls it after.
func _bell(w: SimWorld) -> void:
	var threat := _threat(w)
	if threat == -1:
		if belled:
			belled = false
			_cmd(w, {"t": "unbell", "e": _hall})
		return
	if belled:
		return
	var enemies := 0
	var defenders := 0
	for i in w.entity_count:
		if w.e_alive[i] == 0 or w.e_kind[i] != Defs.K_UNIT or w.e_hp[i] <= 0:
			continue
		if Fx.length(w.e_x[i] - w.e_x[_hall], w.e_y[i] - w.e_y[_hall]) > 20 * Fx.ONE:
			continue
		if w.is_enemy(p, w.e_owner[i]) and w.e_owner[i] < w.players.size() and not Defs.is_villager(w.e_type[i]):
			enemies += 1
		elif w.e_owner[i] == p and not Defs.is_villager(w.e_type[i]):
			defenders += 1
	if enemies >= 4 and enemies > defenders:
		belled = true
		_cmd(w, {"t": "bell", "e": _hall})


## The Aether Surge as a late-game gamble.
func _surge(w: SimWorld, vills: int) -> void:
	var pl := w.players[p]
	if difficulty == EASY or pl.surged or pl.age < Defs.MAX_AGE or w.tick < 13000 or vills < 18:
		return
	if pl.aether >= Defs.SURGE_AETHER * Fx.ONE and pl.can_afford(Defs.SURGE_COST):
		_cmd(w, {"t": "surge"})


## Battle micro: pull back badly hurt units and focus fire on good targets.
func _micro(w: SimWorld) -> void:
	if difficulty == EASY:
		return
	var army := _units(w, false)
	for u in retreating.keys():
		if w.e_alive[u] == 0 or w.e_hp[u] * 100 > w.e_maxhp[u] * 75:
			retreating.erase(u)
	var back: Array[int] = []
	for u in army:
		if w.e_task[u] != SimWorld.TK_ATTACK or retreating.has(u):
			continue
		var ud: Dictionary = Defs.UNITS[w.e_type[u]]
		if w.e_hp[u] * 100 < w.e_maxhp[u] * 28 and not (int(ud["tags"]) & Defs.T_ARTILLERY):
			back.append(u)
			retreating[u] = true
	# Choosing what to shoot is the sim's job for every army now
	# (SimWorld._best_counter), so the AI only pulls back the wounded.
	if not back.is_empty():
		_cmd(w, {"t": "move", "u": back, "x": w.e_x[_hall], "y": w.e_y[_hall]})

func _counter_score(ut: int, enemy: Dictionary) -> int:
	var ud: Dictionary = Defs.UNITS[ut]
	var my_tags: int = ud["tags"]
	var score := 0
	var total := 0
	for tags: int in enemy:
		var n: int = enemy[tags]
		total += n
		score += n * (Defs.mult_vs(ud["mult"], tags) - 100)
		for eu in Defs.UNITS:
			if int(eu["tags"]) == tags:
				score -= n * (Defs.mult_vs(eu["mult"], my_tags) - 100)
				break
	if total == 0:
		# No enemy army yet: favor solid line infantry and skirmishers.
		return 100 if ut == Defs.U_FUSILIER or ut == Defs.U_CHASSEUR else 50
	return score / total
