class_name MeshKit
extends RefCounted
## Builds low-poly, flat-shaded meshes from Godot primitive meshes, with a
## vertex color per part. Vertex alpha 0 marks "team color" areas, which the
## unit shader tints per instance.

const TEAM := Color(1, 1, 1, 0)


## parts: Array of [PrimitiveMesh, Transform3D, Color]
static func combine(parts: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	for part: Array in parts:
		var pm: PrimitiveMesh = part[0]
		var xf: Transform3D = part[1]
		var col: Color = part[2]
		var lin := Color(col.r, col.g, col.b).srgb_to_linear()
		lin.a = col.a
		var arr := pm.get_mesh_arrays()
		var pv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var pn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var pi: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
		var nb := xf.basis.inverse().transposed()
		var tri_count := pi.size() / 3
		for t in tri_count:
			var a := pi[t * 3]
			var b := pi[t * 3 + 1]
			var c := pi[t * 3 + 2]
			var n := (nb * (pn[a] + pn[b] + pn[c])).normalized()
			for k in [a, b, c]:
				verts.append(xf * pv[k])
				normals.append(n)
				colors.append(lin)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh


static func cyl(top: float, bottom: float, height: float, sides: int = 6) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top
	m.bottom_radius = bottom
	m.height = height
	m.radial_segments = sides
	m.rings = 0
	return m


static func ball(radius: float, sides: int = 6, rings: int = 3) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = sides
	m.rings = rings
	return m


static func box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m


static func at(pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scl: Vector3 = Vector3.ONE) -> Transform3D:
	var b := Basis.from_euler(rot_deg * (PI / 180.0)).scaled(scl)
	return Transform3D(b, pos)


# --- Asset recipes ("chunky storybook" placeholders) --------------------------
# Units are about 1 tile tall and face +Z. Vertex alpha 0 = team color.

const SKIN := Color("f1c9a0")
const DARK := Color("2d2a33")
const LINEN := Color("e9e1cc")
const WOOD := Color("7a4a26")
const STEEL := Color("a9b2bc")
const BRASS := Color("c9973f")
const HORSE := Color("8a5a3b")
const HORSE_DARK := Color("4a3328")


static func _legs(trousers: Color) -> Array:
	return [
		[box(Vector3(0.09, 0.22, 0.1)), at(Vector3(-0.07, 0.11, 0)), trousers],
		[box(Vector3(0.09, 0.22, 0.1)), at(Vector3(0.07, 0.11, 0)), trousers],
		[box(Vector3(0.1, 0.05, 0.14)), at(Vector3(-0.07, 0.025, 0.02)), DARK],
		[box(Vector3(0.1, 0.05, 0.14)), at(Vector3(0.07, 0.025, 0.02)), DARK],
	]


static func _torso(coat: Color, y: float = 0.0) -> Array:
	return [
		[cyl(0.14, 0.19, 0.36), at(Vector3(0, 0.4 + y, 0)), coat],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(-0.2, 0.45 + y, 0.02), Vector3(0, 0, -12)), coat],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(0.2, 0.45 + y, 0.02), Vector3(0, 0, 12)), coat],
		[ball(0.17, 7, 4), at(Vector3(0, 0.74 + y, 0.02)), SKIN],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(-0.06, 0.77 + y, 0.18)), DARK],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(0.06, 0.77 + y, 0.18)), DARK],
	]


static func _tricorn(y: float = 0.0) -> Array:
	return [
		[cyl(0.1, 0.2, 0.1, 3), at(Vector3(0, 0.93 + y, -0.02), Vector3(0, 60, 0)), DARK],
		[cyl(0.09, 0.12, 0.06, 6), at(Vector3(0, 0.99 + y, -0.02)), DARK],
	]


static func _musket(y: float = 0.0) -> Array:
	return [
		[box(Vector3(0.05, 0.05, 0.62)), at(Vector3(0.21, 0.55 + y, 0.05), Vector3(-62, 0, 0)), WOOD],
		[box(Vector3(0.025, 0.025, 0.2)), at(Vector3(0.21, 0.86 + y, -0.12), Vector3(-62, 0, 0)), STEEL],
	]


static func villager() -> ArrayMesh:
	var parts := _legs(Color("8a7a5c")) + [
		[cyl(0.14, 0.19, 0.36), at(Vector3(0, 0.4, 0)), Color("d8ccb0")],
		[cyl(0.15, 0.17, 0.2), at(Vector3(0, 0.46, 0)), TEAM],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(-0.2, 0.45, 0.02), Vector3(0, 0, -12)), Color("d8ccb0")],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(0.2, 0.45, 0.02), Vector3(0, 0, 12)), Color("d8ccb0")],
		[ball(0.17, 7, 4), at(Vector3(0, 0.74, 0.02)), SKIN],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(-0.06, 0.77, 0.18)), DARK],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(0.06, 0.77, 0.18)), DARK],
		[cyl(0.24, 0.24, 0.03, 8), at(Vector3(0, 0.88, 0)), Color("b8955a")],
		[cyl(0.11, 0.13, 0.1, 8), at(Vector3(0, 0.94, 0)), Color("b8955a")],
		[box(Vector3(0.04, 0.4, 0.04)), at(Vector3(0.24, 0.42, 0.12), Vector3(20, 0, 0)), WOOD],
		[box(Vector3(0.03, 0.1, 0.12)), at(Vector3(0.24, 0.6, 0.2), Vector3(20, 0, 0)), STEEL],
	]
	return combine(parts)


static func fusilier() -> ArrayMesh:
	return combine(_legs(LINEN) + _torso(TEAM) + [
		[box(Vector3(0.06, 0.34, 0.2)), at(Vector3(0, 0.42, 0.06), Vector3(0, 0, 35)), Color("f4efe2")],
	] + _tricorn() + _musket())


static func chasseur() -> ArrayMesh:
	var green := Color("3d5c3a")
	return combine(_legs(green) + _torso(TEAM) + [
		[box(Vector3(0.06, 0.34, 0.2)), at(Vector3(0, 0.42, 0.06), Vector3(0, 0, -35)), green],
		[cyl(0.13, 0.13, 0.16, 7), at(Vector3(0, 0.95, 0)), green],
		[cyl(0.22, 0.22, 0.03, 8), at(Vector3(0, 0.88, 0)), green],
		[cyl(0.0, 0.04, 0.2, 4), at(Vector3(0.1, 1.08, -0.05), Vector3(0, 0, -25)), Color("e8e2d0")],
		[box(Vector3(0.045, 0.045, 0.5)), at(Vector3(0.2, 0.55, 0.12), Vector3(-30, 0, 0)), WOOD],
		[box(Vector3(0.025, 0.025, 0.16)), at(Vector3(0.2, 0.68, -0.1), Vector3(-30, 0, 0)), STEEL],
	])


