class_name MeshKit2
extends RefCounted
## "Golden Frontier" model set: realistic proportions, uniforms with facings
## and crossbelts, proper horses and gun carriages, half-timbered buildings
## with shingled roofs. Team color is used for coats, banners, shutters and
## trim rather than whole roofs. Uses the same part ids and pivots as MeshKit,
## so the unit shader animates these the same way.

const K := preload("res://view/mesh_kit.gd")

const SKIN := Color("e0b48e")
const HAIR := Color("4a3324")
const LINEN := Color("e8dfca")
const BUFF := Color("cdb78a")
const LEATHER := Color("3b2a1e")
const FELT := Color("2a2622")
const STEEL := Color("9aa3ab")
const BRASS := Color("b8913f")
const WOOD := Color("6e4e33")
const PLASTER := Color("e4d9c2")
const TIMBER := Color("5a4030")
const STONE := Color("9a9182")
const STONE_D := Color("7f776a")
const SHINGLE := [Color("6e5c4b"), Color("7c6855"), Color("625243")]
const SLATE := [Color("5a636b"), Color("67717a"), Color("4f5860")]
const GLASS := Color("2f3a42")

const HIP := 0.44
const SHOULDER := 0.78


static func cyl(t: float, b: float, h: float, s: int = 8) -> CylinderMesh:
	return K.cyl(t, b, h, s)


static func ball(r: float, s: int = 8, rings: int = 4) -> SphereMesh:
	return K.ball(r, s, rings)


static func box(v: Vector3) -> BoxMesh:
	return K.box(v)


static func at(p: Vector3, r: Vector3 = Vector3.ZERO, s: Vector3 = Vector3.ONE) -> Transform3D:
	return K.at(p, r, s)


# --- People ---------------------------------------------------------------------

## Legs from the hip down: breeches, gaiters or boots, shoes.
static func _legs(trousers: Color, lower: Color, boots: bool = false) -> Array:
	var out: Array = []
	for side in [-1.0, 1.0]:
		var pid: int = K.P_LEG_L if side < 0 else K.P_LEG_R
		var piv := Vector3(0, HIP, 0)
		var x: float = 0.065 * side
		out.append([box(Vector3(0.085, 0.26, 0.1)), at(Vector3(x, 0.31, 0)), trousers, pid, piv])
		out.append([box(Vector3(0.092, 0.22 if not boots else 0.26, 0.106)), at(Vector3(x, 0.12 if not boots else 0.14, 0)), lower, pid, piv])
		out.append([box(Vector3(0.094, 0.05, 0.17)), at(Vector3(x, 0.025, 0.03)), LEATHER, pid, piv])
	return out


