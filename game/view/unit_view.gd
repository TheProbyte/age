class_name UnitView
extends Node3D
## Draws every unit with one MultiMesh (a single draw call per mesh type).
## It interpolates between the last two sim ticks, so movement looks smooth
## at 30-60 fps even though the sim runs at 10 ticks/s.

const TEAM_COLORS: Array[Color] = [Color("3d6fd1"), Color("d14a3d"), Color("3dae5a"), Color("d1a53d")]
const MODEL_SCALE := 1.2
const STRIDE := 16 ## 12 floats transform + 4 floats custom data

var _mm: MultiMesh
var _ring_mm: MultiMesh
var _capacity := 0
var _prev_x := PackedInt32Array()
var _prev_y := PackedInt32Array()
var _cur_x := PackedInt32Array()
var _cur_y := PackedInt32Array()
var _yaw := PackedFloat32Array()
var _count := 0
var _owner := PackedByteArray()
var _time := 0.0
var _team_lin: Array[Color] = []


func _ready() -> void:
	for c in TEAM_COLORS:
		_team_lin.append(c.srgb_to_linear())
	var mat := ShaderMaterial.new()
	mat.shader = load("res://view/unit.gdshader")
	var mesh := MeshKit.soldier()
	mesh.surface_set_material(0, mat)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = mesh
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(mmi)

	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1.0, 0.92, 0.45, 1.0)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ring_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var ring := MeshKit.ring(0.3, 0.4)
	ring.surface_set_material(0, ring_mat)
	_ring_mm = MultiMesh.new()
	_ring_mm.transform_format = MultiMesh.TRANSFORM_3D
	_ring_mm.mesh = ring
	var rmi := MultiMeshInstance3D.new()
	rmi.multimesh = _ring_mm
	rmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rmi)


## Call after every sim tick.
func snapshot(world: SimWorld) -> void:
	var n := world.unit_count
	if n != _count:
		_prev_x.resize(n)
		_prev_y.resize(n)
		_yaw.resize(n)
		for i in range(_count, n):
			_prev_x[i] = world.u_x[i]
			_prev_y[i] = world.u_y[i]
			_yaw[i] = PI if world.u_owner[i] == 1 else 0.0
		_count = n
	else:
		_prev_x = _cur_x
		_prev_y = _cur_y
	_cur_x = world.u_x.duplicate()
	_cur_y = world.u_y.duplicate()
	_owner = world.u_owner
	if n > _capacity:
		_capacity = maxi(maxi(n, _capacity * 2), 256)
		_mm.instance_count = _capacity
		_ring_mm.instance_count = _capacity


func world_pos(i: int, alpha: float) -> Vector3:
	var x := lerpf(_prev_x[i], _cur_x[i], alpha) / 1000.0
	var z := lerpf(_prev_y[i], _cur_y[i], alpha) / 1000.0
	return Vector3(x, 0, z)


func unit_count() -> int:
	return _count


func owner_of(i: int) -> int:
	return _owner[i]


func render(alpha: float, delta: float, selected: Dictionary) -> void:
	_time += delta
	var buf := PackedFloat32Array()
	buf.resize(_capacity * STRIDE)
	var ring_buf := PackedFloat32Array()
	ring_buf.resize(_capacity * 12)
	var rings := 0
	var turn := clampf(delta * 10.0, 0.0, 1.0)
	for i in _count:
		var dx := float(_cur_x[i] - _prev_x[i])
		var dz := float(_cur_y[i] - _prev_y[i])
		var moving := dx * dx + dz * dz > 400.0
		if moving:
			_yaw[i] = lerp_angle(_yaw[i], atan2(dx, dz), turn)
		var p := world_pos(i, alpha)
		var bob := absf(sin(_time * 11.0 + i * 0.7)) * 0.06 if moving else 0.0
		var s := sin(_yaw[i]) * MODEL_SCALE
		var c := cos(_yaw[i]) * MODEL_SCALE
		var o := i * STRIDE
		# Row-major 3x4 transform: rotation about Y, then translation.
		buf[o] = c
		buf[o + 1] = 0.0
		buf[o + 2] = s
		buf[o + 3] = p.x
		buf[o + 4] = 0.0
		buf[o + 5] = MODEL_SCALE
		buf[o + 6] = 0.0
		buf[o + 7] = bob
		buf[o + 8] = -s
		buf[o + 9] = 0.0
		buf[o + 10] = c
		buf[o + 11] = p.z
		var team := _team_lin[_owner[i] % _team_lin.size()]
		buf[o + 12] = team.r
		buf[o + 13] = team.g
		buf[o + 14] = team.b
		var sel := selected.has(i)
		buf[o + 15] = 1.0 if sel else 0.0
		if sel:
			var r := rings * 12
			ring_buf[r] = 1.0
			ring_buf[r + 3] = p.x
			ring_buf[r + 5] = 1.0
			ring_buf[r + 7] = 0.03
			ring_buf[r + 10] = 1.0
			ring_buf[r + 11] = p.z
			rings += 1
	_mm.buffer = buf
	_mm.visible_instance_count = _count
	_ring_mm.buffer = ring_buf
	_ring_mm.visible_instance_count = rings