static func pikeguard() -> ArrayMesh:
	return combine(_legs(LINEN) + _torso(TEAM) + [
		[cyl(0.17, 0.2, 0.22), at(Vector3(0, 0.46, 0.01)), STEEL],
		[ball(0.19, 7, 3), at(Vector3(0, 0.88, 0), Vector3.ZERO, Vector3(1, 0.6, 1)), STEEL],
		[cyl(0.27, 0.27, 0.03, 10), at(Vector3(0, 0.86, 0)), STEEL],
		[cyl(0.0, 0.03, 0.12, 4), at(Vector3(0, 1.02, 0)), STEEL],
		[box(Vector3(0.035, 1.9, 0.035)), at(Vector3(0.24, 0.9, 0.08)), WOOD],
		[cyl(0.0, 0.05, 0.2, 4), at(Vector3(0.24, 1.94, 0.08)), STEEL],
	])


static func _horse(coat: Color, y0: float = 0.0) -> Array:
	var legs := []
	for lx in [-0.15, 0.15]:
		for lz in [-0.32, 0.32]:
			legs.append([box(Vector3(0.09, 0.42, 0.09)), at(Vector3(lx, 0.21 + y0, lz)), coat])
			legs.append([box(Vector3(0.1, 0.06, 0.11)), at(Vector3(lx, 0.03 + y0, lz + 0.01)), DARK])
	return legs + [
		[box(Vector3(0.36, 0.32, 0.86)), at(Vector3(0, 0.56 + y0, 0)), coat],
		[box(Vector3(0.22, 0.36, 0.2)), at(Vector3(0, 0.78 + y0, 0.42), Vector3(-35, 0, 0)), coat],
		[box(Vector3(0.18, 0.18, 0.34)), at(Vector3(0, 0.96 + y0, 0.58), Vector3(20, 0, 0)), coat],
		[box(Vector3(0.06, 0.2, 0.3)), at(Vector3(0, 0.92 + y0, 0.36), Vector3(-35, 0, 0)), DARK],
		[box(Vector3(0.06, 0.32, 0.06)), at(Vector3(0, 0.5 + y0, -0.48), Vector3(25, 0, 0)), DARK],
		[box(Vector3(0.4, 0.06, 0.34)), at(Vector3(0, 0.74 + y0, -0.02)), TEAM],
	]


static func _rider(y: float) -> Array:
	return [
		[box(Vector3(0.09, 0.26, 0.1)), at(Vector3(-0.2, y + 0.06, 0.04), Vector3(0, 0, 10)), LINEN],
		[box(Vector3(0.09, 0.26, 0.1)), at(Vector3(0.2, y + 0.06, 0.04), Vector3(0, 0, -10)), LINEN],
	] + _torso(TEAM, y - 0.15)


static func cuirassier() -> ArrayMesh:
	var y := 0.78
	return combine(_horse(HORSE) + _rider(y) + [
		[cyl(0.17, 0.21, 0.24), at(Vector3(0, y + 0.3, 0.01)), STEEL],
		[ball(0.19, 7, 3), at(Vector3(0, y + 0.73, 0), Vector3.ZERO, Vector3(1, 0.8, 1)), STEEL],
		[box(Vector3(0.05, 0.16, 0.3)), at(Vector3(0, y + 0.86, -0.04)), Color("b23a3a")],
		[box(Vector3(0.03, 0.03, 0.7)), at(Vector3(0.26, y + 0.35, 0.25), Vector3(-25, 0, 0)), STEEL],
	])


static func dragoon() -> ArrayMesh:
	var y := 0.78
	return combine(_horse(HORSE_DARK) + _rider(y) + _tricorn(y - 0.15) + _musket(y - 0.15))


static func _gun(barrel_len: float, wheel: float, barrel_col: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(0.36, 0.14, 0.9)), at(Vector3(0, wheel, -0.15), Vector3(-8, 0, 0)), WOOD],
		[box(Vector3(0.4, 0.06, 0.5)), at(Vector3(0, wheel + 0.08, 0.05)), TEAM],
		[cyl(wheel, wheel, 0.06, 10), at(Vector3(-0.26, wheel, 0.05), Vector3(0, 0, 90)), Color("5a3a22")],
		[cyl(wheel, wheel, 0.06, 10), at(Vector3(0.26, wheel, 0.05), Vector3(0, 0, 90)), Color("5a3a22")],
		[cyl(0.06, 0.06, 0.62, 6), at(Vector3(0, wheel, 0.05), Vector3(0, 0, 90)), DARK],
		[cyl(0.07, 0.1, barrel_len, 8), at(Vector3(0, wheel + 0.2, 0.2 + barrel_len * 0.25), Vector3(84, 0, 0)), barrel_col],
		[cyl(0.09, 0.09, 0.06, 8), at(Vector3(0, wheel + 0.23, 0.2 + barrel_len * 0.73), Vector3(84, 0, 0)), barrel_col.darkened(0.2)],
	])


static func field_gun() -> ArrayMesh:
	return _gun(0.85, 0.26, Color("b0833c"))


static func long_gun() -> ArrayMesh:
	return _gun(1.25, 0.3, Color("4a4f57"))