## Torso, arms and head, shifted up by y (for riders). o: coat, facing,
## vest, crossbelts, tails, skirt, epaulettes.
static func _upper(o: Dictionary, y: float = 0.0) -> Array:
	var coat: Color = o.get("coat", K.TEAM)
	var facing: Color = o.get("facing", BUFF)
	var vest: Color = o.get("vest", LINEN)
	var out: Array = [
		[cyl(0.12, 0.135, 0.3), at(Vector3(0, 0.64 + y, 0)), coat],
		[box(Vector3(0.12, 0.26, 0.02)), at(Vector3(0, 0.62 + y, 0.124)), vest],
		[box(Vector3(0.045, 0.25, 0.02)), at(Vector3(-0.07, 0.65 + y, 0.12), Vector3(0, 0, -8)), facing],
		[box(Vector3(0.045, 0.25, 0.02)), at(Vector3(0.07, 0.65 + y, 0.12), Vector3(0, 0, 8)), facing],
		[cyl(0.14, 0.14, 0.04), at(Vector3(0, 0.5 + y, 0)), LEATHER],
		[box(Vector3(0.03, 0.03, 0.02)), at(Vector3(0, 0.5 + y, 0.142)), BRASS],
		[cyl(0.052, 0.058, 0.06), at(Vector3(0, 0.81 + y, 0)), facing],
		[cyl(0.04, 0.045, 0.05, 6), at(Vector3(0, 0.84 + y, 0)), SKIN],
		[ball(0.1, 8, 5), at(Vector3(0, 0.925 + y, 0.01), Vector3.ZERO, Vector3(0.92, 1.08, 0.98)), SKIN],
		[ball(0.094, 8, 4), at(Vector3(0, 0.955 + y, -0.022), Vector3.ZERO, Vector3(1.0, 0.82, 1.0)), o.get("hair", HAIR)],
		[box(Vector3(0.024, 0.036, 0.03)), at(Vector3(0, 0.915 + y, 0.105)), SKIN.darkened(0.08)],
	]
	if o.get("skirt", true):
		out.append([cyl(0.14, 0.17, 0.2), at(Vector3(0, 0.41 + y, 0)), coat])
	if o.get("tails", true):
		out.append([box(Vector3(0.2, 0.26, 0.035)), at(Vector3(0, 0.36 + y, -0.15), Vector3(8, 0, 0)), coat])
		out.append([box(Vector3(0.06, 0.2, 0.036)), at(Vector3(0, 0.35 + y, -0.153), Vector3(8, 0, 0)), facing])
	if o.get("crossbelts", false):
		out.append([box(Vector3(0.035, 0.44, 0.02)), at(Vector3(0, 0.6 + y, 0.138), Vector3(0, 0, 33)), LINEN])
		out.append([box(Vector3(0.035, 0.44, 0.02)), at(Vector3(0, 0.6 + y, 0.14), Vector3(0, 0, -33)), LINEN])
		out.append([box(Vector3(0.14, 0.12, 0.06)), at(Vector3(0.09, 0.44 + y, -0.13)), LEATHER])
	if o.get("epaulettes", false):
		out.append([box(Vector3(0.09, 0.03, 0.11)), at(Vector3(-0.13, 0.79 + y, 0)), BRASS])
		out.append([box(Vector3(0.09, 0.03, 0.11)), at(Vector3(0.13, 0.79 + y, 0)), BRASS])
	for side in [-1.0, 1.0]:
		var pid: int = K.P_ARM_L if side < 0 else K.P_ARM_R
		var piv := Vector3(0, SHOULDER + y, 0)
		var x: float = 0.172 * side
		out.append([cyl(0.042, 0.05, 0.32, 6), at(Vector3(x, 0.62 + y, 0), Vector3(0, 0, 5 * side)), o.get("sleeve", coat), pid, piv])
		out.append([cyl(0.052, 0.052, 0.06, 6), at(Vector3(x * 1.03, 0.48 + y, 0)), facing, pid, piv])
		out.append([ball(0.04, 6, 3), at(Vector3(x * 1.04, 0.42 + y, 0.01)), SKIN, pid, piv])
	return out


static func _tricorn(y: float = 0.0, trim: Color = LINEN) -> Array:
	return [
		[cyl(0.13, 0.155, 0.05, 3), at(Vector3(0, 1.0 + y, 0), Vector3(0, 60, 0)), FELT],
		[cyl(0.158, 0.158, 0.012, 3), at(Vector3(0, 0.98 + y, 0), Vector3(0, 60, 0)), trim],
		[cyl(0.075, 0.092, 0.07), at(Vector3(0, 1.04 + y, 0)), FELT],
		[ball(0.022, 5, 2), at(Vector3(-0.08, 1.02 + y, 0.06)), K.TEAM],
	]


static func _shako(y: float = 0.0, plume: Color = K.TEAM) -> Array:
	return [
		[cyl(0.088, 0.08, 0.17), at(Vector3(0, 1.06 + y, 0)), FELT],
		[box(Vector3(0.15, 0.015, 0.07)), at(Vector3(0, 0.985 + y, 0.08), Vector3(-15, 0, 0)), FELT],
		[box(Vector3(0.07, 0.07, 0.01)), at(Vector3(0, 1.05 + y, 0.088)), BRASS],
		[cyl(0.012, 0.03, 0.12, 6), at(Vector3(0, 1.2 + y, 0.02)), plume],
	]


static func _musket(y: float = 0.0, bayonet: bool = true, length: float = 1.0) -> Array:
	var piv := Vector3(0, SHOULDER + y, 0)
	var out: Array = [
		[box(Vector3(0.034, 0.034, length * 0.8)), at(Vector3(0.21, 0.64 + y, 0.06), Vector3(-80, 0, 0)), WOOD, K.P_ARM_R, piv],
		[box(Vector3(0.05, 0.08, 0.04)), at(Vector3(0.21, 0.3 + y, 0.02), Vector3(-80, 0, 0)), WOOD, K.P_ARM_R, piv],
		[cyl(0.012, 0.012, length * 0.5, 5), at(Vector3(0.21, 0.92 + y, 0.105), Vector3(10, 0, 0)), STEEL, K.P_ARM_R, piv],
	]
	if bayonet:
		out.append([box(Vector3(0.012, 0.2, 0.012)), at(Vector3(0.21, 1.25 + y, 0.16), Vector3(10, 0, 0)), STEEL, K.P_ARM_R, piv])
	return out


