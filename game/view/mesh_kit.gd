class_name MeshKit
extends RefCounted
## Builds low-poly, flat-shaded meshes from Godot primitive meshes, with a
## vertex color per part. Vertex alpha 0 marks "team color" areas, which the
## unit shader tints per instance.

const TEAM := Color(1, 1, 1, 0)
## While true, combine() passes colors through the art style's palette (scenery).
static var grading := false
## Use the Golden Frontier model set (MeshKit2) where it has a recipe.
static var v2 := false


## Animation part ids (read by unit.gdshader).
const P_LEG_L := 1
const P_LEG_R := 2
const P_ARM_L := 3
const P_ARM_R := 4 ## right arm and whatever it holds
const P_HOOF_A := 6 ## front-left + back-right legs
const P_HOOF_B := 7
const P_WHEEL := 9
const P_BARREL := 10
const P_SHIN_L := 11 ## lower leg: bends at the knee, then swings with the thigh
const P_SHIN_R := 12
const P_GUN := 13 ## a musket: in the right hand, stood upright to be loaded
const P_CREW := 15 ## a gun crewman's body (stays put when the gun recoils)

## Tools a Settler carries; only the one for the current job is drawn.
const TOOL_AXE := 1
const TOOL_PICK := 2
const TOOL_BASKET := 3
const TOOL_GUN := 4 ## musket (Aurelian) or bow (Kossar) for hunting
const TOOL_KNIFE := 5
const TOOL_HOE := 6
const TOOL_HAMMER := 7

## Animation class per unit type (read by unit.gdshader from UV2.y):
## 0 ranged foot (aims), 1 melee foot (swings), 2 ranged rider, 3 melee rider,
## 4 vehicle/gun, 5 animal (old two-group legs), 6 rigged animal (BeastKit),
## 7/8 ranged/melee rider on a rigged horse (Golden Frontier cavalry),
## 9 field gun with a crew of two (recoils, crew run it up and reload).
const ANIM_CLASS := {
	Defs.U_VILLAGER: 1, Defs.U_K_HERDER: 1, Defs.U_WOLF: 6, Defs.U_BEAR: 6, Defs.U_GLOWSTAG: 6, Defs.U_CRYSTALBACK: 6,
	Defs.U_CUIRASSIER: 3, Defs.U_ELK_LANCER: 3, Defs.U_K_SABER: 3, Defs.U_K_IRONHORN: 3, Defs.U_STORM_RIDER: 3,
	Defs.U_DRAGOON: 2, Defs.U_K_HORSE_ARCHER: 2,
	Defs.U_FIELD_GUN: 9, Defs.U_LONG_GUN: 9, Defs.U_K_OX_GUN: 4, Defs.U_AETHER_BATTERY: 9, Defs.U_THUNDER_WAGON: 4,
}
static var anim_class := 0


## parts: Array of [PrimitiveMesh, Transform3D, Color] or
## [PrimitiveMesh, Transform3D, Color, part id, pivot, tool, looks]. The part
## id and pivot (where the limb rotates around the X axis) are stored in UV/UV2
## so the unit shader can animate limbs without skeletons. `looks` is a bit mask
## of the Settler looks (0-7) that show the part; 0 shows it on every look.
## Building low-detail models (shadow stand-ins and far-zoom models): small
## parts are left out and round parts get fewer sides.
static var lite := false
## Build only this Settler look (0-7) plus the shared parts; -1 = every look.
static var only_look := -1


static var _lite_min := 0.07


## Builds a model in low detail, leaving out parts smaller than min_size
## (meters across).
static func lite_of(build: Callable, min_size: float = 0.07) -> ArrayMesh:
	lite = true
	_lite_min = min_size
	var m: ArrayMesh = build.call()
	lite = false
	return m


## Lowers a primitive's detail in place; false if it's too small to keep.
static func _simplify(pm: PrimitiveMesh, xf: Transform3D) -> bool:
	var bb := xf * pm.get_aabb()
	if maxf(bb.size.x, maxf(bb.size.y, bb.size.z)) < _lite_min:
		return false
	if pm is SphereMesh:
		var sm := pm as SphereMesh
		sm.radial_segments = maxi(4, sm.radial_segments / 2 + 1)
		sm.rings = 2
	elif pm is CylinderMesh:
		var cm := pm as CylinderMesh
		cm.radial_segments = maxi(3, cm.radial_segments / 2 + 1)
		cm.cap_bottom = false
	return true


static func combine(parts: Array) -> ArrayMesh:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var colors := PackedColorArray()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	for part: Array in parts:
		var pm: PrimitiveMesh = part[0]
		var xf: Transform3D = part[1]
		var col: Color = part[2]
		var pid: float = float(part[3]) if part.size() > 3 else 0.0
		var pivot: Vector3 = part[4] if part.size() > 4 else Vector3.ZERO
		# UV2.y packs: animation class + 10 x tool id + 100 if Golden Frontier model.
		var tool: int = int(part[5]) if part.size() > 5 else 0
		# Looks (bits 0-7) the part belongs to; 0 = every look.
		var looks: int = int(part[6]) if part.size() > 6 else 0
		if only_look >= 0 and looks != 0 and ((looks >> only_look) & 1) == 0:
			continue
		if lite and not _simplify(pm, xf):
			continue
		var packed := float(anim_class + 10 * tool + (100 if v2 else 0) + 1000 * looks)
		if grading and col.a > 0.99:
			col = ArtStyle.grade_palette(col)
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
			# Cone tips and sphere poles make zero-area triangles: they draw
			# nothing but still cost the GPU, so leave them out.
			if (pv[b] - pv[a]).cross(pv[c] - pv[a]).length_squared() < 1e-14:
				continue
			var n := (nb * (pn[a] + pn[b] + pn[c])).normalized()
			for k in [a, b, c]:
				verts.append(xf * pv[k])
				normals.append(n)
				colors.append(lin)
				uvs.append(Vector2(pid, pivot.y))
				uv2s.append(Vector2(pivot.z, packed))
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = verts
	out[Mesh.ARRAY_NORMAL] = normals
	out[Mesh.ARRAY_COLOR] = colors
	out[Mesh.ARRAY_TEX_UV] = uvs
	out[Mesh.ARRAY_TEX_UV2] = uv2s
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
const AETHER := Color(0.25, 0.95, 0.88, 0.5) ## alpha 0.5 = glows in the shaders


static func _legs(trousers: Color) -> Array:
	return [
		[box(Vector3(0.09, 0.22, 0.1)), at(Vector3(-0.07, 0.11, 0)), trousers, P_LEG_L, Vector3(0, 0.22, 0)],
		[box(Vector3(0.09, 0.22, 0.1)), at(Vector3(0.07, 0.11, 0)), trousers, P_LEG_R, Vector3(0, 0.22, 0)],
		[box(Vector3(0.1, 0.05, 0.14)), at(Vector3(-0.07, 0.025, 0.02)), DARK, P_LEG_L, Vector3(0, 0.22, 0)],
		[box(Vector3(0.1, 0.05, 0.14)), at(Vector3(0.07, 0.025, 0.02)), DARK, P_LEG_R, Vector3(0, 0.22, 0)],
	]