static func pathfinder() -> ArrayMesh:
	var coat := Color("6b4a2f")
	return combine(_legs(Color("4a3a2a")) + [
		[cyl(0.15, 0.24, 0.5), at(Vector3(0, 0.36, 0)), coat],
		[box(Vector3(0.07, 0.4, 0.22)), at(Vector3(0, 0.44, 0.05), Vector3(0, 0, 35)), TEAM],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(-0.21, 0.45, 0.02), Vector3(0, 0, -12)), coat],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(0.21, 0.45, 0.02), Vector3(0, 0, 12)), coat],
		[box(Vector3(0.36, 0.5, 0.04)), at(Vector3(0, 0.42, -0.18), Vector3(10, 0, 0)), TEAM],
		[ball(0.17, 7, 4), at(Vector3(0, 0.76, 0.02)), SKIN],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(-0.06, 0.79, 0.18)), DARK],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(0.06, 0.79, 0.18)), DARK],
		[cyl(0.3, 0.3, 0.03, 10), at(Vector3(0, 0.9, 0)), Color("4a3a2a")],
		[cyl(0.12, 0.15, 0.16, 8), at(Vector3(0, 0.99, 0)), Color("4a3a2a")],
		[cyl(0.0, 0.05, 0.36, 4), at(Vector3(0.14, 1.12, -0.06), Vector3(0, 0, -30)), Color("e04a3a")],
		[cyl(0.06, 0.06, 0.02, 5), at(Vector3(-0.1, 0.55, 0.18), Vector3(90, 0, 0)), Color("f2c14e")],
		[box(Vector3(0.05, 0.05, 0.7)), at(Vector3(-0.16, 0.6, -0.12), Vector3(-55, 0, 25)), WOOD],
	])


static func elk_lancer() -> ArrayMesh:
	var y := 0.78
	var elk := Color("9a6a42")
	var parts: Array = _horse(elk)
	parts += [
		[box(Vector3(0.03, 0.34, 0.03)), at(Vector3(-0.1, 1.2, 0.6), Vector3(0, 0, 25)), Color("e8dcc2")],
		[box(Vector3(0.03, 0.34, 0.03)), at(Vector3(0.1, 1.2, 0.6), Vector3(0, 0, -25)), Color("e8dcc2")],
		[box(Vector3(0.2, 0.03, 0.03)), at(Vector3(-0.18, 1.32, 0.6)), Color("e8dcc2")],
		[box(Vector3(0.2, 0.03, 0.03)), at(Vector3(0.18, 1.32, 0.6)), Color("e8dcc2")],
	]
	parts += _rider(y)
	parts += [
		[cyl(0.17, 0.19, 0.16, 8), at(Vector3(0, y + 0.73, 0)), Color("c9a77a")],
		[box(Vector3(0.035, 0.035, 1.6)), at(Vector3(0.26, y + 0.45, 0.4), Vector3(-8, 0, 0)), WOOD],
		[cyl(0.0, 0.05, 0.22, 4), at(Vector3(0.26, y + 0.58, 1.22), Vector3(82, 0, 0)), STEEL],
		[box(Vector3(0.12, 0.08, 0.02)), at(Vector3(0.26, y + 0.55, 1.0)), TEAM],
	]
	return combine(parts)


static func ironbeard() -> ArrayMesh:
	var iron := Color("6c727a")
	return combine([
		[box(Vector3(0.11, 0.16, 0.12)), at(Vector3(-0.08, 0.08, 0)), Color("5a4632")],
		[box(Vector3(0.11, 0.16, 0.12)), at(Vector3(0.08, 0.08, 0)), Color("5a4632")],
		[cyl(0.2, 0.24, 0.38), at(Vector3(0, 0.34, 0)), TEAM],
		[cyl(0.21, 0.23, 0.08), at(Vector3(0, 0.3, 0)), Color("4a3a2a")],
		[cyl(0.07, 0.07, 0.24, 5), at(Vector3(-0.25, 0.38, 0.02), Vector3(0, 0, -14)), TEAM],
		[cyl(0.07, 0.07, 0.24, 5), at(Vector3(0.25, 0.38, 0.02), Vector3(0, 0, 14)), TEAM],
		[ball(0.18, 7, 4), at(Vector3(0, 0.66, 0.02)), SKIN],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(-0.06, 0.7, 0.18)), DARK],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(0.06, 0.7, 0.18)), DARK],
		[box(Vector3(0.26, 0.26, 0.14)), at(Vector3(0, 0.5, 0.14), Vector3(-10, 0, 0)), Color("d8d2c4")],
		[ball(0.2, 7, 3), at(Vector3(0, 0.78, 0), Vector3.ZERO, Vector3(1, 0.7, 1)), iron],
		[cyl(0.0, 0.04, 0.12, 4), at(Vector3(0, 0.95, 0)), iron],
		[cyl(0.04, 0.07, 0.6, 6), at(Vector3(0.26, 0.48, 0.12), Vector3(-70, 0, 0)), Color("7a6a5a")],
	])


static func _quad_beast(body: Color, length: float, height: float, girth: float) -> Array:
	var parts: Array = []
	var lh := height * 0.45
	for lx in [-girth * 0.35, girth * 0.35]:
		for lz in [-length * 0.32, length * 0.32]:
			parts.append([box(Vector3(girth * 0.22, lh, girth * 0.22)), at(Vector3(lx, lh * 0.5, lz)), body.darkened(0.2)])
	parts.append([box(Vector3(girth, height * 0.5, length)), at(Vector3(0, lh + height * 0.22, 0)), body])
	return parts


static func wolf() -> ArrayMesh:
	var c := Color("8d8f94")
	return combine(_quad_beast(c, 0.7, 0.5, 0.24) + [
		[box(Vector3(0.18, 0.18, 0.24)), at(Vector3(0, 0.5, 0.42)), c],
		[box(Vector3(0.1, 0.09, 0.16)), at(Vector3(0, 0.45, 0.58)), c.lightened(0.2)],
		[cyl(0.0, 0.05, 0.1, 3), at(Vector3(-0.06, 0.63, 0.4)), c],
		[cyl(0.0, 0.05, 0.1, 3), at(Vector3(0.06, 0.63, 0.4)), c],
		[box(Vector3(0.06, 0.06, 0.3)), at(Vector3(0, 0.42, -0.45), Vector3(30, 0, 0)), c],
		[box(Vector3(0.03, 0.03, 0.02)), at(Vector3(-0.05, 0.53, 0.54)), Color("f2c14e")],
		[box(Vector3(0.03, 0.03, 0.02)), at(Vector3(0.05, 0.53, 0.54)), Color("f2c14e")],
	])


static func bear() -> ArrayMesh:
	var c := Color("6b4a32")
	return combine(_quad_beast(c, 1.0, 0.8, 0.5) + [
		[ball(0.4, 7, 4), at(Vector3(0, 0.75, -0.1), Vector3.ZERO, Vector3(1.1, 0.9, 1.3)), c],
		[ball(0.22, 7, 4), at(Vector3(0, 0.78, 0.55)), c],
		[box(Vector3(0.14, 0.12, 0.16)), at(Vector3(0, 0.72, 0.74)), Color("a07a58")],
		[ball(0.07, 5, 2), at(Vector3(-0.14, 0.97, 0.52)), c],
		[ball(0.07, 5, 2), at(Vector3(0.14, 0.97, 0.52)), c],
	])


