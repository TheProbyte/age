class_name RailView
extends Node3D
## The Aether Rail: track along the route and the caravans running on it.
## Caravan positions come from the same deterministic function the sim uses.

var world: SimWorld
var _carts: Array[MeshInstance3D] = []
var _level := 0


func setup(p_world: SimWorld) -> void:
	world = p_world
	if world.rail_len <= 0:
		return
	var mat := MapView.world_material()
	var tie := MeshKit.combine([[MeshKit.box(Vector3(0.9, 0.06, 0.16)), Transform3D.IDENTITY, Color("6b4528")]])
	tie.surface_set_material(0, mat)
	var rail := MeshKit.combine([[MeshKit.box(Vector3(1.0, 0.07, 0.06)), Transform3D.IDENTITY, Color("8a9098")]])
	rail.surface_set_material(0, mat)
	var ties: Array[Transform3D] = []
	var rails: Array[Transform3D] = []
	var s := 0
	while s <= world.rail_len:
		var p := _pos(s)
		var dir := (_pos(mini(s + 300, world.rail_len)) - _pos(maxi(s - 300, 0))).normalized()
		var yaw := atan2(dir.x, dir.z)
		ties.append(Transform3D(Basis(Vector3.UP, yaw), p + Vector3(0, 0.03, 0)))
		for side in [-0.32, 0.32]:
			var n: Vector3 = Vector3(dir.z, 0, -dir.x) * side
			rails.append(Transform3D(Basis(Vector3.UP, yaw + PI * 0.5).scaled(Vector3(0.62, 1, 1)), p + n + Vector3(0, 0.08, 0)))
		s += 550
	_add_mm(tie, ties)
	_add_mm(rail, rails)
	for k in Defs.RAIL_CARTS:
		var mi := MeshInstance3D.new()
		add_child(mi)
		_carts.append(mi)
	_set_level(world.rail_level)


func _add_mm(mesh: Mesh, xfs: Array[Transform3D]) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _pos(s: int) -> Vector3:
	var p := world.rail_point(s)
	return Vector3(p.x / 1000.0, 0, p.y / 1000.0)


func _set_level(level: int) -> void:
	_level = level
	var m := MeshKit.rail_cart(level)
	m.surface_set_material(0, MapView.world_material())
	for c in _carts:
		c.mesh = m
		c.set_instance_shader_parameter("glow", 0.5 if level == 3 else 0.0)


func render(alpha: float) -> void:
	if _carts.is_empty():
		return
	if world.rail_level != _level:
		_set_level(world.rail_level)
	for k in _carts.size():
		var s0 := world.cart_s(k, world.tick - 1)
		var s1 := world.cart_s(k, world.tick)
		var s := lerpf(s0, s1, alpha) if absi(s1 - s0) <= Defs.RAIL_SPEED * 2 else float(s1)
		var p := _pos(int(s))
		var ahead := _pos(int(s) + (40 if s1 >= s0 else -40))
		var d := ahead - p
		var cart := _carts[k]
		cart.position = p + Vector3(0, 0.05, 0)
		if d.length() > 0.001:
			cart.rotation.y = atan2(d.x, d.z) - PI * 0.5