static func _torso(coat: Color, y: float = 0.0) -> Array:
	var hr: float = ArtStyle.val("head", 0.17)
	return [
		[cyl(0.14, 0.19, 0.36), at(Vector3(0, 0.4 + y, 0)), coat],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(-0.2, 0.45 + y, 0.02), Vector3(0, 0, -12)), coat, P_ARM_L, Vector3(0, 0.57 + y, 0.02)],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(0.2, 0.45 + y, 0.02), Vector3(0, 0, 12)), coat, P_ARM_R, Vector3(0, 0.57 + y, 0.02)],
		[ball(hr, 7, 4), at(Vector3(0, 0.74 + y, 0.02)), SKIN],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(-0.06, 0.77 + y, 0.01 + hr)), DARK],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(0.06, 0.77 + y, 0.01 + hr)), DARK],
		# Belt with a brass buckle, coat buttons and white cuffs.
		[cyl(0.175, 0.18, 0.05, 8), at(Vector3(0, 0.3 + y, 0)), Color("3a2a1c")],
		[box(Vector3(0.06, 0.05, 0.03)), at(Vector3(0, 0.3 + y, 0.18)), BRASS],
		[box(Vector3(0.03, 0.03, 0.02)), at(Vector3(0, 0.42 + y, 0.165)), BRASS],
		[box(Vector3(0.03, 0.03, 0.02)), at(Vector3(0, 0.5 + y, 0.155)), BRASS],
		[cyl(0.065, 0.065, 0.05, 5), at(Vector3(-0.235, 0.33 + y, 0.02), Vector3(0, 0, -12)), LINEN, P_ARM_L, Vector3(0, 0.57 + y, 0.02)],
		[cyl(0.065, 0.065, 0.05, 5), at(Vector3(0.235, 0.33 + y, 0.02), Vector3(0, 0, 12)), LINEN, P_ARM_R, Vector3(0, 0.57 + y, 0.02)],
	]


static func _tricorn(y: float = 0.0) -> Array:
	return [
		[cyl(0.1, 0.2, 0.1, 3), at(Vector3(0, 0.93 + y, -0.02), Vector3(0, 60, 0)), DARK],
		[cyl(0.09, 0.12, 0.06, 6), at(Vector3(0, 0.99 + y, -0.02)), DARK],
	]


static func _musket(y: float = 0.0) -> Array:
	return [
		[box(Vector3(0.05, 0.05, 0.62)), at(Vector3(0.21, 0.55 + y, 0.05), Vector3(-62, 0, 0)), WOOD, P_ARM_R, Vector3(0, 0.57 + y, 0.02)],
		[box(Vector3(0.025, 0.025, 0.2)), at(Vector3(0.21, 0.86 + y, -0.12), Vector3(-62, 0, 0)), STEEL, P_ARM_R, Vector3(0, 0.57 + y, 0.02)],
	]


static func villager() -> ArrayMesh:
	var parts := _legs(Color("8a7a5c")) + [
		[cyl(0.14, 0.19, 0.36), at(Vector3(0, 0.4, 0)), Color("d8ccb0")],
		[cyl(0.15, 0.17, 0.2), at(Vector3(0, 0.46, 0)), TEAM],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(-0.2, 0.45, 0.02), Vector3(0, 0, -12)), Color("d8ccb0"), P_ARM_L, Vector3(0, 0.57, 0.02)],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(0.2, 0.45, 0.02), Vector3(0, 0, 12)), Color("d8ccb0"), P_ARM_R, Vector3(0, 0.57, 0.02)],
		[ball(ArtStyle.val("head", 0.17), 7, 4), at(Vector3(0, 0.74, 0.02)), SKIN],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(-0.06, 0.77, 0.01 + ArtStyle.val("head", 0.17))), DARK],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(0.06, 0.77, 0.01 + ArtStyle.val("head", 0.17))), DARK],
		[cyl(0.24, 0.24, 0.03, 8), at(Vector3(0, 0.88, 0)), Color("b8955a")],
		[cyl(0.11, 0.13, 0.1, 8), at(Vector3(0, 0.94, 0)), Color("b8955a")],
		[box(Vector3(0.04, 0.4, 0.04)), at(Vector3(0.24, 0.42, 0.12), Vector3(20, 0, 0)), WOOD, P_ARM_R, Vector3(0, 0.57, 0.02)],
		[box(Vector3(0.03, 0.1, 0.12)), at(Vector3(0.24, 0.6, 0.2), Vector3(20, 0, 0)), STEEL, P_ARM_R, Vector3(0, 0.57, 0.02)],
		# Rope belt with a pouch, a rolled blanket on the back, a hat band.
		[cyl(0.18, 0.185, 0.04, 8), at(Vector3(0, 0.33, 0)), Color("8a6a44")],
		[box(Vector3(0.09, 0.1, 0.06)), at(Vector3(-0.14, 0.28, 0.1)), Color("7a5a3a")],
		[cyl(0.07, 0.07, 0.3, 6), at(Vector3(0, 0.6, -0.17), Vector3(0, 0, 90)), Color("a8743e")],
		[cyl(0.115, 0.135, 0.03, 8), at(Vector3(0, 0.9, 0)), Color("7a4a26")],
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
		[box(Vector3(0.045, 0.045, 0.5)), at(Vector3(0.2, 0.55, 0.12), Vector3(-30, 0, 0)), WOOD, P_ARM_R, Vector3(0, 0.57, 0.02)],
		[box(Vector3(0.025, 0.025, 0.16)), at(Vector3(0.2, 0.68, -0.1), Vector3(-30, 0, 0)), STEEL, P_ARM_R, Vector3(0, 0.57, 0.02)],
	])


static func pikeguard() -> ArrayMesh:
	return combine(_legs(LINEN) + _torso(TEAM) + [
		[cyl(0.17, 0.2, 0.22), at(Vector3(0, 0.46, 0.01)), STEEL],
		[ball(0.19, 7, 3), at(Vector3(0, 0.88, 0), Vector3.ZERO, Vector3(1, 0.6, 1)), STEEL],
		[cyl(0.27, 0.27, 0.03, 10), at(Vector3(0, 0.86, 0)), STEEL],
		[cyl(0.0, 0.03, 0.12, 4), at(Vector3(0, 1.02, 0)), STEEL],
		[box(Vector3(0.035, 1.9, 0.035)), at(Vector3(0.24, 0.9, 0.08)), WOOD, P_ARM_R, Vector3(0, 0.57, 0.02)],
		[cyl(0.0, 0.05, 0.2, 4), at(Vector3(0.24, 1.94, 0.08)), STEEL, P_ARM_R, Vector3(0, 0.57, 0.02)],
	])


static func _horse(coat: Color, y0: float = 0.0) -> Array:
	var legs := []
	for lx in [-0.15, 0.15]:
		for lz in [-0.32, 0.32]:
			var grp := P_HOOF_A if (lx < 0.0) == (lz > 0.0) else P_HOOF_B
			var hip := Vector3(0, 0.42 + y0, lz)
			legs.append([box(Vector3(0.09, 0.42, 0.09)), at(Vector3(lx, 0.21 + y0, lz)), coat, grp, hip])
			legs.append([box(Vector3(0.1, 0.06, 0.11)), at(Vector3(lx, 0.03 + y0, lz + 0.01)), DARK, grp, hip])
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
		[box(Vector3(0.03, 0.03, 0.7)), at(Vector3(0.26, y + 0.35, 0.25), Vector3(-25, 0, 0)), STEEL, P_ARM_R, Vector3(0, y + 0.42, 0.02)],
	])


static func dragoon() -> ArrayMesh:
	var y := 0.78
	return combine(_horse(HORSE_DARK) + _rider(y) + _tricorn(y - 0.15) + _musket(y - 0.15))


