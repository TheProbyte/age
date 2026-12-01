class_name SimWorld
extends RefCounted
## The deterministic simulation. It advances in fixed ticks and only changes
## through commands, so the same seed plus the same command log always gives
## the same state. That's what makes lockstep multiplayer and replays work.
##
## Entities (units, buildings and resource nodes) are stored as parallel
## arrays indexed by entity id. Ids are never reused.

const TICK_RATE := 10
const MAX_PUSH := 140
const FLOW_CACHE_SIZE := 24
const COARSE := 8 ## tiles per coarse spatial cell (targeting)
const ASTAR_BUDGET := 4 ## A* searches allowed per tick
const BIG_SEARCH := 9000 ## expansions for a retry round cliffs and rivers
const NO_ID := -1

# Unit tasks
const TK_IDLE := 0
const TK_MOVE := 1
const TK_ATTACK := 2
const TK_GATHER := 3
const TK_BUILD := 4
const TK_AMOVE := 5
const TK_GARRISON := 6 ## walking into a Town Hall to shelter

# Unit states (e_state for units)
const US_NORMAL := 0
const US_KO := 1
const US_GARRISONED := 2

# Hunting: animals take a few shots from range before they can be butchered.
# e_state of a hunt node counts hits; HUNT_DOWN means it's a carcass.
const HUNT_DOWN := 2
const HIGH_GROUND_SIGHT := 2 ## extra tiles of sight on high ground
const HUNT_RANGE := 4000
const HUNT_CD := 12
const PROWL_WAIT := 420 ## ticks a wolf pack rests at each point of its loop

# Movement modes
const MV_NONE := 0
const MV_ORDER := 1 ## following a group move order (flow field)
const MV_POINT := 2 ## walking to a point (straight line or A* path)

# Building states
const BS_FOUNDATION := 0
const BS_ACTIVE := 1

# Flags
## Ticks a player may go without a Town Hall before losing (60 s).
const HALL_GRACE := 600

const F_RESUME_AMOVE := 1
const F_AUTO_TARGET := 2
const F_GATE := 4 ## wall tile turned into a gate
const F_POST := 8 ## wall post (ends of a line and every 4th tile)


class MoveOrder:
	var id: int
	var goal_x: int
	var goal_y: int
	var field: FlowField
	var arrive_r: int
	var refs: int
	var player := -1
	var breach: FlowField = null ## same goal, through enemy walls
	var slots: Dictionary = {} ## unit -> Vector2i: its place in the formation
	var face := Vector2i(0, 1000) ## direction the formation faces (x1000)
	var speed := 0 ## march speed (slowest member), 0 = everyone at their own pace
	var front_d := 0 ## distance to goal of the leading member last tick
	var front_next := 0x7FFFFFFF
	## Marching together: a point that walks the path at the group's pace;
	## each member keeps its formation offset from it (slot - goal).
	var marching := false
	var ax := 0
	var ay := 0
	var mspeed := 0
	var wait := 0 ## ticks the march has waited for stragglers


class Player:
	var id: int
	var faction := Defs.F_AURELIAN
	var res := PackedInt64Array([0, 0, 0]) ## milli-resources
	var age := 1
	var aging_left := 0 ## ticks of age research left (0 = not researching)
	var aging_minister := 0
	var aging_hall := NO_ID
	var pop := 0
	var pop_cap := 0
	var renown := 0 ## milli-renown
	var ships_sent := 0
	var deck: Array[int] = []
	var used := PackedByteArray()
	var ship_card := NO_ID ## card in transit
	var ship_tick := 0
	var gather_pct := PackedInt32Array()
	var buffs: Array = [] ## [tags, hp_pct, atk_pct, unit type or -1]
	var bstat: Array = [] ## [building type, hp_pct, atk_pct]
	var bld_hp_pct := 0
	var defeated := false
	var kills := 0
	var losses := 0
	var gathered := PackedInt64Array([0, 0, 0])
	var tribes: Dictionary = {} ## tribe index -> true once allied
	var treasures := 0
	var hero := NO_ID
	var aether := 0 ## milli-aether
	var techs: Dictionary = {} ## tech index -> true when researched
	var prices := PackedInt32Array([Defs.MARKET_START, Defs.MARKET_START, Defs.MARKET_START])
	var surged := false
	var formation := 0 ## 0 line, 1 column, 2 loose
	var volley_cd := 0
	var repair_acc := PackedInt64Array([0, 0, 0]) ## fractional repair costs (micro-units)
	var hall_gone := 0 ## ticks without a standing Town Hall (defeat at HALL_GRACE)
	var hall_prog := -1 ## build progress of a Town Hall going up, last tick

	func can_afford_unit(ut: int) -> bool:
		return can_afford(Defs.UNITS[ut]["cost"]) and aether >= Defs.aether_cost(ut) * Fx.ONE

	func pay_unit(ut: int) -> void:
		pay(Defs.UNITS[ut]["cost"])
		aether -= Defs.aether_cost(ut) * Fx.ONE

	func refund_unit(ut: int) -> void:
		refund(Defs.UNITS[ut]["cost"])
		aether += Defs.aether_cost(ut) * Fx.ONE

	func ship_cost() -> int:
		return (Defs.SHIP_BASE + Defs.SHIP_STEP * ships_sent) * Fx.ONE

	func can_afford(cost: Array) -> bool:
		for r in 3:
			if res[r] < int(cost[r]) * Fx.ONE:
				return false
		return true

	func pay(cost: Array) -> void:
		for r in 3:
			res[r] -= int(cost[r]) * Fx.ONE

	func refund(cost: Array) -> void:
		for r in 3:
			res[r] += int(cost[r]) * Fx.ONE


var map: SimMap
var tick: int = 0
var rng: DetRng
var players: Array[Player] = []
var winner: int = NO_ID
var game_over := false

# Entity storage.
var entity_count: int = 0
var e_alive := PackedByteArray()
var e_kind := PackedByteArray()
var e_owner := PackedByteArray()
var e_type := PackedByteArray()
var e_x := PackedInt32Array()
var e_y := PackedInt32Array()
var e_hp := PackedInt32Array()
var e_maxhp := PackedInt32Array()
var e_task := PackedByteArray()
var e_mv := PackedByteArray()
var e_state := PackedByteArray()
var e_flags := PackedByteArray()
var e_target := PackedInt32Array() ## entity id, or NO_ID (tree targets use e_tx/e_ty)
var e_tx := PackedInt32Array() ## tile x: building/node top-left, or tree target
var e_ty := PackedInt32Array()
var e_cd := PackedInt32Array() ## attack cooldown (ticks)
var e_order := PackedInt32Array() ## MoveOrder id
var e_gx := PackedInt32Array() ## MV_POINT goal
var e_gy := PackedInt32Array()
var e_reach := PackedInt32Array()
var e_ax := PackedInt32Array() ## attack-move destination
var e_ay := PackedInt32Array()
var e_prog := PackedInt32Array() ## build/train progress, or node amount (milli)
var e_repath := PackedInt32Array() ## tick of next path/target refresh
var e_radius := PackedInt32Array()
var e_stance := PackedByteArray()

var paths: Dictionary = {} ## entity id -> PackedInt32Array of tiles
var path_i: Dictionary = {} ## entity id -> next waypoint index
var queues: Dictionary = {} ## building id -> Array[int] unit types
var rally: Dictionary = {} ## building id -> Vector2i (milli)
var repeat: Dictionary = {} ## building id -> unit type kept in production
var wall_tiles: Dictionary = {} ## tile index -> wall entity (walls and gates)
var gate_tiles: Dictionary = {} ## tile index -> owner, for gates
var wall_seg: Dictionary = {} ## wall entity -> segment key (posts have none)
var next_wall_line := 1
var breaching: Dictionary = {} ## unit -> true while routed through enemy walls
var _mask_cache: Dictionary = {} ## (version, player, breach) -> neighbor mask
var work_spot: Dictionary = {} ## villager -> [target, spot index] around a node or building
var face_dir: Dictionary = {} ## unit -> Vector2i: way to face after a formation move
var hold_at: Dictionary = {} ## unit -> Vector2i: its formation place, kept while idle
var nav_fail: Dictionary = {} ## unit -> [until tick, goal x, goal y] after a path search found no way
var field_tiles: Dictionary = {} ## tile index -> Mill/Plantation whose fields cover it
## Farmers a Mill or Plantation can take (its field plots).
const FIELD_CAP := 10
var town_halls: Array[int] = []
## Settlers sent to build: the gathering job to go back to afterwards.
var work_prev: Dictionary = {} ## unit -> [task, target, tx, ty]
## Treaty: until this tick, players can't harm each other (wildlife still can).
var treaty_until := 0
var node_ids: Array[int] = []
var building_ids: Array[int] = []
var treasure_ids: Array[int] = []
var socket_ids: Array[int] = []
var treasure_guards: Dictionary = {} ## treasure id -> Array[int] guardian ids
## Prowling predators: unit id -> [route (PackedInt32Array of x, y milli
## pairs), current leg, tick of the next leg].
var prowl: Dictionary = {}
var lodge_tribe: Dictionary = {} ## lodge building id -> tribe index
var village_tribe: Dictionary = {} ## native village building id -> tribe index
var garrison: Dictionary = {} ## Town Hall id -> Array[int] sheltered villagers
var garrison_prev: Dictionary = {} ## villager id -> [task, target, tx, ty] to resume
## Per-player visibility (deterministic; the AI uses it so it doesn't cheat).
var vis: Array[PackedByteArray] = []
var explored: Array[PackedByteArray] = []
var seen_buildings: Array[Dictionary] = [] ## per player: building id -> true
var rail_level := 1
var rail_len := 0 ## route length (milli)
var _rail_seg_len := PackedInt32Array()
var rail_socket_s := PackedInt32Array() ## route position of each rail socket

var orders: Dictionary = {} ## order id -> MoveOrder
var next_order_id: int = 1
## Flow fields are keyed by Vector2i(map version, goal tile index).
var flow_cache: Dictionary = {}
var flow_cache_fifo: Array[Vector2i] = []
var _inflight: Dictionary = {} ## key -> [FlowField, task id]
var _deferred: Array = [] ## [goal tile, base tick] waiting for their snapshot
## Build flow fields on worker threads as soon as a move is queued. A move
## applied at tick S always uses a field built from the map as it was at the
## start of tick S-1 (a snapshot every client has), so threading and network
## timing can't change the result.
var use_threads := true
const SNAP_RING := 32
var _snap_mask: Array = []
var _snap_ver := PackedInt32Array()
var _snap_tick := PackedInt32Array()

var pending: Dictionary = {} ## tick -> Array[Dictionary]
var _seq: int = 0
var _astar_left: int = 0

## Events from the last tick, for the view (shots, deaths, cleared trees...).
var events: Array = []

# Spatial hashes.
var _cell_head := PackedInt32Array()
var _cell_next := PackedInt32Array()
var _coarse_w: int
var _coarse_head := PackedInt32Array()
var _coarse_next := PackedInt32Array()
var _nx := PackedInt32Array()
var _ny := PackedInt32Array()

var last_flow_builds: int = 0


func _init(p_map: SimMap, seed_value: int) -> void:
	map = p_map
	rng = DetRng.new(seed_value)
	_cell_head.resize(map.width * map.height)
	_coarse_w = (map.width + COARSE - 1) / COARSE
	_coarse_head.resize(_coarse_w * ((map.height + COARSE - 1) / COARSE))
	_snap_mask.resize(SNAP_RING)
	_snap_ver.resize(SNAP_RING)
	_snap_tick.resize(SNAP_RING)
	_snap_tick.fill(-1)


## Standard 1v1 start: Town Halls, settlers, resources and starting stockpiles.
func setup_skirmish(num_players: int = 2, factions: Array = [], decks: Array = []) -> void:
	for p in num_players:
		var pl := Player.new()
		pl.id = p
		pl.faction = int(factions[p]) if p < factions.size() else Defs.F_AURELIAN
		pl.gather_pct.resize(Defs.SRC_COUNT)
		for r in 3:
			pl.res[r] = Defs.START_RES[r] * Fx.ONE
		var deck: Array = decks[p] if p < decks.size() and not (decks[p] as Array).is_empty() \
				else Defs.FACTIONS[pl.faction]["deck"]
		for c in deck:
			pl.deck.append(int(c))
		pl.used.resize(pl.deck.size())
		players.append(pl)
	for sp in map.node_spawns:
		add_node(sp[0], sp[1], sp[2])
	for v in map.villages:
		var vb := add_building(Defs.GAIA, Defs.B_VILLAGE, v[1], v[2], true)
		village_tribe[vb] = v[0]
		_add_socket(v[0], v[3], v[4])
	for sk in map.rail_sockets:
		_add_socket(Defs.SOCKET_RAIL, sk.x, sk.y)
	for sk in map.well_sockets:
		_add_socket(Defs.SOCKET_WELL, sk.x, sk.y)
	_setup_rail()
	for t in map.treasure_spawns:
		_add_treasure(t[0], t[1], t[2])
	_add_predators()
	for p in num_players:
		var s := map.starts[p]
		var hall := add_building(p, Defs.B_TOWN_HALL, s.x - 2, s.y - 2, true)
		for i in Defs.START_VILLAGERS:
			_spawn_near(hall, villager_type(p), p)
		players[p].hero = _spawn_near(hall, Defs.U_PATHFINDER, p)
	for p in num_players:
		var v := PackedByteArray()
		v.resize(map.width * map.height)
		vis.append(v)
		var ex := PackedByteArray()
		ex.resize(map.width * map.height)
		explored.append(ex)
		seen_buildings.append({})
	_update_pop()
	_update_vis()


func _add_socket(kind: int, tx: int, ty: int) -> int:
	var id := _new_entity(Defs.K_SOCKET, Defs.GAIA, kind, tx * Fx.ONE + Fx.ONE, ty * Fx.ONE + Fx.ONE)
	e_tx[id] = tx
	e_ty[id] = ty
	e_radius[id] = Fx.ONE
	e_target[id] = NO_ID # building on the socket
	socket_ids.append(id)
	return id


func _add_treasure(type: int, tx: int, ty: int) -> int:
	var id := _new_entity(Defs.K_TREASURE, Defs.GAIA, type, tx * Fx.ONE + Fx.HALF, ty * Fx.ONE + Fx.HALF)
	e_tx[id] = tx
	e_ty[id] = ty
	e_radius[id] = 350
	treasure_ids.append(id)
	var guards: Array[int] = []
	var k := 0
	for pair: Array in Defs.TREASURES[type]["guards"]:
		for _n in int(pair[1]):
			var ang := k * 2.4
			var gx := e_x[id] + int(cos(ang) * 1800.0)
			var gy := e_y[id] + int(sin(ang) * 1800.0)
			var t := map.nearest_passable(gx / Fx.ONE, gy / Fx.ONE)
			var g := add_unit(Defs.WILD, int(pair[0]), t.x * Fx.ONE + Fx.HALF, t.y * Fx.ONE + Fx.HALF)
			e_ax[g] = e_x[g]
			e_ay[g] = e_y[g]
			guards.append(g)
			k += 1
	treasure_guards[id] = guards
	return id


func _setup_rail() -> void:
	_rail_seg_len.clear()
	rail_len = 0
	var path := map.rail_path
	for k in path.size() - 1:
		var d := Fx.length((path[k + 1].x - path[k].x) * Fx.ONE, (path[k + 1].y - path[k].y) * Fx.ONE)
		_rail_seg_len.append(d)
		rail_len += d
	rail_socket_s.clear()
	for sid in socket_ids:
		if e_type[sid] != Defs.SOCKET_RAIL:
			continue
		# Route position nearest to the socket.
		var best := 0
		var best_d := 0x7FFFFFFF
		var s := 0
		while s <= rail_len:
			var p := rail_point(s)
			var d := Fx.length(p.x - e_x[sid], p.y - e_y[sid])
			if d < best_d:
				best_d = d
				best = s
			s += 250
		rail_socket_s.append(best)


## Point (milli) at distance s along the rail route.
func rail_point(s: int) -> Vector2i:
	var path := map.rail_path
	for k in _rail_seg_len.size():
		var L := _rail_seg_len[k]
		if s <= L or k == _rail_seg_len.size() - 1:
			s = clampi(s, 0, L)
			var ax := path[k].x * Fx.ONE + Fx.HALF
			var ay := path[k].y * Fx.ONE + Fx.HALF
			var bx := path[k + 1].x * Fx.ONE + Fx.HALF
			var by := path[k + 1].y * Fx.ONE + Fx.HALF
			return Vector2i(ax + (bx - ax) * s / maxi(L, 1), ay + (by - ay) * s / maxi(L, 1))
		s -= L
	return Vector2i(0, 0)


## Route position of caravan k at a tick (ping-pong along the route).
func cart_s(k: int, at_tick: int) -> int:
	if rail_len <= 0:
		return 0
	var cycle := rail_len * 2
	var s := (at_tick * Defs.RAIL_SPEED + k * cycle / Defs.RAIL_CARTS) % cycle
	return s if s < rail_len else cycle - s


# --- Entity creation ----------------------------------------------------------

