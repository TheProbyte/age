class_name Effects
extends Node3D
## Lightweight particle puffs (musket smoke, cannon blasts, dust, leaves),
## all drawn with one MultiMesh.

const MAX := 600

var _mm: MultiMesh
var _p: Array = [] ## [pos, vel, age, life, size0, size1, color]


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


func emit(pos: Vector3, vel: Vector3, life: float, size0: float, size1: float, color: Color) -> void:
	if _p.size() >= MAX:
		_p.pop_front()
	_p.append([pos, vel, 0.0, life, size0, size1, color])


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


func sparkle(pos: Vector3) -> void:
	for k in 10:
		var v := Vector3(randf_range(-0.5, 0.5), randf_range(1.0, 2.2), randf_range(-0.5, 0.5))
		emit(pos + Vector3(randf_range(-1, 1), 0.5, randf_range(-1, 1)), v, randf_range(0.8, 1.4), 0.12, 0.02,
			Color(1.0, 0.9, 0.45, 1.0))


func _process(delta: float) -> void:
	var keep: Array = []
	var buf := PackedFloat32Array()
	buf.resize(MAX * 16)
	var n := 0
	for p in _p:
		p[2] = float(p[2]) + delta
		var age: float = p[2]
		var life: float = p[3]
		if age >= life:
			continue
		keep.append(p)
		var k := age / life
		var vel: Vector3 = p[1]
		p[0] = (p[0] as Vector3) + vel * delta
		p[1] = vel * (1.0 - delta * 1.8) + Vector3(0, 0.15 * delta, 0)
		var s := lerpf(p[4], p[5], 1.0 - (1.0 - k) * (1.0 - k))
		var c: Color = p[6]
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
		buf[o + 15] = c.a * (1.0 - k)
		n += 1
	_p = keep
	_mm.buffer = buf
	_mm.visible_instance_count = n