static func _gun(barrel_len: float, wheel: float, barrel_col: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(0.36, 0.14, 0.9)), at(Vector3(0, wheel, -0.15), Vector3(-8, 0, 0)), WOOD],
		[box(Vector3(0.4, 0.06, 0.5)), at(Vector3(0, wheel + 0.08, 0.05)), TEAM],
		[cyl(wheel, wheel, 0.06, 10), at(Vector3(-0.26, wheel, 0.05), Vector3(0, 0, 90)), Color("5a3a22"), P_WHEEL, Vector3(0, wheel, 0.05)],
		[cyl(wheel, wheel, 0.06, 10), at(Vector3(0.26, wheel, 0.05), Vector3(0, 0, 90)), Color("5a3a22"), P_WHEEL, Vector3(0, wheel, 0.05)],
		[box(Vector3(0.02, wheel * 1.8, 0.03)), at(Vector3(-0.3, wheel, 0.05)), Color("3a2516"), P_WHEEL, Vector3(0, wheel, 0.05)],
		[box(Vector3(0.02, wheel * 1.8, 0.03)), at(Vector3(0.3, wheel, 0.05)), Color("3a2516"), P_WHEEL, Vector3(0, wheel, 0.05)],
		[cyl(0.06, 0.06, 0.62, 6), at(Vector3(0, wheel, 0.05), Vector3(0, 0, 90)), DARK],
		[cyl(0.07, 0.1, barrel_len, 8), at(Vector3(0, wheel + 0.2, 0.2 + barrel_len * 0.25), Vector3(84, 0, 0)), barrel_col, P_BARREL, Vector3.ZERO],
		[cyl(0.09, 0.09, 0.06, 8), at(Vector3(0, wheel + 0.23, 0.2 + barrel_len * 0.73), Vector3(84, 0, 0)), barrel_col.darkened(0.2), P_BARREL, Vector3.ZERO],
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
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(-0.21, 0.45, 0.02), Vector3(0, 0, -12)), coat, P_ARM_L, Vector3(0, 0.57, 0.02)],
		[cyl(0.06, 0.06, 0.26, 5), at(Vector3(0.21, 0.45, 0.02), Vector3(0, 0, 12)), coat, P_ARM_R, Vector3(0, 0.57, 0.02)],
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
		[box(Vector3(0.035, 0.035, 1.6)), at(Vector3(0.26, y + 0.45, 0.4), Vector3(-8, 0, 0)), WOOD, P_ARM_R, Vector3(0, y + 0.42, 0.02)],
		[cyl(0.0, 0.05, 0.22, 4), at(Vector3(0.26, y + 0.58, 1.22), Vector3(82, 0, 0)), STEEL, P_ARM_R, Vector3(0, y + 0.42, 0.02)],
		[box(Vector3(0.12, 0.08, 0.02)), at(Vector3(0.26, y + 0.55, 1.0)), TEAM, P_ARM_R, Vector3(0, y + 0.42, 0.02)],
	]
	return combine(parts)


static func ironbeard() -> ArrayMesh:
	var iron := Color("6c727a")
	return combine([
		[box(Vector3(0.11, 0.16, 0.12)), at(Vector3(-0.08, 0.08, 0)), Color("5a4632"), P_LEG_L, Vector3(0, 0.16, 0)],
		[box(Vector3(0.11, 0.16, 0.12)), at(Vector3(0.08, 0.08, 0)), Color("5a4632"), P_LEG_R, Vector3(0, 0.16, 0)],
		[cyl(0.2, 0.24, 0.38), at(Vector3(0, 0.34, 0)), TEAM],
		[cyl(0.21, 0.23, 0.08), at(Vector3(0, 0.3, 0)), Color("4a3a2a")],
		[cyl(0.07, 0.07, 0.24, 5), at(Vector3(-0.25, 0.38, 0.02), Vector3(0, 0, -14)), TEAM, P_ARM_L, Vector3(0, 0.49, 0.02)],
		[cyl(0.07, 0.07, 0.24, 5), at(Vector3(0.25, 0.38, 0.02), Vector3(0, 0, 14)), TEAM, P_ARM_R, Vector3(0, 0.49, 0.02)],
		[ball(0.18, 7, 4), at(Vector3(0, 0.66, 0.02)), SKIN],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(-0.06, 0.7, 0.18)), DARK],
		[box(Vector3(0.05, 0.05, 0.03)), at(Vector3(0.06, 0.7, 0.18)), DARK],
		[box(Vector3(0.26, 0.26, 0.14)), at(Vector3(0, 0.5, 0.14), Vector3(-10, 0, 0)), Color("d8d2c4")],
		[ball(0.2, 7, 3), at(Vector3(0, 0.78, 0), Vector3.ZERO, Vector3(1, 0.7, 1)), iron],
		[cyl(0.0, 0.04, 0.12, 4), at(Vector3(0, 0.95, 0)), iron],
		[cyl(0.04, 0.07, 0.6, 6), at(Vector3(0.26, 0.48, 0.12), Vector3(-70, 0, 0)), Color("7a6a5a"), P_ARM_R, Vector3(0, 0.49, 0.02)],
	])


static func _quad_beast(body: Color, length: float, height: float, girth: float) -> Array:
	var parts: Array = []
	var lh := height * 0.45
	for lx in [-girth * 0.35, girth * 0.35]:
		for lz in [-length * 0.32, length * 0.32]:
			var grp := P_HOOF_A if (lx < 0.0) == (lz > 0.0) else P_HOOF_B
			parts.append([box(Vector3(girth * 0.22, lh, girth * 0.22)), at(Vector3(lx, lh * 0.5, lz)), body.darkened(0.2), grp, Vector3(0, lh, lz)])
	parts.append([box(Vector3(girth, height * 0.5, length)), at(Vector3(0, lh + height * 0.22, 0)), body])
	return parts


static func wolf() -> ArrayMesh:
	return BeastKit.wolf()


static func bear() -> ArrayMesh:
	return BeastKit.bear()


static func bandit() -> ArrayMesh:
	var red := Color("a32b2b")
	return combine(_legs(Color("4a3a2a")) + _torso(Color("3a3330")) + [
		[box(Vector3(0.3, 0.07, 0.3)), at(Vector3(0, 0.66, 0.06)), red],
		[cyl(0.2, 0.2, 0.03, 8), at(Vector3(0, 0.88, 0)), Color("2d2a33")],
		[cyl(0.12, 0.14, 0.14, 8), at(Vector3(0, 0.95, 0)), Color("2d2a33")],
	] + _musket())


# --- Kossar Hosts ----------------------------------------------------------------

const FUR := Color("4a3626")
const FELT := Color("e8dcc2")


static func _papakha(y: float = 0.0, h: float = 0.2) -> Array:
	return [[cyl(0.15, 0.13, h, 8), at(Vector3(0, 0.9 + y + h * 0.5 - 0.06, 0)), FUR]]


static func _bow(y: float = 0.0) -> Array:
	var pv := Vector3(0, 0.57 + y, 0.02)
	return [
		[box(Vector3(0.03, 0.34, 0.03)), at(Vector3(0.24, 0.62 + y, 0.2), Vector3(18, 0, 0)), WOOD, P_ARM_R, pv],
		[box(Vector3(0.03, 0.34, 0.03)), at(Vector3(0.24, 0.32 + y, 0.2), Vector3(-18, 0, 0)), WOOD, P_ARM_R, pv],
		[box(Vector3(0.008, 0.62, 0.008)), at(Vector3(0.24, 0.47 + y, 0.13)), Color("e8e2d0"), P_ARM_R, pv],
	]


static func herder() -> ArrayMesh:
	return combine(_legs(Color("6b5a44")) + _torso(Color("b89a72")) + [
		[cyl(0.16, 0.2, 0.16), at(Vector3(0, 0.36, 0)), TEAM],
		[box(Vector3(0.035, 1.0, 0.035)), at(Vector3(0.25, 0.5, 0.1)), WOOD, P_ARM_R, Vector3(0, 0.57, 0.02)],
		[box(Vector3(0.12, 0.035, 0.035)), at(Vector3(0.3, 1.0, 0.1)), WOOD, P_ARM_R, Vector3(0, 0.57, 0.02)],
	] + _papakha(0.0, 0.16))


static func steppe_musketeer() -> ArrayMesh:
	return combine(_legs(Color("3a3330")) + [
		[cyl(0.15, 0.23, 0.52), at(Vector3(0, 0.36, 0)), TEAM],
		[box(Vector3(0.32, 0.06, 0.3)), at(Vector3(0, 0.46, 0.02)), Color("c9973f")],
	] + _torso(TEAM) + _papakha(0.0, 0.26) + _musket())


static func steppe_archer() -> ArrayMesh:
	return combine(_legs(Color("6b5a44")) + _torso(TEAM) + [
		[box(Vector3(0.12, 0.4, 0.12)), at(Vector3(-0.08, 0.5, -0.17), Vector3(0, 0, 15)), Color("7a4a26")],
		[cyl(0.0, 0.16, 0.24, 6), at(Vector3(0, 1.0, 0)), FUR],
	] + _bow())


