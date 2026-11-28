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

## A line-infantry soldier: tricorn hat, team-colored coat, musket.
## About 1 tile tall, facing +Z.
static func soldier() -> ArrayMesh:
	var skin := Color("f1c9a0")
	var dark := Color("2d2a33")
	var trousers := Color("e9e1cc")
	var wood := Color("7a4a26")
	var steel := Color("9aa3ad")
	return combine([
		[box(Vector3(0.09, 0.22, 0.1)), at(Vector3(-0.07, 0.11, 0)), trousers],
		[box(Vector3(0.09, 0.22, 0.1)), at(Vector3(0.07, 0.11, 0)), trousers],
		[box(Vector3(0.1, 0.05, 0.14)), at(Vector3(-0.07, 0.025, 0.02)), dark],
		[box(Vector3(0.1, 0.05, 0.14)), at(Vector3(0.07, 0.025, 0.02)), dark],
		[cyl(0.14, 0.19, 0.36), at(Vector3(0, 0.4, 0)), TEAM],
		[box(Vector3(0.06, 0.34, 0.2)), at(Vector3(0, 0.42, 0.06), Vector3(0, 0, 35)), Color("f4efe2")],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(-0.2, 0.45, 0.02), Vector3(0, 0, -12)), TEAM],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(0.2, 0.45, 0.02), Vector3(0, 0, 12)), TEAM],
		[ball(0.17, 7, 4), at(Vector3(0, 0.74, 0.02)), skin],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(-0.06, 0.77, 0.18)), dark],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(0.06, 0.77, 0.18)), dark],
		[cyl(0.1, 0.2, 0.1, 3), at(Vector3(0, 0.93, -0.02), Vector3(0, 60, 0)), dark],
		[cyl(0.09, 0.12, 0.06, 6), at(Vector3(0, 0.99, -0.02)), dark],
		[box(Vector3(0.05, 0.05, 0.62)), at(Vector3(0.21, 0.55, 0.05), Vector3(-62, 0, 0)), wood],
		[box(Vector3(0.025, 0.025, 0.2)), at(Vector3(0.21, 0.86, -0.12), Vector3(-62, 0, 0)), steel],
	])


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


## Town Hall: 4x4 tiles, team-colored roof and banner, centered on the origin.
static func town_hall(team: Color) -> ArrayMesh:
	var wall := Color("efe3c4")
	var timber := Color("6b4a2f")
	var stone := Color("a7a093")
	return combine([
		[box(Vector3(3.6, 0.3, 3.6)), at(Vector3(0, 0.15, 0)), stone],
		[box(Vector3(3.0, 1.4, 2.6)), at(Vector3(0, 1.0, 0)), wall],
		[box(Vector3(3.1, 0.12, 2.7)), at(Vector3(0, 1.7, 0)), timber],
		[cyl(0.0, 2.35, 1.4, 4), at(Vector3(0, 2.45, 0), Vector3(0, 45, 0), Vector3(1.0, 1, 0.82)), team],
		[box(Vector3(0.7, 0.9, 0.1)), at(Vector3(0, 0.75, 1.32)), timber],
		[box(Vector3(0.5, 0.4, 0.08)), at(Vector3(-0.9, 1.1, 1.32)), Color("8fd3e8")],
		[box(Vector3(0.5, 0.4, 0.08)), at(Vector3(0.9, 1.1, 1.32)), Color("8fd3e8")],
		[box(Vector3(0.45, 1.2, 0.45)), at(Vector3(0.9, 2.6, -0.5)), stone],
		[cyl(0.03, 0.03, 1.4, 4), at(Vector3(-1.3, 2.4, 1.0)), timber],
		[box(Vector3(0.6, 0.38, 0.03)), at(Vector3(-1.0, 2.85, 1.0)), team],
	])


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