func _new_entity(kind: int, owner: int, type: int, x: int, y: int) -> int:
	var id := entity_count
	entity_count += 1
	e_alive.append(1)
	e_kind.append(kind)
	e_owner.append(owner)
	e_type.append(type)
	e_x.append(x)
	e_y.append(y)
	e_hp.append(0)
	e_maxhp.append(0)
	e_task.append(TK_IDLE)
	e_mv.append(MV_NONE)
	e_state.append(0)
	e_flags.append(0)
	e_target.append(NO_ID)
	e_tx.append(0)
	e_ty.append(0)
	e_cd.append(0)
	e_order.append(0)
	e_gx.append(0)
	e_gy.append(0)
	e_reach.append(0)
	e_ax.append(0)
	e_ay.append(0)
	e_prog.append(0)
	e_repath.append(0)
	e_radius.append(0)
	e_stance.append(Defs.ST_AGGRESSIVE)
	_cell_next.append(-1)
	_coarse_next.append(-1)
	_nx.append(0)
	_ny.append(0)
	return id


func add_unit(owner: int, type: int, x: int, y: int) -> int:
	var id := _new_entity(Defs.K_UNIT, owner, type, x, y)
	var d: Dictionary = Defs.UNITS[type]
	var hp := unit_max_hp(type, owner)
	e_hp[id] = hp
	e_maxhp[id] = hp
	e_radius[id] = d["radius"]
	return id


func add_building(owner: int, type: int, tx: int, ty: int, complete: bool) -> int:
	var d: Dictionary = Defs.BUILDINGS[type]
	var sz: int = d["size"]
	var id := _new_entity(Defs.K_BUILDING, owner, type, tx * Fx.ONE + sz * Fx.HALF, ty * Fx.ONE + sz * Fx.HALF)
	e_tx[id] = tx
	e_ty[id] = ty
	e_radius[id] = sz * Fx.HALF
	var maxhp := building_max_hp(type, owner)
	e_maxhp[id] = maxhp
	if complete:
		e_state[id] = BS_ACTIVE
		e_hp[id] = maxhp
		e_prog[id] = 0 # for active buildings e_prog is training progress
	else:
		e_state[id] = BS_FOUNDATION
		e_hp[id] = maxi(1, maxhp / 10)
	map.set_rect(tx, ty, tx + sz - 1, ty + sz - 1, SimMap.T_BUILDING)
	_eject_units(tx, ty, sz)
	building_ids.append(id)
	if type == Defs.B_WALL:
		wall_tiles[map.idx(tx, ty)] = id
	if d.has("src"):
		# A ring of fields one tile wide around the building.
		for y in range(ty - 1, ty + sz + 1):
			for x in range(tx - 1, tx + sz + 1):
				if map.in_bounds(x, y) and (x < tx or y < ty or x >= tx + sz or y >= ty + sz):
					var fk := map.idx(x, y)
					if not field_tiles.has(fk):
						field_tiles[fk] = id
	if type == Defs.B_TOWN_HALL:
		town_halls.append(id)
	queues[id] = []
	return id


func add_node(type: int, tx: int, ty: int) -> int:
	var d: Dictionary = Defs.NODES[type]
	var sz: int = d["size"]
	var id := _new_entity(Defs.K_RESOURCE, Defs.GAIA, type, tx * Fx.ONE + sz * Fx.HALF, ty * Fx.ONE + sz * Fx.HALF)
	e_tx[id] = tx
	e_ty[id] = ty
	e_prog[id] = int(d["amount"]) * Fx.ONE
	e_radius[id] = sz * Fx.HALF if d["blocks"] else 300
	if d["blocks"]:
		map.set_rect(tx, ty, tx + sz - 1, ty + sz - 1, SimMap.T_NODE)
	node_ids.append(id)
	return id


## Moves units standing on a newly blocked footprint to the nearest open tile.
func _eject_units(tx: int, ty: int, sz: int) -> void:
	for i in entity_count:
		if e_alive[i] == 0 or e_kind[i] != Defs.K_UNIT:
			continue
		var ux := e_x[i] / Fx.ONE
		var uy := e_y[i] / Fx.ONE
		if ux >= tx and ux < tx + sz and uy >= ty and uy < ty + sz:
			var t := map.nearest_passable(ux, uy)
			if t.x >= 0:
				e_x[i] = t.x * Fx.ONE + Fx.HALF
				e_y[i] = t.y * Fx.ONE + Fx.HALF


## Spawns a unit on open ground next to a building, spreading out spawns.
func _spawn_near(building: int, type: int, owner: int) -> int:
	var tx := e_tx[building]
	var ty := e_ty[building]
	var sz := 1
	if e_kind[building] == Defs.K_BUILDING:
		sz = Defs.BUILDINGS[e_type[building]]["size"]
	elif e_kind[building] == Defs.K_SOCKET:
		sz = 2
	# Prefer the side facing the rally point / map center.
	var cx := map.width * Fx.HALF
	if rally.has(building):
		cx = (rally[building] as Vector2i).x
	var side := 1 if cx > e_x[building] else -1
	for r in range(1, 8):
		for k in range(-r, sz + r):
			var cand: Array[Vector2i] = [
				Vector2i(tx + sz - 1 + r if side > 0 else tx - r, ty + k),
				Vector2i(tx + k, ty + sz - 1 + r),
				Vector2i(tx + k, ty - r),
				Vector2i(tx - r if side > 0 else tx + sz - 1 + r, ty + k),
			]
			for c in cand:
				if map.passable(c.x, c.y):
					var jx := int(rng.next_u32() % 600) - 300
					var jy := int(rng.next_u32() % 600) - 300
					return add_unit(owner, type, c.x * Fx.ONE + Fx.HALF + jx, c.y * Fx.ONE + Fx.HALF + jy)
	var t := map.nearest_passable(tx, ty)
	return add_unit(owner, type, t.x * Fx.ONE + Fx.HALF, t.y * Fx.ONE + Fx.HALF)


# --- Stats --------------------------------------------------------------------

func unit_max_hp(type: int, owner: int) -> int:
	var d: Dictionary = Defs.UNITS[type]
	var pct := 100
	if owner < players.size():
		for b in players[owner].buffs:
			if int(d["tags"]) & int(b[0]) or int(b[3]) == type:
				pct += int(b[1])
	return int(d["hp"]) * pct / 100


func unit_attack(type: int, owner: int, melee: bool) -> int:
	var d: Dictionary = Defs.UNITS[type]
	var pct := 100
	if owner < players.size():
		for b in players[owner].buffs:
			if int(d["tags"]) & int(b[0]) or int(b[3]) == type:
				pct += int(b[2])
	return int(d["mdmg"] if melee else d["atk"]) * pct / 100


func building_max_hp(type: int, owner: int) -> int:
	var pct := 100
	if owner < players.size():
		pct += players[owner].bld_hp_pct
		for bs in players[owner].bstat:
			if int(bs[0]) == type:
				pct += int(bs[1])
	return int(Defs.BUILDINGS[type]["hp"]) * pct / 100


## A building's arrow/gun damage, with upgrades.
func building_attack(type: int, owner: int) -> int:
	var pct := 100
	if owner < players.size():
		for bs in players[owner].bstat:
			if int(bs[0]) == type:
				pct += int(bs[2])
	return int(Defs.BUILDINGS[type].get("atk", 0)) * pct / 100


func tags_of(i: int) -> int:
	match e_kind[i]:
		Defs.K_UNIT:
			return Defs.UNITS[e_type[i]]["tags"]
		Defs.K_BUILDING:
			return Defs.T_BUILDING
	return 0


func is_enemy(a_owner: int, b_owner: int) -> bool:
	return a_owner != b_owner and a_owner != Defs.GAIA and b_owner != Defs.GAIA


## Distance from a point to an entity's edge (milli).
func dist_to(i: int, px: int, py: int) -> int:
	var k := e_kind[i]
	if k == Defs.K_UNIT or k == Defs.K_TREASURE or (k == Defs.K_RESOURCE and not Defs.NODES[e_type[i]]["blocks"]):
		return maxi(0, Fx.length(e_x[i] - px, e_y[i] - py) - e_radius[i])
	var r := e_radius[i]
	var dx := maxi(absi(px - e_x[i]) - r, 0)
	var dy := maxi(absi(py - e_y[i]) - r, 0)
	return Fx.length(dx, dy)


# --- Commands -----------------------------------------------------------------

## Schedules a command for a tick. Commands are plain Dictionaries so they can
## be serialized and sent over the network as-is.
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
			prefetch_flow(gt, at_tick - 1)


func _sort_cmd(a: Dictionary, b: Dictionary) -> bool:
	if a["p"] != b["p"]:
		return a["p"] < b["p"]
	return a["seq"] < b["seq"]


func _apply(cmd: Dictionary) -> void:
	var p := int(cmd["p"])
	if p < 0 or p >= players.size() or players[p].defeated:
		if cmd.get("t", "") != "spawn":
			return
	match cmd.get("t", ""):
		"spawn":
			_cmd_spawn(p, int(cmd["n"]), int(cmd["x"]), int(cmd["y"]), int(cmd.get("ut", Defs.U_FUSILIER)))
		"move":
			_cmd_move(p, _own_units(p, cmd["u"]), int(cmd["x"]), int(cmd["y"]), int(cmd.get("am", 0)) == 1)
		"stop":
			for id in _own_units(p, cmd["u"]):
				_set_idle(id)
		"attack":
			_cmd_attack(p, _own_units(p, cmd["u"]), int(cmd["e"]))
		"gather":
			_cmd_gather(p, _own_units(p, cmd["u"]), int(cmd.get("e", NO_ID)), int(cmd.get("tx", -1)), int(cmd.get("ty", -1)))
		"build":
			_cmd_build(p, _own_units(p, cmd["u"]), int(cmd["b"]), int(cmd["tx"]), int(cmd["ty"]))
		"repair":
			_cmd_help_build(p, _own_units(p, cmd["u"]), int(cmd["e"]))
		"train":
			_cmd_train(p, int(cmd["e"]), int(cmd["ut"]), int(cmd.get("n", 1)), int(cmd.get("part", 0)) == 1)
		"cancel":
			_cmd_cancel(p, int(cmd["e"]), int(cmd.get("i", -1)))
		"age":
			_cmd_age(p, int(cmd["e"]), int(cmd["m"]))
		"ship":
			_cmd_ship(p, int(cmd["c"]))
		"wall":
			_cmd_wall(p, _own_units(p, cmd["u"]), cmd["tiles"])
		"gate":
			_cmd_gate(p, int(cmd["e"]), int(cmd.get("on", 1)) == 1)
		"formation":
			players[p].formation = clampi(int(cmd.get("f", 0)), 0, 2)
		"repeat":
			var rb := int(cmd["e"])
			if _valid_entity(rb) and e_owner[rb] == p and e_kind[rb] == Defs.K_BUILDING:
				var rut := int(cmd.get("ut", -1))
				if rut < 0 or not trains_of(rb).has(rut):
					repeat.erase(rb)
				else:
					repeat[rb] = rut
		"rally":
			_cmd_rally(p, int(cmd["e"]), int(cmd["x"]), int(cmd["y"]))
		"ransom":
			_cmd_ransom(p)
		"research":
			_cmd_research(p, int(cmd["e"]), int(cmd["k"]))
		"trade":
			_cmd_trade(p, int(cmd["r"]), int(cmd["buy"]) == 1)
		"bell":
			_cmd_bell(p, int(cmd["e"]))
		"unbell":
			_cmd_unbell(p, int(cmd["e"]))
		"volley":
			_cmd_volley(p, int(cmd["x"]), int(cmd["y"]))
		"stance":
			for id in _own_units(p, cmd["u"]):
				e_stance[id] = clampi(int(cmd["s"]), 0, 2)
		"surge":
			_cmd_surge(p)
		"rail_upgrade":
			_cmd_rail_upgrade(p)
		"resign":
			_defeat(p)
		"demolish":
			_cmd_demolish(p, cmd.get("e", []))


func _own_units(p: int, ids: Array) -> Array[int]:
	var out: Array[int] = []
	for v in ids:
		var id := int(v)
		if id >= 0 and id < entity_count and e_alive[id] == 1 and e_owner[id] == p \
				and e_kind[id] == Defs.K_UNIT and e_hp[id] > 0:
			out.append(id)
	return out


func _valid_entity(e: int) -> bool:
	return e >= 0 and e < entity_count and e_alive[e] == 1


func _cmd_spawn(player: int, count: int, tx: int, ty: int, utype: int) -> void:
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
					add_unit(player, utype, px, py)
					placed += 1
		r += 1


func _cmd_move(player: int, members: Array[int], gx: int, gy: int, attack_move: bool) -> void:
	if members.is_empty():
		return
	var goal_tile := map.nearest_passable(gx / Fx.ONE, gy / Fx.ONE)
	if goal_tile.x < 0:
		return
	if not map.passable_milli(gx, gy):
		gx = goal_tile.x * Fx.ONE + Fx.HALF
		gy = goal_tile.y * Fx.ONE + Fx.HALF
	var o := MoveOrder.new()
	o.id = next_order_id
	next_order_id += 1
	o.goal_x = gx
	o.goal_y = gy
	o.player = player
	o.field = _get_flow(goal_tile, tick - 1, player)
	o.arrive_r = 350 + Fx.isqrt(members.size()) * 330
	_form_up(o, player, members)
	orders[o.id] = o
	for id in members:
		_set_idle(id)
		e_order[id] = o.id
		o.refs += 1
		e_mv[id] = MV_ORDER
		e_task[id] = TK_AMOVE if attack_move else TK_MOVE
		var sp: Vector2i = o.slots.get(id, Vector2i(gx, gy))
		e_ax[id] = sp.x
		e_ay[id] = sp.y


func _cmd_attack(player: int, members: Array[int], target: int) -> void:
	if not _valid_entity(target) or not is_enemy(player, e_owner[target]):
		return
	for id in members:
		_set_idle(id)
		e_task[id] = TK_ATTACK
		e_target[id] = target


func _cmd_gather(player: int, members: Array[int], target: int, tx: int, ty: int) -> void:
	for id in members:
		if not Defs.is_villager(e_type[id]):
			continue
		if target >= 0:
			if not _valid_entity(target):
				continue
			var ok := e_kind[target] == Defs.K_RESOURCE
			if e_kind[target] == Defs.K_BUILDING and e_owner[target] == player \
					and Defs.BUILDINGS[e_type[target]].has("src"):
				ok = true
			if not ok:
				continue
			_set_idle(id)
			e_task[id] = TK_GATHER
			e_target[id] = target
		elif map.is_tree(tx, ty):
			_set_idle(id)
			e_task[id] = TK_GATHER
			e_target[id] = NO_ID
			# Two to a tree: the rest spread to the trees around it.
			var pick := Vector2i(tx, ty)
			if _choppers(tx, ty, id) >= 2:
				pick = _tree_near(tx, ty, id)
			e_tx[id] = pick.x
			e_ty[id] = pick.y


## The nearest workable tree to (x, y) with fewer than two choppers.
func _tree_near(x: int, y: int, i: int) -> Vector2i:
	for r in range(1, 5):
		var best := Vector2i(-1, -1)
		var best_d := 0x7FFFFFFF
		for dy in range(-r, r + 1):
			for dx in range(-r, r + 1):
				if absi(dx) != r and absi(dy) != r:
					continue
				if map.is_tree(x + dx, y + dy) and _tree_open(x + dx, y + dy) and _choppers(x + dx, y + dy, i) < 2:
					var d := dx * dx + dy * dy
					if d < best_d:
						best_d = d
						best = Vector2i(x + dx, y + dy)
		if best.x >= 0:
			return best
	return Vector2i(x, y)


func can_place(player: int, btype: int, tx: int, ty: int) -> bool:
	var d: Dictionary = Defs.BUILDINGS[btype]
	if int(d["age"]) > players[player].age:
		return false
	# A Town Hall can only be raised again once the old one is gone.
	if btype == Defs.B_TOWN_HALL and _first_hall_any(player) != NO_ID:
		return false
	if d.has("socket") and socket_at(btype, tx, ty) == NO_ID:
		return false
	if not map.rect_is(tx, ty, int(d["size"]), SimMap.T_GRASS):
		return false
	# Fields stay clear of other buildings.
	if not field_tiles.is_empty():
		for y in range(ty, ty + int(d["size"])):
			for x in range(tx, tx + int(d["size"])):
				if field_tiles.has(map.idx(x, y)):
					return false
	return true


## The free socket a socket building would occupy at (tx, ty), or NO_ID.
func socket_at(btype: int, tx: int, ty: int) -> int:
	var d: Dictionary = Defs.BUILDINGS[btype]
	if not d.has("socket"):
		return NO_ID
	for sid in socket_ids:
		if e_tx[sid] == tx and e_ty[sid] == ty and e_target[sid] == NO_ID \
				and socket_kind(sid) == d["socket"]:
			return sid
	return NO_ID


## "rail", "well" or "native".
func socket_kind(sid: int) -> String:
	if e_type[sid] == Defs.SOCKET_RAIL:
		return "rail"
	if e_type[sid] == Defs.SOCKET_WELL:
		return "well"
	return "native"