static func saber_rider() -> ArrayMesh:
	var y := 0.78
	return combine(_horse(Color("a8784a")) + _rider(y) + _papakha(y - 0.15, 0.22) + [
		[box(Vector3(0.03, 0.03, 0.62)), at(Vector3(0.26, y + 0.5, 0.22), Vector3(-40, 0, 0)), STEEL, P_ARM_R, Vector3(0, y + 0.42, 0.02)],
		[box(Vector3(0.4, 0.04, 0.3)), at(Vector3(0, y - 0.02, -0.25)), Color("b23a3a")],
	])


static func horse_archer() -> ArrayMesh:
	var y := 0.78
	return combine(_horse(Color("d9c4a0")) + _rider(y) + [
		[cyl(0.0, 0.16, 0.26, 6), at(Vector3(0, y + 0.86, 0)), FUR],
	] + _bow(y - 0.15))


static func ironhorn() -> ArrayMesh:
	var y := 0.8
	return combine(_horse(HORSE_DARK) + [
		[box(Vector3(0.42, 0.3, 0.5)), at(Vector3(0, 0.6, 0.15)), STEEL],
		[box(Vector3(0.2, 0.2, 0.2)), at(Vector3(0, 0.98, 0.6), Vector3(20, 0, 0)), STEEL],
	] + _rider(y) + [
		[cyl(0.18, 0.22, 0.26), at(Vector3(0, y + 0.3, 0.01)), STEEL],
		[ball(0.19, 7, 3), at(Vector3(0, y + 0.73, 0), Vector3.ZERO, Vector3(1, 0.85, 1)), STEEL],
		[cyl(0.0, 0.05, 0.28, 5), at(Vector3(-0.17, y + 0.86, 0), Vector3(0, 0, 40)), Color("e8dcc2")],
		[cyl(0.0, 0.05, 0.28, 5), at(Vector3(0.17, y + 0.86, 0), Vector3(0, 0, -40)), Color("e8dcc2")],
		[box(Vector3(0.04, 0.04, 1.5)), at(Vector3(0.27, y + 0.45, 0.4), Vector3(-6, 0, 0)), WOOD, P_ARM_R, Vector3(0, y + 0.42, 0.02)],
		[cyl(0.0, 0.05, 0.22, 4), at(Vector3(0.27, y + 0.53, 1.17), Vector3(84, 0, 0)), STEEL, P_ARM_R, Vector3(0, y + 0.42, 0.02)],
	])


static func ox_gun() -> ArrayMesh:
	var parts: Array = []
	var ox := Color("6b4a32")
	# The ox walks in front of a small cannon.
	for lx in [-0.16, 0.16]:
		for lz in [0.5, 1.1]:
			var grp := P_HOOF_A if (lx < 0.0) == (lz > 0.8) else P_HOOF_B
			parts.append([box(Vector3(0.1, 0.36, 0.1)), at(Vector3(lx, 0.18, lz)), ox.darkened(0.2), grp, Vector3(0, 0.36, lz)])
	parts += [
		[box(Vector3(0.44, 0.38, 0.8)), at(Vector3(0, 0.52, 0.8)), ox],
		[box(Vector3(0.24, 0.24, 0.26)), at(Vector3(0, 0.6, 1.3)), ox],
		[cyl(0.0, 0.04, 0.26, 5), at(Vector3(-0.18, 0.74, 1.3), Vector3(0, 0, 60)), Color("e8dcc2")],
		[cyl(0.0, 0.04, 0.26, 5), at(Vector3(0.18, 0.74, 1.3), Vector3(0, 0, -60)), Color("e8dcc2")],
		[box(Vector3(0.5, 0.06, 0.06)), at(Vector3(0, 0.7, 1.15)), WOOD],
		[box(Vector3(0.05, 0.05, 0.9)), at(Vector3(0, 0.35, 0.15)), WOOD],
		[box(Vector3(0.36, 0.12, 0.6)), at(Vector3(0, 0.26, -0.45)), WOOD],
		[box(Vector3(0.38, 0.05, 0.36)), at(Vector3(0, 0.34, -0.4)), TEAM],
		[cyl(0.24, 0.24, 0.05, 10), at(Vector3(-0.24, 0.24, -0.4), Vector3(0, 0, 90)), Color("5a3a22"), P_WHEEL, Vector3(0, 0.24, -0.4)],
		[cyl(0.24, 0.24, 0.05, 10), at(Vector3(0.24, 0.24, -0.4), Vector3(0, 0, 90)), Color("5a3a22"), P_WHEEL, Vector3(0, 0.24, -0.4)],
		[cyl(0.06, 0.09, 0.7, 8), at(Vector3(0, 0.46, -0.7), Vector3(-84, 0, 0)), Color("8a6a3a"), P_BARREL, Vector3.ZERO],
	]
	return combine(parts)


# --- Aether-age units -----------------------------------------------------------

static func _aether_pack(y: float = 0.0) -> Array:
	return [
		[box(Vector3(0.26, 0.3, 0.12)), at(Vector3(0, 0.5 + y, -0.2)), Color("5a5f68")],
		[cyl(0.05, 0.05, 0.26, 6), at(Vector3(-0.07, 0.52 + y, -0.27)), AETHER],
		[cyl(0.05, 0.05, 0.26, 6), at(Vector3(0.07, 0.52 + y, -0.27)), AETHER],
	]


static func aether_battery() -> ArrayMesh:
	var wheel := 0.27
	var parts: Array = [
		[box(Vector3(0.4, 0.14, 0.8)), at(Vector3(0, wheel, -0.1)), Color("4a4f57")],
		[box(Vector3(0.42, 0.06, 0.46)), at(Vector3(0, wheel + 0.09, 0.0)), TEAM],
		[cyl(wheel, wheel, 0.06, 10), at(Vector3(-0.27, wheel, 0.0), Vector3(0, 0, 90)), Color("3a3f47"), P_WHEEL, Vector3(0, wheel, 0.0)],
		[cyl(wheel, wheel, 0.06, 10), at(Vector3(0.27, wheel, 0.0), Vector3(0, 0, 90)), Color("3a3f47"), P_WHEEL, Vector3(0, wheel, 0.0)],
		[box(Vector3(0.02, wheel * 1.8, 0.03)), at(Vector3(-0.31, wheel, 0.0)), BRASS, P_WHEEL, Vector3(0, wheel, 0.0)],
		[box(Vector3(0.02, wheel * 1.8, 0.03)), at(Vector3(0.31, wheel, 0.0)), BRASS, P_WHEEL, Vector3(0, wheel, 0.0)],
		# Coil-wrapped barrel ending in a crystal emitter.
		[cyl(0.08, 0.11, 0.9, 8), at(Vector3(0, wheel + 0.22, 0.35), Vector3(82, 0, 0)), Color("6a7078"), P_BARREL, Vector3.ZERO],
		[ball(0.13, 7, 4), at(Vector3(0, wheel + 0.18, -0.05)), AETHER],
		[ball(0.08, 6, 3), at(Vector3(0, wheel + 0.28, 0.82)), AETHER, P_BARREL, Vector3.ZERO],
	]
	for k in 3:
		parts.append([cyl(0.12, 0.12, 0.05, 8), at(Vector3(0, wheel + 0.21, 0.15 + k * 0.2), Vector3(82, 0, 0)), BRASS, P_BARREL, Vector3.ZERO])
	return combine(parts)