static func villager() -> ArrayMesh:
	var parts := _legs(Color("6b5640"), Color("d8ccb4"))
	parts += _upper({"coat": Color("7a5a3c"), "facing": Color("6a4c32"), "vest": LINEN, "sleeve": LINEN,
		"tails": false, "hair": Color("6a4a2c")})
	parts += [
		[box(Vector3(0.06, 0.36, 0.02)), at(Vector3(0.04, 0.62, 0.13), Vector3(0, 0, -30)), K.TEAM],
		[cyl(0.17, 0.17, 0.02, 12), at(Vector3(0, 0.995, 0)), Color("9a7a4e")],
		[cyl(0.08, 0.095, 0.09, 10), at(Vector3(0, 1.045, 0)), Color("9a7a4e")],
		[cyl(0.097, 0.097, 0.02, 10), at(Vector3(0, 1.01, 0)), LEATHER],
		[cyl(0.07, 0.07, 0.26, 6), at(Vector3(0, 0.74, -0.16), Vector3(0, 0, 90)), Color("8a6a44")],
		[box(Vector3(0.03, 0.46, 0.03)), at(Vector3(0.2, 0.5, 0.1), Vector3(25, 0, 0)), WOOD, K.P_ARM_R, Vector3(0, SHOULDER, 0)],
		[box(Vector3(0.025, 0.08, 0.13)), at(Vector3(0.2, 0.7, 0.2), Vector3(25, 0, 0)), STEEL, K.P_ARM_R, Vector3(0, SHOULDER, 0)],
	]
	return K.combine(parts)


static func fusilier() -> ArrayMesh:
	return K.combine(_legs(LINEN, Color("2e2a26")) + _upper({"facing": BUFF, "crossbelts": true, "epaulettes": true})
		+ _tricorn() + _musket())


static func chasseur() -> ArrayMesh:
	var green := Color("3f5238")
	return K.combine(_legs(green, LEATHER, true) + _upper({"coat": green, "facing": K.TEAM, "vest": green.lightened(0.1)})
		+ [
			[cyl(0.11, 0.13, 0.025, 10), at(Vector3(0, 0.99, 0)), FELT],
			[cyl(0.075, 0.09, 0.09, 10), at(Vector3(0, 1.04, 0)), FELT],
			[box(Vector3(0.02, 0.14, 0.05)), at(Vector3(-0.08, 1.08, 0), Vector3(0, 0, 25)), Color("2f6a3c")],
			[box(Vector3(0.16, 0.1, 0.05)), at(Vector3(-0.1, 0.42, 0.12)), LEATHER],
		] + _musket(0.0, false, 0.82))


static func pikeguard() -> ArrayMesh:
	var piv := Vector3(0, SHOULDER, 0)
	return K.combine(_legs(LINEN, Color("2e2a26")) + _upper({"facing": BUFF}) + [
		[cyl(0.135, 0.15, 0.28), at(Vector3(0, 0.65, 0)), STEEL],
		[box(Vector3(0.02, 0.24, 0.01)), at(Vector3(0, 0.66, 0.146)), STEEL.lightened(0.2)],
		[ball(0.115, 8, 4), at(Vector3(0, 1.0, 0), Vector3.ZERO, Vector3(1.0, 0.72, 1.25)), STEEL],
		[cyl(0.17, 0.17, 0.014, 12), at(Vector3(0, 0.97, 0), Vector3.ZERO, Vector3(0.85, 1, 1.2)), STEEL],
		[box(Vector3(0.015, 0.08, 0.26)), at(Vector3(0, 1.08, 0)), STEEL],
		[box(Vector3(0.03, 2.1, 0.03)), at(Vector3(0.2, 0.95, 0.09)), WOOD, K.P_ARM_R, piv],
		[cyl(0.0, 0.04, 0.2, 4), at(Vector3(0.2, 2.1, 0.09)), STEEL, K.P_ARM_R, piv],
	])


static func pathfinder() -> ArrayMesh:
	var coat := Color("6b4a2f")
	return K.combine(_legs(Color("4a3a2a"), LEATHER, true) + _upper({"coat": coat, "facing": Color("8a6a44"),
		"vest": Color("b89a6a"), "tails": false}) + [
		[cyl(0.15, 0.2, 0.34), at(Vector3(0, 0.36, 0)), coat],
		[box(Vector3(0.24, 0.05, 0.16)), at(Vector3(0, 0.8, -0.02)), Color("8a7458")],
		[box(Vector3(0.06, 0.34, 0.02)), at(Vector3(-0.03, 0.66, 0.13), Vector3(0, 0, 28)), K.TEAM],
		[box(Vector3(0.2, 0.26, 0.1)), at(Vector3(0, 0.6, -0.17)), Color("6a5434")],
		[cyl(0.06, 0.06, 0.24, 6), at(Vector3(0, 0.76, -0.19), Vector3(0, 0, 90)), Color("8a2f2a")],
		[box(Vector3(0.015, 0.16, 0.04)), at(Vector3(0.1, 1.09, -0.02), Vector3(0, 0, -30)), Color("c8b088")],
	] + _tricorn(0.0, Color("8a6a44")) + _musket(0.0, false, 0.9))


