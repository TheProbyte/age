class_name Effects
extends Node3D
## Lightweight particle puffs (musket smoke, cannon blasts, dust, leaves),
## all drawn with one MultiMesh.

const MAX := 600

var _mm: MultiMesh
var quality := 2 ## 0 = halve particle counts
var _skip := false
var _p: Array = [] ## [pos, vel, age, life, size0, size1, color, gravity, delay]


func _ready() -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	var mesh := MeshKit.ball(0.5, 7, 4)
	mesh.surface_set_material(0, mat)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_colors = true
	_mm.mesh = mesh
	_mm.instance_count = MAX
	_mm.visible_instance_count = 0
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func emit(pos: Vector3, vel: Vector3, life: float, size0: float, size1: float, color: Color,
		gravity: float = 0.0, delay: float = 0.0) -> void:
	if quality == 0:
		_skip = not _skip
		if _skip:
			return
	if _p.size() >= MAX:
		_p.pop_front()
	_p.append([pos, vel, -delay, life, size0, size1, color, gravity, delay])


## A quick bright streak from a musket to its target.
func tracer(from: Vector3, to: Vector3) -> void:
	var d := to - from
	for k in 5:
		var t := (k + 1) / 6.0
		emit(from + d * t, Vector3.ZERO, 0.06 + t * 0.05, 0.05, 0.02, Color(1.0, 0.95, 0.7, 0.9), 0.0, t * 0.05)


## A cannonball arcing to its target, with a dust burst on impact.
func cannonball(from: Vector3, to: Vector3) -> void:
	var flight := clampf(from.distance_to(to) / 14.0, 0.25, 0.8)
	var g := 9.0
	var v := (to - from) / flight
	v.y += g * flight * 0.5
	emit(from, v, flight, 0.13, 0.13, Color(0.12, 0.11, 0.1, 1.0), g)
	for k in 6:
		var dv := Vector3(randf_range(-0.8, 0.8), randf_range(0.4, 1.2), randf_range(-0.8, 0.8))
		emit(to, dv, randf_range(0.6, 1.1), 0.2, 0.7, Color(0.55, 0.45, 0.35, 0.9), 0.0, flight)


## Flames and dark smoke from a damaged building.
func fire(pos: Vector3, heavy: bool) -> void:
	for k in (5 if heavy else 3):
		var p := pos + Vector3(randf_range(-0.4, 0.4), randf_range(-0.05, 0.25), randf_range(-0.4, 0.4))
		emit(p, Vector3(0, randf_range(0.8, 1.3), 0), randf_range(0.45, 0.75), randf_range(0.34, 0.5), 0.1, Color(1.0, randf_range(0.2, 0.42), 0.03, 0.95))
	# Embers spark up out of the flames.
	if randf() < (0.6 if heavy else 0.3):
		emit(pos, Vector3(randf_range(-0.4, 0.4), randf_range(1.4, 2.2), randf_range(-0.4, 0.4)), randf_range(0.7, 1.1), 0.04, 0.02,
			Color(1.0, 0.5, 0.1, 1.0), 1.2)
	emit(pos + Vector3(randf_range(-0.4, 0.4), 0.5, randf_range(-0.4, 0.4)), Vector3(randf_range(-0.1, 0.1), 0.7, randf_range(-0.1, 0.1)),
		randf_range(1.8, 2.6), 0.25, 1.1 if heavy else 0.8, Color(0.06, 0.055, 0.05, 0.6))


## Grey smoke curling up from a building that has taken a beating.
func damage_smoke(pos: Vector3) -> void:
	var drift := Vector3(randf_range(-0.12, 0.12), randf_range(0.45, 0.7), randf_range(-0.12, 0.12))
	emit(pos + Vector3(randf_range(-0.2, 0.2), 0, randf_range(-0.2, 0.2)), drift, randf_range(2.0, 2.8),
		0.22, randf_range(0.8, 1.15), Color(0.12, 0.11, 0.1, 0.6))
	if randf() < 0.5:
		emit(pos, drift * 0.7, randf_range(1.4, 2.0), 0.12, 0.55, Color(0.22, 0.21, 0.2, 0.45), 0.0, 0.3)


## Gentle chimney smoke.
func chimney(pos: Vector3) -> void:
	emit(pos, Vector3(randf_range(-0.05, 0.05), 0.35, randf_range(-0.05, 0.05)), randf_range(2.0, 2.8),
		0.08, 0.38, Color(0.85, 0.84, 0.82, 0.5))


