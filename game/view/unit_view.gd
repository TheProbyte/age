class_name UnitView
extends Node3D
## Draws units with one MultiMesh per unit type (one draw call each). It
## interpolates between the last two sim ticks, so movement looks smooth at
## 30-60 fps even though the sim runs at 10 ticks/s. It also draws fallen
## units, selection rings and health bars.

const TEAM_COLORS: Array[Color] = [Color("3d6fd1"), Color("d14a3d"), Color("3dae5a"), Color("d1a53d")]
const WILD_COLOR := Color("5a4a3e")


static func team_color(owner: int) -> Color:
	var tc := ArtStyle.team_colors()
	if owner < tc.size():
		return tc[owner]
	return WILD_COLOR
const STRIDE := 16 ## 12 floats transform + 4 floats custom data
const CORPSE_TIME := 6.0

var world: SimWorld
var fog: FogOfWar
var local_player := 0
## One batch per "slot": a unit type, or for Settlers and Herders a type and
## one of its 8 looks (so each draws only its own hats and clothes).
var _mm: Array[MultiMesh] = []
var _shadow_mm: Array[MultiMesh] = [] ## low-detail twins that only cast shadows
var _full_mesh: Array[Mesh] = []
var _lite_mesh: Array[Mesh] = []
var _slot_base := PackedInt32Array() ## first slot of each unit type
var _split := PackedByteArray() ## 1 if the type has a slot per look
var _far := false
## The part of the map on screen (a circle round the camera's focus, with a
## margin for long shadows); units outside it are skipped. Radius 0 = all.
var view_center := Vector2.ZERO
var view_radius := 0.0
var _bufs: Array[PackedFloat32Array] = []
## Per unit type, looked up once: stride speed for the walk cycle, seconds
## between shots, melee only, and charging cavalry.
var _stride := PackedFloat32Array()
var _reload := PackedFloat32Array()
var _melee_only := PackedByteArray()
var _charger := PackedByteArray()
var _caps: PackedInt32Array = PackedInt32Array()
var _counts: PackedInt32Array = PackedInt32Array()
var _last_counts := PackedInt32Array() ## instances each batch drew last frame
var _ring_mm: MultiMesh
var _mark_mm: MultiMesh ## chevrons over selected units
var _brk_mm: MultiMesh ## corner brackets round selected buildings / resources
var _disc_mm: MultiMesh ## soft team-colored disc under every unit
var _bar_mm: MultiMesh
var _prev_x := PackedInt32Array()
var _prev_y := PackedInt32Array()
var _cur_x := PackedInt32Array()
var _cur_y := PackedInt32Array()
var _yaw := PackedFloat32Array()
var _idle_goal := PackedFloat32Array() ## idle units glance around
var _idle_slot := PackedInt32Array()
var _known := 0
var _time := 0.0
var _team_lin: Array[Color] = []
var _corpses: Array = [] ## [type, owner, x, z, yaw, age]
var _atk: Dictionary = {} ## unit id -> seconds since its last shot or blow
var _atk_melee: Dictionary = {} ## unit id -> true if that was a blow in melee
var _flash: Dictionary = {} ## unit id -> seconds of hit flash left
var _hop: Dictionary = {} ## unit id -> seconds of "order received" hop left

## Fired when a working Settler's tool lands (for chips, sparks and sounds).
signal work_strike(i: int, job: int, pos: Vector3)
var _wph: Dictionary = {} ## unit id -> work-cycle phase 0..1
## Work cycles per second for each job (1 chop, 2 mine, 3 berries,
## 4 butcher, 5 farm, 6 build).
const JOB_RATE := {1: 1.2, 2: 0.95, 3: 1.5, 4: 2.3, 5: 0.85, 6: 2.1}
const STRIKE_AT := 0.4