static func _cossack_hat(y: float) -> Array:
	return [
		[cyl(0.1, 0.105, 0.14, 10), at(Vector3(0, 1.03 + y, 0)), Color("3a2c22")],
		[cyl(0.08, 0.1, 0.03, 10), at(Vector3(0, 1.11 + y, 0)), K.TEAM],
	]


static func steppe_archer() -> ArrayMesh:
	var kaftan := K.TEAM
	var piv := Vector3(0, SHOULDER, 0)
	return K.combine(_legs(Color("5a4636"), LEATHER, true) + _upper({"coat": kaftan, "facing": Color("c8a46a"),
		"vest": Color("c8a46a"), "tails": false}) + [
		[cyl(0.14, 0.2, 0.3), at(Vector3(0, 0.36, 0)), kaftan],
		[cyl(0.142, 0.142, 0.06), at(Vector3(0, 0.5, 0)), Color("b8913f")],
		[box(Vector3(0.08, 0.3, 0.08)), at(Vector3(-0.12, 0.62, -0.14), Vector3(10, 0, 0)), LEATHER],
		[box(Vector3(0.02, 0.62, 0.02)), at(Vector3(0.22, 0.6, 0.12), Vector3(0, 0, -6)), WOOD, K.P_ARM_R, piv],
		[box(Vector3(0.006, 0.6, 0.006)), at(Vector3(0.24, 0.6, 0.08)), LINEN, K.P_ARM_R, piv],
	] + _cossack_hat(0.0))


# --- Horses and riders ----------------------------------------------------------

static func _horse(coat: Color) -> Array:
	var dark := coat.darkened(0.45)
	var parts: Array = []
	for lx in [-0.12, 0.12]:
		for lz in [-0.3, 0.3]:
			var grp: int = K.P_HOOF_A if (lx < 0.0) == (lz > 0.0) else K.P_HOOF_B
			var hip := Vector3(0, 0.56, lz)
			parts.append([box(Vector3(0.075, 0.3, 0.09)), at(Vector3(lx, 0.42, lz)), coat, grp, hip])
			parts.append([box(Vector3(0.055, 0.26, 0.06)), at(Vector3(lx, 0.15, lz + 0.01)), coat.darkened(0.12), grp, hip])
			parts.append([box(Vector3(0.07, 0.05, 0.08)), at(Vector3(lx, 0.025, lz + 0.02)), Color("2a221c"), grp, hip])
	parts += [
		[box(Vector3(0.3, 0.3, 0.72)), at(Vector3(0, 0.68, 0)), coat],
		[ball(0.19, 8, 4), at(Vector3(0, 0.7, 0.33), Vector3.ZERO, Vector3(0.85, 0.9, 0.8)), coat],
		[ball(0.19, 8, 4), at(Vector3(0, 0.7, -0.33), Vector3.ZERO, Vector3(0.85, 0.9, 0.85)), coat],
		[box(Vector3(0.13, 0.42, 0.18)), at(Vector3(0, 0.95, 0.47), Vector3(-38, 0, 0)), coat],
		[box(Vector3(0.11, 0.12, 0.3)), at(Vector3(0, 1.14, 0.66), Vector3(32, 0, 0)), coat],
		[box(Vector3(0.09, 0.08, 0.1)), at(Vector3(0, 1.06, 0.79), Vector3(32, 0, 0)), coat.darkened(0.2)],
		[cyl(0.0, 0.025, 0.08, 4), at(Vector3(-0.04, 1.25, 0.58)), coat],
		[cyl(0.0, 0.025, 0.08, 4), at(Vector3(0.04, 1.25, 0.58)), coat],
		[box(Vector3(0.04, 0.4, 0.12)), at(Vector3(0, 1.02, 0.43), Vector3(-38, 0, 0)), dark],
		[cyl(0.02, 0.06, 0.42, 6), at(Vector3(0, 0.62, -0.5), Vector3(-25, 0, 0)), dark],
		[box(Vector3(0.34, 0.03, 0.38)), at(Vector3(0, 0.84, -0.02)), K.TEAM],
		[box(Vector3(0.24, 0.06, 0.26)), at(Vector3(0, 0.87, -0.02)), LEATHER],
	]
	return parts