## Nearest free socket for a building type to a tile, within max_d tiles.
func nearest_socket(btype: int, x: int, y: int, max_d: int = 8) -> int:
	var d: Dictionary = Defs.BUILDINGS[btype]
	if not d.has("socket"):
		return NO_ID
	var best := NO_ID
	var best_d := max_d * Fx.ONE
	for sid in socket_ids:
		if e_target[sid] != NO_ID or socket_kind(sid) != d["socket"]:
			continue
		var dd := Fx.length(e_x[sid] - x * Fx.ONE, e_y[sid] - y * Fx.ONE)
		if dd < best_d:
			best_d = dd
			best = sid
	return best


## Units a building can train: by its owner's faction, and Trading Lodges
## train their tribe's warriors.
func trains_of(b: int) -> Array:
	if e_type[b] == Defs.B_LODGE:
		return [Defs.TRIBES[lodge_tribe.get(b, 0)]["unit"]] if lodge_tribe.has(b) else []
	var owner := e_owner[b]
	if owner < players.size():
		if e_type[b] == Defs.B_TOWN_HALL and players[owner].surged:
			return [Defs.FACTIONS[players[owner].faction]["surge_unit"]]
		var by_faction: Dictionary = Defs.FACTIONS[players[owner].faction]["trains"]
		if by_faction.has(e_type[b]):
			return by_faction[e_type[b]]
	return Defs.BUILDINGS[e_type[b]]["trains"]


## Technologies a building can research right now (not done, not queued).
func techs_of(b: int) -> Array[int]:
	var out: Array[int] = []
	var owner := e_owner[b]
	if owner >= players.size():
		return out
	var pl := players[owner]
	for k in Defs.TECHS.size():
		var t: Dictionary = Defs.TECHS[k]
		if int(t["at"]) != e_type[b] or pl.techs.has(k) or _tech_queued(owner, k):
			continue
		if t.has("tribe") and int(lodge_tribe.get(b, -1)) != int(t["tribe"]):
			continue
		if t.has("requires") and not pl.techs.has(int(t["requires"])):
			continue
		if t.has("unit") and not trains_of(b).has(int(t["unit"])):
			continue
		out.append(k)
	return out


func _tech_queued(owner: int, k: int) -> bool:
	for b in building_ids:
		if e_alive[b] == 1 and e_owner[b] == owner and (queues[b] as Array).has(Defs.TECH_BASE + k):
			return true
	return false


func villager_type(p: int) -> int:
	return Defs.FACTIONS[players[p].faction]["villager"]


func _cmd_build(player: int, members: Array[int], btype: int, tx: int, ty: int) -> void:
	if btype < 0 or btype >= Defs.BUILDINGS.size():
		return
	var builders: Array[int] = []
	var socket_bld := Defs.BUILDINGS[btype].has("socket") if btype >= 0 and btype < Defs.BUILDINGS.size() else false
	for id in members:
		if Defs.is_villager(e_type[id]) or (socket_bld and e_type[id] == Defs.U_PATHFINDER):
			builders.append(id)
	if builders.is_empty():
		return
	var pl := players[player]
	var d: Dictionary = Defs.BUILDINGS[btype]
	if not can_place(player, btype, tx, ty) or not pl.can_afford(d["cost"]):
		return
	pl.pay(d["cost"])
	var sock := socket_at(btype, tx, ty)
	var b := add_building(player, btype, tx, ty, false)
	if sock != NO_ID:
		e_target[sock] = b
		if socket_kind(sock) == "native":
			lodge_tribe[b] = e_type[sock]
	_cmd_help_build(player, builders, b)


## Pulls down the player's own buildings. A foundation not yet finished
## gives back everything it cost; a standing building gives nothing back.
func _cmd_demolish(player: int, ids: Variant) -> void:
	var list: Array = ids if ids is Array else [ids]
	for v in list:
		var b := int(v)
		if not _valid_entity(b) or e_owner[b] != player or e_kind[b] != Defs.K_BUILDING:
			continue
		if e_state[b] == BS_FOUNDATION:
			players[player].refund(Defs.BUILDINGS[e_type[b]]["cost"])
		events.append(["demolished", b])
		e_hp[b] = 0
		_kill(b)


func _cmd_help_build(player: int, members: Array[int], target: int) -> void:
	if not _valid_entity(target) or e_owner[target] != player or e_kind[target] != Defs.K_BUILDING:
		return
	if e_state[target] != BS_FOUNDATION and e_hp[target] >= e_maxhp[target]:
		# Tapping a finished Mill or Plantation with villagers means "gather".
		if Defs.BUILDINGS[e_type[target]].has("src"):
			_cmd_gather(player, members, target, -1, -1)
		return
	var socket_bld: bool = Defs.BUILDINGS[e_type[target]].has("socket")
	for id in members:
		if not Defs.is_villager(e_type[id]) and not (socket_bld and e_type[id] == Defs.U_PATHFINDER):
			continue
		# Remember the gathering job, to go back to once the building is up.
		var pv: Array = work_prev.get(id, [])
		if e_task[id] == TK_GATHER:
			pv = [TK_GATHER, e_target[id], e_tx[id], e_ty[id]]
		_set_idle(id)
		e_task[id] = TK_BUILD
		e_target[id] = target
		if not pv.is_empty():
			work_prev[id] = pv


## n units, in whole groups; `part` asks for a smaller group of exactly n
## (a player who can't pay for a whole one).
func _cmd_train(player: int, b: int, utype: int, n: int, part: bool = false) -> void:
	if not _valid_entity(b) or e_owner[b] != player or e_kind[b] != Defs.K_BUILDING:
		return
	if e_state[b] != BS_ACTIVE:
		return
	if not trains_of(b).has(utype):
		return
	var ud: Dictionary = Defs.UNITS[utype]
	var pl := players[player]
	if int(ud["age"]) > pl.age:
		return
	# Units always train in their group size (one queue slot per group),
	# and a group is only queued if all of it can be paid for.
	var q: Array = queues[b]
	var bs := Defs.batch_size(utype)
	# A smaller group asked for: at the per-unit time.
	if part and n >= 1 and n < bs:
		bs = n
	var groups := maxi(1, clampi(n, 1, 25) / bs)
	for _g in groups:
		if q.size() >= 10:
			break
		var ok := true
		var need := [0, 0, 0]
		var cost: Array = Defs.UNITS[utype]["cost"]
		for r in 3:
			need[r] = int(cost[r]) * bs * Fx.ONE
			if pl.res[r] < need[r]:
				ok = false
		if Defs.aether_cost(utype) * bs * Fx.ONE > pl.aether:
			ok = false
		if not ok:
			break
		for _k in bs:
			pl.pay_unit(utype)
		q.append(Defs.q_entry(utype, bs))


func _cmd_cancel(player: int, b: int, idx: int = -1) -> void:
	if not _valid_entity(b) or e_owner[b] != player or not queues.has(b):
		return
	var q: Array = queues[b]
	if q.is_empty():
		return
	if idx < 0 or idx >= q.size():
		idx = q.size() - 1
	var ut: int = q[idx]
	q.remove_at(idx)
	if ut >= Defs.TECH_BASE:
		players[player].refund(Defs.TECHS[ut - Defs.TECH_BASE]["cost"])
	else:
		for _k in Defs.q_count(ut):
			players[player].refund_unit(Defs.q_unit(ut))
	if idx == 0:
		e_prog[b] = 0


func _cmd_research(player: int, b: int, k: int) -> void:
	if not _valid_entity(b) or e_owner[b] != player or e_state[b] != BS_ACTIVE:
		return
	if k < 0 or k >= Defs.TECHS.size() or not techs_of(b).has(k):
		return
	var t: Dictionary = Defs.TECHS[k]
	var pl := players[player]
	if int(t["age"]) > pl.age or not pl.can_afford(t["cost"]):
		return
	var q: Array = queues[b]
	if q.size() >= 10:
		return
	pl.pay(t["cost"])
	q.append(Defs.TECH_BASE + k)


## Market: buy or sell 100 food or wood for gold. Prices drift with trades.
func _cmd_trade(player: int, res: int, buy: bool) -> void:
	if res < 0 or res > 1 or count_buildings(player, Defs.B_MARKET, false) == 0:
		return
	var pl := players[player]
	var price := pl.prices[res]
	if buy:
		if pl.res[Defs.R_GOLD] < price * Fx.ONE:
			return
		pl.res[Defs.R_GOLD] -= price * Fx.ONE
		pl.res[res] += 100 * Fx.ONE
		pl.prices[res] = mini(price + Defs.MARKET_STEP, 300)
	else:
		if pl.res[res] < 100 * Fx.ONE:
			return
		pl.res[res] -= 100 * Fx.ONE
		pl.res[Defs.R_GOLD] += price * 80 / 100 * Fx.ONE
		pl.prices[res] = maxi(price - Defs.MARKET_STEP, 30)


## Town bell: nearby villagers run into the Town Hall and shoot from it.
func _cmd_bell(player: int, hall: int) -> void:
	if not _valid_entity(hall) or e_owner[hall] != player or e_type[hall] != Defs.B_TOWN_HALL \
			or e_state[hall] != BS_ACTIVE:
		return
	if not garrison.has(hall):
		garrison[hall] = []
	var room := Defs.GARRISON_MAX - (garrison[hall] as Array).size()
	for i in entity_count:
		if room <= 0:
			break
		if e_alive[i] == 1 and e_kind[i] == Defs.K_UNIT and e_owner[i] == player and Defs.is_villager(e_type[i]) \
				and e_state[i] == US_NORMAL and e_task[i] != TK_GARRISON \
				and dist_to(hall, e_x[i], e_y[i]) < 18 * Fx.ONE:
			garrison_prev[i] = [e_task[i], e_target[i], e_tx[i], e_ty[i]]
			_set_idle(i)
			e_task[i] = TK_GARRISON
			e_target[i] = hall
			room -= 1


func _cmd_unbell(player: int, hall: int) -> void:
	if not garrison.has(hall) or not _valid_entity(hall) or e_owner[hall] != player:
		return
	_eject_garrison(hall)
	# Villagers still on their way turn back to work too.
	for i in entity_count:
		if e_alive[i] == 1 and e_task[i] == TK_GARRISON and e_target[i] == hall:
			_resume_after_garrison(i)


func _eject_garrison(hall: int) -> void:
	var list: Array = garrison.get(hall, [])
	var k := 0
	for u: int in list:
		if e_alive[u] == 0:
			continue
		var t := map.nearest_passable(e_tx[hall] + 4 + k % 3, e_ty[hall] + k / 3)
		e_x[u] = t.x * Fx.ONE + Fx.HALF
		e_y[u] = t.y * Fx.ONE + Fx.HALF
		e_state[u] = US_NORMAL
		_resume_after_garrison(u)
		k += 1
	garrison[hall] = []
	events.append(["unbell", hall])


func _resume_after_garrison(u: int) -> void:
	_set_idle(u)
	if garrison_prev.has(u):
		var pv: Array = garrison_prev[u]
		garrison_prev.erase(u)
		if int(pv[0]) == TK_GATHER or int(pv[0]) == TK_BUILD:
			e_task[u] = pv[0]
			e_target[u] = pv[1]
			e_tx[u] = pv[2]
			e_ty[u] = pv[3]


func garrison_count(hall: int) -> int:
	return (garrison.get(hall, []) as Array).size()


## Pathfinder ability: a volley that hits every enemy around a point.
func _cmd_volley(player: int, x: int, y: int) -> void:
	var pl := players[player]
	var h := pl.hero
	if h == NO_ID or e_alive[h] == 0 or e_hp[h] <= 0 or pl.volley_cd > 0:
		return
	if Fx.length(e_x[h] - x, e_y[h] - y) > Defs.VOLLEY_RANGE:
		return
	pl.volley_cd = Defs.VOLLEY_COOLDOWN
	var mult: Dictionary = Defs.UNITS[Defs.U_PATHFINDER]["mult"]
	for i in entity_count:
		if e_alive[i] == 1 and e_kind[i] == Defs.K_UNIT and is_enemy(player, e_owner[i]) and e_hp[i] > 0 \
				and e_state[i] == US_NORMAL and Fx.length(e_x[i] - x, e_y[i] - y) <= Defs.VOLLEY_RADIUS:
			_hit(h, i, Defs.VOLLEY_DMG, mult, true)
	events.append(["volley", h, x, y])


## The Aether Surge: every villager becomes an aether soldier, aether flows
## twice as fast, and villagers can never be trained again.
func _cmd_surge(player: int) -> void:
	var pl := players[player]
	if pl.surged or pl.age < Defs.MAX_AGE or pl.aether < Defs.SURGE_AETHER * Fx.ONE \
			or not pl.can_afford(Defs.SURGE_COST):
		return
	pl.pay(Defs.SURGE_COST)
	pl.aether -= Defs.SURGE_AETHER * Fx.ONE
	pl.surged = true
	var su: int = Defs.FACTIONS[pl.faction]["surge_unit"]
	for hall in garrison.keys():
		if e_alive[hall] == 1 and e_owner[hall] == player:
			_eject_garrison(hall)
	for i in entity_count:
		if e_alive[i] == 1 and e_kind[i] == Defs.K_UNIT and e_owner[i] == player and Defs.is_villager(e_type[i]):
			_set_idle(i)
			e_type[i] = su
			var m := unit_max_hp(su, player)
			e_hp[i] = m
			e_maxhp[i] = m
			e_radius[i] = Defs.UNITS[su]["radius"]
	for b in building_ids:
		if e_alive[b] == 1 and e_owner[b] == player and e_type[b] == Defs.B_TOWN_HALL:
			queues[b] = []
			e_prog[b] = 0
	events.append(["surge", player])


func _cmd_age(player: int, b: int, minister: int) -> void:
	var pl := players[player]
	if pl.aging_left > 0 or pl.age >= Defs.MAX_AGE:
		return
	if not _valid_entity(b) or e_owner[b] != player or e_type[b] != Defs.B_TOWN_HALL \
			or e_kind[b] != Defs.K_BUILDING:
		return
	var next := pl.age + 1
	var cost: Array = Defs.AGE_COST[next]
	if not pl.can_afford(cost):
		return
	pl.pay(cost)
	pl.aging_left = Defs.AGE_TIME[next]
	pl.aging_minister = clampi(minister, 0, (Defs.leaders(pl.faction)[next] as Array).size() - 1)
	pl.aging_hall = b


func _cmd_ship(player: int, deck_idx: int) -> void:
	var pl := players[player]
	if deck_idx < 0 or deck_idx >= pl.deck.size() or pl.used[deck_idx] == 1:
		return
	if pl.ship_card != NO_ID or pl.renown < pl.ship_cost():
		return
	var card: Dictionary = Defs.CARDS[pl.deck[deck_idx]]
	if int(card["age"]) > pl.age:
		return
	pl.renown -= pl.ship_cost()
	pl.ships_sent += 1
	pl.used[deck_idx] = 1
	pl.ship_card = pl.deck[deck_idx]
	pl.ship_tick = tick + Defs.SHIP_DELAY


func _cmd_ransom(player: int) -> void:
	var pl := players[player]
	var h := pl.hero
	if h == NO_ID or e_alive[h] == 0 or e_hp[h] > 0:
		return
	var hall := _first_hall(player)
	var cost := [0, 0, 200]
	if hall == NO_ID or not pl.can_afford(cost):
		return
	pl.pay(cost)
	var t := map.nearest_passable(e_tx[hall] + 5, e_ty[hall] + 2)
	e_x[h] = t.x * Fx.ONE + Fx.HALF
	e_y[h] = t.y * Fx.ONE + Fx.HALF
	_revive(h)


func _cmd_rail_upgrade(player: int) -> void:
	if rail_level >= 3:
		return
	var pl := players[player]
	var next := rail_level + 1
	if pl.age < next:
		return
	var owns := false
	for sid in socket_ids:
		var b := e_target[sid]
		if e_type[sid] == Defs.SOCKET_RAIL and b != NO_ID and e_alive[b] == 1 and e_owner[b] == player \
				and e_state[b] == BS_ACTIVE:
			owns = true
	if not owns or not pl.can_afford(Defs.RAIL_UPGRADE_COST[next]):
		return
	pl.pay(Defs.RAIL_UPGRADE_COST[next])
	rail_level = next
	events.append(["rail", player, rail_level])


func _cmd_rally(player: int, b: int, x: int, y: int) -> void:
	if _valid_entity(b) and e_owner[b] == player and e_kind[b] == Defs.K_BUILDING:
		rally[b] = Vector2i(x, y)


# --- Orders, flow fields and paths ----------------------------------------------

func _set_idle(id: int) -> void:
	work_prev.erase(id)
	breaching.erase(id)
	hold_at.erase(id)
	face_dir.erase(id)
	work_spot.erase(id)
	_release_order(id)
	e_task[id] = TK_IDLE
	e_mv[id] = MV_NONE
	e_target[id] = NO_ID
	e_flags[id] = 0
	paths.erase(id)
	path_i.erase(id)


func _release_order(id: int) -> void:
	var oid := e_order[id]
	if oid <= 0:
		return
	e_order[id] = 0
	if orders.has(oid):
		var o: MoveOrder = orders[oid]
		o.refs -= 1
		if o.refs <= 0:
			orders.erase(oid)