## (tool, job) for a Settler from what it's doing.
func _job_of(i: int) -> Vector2i:
	var w := world
	if not Defs.is_villager(w.e_type[i]):
		return Vector2i.ZERO
	var task := w.e_task[i]
	if task == SimWorld.TK_BUILD:
		return Vector2i(MeshKit.TOOL_HAMMER, 6)
	if task != SimWorld.TK_GATHER:
		return Vector2i.ZERO
	var tg := w.e_target[i]
	if tg >= 0 and tg < w.entity_count and w.e_kind[tg] == Defs.K_RESOURCE and Defs.is_hunt(w.e_type[tg]):
		return Vector2i(MeshKit.TOOL_GUN, 7) if w.e_state[tg] < SimWorld.HUNT_DOWN else Vector2i(MeshKit.TOOL_KNIFE, 4)
	match w._gather_src(i):
		Defs.SRC_TREE:
			return Vector2i(MeshKit.TOOL_AXE, 1)
		Defs.SRC_MINE:
			return Vector2i(MeshKit.TOOL_PICK, 2)
		Defs.SRC_BERRY:
			return Vector2i(MeshKit.TOOL_BASKET, 3)
		Defs.SRC_HUNT:
			return Vector2i(MeshKit.TOOL_KNIFE, 4)
		Defs.SRC_MILL:
			return Vector2i(MeshKit.TOOL_HOE, 5)
		Defs.SRC_PLANT:
			return Vector2i(MeshKit.TOOL_BASKET, 3) # picking the crop into a basket
	return Vector2i.ZERO


## Linear team colors for the unit shader's palette (index = owner, 4 = wild).
static func team_palette() -> PackedVector3Array:
	var out := PackedVector3Array()
	for c in ArtStyle.team_colors() + [WILD_COLOR, WILD_COLOR]:
		var l: Color = (c as Color).srgb_to_linear()
		out.append(Vector3(l.r, l.g, l.b))
	return out


static func team_index(owner: int) -> int:
	return owner if owner < TEAM_COLORS.size() else TEAM_COLORS.size()


## Clothing dyes for Settlers' coats and bodices (a) and trousers, skirts and
## scarves (b): muted frontier colors, kept clear of the team reds and blues.
const GARMENT_A := ["8a5a3a", "b08a3c", "6a7258", "5e6e3c", "6e5038", "ab9f88", "5a4a5e", "9a6a4a"]
const GARMENT_B := ["e0d6be", "c8b48a", "8f8070", "5a4636", "efe6d2", "7a7a52", "9a5a3a", "6f6255"]


static func _lin(hexes: Array) -> PackedVector3Array:
	var out := PackedVector3Array()
	for h in hexes:
		var l := Color(str(h)).srgb_to_linear()
		out.append(Vector3(l.r, l.g, l.b))
	return out


## Sets up a unit-shader material: team colors and clothing dyes.
static func setup_unit_material(mat: ShaderMaterial) -> void:
	mat.set_shader_parameter("team_colors", team_palette())
	mat.set_shader_parameter("garment_a", _lin(GARMENT_A))
	mat.set_shader_parameter("garment_b", _lin(GARMENT_B))


## Which of the 64 looks (body, hat, clothing colors) a unit wears: Settlers
## and Herders vary, everyone else is in uniform.
static func look_of(id: int, type: int) -> int:
	if type != Defs.U_VILLAGER and type != Defs.U_K_HERDER:
		return 0
	return ((id * 2654435761) >> 7) & 63


## A unit fired (ranged) or struck (melee): the shader plays the blow, or
## the shot and the reload over the unit's time between shots.
func on_shot(i: int, ranged: bool = true) -> void:
	_atk[i] = 0.0
	_atk_melee[i] = not ranged


func on_hit(i: int) -> void:
	_flash[i] = 0.14


## Selected units give a little hop when they receive an order.
func ack(ids: Array) -> void:
	for i in ids:
		_hop[int(i)] = 0.28


var _stretch := 1.0