static func thunder_wagon() -> ArrayMesh:
	var parts: Array = []
	var ox := Color("6b4a32")
	for lx in [-0.16, 0.16]:
		for lz in [0.65, 1.2]:
			var grp := P_HOOF_A if (lx < 0.0) == (lz > 0.9) else P_HOOF_B
			parts.append([box(Vector3(0.1, 0.36, 0.1)), at(Vector3(lx, 0.18, lz)), ox.darkened(0.2), grp, Vector3(0, 0.36, lz)])
	parts += [
		[box(Vector3(0.44, 0.38, 0.75)), at(Vector3(0, 0.52, 0.92)), ox],
		[box(Vector3(0.24, 0.24, 0.26)), at(Vector3(0, 0.6, 1.4)), ox],
		[box(Vector3(0.05, 0.05, 0.7)), at(Vector3(0, 0.38, 0.35)), WOOD],
		# Wagon bed with a lightning mast.
		[box(Vector3(0.6, 0.3, 0.9)), at(Vector3(0, 0.42, -0.35)), WOOD],
		[box(Vector3(0.62, 0.06, 0.92)), at(Vector3(0, 0.58, -0.35)), TEAM],
		[cyl(0.05, 0.07, 0.8, 6), at(Vector3(0, 1.0, -0.4)), BRASS],
		[ball(0.16, 8, 4), at(Vector3(0, 1.45, -0.4)), AETHER],
		[cyl(0.2, 0.2, 0.04, 10), at(Vector3(0, 1.15, -0.4)), BRASS],
		[cyl(0.14, 0.14, 0.04, 10), at(Vector3(0, 1.28, -0.4)), BRASS],
		[box(Vector3(0.18, 0.16, 0.18)), at(Vector3(-0.15, 0.66, -0.6)), AETHER],
	]
	for wz in [-0.05, -0.65]:
		for wx in [-0.33, 0.33]:
			parts.append([cyl(0.2, 0.2, 0.05, 10), at(Vector3(wx, 0.2, wz), Vector3(0, 0, 90)), Color("5a3a22"), P_WHEEL, Vector3(0, 0.2, wz)])
	return combine(parts)


static func iron_legion() -> ArrayMesh:
	var plate := Color("8a929c")
	return combine(_legs(Color("4a4f57")) + _torso(TEAM) + _aether_pack() + [
		[cyl(0.17, 0.21, 0.26), at(Vector3(0, 0.44, 0.01)), plate],
		[box(Vector3(0.14, 0.08, 0.14)), at(Vector3(-0.2, 0.6, 0.0)), plate],
		[box(Vector3(0.14, 0.08, 0.14)), at(Vector3(0.2, 0.6, 0.0)), plate],
		[ball(0.19, 7, 3), at(Vector3(0, 0.82, 0), Vector3.ZERO, Vector3(1, 0.85, 1)), plate],
		[box(Vector3(0.26, 0.04, 0.04)), at(Vector3(0, 0.77, 0.17)), AETHER],
		[box(Vector3(0.06, 0.06, 0.7)), at(Vector3(0.21, 0.55, 0.05), Vector3(-62, 0, 0)), Color("4a4f57"), P_ARM_R, Vector3(0, 0.57, 0.02)],
		[cyl(0.04, 0.04, 0.12, 6), at(Vector3(0.21, 0.88, -0.12), Vector3(-62, 0, 0)), AETHER, P_ARM_R, Vector3(0, 0.57, 0.02)],
	])


static func storm_rider() -> ArrayMesh:
	var y := 0.78
	return combine(_horse(Color("3d3a40")) + _rider(y) + _aether_pack(y - 0.15) + [
		[box(Vector3(0.38, 0.08, 0.5)), at(Vector3(0, 0.95, 0.1)), STEEL],
		[ball(0.19, 7, 3), at(Vector3(0, y + 0.73, 0), Vector3.ZERO, Vector3(1, 0.8, 1)), STEEL],
		[box(Vector3(0.05, 0.12, 0.34)), at(Vector3(0, y + 0.86, -0.04)), AETHER],
		[box(Vector3(0.04, 0.04, 1.0)), at(Vector3(0.26, y + 0.38, 0.32), Vector3(-15, 0, 0)), Color("4a4f57"), P_ARM_R, Vector3(0, y + 0.42, 0.02)],
		[ball(0.07, 6, 3), at(Vector3(0.26, y + 0.5, 0.8)), AETHER, P_ARM_R, Vector3(0, y + 0.42, 0.02)],
	])


static func unit_mesh(type: int) -> ArrayMesh:
	anim_class = int(ANIM_CLASS.get(type, 0))
	# Golden Frontier cavalry ride the rigged horse.
	if v2 and (anim_class == 2 or anim_class == 3):
		anim_class += 5
	var m := _unit_mesh(type)
	anim_class = 0
	return m