## Records the map state at the start of a tick.
func _snapshot(t: int) -> void:
	var k := t % SNAP_RING
	_snap_mask[k] = map.nbr_mask
	_snap_ver[k] = map.version
	_snap_tick[k] = t


func _snap_index(t: int) -> int:
	if t < 0:
		t = 0
	var k := t % SNAP_RING
	return k if _snap_tick[k] == t else -1


## Starts building, on a worker thread, the flow field a move applied at
## `base_tick` + 1 will need.
func prefetch_flow(goal_tile: Vector2i, base_tick: int) -> void:
	if not use_threads:
		return
	base_tick = maxi(base_tick, 0)
	if base_tick == tick and _snap_index(tick) < 0:
		_snapshot(tick) # nothing changes between now and the start of this tick
	var k := _snap_index(base_tick)
	if k < 0:
		if base_tick > tick:
			_deferred.append([goal_tile, base_tick])
		return
	var key := Vector2i(_snap_ver[k], map.idx(goal_tile.x, goal_tile.y))
	if flow_cache.has(key) or _inflight.has(key):
		return
	var f := FlowField.new()
	var tid := WorkerThreadPool.add_task(
		f.build_from.bind(_snap_mask[k], map.width, map.height, goal_tile, _snap_ver[k]),
		false, "flow_field")
	_inflight[key] = [f, tid]


func _get_flow(goal_tile: Vector2i, base_tick: int, player: int = -1, breach: bool = false) -> FlowField:
	# Players with gates (or routing through enemy walls) get their own field.
	if player >= 0 and (breach or _has_gates(player)):
		var pkey := Vector2i(-(map.version * 16 + player * 2 + (1 if breach else 0) + 1), map.idx(goal_tile.x, goal_tile.y))
		if flow_cache.has(pkey):
			return flow_cache[pkey]
		var pf := FlowField.new()
		pf.build_from(mask_for(player, breach), map.width, map.height, goal_tile, map.version)
		last_flow_builds += 1
		flow_cache[pkey] = pf
		flow_cache_fifo.append(pkey)
		if flow_cache_fifo.size() > FLOW_CACHE_SIZE:
			flow_cache.erase(flow_cache_fifo.pop_front())
		return pf
	var k := _snap_index(maxi(base_tick, 0))
	var mask: PackedByteArray = _snap_mask[k] if k >= 0 else map.nbr_mask
	var ver: int = _snap_ver[k] if k >= 0 else map.version
	var key := Vector2i(ver, map.idx(goal_tile.x, goal_tile.y))
	if flow_cache.has(key):
		return flow_cache[key]
	var f: FlowField = null
	if _inflight.has(key):
		var entry: Array = _inflight[key]
		_inflight.erase(key)
		WorkerThreadPool.wait_for_task_completion(entry[1])
		f = entry[0]
	else:
		f = FlowField.new()
		f.build_from(mask, map.width, map.height, goal_tile, ver)
	last_flow_builds += 1
	flow_cache[key] = f
	flow_cache_fifo.append(key)
	if flow_cache_fifo.size() > FLOW_CACHE_SIZE:
		flow_cache.erase(flow_cache_fifo.pop_front())
	return f


## Points a unit at (x, y); it stops within `reach`. It uses a straight walk
## when that's clear, and a bounded A* path otherwise.
func nav_to(i: int, x: int, y: int, reach: int) -> void:
	# Don't search again for a goal that just proved unreachable.
	if nav_fail.has(i):
		var nf: Array = nav_fail[i]
		if tick < int(nf[0]) and absi(x - int(nf[1])) < 700 and absi(y - int(nf[2])) < 700:
			return
		nav_fail.erase(i)
	if e_mv[i] == MV_POINT and absi(e_gx[i] - x) < 700 and absi(e_gy[i] - y) < 700:
		e_reach[i] = reach
		return
	_release_order(i)
	e_mv[i] = MV_POINT
	e_gx[i] = x
	e_gy[i] = y
	e_reach[i] = reach
	paths.erase(i)
	path_i.erase(i)
	if not SimNav.line_clear(map, e_x[i], e_y[i], x, y, reach):
		paths[i] = PackedInt32Array() # computed when budget allows
		path_i[i] = 0


## Navigates to an entity (building, node or unit), stopping at `reach` from
## its edge.
func nav_to_entity(i: int, t: int, reach: int) -> void:
	var tx := e_x[t]
	var ty := e_y[t]
	if e_kind[t] != Defs.K_UNIT:
		# Aim at the nearest point on the footprint edge.
		var r := e_radius[t]
		tx = clampi(e_x[i], e_x[t] - r, e_x[t] + r)
		ty = clampi(e_y[i], e_y[t] - r, e_y[t] + r)
	nav_to(i, tx, ty, reach)


# --- Tick ---------------------------------------------------------------------

func step() -> void:
	events.clear()
	_snapshot(tick)
	if not _deferred.is_empty():
		var later: Array = []
		for d: Array in _deferred:
			if int(d[1]) == tick:
				prefetch_flow(d[0], d[1])
			elif int(d[1]) > tick:
				later.append(d)
		_deferred = later
	if pending.has(tick):
		var list: Array = pending[tick]
		list.sort_custom(_sort_cmd)
		for c: Dictionary in list:
			_apply(c)
		pending.erase(tick)
	_astar_left = ASTAR_BUDGET
	_update_players()
	_rebuild_spatial()
	_update_buildings()
	_update_rail()
	_update_treasures()
	_update_units()
	_move_units()
	_cleanup_dead()
	if tick % 10 == 0:
		_update_vis()
		_heal_near_halls()
	_update_pop()
	_check_victory()
	tick += 1


func _update_pop() -> void:
	for pl in players:
		pl.pop = 0
		pl.pop_cap = 0
	for i in entity_count:
		if e_alive[i] == 0 or e_owner[i] >= players.size():
			continue
		if e_kind[i] == Defs.K_UNIT:
			players[e_owner[i]].pop += int(Defs.UNITS[e_type[i]]["pop"])
		elif e_kind[i] == Defs.K_BUILDING and e_state[i] == BS_ACTIVE:
			players[e_owner[i]].pop_cap += int(Defs.BUILDINGS[e_type[i]]["pop"])
	for pl in players:
		pl.pop_cap = mini(pl.pop_cap, Defs.POP_MAX)


func _update_players() -> void:
	for pl in players:
		if pl.defeated:
			continue
		if pl.volley_cd > 0:
			pl.volley_cd -= 1
		# Capital shipment arrival.
		if pl.ship_card != NO_ID and tick >= pl.ship_tick:
			var hall := _first_hall(pl.id)
			# With the Town Hall down, the shipment waits for the new one.
			if hall != NO_ID:
				_apply_effect(pl, Defs.CARDS[pl.ship_card], hall)
				events.append(["ship", pl.id, pl.ship_card])
				pl.ship_card = NO_ID
		# Age research.
		if pl.aging_left > 0:
			if not _valid_entity(pl.aging_hall):
				# Hall destroyed: research lost, refund half.
				var cost: Array = Defs.AGE_COST[pl.age + 1]
				for r in 3:
					pl.res[r] += int(cost[r]) * Fx.HALF
				pl.aging_left = 0
			else:
				pl.aging_left -= 1
				if pl.aging_left == 0:
					pl.age += 1
					var m: Dictionary = (Defs.leaders(pl.faction)[pl.age] as Array)[pl.aging_minister]
					_apply_effect(pl, m, pl.aging_hall)
					pl.renown += 100 * Fx.ONE
					events.append(["age", pl.id, pl.age])


func _first_hall(p: int) -> int:
	for h in town_halls:
		if e_alive[h] == 1 and e_owner[h] == p and e_state[h] == BS_ACTIVE:
			return h
	return NO_ID


## Applies a card or minister effect.
func _apply_effect(pl: Player, fx: Dictionary, at_building: int) -> void:
	if fx.has("aether"):
		pl.aether += int(fx["aether"]) * Fx.ONE
	if fx.has("res"):
		for r in 3:
			pl.res[r] += int(fx["res"][r]) * Fx.ONE
	if fx.has("units"):
		for pair: Array in fx["units"]:
			for _k in int(pair[1]):
				var u := _spawn_near(at_building, int(pair[0]), pl.id)
				if rally.has(at_building):
					var rp: Vector2i = rally[at_building]
					nav_to(u, rp.x, rp.y, 600)
					e_task[u] = TK_MOVE
	if fx.has("gather"):
		for src: int in fx["gather"]:
			pl.gather_pct[src] += int(fx["gather"][src])
	if fx.has("buff"):
		var b: Dictionary = fx["buff"]
		pl.buffs.append([int(b["tags"]), int(b["hp"]), int(b["atk"]), int(b.get("unit", -1))])
		# Scale existing units' HP.
		for i in entity_count:
			if e_alive[i] == 1 and e_kind[i] == Defs.K_UNIT and e_owner[i] == pl.id:
				var nm := unit_max_hp(e_type[i], pl.id)
				if nm != e_maxhp[i]:
					e_hp[i] = e_hp[i] * nm / e_maxhp[i]
					e_maxhp[i] = nm
	if fx.has("bstat"):
		var bsd: Dictionary = fx["bstat"]
		for bt: int in bsd["types"]:
			pl.bstat.append([bt, int(bsd["hp"]), int(bsd["atk"])])
		for i in building_ids:
			if e_alive[i] == 1 and e_owner[i] == pl.id:
				var nm2 := building_max_hp(e_type[i], pl.id)
				if nm2 != e_maxhp[i]:
					e_hp[i] = e_hp[i] * nm2 / e_maxhp[i]
					e_maxhp[i] = nm2
	if fx.has("bld_hp"):
		pl.bld_hp_pct += int(fx["bld_hp"])
		for i in building_ids:
			if e_alive[i] == 1 and e_owner[i] == pl.id:
				var nm := building_max_hp(e_type[i], pl.id)
				e_hp[i] = e_hp[i] * nm / e_maxhp[i]
				e_maxhp[i] = nm


func _rebuild_spatial() -> void:
	_cell_head.fill(-1)
	_coarse_head.fill(-1)
	var w := map.width
	for i in entity_count:
		if e_alive[i] == 0:
			continue
		var kind := e_kind[i]
		if kind != Defs.K_UNIT and kind != Defs.K_BUILDING:
			continue
		if kind == Defs.K_UNIT and e_state[i] == US_GARRISONED:
			continue
		var c := (e_y[i] / Fx.ONE / COARSE) * _coarse_w + (e_x[i] / Fx.ONE / COARSE)
		_coarse_next[i] = _coarse_head[c]
		_coarse_head[c] = i
		if kind == Defs.K_UNIT:
			var t := (e_y[i] / Fx.ONE) * w + (e_x[i] / Fx.ONE)
			_cell_next[i] = _cell_head[t]
			_cell_head[t] = i


## Nearest enemy of `owner` within `radius` of (x, y). Units are preferred
## over buildings. Ties break toward the lower id.
func find_enemy(owner: int, x: int, y: int, radius: int, units_only: bool = false) -> int:
	var best := NO_ID
	var best_d := 0x7FFFFFFF
	var best_b := NO_ID
	var best_bd := 0x7FFFFFFF
	if owner == Defs.GAIA:
		return NO_ID # Gaia has no enemies (is_enemy)
	var peace := tick < treaty_until and owner < players.size()
	var cr := radius / (COARSE * Fx.ONE) + 1
	var ccx := x / Fx.ONE / COARSE
	var ccy := y / Fx.ONE / COARSE
	var ch := _coarse_head.size() / _coarse_w
	for cy in range(maxi(ccy - cr, 0), mini(ccy + cr, ch - 1) + 1):
		for cx in range(maxi(ccx - cr, 0), mini(ccx + cr, _coarse_w - 1) + 1):
			var j := _coarse_head[cy * _coarse_w + cx]
			while j != -1:
				# Hot in battles: is_enemy and dist_to written out, and anything
				# outside the search square skipped before any square root.
				var oj := e_owner[j]
				if oj != owner and oj != Defs.GAIA and e_hp[j] > 0 and not (peace and oj < players.size()):
					var dx := e_x[j] - x
					var dy := e_y[j] - y
					var rj := e_radius[j]
					var lim := radius + rj
					if absi(dx) <= lim and absi(dy) <= lim:
						if e_kind[j] == Defs.K_UNIT:
							# dist_to <= radius exactly when isqrt(dx²+dy²) <= lim.
							var sq := dx * dx + dy * dy
							if sq < (lim + 1) * (lim + 1):
								var d := maxi(0, Fx.isqrt(sq) - rj)
								if d < best_d:
									best_d = d
									best = j
						elif not units_only and e_type[j] != Defs.B_WALL:
							var d := dist_to(j, x, y)
							if d <= radius and d < best_bd:
								best_bd = d
								best_b = j
				j = _coarse_next[j]
	return best if best != NO_ID else best_b


func _update_rail() -> void:
	if rail_len <= 0:
		return
	for k in Defs.RAIL_CARTS:
		var s0 := cart_s(k, tick - 1)
		var s1 := cart_s(k, tick)
		var lo := mini(s0, s1)
		var hi := maxi(s0, s1)
		var j := 0
		for sid in socket_ids:
			if e_type[sid] != Defs.SOCKET_RAIL:
				continue
			var ss := rail_socket_s[j]
			j += 1
			if ss < lo or ss >= hi or absi(s1 - s0) > Defs.RAIL_SPEED * 2:
				continue
			var b := e_target[sid]
			if b == NO_ID or e_alive[b] == 0 or e_state[b] != BS_ACTIVE or e_owner[b] >= players.size():
				continue
			var pl := players[e_owner[b]]
			pl.res[Defs.R_GOLD] += Defs.RAIL_GOLD[rail_level] * Fx.ONE
			pl.gathered[Defs.R_GOLD] += Defs.RAIL_GOLD[rail_level] * Fx.ONE
			pl.renown += Defs.RAIL_RENOWN[rail_level] * Fx.ONE
			events.append(["rail_pay", b])


func _update_treasures() -> void:
	for t in treasure_ids:
		if e_alive[t] == 0 or (tick + t) % 5 != 0:
			continue
		var guarded := false
		for g in treasure_guards[t]:
			if e_alive[g] == 1:
				guarded = true
				break
		if guarded:
			continue
		# First player unit (lowest id) standing on it claims it.
		var tx := e_x[t] / Fx.ONE
		var ty := e_y[t] / Fx.ONE
		var finder := NO_ID
		for cy in range(ty - 1, ty + 2):
			for cx in range(tx - 1, tx + 2):
				if not map.in_bounds(cx, cy):
					continue
				var j := _cell_head[cy * map.width + cx]
				while j != -1:
					if e_owner[j] < players.size() and e_hp[j] > 0 \
							and Fx.length(e_x[j] - e_x[t], e_y[j] - e_y[t]) < 1300 \
							and (finder == NO_ID or j < finder):
						finder = j
					j = _cell_next[j]
		if finder == NO_ID:
			continue
		var pl := players[e_owner[finder]]
		var reward: Dictionary = Defs.TREASURES[e_type[t]]
		_apply_effect(pl, reward, t)
		if reward.has("renown"):
			pl.renown += int(reward["renown"]) * Fx.ONE
		pl.treasures += 1
		# The Pathfinder grows stronger with each treasure claimed.
		var h := pl.hero
		if h != NO_ID and e_alive[h] == 1:
			var gain := int(Defs.UNITS[Defs.U_PATHFINDER]["hp"]) * 6 / 100
			e_maxhp[h] += gain
			if e_hp[h] > 0:
				e_hp[h] += gain
		e_alive[t] = 0
		events.append(["treasure", pl.id, e_type[t], t])


func _update_buildings() -> void:
	for b in building_ids:
		if e_alive[b] == 0 or e_state[b] != BS_ACTIVE:
			continue
		var owner := e_owner[b]
		if owner >= players.size():
			continue
		var d: Dictionary = Defs.BUILDINGS[e_type[b]]
		if e_type[b] == Defs.B_LODGE and (tick + b) % 10 == 0:
			players[owner].renown += 2 * Fx.ONE
		if e_type[b] == Defs.B_WELL_TOWER:
			players[owner].aether += Defs.AETHER_RATE * (2 if players[owner].surged else 1)
		# Production and research. Auto-repeat tops up an empty queue.
		var q: Array = queues[b]
		if q.is_empty() and repeat.has(b) and (tick + b) % 5 == 0:
			var rut: int = repeat[b]
			_cmd_train(owner, b, rut, Defs.batch_size(rut))
		if not q.is_empty() and int(q[0]) >= Defs.TECH_BASE:
			var k: int = int(q[0]) - Defs.TECH_BASE
			var tech: Dictionary = Defs.TECHS[k]
			e_prog[b] += 1
			if e_prog[b] >= int(tech["time"]):
				e_prog[b] = 0
				q.pop_front()
				var pt := players[owner]
				pt.techs[k] = true
				_apply_effect(pt, tech, b)
				events.append(["tech", owner, k])
		elif not q.is_empty():
			var ut := Defs.q_unit(q[0])
			var cnt := Defs.q_count(q[0])
			var ud: Dictionary = Defs.UNITS[ut]
			var pl := players[owner]
			# A batch waits until there's room for all of it.
			if e_prog[b] > 0 or pl.pop + int(ud["pop"]) * cnt <= pl.pop_cap:
				e_prog[b] += 1
				if e_prog[b] >= Defs.batch_time(ut, cnt):
					e_prog[b] = 0
					q.pop_front()
					for _k in cnt:
						var u := _spawn_near(b, ut, owner)
						pl.pop += int(ud["pop"])
						_send_to_rally(b, u)
						events.append(["trained", u])
		# Defensive fire.
		if d.has("atk"):
			if e_cd[b] > 0:
				e_cd[b] -= 1
			elif (tick + b) % 3 == 0:
				var t := find_enemy(owner, e_x[b], e_y[b], int(d["rng"]) + e_radius[b], true)
				if t != NO_ID:
					var g := garrison_count(b)
					_hit(b, t, building_attack(e_type[b], owner) + g * Defs.GARRISON_BONUS, {}, true)
					e_cd[b] = maxi(int(d["cd"]) - g / 2, 8)