## A seated rider: thighs forward, boots down; torso etc. from _upper.
static func _rider(o: Dictionary) -> Array:
	var y := 0.5
	var out: Array = []
	for side in [-1.0, 1.0]:
		out.append([box(Vector3(0.09, 0.09, 0.3)), at(Vector3(0.12 * side, HIP + y - 0.02, 0.08)), o.get("trousers", LINEN)])
		out.append([box(Vector3(0.095, 0.3, 0.1)), at(Vector3(0.16 * side, HIP + y - 0.2, 0.2)), LEATHER])
	var u := o.duplicate()
	u["skirt"] = false
	u["tails"] = false
	return out + _upper(u, y)


static func cuirassier() -> ArrayMesh:
	var y := 0.5
	var piv := Vector3(0, SHOULDER + y, 0)
	return K.combine(_horse(Color("6b4a32")) + _rider({"facing": BUFF}) + [
		[cyl(0.135, 0.15, 0.27), at(Vector3(0, 0.66 + y, 0)), STEEL],
		[ball(0.115, 8, 4), at(Vector3(0, 0.99 + y, 0), Vector3.ZERO, Vector3(1, 0.85, 1.1)), STEEL],
		[box(Vector3(0.03, 0.08, 0.24)), at(Vector3(0, 1.08 + y, -0.02)), BRASS],
		[cyl(0.01, 0.04, 0.3, 6), at(Vector3(0, 1.02 + y, -0.14), Vector3(-60, 0, 0)), Color("2a1e18")],
		[box(Vector3(0.022, 0.022, 0.72)), at(Vector3(0.2, 0.52 + y, 0.3), Vector3(-30, 0, 0)), STEEL, K.P_ARM_R, piv],
		[box(Vector3(0.08, 0.02, 0.02)), at(Vector3(0.2, 0.42 + y, 0.0)), BRASS, K.P_ARM_R, piv],
	])


static func saber_rider() -> ArrayMesh:
	var y := 0.5
	var piv := Vector3(0, SHOULDER + y, 0)
	return K.combine(_horse(Color("8a6a48")) + _rider({"coat": K.TEAM, "facing": Color("c8a46a"),
		"vest": Color("c8a46a"), "trousers": Color("5a4636")}) + [
		[cyl(0.142, 0.142, 0.06), at(Vector3(0, 0.5 + y, 0)), BRASS],
		[box(Vector3(0.02, 0.02, 0.66)), at(Vector3(0.2, 0.62 + y, 0.28), Vector3(-45, 0, 0)), STEEL, K.P_ARM_R, piv],
	] + _cossack_hat(y))


# --- Artillery --------------------------------------------------------------------

## A spoked wheel around the X axis at pivot c.
static func _wheel(c: Vector3, r: float, side: float) -> Array:
	var out: Array = []
	var wood := Color("5a4432")
	var piv := c
	for k in 12:
		var a := TAU * k / 12.0
		var p := c + Vector3(0, cos(a) * r, sin(a) * r)
		out.append([box(Vector3(0.05, 0.05, r * 0.56)), Transform3D(Basis(Vector3.RIGHT, a), p), wood, K.P_WHEEL, piv])
	for k in 6:
		var a := TAU * k / 6.0
		out.append([box(Vector3(0.025, r * 1.9, 0.025)), Transform3D(Basis(Vector3.RIGHT, a), c), wood.darkened(0.15), K.P_WHEEL, piv])
	out.append([cyl(0.06, 0.06, 0.1, 8), at(c, Vector3(0, 0, 90)), Color("3a3430"), K.P_WHEEL, piv])
	return out


static func field_gun() -> ArrayMesh:
	var r := 0.3
	var bronze := Color("a8803e")
	var parts: Array = []
	parts += _wheel(Vector3(-0.27, r, 0.08), r, -1.0)
	parts += _wheel(Vector3(0.27, r, 0.08), r, 1.0)
	parts += [
		[cyl(0.035, 0.035, 0.6, 6), at(Vector3(0, r, 0.08), Vector3(0, 0, 90)), Color("3a3430")],
		[box(Vector3(0.06, 0.16, 1.0)), at(Vector3(-0.1, r - 0.02, -0.28), Vector3(-14, 0, 0)), Color("6b5a44")],
		[box(Vector3(0.06, 0.16, 1.0)), at(Vector3(0.1, r - 0.02, -0.28), Vector3(-14, 0, 0)), Color("6b5a44")],
		[box(Vector3(0.26, 0.06, 0.2)), at(Vector3(0, 0.08, -0.74)), Color("6b5a44")],
		[box(Vector3(0.24, 0.05, 0.16)), at(Vector3(0, r + 0.1, -0.06)), K.TEAM],
		[cyl(0.065, 0.095, 0.9, 10), at(Vector3(0, r + 0.2, 0.32), Vector3(86, 0, 0)), bronze, K.P_BARREL, Vector3.ZERO],
		[cyl(0.1, 0.1, 0.05, 10), at(Vector3(0, r + 0.205, 0.05), Vector3(86, 0, 0)), bronze.darkened(0.15), K.P_BARREL, Vector3.ZERO],
		[cyl(0.085, 0.085, 0.04, 10), at(Vector3(0, r + 0.2, 0.5), Vector3(86, 0, 0)), bronze.darkened(0.15), K.P_BARREL, Vector3.ZERO],
		[cyl(0.08, 0.075, 0.06, 10), at(Vector3(0, r + 0.2, 0.77), Vector3(86, 0, 0)), bronze.darkened(0.1), K.P_BARREL, Vector3.ZERO],
		[ball(0.05, 6, 3), at(Vector3(0, r + 0.21, -0.17)), bronze, K.P_BARREL, Vector3.ZERO],
	]
	return K.combine(parts)