static func _unit_mesh(type: int) -> ArrayMesh:
	if v2:
		var m2 := MeshKit2.unit_mesh(type)
		if m2 != null:
			return m2
	match type:
		Defs.U_GLOWSTAG:
			return BeastKit.glowstag()
		Defs.U_CRYSTALBACK:
			return BeastKit.crystalback()
		Defs.U_AETHER_BATTERY:
			return aether_battery()
		Defs.U_THUNDER_WAGON:
			return thunder_wagon()
		Defs.U_IRON_LEGION:
			return iron_legion()
		Defs.U_STORM_RIDER:
			return storm_rider()
		Defs.U_K_HERDER:
			return herder()
		Defs.U_K_MUSKET:
			return steppe_musketeer()
		Defs.U_K_BOWMAN:
			return steppe_archer()
		Defs.U_K_SABER:
			return saber_rider()
		Defs.U_K_HORSE_ARCHER:
			return horse_archer()
		Defs.U_K_IRONHORN:
			return ironhorn()
		Defs.U_K_OX_GUN:
			return ox_gun()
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
	if variant == 2:
		return combine([
			[cyl(0.07, 0.1, 0.4, 5), at(Vector3(0, 0.2, 0)), trunk],
			[cyl(0.0, 0.55, 0.7, 6), at(Vector3(0, 0.7, 0)), Color("2f5f45")],
			[cyl(0.0, 0.5, 0.18, 6), at(Vector3(0, 0.82, 0)), Color("eef4f7")],
			[cyl(0.0, 0.42, 0.6, 6), at(Vector3(0, 1.05, 0), Vector3(0, 30, 0)), Color("3a6e50")],
			[cyl(0.0, 0.36, 0.16, 6), at(Vector3(0, 1.16, 0), Vector3(0, 30, 0)), Color("eef4f7")],
			[cyl(0.0, 0.28, 0.45, 6), at(Vector3(0, 1.35, 0)), Color("f4f8fa")],
		])
	if variant == 4:
		# Birch: pale trunk with dark marks, airy light-green crown.
		var bark := Color("ece6da")
		return combine([
			[cyl(0.05, 0.07, 0.9, 5), at(Vector3(0, 0.45, 0)), bark],
			[box(Vector3(0.11, 0.03, 0.11)), at(Vector3(0, 0.3, 0)), Color("3a3530")],
			[box(Vector3(0.1, 0.03, 0.1)), at(Vector3(0, 0.55, 0), Vector3(0, 40, 0)), Color("3a3530")],
			[ball(0.34, 7, 4), at(Vector3(0, 1.05, 0), Vector3.ZERO, Vector3(1, 1.25, 1)), Color("8cc152")],
			[ball(0.24, 6, 3), at(Vector3(0.2, 0.85, 0.1)), Color("a2d066")],
			[ball(0.2, 6, 3), at(Vector3(-0.18, 0.9, -0.1)), Color("7bb04a")],
		])
	if variant == 5:
		# Tall, narrow fir.
		return combine([
			[cyl(0.06, 0.09, 0.4, 5), at(Vector3(0, 0.2, 0)), trunk],
			[cyl(0.0, 0.45, 0.6, 7), at(Vector3(0, 0.65, 0)), Color("2f6a3c")],
			[cyl(0.0, 0.38, 0.55, 7), at(Vector3(0, 0.95, 0), Vector3(0, 25, 0)), Color("387a44")],
			[cyl(0.0, 0.3, 0.5, 7), at(Vector3(0, 1.25, 0)), Color("41874c")],
			[cyl(0.0, 0.2, 0.45, 7), at(Vector3(0, 1.55, 0), Vector3(0, 25, 0)), Color("4c9656")],
		])
	if variant == 6:
		# Bare winter tree with snow on its branches.
		var parts: Array = [[cyl(0.06, 0.09, 0.9, 5), at(Vector3(0, 0.45, 0)), Color("5a4434")]]
		for k in 5:
			var a := k * 72.0
			var d := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
			parts.append([box(Vector3(0.04, 0.45, 0.04)), at(d * 0.14 + Vector3(0, 0.85 + (k % 2) * 0.15, 0), Vector3(d.z * 40, 0, -d.x * 40)), Color("5a4434")])
			parts.append([ball(0.07, 5, 2), at(d * 0.28 + Vector3(0, 1.05 + (k % 2) * 0.15, 0)), Color("f4f8fa")])
		parts.append([ball(0.12, 6, 3), at(Vector3(0, 0.95, 0)), Color("f4f8fa")])
		return combine(parts)
	if variant == 3:
		return combine([
			[cyl(0.07, 0.1, 0.5, 5), at(Vector3(0, 0.25, 0)), trunk],
			[ball(0.5, 7, 4), at(Vector3(0, 0.85, 0), Vector3.ZERO, Vector3(1.15, 0.7, 1.15)), Color("8a9a48")],
			[ball(0.3, 6, 3), at(Vector3(0.22, 1.08, 0.1)), Color("a6b058")],
		])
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
			return BeastKit.elk()
		Defs.N_TURKEY:
			return BeastKit.turkey()
		Defs.N_BISON:
			return BeastKit.bison()
		Defs.N_MOOSE:
			return BeastKit.moose()
		Defs.N_CARIBOU:
			return BeastKit.caribou()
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
		# Porch with columns and steps.
		[box(Vector3(1.3, 0.08, 0.6)), at(Vector3(0, 1.3, 1.55)), TIMBER],
		[cyl(0.05, 0.05, 1.0, 6), at(Vector3(-0.55, 0.8, 1.75)), WALL],
		[cyl(0.05, 0.05, 1.0, 6), at(Vector3(0.55, 0.8, 1.75)), WALL],
		[box(Vector3(1.4, 0.06, 0.66)), at(Vector3(0, 1.36, 1.55), Vector3(-10, 0, 0)), team],
		[box(Vector3(1.0, 0.1, 0.25)), at(Vector3(0, 0.35, 1.6)), STONE],
		[box(Vector3(0.9, 0.1, 0.25)), at(Vector3(0, 0.45, 1.45)), STONE],
		# Window frames, shutters and corner posts.
		[box(Vector3(0.6, 0.06, 0.1)), at(Vector3(-0.9, 0.88, 1.33)), TIMBER],
		[box(Vector3(0.6, 0.06, 0.1)), at(Vector3(0.9, 0.88, 1.33)), TIMBER],
		[box(Vector3(0.12, 0.42, 0.06)), at(Vector3(-1.22, 1.1, 1.33)), team],
		[box(Vector3(0.12, 0.42, 0.06)), at(Vector3(1.22, 1.1, 1.33)), team],
		[box(Vector3(0.12, 1.4, 0.12)), at(Vector3(-1.5, 1.0, 1.3)), TIMBER],
		[box(Vector3(0.12, 1.4, 0.12)), at(Vector3(1.5, 1.0, 1.3)), TIMBER],
		[box(Vector3(0.12, 1.4, 0.12)), at(Vector3(-1.5, 1.0, -1.3)), TIMBER],
		[box(Vector3(0.12, 1.4, 0.12)), at(Vector3(1.5, 1.0, -1.3)), TIMBER],
		# Bell cupola on the ridge.
		[box(Vector3(0.5, 0.45, 0.5)), at(Vector3(-0.6, 3.15, 0)), WALL],
		[cyl(0.0, 0.45, 0.4, 4), at(Vector3(-0.6, 3.58, 0), Vector3(0, 45, 0)), team],
		[cyl(0.1, 0.14, 0.18, 8), at(Vector3(-0.6, 3.1, 0.26)), BRASS],
		[cyl(0.02, 0.02, 0.35, 4), at(Vector3(-0.6, 3.95, 0)), BRASS],
		# Barrels and a crate by the door.
		[cyl(0.16, 0.18, 0.38, 8), at(Vector3(1.0, 0.49, 1.6)), WOOD],
		[cyl(0.16, 0.18, 0.38, 8), at(Vector3(1.32, 0.49, 1.45)), WOOD],
		[box(Vector3(0.34, 0.3, 0.34)), at(Vector3(-1.1, 0.45, 1.6), Vector3(0, 20, 0)), Color("a8743e")],
	])