func _send_to_rally(b: int, u: int) -> void:
	if not rally.has(b):
		return
	var rp: Vector2i = rally[b]
	# Rallying a villager onto a resource or foundation puts it to work.
	if Defs.is_villager(e_type[u]):
		for n in node_ids:
			if e_alive[n] == 1 and dist_to(n, rp.x, rp.y) < 400:
				e_task[u] = TK_GATHER
				e_target[u] = n
				return
		if map.is_tree(rp.x / Fx.ONE, rp.y / Fx.ONE):
			e_task[u] = TK_GATHER
			e_target[u] = NO_ID
			e_tx[u] = rp.x / Fx.ONE
			e_ty[u] = rp.y / Fx.ONE
			return
		for bb in building_ids:
			if e_alive[bb] == 1 and e_owner[bb] == e_owner[u] and dist_to(bb, rp.x, rp.y) == 0:
				if e_state[bb] == BS_FOUNDATION:
					e_task[u] = TK_BUILD
					e_target[u] = bb
					return
				if Defs.BUILDINGS[e_type[bb]].has("src"):
					e_task[u] = TK_GATHER
					e_target[u] = bb
					return
	e_task[u] = TK_MOVE
	nav_to(u, rp.x, rp.y, 500)


# --- Unit behavior ------------------------------------------------------------

func _update_units() -> void:
	for i in entity_count:
		if e_alive[i] == 0 or e_kind[i] != Defs.K_UNIT:
			continue
		if e_state[i] == US_GARRISONED:
			continue
		if e_hp[i] <= 0:
			_think_knocked_out(i)
			continue
		if e_cd[i] > 0:
			e_cd[i] -= 1
		match e_task[i]:
			TK_IDLE:
				_think_idle(i)
			TK_MOVE:
				if e_mv[i] == MV_NONE:
					e_task[i] = TK_IDLE
			TK_AMOVE:
				_think_amove(i)
			TK_ATTACK:
				_think_attack(i)
			TK_GATHER:
				_think_gather(i)
			TK_BUILD:
				_think_build(i)
			TK_GARRISON:
				_think_garrison(i)


## A knocked-out hero is revived by a friendly unit staying close.
func _think_knocked_out(i: int) -> void:
	var w := map.width
	var tx := e_x[i] / Fx.ONE
	var ty := e_y[i] / Fx.ONE
	var helped := false
	for cy in range(maxi(ty - 1, 0), mini(ty + 2, map.height)):
		for cx in range(maxi(tx - 1, 0), mini(tx + 2, w)):
			var j := _cell_head[cy * w + cx]
			while j != -1:
				if j != i and e_owner[j] == e_owner[i] and e_hp[j] > 0 \
						and Fx.length(e_x[j] - e_x[i], e_y[j] - e_y[i]) < 1600:
					helped = true
				j = _cell_next[j]
	if helped:
		e_prog[i] += 1
		if e_prog[i] >= 60:
			_revive(i)


func _revive(i: int) -> void:
	e_hp[i] = e_maxhp[i] / 2
	e_prog[i] = 0
	e_state[i] = 0
	_set_idle(i)
	events.append(["revive", i])


func _scan_due(i: int, period: int) -> bool:
	return (tick + i) % period == 0


func _think_garrison(i: int) -> void:
	var h := e_target[i]
	if not _valid_entity(h) or e_state[h] != BS_ACTIVE:
		_resume_after_garrison(i)
		return
	if dist_to(h, e_x[i], e_y[i]) > e_radius[i] + 300:
		if e_mv[i] == MV_NONE or e_repath[i] <= tick:
			e_repath[i] = tick + 20
			nav_to_entity(i, h, e_radius[i] + 200)
		return
	var list: Array = garrison.get(h, [])
	if list.size() >= Defs.GARRISON_MAX:
		_resume_after_garrison(i)
		return
	list.append(i)
	garrison[h] = list
	_set_idle(i)
	e_state[i] = US_GARRISONED
	e_x[i] = e_x[h]
	e_y[i] = e_y[h]


## How far a unit may chase from its post before giving up, by stance.
func _leash(i: int) -> int:
	match e_stance[i]:
		Defs.ST_DEFENSIVE:
			return 6000
		Defs.ST_STAND:
			return 0
	return int(Defs.UNITS[e_type[i]]["los"]) * 2


func _think_idle(i: int) -> void:
	# Pushed out of formation: step back into place.
	if hold_at.has(i) and e_mv[i] == MV_NONE and _scan_due(i, 6):
		var hp: Vector2i = hold_at[i]
		if Fx.length(hp.x - e_x[i], hp.y - e_y[i]) > 420:
			# Only straight back: no pathfinding for a nudge.
			if SimNav.line_clear(map, e_x[i], e_y[i], hp.x, hp.y):
				nav_to(i, hp.x, hp.y, 80)
			else:
				hold_at.erase(i)
	if Defs.is_villager(e_type[i]) or not _scan_due(i, 6):
		return
	var d: Dictionary = Defs.UNITS[e_type[i]]
	var scan := int(d["los"])
	if e_stance[i] == Defs.ST_STAND:
		scan = maxi(int(d["rng"]), e_radius[i] + 400)
	var t := find_enemy(e_owner[i], e_x[i], e_y[i], scan)
	if t != NO_ID:
		e_task[i] = TK_ATTACK
		e_target[i] = t
		e_flags[i] = F_AUTO_TARGET
		if e_owner[i] != Defs.WILD: # guardians keep their lair as home
			e_ax[i] = e_x[i]
			e_ay[i] = e_y[i]
	elif prowl.has(i) and tick >= int(prowl[i][2]):
		_next_prowl_leg(i)


## Wolf packs and lone bears from the map. Pack members share a loop, each a
## little apart, and set off along it together.
func _add_predators() -> void:
	var n := 0
	for pd: Array in map.predators:
		var dv: Vector2i = RING64[(n * 23) % 64]
		var ox := dv.x * 7 / 10
		var oy := dv.y * 7 / 10
		var t := map.nearest_passable(int(pd[1]), int(pd[2]))
		var at := _spread(t, ox, oy)
		var g := add_unit(Defs.WILD, int(pd[0]), at.x, at.y)
		e_ax[g] = e_x[g]
		e_ay[g] = e_y[g]
		var route: Array = pd[3]
		if route.size() >= 2:
			var pk := PackedInt32Array()
			for p: Vector2i in route:
				var q := _spread(p, ox, oy)
				pk.append(q.x)
				pk.append(q.y)
			prowl[g] = [pk, 0, tick + PROWL_WAIT / 2]
		n += 1


## A tile's center nudged by (ox, oy) milli-tiles, unless that would land on
## blocked ground (a cliff, rock or water next to it).
func _spread(tile: Vector2i, ox: int, oy: int) -> Vector2i:
	var x := tile.x * Fx.ONE + Fx.HALF
	var y := tile.y * Fx.ONE + Fx.HALF
	if map.passable_milli(x + ox, y + oy):
		return Vector2i(x + ox, y + oy)
	return Vector2i(x, y)


func _next_prowl_leg(i: int) -> void:
	var pr: Array = prowl[i]
	var route: PackedInt32Array = pr[0]
	var leg := (int(pr[1]) + 1) % (route.size() / 2)
	pr[1] = leg
	pr[2] = tick + PROWL_WAIT
	e_ax[i] = route[leg * 2]
	e_ay[i] = route[leg * 2 + 1]
	e_task[i] = TK_MOVE
	nav_to(i, e_ax[i], e_ay[i], 600)


func _think_amove(i: int) -> void:
	if e_mv[i] == MV_NONE:
		e_task[i] = TK_IDLE
		return
	if not _scan_due(i, 4):
		return
	if _breach_wall(i):
		return
	var d: Dictionary = Defs.UNITS[e_type[i]]
	var t := find_enemy(e_owner[i], e_x[i], e_y[i], int(d["los"]))
	if t != NO_ID:
		# Keep the move order so the unit can resume after the fight.
		e_task[i] = TK_ATTACK
		e_target[i] = t
		e_flags[i] = F_RESUME_AMOVE
		e_mv[i] = MV_NONE


func _end_attack(i: int) -> void:
	var flags := e_flags[i]
	if e_owner[i] == Defs.WILD:
		_set_idle(i)
		e_task[i] = TK_MOVE
		nav_to(i, e_ax[i], e_ay[i], 600)
		return
	if flags & F_RESUME_AMOVE:
		e_target[i] = NO_ID
		e_flags[i] = 0
		e_task[i] = TK_AMOVE
		if e_order[i] > 0 and orders.has(e_order[i]):
			e_mv[i] = MV_ORDER
		else:
			nav_to(i, e_ax[i], e_ay[i], 800)
		return
	_set_idle(i)


func _think_attack(i: int) -> void:
	var t := e_target[i]
	if not _valid_entity(t) or not is_enemy(e_owner[i], e_owner[t]) or e_hp[t] <= 0:
		# Look for the next target nearby before giving up.
		var d0: Dictionary = Defs.UNITS[e_type[i]]
		if not Defs.is_villager(e_type[i]):
			var nt := find_enemy(e_owner[i], e_x[i], e_y[i], int(d0["los"]))
			if nt != NO_ID:
				e_target[i] = nt
				return
		_end_attack(i)
		return
	var d: Dictionary = Defs.UNITS[e_type[i]]
	var rng_m: int = d["rng"]
	# Shooters that picked their own target (not one the player chose) switch
	# to the enemy in reach they counter best, so army mix decides fights.
	if rng_m > 0 and (e_flags[i] & (F_AUTO_TARGET | F_RESUME_AMOVE)) and _scan_due(i, 10) and e_kind[t] == Defs.K_UNIT:
		var bt := _best_counter(i, t, rng_m + 600, d["mult"])
		if bt != t:
			t = bt
			e_target[i] = bt
	var dist := dist_to(t, e_x[i], e_y[i])
	var reach := e_radius[i] + 120
	var melee := rng_m == 0 or dist <= reach + 200
	var in_range := dist <= (reach if rng_m == 0 else rng_m)
	if in_range:
		if e_mv[i] != MV_NONE:
			e_mv[i] = MV_NONE
			paths.erase(i)
		if e_cd[i] == 0:
			_hit(i, t, unit_attack(e_type[i], e_owner[i], melee and rng_m > 0), d["mult"], not melee)
			e_cd[i] = d["cd"]
		return
	# Auto-acquired targets are dropped if they run too far.
	if e_flags[i] & F_AUTO_TARGET:
		if e_stance[i] == Defs.ST_STAND:
			_set_idle(i)
			return
		if Fx.length(e_x[i] - e_ax[i], e_y[i] - e_ay[i]) > _leash(i):
			_set_idle(i)
			nav_to(i, e_ax[i], e_ay[i], 500)
			e_task[i] = TK_MOVE
			return
	if breaching.has(i) and _scan_due(i, 4):
		var tx0 := e_x[t]
		var ty0 := e_y[t]
		if _breach_wall(i):
			e_ax[i] = tx0
			e_ay[i] = ty0
			return
	if e_mv[i] == MV_NONE or e_repath[i] <= tick:
		e_repath[i] = tick + 8
		var want := maxi(rng_m - 400, 0) if rng_m > 0 else reach - 80
		nav_to_entity(i, t, want)


## How much a unit with these multipliers wants to shoot this enemy: its
## damage bonus against it, weighed by how quickly it falls.
func _counter_score(mult: Dictionary, t: int) -> int:
	return Defs.mult_vs(mult, tags_of(t)) * 1000 / maxi(e_hp[t], 30)


## The enemy unit within reach that unit i counters best (the current target
## keeps a 30% edge so shooters don't flicker between targets).
func _best_counter(i: int, cur: int, reach: int, mult: Dictionary) -> int:
	var owner := e_owner[i]
	var x := e_x[i]
	var y := e_y[i]
	var best := cur
	var best_s := _counter_score(mult, cur) * 13 / 10
	var cr := reach / (COARSE * Fx.ONE) + 1
	var ccx := x / Fx.ONE / COARSE
	var ccy := y / Fx.ONE / COARSE
	var ch := _coarse_head.size() / _coarse_w
	for cy in range(maxi(ccy - cr, 0), mini(ccy + cr, ch - 1) + 1):
		for cx in range(maxi(ccx - cr, 0), mini(ccx + cr, _coarse_w - 1) + 1):
			var j := _coarse_head[cy * _coarse_w + cx]
			while j != -1:
				var oj := e_owner[j]
				if j != best and e_kind[j] == Defs.K_UNIT and oj != owner and oj != Defs.GAIA and e_hp[j] > 0 \
						and absi(e_x[j] - x) <= reach and absi(e_y[j] - y) <= reach and is_enemy(owner, oj):
					var sc := _counter_score(mult, j)
					if sc > best_s and dist_to(j, x, y) <= reach:
						best_s = sc
						best = j
				j = _coarse_next[j]
	return best


func _hit(attacker: int, target: int, base: int, mult: Dictionary, ranged: bool) -> void:
	if at_peace(e_owner[attacker], e_owner[target]):
		return
	var tags := tags_of(target)
	var dmg := base * Defs.mult_vs(mult, tags) / 100
	var resist := 0
	if e_kind[target] == Defs.K_UNIT:
		var td: Dictionary = Defs.UNITS[e_type[target]]
		resist = int(td["rr"]) if ranged else int(td["mr"])
	elif e_kind[target] == Defs.K_BUILDING:
		var bd: Dictionary = Defs.BUILDINGS[e_type[target]]
		resist = int(bd["rr"]) if ranged else int(bd.get("mr", Defs.BUILDING_MR))
	dmg = maxi(1, dmg * (100 - resist) / 100)
	events.append(["shot", attacker, target, 1 if ranged else 0])
	if e_hp[target] <= 0:
		return
	e_hp[target] -= dmg
	if e_hp[target] <= 0:
		var killer := e_owner[attacker]
		if killer < players.size():
			players[killer].kills += 1
			var cost: Array = Defs.UNITS[e_type[target]]["cost"] if e_kind[target] == Defs.K_UNIT \
					else Defs.BUILDINGS[e_type[target]]["cost"]
			players[killer].renown += (int(cost[0]) + int(cost[1]) + int(cost[2])) * Fx.ONE / Defs.RENOWN_KILL_DIV
	# Units under attack while idle or working fight back (villagers don't).
	if e_kind[target] == Defs.K_UNIT and not Defs.is_villager(e_type[target]) \
			and (e_task[target] == TK_IDLE or e_task[target] == TK_MOVE and e_mv[target] == MV_NONE):
		if e_kind[attacker] == Defs.K_UNIT and e_hp[target] > 0:
			e_task[target] = TK_ATTACK
			e_target[target] = attacker
			e_flags[target] = F_AUTO_TARGET
			if e_owner[target] != Defs.WILD:
				e_ax[target] = e_x[target]
				e_ay[target] = e_y[target]


## Gather source of a target: SRC_* for nodes/buildings, SRC_TREE for trees.
func _gather_src(i: int) -> int:
	var t := e_target[i]
	if t == NO_ID:
		return Defs.SRC_TREE
	if e_kind[t] == Defs.K_RESOURCE:
		return Defs.NODES[e_type[t]]["src"]
	return Defs.BUILDINGS[e_type[t]].get("src", -1)


func _gather_target_valid(i: int) -> bool:
	var t := e_target[i]
	if t == NO_ID:
		return map.is_tree(e_tx[i], e_ty[i])
	if not _valid_entity(t):
		return false
	if e_kind[t] == Defs.K_RESOURCE:
		return e_prog[t] > 0
	return e_owner[t] == e_owner[i] and e_state[t] == BS_ACTIVE