func smoke(pos: Vector3, dir: Vector3, big: bool = false) -> void:
	var n := 4 if big else 2
	for k in n:
		var spread := Vector3(randf_range(-0.2, 0.2), randf_range(0.1, 0.35), randf_range(-0.2, 0.2))
		emit(pos + dir * (0.1 + k * 0.12), dir * (0.6 if big else 0.4) + spread, randf_range(0.9, 1.5) * (1.4 if big else 1.0),
			0.12 if not big else 0.3, 0.45 if not big else 1.0, Color(0.93, 0.92, 0.88, 0.85))
	emit(pos + dir * 0.05, Vector3.ZERO, 0.08, 0.12 if not big else 0.3, 0.2 if not big else 0.5, Color(1.0, 0.85, 0.4, 1.0))


func dust(pos: Vector3, amount: int = 4, scale: float = 1.0, color: Color = Color(0.78, 0.68, 0.5, 0.8)) -> void:
	for k in amount:
		var v := Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 0.7), randf_range(-0.6, 0.6)) * scale
		emit(pos + Vector3(randf_range(-0.3, 0.3), 0.1, randf_range(-0.3, 0.3)) * scale, v,
			randf_range(0.6, 1.2), 0.15 * scale, 0.5 * scale, color)


## Bits flying off a tool strike (wood chips, stone, dirt).
func chips(pos: Vector3, color: Color, n: int = 5, power: float = 1.0) -> void:
	for k in n:
		var v := Vector3(randf_range(-1.2, 1.2), randf_range(1.0, 2.2), randf_range(-1.2, 1.2)) * power
		emit(pos, v, randf_range(0.35, 0.6), 0.06, 0.04, color, 6.0)


## Bright sparks from a pickaxe on rock.
func sparks(pos: Vector3) -> void:
	for k in 6:
		var v := Vector3(randf_range(-1.8, 1.8), randf_range(1.2, 2.8), randf_range(-1.8, 1.8))
		emit(pos, v, randf_range(0.15, 0.3), 0.05, 0.01, Color(1.0, 0.85, 0.4, 1.0), 7.0)


func sparkle(pos: Vector3) -> void:
	for k in 10:
		var v := Vector3(randf_range(-0.5, 0.5), randf_range(1.0, 2.2), randf_range(-0.5, 0.5))
		emit(pos + Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)), v, randf_range(0.8, 1.4), 0.12, 0.02,
			Color(1.0, 0.9, 0.45, 1.0))


## Removes every puff at once (the performance test, before it compares
## graphics options on a frozen scene).
func clear() -> void:
	_p.clear()
	_mm.visible_instance_count = 0


var _buf := PackedFloat32Array() ## kept between frames


func _process(delta: float) -> void:
	if _p.is_empty():
		if _mm.visible_instance_count != 0:
			_mm.visible_instance_count = 0
		return
	var keep: Array = []
	if _buf.size() != MAX * 16:
		_buf.resize(MAX * 16)
	var buf := _buf
	var n := 0
	for p in _p:
		p[2] = float(p[2]) + delta
		var age: float = p[2]
		var life: float = p[3]
		if age >= life:
			continue
		keep.append(p)
		if age < 0.0:
			continue # still waiting to appear
		var k := age / life
		var vel: Vector3 = p[1]
		p[0] = (p[0] as Vector3) + vel * delta
		var grav: float = p[7]
		if grav > 0.0:
			p[1] = vel - Vector3(0, grav * delta, 0)
		else:
			p[1] = vel * (1.0 - delta * 1.8) + Vector3(0, 0.15 * delta, 0)
		var s := lerpf(p[4], p[5], 1.0 - (1.0 - k) * (1.0 - k))
		var c: Color = p[6]
		var fade := 1.0 - k if grav <= 0.0 else 1.0
		var pos: Vector3 = p[0]
		var o := n * 16
		buf[o] = s
		buf[o + 3] = pos.x
		buf[o + 5] = s
		buf[o + 7] = pos.y
		buf[o + 10] = s
		buf[o + 11] = pos.z
		buf[o + 12] = c.r
		buf[o + 13] = c.g
		buf[o + 14] = c.b
		buf[o + 15] = c.a * fade
		n += 1
	_p = keep
	_mm.buffer = buf
	_mm.visible_instance_count = n