static func unit_mesh(type: int) -> ArrayMesh:
	match type:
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
		Defs.U_FIELD_GUN:
			return field_gun()
		Defs.U_PATHFINDER:
			return pathfinder()
		Defs.U_K_SABER:
			return saber_rider()
		Defs.U_K_BOWMAN:
			return steppe_archer()
	return null


# --- Buildings --------------------------------------------------------------------

## A gable roof of overlapping shingle courses with an overhang. Ridge along X.
static func _roof(w: float, d: float, h: float, base_y: float, pal: Array, ridge: Color) -> Array:
	var out: Array = []
	var half := d * 0.5
	var ov := 0.16
	var ang := atan2(h, half)
	var run := half + ov
	var drop := h + ov * h / half
	var slope := sqrt(run * run + drop * drop)
	var rows := 6
	for side in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, ang * side)
		var n := b * Vector3.UP
		for i in rows:
			var t := (i + 0.5) / rows
			var z: float = side * run * (1.0 - t)
			var y := base_y - ov * h / half + drop * t
			var col: Color = pal[i % pal.size()]
			var p := Vector3(0, y, z) + n * (0.03 + 0.012 * (i % 2))
			out.append([box(Vector3(w + 0.3, 0.05, slope / rows + 0.06)), Transform3D(b, p), col])
	out.append([box(Vector3(w + 0.34, 0.09, 0.14)), at(Vector3(0, base_y + h + 0.05, 0)), ridge])
	# Plaster gable ends (thin triangles) with a timber king post.
	for gx in [-w * 0.5, w * 0.5]:
		out += K._gable(0.06, d - 0.04, h - 0.02, base_y, TIMBER).map(func(pp: Array) -> Array:
			return [pp[0], Transform3D(pp[1].basis, pp[1].origin + Vector3(gx, 0, 0)), pp[2]])
		out.append([box(Vector3(0.07, h * 0.9, 0.06)), at(Vector3(gx * 1.01, base_y + h * 0.45, 0)), TIMBER])
	return out


## Half-timber framing on one wall face (normal along +Z at depth z).
static func _frame(w: float, y0: float, hgt: float, z: float, x0: float = 0.0) -> Array:
	var out: Array = [
		[box(Vector3(w, 0.07, 0.04)), at(Vector3(x0, y0 + 0.035, z)), TIMBER],
		[box(Vector3(w, 0.07, 0.04)), at(Vector3(x0, y0 + hgt - 0.035, z)), TIMBER],
	]
	var n := int(round(w / 0.55))
	for k in n + 1:
		var x := x0 - w * 0.5 + w * k / float(n)
		out.append([box(Vector3(0.07, hgt, 0.04)), at(Vector3(x, y0 + hgt * 0.5, z)), TIMBER])
		if k < n and k % 2 == 0:
			var mx := x + w / float(n) * 0.5
			out.append([box(Vector3(0.05, hgt * 1.1, 0.035)), at(Vector3(mx, y0 + hgt * 0.5, z), Vector3(0, 0, 38)), TIMBER])
	return out


static func _window(p: Vector3, team: Color, w: float = 0.3, h: float = 0.36) -> Array:
	return [
		[box(Vector3(w + 0.08, h + 0.08, 0.04)), at(p), TIMBER],
		[box(Vector3(w, h, 0.05)), at(p + Vector3(0, 0, 0.005)), GLASS],
		[box(Vector3(0.02, h, 0.055)), at(p + Vector3(0, 0, 0.008)), TIMBER],
		[box(Vector3(w * 0.45, h + 0.04, 0.03)), at(p + Vector3(-w * 0.75, 0, 0.01)), team],
		[box(Vector3(w * 0.45, h + 0.04, 0.03)), at(p + Vector3(w * 0.75, 0, 0.01)), team],
	]