func _think_gather(i: int) -> void:
	var src := _gather_src(i)
	if not _gather_target_valid(i):
		if not _find_new_gather(i, src):
			_set_idle(i)
		return
	var tgt := e_target[i]
	if tgt != NO_ID and e_kind[tgt] == Defs.K_RESOURCE and Defs.is_hunt(e_type[tgt]) and e_state[tgt] < HUNT_DOWN:
		# Shoot the animal from range first; butcher it once it's down.
		if dist_to(tgt, e_x[i], e_y[i]) > HUNT_RANGE:
			if e_mv[i] == MV_NONE or e_repath[i] <= tick:
				e_repath[i] = tick + 30
				nav_to_entity(i, tgt, HUNT_RANGE - 600)
			return
		e_mv[i] = MV_NONE
		if e_cd[i] == 0:
			e_cd[i] = HUNT_CD
			e_state[tgt] += 1
			events.append(["hunt_shot", i, tgt])
			if e_state[tgt] >= HUNT_DOWN:
				events.append(["animal_down", tgt])
		return
	var reach := e_radius[i] + 250
	if nav_fail.has(i) and e_mv[i] == MV_NONE and _scan_due(i, 10):
		# Can't get there: try the nearest other source of the same kind.
		nav_fail.erase(i)
		work_spot.erase(i)
		var old_t := e_target[i]
		var old_x := e_tx[i]
		var old_y := e_ty[i]
		if _find_new_gather(i, src) and (e_target[i] != old_t or e_tx[i] != old_x or e_ty[i] != old_y):
			return
	var dist: int
	if e_target[i] == NO_ID:
		var tx0 := e_tx[i] * Fx.ONE
		var ty0 := e_ty[i] * Fx.ONE
		var dx := maxi(maxi(tx0 - e_x[i], e_x[i] - tx0 - Fx.ONE), 0)
		var dy := maxi(maxi(ty0 - e_y[i], e_y[i] - ty0 - Fx.ONE), 0)
		dist = Fx.length(dx, dy)
	else:
		dist = dist_to(e_target[i], e_x[i], e_y[i])
	if e_target[i] != NO_ID and e_kind[e_target[i]] == Defs.K_BUILDING and not work_spot.has(i) \
			and workers_on(e_target[i]) >= FIELD_CAP:
		# Full: try another field of the same kind, else stand by.
		var full := e_target[i]
		var other := _field_with_room(i, src, full)
		if other == NO_ID:
			events.append(["field_full", i, full])
			_set_idle(i)
			return
		e_target[i] = other
	var tgt2 := e_target[i]
	if tgt2 != NO_ID and e_kind[tgt2] == Defs.K_RESOURCE \
			and not (work_spot.has(i) and int((work_spot[i] as Array)[0]) == tgt2) \
			and workers_on(tgt2) >= _spot_count(tgt2):
		# Every spot here is taken: move on to the nearest source of the
		# same kind with room, rather than crowding in.
		var other := _node_with_room(i, src, tgt2)
		if other != NO_ID:
			e_target[i] = other
			work_spot.erase(i)
			e_mv[i] = MV_NONE
			return
	if e_target[i] != NO_ID and _go_to_spot(i, e_target[i]):
		return
	if dist > reach:
		if e_mv[i] == MV_NONE or e_repath[i] <= tick:
			e_repath[i] = tick + 30
			if e_target[i] == NO_ID:
				var cx := clampi(e_x[i], e_tx[i] * Fx.ONE, e_tx[i] * Fx.ONE + Fx.ONE)
				var cy := clampi(e_y[i], e_ty[i] * Fx.ONE, e_ty[i] * Fx.ONE + Fx.ONE)
				nav_to(i, cx, cy, reach - 100)
			else:
				nav_to_entity(i, e_target[i], reach - 100)
		return
	e_mv[i] = MV_NONE
	var pl := players[e_owner[i]]
	var rate := Defs.SRC_RATE[src] * (100 + pl.gather_pct[src]) / 100
	var res: int = Defs.SRC_RES[src]
	var amount := rate
	if e_target[i] == NO_ID:
		var ti := map.idx(e_tx[i], e_ty[i])
		amount = mini(rate, map.wood[ti])
		map.wood[ti] -= amount
		if map.wood[ti] <= 0:
			map.set_tile(e_tx[i], e_ty[i], SimMap.T_GRASS)
			events.append(["tree", e_tx[i], e_ty[i]])
	elif e_kind[e_target[i]] == Defs.K_RESOURCE:
		var t := e_target[i]
		amount = mini(rate, e_prog[t])
		e_prog[t] -= amount
		if e_prog[t] <= 0:
			_kill(t)
	pl.res[res] += amount
	pl.gathered[res] += amount
	pl.renown += amount / Defs.RENOWN_GATHER_DIV


## Finds the nearest source of the same kind near the villager.
func _find_new_gather(i: int, src: int) -> bool:
	var x := e_x[i]
	var y := e_y[i]
	if src == Defs.SRC_TREE:
		var tx := x / Fx.ONE
		var ty := y / Fx.ONE
		var chop := _chopper_counts(i)
		for r in range(1, 14):
			var best := Vector2i(-1, -1)
			var best_d := 0x7FFFFFFF
			for dy in range(-r, r + 1):
				for dx in range(-r, r + 1):
					if absi(dx) != r and absi(dy) != r:
						continue
					var cx := tx + dx
					var cy := ty + dy
					if map.is_tree(cx, cy) and _tree_open(cx, cy):
						var d := dx * dx + dy * dy + int(chop.get(cy * map.width + cx, 0)) * 6
						if d < best_d:
							best_d = d
							best = Vector2i(cx, cy)
			if best.x >= 0:
				e_target[i] = NO_ID
				e_tx[i] = best.x
				e_ty[i] = best.y
				e_mv[i] = MV_NONE
				return true
		return false
	var best_n := NO_ID
	var best_nd := 14 * Fx.ONE
	var cands: Array[int] = node_ids if src != Defs.SRC_MILL and src != Defs.SRC_PLANT else building_ids
	for n in cands:
		if e_alive[n] == 0:
			continue
		var ok := false
		if e_kind[n] == Defs.K_RESOURCE:
			ok = Defs.NODES[e_type[n]]["src"] == src and e_prog[n] > 0
		else:
			ok = e_owner[n] == e_owner[i] and e_state[n] == BS_ACTIVE \
					and Defs.BUILDINGS[e_type[n]].get("src", -1) == src and workers_on(n) < FIELD_CAP
		if ok:
			var d := dist_to(n, x, y)
			if d < best_nd:
				best_nd = d
				best_n = n
	if best_n == NO_ID:
		return false
	e_target[i] = best_n
	e_mv[i] = MV_NONE
	return true


## Workers who have claimed a spot at t.
func workers_on(t: int) -> int:
	var n := 0
	for j: int in work_spot:
		if int((work_spot[j] as Array)[0]) == t and e_alive[j] == 1 and e_target[j] == t:
			n += 1
	return n


## The nearest of i's Mills (or Plantations) with a free plot, other than `skip`.
func _field_with_room(i: int, src: int, skip: int) -> int:
	var best := NO_ID
	var best_d := 0x7FFFFFFF
	for b in building_ids:
		if b != skip and e_alive[b] == 1 and e_owner[b] == e_owner[i] and e_state[b] == BS_ACTIVE \
				and int(Defs.BUILDINGS[e_type[b]].get("src", -1)) == src and workers_on(b) < FIELD_CAP:
			var d := dist_to(b, e_x[i], e_y[i])
			if d < best_d:
				best_d = d
				best = b
	return best


## The nearest node of the same kind (within 14 tiles) with a free work spot.
func _node_with_room(i: int, src: int, skip: int) -> int:
	var best := NO_ID
	var best_d := 14 * Fx.ONE
	for n in node_ids:
		if n == skip or e_alive[n] == 0 or e_prog[n] <= 0:
			continue
		if int(Defs.NODES[e_type[n]]["src"]) != src:
			continue
		var d := dist_to(n, e_x[i], e_y[i])
		if d < best_d and workers_on(n) < _spot_count(n):
			best_d = d
			best = n
	return best


## Choppers per tree tile (excluding `except`), counted once.
func _chopper_counts(except: int) -> Dictionary:
	var out := {}
	for j in entity_count:
		if j != except and e_alive[j] == 1 and e_kind[j] == Defs.K_UNIT and e_task[j] == TK_GATHER and e_target[j] == NO_ID:
			var k := e_ty[j] * map.width + e_tx[j]
			out[k] = int(out.get(k, 0)) + 1
	return out


## How many other villagers are chopping the tree at (x, y).
func _choppers(x: int, y: int, except: int) -> int:
	var n := 0
	for j in entity_count:
		if j != except and e_alive[j] == 1 and e_kind[j] == Defs.K_UNIT and e_task[j] == TK_GATHER \
				and e_target[j] == NO_ID and e_tx[j] == x and e_ty[j] == y:
			n += 1
	return n


# --- Work spots -------------------------------------------------------------------

## Spots around a node or building where workers stand, evenly spaced on a
## ring just outside its footprint.
func _spot_count(t: int) -> int:
	if e_kind[t] == Defs.K_BUILDING and e_state[t] == BS_ACTIVE and Defs.BUILDINGS[e_type[t]].has("src"):
		return FIELD_CAP
	if e_kind[t] == Defs.K_BUILDING:
		return 4 * int(Defs.BUILDINGS[e_type[t]]["size"]) + 4
	var sz := int(Defs.NODES[e_type[t]]["size"])
	if Defs.is_hunt(e_type[t]):
		return 5
	return 6 if sz <= 1 else 12


## Unit directions (x1000) for 64 steps around a circle: integer math keeps
## the sim identical on every device.
const RING64: Array[Vector2i] = [Vector2i(955, 296), Vector2i(922, 388), Vector2i(879, 476), Vector2i(828, 560), Vector2i(770, 639), Vector2i(703, 711), Vector2i(630, 776), Vector2i(551, 834), Vector2i(467, 884), Vector2i(378, 926), Vector2i(285, 959), Vector2i(190, 982), Vector2i(93, 996), Vector2i(-5, 1000), Vector2i(-103, 995), Vector2i(-200, 980), Vector2i(-296, 955), Vector2i(-388, 922), Vector2i(-476, 879), Vector2i(-560, 828), Vector2i(-639, 770), Vector2i(-711, 703), Vector2i(-776, 630), Vector2i(-834, 551), Vector2i(-884, 467), Vector2i(-926, 378), Vector2i(-959, 285), Vector2i(-982, 190), Vector2i(-996, 93), Vector2i(-1000, -5), Vector2i(-995, -103), Vector2i(-980, -200), Vector2i(-955, -296), Vector2i(-922, -388), Vector2i(-879, -476), Vector2i(-828, -560), Vector2i(-770, -639), Vector2i(-703, -711), Vector2i(-630, -776), Vector2i(-551, -834), Vector2i(-467, -884), Vector2i(-378, -926), Vector2i(-285, -959), Vector2i(-190, -982), Vector2i(-93, -996), Vector2i(5, -1000), Vector2i(103, -995), Vector2i(200, -980), Vector2i(296, -955), Vector2i(388, -922), Vector2i(476, -879), Vector2i(560, -828), Vector2i(639, -770), Vector2i(711, -703), Vector2i(776, -630), Vector2i(834, -551), Vector2i(884, -467), Vector2i(926, -378), Vector2i(959, -285), Vector2i(982, -190), Vector2i(996, -93), Vector2i(1000, 5), Vector2i(995, 103), Vector2i(980, 200)]


func _spot_pos(t: int, k: int, unit_r: int) -> Vector2i:
	var n := _spot_count(t)
	var dv: Vector2i = RING64[(k * 64 / n) % 64]
	if e_kind[t] == Defs.K_BUILDING and e_state[t] == BS_ACTIVE and Defs.BUILDINGS[e_type[t]].has("src"):
		# Farmers stand out in the field ring, not against the walls.
		var fe := (e_radius[t] + 420) * 1000 / maxi(absi(dv.x), absi(dv.y))
		return Vector2i(e_x[t] + dv.x * fe / 1000, e_y[t] + dv.y * fe / 1000)
	# Distance from the center to the square footprint's edge along dv.
	var edge := e_radius[t] * 1000 / maxi(absi(dv.x), absi(dv.y))
	var r := edge + unit_r + 70
	return Vector2i(e_x[t] + dv.x * r / 1000, e_y[t] + dv.y * r / 1000)


## Claims (once) the free spot nearest the worker, then walks there.
## Returns true while still on the way.
func _go_to_spot(i: int, t: int) -> bool:
	var cur: Array = work_spot.get(i, [])
	if cur.is_empty() or int(cur[0]) != t:
		var n := _spot_count(t)
		var used := {}
		for j: int in work_spot:
			var wj: Array = work_spot[j]
			if j != i and int(wj[0]) == t and e_alive[j] == 1:
				used[int(wj[1])] = int(used.get(int(wj[1]), 0)) + 1
		var best := -1
		var best_score := 0x7FFFFFFF
		for k in n:
			var p := _spot_pos(t, k, e_radius[i])
			if not map.passable_milli(p.x, p.y):
				continue
			var score := Fx.length(p.x - e_x[i], p.y - e_y[i]) / 10 + int(used.get(k, 0)) * 100000
			if score < best_score:
				best_score = score
				best = k
		cur = [t, best]
		work_spot[i] = cur
	if int(cur[1]) < 0:
		return false # no reachable spot: work from the nearest edge
	var sp := _spot_pos(t, int(cur[1]), e_radius[i])
	if Fx.length(sp.x - e_x[i], sp.y - e_y[i]) > 160:
		# Far off: walk to the target the usual way first. Close by: step
		# straight to the spot, or work from the edge if the way is blocked.
		if dist_to(t, e_x[i], e_y[i]) > 2600:
			return false
		if nav_fail.has(i):
			# The spot proved unreachable (walled in by trees, say).
			nav_fail.erase(i)
			cur[1] = -1
			return false
		# Already within working reach but the spot won't come any closer (a
		# tight gap between buildings): after 3 s, work from where it stands.
		var to_spot := Fx.length(sp.x - e_x[i], sp.y - e_y[i])
		if e_task[i] == TK_BUILD and dist_to(t, e_x[i], e_y[i]) <= e_radius[i] + 250:
			if cur.size() < 4 or to_spot < int(cur[3]) - 60:
				cur.resize(4)
				cur[2] = tick
				cur[3] = to_spot
			elif tick - int(cur[2]) > 30:
				cur[1] = -1
				e_mv[i] = MV_NONE
				return false
		if e_mv[i] == MV_NONE or e_repath[i] <= tick:
			e_repath[i] = tick + 30
			nav_to(i, sp.x, sp.y, 60)
		return true
	e_mv[i] = MV_NONE
	return false


## A tree can be worked if an open tile touches it.
func _tree_open(x: int, y: int) -> bool:
	for d in 4:
		var nx := x + (1 if d == 0 else (-1 if d == 1 else 0))
		var ny := y + (1 if d == 2 else (-1 if d == 3 else 0))
		if map.passable(nx, ny):
			return true
	return false


func _think_build(i: int) -> void:
	var t := e_target[i]
	if _valid_entity(t) and e_owner[t] == e_owner[i] and e_state[t] == BS_ACTIVE and e_hp[t] < e_maxhp[t]:
		_think_repair(i, t)
		return
	if not _valid_entity(t) or e_owner[t] != e_owner[i] or e_state[t] != BS_FOUNDATION:
		# Finished: start working a Mill or Plantation, or help another
		# foundation nearby.
		if _valid_entity(t) and e_state[t] == BS_ACTIVE and Defs.BUILDINGS[e_type[t]].has("src"):
			e_task[i] = TK_GATHER
			return
		var nb := NO_ID
		var nbd := 10 * Fx.ONE
		for b in building_ids:
			if e_alive[b] == 1 and e_owner[b] == e_owner[i] and e_state[b] == BS_FOUNDATION:
				var bd := dist_to(b, e_x[i], e_y[i])
				if bd < nbd:
					nbd = bd
					nb = b
		if nb != NO_ID:
			e_target[i] = nb
			return
		# Back to the job it left to build, if that's still there.
		var pv: Array = work_prev.get(i, [])
		_set_idle(i)
		if not pv.is_empty():
			var pt := int(pv[1])
			if pt == NO_ID or (_valid_entity(pt) and e_kind[pt] != Defs.K_UNIT):
				e_task[i] = TK_GATHER
				e_target[i] = pt
				e_tx[i] = int(pv[2])
				e_ty[i] = int(pv[3])
		return
	var reach := e_radius[i] + 250
	if _go_to_spot(i, t):
		return
	if dist_to(t, e_x[i], e_y[i]) > reach:
		if e_mv[i] == MV_NONE or e_repath[i] <= tick:
			e_repath[i] = tick + 30
			nav_to_entity(i, t, reach - 100)
		return
	e_mv[i] = MV_NONE
	var d: Dictionary = Defs.BUILDINGS[e_type[t]]
	var time: int = d["time"]
	e_prog[t] += 1
	e_hp[t] = mini(e_maxhp[t], e_hp[t] + maxi(1, e_maxhp[t] * 9 / 10 / time))
	if e_prog[t] >= time:
		e_state[t] = BS_ACTIVE
		e_prog[t] = 0
		e_hp[t] = e_maxhp[t]
		var cost: Array = d["cost"]
		var pl := players[e_owner[i]]
		pl.renown += (int(cost[0]) + int(cost[1]) + int(cost[2])) * Fx.ONE / Defs.RENOWN_BUILD_DIV
		if lodge_tribe.has(t) and not pl.tribes.has(lodge_tribe[t]):
			var tribe: Dictionary = Defs.TRIBES[lodge_tribe[t]]
			pl.tribes[lodge_tribe[t]] = true
			_apply_effect(pl, tribe, t)
		events.append(["built", t])