static func bandit() -> ArrayMesh:
	var red := Color("a32b2b")
	return combine(_legs(Color("4a3a2a")) + _torso(Color("3a3330")) + [
		[box(Vector3(0.3, 0.07, 0.3)), at(Vector3(0, 0.66, 0.06)), red],
		[cyl(0.2, 0.2, 0.03, 8), at(Vector3(0, 0.88, 0)), Color("2d2a33")],
		[cyl(0.12, 0.14, 0.14, 8), at(Vector3(0, 0.95, 0)), Color("2d2a33")],
	] + _musket())


static func unit_mesh(type: int) -> ArrayMesh:
	match type:
		Defs.U_PATHFINDER:
			return pathfinder()
		Defs.U_ELK_LANCER:
			return elk_lancer()
		Defs.U_IRONBEARD:
			return ironbeard()
		Defs.U_WOLF:
			return wolf()
		Defs.U_BEAR:
			return bear()
		Defs.U_BANDIT:
			return bandit()
		Defs.U_VILLAGER:
			return villager()
		Defs.U_FUSILIER:
			return fusilier()
		Defs.U_CHASSEUR:
			return chasseur()
		Defs.U_PIKEGUARD:
			return pikeguard()
		Defs.U_CUIRASSIER:
			return cuirassier()
		Defs.U_DRAGOON:
			return dragoon()
		Defs.U_FIELD_GUN:
			return field_gun()
		Defs.U_LONG_GUN:
			return long_gun()
	return fusilier()


# --- Scenery ------------------------------------------------------------------

static func tree(variant: int) -> ArrayMesh:
	var trunk := Color("6b4a2f")
	if variant == 0:
		return combine([
			[cyl(0.07, 0.1, 0.4, 5), at(Vector3(0, 0.2, 0)), trunk],
			[cyl(0.0, 0.55, 0.7, 6), at(Vector3(0, 0.7, 0)), Color("3f7d3a")],
			[cyl(0.0, 0.42, 0.6, 6), at(Vector3(0, 1.05, 0), Vector3(0, 30, 0)), Color("4f9445")],
			[cyl(0.0, 0.28, 0.45, 6), at(Vector3(0, 1.35, 0)), Color("63a852")],
		])
	return combine([
		[cyl(0.07, 0.1, 0.5, 5), at(Vector3(0, 0.25, 0)), trunk],
		[ball(0.5, 7, 4), at(Vector3(0, 0.85, 0), Vector3.ZERO, Vector3(1, 0.85, 1)), Color("5b9a46")],
		[ball(0.3, 6, 3), at(Vector3(0.22, 1.15, 0.1)), Color("74b356")],
	])


static func rock() -> ArrayMesh:
	return combine([
		[ball(0.5, 5, 2), at(Vector3(0, 0.15, 0), Vector3(0, 0, 8), Vector3(1.0, 0.6, 0.9)), Color("9a9486")],
		[ball(0.3, 5, 2), at(Vector3(0.3, 0.12, 0.25), Vector3(0, 30, 0), Vector3(1, 0.7, 1)), Color("b0aa9b")],
	])


static func berry_bush() -> ArrayMesh:
	var parts: Array = [
		[ball(0.42, 7, 4), at(Vector3(0, 0.3, 0), Vector3.ZERO, Vector3(1, 0.75, 1)), Color("4f8a3c")],
		[ball(0.28, 6, 3), at(Vector3(0.2, 0.45, 0.1)), Color("5f9e48")],
	]
	var pts := [Vector3(0.3, 0.35, 0.2), Vector3(-0.25, 0.4, 0.22), Vector3(0.05, 0.55, 0.28),
		Vector3(-0.3, 0.3, -0.1), Vector3(0.2, 0.5, -0.2), Vector3(-0.05, 0.62, -0.05)]
	for pt in pts:
		parts.append([ball(0.07, 5, 2), at(pt), Color("c8324a")])
	return combine(parts)


static func elk() -> ArrayMesh:
	var c := Color("9a6a42")
	var parts: Array = []
	for lx in [-0.1, 0.1]:
		for lz in [-0.22, 0.22]:
			parts.append([box(Vector3(0.06, 0.34, 0.06)), at(Vector3(lx, 0.17, lz)), c.darkened(0.2)])
	parts += [
		[box(Vector3(0.26, 0.24, 0.62)), at(Vector3(0, 0.44, 0)), c],
		[box(Vector3(0.14, 0.28, 0.14)), at(Vector3(0, 0.62, 0.3), Vector3(-30, 0, 0)), c],
		[box(Vector3(0.13, 0.12, 0.24)), at(Vector3(0, 0.76, 0.42)), c],
		[box(Vector3(0.2, 0.12, 0.16)), at(Vector3(0, 0.38, -0.3)), Color("e8dcc2")],
		[box(Vector3(0.03, 0.22, 0.03)), at(Vector3(-0.08, 0.92, 0.38), Vector3(0, 0, 25)), Color("e8dcc2")],
		[box(Vector3(0.03, 0.22, 0.03)), at(Vector3(0.08, 0.92, 0.38), Vector3(0, 0, -25)), Color("e8dcc2")],
		[box(Vector3(0.14, 0.03, 0.03)), at(Vector3(-0.14, 1.0, 0.38)), Color("e8dcc2")],
		[box(Vector3(0.14, 0.03, 0.03)), at(Vector3(0.14, 1.0, 0.38)), Color("e8dcc2")],
	]
	return combine(parts)