func setup(p_world: SimWorld) -> void:
	world = p_world
	_stretch = 1.0 if MeshKit.v2 else float(ArtStyle.val("stretch", 1.0))
	for c in ArtStyle.team_colors():
		_team_lin.append(c.srgb_to_linear())
	_team_lin.append(WILD_COLOR.srgb_to_linear())
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/unit.gdshader")
	setup_unit_material(mat)
	for t in Defs.UNITS.size():
		var looks := MeshKit.v2 and (t == Defs.U_VILLAGER or t == Defs.U_K_HERDER)
		_slot_base.append(_mm.size())
		_split.append(1 if looks else 0)
		for v in (8 if looks else 1):
			MeshKit.only_look = v if looks else -1
			var mesh := MeshKit.unit_mesh(t)
			var lite := MeshKit.lite_of(func() -> ArrayMesh: return MeshKit.unit_mesh(t))
			MeshKit.only_look = -1
			mesh.surface_set_material(0, mat)
			lite.surface_set_material(0, mat)
			_add_slot(mesh, lite)
	_caps.resize(_mm.size())
	_counts.resize(_mm.size())
	_last_counts.resize(_mm.size())
	for t in Defs.UNITS.size():
		var d: Dictionary = Defs.UNITS[t]
		_stride.append(1.0 + clampf((float(d["speed"]) - 120.0) / 260.0, 0.02, 0.97))
		_reload.append(maxf(float(d["cd"]) / 10.0, 0.8))
		_melee_only.append(1 if int(d["rng"]) == 0 else 0)
		_charger.append(1 if int(MeshKit.ANIM_CLASS.get(t, 0)) == 3 else 0)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.92, 0.45, 1.0)
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	ring_mat.vertex_color_use_as_albedo = true
	var ring := MeshKit.ring(0.82, 1.0, 20)
	ring.surface_set_material(0, ring_mat)
	_ring_mm = MultiMesh.new()
	_ring_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ring_mm.use_colors = true
	_ring_mm.mesh = ring
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = _ring_mm
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rmi)

	var mark := QuadMesh.new()
	mark.size = Vector2(1.0, 1.0)
	var mark_mat := ShaderMaterial.new()
	mark_mat.shader = load("res://view/sel_marker.gdshader")
	mark.surface_set_material(0, mark_mat)
	_mark_mm = MultiMesh.new()
	_mark_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mark_mm.use_colors = true
	_mark_mm.mesh = mark
	var mkmi := MultiMeshInstance3D.new()
	mkmi.multimesh = _mark_mm
	mkmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mkmi.sorting_offset = 101.0
	add_child(mkmi)
	var brk := PlaneMesh.new()
	brk.size = Vector2(1.0, 1.0)
	var brk_mat := ShaderMaterial.new()
	brk_mat.shader = load("res://view/sel_brackets.gdshader")
	brk.surface_set_material(0, brk_mat)
	_brk_mm = MultiMesh.new()
	_brk_mm.transform_format = MultiMesh.TRANSFORM_3D
	_brk_mm.use_colors = true
	_brk_mm.mesh = brk
	var bkmi := MultiMeshInstance3D.new()
	bkmi.multimesh = _brk_mm
	bkmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(bkmi)

	var disc_mat := StandardMaterial3D.new()
	disc_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	disc_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	disc_mat.vertex_color_use_as_albedo = true
	disc_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	disc_mat.render_priority = -1
	var disc := MeshKit.ring(0.0, 1.0, 16)
	disc.surface_set_material(0, disc_mat)
	_disc_mm = MultiMesh.new()
	_disc_mm.transform_format = MultiMesh.TRANSFORM_3D
	_disc_mm.use_colors = true
	_disc_mm.mesh = disc
	var dmi := MultiMeshInstance3D.new()
	dmi.multimesh = _disc_mm
	dmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dmi)

	var bar := QuadMesh.new()
	bar.size = Vector2(1.0, 0.13)
	var bar_mat := ShaderMaterial.new()
	bar_mat.shader = load("res://view/hp_bar.gdshader")
	bar.surface_set_material(0, bar_mat)
	_bar_mm = MultiMesh.new()
	_bar_mm.transform_format = MultiMesh.TRANSFORM_3D
	_bar_mm.use_custom_data = true
	_bar_mm.mesh = bar
	var bmi := MultiMeshInstance3D.new()
	bmi.multimesh = _bar_mm
	bmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bmi.sorting_offset = 100.0
	add_child(bmi)