static func _banner(p: Vector3, team: Color, h: float = 0.7) -> Array:
	return [
		[cyl(0.015, 0.015, 0.4, 5), at(p, Vector3(0, 0, 90)), BRASS],
		[box(Vector3(0.3, h, 0.02)), at(p + Vector3(0, -h * 0.5, 0.01)), team],
		[box(Vector3(0.3, 0.06, 0.022)), at(p + Vector3(0, -h + 0.06, 0.012)), BRASS],
	]


static func town_hall(team: Color) -> ArrayMesh:
	var parts: Array = [
		[box(Vector3(3.7, 0.3, 3.3)), at(Vector3(0, 0.15, 0)), STONE_D],
		[box(Vector3(3.1, 0.95, 2.6)), at(Vector3(0, 0.775, 0)), STONE],
		[box(Vector3(3.3, 0.85, 2.8)), at(Vector3(0, 1.67, 0)), PLASTER],
		[box(Vector3(3.36, 0.1, 2.86)), at(Vector3(0, 1.25, 0)), TIMBER],
		[box(Vector3(0.8, 0.85, 0.06)), at(Vector3(0, 0.72, 1.31)), WOOD],
		[box(Vector3(0.04, 0.85, 0.065)), at(Vector3(0, 0.72, 1.315)), TIMBER],
		[box(Vector3(1.1, 0.12, 0.4)), at(Vector3(0, 0.36, 1.5)), STONE_D],
		[box(Vector3(0.9, 0.1, 0.25)), at(Vector3(0, 0.25, 1.75)), STONE_D],
		[box(Vector3(0.5, 1.3, 0.5)), at(Vector3(1.0, 3.0, -0.6)), STONE],
		[box(Vector3(0.58, 0.08, 0.58)), at(Vector3(1.0, 3.66, -0.6)), STONE_D],
		# Bell cupola.
		[box(Vector3(0.6, 0.5, 0.6)), at(Vector3(-0.5, 3.35, 0)), PLASTER],
		[cyl(0.0, 0.5, 0.45, 4), at(Vector3(-0.5, 3.83, 0), Vector3(0, 45, 0)), SLATE[0]],
		[cyl(0.11, 0.15, 0.2, 8), at(Vector3(-0.5, 3.3, 0.31)), BRASS],
		[cyl(0.015, 0.015, 0.45, 5), at(Vector3(-0.5, 4.25, 0)), BRASS],
		[box(Vector3(0.36, 0.22, 0.01)), at(Vector3(-0.32, 4.35, 0)), team],
		# Lanterns and barrels by the door.
		[box(Vector3(0.08, 0.14, 0.08)), at(Vector3(-0.55, 1.0, 1.34)), Color(1.0, 0.8, 0.45, 0.5)],
		[box(Vector3(0.08, 0.14, 0.08)), at(Vector3(0.55, 1.0, 1.34)), Color(1.0, 0.8, 0.45, 0.5)],
		[cyl(0.15, 0.17, 0.36, 8), at(Vector3(1.2, 0.48, 1.55)), WOOD],
		[cyl(0.15, 0.17, 0.36, 8), at(Vector3(1.5, 0.48, 1.4)), WOOD],
		[box(Vector3(0.32, 0.28, 0.32)), at(Vector3(-1.25, 0.44, 1.55), Vector3(0, 20, 0)), Color("8a6a44")],
	]
	parts += _frame(3.3, 1.25, 0.85, 1.415)
	parts += _frame(3.3, 1.25, 0.85, -1.415)
	for x in [-1.1, 1.1]:
		parts += _window(Vector3(x, 0.8, 1.32), team)
	for x in [-1.15, -0.4, 0.4, 1.15]:
		parts += _window(Vector3(x, 1.7, 1.43), team, 0.24, 0.3)
	parts += _banner(Vector3(-0.75, 1.6, 1.45), team)
	parts += _banner(Vector3(0.75, 1.6, 1.45), team)
	parts += _roof(3.3, 2.8, 1.1, 2.1, SHINGLE, team)
	return K.combine(parts)