static func gold_mine() -> ArrayMesh:
	var gold := Color("f2c14e")
	return combine([
		[ball(0.8, 6, 3), at(Vector3(0, 0.2, 0), Vector3(0, 10, 0), Vector3(1.1, 0.6, 1.0)), Color("8d877a")],
		[ball(0.5, 5, 2), at(Vector3(0.5, 0.35, -0.3), Vector3(0, 40, 0), Vector3(1, 0.9, 1)), Color("a19b8c")],
		[ball(0.4, 5, 2), at(Vector3(-0.55, 0.25, 0.3)), Color("958f80")],
		[ball(0.16, 5, 2), at(Vector3(0.1, 0.62, 0.35)), gold],
		[ball(0.13, 5, 2), at(Vector3(-0.3, 0.5, 0.55)), gold],
		[ball(0.11, 5, 2), at(Vector3(0.55, 0.62, 0.1)), gold],
		[ball(0.12, 5, 2), at(Vector3(-0.1, 0.72, -0.2)), gold],
		[box(Vector3(0.5, 0.45, 0.06)), at(Vector3(0, 0.22, 0.79)), Color("3a2f28")],
		[box(Vector3(0.08, 0.5, 0.08)), at(Vector3(-0.28, 0.25, 0.8)), WOOD],
		[box(Vector3(0.08, 0.5, 0.08)), at(Vector3(0.28, 0.25, 0.8)), WOOD],
		[box(Vector3(0.66, 0.08, 0.1)), at(Vector3(0, 0.5, 0.8)), WOOD],
	])


static func node_mesh(type: int) -> ArrayMesh:
	match type:
		Defs.N_BERRY:
			return berry_bush()
		Defs.N_DEER:
			return elk()
	return gold_mine()


# --- Buildings (centered on the footprint, door facing +Z) --------------------

const WALL := Color("efe3c4")
const TIMBER := Color("6b4a2f")
const STONE := Color("a7a093")
const GLASS := Color("8fd3e8")


## Triangular prism roof: ridge along X, width w, depth d, height h, with
## its base at height base_y.
static func _gable(w: float, d: float, h: float, base_y: float, col: Color) -> Array:
	# A 3-sided cylinder's first vertex points along its local +Z. Map the
	# axis (local Y) to world X and that vertex to world +Y (the ridge).
	var rot := Basis(Vector3(0, 0, 1), Vector3(1, 0, 0), Vector3(0, 1, 0))
	var b := rot * Basis.from_scale(Vector3(d / 1.732, w, h / 1.5))
	return [[cyl(1.0, 1.0, 1.0, 3), Transform3D(b, Vector3(0, base_y + h / 3.0, 0)), col]]


static func town_hall(team: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(3.6, 0.3, 3.6)), at(Vector3(0, 0.15, 0)), STONE],
		[box(Vector3(3.0, 1.4, 2.6)), at(Vector3(0, 1.0, 0)), WALL],
		[box(Vector3(3.1, 0.12, 2.7)), at(Vector3(0, 1.7, 0)), TIMBER],
		[cyl(0.0, 2.35, 1.4, 4), at(Vector3(0, 2.45, 0), Vector3(0, 45, 0), Vector3(1.0, 1, 0.82)), team],
		[box(Vector3(0.7, 0.9, 0.1)), at(Vector3(0, 0.75, 1.32)), TIMBER],
		[box(Vector3(0.5, 0.4, 0.08)), at(Vector3(-0.9, 1.1, 1.32)), GLASS],
		[box(Vector3(0.5, 0.4, 0.08)), at(Vector3(0.9, 1.1, 1.32)), GLASS],
		[box(Vector3(0.45, 1.2, 0.45)), at(Vector3(0.9, 2.6, -0.5)), STONE],
		[cyl(0.03, 0.03, 1.4, 4), at(Vector3(-1.3, 2.4, 1.0)), TIMBER],
		[box(Vector3(0.6, 0.38, 0.03)), at(Vector3(-1.0, 2.85, 1.0)), team],
	])


static func house(team: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(1.6, 0.12, 1.6)), at(Vector3(0, 0.06, 0)), STONE],
		[box(Vector3(1.3, 0.8, 1.1)), at(Vector3(0, 0.52, 0)), WALL],
		[box(Vector3(0.3, 0.5, 0.06)), at(Vector3(0, 0.37, 0.56)), TIMBER],
		[box(Vector3(0.26, 0.22, 0.05)), at(Vector3(0.4, 0.6, 0.56)), GLASS],
		[box(Vector3(0.18, 0.5, 0.18)), at(Vector3(0.4, 1.3, -0.25)), STONE],
	] + _gable(1.5, 1.35, 0.6, 0.9, team))


static func mill(team: Color) -> ArrayMesh:
	return combine([
		[cyl(1.3, 1.35, 0.15, 10), at(Vector3(0, 0.07, 0)), Color("c9b27a")],
		[cyl(0.75, 0.95, 1.8, 8), at(Vector3(0, 1.0, 0)), WALL],
		[cyl(0.0, 1.0, 0.9, 8), at(Vector3(0, 2.35, 0)), team],
		[box(Vector3(0.35, 0.6, 0.06)), at(Vector3(0, 0.4, 0.88)), TIMBER],
		[box(Vector3(1.0, 0.35, 0.6)), at(Vector3(-1.0, 0.25, 0.6)), Color("d9c27a")],
	])


static func mill_blades() -> ArrayMesh:
	var parts: Array = [[cyl(0.1, 0.1, 0.2, 6), at(Vector3(0, 0, 0), Vector3(90, 0, 0)), TIMBER]]
	for k in 4:
		var a := k * 90.0
		var dir := Vector3(sin(deg_to_rad(a)), cos(deg_to_rad(a)), 0)
		parts.append([box(Vector3(0.06, 1.3, 0.04)), at(dir * 0.65, Vector3(0, 0, -a)), TIMBER])
		parts.append([box(Vector3(0.28, 1.0, 0.02)), at(dir * 0.75 + Vector3(0, 0, 0.02), Vector3(0, 0, -a)), LINEN])
	return combine(parts)


static func plantation(team: Color) -> ArrayMesh:
	var parts: Array = [
		[box(Vector3(2.8, 0.08, 2.8)), at(Vector3(0, 0.04, 0)), Color("7a5a36")],
		[box(Vector3(0.9, 0.7, 0.8)), at(Vector3(-0.85, 0.4, -0.9)), WALL],
	] + _gable(1.05, 0.95, 0.45, 0.74, team).map(func(pp: Array) -> Array:
		return [pp[0], Transform3D(pp[1].basis, pp[1].origin + Vector3(-0.85, 0, -0.9)), pp[2]])
	for row in 4:
		for k in 5:
			var x := -1.1 + k * 0.55
			var z := 0.0 + row * 0.38
			if row == 0 and x < 0:
				continue
			parts.append([ball(0.16, 5, 2), at(Vector3(x, 0.2, z - 0.25), Vector3.ZERO, Vector3(1, 1.3, 1)), Color("4f8a3c")])
			parts.append([ball(0.05, 4, 2), at(Vector3(x + 0.06, 0.34, z - 0.2)), Color("f2c14e")])
	for fx in [-1.38, 1.38]:
		parts.append([box(Vector3(0.05, 0.3, 2.8)), at(Vector3(fx, 0.15, 0)), TIMBER])
	return combine(parts)