## Call after every sim tick.
func snapshot() -> void:
	var n := world.entity_count
	if n != _known:
		_prev_x.resize(n)
		_prev_y.resize(n)
		_yaw.resize(n)
		_idle_goal.resize(n)
		_idle_slot.resize(n)
		_cur_x.resize(n)
		_cur_y.resize(n)
		for i in range(_known, n):
			_prev_x[i] = world.e_x[i]
			_prev_y[i] = world.e_y[i]
			_cur_x[i] = world.e_x[i]
			_cur_y[i] = world.e_y[i]
			var cx := world.map.width * Fx.HALF
			_yaw[i] = PI * 0.5 if world.e_x[i] < cx else -PI * 0.5
			_idle_slot[i] = -1
		_known = n
	_prev_x = _cur_x
	_prev_y = _cur_y
	_cur_x = world.e_x.duplicate()
	_cur_y = world.e_y.duplicate()


func world_pos(i: int, alpha: float) -> Vector3:
	if i >= _known:
		return Ground.pos(world.e_x[i] / 1000.0, world.e_y[i] / 1000.0)
	var x := lerpf(_prev_x[i], _cur_x[i], alpha) / 1000.0
	var z := lerpf(_prev_y[i], _cur_y[i], alpha) / 1000.0
	return Ground.pos(x, z)


func yaw_of(i: int) -> float:
	return _yaw[i] if i < _known else 0.0


## Sets a unit's facing (for staged screenshots).
func face(i: int, yaw: float) -> void:
	if i < _known:
		_yaw[i] = yaw


func add_corpse(i: int) -> void:
	if i >= _known:
		return
	_corpses.append([world.e_type[i], world.e_owner[i], _cur_x[i] / 1000.0, _cur_y[i] / 1000.0, _yaw[i], 0.0, i % 4,
		look_of(i, world.e_type[i])])


## A batch for one slot, drawn in full; a low-detail twin casts its shadow.
func _add_slot(mesh: Mesh, lite: Mesh) -> void:
	for shadow in [false, true]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = lite if shadow else mesh
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if shadow \
			else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)
		if shadow:
			_shadow_mm.append(mm)
		else:
			_mm.append(mm)
	_full_mesh.append(mesh)
	_lite_mesh.append(lite)
	_bufs.append(PackedFloat32Array())


## The batch a unit draws in.
func _slot(t: int, look: int) -> int:
	return _slot_base[t] + (look % 8 if _split[t] == 1 else 0)


## Zoomed far out, units switch to their low-detail models.
func set_far(far: bool) -> void:
	if far == _far:
		return
	_far = far
	for s in _mm.size():
		_mm[s].mesh = _lite_mesh[s] if far else _full_mesh[s]


func _ensure_cap(t: int, n: int) -> void:
	if n <= _caps[t]:
		return
	var cap := maxi(maxi(n, _caps[t] * 2), 32)
	_caps[t] = cap
	_mm[t].instance_count = cap
	_shadow_mm[t].instance_count = cap
	_bufs[t].resize(cap * STRIDE)


static func _put(buf: PackedFloat32Array, o: int, b: Basis, p: Vector3) -> void:
	buf[o] = b.x.x
	buf[o + 1] = b.y.x
	buf[o + 2] = b.z.x
	buf[o + 3] = p.x
	buf[o + 4] = b.x.y
	buf[o + 5] = b.y.y
	buf[o + 6] = b.z.y
	buf[o + 7] = p.y
	buf[o + 8] = b.x.z
	buf[o + 9] = b.y.z
	buf[o + 10] = b.z.z
	buf[o + 11] = p.z