static func house(team: Color) -> ArrayMesh:
	var parts: Array = [
		[box(Vector3(1.7, 0.16, 1.5)), at(Vector3(0, 0.08, 0)), STONE_D],
		[box(Vector3(1.4, 0.3, 1.15)), at(Vector3(0, 0.3, 0)), STONE],
		[box(Vector3(1.4, 0.55, 1.15)), at(Vector3(0, 0.72, 0)), PLASTER],
		[box(Vector3(0.32, 0.55, 0.05)), at(Vector3(-0.3, 0.5, 0.58)), team],
		[box(Vector3(0.38, 0.06, 0.06)), at(Vector3(-0.3, 0.79, 0.585)), TIMBER],
		[box(Vector3(0.2, 0.9, 0.22)), at(Vector3(0.45, 1.45, -0.25)), STONE],
		[box(Vector3(0.24, 0.05, 0.26)), at(Vector3(0.45, 1.92, -0.25)), STONE_D],
		[box(Vector3(0.3, 0.07, 0.1)), at(Vector3(0.35, 0.55, 0.62)), Color("7a5a3c")],
		[ball(0.035, 5, 2), at(Vector3(0.27, 0.6, 0.64)), Color("c8503a")],
		[ball(0.035, 5, 2), at(Vector3(0.36, 0.6, 0.64)), Color("e8c050")],
		[ball(0.035, 5, 2), at(Vector3(0.44, 0.6, 0.64)), Color("c8503a")],
	]
	parts += _frame(1.4, 0.45, 0.55, 0.58)
	parts += _window(Vector3(0.35, 0.78, 0.585), team, 0.24, 0.26)
	for k in 4:
		parts.append([box(Vector3(0.05, 0.3, 0.05)), at(Vector3(-0.8 + k * 0.2, 0.15, 0.85)), Color("8a6a44")])
	parts.append([box(Vector3(0.7, 0.04, 0.03)), at(Vector3(-0.5, 0.24, 0.85)), Color("a8845a")])
	for k in 3:
		parts.append([cyl(0.06, 0.06, 0.5, 6), at(Vector3(0.62, 0.1 + k * 0.1, -0.68 + (k % 2) * 0.05), Vector3(0, 0, 90)), Color("8a6440")])
	parts += _roof(1.4, 1.15, 0.6, 0.99, SHINGLE, team)
	return K.combine(parts)


static func barracks(team: Color) -> ArrayMesh:
	var parts: Array = [
		[box(Vector3(2.9, 0.15, 2.7)), at(Vector3(0, 0.075, 0)), STONE_D],
		[box(Vector3(2.6, 1.05, 1.6)), at(Vector3(0, 0.67, -0.35)), STONE],
		[box(Vector3(0.5, 0.75, 0.06)), at(Vector3(0, 0.52, 0.46)), WOOD],
		[box(Vector3(0.6, 0.08, 0.08)), at(Vector3(0, 0.92, 0.47)), STONE_D],
		[cyl(0.03, 0.035, 2.2, 6), at(Vector3(1.15, 1.1, 0.95)), WOOD],
		[box(Vector3(0.6, 0.4, 0.02)), at(Vector3(1.46, 1.95, 0.95)), team],
		[ball(0.04, 5, 2), at(Vector3(1.15, 2.22, 0.95)), BRASS],
		# Musket rack and a drill target.
		[box(Vector3(0.9, 0.06, 0.06)), at(Vector3(-0.75, 0.62, 0.8)), TIMBER],
		[box(Vector3(0.9, 0.06, 0.06)), at(Vector3(-0.75, 0.2, 0.8)), TIMBER],
		[cyl(0.24, 0.24, 0.05, 12), at(Vector3(0.4, 0.55, 1.1), Vector3(80, 0, 0)), Color("d8ccb0")],
		[cyl(0.14, 0.14, 0.06, 12), at(Vector3(0.4, 0.55, 1.1), Vector3(80, 0, 0)), Color("8e2f2c")],
		[box(Vector3(0.04, 0.5, 0.04)), at(Vector3(0.4, 0.25, 1.07)), TIMBER],
	]
	for k in 5:
		parts.append([box(Vector3(0.03, 0.75, 0.03)), at(Vector3(-1.1 + k * 0.17, 0.45, 0.84), Vector3(-10, 0, 0)), WOOD])
	for x in [-0.85, 0.85]:
		parts += _window(Vector3(x, 0.78, 0.46), team, 0.28, 0.32)
	parts += _roof(2.6, 1.6, 0.8, 1.19, SLATE, team).map(func(pp: Array) -> Array:
		return [pp[0], Transform3D(pp[1].basis, pp[1].origin + Vector3(0, 0, -0.35)), pp[2]])
	return K.combine(parts)


static func building_mesh(type: int, team: Color) -> ArrayMesh:
	match type:
		Defs.B_TOWN_HALL:
			return town_hall(team)
		Defs.B_HOUSE:
			return house(team)
		Defs.B_BARRACKS:
			return barracks(team)
	return null