static func barracks(team: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(2.8, 0.15, 2.6)), at(Vector3(0, 0.07, 0)), STONE],
		[box(Vector3(2.5, 1.0, 1.6)), at(Vector3(0, 0.65, -0.3)), WALL],
		[box(Vector3(2.56, 0.12, 0.08)), at(Vector3(0, 0.6, 0.52)), TIMBER],
		[box(Vector3(0.5, 0.7, 0.06)), at(Vector3(0, 0.5, 0.51)), TIMBER],
		[box(Vector3(0.08, 1.6, 0.08)), at(Vector3(1.1, 0.8, 1.0)), TIMBER],
		[box(Vector3(0.55, 0.35, 0.03)), at(Vector3(1.38, 1.4, 1.0)), team],
		[box(Vector3(0.9, 0.08, 0.1)), at(Vector3(-0.7, 0.55, 0.9)), TIMBER],
		[box(Vector3(0.04, 0.8, 0.04)), at(Vector3(-0.95, 0.65, 0.95), Vector3(-10, 0, 0)), WOOD],
		[box(Vector3(0.04, 0.8, 0.04)), at(Vector3(-0.7, 0.65, 0.95), Vector3(-10, 0, 0)), WOOD],
		[box(Vector3(0.04, 0.8, 0.04)), at(Vector3(-0.45, 0.65, 0.95), Vector3(-10, 0, 0)), WOOD],
	] + _gable(2.65, 1.8, 0.75, 1.14, team).map(func(pp: Array) -> Array:
		return [pp[0], Transform3D(pp[1].basis, pp[1].origin + Vector3(0, 0, -0.3)), pp[2]]))


static func stable(team: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(2.8, 0.1, 2.8)), at(Vector3(0, 0.05, 0)), Color("c9b27a")],
		[box(Vector3(2.4, 1.1, 1.8)), at(Vector3(0, 0.6, -0.2)), Color("9b5d3a")],
		[box(Vector3(0.8, 0.8, 0.06)), at(Vector3(0, 0.45, 0.71)), TIMBER],
		[box(Vector3(0.7, 0.06, 0.06)), at(Vector3(0, 0.45, 0.75), Vector3(0, 0, 45)), WALL],
		[box(Vector3(0.7, 0.06, 0.06)), at(Vector3(0, 0.45, 0.75), Vector3(0, 0, -45)), WALL],
		[cyl(0.3, 0.3, 0.5, 8), at(Vector3(1.0, 0.3, 1.0), Vector3(0, 0, 90)), Color("e0c060")],
		[box(Vector3(0.06, 0.4, 1.2)), at(Vector3(-1.3, 0.25, 0.9)), TIMBER],
	] + _gable(2.55, 2.0, 0.85, 1.14, team).map(func(pp: Array) -> Array:
		return [pp[0], Transform3D(pp[1].basis, pp[1].origin + Vector3(0, 0, -0.2)), pp[2]]))


static func foundry(team: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(2.8, 0.15, 2.8)), at(Vector3(0, 0.07, 0)), Color("8d877a")],
		[box(Vector3(2.3, 1.2, 1.8)), at(Vector3(0, 0.7, -0.2)), STONE],
		[box(Vector3(0.7, 0.6, 0.06)), at(Vector3(0, 0.45, 0.71)), Color("e06a2a")],
		[cyl(0.25, 0.32, 2.6, 6), at(Vector3(0.75, 1.5, -0.6)), Color("7a6f66")],
		[box(Vector3(0.5, 0.35, 0.35)), at(Vector3(-0.8, 0.3, 1.0)), DARK],
		[cyl(0.08, 0.12, 0.7, 8), at(Vector3(0.6, 0.3, 1.0), Vector3(90, 0, 0)), Color("b0833c")],
	] + _gable(2.45, 2.0, 0.65, 1.29, team).map(func(pp: Array) -> Array:
		return [pp[0], Transform3D(pp[1].basis, pp[1].origin + Vector3(0, 0, -0.2)), pp[2]]))


static func outpost(team: Color) -> ArrayMesh:
	var parts: Array = [[box(Vector3(1.4, 0.12, 1.4)), at(Vector3(0, 0.06, 0)), STONE]]
	for lx in [-0.45, 0.45]:
		for lz in [-0.45, 0.45]:
			parts.append([box(Vector3(0.12, 2.2, 0.12)), at(Vector3(lx, 1.1, lz)), TIMBER])
	parts += [
		[box(Vector3(1.2, 0.5, 1.2)), at(Vector3(0, 2.2, 0)), WALL],
		[cyl(0.0, 1.0, 0.8, 4), at(Vector3(0, 2.85, 0), Vector3(0, 45, 0)), team],
		[box(Vector3(1.0, 0.08, 0.08)), at(Vector3(0, 1.0, 0.45), Vector3(0, 0, 35)), TIMBER],
		[box(Vector3(1.0, 0.08, 0.08)), at(Vector3(0, 1.0, -0.45), Vector3(0, 0, -35)), TIMBER],
	]
	return combine(parts)