func render(alpha: float, delta: float, selected: Dictionary) -> void:
	_time += delta
	var w := world
	for k in _atk.keys():
		_atk[k] = float(_atk[k]) + delta
		if _atk[k] > 8.0:
			_atk.erase(k)
			_atk_melee.erase(k)
	for d: Dictionary in [_flash, _hop]:
		for k in d.keys():
			d[k] = float(d[k]) - delta
			if d[k] <= 0.0:
				d.erase(k)
	_counts.fill(0)
	# Count first so buffers are big enough.
	for i in w.entity_count:
		if w.e_alive[i] == 1 and w.e_kind[i] == Defs.K_UNIT:
			_counts[_slot(w.e_type[i], look_of(i, w.e_type[i]))] += 1
	var team_n := _team_lin.size()
	for c in _corpses:
		_counts[_slot(int(c[0]), int(c[7]))] += 1
	for t in _counts.size():
		_ensure_cap(t, _counts[t])
	_counts.fill(0)

	# Overlay buffers are kept between frames and only grow (growing them one
	# entry at a time copied them over and over).
	var cap := mini(w.entity_count, _known) + 8
	var ring_buf := _overlay_buf(0, cap)
	var mark_buf := _overlay_buf(1, cap)
	var brk_buf := _overlay_buf(2, cap)
	var marks := 0
	var brks := 0
	var disc_buf := _overlay_buf(3, cap)
	var discs := 0
	var bar_buf := _overlay_buf(4, cap)
	var rings := 0
	var bars := 0
	var turn := clampf(delta * 10.0, 0.0, 1.0)
	for i in mini(w.entity_count, _known):
		if w.e_alive[i] == 0:
			continue
		var kind := w.e_kind[i]
		if kind == Defs.K_UNIT:
			if w.e_state[i] == SimWorld.US_GARRISONED:
				continue
			if fog != null and w.e_owner[i] != local_player and not fog.is_visible(w.e_x[i], w.e_y[i]):
				continue
			if view_radius > 0.0:
				var ox := _cur_x[i] / 1000.0 - view_center.x
				var oz := _cur_y[i] / 1000.0 - view_center.y
				if ox * ox + oz * oz > view_radius * view_radius:
					continue # off screen: nothing to draw
			var t := w.e_type[i]
			var dx := float(_cur_x[i] - _prev_x[i])
			var dz := float(_cur_y[i] - _prev_y[i])
			var moving := dx * dx + dz * dz > 300.0
			var p := world_pos(i, alpha)
			if moving or w.e_task[i] != SimWorld.TK_IDLE:
				_idle_slot[i] = -1
			if moving:
				_yaw[i] = lerp_angle(_yaw[i], atan2(dx, dz), turn)
			else:
				var tg := w.e_target[i]
				if tg >= 0 and tg < w.entity_count and w.e_alive[tg] == 1 \
						and (w.e_task[i] == SimWorld.TK_ATTACK or w.e_task[i] == SimWorld.TK_GATHER or w.e_task[i] == SimWorld.TK_BUILD):
					var tx := w.e_x[tg] / 1000.0 - p.x
					var tz := w.e_y[tg] / 1000.0 - p.z
					if tx * tx + tz * tz > 0.01:
						_yaw[i] = lerp_angle(_yaw[i], atan2(tx, tz), turn)
				elif w.e_task[i] == SimWorld.TK_GATHER and tg < 0:
					var tx2 := w.e_tx[i] + 0.5 - p.x
					var tz2 := w.e_ty[i] + 0.5 - p.z
					_yaw[i] = lerp_angle(_yaw[i], atan2(tx2, tz2), turn)
				elif w.e_task[i] == SimWorld.TK_IDLE and w.e_hp[i] > 0 and w.face_dir.has(i):
					# In formation: face the way the group marched.
					var fd: Vector2i = w.face_dir[i]
					_yaw[i] = lerp_angle(_yaw[i], atan2(float(fd.x), float(fd.y)), turn * 0.5)
				elif w.e_task[i] == SimWorld.TK_IDLE and w.e_hp[i] > 0:
					# Standing around: glance one way, then another, every few seconds.
					var slot := int((_time + float(i % 17) * 0.7) / 6.5)
					if _idle_slot[i] != slot:
						if _idle_slot[i] < 0:
							_idle_goal[i] = _yaw[i]
						else:
							var hsh := float((slot * 2654435761 + i * 40503) % 1000) / 1000.0
							_idle_goal[i] = _idle_goal[i] + (hsh - 0.5) * 1.2
						_idle_slot[i] = slot
					_yaw[i] = lerp_angle(_yaw[i], _idle_goal[i], turn * 0.2)
			var bob := 0.0
			# Slight size variety so crowds don't look cloned.
			var sv := 1.15 * (0.95 + fmod(i * 0.381966, 1.0) * 0.1)
			var b := Basis(Vector3.UP, _yaw[i]).scaled(Vector3(sv, sv * _stretch, sv))
			if w.e_hp[i] <= 0:
				# Knocked-out hero lies on the ground.
				b = Basis(Vector3.UP, _yaw[i]) * Basis(Vector3.RIGHT, -PI * 0.5)
				b = b.scaled(Vector3.ONE * 1.15)
			var look := look_of(i, t)
			var slot := _slot(t, look)
			var buf := _bufs[slot]
			var o := _counts[slot] * STRIDE
			if _hop.has(i):
				bob += sin(float(_hop[i]) / 0.28 * PI) * 0.22
			_put(buf, o, b, p + Vector3(0, bob, 0))
			var anim := 0.0
			if moving:
				# The fraction tells the shader how fast the unit moves (stride).
				anim = _stride[t]
			elif _atk.has(i) and _atk_melee.get(i, false) and float(_atk[i]) < 0.9:
				anim = 4.0 + float(_atk[i]) / 0.9 ## a blow in melee
			elif _atk.has(i) and not _atk_melee.get(i, false) and float(_atk[i]) < _reload[t]:
				# The shot, then the reload over the time until the next one.
				anim = 3.0 + minf(float(_atk[i]) / _reload[t], 0.99)
			elif w.e_task[i] == SimWorld.TK_ATTACK and w.e_mv[i] == SimWorld.MV_NONE:
				## In combat between shots: hold the aim, or stand on guard.
				anim = 4.99 if _melee_only[t] == 1 or _atk_melee.get(i, false) else 3.99
			var job := _job_of(i)
			var phase := fmod(i * 0.618034, 1.0)
			if anim == 0.0 and job.y == 7:
				anim = 3.99 # hunting: aim at the animal between shots
			elif anim == 0.0 and (w.e_task[i] == SimWorld.TK_GATHER or w.e_task[i] == SimWorld.TK_BUILD) and w.e_mv[i] == SimWorld.MV_NONE:
				if job.y > 0 and job.y < 7:
					anim = 2.0 + job.y / 10.0
					var prev: float = _wph.get(i, phase)
					var cur := fmod(prev + delta * float(JOB_RATE[job.y]), 1.0)
					if (prev < STRIKE_AT and cur >= STRIKE_AT) or (cur < prev and STRIKE_AT > prev):
						work_strike.emit(i, job.y, p)
					_wph[i] = cur
					phase = minf(cur, 0.999)
				else:
					anim = 2.0
			buf[o + 12] = team_index(w.e_owner[i]) + 8 * look
			buf[o + 13] = phase + (floorf(float(_flash[i]) / 0.14 * 7.0) if _flash.has(i) else 0.0)
			buf[o + 14] = anim
			var sel := selected.has(i)
			# The "tool" also tells soldiers' poses apart: 8 = bow, 9 = charging.
			var tool := job.x
			if t == Defs.U_K_BOWMAN or t == Defs.U_K_HORSE_ARCHER:
				tool = 8
			elif moving and w.e_task[i] == SimWorld.TK_ATTACK and _charger[t] == 1:
				tool = 9
			buf[o + 15] = (1.0 if sel else 0.0) + 2.0 * tool
			_counts[slot] += 1
			var rad := w.e_radius[i] / 1000.0 * 1.25
			if w.e_owner[i] < 4 and w.e_hp[i] > 0:
				var tc := team_color(w.e_owner[i]).darkened(0.15)
				tc.s = minf(tc.s * 1.3, 1.0)
				tc.a = 0.6
				_put_ring(disc_buf, discs, p + Vector3(0, 0.04, 0), rad * 0.95, tc)
				discs += 1
			if sel:
				# A chevron above the health bar, not a ring on the ground.
				_put_ring(mark_buf, marks, p + Vector3(0, 2.0 if rad > 0.4 else 1.75, 0), 0.62 if rad > 0.4 else 0.52, _team_ring(w.e_owner[i]))
				marks += 1
			if sel or w.e_hp[i] < w.e_maxhp[i] or (GameConfig.bars_always and w.e_owner[i] < 4):
				_put_bar(bar_buf, bars, p + Vector3(0, 1.45 if rad > 0.4 else 1.25, 0), 0.7 if rad > 0.4 else 0.55,
					float(w.e_hp[i]) / float(w.e_maxhp[i]), 0.0)
				bars += 1
		elif kind == Defs.K_BUILDING:
			if w.e_owner[i] == Defs.GAIA:
				continue
			if fog != null and w.e_owner[i] != local_player and not fog.is_explored(w.e_x[i], w.e_y[i]):
				continue
			var sel_b := selected.has(i)
			var sz: float = float(Defs.BUILDINGS[w.e_type[i]]["size"])
			var bx := w.e_x[i] / 1000.0
			var bz := w.e_y[i] / 1000.0
			var bp := Vector3(bx, Ground.base(bx, bz, float(Defs.BUILDINGS[w.e_type[i]]["size"]) * 0.5), bz)
			if sel_b:
				_put_ring(brk_buf, brks, bp + Vector3(0, 0.05, 0), sz + 0.9, _team_ring(w.e_owner[i]))
				brks += 1
				_put_ring(mark_buf, marks, bp + Vector3(0, sz * 0.55 + 3.1, 0), 0.8, _team_ring(w.e_owner[i]))
				marks += 1
			var found := w.e_state[i] == SimWorld.BS_FOUNDATION
			if sel_b or found or w.e_hp[i] < w.e_maxhp[i]:
				var frac := float(w.e_hp[i]) / float(w.e_maxhp[i])
				if found:
					frac = float(w.e_prog[i]) / float(Defs.BUILDINGS[w.e_type[i]]["time"])
				_put_bar(bar_buf, bars, bp + Vector3(0, sz * 0.55 + 1.6, 0), sz * 0.55, frac, 1.0 if found else 0.0)
				bars += 1
		elif (kind == Defs.K_RESOURCE or kind == Defs.K_TREASURE) and selected.has(i):
			var rp := Ground.pos(w.e_x[i] / 1000.0, w.e_y[i] / 1000.0, 0.06)
			_put_ring(brk_buf, brks, rp, w.e_radius[i] / 1000.0 * 2.6 + 0.6, Color(1, 0.95, 0.8))
			brks += 1

	# Fallen units tip over and sink into the ground.
	var keep: Array = []
	for c in _corpses:
		c[5] = float(c[5]) + delta
		var age: float = c[5]
		if age > CORPSE_TIME:
			continue
		keep.append(c)
		var t: int = c[0]
		var tip := minf(age * 4.0, 1.0)
		var sink := maxf(age - CORPSE_TIME + 2.0, 0.0) * 0.25
		# Varied death poses: fall back, forward, or to either side.
		var pose: int = c[6]
		var axis := Vector3.RIGHT if pose < 2 else Vector3.BACK
		var sgn := -1.0 if pose % 2 == 0 else 1.0
		var b := Basis(Vector3.UP, float(c[4])) * Basis(axis, sgn * tip * PI * 0.5)
		b = b.scaled(Vector3.ONE * 1.15)
		var cs := _slot(t, int(c[7]))
		var buf := _bufs[cs]
		var o := _counts[cs] * STRIDE
		_put(buf, o, b, Vector3(c[2], Ground.at(c[2], c[3]) + 0.1 * tip - sink, c[3]))
		buf[o + 12] = team_index(int(c[1])) + 8 * int(c[7])
		buf[o + 13] = 0.0
		buf[o + 14] = 0.0
		buf[o + 15] = 0.0
		_counts[cs] += 1
	_corpses = keep

	for s in _mm.size():
		# Empty batches (most unit types, most Settler looks) send nothing.
		if _counts[s] == 0 and _last_counts[s] == 0:
			continue
		_last_counts[s] = _counts[s]
		_mm[s].buffer = _bufs[s]
		_mm[s].visible_instance_count = _counts[s]
		_shadow_mm[s].buffer = _bufs[s]
		_shadow_mm[s].visible_instance_count = _counts[s]
	_set_mm(_ring_mm, ring_buf, rings)
	_set_mm(_mark_mm, mark_buf, marks)
	_set_mm(_brk_mm, brk_buf, brks)
	_set_mm(_disc_mm, disc_buf, discs)
	_set_mm(_bar_mm, bar_buf, bars)