static func house(team: Color) -> ArrayMesh:
	return combine([
		[box(Vector3(1.6, 0.12, 1.6)), at(Vector3(0, 0.06, 0)), STONE],
		[box(Vector3(1.3, 0.8, 1.1)), at(Vector3(0, 0.52, 0)), WALL],
		[box(Vector3(0.3, 0.5, 0.06)), at(Vector3(0, 0.37, 0.56)), TIMBER],
		[box(Vector3(0.26, 0.22, 0.05)), at(Vector3(0.4, 0.6, 0.56)), GLASS],
		[box(Vector3(0.18, 0.5, 0.18)), at(Vector3(0.4, 1.3, -0.25)), STONE],
		# Door frame, shutters, a flower box and a little fence.
		[box(Vector3(0.4, 0.06, 0.08)), at(Vector3(0, 0.64, 0.57)), TIMBER],
		[box(Vector3(0.08, 0.24, 0.05)), at(Vector3(0.24, 0.6, 0.57)), team],
		[box(Vector3(0.08, 0.24, 0.05)), at(Vector3(0.56, 0.6, 0.57)), team],
		[box(Vector3(0.32, 0.07, 0.1)), at(Vector3(0.4, 0.46, 0.6)), Color("8a5a2b")],
		[ball(0.04, 5, 2), at(Vector3(0.32, 0.52, 0.62)), Color("e8505a")],
		[ball(0.04, 5, 2), at(Vector3(0.42, 0.52, 0.62)), Color("f2d24e")],
		[ball(0.04, 5, 2), at(Vector3(0.5, 0.52, 0.62)), Color("e8505a")],
		[box(Vector3(0.1, 0.8, 0.1)), at(Vector3(-0.62, 0.52, 0.52)), TIMBER],
		[box(Vector3(0.1, 0.8, 0.1)), at(Vector3(0.62, 0.52, 0.52)), TIMBER],
		[box(Vector3(0.7, 0.05, 0.04)), at(Vector3(-0.4, 0.3, 0.76)), Color("c9a46a")],
		[box(Vector3(0.7, 0.05, 0.04)), at(Vector3(-0.4, 0.18, 0.76)), Color("c9a46a")],
		[box(Vector3(0.05, 0.36, 0.05)), at(Vector3(-0.72, 0.18, 0.76)), Color("8a6a44")],
		[box(Vector3(0.05, 0.36, 0.05)), at(Vector3(-0.08, 0.18, 0.76)), Color("8a6a44")],
		[box(Vector3(0.2, 0.1, 0.2)), at(Vector3(0.58, 0.17, -0.7)), Color("a8743e")],
		[box(Vector3(0.5, 0.18, 0.12)), at(Vector3(-0.4, 0.15, -0.68)), Color("b88a52")],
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
		# Practice target, drum and windows.
		[cyl(0.28, 0.28, 0.06, 12), at(Vector3(0.4, 0.55, 1.15), Vector3(80, 0, 0)), Color("e9e1cc")],
		[cyl(0.18, 0.18, 0.07, 12), at(Vector3(0.4, 0.55, 1.15), Vector3(80, 0, 0)), Color("c0392b")],
		[cyl(0.07, 0.07, 0.08, 8), at(Vector3(0.4, 0.55, 1.15), Vector3(80, 0, 0)), Color("e9e1cc")],
		[box(Vector3(0.05, 0.55, 0.05)), at(Vector3(0.4, 0.27, 1.12)), TIMBER],
		[cyl(0.14, 0.14, 0.18, 8), at(Vector3(-1.1, 0.24, 1.05)), team],
		[box(Vector3(0.36, 0.3, 0.06)), at(Vector3(-0.8, 0.8, 0.51)), GLASS],
		[box(Vector3(0.36, 0.3, 0.06)), at(Vector3(0.8, 0.8, 0.51)), GLASS],
		[box(Vector3(0.44, 0.06, 0.08)), at(Vector3(-0.8, 0.62, 0.52)), TIMBER],
		[box(Vector3(0.44, 0.06, 0.08)), at(Vector3(0.8, 0.62, 0.52)), TIMBER],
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
	if v2:
		return MeshKit2.lodge(team, tribe)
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
	if v2:
		return MeshKit2.village(tribe)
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


static func socket_marker(rail: bool, well: bool = false) -> ArrayMesh:
	var c := Color("f2c14e") if rail else (Color("6fe8dc") if well else Color("e8dcc2"))
	var parts: Array = []
	if well:
		# A crystal-rimmed spring bubbling up out of the ground.
		parts.append([cyl(0.55, 0.6, 0.12, 8), at(Vector3(0, 0.06, 0)), STONE])
		parts.append([cyl(0.42, 0.42, 0.04, 8), at(Vector3(0, 0.13, 0)), AETHER])
		for k in 5:
			var a := TAU * k / 5.0
			parts.append([cyl(0.0, 0.1, 0.35 + (k % 2) * 0.15, 5), at(Vector3(cos(a) * 0.6, 0.18, sin(a) * 0.6), Vector3(cos(a) * 15, 0, -sin(a) * 15)), AETHER])
	for k in 4:
		var a := k * 90.0
		var d := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
		parts.append([box(Vector3(1.6, 0.04, 0.12)), Transform3D(Basis(Vector3.UP, deg_to_rad(a)), d * 0.85 + Vector3(0, 0.03, 0)), c])
	parts.append([box(Vector3(0.08, 0.7, 0.08)), at(Vector3(0.8, 0.35, 0.8)), TIMBER])
	parts.append([box(Vector3(0.35, 0.22, 0.03)), at(Vector3(0.62, 0.62, 0.8)), c])
	return combine(parts)


## A felt yurt: round walls, conical roof, a team-colored band and crown.
static func _yurt(r: float, h: float, pos: Vector3, team: Color) -> Array:
	return [
		[cyl(r, r, h, 12), at(pos + Vector3(0, h * 0.5, 0)), FELT],
		[cyl(r * 1.01, r * 1.01, h * 0.16, 12), at(pos + Vector3(0, h * 0.62, 0)), team],
		[cyl(0.0, r * 1.12, r * 0.75, 12), at(pos + Vector3(0, h + r * 0.37, 0)), Color("c9b48a")],
		[cyl(r * 0.22, r * 0.25, r * 0.12, 8), at(pos + Vector3(0, h + r * 0.7, 0)), team],
		[box(Vector3(r * 0.45, h * 0.7, 0.05)), at(pos + Vector3(0, h * 0.35, r * 0.98)), Color("b23a3a")],
	]


static func _horsetail_banner(pos: Vector3, team: Color) -> Array:
	return [
		[cyl(0.03, 0.03, 2.2, 5), at(pos + Vector3(0, 1.1, 0)), TIMBER],
		[cyl(0.0, 0.08, 0.2, 5), at(pos + Vector3(0, 2.3, 0)), BRASS],
		[cyl(0.1, 0.02, 0.5, 6), at(pos + Vector3(0, 1.95, 0)), FUR],
		[box(Vector3(0.4, 0.3, 0.03)), at(pos + Vector3(0.22, 1.55, 0)), team],
	]


static func kossar_building(type: int, team: Color) -> ArrayMesh:
	var ground: Array = [[cyl(1.0, 1.0, 0.05, 12), at(Vector3(0, 0.02, 0)), Color("c9b27a")]]
	match type:
		Defs.B_TOWN_HALL:
			return combine([[cyl(1.9, 1.9, 0.08, 14), at(Vector3(0, 0.04, 0)), Color("c9b27a")]]
				+ _yurt(1.25, 1.1, Vector3(0, 0, -0.2), team) + _yurt(0.55, 0.6, Vector3(1.2, 0, 1.0), team)
				+ _yurt(0.5, 0.55, Vector3(-1.3, 0, 0.9), team) + _horsetail_banner(Vector3(0.6, 0, 1.4), team))
		Defs.B_HOUSE:
			return combine(ground + _yurt(0.7, 0.6, Vector3.ZERO, team))
		Defs.B_BARRACKS:
			var parts: Array = [[cyl(1.4, 1.4, 0.05, 12), at(Vector3(0, 0.02, 0)), Color("c9b27a")]]
			parts += _yurt(0.95, 0.85, Vector3(-0.3, 0, -0.3), team)
			parts += _horsetail_banner(Vector3(1.0, 0, 0.9), team)
			for k in 3:
				parts.append([box(Vector3(0.04, 0.9, 0.04)), at(Vector3(0.6 + k * 0.18, 0.45, -0.6), Vector3(-12, 0, 0)), WOOD])
			return combine(parts)
		Defs.B_STABLE:
			var parts: Array = [[cyl(1.4, 1.4, 0.05, 12), at(Vector3(0, 0.02, 0)), Color("b89b6a")]]
			for k in 10:
				var a := TAU * k / 10.0
				var pp := Vector3(cos(a) * 1.3, 0, sin(a) * 1.3)
				parts.append([box(Vector3(0.07, 0.6, 0.07)), at(pp + Vector3(0, 0.3, 0)), TIMBER])
				parts.append([box(Vector3(0.82, 0.05, 0.05)), Transform3D(Basis(Vector3.UP, -a + PI * 0.5 - TAU / 20.0), Vector3(cos(a + TAU / 20.0), 0, sin(a + TAU / 20.0)) * 1.24 + Vector3(0, 0.45, 0)), TIMBER])
			parts += _yurt(0.55, 0.55, Vector3(-0.4, 0, -0.4), team)
			parts.append([cyl(0.3, 0.3, 0.45, 8), at(Vector3(0.5, 0.25, 0.4), Vector3(0, 0, 90)), Color("e0c060")])
			return combine(parts)
		Defs.B_FOUNDRY:
			return combine([[cyl(1.4, 1.4, 0.05, 12), at(Vector3(0, 0.02, 0)), Color("8d877a")]]
				+ _yurt(0.8, 0.75, Vector3(-0.4, 0, -0.3), team) + [
				[box(Vector3(0.8, 0.7, 0.7)), at(Vector3(0.6, 0.35, 0.2)), STONE],
				[cyl(0.18, 0.24, 1.6, 6), at(Vector3(0.7, 1.2, 0.0)), Color("7a6f66")],
				[box(Vector3(0.4, 0.3, 0.04)), at(Vector3(0.6, 0.3, 0.56)), Color("e06a2a")],
				[cyl(0.07, 0.1, 0.7, 8), at(Vector3(-0.3, 0.25, 1.0), Vector3(90, 0, 0)), Color("8a6a3a")],
			])
	return building_mesh(type, team)


## A building for its faction, drawn for an Age (1-3; grander each Age).
## The mesh carries its chimney tops as the "smoke" meta (local positions).
static func building_mesh_for(type: int, team: Color, faction: int, age: int = 2) -> ArrayMesh:
	if v2:
		MeshKit2.age = clampi(age, 1, 3)
		MeshKit2.smoke = []
		var m2: ArrayMesh = null
		if faction == Defs.F_KOSSAR:
			m2 = KossarKit.building(type, team, MeshKit2.age)
		if m2 == null:
			m2 = MeshKit2.building_mesh(type, team)
		MeshKit2.age = 2
		if m2 != null:
			m2.set_meta("smoke", MeshKit2.smoke.duplicate())
			return m2
	if faction == Defs.F_KOSSAR and type in [Defs.B_TOWN_HALL, Defs.B_HOUSE, Defs.B_BARRACKS, Defs.B_STABLE, Defs.B_FOUNDRY]:
		return kossar_building(type, team)
	return building_mesh(type, team)


static func arsenal(team: Color) -> ArrayMesh:
	var parts: Array = [
		[box(Vector3(2.8, 0.15, 2.8)), at(Vector3(0, 0.07, 0)), STONE],
		[box(Vector3(2.4, 1.3, 1.7)), at(Vector3(0, 0.8, -0.3)), Color("c9bfa8")],
		[box(Vector3(2.5, 0.16, 1.8)), at(Vector3(0, 1.5, -0.3)), TIMBER],
		[box(Vector3(0.8, 0.8, 0.06)), at(Vector3(0, 0.55, 0.56)), TIMBER],
		[box(Vector3(0.84, 0.08, 0.08)), at(Vector3(0, 0.98, 0.58)), STONE],
		# Crenellated roof line.
		[box(Vector3(2.4, 0.1, 1.7)), at(Vector3(0, 1.63, -0.3)), team],
	]
	for k in 5:
		parts.append([box(Vector3(0.22, 0.22, 0.22)), at(Vector3(-1.0 + k * 0.5, 1.8, 0.45)), STONE])
	# Musket racks and a cannonball pyramid by the door.
	for k in 4:
		parts.append([box(Vector3(0.04, 0.7, 0.04)), at(Vector3(0.65 + k * 0.14, 0.45, 0.75), Vector3(-12, 0, 0)), WOOD])
	parts.append([box(Vector3(0.7, 0.06, 0.08)), at(Vector3(0.86, 0.6, 0.8)), TIMBER])
	for p in [Vector3(-0.9, 0.1, 0.9), Vector3(-0.7, 0.1, 0.9), Vector3(-0.8, 0.1, 1.07), Vector3(-0.8, 0.26, 0.95)]:
		parts.append([ball(0.1, 6, 3), at(p), DARK])
	parts.append([box(Vector3(0.06, 1.7, 0.06)), at(Vector3(1.2, 0.85, 1.1)), TIMBER])
	parts.append([box(Vector3(0.5, 0.32, 0.03)), at(Vector3(0.93, 1.5, 1.1)), team])
	return combine(parts)


static func market(team: Color) -> ArrayMesh:
	var parts: Array = [[box(Vector3(2.8, 0.08, 2.8)), at(Vector3(0, 0.04, 0)), Color("c9b27a")]]
	# Three stalls with striped awnings around a little square.
	var stalls := [[Vector3(-0.8, 0, -0.75), 0.0], [Vector3(0.8, 0, -0.75), 0.0], [Vector3(0.85, 0, 0.6), -90.0]]
	for st in stalls:
		var p: Vector3 = st[0]
		var r: float = st[1]
		var b := Basis(Vector3.UP, deg_to_rad(r))
		var put := func(mesh: PrimitiveMesh, off: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> void:
			parts.append([mesh, Transform3D(b * Basis.from_euler(rot * PI / 180.0), p + b * off), col])
		put.call(box(Vector3(1.0, 0.45, 0.55)), Vector3(0, 0.25, 0), WOOD)
		for lx in [-0.45, 0.45]:
			put.call(box(Vector3(0.05, 1.0, 0.05)), Vector3(lx, 0.5, 0.3), TIMBER)
			put.call(box(Vector3(0.05, 1.2, 0.05)), Vector3(lx, 0.6, -0.25), TIMBER)
		for k in 4:
			put.call(box(Vector3(0.27, 0.05, 0.75)), Vector3(-0.38 + k * 0.255, 1.12, 0.02), team if k % 2 == 0 else LINEN, Vector3(-14, 0, 0))
		put.call(ball(0.09, 5, 2), Vector3(-0.25, 0.52, 0.1), Color("d8433a"))
		put.call(ball(0.09, 5, 2), Vector3(-0.08, 0.52, 0.12), Color("f2c14e"))
		put.call(box(Vector3(0.2, 0.12, 0.2)), Vector3(0.25, 0.53, 0.05), Color("8a5a2b"))
	parts += [
		[cyl(0.2, 0.22, 0.4, 8), at(Vector3(-0.9, 0.2, 0.6)), WOOD],
		[cyl(0.2, 0.22, 0.4, 8), at(Vector3(-0.5, 0.2, 0.95)), WOOD],
		[box(Vector3(0.35, 0.3, 0.35)), at(Vector3(-0.1, 0.15, 1.0)), Color("a8743e")],
		[cyl(0.24, 0.24, 0.06, 8), at(Vector3(0, 0.07, 0.0)), Color("f2c14e")],
	]
	return combine(parts)


static func well_tower(team: Color) -> ArrayMesh:
	var parts: Array = [
		[cyl(0.95, 1.0, 0.25, 8), at(Vector3(0, 0.12, 0)), STONE],
		[cyl(0.45, 0.5, 0.4, 8), at(Vector3(0, 0.45, 0)), Color("7a6f66")],
		[cyl(0.38, 0.38, 0.06, 8), at(Vector3(0, 0.66, 0)), AETHER],
	]
	# A brass derrick over the well, crowned by a glowing crystal.
	for k in 4:
		var a := deg_to_rad(45.0 + k * 90.0)
		var foot := Vector3(cos(a), 0, sin(a)) * 0.75
		var mid := foot * 0.5 + Vector3(0, 1.1, 0)
		var dir := (Vector3(0, 2.2, 0) - foot).normalized()
		var bb := Basis.looking_at(dir, Vector3.FORWARD)
		parts.append([box(Vector3(0.08, 0.08, 2.4)), Transform3D(bb, mid + Vector3(0, 0.1, 0)), BRASS])
	parts += [
		[cyl(0.5, 0.5, 0.08, 8), at(Vector3(0, 1.0, 0)), TIMBER],
		[cyl(0.32, 0.32, 0.08, 8), at(Vector3(0, 1.7, 0)), TIMBER],
		[cyl(0.0, 0.2, 0.35, 6), at(Vector3(0, 2.6, 0), Vector3(180, 0, 0)), AETHER],
		[cyl(0.0, 0.2, 0.45, 6), at(Vector3(0, 3.0, 0)), AETHER],
		[box(Vector3(0.55, 0.3, 0.03)), at(Vector3(0.45, 1.45, 0.45), Vector3(0, 45, 0)), team],
		[box(Vector3(0.18, 0.18, 0.18)), at(Vector3(-0.7, 0.35, 0.5), Vector3(0, 20, 0)), AETHER],
	]
	return combine(parts)


static func building_mesh(type: int, team: Color) -> ArrayMesh:
	match type:
		Defs.B_WALL:
			return MeshKit2.wall_piece(MeshKit2.WALL_E | MeshKit2.WALL_W | MeshKit2.WALL_POST, team)
		Defs.B_ARSENAL:
			return arsenal(team)
		Defs.B_MARKET:
			return market(team)
		Defs.B_WELL_TOWER:
			return well_tower(team)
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
	# Scaffolding: tall poles with two levels of planks and a cross brace.
	var sh := 0.9 + size * 0.25
	for lx in [-h, h]:
		for lz in [-h, h]:
			parts.append([box(Vector3(0.07, sh, 0.07)), at(Vector3(lx * 1.04, sh * 0.5, lz * 1.04)), Color("8a6a44")])
	for lvl in [0.55, sh - 0.1]:
		parts.append([box(Vector3(size - 0.3, 0.06, 0.06)), at(Vector3(0, lvl, h * 1.04)), TIMBER])
		parts.append([box(Vector3(size - 0.3, 0.06, 0.06)), at(Vector3(0, lvl, -h * 1.04)), TIMBER])
		parts.append([box(Vector3(0.06, 0.06, size - 0.3)), at(Vector3(h * 1.04, lvl, 0)), TIMBER])
		parts.append([box(Vector3(0.06, 0.06, size - 0.3)), at(Vector3(-h * 1.04, lvl, 0)), TIMBER])
	parts.append([box(Vector3(size * 0.6, 0.12, 0.3)), at(Vector3(0, sh - 0.02, h * 1.04 + 0.1)), Color("c9a46a")])
	parts.append([box(Vector3(0.05, sh * 1.1, 0.05)), at(Vector3(h * 1.04, sh * 0.5, 0), Vector3(35, 0, 0)), Color("8a6a44")])
	# A stack of lumber at one corner.
	for k in 3:
		parts.append([box(Vector3(0.7, 0.08, 0.12)), at(Vector3(h - 0.3, 0.06 + k * 0.08, h + 0.35), Vector3(0, 0, 0)), Color("b88a52")])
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