static func lodge(team: Color, tribe: int) -> ArrayMesh:
	if tribe == 1:
		return combine([
			[box(Vector3(1.8, 0.15, 1.8)), at(Vector3(0, 0.07, 0)), Color("8d877a")],
			[box(Vector3(1.4, 0.8, 1.2)), at(Vector3(0, 0.55, 0)), STONE],
			[box(Vector3(0.4, 0.55, 0.05)), at(Vector3(0, 0.42, 0.61)), TIMBER],
			[box(Vector3(0.25, 0.9, 0.25)), at(Vector3(0.45, 1.2, -0.3)), Color("7a6f66")],
			[box(Vector3(0.3, 0.2, 0.2)), at(Vector3(-0.6, 0.25, 0.75)), DARK],
			[box(Vector3(0.05, 1.3, 0.05)), at(Vector3(-0.7, 0.65, 0.7)), TIMBER],
			[box(Vector3(0.4, 0.26, 0.03)), at(Vector3(-0.48, 1.15, 0.7)), team],
		] + _gable(1.5, 1.3, 0.5, 0.95, Color("6c727a")))
	return combine([
		[cyl(0.95, 0.95, 0.08, 10), at(Vector3(0, 0.04, 0)), Color("b89b6a")],
		[cyl(0.0, 0.75, 1.5, 7), at(Vector3(0, 0.78, 0)), Color("e8dcc2")],
		[cyl(0.0, 0.2, 0.4, 7), at(Vector3(0, 1.45, 0)), Color("9a6a42")],
		[box(Vector3(0.3, 0.45, 0.04)), at(Vector3(0, 0.25, 0.6), Vector3(-25, 0, 0)), Color("6b4a2f")],
		[cyl(0.72, 0.6, 0.1, 7), at(Vector3(0, 0.7, 0)), team],
		[box(Vector3(0.05, 1.4, 0.05)), at(Vector3(0.75, 0.7, 0.6)), TIMBER],
		[box(Vector3(0.3, 0.03, 0.03)), at(Vector3(0.75, 1.45, 0.6), Vector3(0, 0, 30)), Color("e8dcc2")],
		[box(Vector3(0.3, 0.03, 0.03)), at(Vector3(0.75, 1.45, 0.6), Vector3(0, 0, -30)), Color("e8dcc2")],
	])


static func station(team: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(1.8, 0.25, 1.6)), at(Vector3(0, 0.12, 0)), STONE],
		[box(Vector3(1.4, 0.7, 0.8)), at(Vector3(0, 0.6, -0.3)), WALL],
		[box(Vector3(0.35, 0.5, 0.05)), at(Vector3(0, 0.5, 0.11)), TIMBER],
		[box(Vector3(0.06, 0.9, 0.06)), at(Vector3(-0.7, 0.7, 0.6)), TIMBER],
		[box(Vector3(0.06, 0.9, 0.06)), at(Vector3(0.7, 0.7, 0.6)), TIMBER],
		[box(Vector3(1.7, 0.08, 1.0)), at(Vector3(0, 1.15, 0.25), Vector3(-12, 0, 0)), team],
		[box(Vector3(0.5, 0.18, 0.04)), at(Vector3(0, 1.25, -0.71)), Color("f2c14e")],
		[cyl(0.07, 0.07, 0.4, 6), at(Vector3(0.45, 1.25, -0.4)), Color("3fe0d0")],
	])


static func village(tribe: int) -> ArrayMesh:
	var parts: Array = [[cyl(1.6, 1.6, 0.06, 12), at(Vector3(0, 0.03, 0)), Color("b89b6a")]]
	if tribe == 1:
		for pp in [Vector3(-0.7, 0, -0.6), Vector3(0.8, 0, -0.3), Vector3(-0.2, 0, 0.8)]:
			parts.append([box(Vector3(0.9, 0.6, 0.8)), at(pp + Vector3(0, 0.3, 0)), STONE])
			parts.append([cyl(0.0, 0.7, 0.4, 4), at(pp + Vector3(0, 0.8, 0), Vector3(0, 45, 0)), Color("6c727a")])
		parts.append([box(Vector3(0.3, 0.25, 0.2)), at(Vector3(0.6, 0.12, 0.7)), DARK])
		parts.append([cyl(0.12, 0.14, 0.9, 6), at(Vector3(0.5, 1.2, -0.5)), Color("7a6f66")])
	else:
		for pp in [Vector3(-0.7, 0, -0.5), Vector3(0.8, 0, -0.4), Vector3(0.0, 0, 0.7)]:
			parts.append([cyl(0.0, 0.55, 1.2, 7), at(pp + Vector3(0, 0.6, 0)), Color("e8dcc2")])
			parts.append([cyl(0.0, 0.15, 0.3, 7), at(pp + Vector3(0, 1.25, 0)), Color("9a6a42")])
			parts.append([cyl(0.5, 0.42, 0.12, 7), at(pp + Vector3(0, 0.55, 0)), Color("b23a3a")])
		parts.append([cyl(0.06, 0.06, 1.7, 5), at(Vector3(-0.1, 0.85, -0.05)), Color("8a5a3b")])
		parts.append([box(Vector3(0.5, 0.04, 0.04)), at(Vector3(-0.1, 1.65, -0.05), Vector3(0, 0, 30)), Color("e8dcc2")])
		parts.append([box(Vector3(0.5, 0.04, 0.04)), at(Vector3(-0.1, 1.65, -0.05), Vector3(0, 0, -30)), Color("e8dcc2")])
	parts.append([cyl(0.25, 0.3, 0.12, 8), at(Vector3(0.2, 0.06, 0.0)), Color("5a4a3a")])
	parts.append([cyl(0.0, 0.15, 0.3, 5), at(Vector3(0.2, 0.25, 0.0)), Color("f29a3a")])
	return combine(parts)