func _set_mm(mm: MultiMesh, buf: PackedFloat32Array, n: int) -> void:
	var cap := buf.size() / 16
	if mm.instance_count != cap:
		mm.instance_count = cap
	mm.buffer = buf
	mm.visible_instance_count = n


var _overlays: Array[PackedFloat32Array] = []


## A reusable overlay buffer (rings, chevrons, brackets, discs, bars) with
## room for at least n instances.
func _overlay_buf(k: int, n: int) -> PackedFloat32Array:
	while _overlays.size() <= k:
		_overlays.append(PackedFloat32Array())
	if _overlays[k].size() < n * 16:
		_overlays[k].resize(maxi(n * 16, _overlays[k].size() * 2))
	return _overlays[k]


func _team_ring(owner: int) -> Color:
	if owner == 0:
		return Color(1.0, 0.72, 0.18)
	return Color(0.95, 0.25, 0.18)


## Writes overlay instance k (a ring or disc of radius r at p).
func _put_ring(buf: PackedFloat32Array, k: int, p: Vector3, r: float, col: Color) -> void:
	var o := k * 16
	buf[o] = r
	buf[o + 1] = 0.0
	buf[o + 2] = 0.0
	buf[o + 3] = p.x
	buf[o + 4] = 0.0
	buf[o + 5] = 1.0
	buf[o + 6] = 0.0
	buf[o + 7] = p.y
	buf[o + 8] = 0.0
	buf[o + 9] = 0.0
	buf[o + 10] = r
	buf[o + 11] = p.z
	buf[o + 12] = col.r
	buf[o + 13] = col.g
	buf[o + 14] = col.b
	buf[o + 15] = col.a


## Writes health bar k (width, fill and kind) at p.
func _put_bar(buf: PackedFloat32Array, k: int, p: Vector3, width: float, frac: float, kind: float) -> void:
	var o := k * 16
	buf[o] = width
	buf[o + 1] = 0.0
	buf[o + 2] = 0.0
	buf[o + 3] = p.x
	buf[o + 4] = 0.0
	buf[o + 5] = 1.0
	buf[o + 6] = 0.0
	buf[o + 7] = p.y
	buf[o + 8] = 0.0
	buf[o + 9] = 0.0
	buf[o + 10] = 1.0
	buf[o + 11] = p.z
	buf[o + 12] = clampf(frac, 0.0, 1.0)
	buf[o + 13] = kind
	buf[o + 14] = 0.0
	buf[o + 15] = 0.0