## Repairing costs REPAIR_COST_PCT% of the build cost for a full repair.
func _think_repair(i: int, t: int) -> void:
	var reach := e_radius[i] + 250
	if dist_to(t, e_x[i], e_y[i]) > reach:
		if e_mv[i] == MV_NONE or e_repath[i] <= tick:
			e_repath[i] = tick + 30
			nav_to_entity(i, t, reach - 100)
		return
	e_mv[i] = MV_NONE
	var d: Dictionary = Defs.BUILDINGS[e_type[t]]
	var pl := players[e_owner[i]]
	var amount := maxi(1, e_maxhp[t] / maxi(int(d["time"]), 1))
	amount = mini(amount, e_maxhp[t] - e_hp[t])
	var cost: Array = d["cost"]
	# Cost in micro-resources so small repairs add up exactly.
	var need := PackedInt64Array([0, 0, 0])
	for r in 3:
		var micro := int(cost[r]) * Fx.ONE * Fx.ONE * Defs.REPAIR_COST_PCT / 100 * amount / e_maxhp[t]
		need[r] = micro
	for r in 3:
		if pl.res[r] * Fx.ONE + pl.repair_acc[r] < need[r]:
			_set_idle(i)
			return
	for r in 3:
		pl.repair_acc[r] -= need[r]
		while pl.repair_acc[r] < 0:
			pl.repair_acc[r] += Fx.ONE
			pl.res[r] -= 1
	e_hp[t] += amount


# --- Movement -----------------------------------------------------------------

func _move_units() -> void:
	var w := map.width
	var h := map.height
	var max_x := w * Fx.ONE - 1
	var max_y := h * Fx.ONE - 1

	for i in entity_count:
		var x := e_x[i]
		var y := e_y[i]
		_nx[i] = x
		_ny[i] = y
		if e_alive[i] == 0 or e_kind[i] != Defs.K_UNIT or e_state[i] == US_GARRISONED:
			continue
		var tx := x / Fx.ONE
		var ty := y / Fx.ONE
		var mv := e_mv[i]
		var speed: int = Defs.UNITS[e_type[i]]["speed"]
		var vx := 0
		var vy := 0
		var o: MoveOrder = null
		var goal_d := 0
		var rad := e_radius[i]

		if mv == MV_ORDER:
			o = orders.get(e_order[i])
			if o == null:
				e_mv[i] = MV_NONE
				mv = MV_NONE
			else:
				var slot: Vector2i = o.slots.get(i, Vector2i(o.goal_x, o.goal_y))
				var slotted := o.slots.has(i)
				goal_d = Fx.length(slot.x - x, slot.y - y)
				if goal_d < o.front_next:
					o.front_next = goal_d
				if (slotted and goal_d <= 90) or (not slotted and goal_d <= o.arrive_r):
					e_mv[i] = MV_NONE
					mv = MV_NONE
					if slotted:
						face_dir[i] = o.face
						hold_at[i] = slot
				else:
					# March together: keep to the slowest member's pace unless
					# this unit has fallen behind the front.
					if o.speed > 0 and goal_d < o.front_d + 2500:
						speed = mini(speed, o.speed)
					var aim_x := slot.x
					var aim_y := slot.y
					var follow := false
					if o.marching and slotted:
						# Keep station on the marching point.
						var px := o.ax + slot.x - o.goal_x
						var py := o.ay + slot.y - o.goal_y
						var pd := Fx.length(px - x, py - y)
						if pd < 4 * Fx.ONE and map.passable_milli(px, py):
							follow = true
							aim_x = px
							aim_y = py
							speed = Defs.UNITS[e_type[i]]["speed"]
							goal_d = pd
					if goal_d > 2200 and not follow:
						var d1 := o.field.dir_at(tx, ty)
						if d1 == FlowField.DIR_NONE and o.player >= 0 and not wall_tiles.is_empty() \
								and not Defs.is_villager(e_type[i]) and Vector2i(tx, ty) != o.field.goal:
							# Walled off: soldiers route through enemy walls and
							# break them down when they get there.
							if o.breach == null:
								var gtile := Vector2i(o.goal_x / Fx.ONE, o.goal_y / Fx.ONE)
								o.breach = _get_flow(map.nearest_passable(gtile.x, gtile.y), tick - 1, o.player, true)
							d1 = o.breach.dir_at(tx, ty)
							if d1 != FlowField.DIR_NONE:
								breaching[i] = true
								var bx := tx + FlowField.DX[d1]
								var by := ty + FlowField.DY[d1]
								var d2b := o.breach.dir_at(bx, by)
								aim_x = bx * Fx.ONE + Fx.HALF
								aim_y = by * Fx.ONE + Fx.HALF
								if d2b == d1:
									aim_x += FlowField.DX[d1] * Fx.ONE
									aim_y += FlowField.DY[d1] * Fx.ONE
								d1 = FlowField.DIR_NONE
						if d1 != FlowField.DIR_NONE:
							var ax_t := tx + FlowField.DX[d1]
							var ay_t := ty + FlowField.DY[d1]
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
						var spd := mini(speed, goal_d)
						vx = adx * spd / al
						vy = ady * spd / al
		elif mv == MV_POINT:
			goal_d = Fx.length(e_gx[i] - x, e_gy[i] - y)
			if goal_d <= e_reach[i]:
				e_mv[i] = MV_NONE
				mv = MV_NONE
				paths.erase(i)
			else:
				var aim_x := e_gx[i]
				var aim_y := e_gy[i]
				if paths.has(i):
					var p: PackedInt32Array = paths[i]
					if p.is_empty():
						if _astar_left > 0:
							_astar_left -= 1
							p = _compute_path(i)
							paths[i] = p
							path_i[i] = 0
							if p.is_empty():
								# Unreachable: give up on this goal for a while.
								e_mv[i] = MV_NONE
								paths.erase(i)
								nav_fail[i] = [tick + 40, e_gx[i], e_gy[i]]
								continue
						else:
							continue # wait for path budget
					var pi: int = path_i[i]
					if pi < p.size():
						aim_x = (p[pi] % w) * Fx.ONE + Fx.HALF
						aim_y = (p[pi] / w) * Fx.ONE + Fx.HALF
						if Fx.length(aim_x - x, aim_y - y) < 450:
							path_i[i] = pi + 1
				var adx := aim_x - x
				var ady := aim_y - y
				var al := Fx.length(adx, ady)
				if al > 0:
					var spd := mini(speed, maxi(goal_d - e_reach[i] + 60, 20))
					vx = adx * spd / al
					vy = ady * spd / al

		if vx != 0 or vy != 0:
			# Wading through a ford is slow.
			var sp_pct := map.speed_pct(tx, ty)
			if sp_pct != 100:
				vx = vx * sp_pct / 100
				vy = vy * sp_pct / 100
		var moving := mv != MV_NONE
		# Separation from nearby units, plus bump-arrival for group moves.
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
						var diam := rad + e_radius[j]
						var ddx := x - e_x[j]
						var ddy := y - e_y[j]
						if ddx < diam and ddx > -diam and ddy < diam and ddy > -diam:
							var dd2 := ddx * ddx + ddy * ddy
							if dd2 < diam * diam:
								var dd := Fx.isqrt(dd2)
								if dd == 0:
									ddx = 1 if i > j else -1
									ddy = 0
									dd = 1
								var overlap := diam - dd
								var j_moving := e_mv[j] != MV_NONE
								var f := overlap / 2
								if moving and not j_moving:
									f = overlap / 4
								elif j_moving and not moving:
									f = overlap * 3 / 4
								px += ddx * f / dd
								py += ddy * f / dd
								if mv == MV_ORDER and not j_moving and e_order[j] == e_order[i] \
										and goal_d < o.arrive_r * 2 and not o.slots.has(i):
									e_mv[i] = MV_NONE
									mv = MV_NONE
									moving = false
					j = _cell_next[j]

		var pl := Fx.length(px, py)
		if pl > MAX_PUSH:
			px = px * MAX_PUSH / pl
			py = py * MAX_PUSH / pl

		var nx := clampi(x + vx + px, 0, max_x)
		var ny := clampi(y + vy + py, 0, max_y)
		var own := e_owner[i]
		# A diagonal step across a tile corner needs one open side: walls
		# that meet corner to corner stay sealed.
		var corner_ok := true
		if nx / Fx.ONE != x / Fx.ONE and ny / Fx.ONE != y / Fx.ONE:
			corner_ok = _pass_m(own, nx, y) or _pass_m(own, x, ny)
		if corner_ok and _pass_m(own, nx, ny):
			pass
		elif _pass_m(own, nx, y):
			ny = y
		elif _pass_m(own, x, ny):
			nx = x
		else:
			nx = x
			ny = y
		_nx[i] = nx
		_ny[i] = ny

	for i in entity_count:
		if e_kind[i] == Defs.K_UNIT:
			e_x[i] = _nx[i]
			e_y[i] = _ny[i]
	for oid in orders:
		var oo: MoveOrder = orders[oid]
		oo.front_d = oo.front_next
		oo.front_next = 0x7FFFFFFF
		if oo.marching:
			_advance_march(oid, oo)


## Moves a formation's marching point one tick along the path. It waits
## (up to 4 s) while too many members are out of place, so the group forms
## up first and stays together on the way.
func _advance_march(oid: int, o: MoveOrder) -> void:
	var n := 0
	var lag := 0
	for id: int in o.slots:
		if e_alive[id] == 0 or e_order[id] != oid:
			continue
		if e_task[id] == TK_ATTACK and e_flags[id] & F_RESUME_AMOVE:
			# Contact: the formation breaks up to fight, as in AoE.
			o.marching = false
			return
		if e_mv[id] != MV_ORDER:
			continue
		n += 1
		var s: Vector2i = o.slots[id]
		if Fx.length(o.ax + s.x - o.goal_x - e_x[id], o.ay + s.y - o.goal_y - e_y[id]) > 1500:
			lag += 1
	if n == 0:
		o.marching = false
		return
	var step := o.mspeed
	if lag * 3 > n and o.wait < 40:
		o.wait += 1
		step = o.mspeed / 4
	elif o.wait > 0 and lag * 3 <= n:
		o.wait -= 1
	var gd := Fx.length(o.goal_x - o.ax, o.goal_y - o.ay)
	if gd <= step:
		o.ax = o.goal_x
		o.ay = o.goal_y
		o.marching = false
		return
	var tx := o.ax / Fx.ONE
	var ty := o.ay / Fx.ONE
	var aim_x := o.goal_x
	var aim_y := o.goal_y
	var d1 := o.field.dir_at(tx, ty)
	if d1 != FlowField.DIR_NONE:
		var ax_t := tx + FlowField.DX[d1]
		var ay_t := ty + FlowField.DY[d1]
		var d2 := o.field.dir_at(ax_t, ay_t)
		if d2 == d1:
			ax_t += FlowField.DX[d2]
			ay_t += FlowField.DY[d2]
		aim_x = ax_t * Fx.ONE + Fx.HALF
		aim_y = ay_t * Fx.ONE + Fx.HALF
	var dx := aim_x - o.ax
	var dy := aim_y - o.ay
	var dl := Fx.length(dx, dy)
	if dl > 0:
		o.ax += dx * mini(step, dl) / dl
		o.ay += dy * mini(step, dl) / dl


func _compute_path(i: int) -> PackedInt32Array:
	var sx := e_x[i] / Fx.ONE
	var sy := e_y[i] / Fx.ONE
	var gx := e_gx[i] / Fx.ONE
	var gy := e_gy[i] / Fx.ONE
	var own := e_owner[i]
	var own_mask := mask_for(own, false) if _has_gates(own) else PackedByteArray()
	var p := SimNav.astar(map, sx, sy, gx, gy, gx, gy, 1800, own_mask)
	if p.is_empty() and SimNav.last_exhausted and _astar_left >= 2:
		# The way round (a cliff, a river) is longer than a normal search
		# covers: one bigger search, which costs most of this tick's budget.
		_astar_left -= 2
		p = SimNav.astar(map, sx, sy, gx, gy, gx, gy, BIG_SEARCH, own_mask)
	if p.is_empty() and not Defs.is_villager(e_type[i]) and not wall_tiles.is_empty():
		p = SimNav.astar(map, sx, sy, gx, gy, gx, gy, 1800, mask_for(own, true))
		if not p.is_empty():
			breaching[i] = true
			return p # no smoothing: line checks would refuse the walls
	if _has_gates(own):
		return p
	return SimNav.smooth(map, e_x[i], e_y[i], p)


# --- Formations ------------------------------------------------------------------

const SLOT := 720 ## spacing between soldiers in formation (milli-tiles)


## 0 musket/bow infantry, 1 melee infantry, 2 cavalry, 3 artillery, 4 others.
func _form_role(id: int) -> int:
	var tags := int(Defs.UNITS[e_type[id]]["tags"])
	if tags & Defs.T_ARTILLERY:
		return 3
	if tags & Defs.T_CAVALRY:
		return 2
	if tags & Defs.T_HAND:
		return 1
	if tags & Defs.T_INFANTRY:
		return 0
	return 4


## Gives every member of a group move its own place, facing the way the
## group travels: musket lines in front, melee behind, cavalry on the
## wings, guns at the back, Settlers last. Integer math only.
func _form_up(o: MoveOrder, player: int, members: Array[int]) -> void:
	var mode := players[player].formation if player >= 0 and player < players.size() else 2
	if mode == 2 or members.size() < 2:
		return
	var n := members.size()
	var cx := 0
	var cy := 0
	var slow := 0x7FFFFFFF
	var fast := 0
	for id in members:
		cx += e_x[id] / n
		cy += e_y[id] / n
		var sp: int = Defs.UNITS[e_type[id]]["speed"]
		slow = mini(slow, sp)
		fast = maxi(fast, sp)
	var fx := o.goal_x - cx
	var fy := o.goal_y - cy
	var fl := Fx.length(fx, fy)
	if fl < 600:
		o.face = Vector2i(0, 1000)
	else:
		o.face = Vector2i(fx * 1000 / fl, fy * 1000 / fl)
	var fw := o.face
	var rt := Vector2i(-fw.y, fw.x)
	if fast != slow:
		o.speed = slow
	# Members by role, each sorted left to right as seen along the march.
	var roles: Array = [[], [], [], [], []]
	for id in members:
		(roles[_form_role(id)] as Array).append(id)
	for r in roles.size():
		(roles[r] as Array).sort_custom(func(a: int, b: int) -> bool:
			var pa := (e_x[a] - cx) * rt.x + (e_y[a] - cy) * rt.y
			var pb := (e_x[b] - cx) * rt.x + (e_y[b] - cy) * rt.y
			return pa < pb if pa != pb else a < b)
	var main: Array = (roles[0] as Array) + (roles[1] as Array)
	var wings: Array = roles[2]
	if main.is_empty():
		main = wings
		wings = []
	var cols := clampi(Fx.isqrt(main.size() * 3) + 1, 3, 12) if mode == 0 else clampi(main.size() / 6 + 1, 2, 3)
	cols = mini(cols, maxi(main.size(), 1))
	# Layout in half-slot steps: (lateral, depth back from the front rank).
	var place := {}
	var depth := 0
	var placed := 0
	for k in main.size():
		var row := k / cols
		var in_row := mini(cols, main.size() - row * cols)
		var c := k % cols
		place[main[k]] = Vector2i(2 * c - (in_row - 1), 2 * row)
		placed = row
	depth = placed + 1
	# Cavalry: wings beside the front ranks in a line, behind in a column.
	if mode == 0:
		var half := (wings.size() + 1) / 2
		for k in wings.size():
			var left := k < half
			var idx := k if left else k - half
			var col := idx / 2
			var row := idx % 2
			var lat := (cols + 1 + 2 * col) * (-1 if left else 1)
			place[wings[k]] = Vector2i(lat, 2 * row)
	else:
		for k in wings.size():
			var row := k / cols
			var in_row := mini(cols, wings.size() - row * cols)
			place[wings[k]] = Vector2i(2 * (k % cols) - (in_row - 1), 2 * (depth + row))
		depth += (wings.size() + cols - 1) / cols
	for r in [3, 4]:
		var grp: Array = roles[r]
		var gcols := clampi(grp.size(), 1, cols + 1)
		for k in grp.size():
			var row := k / gcols
			var in_row := mini(gcols, grp.size() - row * gcols)
			place[grp[k]] = Vector2i(2 * (k % gcols) - (in_row - 1), 2 * (depth + row) + 1)
		depth += (grp.size() + gcols - 1) / gcols
	# Centre the formation on the goal: the middle of the front ranks.
	var back_mid := mini(depth, 2)
	for id: int in place:
		var p: Vector2i = place[id]
		var lat := p.x * SLOT / 2
		var dep := (p.y - back_mid) * SLOT / 2
		var wx := o.goal_x + rt.x * lat / 1000 - fw.x * dep / 1000
		var wy := o.goal_y + rt.y * lat / 1000 - fw.y * dep / 1000
		if not map.passable_milli(wx, wy):
			var t := map.nearest_passable(wx / Fx.ONE, wy / Fx.ONE, 4)
			if t.x < 0:
				continue
			wx = t.x * Fx.ONE + Fx.HALF
			wy = t.y * Fx.ONE + Fx.HALF
		o.slots[id] = Vector2i(wx, wy)
	# Long moves: form up where the group stands, then march as one.
	if o.slots.size() >= 2 and Fx.length(o.goal_x - cx, o.goal_y - cy) > 6 * Fx.ONE:
		o.marching = true
		o.ax = cx
		o.ay = cy
		o.mspeed = slow
		o.wait = 0