static func treasure(type: int) -> ArrayMesh:
	var gold := Color("f2c14e")
	match type:
		0:
			return combine([
				[box(Vector3(0.9, 0.3, 0.6)), at(Vector3(0, 0.35, 0), Vector3(0, 0, 8)), Color("8a5a3b")],
				[cyl(0.22, 0.22, 0.05, 8), at(Vector3(-0.35, 0.22, 0.33), Vector3(90, 0, 0)), Color("5a3a22")],
				[cyl(0.22, 0.22, 0.05, 8), at(Vector3(0.35, 0.18, 0.33), Vector3(90, 0, 0)), Color("5a3a22")],
				[box(Vector3(0.4, 0.3, 0.3)), at(Vector3(-0.1, 0.62, 0)), Color("b8955a")],
				[box(Vector3(0.25, 0.2, 0.25)), at(Vector3(0.25, 0.58, 0.05)), Color("a07a48")],
			])
		3:
			return combine([
				[box(Vector3(0.9, 0.2, 0.9)), at(Vector3(0, 0.1, 0)), STONE],
				[box(Vector3(0.35, 0.9, 0.35)), at(Vector3(0, 0.6, 0)), Color("b0aa9b")],
				[ball(0.2, 6, 3), at(Vector3(0, 1.2, 0)), Color("3fe0d0")],
			])
		4:
			return combine([
				[cyl(0.0, 0.6, 0.9, 4), at(Vector3(0, 0.45, 0), Vector3(0, 45, 0)), Color("d9c9a3")],
				[box(Vector3(0.3, 0.2, 0.3)), at(Vector3(0.6, 0.1, 0.3)), Color("8a5a3b")],
				[cyl(0.0, 0.1, 0.25, 5), at(Vector3(0.0, 0.12, 0.7)), Color("f29a3a")],
			])
		5:
			return combine([
				[cyl(0.35, 0.45, 0.4, 8), at(Vector3(0, 0.2, 0)), STONE],
				[cyl(0.12, 0.15, 0.5, 6), at(Vector3(0, 0.65, 0)), Color("b0aa9b")],
				[ball(0.22, 7, 4), at(Vector3(0, 1.05, 0)), Color("8af2e8")],
				[cyl(0.32, 0.32, 0.04, 10), at(Vector3(0, 1.05, 0), Vector3(70, 0, 0)), gold],
			])
	return combine([
		[box(Vector3(0.6, 0.35, 0.4)), at(Vector3(0, 0.18, 0)), Color("8a5a3b")],
		[box(Vector3(0.62, 0.14, 0.42)), at(Vector3(0, 0.42, -0.02), Vector3(-20, 0, 0)), Color("7a4a2b")],
		[box(Vector3(0.64, 0.05, 0.05)), at(Vector3(0, 0.25, 0.2)), gold],
		[box(Vector3(0.1, 0.12, 0.04)), at(Vector3(0, 0.3, 0.21)), gold],
		[ball(0.09, 5, 2), at(Vector3(-0.15, 0.4, 0.05)), gold],
		[ball(0.08, 5, 2), at(Vector3(0.12, 0.42, 0.08)), gold],
	])


## Rail car by route level: wagon, steam engine, aether express.
static func rail_cart(level: int) -> ArrayMesh:
	var wheel := Color("3a2f28")
	var parts: Array = []
	for wx in [-0.3, 0.3]:
		for wz in [-0.25, 0.25]:
			parts.append([cyl(0.14, 0.14, 0.05, 8), at(Vector3(wx, 0.14, wz), Vector3(90, 0, 0)), wheel])
	if level <= 1:
		parts += [
			[box(Vector3(0.9, 0.3, 0.5)), at(Vector3(0, 0.35, 0)), Color("8a5a3b")],
			[ball(0.32, 6, 3), at(Vector3(0, 0.55, 0), Vector3.ZERO, Vector3(1.4, 0.8, 0.85)), Color("e8dcc2")],
		]
	else:
		var body := Color("3a4048") if level == 2 else Color("2a3a48")
		parts += [
			[cyl(0.22, 0.22, 0.8, 8), at(Vector3(0, 0.45, 0), Vector3(0, 0, 90)), body],
			[cyl(0.06, 0.09, 0.3, 6), at(Vector3(0.25, 0.75, 0)), DARK],
			[box(Vector3(0.3, 0.4, 0.45)), at(Vector3(-0.32, 0.5, 0)), Color("b23a3a")],
		]
		if level == 3:
			parts.append([cyl(0.24, 0.24, 0.1, 8), at(Vector3(0.05, 0.45, 0), Vector3(0, 0, 90)), Color("3fe0d0")])
			parts.append([cyl(0.24, 0.24, 0.1, 8), at(Vector3(-0.15, 0.45, 0), Vector3(0, 0, 90)), Color("3fe0d0")])
	return combine(parts)


static func socket_marker(rail: bool) -> ArrayMesh:
	var c := Color("f2c14e") if rail else Color("e8dcc2")
	var parts: Array = []
	for k in 4:
		var a := k * 90.0
		var d := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
		parts.append([box(Vector3(1.6, 0.04, 0.12)), Transform3D(Basis(Vector3.UP, deg_to_rad(a)), d * 0.85 + Vector3(0, 0.03, 0)), c])
	parts.append([box(Vector3(0.08, 0.7, 0.08)), at(Vector3(0.8, 0.35, 0.8)), TIMBER])
	parts.append([box(Vector3(0.35, 0.22, 0.03)), at(Vector3(0.62, 0.62, 0.8)), c])
	return combine(parts)


static func building_mesh(type: int, team: Color) -> ArrayMesh:
	match type:
		Defs.B_STATION:
			return station(team)
		Defs.B_TOWN_HALL:
			return town_hall(team)
		Defs.B_HOUSE:
			return house(team)
		Defs.B_MILL:
			return mill(team)
		Defs.B_PLANTATION:
			return plantation(team)
		Defs.B_BARRACKS:
			return barracks(team)
		Defs.B_STABLE:
			return stable(team)
		Defs.B_FOUNDRY:
			return foundry(team)
	return outpost(team)


## Construction site: dirt pad with corner posts.
static func foundation(size: int) -> ArrayMesh:
	var h := size * 0.5 - 0.15
	var parts: Array = [[box(Vector3(size - 0.1, 0.06, size - 0.1)), at(Vector3(0, 0.03, 0)), Color("b89b6a")]]
	for lx in [-h, h]:
		for lz in [-h, h]:
			parts.append([box(Vector3(0.1, 0.6, 0.1)), at(Vector3(lx, 0.3, lz)), TIMBER])
	parts.append([box(Vector3(size - 0.3, 0.06, 0.06)), at(Vector3(0, 0.55, h)), TIMBER])
	parts.append([box(Vector3(size - 0.3, 0.06, 0.06)), at(Vector3(0, 0.55, -h)), TIMBER])
	return combine(parts)


## Flat ring for selection and move markers.
static func ring(inner: float, outer: float, sides: int = 16) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in sides:
		var a0 := TAU * i / sides
		var a1 := TAU * (i + 1) / sides
		var p0i := Vector3(cos(a0) * inner, 0, sin(a0) * inner)
		var p0o := Vector3(cos(a0) * outer, 0, sin(a0) * outer)
		var p1i := Vector3(cos(a1) * inner, 0, sin(a1) * inner)
		var p1o := Vector3(cos(a1) * outer, 0, sin(a1) * outer)
		for v in [p0i, p1o, p0o, p0i, p1i, p1o]:
			verts.append(v)
			normals.append(Vector3.UP)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out)
	return mesh