# --- Walls and gates ------------------------------------------------------------

## Lays a wall along `tiles` ([[x, y], ...], in order). Posts go at both ends
## and every 4th tile; the stretches between posts can become gates.
func _cmd_wall(player: int, members: Array[int], tiles: Array) -> void:
	var builders: Array[int] = []
	for id in members:
		if Defs.is_villager(e_type[id]):
			builders.append(id)
	var d: Dictionary = Defs.BUILDINGS[Defs.B_WALL]
	var pl := players[player]
	if builders.is_empty() or int(d["age"]) > pl.age:
		return
	var line := next_wall_line
	next_wall_line += 1
	var n := mini(tiles.size(), Defs.WALL_MAX)
	var placed: Array[int] = []
	for k in n:
		var t: Array = tiles[k]
		var x := int(t[0])
		var y := int(t[1])
		if not map.passable(x, y):
			continue
		if not pl.can_afford(d["cost"]):
			break
		pl.pay(d["cost"])
		var b := add_building(player, Defs.B_WALL, x, y, false)
		if k == 0 or k == n - 1 or k % 4 == 0:
			e_flags[b] = F_POST
		else:
			wall_seg[b] = line * 256 + (k - 1) / 4
		placed.append(b)
	if not placed.is_empty():
		_cmd_help_build(player, builders, placed[0])


## Turns the stretch of wall between two posts into a gate, or back.
func _cmd_gate(player: int, e: int, on: bool) -> void:
	if not _valid_entity(e) or e_owner[e] != player or e_type[e] != Defs.B_WALL or not wall_seg.has(e):
		return
	var seg: int = wall_seg[e]
	for id: int in wall_seg.keys():
		if wall_seg[id] == seg and e_alive[id] == 1 and e_state[id] == BS_ACTIVE:
			var k := map.idx(e_tx[id], e_ty[id])
			if on and not gate_tiles.has(k):
				e_flags[id] |= F_GATE
				gate_tiles[k] = player
				map.terrain[k] = SimMap.T_GATE
			elif not on and gate_tiles.has(k):
				e_flags[id] &= ~F_GATE
				gate_tiles.erase(k)
				map.terrain[k] = SimMap.T_BUILDING
				_eject_units(e_tx[id], e_ty[id], 1)
	map.version += 1
	events.append(["gate", e, 1 if on else 0])


## The wall tiles of the segment `e` belongs to (just `e` for a post).
func wall_segment(e: int) -> Array[int]:
	var out: Array[int] = []
	if not wall_seg.has(e):
		out.append(e)
		return out
	var seg: int = wall_seg[e]
	for id: int in wall_seg:
		if wall_seg[id] == seg and e_alive[id] == 1:
			out.append(id)
	out.sort()
	return out


func _has_gates(p: int) -> bool:
	if gate_tiles.is_empty():
		return false
	for k in gate_tiles:
		if int(gate_tiles[k]) == p:
			return true
	return false


## Walkable for player p: open ground, or p's own gates.
func _pass_m(p: int, px: int, py: int) -> bool:
	if px < 0 or py < 0:
		return false
	var tx := px / Fx.ONE
	var ty := py / Fx.ONE
	if map.passable(tx, ty):
		return true
	if gate_tiles.is_empty() or not map.in_bounds(tx, ty):
		return false
	return int(gate_tiles.get(map.idx(tx, ty), -1)) == p


## Neighbor mask for player p: their gates open, and with `breach` every
## enemy wall too (soldiers path through walls they will knock down).
func mask_for(p: int, breach: bool) -> PackedByteArray:
	var key := map.version * 16 + p * 2 + (1 if breach else 0)
	if _mask_cache.has(key):
		return _mask_cache[key]
	var open := {}
	for k in gate_tiles:
		if int(gate_tiles[k]) == p:
			open[k] = true
	if breach:
		for k in wall_tiles:
			if is_enemy(p, e_owner[wall_tiles[k]]):
				open[k] = true
	var m := map.nbr_mask
	if not open.is_empty():
		m = m.duplicate()
		var w := map.width
		var h := map.height
		var walkable := func(x: int, y: int) -> bool:
			return map.passable(x, y) or (map.in_bounds(x, y) and open.has(y * w + x))
		var todo := {}
		for k in open:
			var ox: int = k % w
			var oy: int = k / w
			for dy in range(-1, 2):
				for dx in range(-1, 2):
					var x := ox + dx
					var y := oy + dy
					if x >= 0 and y >= 0 and x < w and y < h:
						todo[y * w + x] = true
		for t: int in todo:
			var x: int = t % w
			var y: int = t / w
			var mask := 0
			if walkable.call(x, y):
				for d in 8:
					var nx := x + FlowField.DX[d]
					var ny := y + FlowField.DY[d]
					if not walkable.call(nx, ny):
						continue
					if (d & 1) == 1 and (not walkable.call(nx, y) or not walkable.call(x, ny)):
						continue
					mask |= 1 << d
			m[t] = mask
	if _mask_cache.size() > 16:
		_mask_cache.clear()
	_mask_cache[key] = m
	return m


## A soldier routed through enemy walls attacks the wall in its way.
func _breach_wall(i: int) -> bool:
	if not breaching.has(i):
		return false
	var tx := e_x[i] / Fx.ONE
	var ty := e_y[i] / Fx.ONE
	var best := NO_ID
	var best_d := 0x7FFFFFFF
	for dy in range(-1, 2):
		for dx in range(-1, 2):
			if not map.in_bounds(tx + dx, ty + dy):
				continue
			var k := map.idx(tx + dx, ty + dy)
			if wall_tiles.has(k):
				var wid: int = wall_tiles[k]
				if is_enemy(e_owner[i], e_owner[wid]) and e_hp[wid] > 0:
					var d := dist_to(wid, e_x[i], e_y[i])
					if d < best_d:
						best_d = d
						best = wid
	if best == NO_ID or best_d > e_radius[i] + 700:
		return false
	e_task[i] = TK_ATTACK
	e_target[i] = best
	e_flags[i] = F_RESUME_AMOVE
	e_mv[i] = MV_NONE
	return true


# --- Deaths & victory ---------------------------------------------------------

func _kill(i: int) -> void:
	if e_alive[i] == 0:
		return
	e_alive[i] = 0
	events.append(["death", i])
	match e_kind[i]:
		Defs.K_UNIT:
			_release_order(i)
			paths.erase(i)
			path_i.erase(i)
			prowl.erase(i)
			if e_owner[i] < players.size():
				players[e_owner[i]].losses += 1
		Defs.K_BUILDING:
			var sz: int = Defs.BUILDINGS[e_type[i]]["size"]
			map.set_rect(e_tx[i], e_ty[i], e_tx[i] + sz - 1, e_ty[i] + sz - 1, SimMap.T_GRASS)
			if Defs.BUILDINGS[e_type[i]].has("src"):
				for fk: int in field_tiles.keys():
					if field_tiles[fk] == i:
						field_tiles.erase(fk)
			if e_type[i] == Defs.B_WALL:
				var wk := map.idx(e_tx[i], e_ty[i])
				wall_tiles.erase(wk)
				gate_tiles.erase(wk)
				wall_seg.erase(i)
			queues[i] = []
			if garrison.has(i):
				_eject_garrison(i)
			for sid in socket_ids:
				if e_target[sid] == i:
					e_target[sid] = NO_ID
		Defs.K_RESOURCE:
			if Defs.NODES[e_type[i]]["blocks"]:
				var sz: int = Defs.NODES[e_type[i]]["size"]
				map.set_rect(e_tx[i], e_ty[i], e_tx[i] + sz - 1, e_ty[i] + sz - 1, SimMap.T_GRASS)


func _cleanup_dead() -> void:
	for i in entity_count:
		if e_alive[i] == 1 and e_hp[i] <= 0 and (e_kind[i] == Defs.K_UNIT or e_kind[i] == Defs.K_BUILDING):
			if e_kind[i] == Defs.K_UNIT and e_type[i] == Defs.U_PATHFINDER:
				if e_state[i] == 0:
					_set_idle(i)
					e_state[i] = 1 # knocked out
					e_prog[i] = 0
					events.append(["ko", i])
				e_hp[i] = 0
				continue
			_kill(i)


func _defeat(p: int) -> void:
	if players[p].defeated:
		return
	players[p].defeated = true
	events.append(["defeat", p])
	for i in entity_count:
		if e_alive[i] == 1 and e_owner[i] == p and e_kind[i] == Defs.K_UNIT:
			_set_idle(i)


## A player with no Town Hall has HALL_GRACE to raise a new one. The clock
## stands still while a new Town Hall is actually being built (a foundation
## left alone doesn't count). A player with nothing left at all is out at once.
## New Game options, applied once before the first tick: Quick Frontier
## starts everyone in the Colony Age with a stockpile; a Treaty keeps the
## peace for its length.
func apply_match_options(quick: bool, treaty_ticks: int) -> void:
	if quick:
		for pl in players:
			pl.age = 2
			pl.res[0] += 600 * Fx.ONE
			pl.res[1] += 700 * Fx.ONE
			pl.res[2] += 400 * Fx.ONE
	treaty_until = tick + maxi(treaty_ticks, 0)


## True while a Treaty keeps these two owners from fighting.
func at_peace(a: int, b: int) -> bool:
	return tick < treaty_until and a < players.size() and b < players.size() and a != b


func _check_victory() -> void:
	if game_over:
		return
	for pl in players:
		if pl.defeated:
			continue
		if _first_hall(pl.id) != NO_ID:
			pl.hall_gone = 0
			pl.hall_prog = -1
			continue
		var f := _first_hall_any(pl.id)
		var building := f != NO_ID and pl.hall_prog >= 0 and e_prog[f] > pl.hall_prog
		pl.hall_prog = e_prog[f] if f != NO_ID else -1
		if not building:
			pl.hall_gone += 1
		if pl.hall_gone >= HALL_GRACE or (tick % 10 == 0 and not _has_anything(pl.id)):
			_defeat(pl.id)
	var alive: Array[int] = []
	for pl in players:
		if not pl.defeated:
			alive.append(pl.id)
	if alive.size() <= 1:
		game_over = true
		winner = alive[0] if alive.size() == 1 else NO_ID
		events.append(["game_over", winner])


## True while the player still owns any building or unit.
func _has_anything(p: int) -> bool:
	for i in entity_count:
		if e_alive[i] == 1 and e_owner[i] == p and (e_kind[i] == Defs.K_UNIT or e_kind[i] == Defs.K_BUILDING):
			return true
	return false


## Seconds (as ticks) a player without a Town Hall has left, or -1 while one stands.
func hall_time_left(p: int) -> int:
	if p >= players.size() or players[p].defeated or _first_hall(p) != NO_ID:
		return -1
	return maxi(0, HALL_GRACE - players[p].hall_gone)


func _first_hall_any(p: int) -> int:
	for h in town_halls:
		if e_alive[h] == 1 and e_owner[h] == p:
			return h
	return NO_ID


## Rebuilds caches and scratch buffers after a SaveGame restore.
func restore_runtime() -> void:
	_cell_next.resize(entity_count)
	_coarse_next.resize(entity_count)
	_nx.resize(entity_count)
	_ny.resize(entity_count)
	flow_cache.clear()
	flow_cache_fifo.clear()
	_inflight.clear()
	_mask_cache.clear()
	events.clear()
	_setup_rail()
	_rebuild_spatial()


## Units resting near their own Town Hall slowly recover (2% per second).
func _heal_near_halls() -> void:
	for h in town_halls:
		if e_alive[h] == 0 or e_state[h] != BS_ACTIVE:
			continue
		var owner := e_owner[h]
		for i in entity_count:
			if e_alive[i] == 1 and e_kind[i] == Defs.K_UNIT and e_owner[i] == owner and e_hp[i] > 0 \
					and e_hp[i] < e_maxhp[i] and e_task[i] != TK_ATTACK and e_state[i] == US_NORMAL \
					and Fx.length(e_x[i] - e_x[h], e_y[i] - e_y[h]) < 10 * Fx.ONE:
				e_hp[i] = mini(e_maxhp[i], e_hp[i] + maxi(1, e_maxhp[i] / 50))


# --- Visibility -----------------------------------------------------------------

## Stamps each player's sight into their visibility grid (integer math, so
## it's deterministic and the AI can use it without cheating).
func _update_vis() -> void:
	var w := map.width
	var h := map.height
	for p in players.size():
		vis[p].fill(0)
	for i in entity_count:
		if e_alive[i] == 0:
			continue
		var p := e_owner[i]
		if p >= players.size():
			continue
		var r := 0
		if e_kind[i] == Defs.K_UNIT:
			if e_state[i] == US_GARRISONED:
				continue
			r = int(Defs.UNITS[e_type[i]]["los"]) / Fx.ONE + sight_bonus(i)
		elif e_kind[i] == Defs.K_BUILDING:
			r = 10 if e_type[i] == Defs.B_TOWN_HALL else 6 + int(Defs.BUILDINGS[e_type[i]]["size"])
		else:
			continue
		var cx := e_x[i] / Fx.ONE
		var cy := e_y[i] / Fx.ONE
		var v := vis[p]
		var ex := explored[p]
		for dy in range(-r, r + 1):
			var y := cy + dy
			if y < 0 or y >= h:
				continue
			var span := Fx.isqrt(r * r + r - dy * dy)
			for x in range(maxi(cx - span, 0), mini(cx + span, w - 1) + 1):
				v[y * w + x] = 1
				ex[y * w + x] = 1
		vis[p] = v
		explored[p] = ex
	# Remember enemy buildings once seen.
	for b in building_ids:
		if e_alive[b] == 0:
			continue
		var t := (e_y[b] / Fx.ONE) * w + e_x[b] / Fx.ONE
		for p in players.size():
			if e_owner[b] != p and vis[p][t] == 1:
				seen_buildings[p][b] = true


func visible_to(p: int, x: int, y: int) -> bool:
	if p >= vis.size():
		return true
	var tx := x / Fx.ONE
	var ty := y / Fx.ONE
	return map.in_bounds(tx, ty) and vis[p][ty * map.width + tx] == 1


func explored_by(p: int, x: int, y: int) -> bool:
	if p >= explored.size():
		return true
	var tx := x / Fx.ONE
	var ty := y / Fx.ONE
	return map.in_bounds(tx, ty) and explored[p][ty * map.width + tx] == 1


# --- Queries for UI and AI -----------------------------------------------------

func is_unit(i: int) -> bool:
	return e_kind[i] == Defs.K_UNIT


func count_units(p: int, type: int = -1) -> int:
	var n := 0
	for i in entity_count:
		if e_alive[i] == 1 and e_kind[i] == Defs.K_UNIT and e_owner[i] == p \
				and (type < 0 or e_type[i] == type):
			n += 1
	return n


func count_buildings(p: int, type: int, include_foundations: bool = true) -> int:
	var n := 0
	for b in building_ids:
		if e_alive[b] == 1 and e_owner[b] == p and e_type[b] == type \
				and (include_foundations or e_state[b] == BS_ACTIVE):
			n += 1
	return n


func count_owned(p: int) -> int:
	return count_units(p)


# --- Determinism --------------------------------------------------------------

## Extra sight (tiles) for a unit standing on high ground (level 2 or more).
func sight_bonus(i: int) -> int:
	return HIGH_GROUND_SIGHT if map.level_at(e_x[i] / Fx.ONE, e_y[i] / Fx.ONE) >= 2 else 0


func state_hash() -> int:
	var hsh := 2166136261
	hsh = Fx.hash_mix(hsh, tick)
	hsh = Fx.hash_mix(hsh, entity_count)
	for i in entity_count:
		hsh = Fx.hash_mix(hsh, e_alive[i])
		hsh = Fx.hash_mix(hsh, e_x[i])
		hsh = Fx.hash_mix(hsh, e_y[i])
		hsh = Fx.hash_mix(hsh, e_hp[i])
		hsh = Fx.hash_mix(hsh, e_task[i])
		hsh = Fx.hash_mix(hsh, e_target[i])
		hsh = Fx.hash_mix(hsh, e_prog[i])
		hsh = Fx.hash_mix(hsh, e_state[i])
	for pl in players:
		for r in 3:
			hsh = Fx.hash_mix(hsh, pl.res[r])
		hsh = Fx.hash_mix(hsh, pl.renown)
		hsh = Fx.hash_mix(hsh, pl.age)
	hsh = Fx.hash_mix(hsh, rng.state)
	hsh = Fx.hash_mix(hsh, map.version)
	hsh = Fx.hash_mix(hsh, rail_level)
	for pl in players:
		hsh = Fx.hash_mix(hsh, pl.aether)
		hsh = Fx.hash_mix(hsh, pl.techs.size())
		hsh = Fx.hash_mix(hsh, 1 if pl.surged else 0)
	return hsh
