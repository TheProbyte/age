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
		var shin: int = K.P_SHIN_L if side < 0 else K.P_SHIN_R
		out.append([box(Vector3(0.092, 0.22 if not boots else 0.26, 0.106)), at(Vector3(x, 0.12 if not boots else 0.14, 0)), lower, shin, piv])
		out.append([box(Vector3(0.094, 0.05, 0.17)), at(Vector3(x, 0.025, 0.03)), LEATHER, shin, piv])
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


## A musket in the right hand (its own part, so it can be stood upright to
## be loaded while the hands work the ramrod).
static func _musket(y: float = 0.0, bayonet: bool = true, length: float = 1.0) -> Array:
	var piv := Vector3(0, SHOULDER + y, 0)
	var out: Array = [
		[box(Vector3(0.034, 0.034, length * 0.8)), at(Vector3(0.21, 0.64 + y, 0.06), Vector3(-80, 0, 0)), WOOD, K.P_GUN, piv],
		[box(Vector3(0.05, 0.08, 0.04)), at(Vector3(0.21, 0.3 + y, 0.02), Vector3(-80, 0, 0)), WOOD, K.P_GUN, piv],
		[cyl(0.012, 0.012, length * 0.5, 5), at(Vector3(0.21, 0.92 + y, 0.105), Vector3(10, 0, 0)), STEEL, K.P_GUN, piv],
	]
	if bayonet:
		out.append([box(Vector3(0.012, 0.2, 0.012)), at(Vector3(0.21, 1.25 + y, 0.16), Vector3(10, 0, 0)), STEEL, K.P_GUN, piv])
	return out


## The full tool kit for Settlers and Herders (shown one at a time).
static func _tools(bow: bool) -> Array:
	var piv := Vector3(0, SHOULDER, 0)
	var steel_d := Color("6a7078")
	var out: Array = []
	# Axe: handle from the fist, angled forward and down; blade on the
	# leading (lower) side so it bites as the arm comes down.
	out += _held(K.TOOL_AXE, 0.56, 30.0, WOOD, piv)
	out.append(_head(K.TOOL_AXE, 0.56, 30.0, Vector3(0.026, 0.15, 0.11), -0.07, STEEL, piv))
	out.append(_head(K.TOOL_AXE, 0.56, 30.0, Vector3(0.03, 0.03, 0.05), 0.03, steel_d, piv))
	# Pickaxe: a curved-looking bar across the end of the handle.
	out += _held(K.TOOL_PICK, 0.56, 30.0, WOOD, piv)
	out.append(_head(K.TOOL_PICK, 0.56, 30.0, Vector3(0.028, 0.36, 0.04), 0.0, steel_d, piv))
	out.append(_head(K.TOOL_PICK, 0.56, 30.0, Vector3(0.034, 0.05, 0.07), 0.0, STEEL, piv))
	# Basket on the left hip (not held).
	out += [
		[cyl(0.09, 0.07, 0.13, 10), at(Vector3(-0.21, 0.44, 0.06)), Color("a8844e"), 0, Vector3.ZERO, K.TOOL_BASKET],
		[cyl(0.095, 0.095, 0.02, 10), at(Vector3(-0.21, 0.51, 0.06)), Color("7a5a32"), 0, Vector3.ZERO, K.TOOL_BASKET],
		[ball(0.03, 5, 2), at(Vector3(-0.19, 0.52, 0.07)), Color("8e2f3c"), 0, Vector3.ZERO, K.TOOL_BASKET],
	]
	# Knife: short blade out of the fist.
	out += _held(K.TOOL_KNIFE, 0.09, 15.0, LEATHER, piv, 0.04)
	out.append(_head(K.TOOL_KNIFE, 0.2, 15.0, Vector3(0.012, 0.035, 0.12), 0.0, STEEL, piv))
	# Hoe: long handle reaching the ground ahead.
	out += _held(K.TOOL_HOE, 0.92, 48.0, WOOD, piv, 0.03)
	out.append(_head(K.TOOL_HOE, 0.92, 48.0, Vector3(0.13, 0.11, 0.022), -0.05, steel_d, piv))
	# Hammer.
	out += _held(K.TOOL_HAMMER, 0.3, 25.0, WOOD, piv, 0.03)
	out.append(_head(K.TOOL_HAMMER, 0.3, 25.0, Vector3(0.05, 0.12, 0.055), 0.0, steel_d, piv))
	if bow:
		out += [
			[box(Vector3(0.02, 0.62, 0.02)), at(Vector3(0.22, 0.6, 0.12), Vector3(0, 0, -6)), WOOD, K.P_ARM_R, piv, K.TOOL_GUN],
			[box(Vector3(0.006, 0.6, 0.006)), at(Vector3(0.24, 0.6, 0.08)), LINEN, K.P_ARM_R, piv, K.TOOL_GUN],
		]
	else:
		for pp: Array in _musket(0.0, false, 0.9):
			out.append(pp + [K.TOOL_GUN])
	return out


## The fist: where held tools start (right hand at rest).
const GRIP := Vector3(0.18, 0.41, 0.02)


## A tool handle held in the right fist, pointing forward and `deg` down,
## `len` long, with `back` sticking out behind the fist.
static func _held(tool: int, len: float, deg: float, col: Color, piv: Vector3, back: float = 0.05) -> Array:
	var a := deg_to_rad(deg)
	var d := Vector3(0, -sin(a), cos(a))
	var c := GRIP + d * (len * 0.5 - back)
	return [[box(Vector3(0.032, 0.032, len)), at(c, Vector3(deg, 0, 0)), col, K.P_ARM_R, piv, tool]]


## A tool head at the far end of a `len` handle, offset `side` across it
## (negative = the leading side of the swing).
static func _head(tool: int, len: float, deg: float, size: Vector3, side: float, col: Color, piv: Vector3, back: float = 0.05) -> Array:
	var a := deg_to_rad(deg)
	var d := Vector3(0, -sin(a), cos(a))
	var n := Vector3(0, cos(a), sin(a))
	var c := GRIP + d * (len - back - size.z * 0.5) + n * side
	return [box(size), at(c, Vector3(deg, 0, 0)), col, K.P_ARM_R, piv, tool]


## Settler looks: 0-3 men, 4-7 women (see UnitView.look_of). Parts tagged
## with a look mask only show on those looks; coats take garment dye a and
## trousers, skirts and scarves garment dye b.
const MEN := 0x0F
const WOMEN := 0xF0
const GAR_A := Color(1, 1, 1, 0.25)
const GAR_A_D := Color(0.8, 0.8, 0.8, 0.25)
const GAR_B := Color(1, 1, 1, 0.75)
const GAR_B_D := Color(0.8, 0.8, 0.8, 0.75)


## Tags parts with the looks that show them.
static func _looks(parts: Array, mask: int) -> Array:
	var out: Array = []
	for p: Array in parts:
		var q := p.duplicate()
		while q.size() < 6:
			q.append([0, Vector3.ZERO, 0][q.size() - 3])
		q.append(mask)
		out.append(q)
	return out


## Legs for a Settler: breeches for the men, a long skirt over the women's.
static func _settler_legs(lower: Color, boots: bool) -> Array:
	var out: Array = []
	for side in [-1.0, 1.0]:
		var pid: int = K.P_LEG_L if side < 0 else K.P_LEG_R
		var shin: int = K.P_SHIN_L if side < 0 else K.P_SHIN_R
		var piv := Vector3(0, HIP, 0)
		var x: float = 0.065 * side
		out.append([box(Vector3(0.085, 0.26, 0.1)), at(Vector3(x, 0.31, 0)), GAR_B, pid, piv, 0, MEN])
		out.append([box(Vector3(0.092, 0.22 if not boots else 0.26, 0.106)), at(Vector3(x, 0.12 if not boots else 0.14, 0)), lower, shin, piv])
		out.append([box(Vector3(0.094, 0.05, 0.17)), at(Vector3(x, 0.025, 0.03)), LEATHER, shin, piv])
	out += _looks([[cyl(0.15, 0.21, 0.38), at(Vector3(0, 0.33, 0)), GAR_B]], WOMEN)
	return out


## Hair and faces that differ between looks.
static func _settler_heads(hair: Color) -> Array:
	var out: Array = []
	# Beards on two of the men.
	out += _looks([[box(Vector3(0.1, 0.06, 0.05)), at(Vector3(0, 0.87, 0.085)), hair.darkened(0.15)]], 0x09)
	# Long hair down the back (the women without a bonnet or scarf).
	out += _looks([[box(Vector3(0.15, 0.17, 0.05)), at(Vector3(0, 0.86, -0.075)), hair]], 0x90)
	return out


static func villager() -> ArrayMesh:
	var hair := Color("6a4a2c")
	var parts := _settler_legs(Color("d8ccb4"), false)
	parts += _upper({"coat": GAR_A, "facing": GAR_A_D, "vest": LINEN, "sleeve": LINEN, "tails": false,
		"skirt": false, "hair": hair})
	parts += _looks([[cyl(0.14, 0.17, 0.2), at(Vector3(0, 0.41, 0)), GAR_A]], MEN)
	parts += _looks([[box(Vector3(0.17, 0.3, 0.02)), at(Vector3(0, 0.36, 0.17), Vector3(-6, 0, 0)), LINEN]], WOMEN)
	parts += _settler_heads(hair)
	parts += [
		[box(Vector3(0.06, 0.36, 0.02)), at(Vector3(0, 0.62, 0.13), Vector3(0, 0, -30)), K.TEAM],
		[cyl(0.07, 0.07, 0.26, 6), at(Vector3(0, 0.74, -0.16), Vector3(0, 0, 90)), Color("8a6a44")],
	]
	var felt := Color("9a7a4e")
	# Look 0: a wide-brimmed felt hat.
	parts += _looks([
		[cyl(0.17, 0.17, 0.02, 12), at(Vector3(0, 0.995, 0)), felt],
		[cyl(0.08, 0.095, 0.09, 10), at(Vector3(0, 1.045, 0)), felt],
		[cyl(0.097, 0.097, 0.02, 10), at(Vector3(0, 1.01, 0)), LEATHER],
	], 0x01)
	# Look 1: a tricorn.
	parts += _looks(_tricorn(0.0, LINEN), 0x02)
	# Look 2: a knitted cap flopping to one side.
	parts += _looks([
		[cyl(0.07, 0.1, 0.1, 10), at(Vector3(0, 1.0, -0.005)), GAR_B],
		[ball(0.045, 6, 3), at(Vector3(0.05, 1.06, -0.04)), GAR_B_D],
	], 0x04)
	# Look 3: bare-headed with a ribbon-tied queue.
	parts += _looks([
		[box(Vector3(0.035, 0.12, 0.03)), at(Vector3(0, 0.86, -0.1), Vector3(15, 0, 0)), hair],
		[box(Vector3(0.05, 0.025, 0.035)), at(Vector3(0, 0.9, -0.105)), Color("2a2622")],
	], 0x08)
	# Look 4: a linen bonnet framing the face.
	parts += _looks([
		[ball(0.112, 8, 4), at(Vector3(0, 0.96, -0.02), Vector3.ZERO, Vector3(1.05, 1.0, 1.05)), LINEN],
		[box(Vector3(0.24, 0.14, 0.02)), at(Vector3(0, 0.985, 0.06), Vector3(-25, 0, 0)), LINEN.darkened(0.05)],
		[box(Vector3(0.02, 0.12, 0.02)), at(Vector3(0.06, 0.86, 0.08)), GAR_B_D],
	], 0x10)
	# Look 5: a puffed mob cap.
	parts += _looks([
		[ball(0.118, 8, 4), at(Vector3(0, 0.99, -0.01), Vector3.ZERO, Vector3(1.08, 0.72, 1.08)), Color("f2ede2")],
		[cyl(0.125, 0.125, 0.022, 12), at(Vector3(0, 0.955, 0)), Color("e8e0d0")],
	], 0x20)
	# Look 6: a dyed headscarf knotted at the nape.
	parts += _looks([
		[ball(0.108, 8, 4), at(Vector3(0, 0.955, -0.012), Vector3.ZERO, Vector3(1.06, 0.98, 1.08)), GAR_B],
		[box(Vector3(0.06, 0.06, 0.05)), at(Vector3(0, 0.88, -0.1)), GAR_B_D],
	], 0x40)
	# Look 7: hair up in a bun.
	parts += _looks([[ball(0.05, 6, 3), at(Vector3(0, 0.99, -0.08)), hair]], 0x80)
	return K.combine(parts + _tools(false))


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
	return BeastKit.horse(coat, K.TEAM, LEATHER)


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


static func _carriage(r: float, barrel_len: float, barrel: Color, glow: bool = false) -> Array:
	var parts: Array = []
	parts += _wheel(Vector3(-0.27, r, 0.08), r, -1.0)
	parts += _wheel(Vector3(0.27, r, 0.08), r, 1.0)
	parts += [
		[cyl(0.035, 0.035, 0.6, 6), at(Vector3(0, r, 0.08), Vector3(0, 0, 90)), Color("3a3430")],
		[box(Vector3(0.06, 0.16, 1.0)), at(Vector3(-0.1, r - 0.02, -0.28), Vector3(-14, 0, 0)), Color("6b5a44")],
		[box(Vector3(0.06, 0.16, 1.0)), at(Vector3(0.1, r - 0.02, -0.28), Vector3(-14, 0, 0)), Color("6b5a44")],
		[box(Vector3(0.26, 0.06, 0.2)), at(Vector3(0, 0.08, -0.74)), Color("6b5a44")],
		[box(Vector3(0.24, 0.05, 0.16)), at(Vector3(0, r + 0.1, -0.06)), K.TEAM],
		[cyl(0.065, 0.095, barrel_len, 10), at(Vector3(0, r + 0.2, 0.32 + (barrel_len - 0.9) * 0.4), Vector3(86, 0, 0)), barrel, K.P_BARREL, Vector3.ZERO],
		[cyl(0.1, 0.1, 0.05, 10), at(Vector3(0, r + 0.205, 0.05), Vector3(86, 0, 0)), barrel.darkened(0.15), K.P_BARREL, Vector3.ZERO],
		[cyl(0.085, 0.085, 0.04, 10), at(Vector3(0, r + 0.2, 0.5), Vector3(86, 0, 0)), barrel.darkened(0.15), K.P_BARREL, Vector3.ZERO],
		[ball(0.05, 6, 3), at(Vector3(0, r + 0.21, -0.17)), barrel, K.P_BARREL, Vector3.ZERO],
	]
	if glow:
		for k in 3:
			parts.append([cyl(0.105, 0.105, 0.04, 10), at(Vector3(0, r + 0.2, 0.2 + k * 0.18), Vector3(86, 0, 0)), BRASS, K.P_BARREL, Vector3.ZERO])
		parts.append([ball(0.12, 8, 4), at(Vector3(0, r + 0.16, -0.1)), K.AETHER])
		parts.append([ball(0.07, 6, 3), at(Vector3(0, r + 0.24, 0.32 + barrel_len * 0.5)), K.AETHER, K.P_BARREL, Vector3.ZERO])
	return parts


## A gun crewman standing at p (facing forward, like the gun): the rammer
## carries a sponge-headed rammer, the gunner a linstock with a glowing match.
## Body parts are P_CREW so they stay put when the gun recoils.
static func _crew(p: Vector3, rammer: bool) -> Array:
	var piv := Vector3(0, SHOULDER, 0)
	var parts: Array = _legs(LINEN, Color("2e2a26")) + _upper({"facing": BUFF, "tails": false}) + _shako(0.0)
	if rammer:
		parts += [
			[cyl(0.016, 0.016, 1.15, 5), at(Vector3(0.21, 0.72, 0.1), Vector3(8, 0, 0)), WOOD, K.P_ARM_R, piv],
			[cyl(0.045, 0.045, 0.14, 8), at(Vector3(0.21, 1.3, 0.18), Vector3(8, 0, 0)), Color("3a3430"), K.P_ARM_R, piv],
		]
	else:
		parts += [
			[cyl(0.014, 0.014, 0.55, 5), at(Vector3(0.21, 0.6, 0.06), Vector3(10, 0, 0)), WOOD, K.P_ARM_R, piv],
			[ball(0.03, 6, 3), at(Vector3(0.21, 0.89, 0.11)), Color(1.0, 0.55, 0.2, 0.5), K.P_ARM_R, piv],
		]
	var out: Array = []
	for pp: Array in parts:
		var q := pp.duplicate()
		q[1] = Transform3D(pp[1].basis, pp[1].origin + p)
		if q.size() <= 3:
			q.append(K.P_CREW)
			q.append(Vector3(0, HIP, 0))
		q[4] = (q[4] as Vector3) + Vector3(0, 0, p.z)
		out.append(q)
	return out


static func _gun_crew() -> Array:
	return _crew(Vector3(0.56, 0, 0.42), true) + _crew(Vector3(-0.52, 0, -0.42), false)


static func field_gun() -> ArrayMesh:
	return K.combine(_carriage(0.3, 0.9, Color("a8803e")) + _gun_crew())


static func long_gun() -> ArrayMesh:
	return K.combine(_carriage(0.34, 1.3, Color("4a4f57")) + _gun_crew())


static func aether_battery() -> ArrayMesh:
	return K.combine(_carriage(0.3, 0.95, Color("5a6068"), true) + _gun_crew())


static func dragoon() -> ArrayMesh:
	var y := 0.5
	return K.combine(_horse(Color("4a3328")) + _rider({"facing": Color("8e2f2c"), "trousers": BUFF}) + _tricorn(y)
		+ _musket(y, false, 0.8))


static func horse_archer() -> ArrayMesh:
	var y := 0.5
	var piv := Vector3(0, SHOULDER + y, 0)
	return K.combine(_horse(Color("b89a6a")) + _rider({"coat": K.TEAM, "facing": Color("c8a46a"), "vest": Color("c8a46a"),
		"trousers": Color("5a4636")}) + [
		[cyl(0.142, 0.142, 0.06), at(Vector3(0, 0.5 + y, 0)), BRASS],
		[box(Vector3(0.08, 0.3, 0.08)), at(Vector3(-0.12, 0.62 + y, -0.14), Vector3(10, 0, 0)), LEATHER],
		[box(Vector3(0.02, 0.6, 0.02)), at(Vector3(0.22, 0.6 + y, 0.12), Vector3(0, 0, -6)), WOOD, K.P_ARM_R, piv],
		[box(Vector3(0.006, 0.58, 0.006)), at(Vector3(0.24, 0.6 + y, 0.08)), LINEN, K.P_ARM_R, piv],
	] + _cossack_hat(y))


static func ironhorn() -> ArrayMesh:
	var y := 0.5
	var piv := Vector3(0, SHOULDER + y, 0)
	return K.combine(_horse(Color("3a2e26")) + [
		[box(Vector3(0.34, 0.24, 0.5)), at(Vector3(0, 0.74, 0.18)), STEEL],
		[box(Vector3(0.14, 0.14, 0.24)), at(Vector3(0, 1.16, 0.64), Vector3(32, 0, 0)), STEEL, BeastKit.HEAD, BeastKit.HORSE_NECK],
	] + _rider({"coat": K.TEAM, "facing": BRASS, "trousers": Color("5a4636")}) + [
		[cyl(0.14, 0.155, 0.28), at(Vector3(0, 0.65 + y, 0)), STEEL],
		[ball(0.112, 8, 4), at(Vector3(0, 0.99 + y, 0), Vector3.ZERO, Vector3(1, 0.9, 1.05)), STEEL],
		[cyl(0.0, 0.035, 0.24, 5), at(Vector3(-0.12, 1.08 + y, 0), Vector3(0, 0, 45)), Color("e8dcc2")],
		[cyl(0.0, 0.035, 0.24, 5), at(Vector3(0.12, 1.08 + y, 0), Vector3(0, 0, -45)), Color("e8dcc2")],
		[box(Vector3(0.035, 0.035, 1.6)), at(Vector3(0.22, 0.55 + y, 0.45), Vector3(-6, 0, 0)), WOOD, K.P_ARM_R, piv],
		[cyl(0.0, 0.045, 0.22, 4), at(Vector3(0.22, 0.63 + y, 1.3), Vector3(84, 0, 0)), STEEL, K.P_ARM_R, piv],
		[box(Vector3(0.22, 0.14, 0.01)), at(Vector3(0.22, 0.66 + y, 1.05)), K.TEAM, K.P_ARM_R, piv],
	])


static func storm_rider() -> ArrayMesh:
	var y := 0.5
	var piv := Vector3(0, SHOULDER + y, 0)
	return K.combine(_horse(Color("2e2a2c")) + _rider({"facing": STEEL, "trousers": Color("3a3a40")}) + [
		[cyl(0.14, 0.155, 0.28), at(Vector3(0, 0.65 + y, 0)), Color("5a6068")],
		[box(Vector3(0.2, 0.24, 0.1)), at(Vector3(0, 0.66 + y, -0.17)), Color("4a4f57")],
		[cyl(0.035, 0.035, 0.2, 6), at(Vector3(-0.06, 0.68 + y, -0.23)), K.AETHER],
		[cyl(0.035, 0.035, 0.2, 6), at(Vector3(0.06, 0.68 + y, -0.23)), K.AETHER],
		[ball(0.112, 8, 4), at(Vector3(0, 0.99 + y, 0), Vector3.ZERO, Vector3(1, 0.9, 1.1)), Color("5a6068")],
		[box(Vector3(0.2, 0.025, 0.02)), at(Vector3(0, 0.95 + y, 0.1)), K.AETHER],
		[box(Vector3(0.03, 0.03, 1.2)), at(Vector3(0.22, 0.55 + y, 0.35), Vector3(-10, 0, 0)), Color("4a4f57"), K.P_ARM_R, piv],
		[ball(0.06, 6, 3), at(Vector3(0.22, 0.65 + y, 0.95)), K.AETHER, K.P_ARM_R, piv],
	])


static func iron_legion() -> ArrayMesh:
	var plate := Color("6a7078")
	return K.combine(_legs(Color("3a3a40"), plate, true) + _upper({"facing": plate, "crossbelts": false}) + [
		[cyl(0.135, 0.15, 0.3), at(Vector3(0, 0.64, 0)), plate],
		[box(Vector3(0.1, 0.06, 0.13)), at(Vector3(-0.16, 0.79, 0)), plate],
		[box(Vector3(0.1, 0.06, 0.13)), at(Vector3(0.16, 0.79, 0)), plate],
		[box(Vector3(0.2, 0.24, 0.1)), at(Vector3(0, 0.64, -0.17)), Color("4a4f57")],
		[cyl(0.035, 0.035, 0.2, 6), at(Vector3(-0.06, 0.66, -0.23)), K.AETHER],
		[cyl(0.035, 0.035, 0.2, 6), at(Vector3(0.06, 0.66, -0.23)), K.AETHER],
		[ball(0.112, 8, 4), at(Vector3(0, 0.99, 0), Vector3.ZERO, Vector3(1, 0.95, 1.1)), plate],
		[box(Vector3(0.18, 0.025, 0.02)), at(Vector3(0, 0.95, 0.105)), K.AETHER],
	] + _musket(0.0, true, 1.0) + [
		[cyl(0.03, 0.03, 0.1, 6), at(Vector3(0.21, 0.98, 0.115), Vector3(10, 0, 0)), K.AETHER, K.P_GUN, Vector3(0, SHOULDER, 0)],
	])


static func herder() -> ArrayMesh:
	var hair := Color("2a2018")
	var parts := _settler_legs(LEATHER, true)
	parts += _upper({"coat": GAR_A, "facing": GAR_A_D, "vest": Color("c8a46a"), "tails": false, "sleeve": GAR_A,
		"skirt": false, "hair": hair})
	# A long kaftan for the men; the women's skirt comes from the legs.
	parts += _looks([[cyl(0.145, 0.2, 0.3), at(Vector3(0, 0.37, 0)), GAR_A]], MEN)
	parts += _looks([[box(Vector3(0.15, 0.28, 0.02)), at(Vector3(0, 0.36, 0.175), Vector3(-6, 0, 0)), Color("c8a46a")]], WOMEN)
	parts += _settler_heads(hair)
	parts += [
		[cyl(0.142, 0.142, 0.06), at(Vector3(0, 0.5, 0)), K.TEAM],
		[cyl(0.07, 0.07, 0.26, 6), at(Vector3(0, 0.74, -0.16), Vector3(0, 0, 90)), Color("a8452c")],
	]
	# Looks 0-1: a tall fur papakha.
	parts += _looks(_cossack_hat(0.0), 0x03)
	# Look 2: a round felt cap.
	parts += _looks([[cyl(0.09, 0.105, 0.07, 10), at(Vector3(0, 1.0, 0)), GAR_B_D]], 0x04)
	# Look 3: shaved but for a long forelock.
	parts += _looks([[box(Vector3(0.03, 0.03, 0.16)), at(Vector3(0.03, 1.02, -0.02), Vector3(-30, 0, -20)), hair]], 0x08)
	# Looks 4-5: a headscarf, the second with a band of coins.
	parts += _looks([
		[ball(0.108, 8, 4), at(Vector3(0, 0.955, -0.012), Vector3.ZERO, Vector3(1.06, 0.98, 1.08)), GAR_B],
		[box(Vector3(0.12, 0.2, 0.03)), at(Vector3(0, 0.84, -0.09)), GAR_B_D],
	], 0x30)
	parts += _looks([[cyl(0.112, 0.112, 0.025, 12), at(Vector3(0, 0.975, 0)), BRASS]], 0x20)
	# Look 6: a fur-trimmed hat.
	parts += _looks([
		[cyl(0.09, 0.1, 0.08, 10), at(Vector3(0, 1.02, 0)), GAR_A_D],
		[cyl(0.115, 0.115, 0.045, 12), at(Vector3(0, 0.985, 0)), Color("5a4636")],
	], 0x40)
	# Look 7: a kerchief tied under the chin.
	parts += _looks([
		[ball(0.106, 8, 4), at(Vector3(0, 0.955, -0.01), Vector3.ZERO, Vector3(1.05, 0.95, 1.06)), Color("e8dcc2")],
		[box(Vector3(0.05, 0.04, 0.04)), at(Vector3(0, 0.84, 0.07)), Color("e8dcc2")],
	], 0x80)
	return K.combine(parts + _tools(true))


static func steppe_musketeer() -> ArrayMesh:
	var kaftan := K.TEAM
	return K.combine(_legs(Color("5a4636"), LEATHER, true) + _upper({"coat": kaftan, "facing": Color("c8a46a"),
		"vest": Color("c8a46a"), "tails": false}) + [
		[cyl(0.14, 0.2, 0.3), at(Vector3(0, 0.36, 0)), kaftan],
		[cyl(0.142, 0.142, 0.06), at(Vector3(0, 0.5, 0)), BRASS],
		[box(Vector3(0.03, 0.4, 0.02)), at(Vector3(-0.06, 0.62, 0.13), Vector3(0, 0, 30)), LEATHER],
		[box(Vector3(0.18, 0.22, 0.02)), at(Vector3(-0.17, 0.4, 0.02), Vector3(0, 0, 8)), Color("8a7458")],
	] + _cossack_hat(0.0) + _musket(0.0, false, 1.0))


static func bandit() -> ArrayMesh:
	var coat := Color("5a4636")
	return K.combine(_legs(Color("4a3a2a"), LEATHER, true) + _upper({"coat": coat, "facing": Color("7a2a24"),
		"vest": Color("8a7458"), "tails": false, "hair": Color("2a2018")}) + [
		[box(Vector3(0.2, 0.07, 0.05)), at(Vector3(0, 0.89, 0.09)), Color("7a2a24")],
		[cyl(0.16, 0.16, 0.02, 12), at(Vector3(0, 1.0, 0)), Color("2e2620")],
		[cyl(0.08, 0.095, 0.1, 10), at(Vector3(0, 1.05, 0)), Color("2e2620")],
	] + _musket(0.0, false, 0.85))


static func elk_lancer() -> ArrayMesh:
	var y := 0.5
	var piv := Vector3(0, SHOULDER + y, 0)
	var hide := Color("c8a878")
	var parts := _horse(Color("7a5a3c"))
	for side in [-1.0, 1.0]:
		parts.append([cyl(0.015, 0.025, 0.4, 5), at(Vector3(0.1 * side, 1.38, 0.55), Vector3(-10, 0, -35 * side)), Color("e8dcc2"), BeastKit.HEAD, BeastKit.HORSE_NECK])
		parts.append([cyl(0.012, 0.018, 0.2, 5), at(Vector3(0.2 * side, 1.46, 0.6), Vector3(20, 0, -70 * side)), Color("e8dcc2"), BeastKit.HEAD, BeastKit.HORSE_NECK])
	parts += _rider({"coat": hide, "facing": K.TEAM, "vest": hide.darkened(0.1), "trousers": hide.darkened(0.2),
		"hair": Color("1e1a16")})
	parts += [
		[box(Vector3(0.03, 0.2, 0.06)), at(Vector3(0, 1.08 + y, -0.08), Vector3(-20, 0, 0)), Color("8e2f2c")],
		[box(Vector3(0.03, 0.03, 1.5)), at(Vector3(0.22, 0.55 + y, 0.4), Vector3(-8, 0, 0)), WOOD, K.P_ARM_R, piv],
		[cyl(0.0, 0.04, 0.22, 4), at(Vector3(0.22, 0.65 + y, 1.2), Vector3(82, 0, 0)), STEEL, K.P_ARM_R, piv],
	]
	return K.combine(parts)


static func ironbeard() -> ArrayMesh:
	var coat := Color("5a626a")
	var parts := _legs(Color("3a3a40"), LEATHER, true) + _upper({"coat": coat, "facing": BRASS, "vest": Color("7a5a3c"),
		"tails": false, "hair": Color("7a4a2a")}) + [
		[cyl(0.15, 0.17, 0.3), at(Vector3(0, 0.64, 0)), coat],
		[box(Vector3(0.16, 0.2, 0.08)), at(Vector3(0, 0.82, 0.08)), Color("8a5a32")],
		[ball(0.112, 8, 4), at(Vector3(0, 0.99, 0), Vector3.ZERO, Vector3(1.05, 0.8, 1.05)), STEEL],
		[cyl(0.13, 0.13, 0.02, 10), at(Vector3(0, 0.96, 0)), BRASS],
		[box(Vector3(0.2, 0.06, 0.06)), at(Vector3(0, 0.52, 0.15)), K.TEAM],
	]
	parts += _musket(0.0, false, 0.75)
	parts.append([cyl(0.04, 0.06, 0.12, 8), at(Vector3(0.21, 1.02, 0.12), Vector3(10, 0, 0)), BRASS, K.P_GUN, Vector3(0, SHOULDER, 0)])
	return K.combine(parts)


static func _ox(z0: float) -> Array:
	var ox := Color("6b4a32")
	var parts: Array = []
	for lx in [-0.14, 0.14]:
		for lz in [z0 - 0.3, z0 + 0.25]:
			var grp: int = K.P_HOOF_A if (lx < 0.0) == (lz > z0) else K.P_HOOF_B
			parts.append([box(Vector3(0.09, 0.36, 0.1)), at(Vector3(lx, 0.18, lz)), ox.darkened(0.2), grp, Vector3(0, 0.36, lz)])
	parts += [
		[box(Vector3(0.4, 0.36, 0.78)), at(Vector3(0, 0.52, z0)), ox],
		[ball(0.2, 8, 4), at(Vector3(0, 0.56, z0 + 0.36), Vector3.ZERO, Vector3(1, 1, 0.8)), ox],
		[box(Vector3(0.22, 0.22, 0.26)), at(Vector3(0, 0.6, z0 + 0.55)), ox.darkened(0.08)],
		[cyl(0.0, 0.035, 0.26, 5), at(Vector3(-0.17, 0.74, z0 + 0.55), Vector3(0, 0, 60)), Color("e8dcc2")],
		[cyl(0.0, 0.035, 0.26, 5), at(Vector3(0.17, 0.74, z0 + 0.55), Vector3(0, 0, -60)), Color("e8dcc2")],
		[box(Vector3(0.5, 0.06, 0.06)), at(Vector3(0, 0.72, z0 + 0.42)), WOOD],
		[cyl(0.02, 0.04, 0.3, 5), at(Vector3(0, 0.45, z0 - 0.45), Vector3(-25, 0, 0)), ox.darkened(0.3)],
	]
	return parts


static func ox_gun() -> ArrayMesh:
	var parts := _ox(0.95)
	parts.append([box(Vector3(0.05, 0.05, 0.7)), at(Vector3(0, 0.35, 0.4)), WOOD])
	parts += _carriage(0.26, 0.75, Color("8a6a3a")).map(func(pp: Array) -> Array:
		var out := pp.duplicate()
		out[1] = Transform3D(pp[1].basis, pp[1].origin + Vector3(0, 0, -0.35))
		if out.size() > 4:
			out[4] = (pp[4] as Vector3) + Vector3(0, 0, -0.35) if (pp[4] as Vector3) != Vector3.ZERO else Vector3.ZERO
		return out)
	return K.combine(parts)


static func thunder_wagon() -> ArrayMesh:
	var parts := _ox(1.0)
	parts += [
		[box(Vector3(0.05, 0.05, 0.6)), at(Vector3(0, 0.38, 0.45)), WOOD],
		[box(Vector3(0.62, 0.3, 0.95)), at(Vector3(0, 0.44, -0.3)), Color("6b5a44")],
		[box(Vector3(0.64, 0.05, 0.97)), at(Vector3(0, 0.6, -0.3)), K.TEAM],
		[cyl(0.04, 0.06, 0.8, 6), at(Vector3(0, 1.0, -0.35)), BRASS],
		[cyl(0.2, 0.2, 0.03, 12), at(Vector3(0, 1.12, -0.35)), BRASS],
		[cyl(0.14, 0.14, 0.03, 12), at(Vector3(0, 1.26, -0.35)), BRASS],
		[ball(0.15, 8, 4), at(Vector3(0, 1.45, -0.35)), K.AETHER],
		[box(Vector3(0.16, 0.16, 0.16)), at(Vector3(-0.17, 0.7, -0.55)), K.AETHER],
	]
	parts += _wheel(Vector3(-0.34, 0.22, -0.05), 0.22, -1.0)
	parts += _wheel(Vector3(0.34, 0.22, -0.05), 0.22, 1.0)
	parts += _wheel(Vector3(-0.34, 0.22, -0.6), 0.22, -1.0)
	parts += _wheel(Vector3(0.34, 0.22, -0.6), 0.22, 1.0)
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
		Defs.U_DRAGOON:
			return dragoon()
		Defs.U_FIELD_GUN:
			return field_gun()
		Defs.U_LONG_GUN:
			return long_gun()
		Defs.U_PATHFINDER:
			return pathfinder()
		Defs.U_ELK_LANCER:
			return elk_lancer()
		Defs.U_IRONBEARD:
			return ironbeard()
		Defs.U_BANDIT:
			return bandit()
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
		Defs.U_AETHER_BATTERY:
			return aether_battery()
		Defs.U_THUNDER_WAGON:
			return thunder_wagon()
		Defs.U_IRON_LEGION:
			return iron_legion()
		Defs.U_STORM_RIDER:
			return storm_rider()
	return null


# --- Buildings --------------------------------------------------------------------
## Buildings grow grander with each Age. The first (Expedition) builds in
## rough timber, fieldstone and thatch; the second (Colony) in plaster,
## half-timber and shingle; the third (Citadel) in dressed stone and slate,
## with towers, a clock, a portico and brass. building_mesh sets `age` while
## the builders run, and _done recolors the shared materials for it.
static var age := 2
## Chimney tops (local space) of the building being made, for the view's smoke.
static var smoke: Array = []

const THATCH := [Color("b39556"), Color("c2a462"), Color("a2864c")]
const FIELD := Color("8b8475") ## rough fieldstone
const PLANK := Color("94744f") ## board walls
const ASHLAR := Color("bdb39d") ## dressed stone
const ASHLAR_D := Color("a39985")
const QUOIN := Color("d8cfba")
const LIME := Color("efe8d6") ## fresh lime render and columns


## The shared colors as built in the current Age.
static func _restyle(c: Color) -> Color:
	if age <= 1:
		if c == STONE:
			return FIELD
		if c == PLASTER:
			return PLANK
		for i in 3:
			if c == SHINGLE[i]:
				return THATCH[i]
			if c == SLATE[i]:
				return SHINGLE[i]
	elif age >= 3:
		if c == STONE:
			return ASHLAR
		if c == STONE_D:
			return ASHLAR_D
		if c == PLASTER:
			return LIME
		for i in 3:
			if c == SHINGLE[i]:
				return SLATE[i]
	return c


## Recolors the parts for the current Age and merges them.
static func _done(parts: Array) -> ArrayMesh:
	if age != 2:
		for pp: Array in parts:
			pp[2] = _restyle(pp[2])
	return K.combine(parts)


## A gable roof of overlapping shingle courses with an overhang. Ridge along X.
## Shingle in the first Age is laid as thick thatch.
static func _roof(w: float, d: float, h: float, base_y: float, pal: Array, ridge: Color) -> Array:
	var out: Array = []
	var half := d * 0.5
	var thatch: bool = age <= 1 and pal[0] == SHINGLE[0]
	var ov := 0.2 if thatch else 0.16
	var ang := atan2(h, half)
	var run := half + ov
	var drop := h + ov * h / half
	var slope := sqrt(run * run + drop * drop)
	var rows := 5 if thatch else 6
	var thick := 0.11 if thatch else 0.05
	for side in [-1.0, 1.0]:
		var b := Basis(Vector3.RIGHT, ang * side)
		var n := b * Vector3.UP
		for i in rows:
			var t := (i + 0.5) / rows
			var z: float = side * run * (1.0 - t)
			var y := base_y - ov * h / half + drop * t
			var col: Color = pal[i % pal.size()]
			var p := Vector3(0, y, z) + n * (0.03 + 0.012 * (i % 2) + (thick - 0.05) * 0.5)
			out.append([box(Vector3(w + (0.38 if thatch else 0.3), thick, slope / rows + 0.06)), Transform3D(b, p), col])
	out.append([box(Vector3(w + 0.34, 0.09, 0.14)), at(Vector3(0, base_y + h + 0.05 + (0.05 if thatch else 0.0), 0)), ridge])
	# Plaster gable ends (thin triangles) with a timber king post.
	for gx in [-w * 0.5, w * 0.5]:
		out += K._gable(0.06, d - 0.04, h - 0.02, base_y, TIMBER).map(func(pp: Array) -> Array:
			return [pp[0], Transform3D(pp[1].basis, pp[1].origin + Vector3(gx, 0, 0)), pp[2]])
		out.append([box(Vector3(0.07, h * 0.9, 0.06)), at(Vector3(gx * 1.01, base_y + h * 0.45, 0)), TIMBER])
	return out


## An upright triangle facing +Z (a pediment, a window cap): base width w,
## height h, thickness t, its base centred on p.
static func _tri(w: float, h: float, t: float, p: Vector3, col: Color) -> Array:
	var rot := Basis(Vector3(-1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0))
	var b := rot * Basis.from_scale(Vector3(w / 1.732, t, h / 1.5))
	return [[cyl(1.0, 1.0, 1.0, 3), Transform3D(b, p + Vector3(0, h / 3.0, 0)), col]]


## Dressed corner stones up the four corners of a w by d block.
static func _quoins(w: float, d: float, y0: float, hgt: float, c: Vector3 = Vector3.ZERO) -> Array:
	var out: Array = []
	var n := maxi(int(hgt / 0.17), 1)
	for i in n:
		var y := y0 + (i + 0.5) * hgt / n
		var s := Vector3(0.26, hgt / n - 0.025, 0.14) if i % 2 == 0 else Vector3(0.14, hgt / n - 0.025, 0.26)
		for sx in [-1.0, 1.0]:
			for sz in [-1.0, 1.0]:
				out.append([box(s), at(c + Vector3(sx * (w * 0.5 - s.x * 0.5 + 0.02), y, sz * (d * 0.5 - s.z * 0.5 + 0.02))), QUOIN])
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


## Cloth that moves in the wind (the world shader animates these parts):
## a flag flies out along +X from a pole at pole_x; a banner hangs from y.
const P_FLAG := 30
const P_BANNER := 31


static func _flag_cloth(size: Vector3, centre: Vector3, team: Color, pole_x: float) -> Array:
	return [box(size), at(centre), team, P_FLAG, Vector3(0, centre.y + size.y * 0.5, pole_x)]


static func _banner(p: Vector3, team: Color, h: float = 0.7) -> Array:
	return [
		[cyl(0.015, 0.015, 0.4, 5), at(p, Vector3(0, 0, 90)), BRASS],
		[box(Vector3(0.3, h, 0.02)), at(p + Vector3(0, -h * 0.5, 0.01)), team, P_BANNER, Vector3(0, p.y, p.x)],
		[box(Vector3(0.3, 0.06, 0.022)), at(p + Vector3(0, -h + 0.06, 0.012)), BRASS],
	]


## A brass weathervane on a rod, with a team pennant.
static func _vane(p: Vector3, team: Color) -> Array:
	return [
		[cyl(0.015, 0.015, 0.5, 5), at(p + Vector3(0, 0.25, 0)), BRASS],
		[ball(0.05, 6, 3), at(p + Vector3(0, 0.08, 0)), BRASS],
		[box(Vector3(0.34, 0.025, 0.025)), at(p + Vector3(0, 0.38, 0)), BRASS],
		[box(Vector3(0.025, 0.025, 0.2)), at(p + Vector3(0, 0.3, 0)), BRASS],
		_flag_cloth(Vector3(0.16, 0.12, 0.01), p + Vector3(0.1, 0.46, 0), team, p.x),
	]


## The Citadel town hall's clock tower, standing on the ridge at b.
static func _clock_tower(b: Vector3, team: Color) -> Array:
	var out: Array = [
		[box(Vector3(0.8, 1.9, 0.8)), at(b + Vector3(0, 0.95, 0)), STONE],
		[box(Vector3(0.92, 0.1, 0.92)), at(b + Vector3(0, 1.92, 0)), QUOIN],
		[box(Vector3(0.66, 0.6, 0.66)), at(b + Vector3(0, 2.27, 0)), LIME],
		[box(Vector3(0.76, 0.08, 0.76)), at(b + Vector3(0, 2.6, 0)), QUOIN],
		[cyl(0.0, 0.56, 1.2, 4), at(b + Vector3(0, 3.24, 0), Vector3(0, 45, 0)), SLATE[0]],
		[cyl(0.13, 0.15, 0.2, 8), at(b + Vector3(0, 2.2, 0)), BRASS],
	]
	out += _quoins(0.8, 0.8, 0.0, 1.85, b)
	out += _vane(b + Vector3(0, 3.82, 0), team)
	for f in 4:
		var bs := Basis(Vector3.UP, f * PI * 0.5)
		var disc := bs * Basis(Vector3.RIGHT, PI * 0.5)
		out.append([cyl(0.25, 0.25, 0.03, 14), Transform3D(disc, b + bs * Vector3(0, 1.45, 0.41)), BRASS])
		out.append([cyl(0.21, 0.21, 0.035, 14), Transform3D(disc, b + bs * Vector3(0, 1.45, 0.42)), Color("efe6d0")])
		out.append([box(Vector3(0.025, 0.16, 0.02)), Transform3D(bs, b + bs * Vector3(0, 1.51, 0.44)), FELT])
		out.append([box(Vector3(0.11, 0.025, 0.02)), Transform3D(bs, b + bs * Vector3(0.05, 1.45, 0.44)), FELT])
		out.append([box(Vector3(0.24, 0.36, 0.03)), Transform3D(bs, b + bs * Vector3(0, 2.25, 0.33)), Color("2a2622")])
	return out


## A columned portico with a pediment over the town hall's door.
static func _portico(team: Color) -> Array:
	var out: Array = []
	for x in [-0.6, -0.22, 0.22, 0.6]:
		out.append([cyl(0.065, 0.078, 0.9, 8), at(Vector3(x, 0.87, 1.66)), LIME])
		out.append([box(Vector3(0.17, 0.06, 0.17)), at(Vector3(x, 1.33, 1.66)), LIME])
	out.append([box(Vector3(1.48, 0.14, 0.5)), at(Vector3(0, 1.42, 1.5)), LIME])
	out += _tri(1.48, 0.42, 0.42, Vector3(0, 1.49, 1.5), LIME)
	out.append([cyl(0.1, 0.1, 0.03, 10), at(Vector3(0, 1.63, 1.72), Vector3(90, 0, 0)), team])
	out.append([cyl(0.12, 0.12, 0.025, 10), at(Vector3(0, 1.63, 1.715), Vector3(90, 0, 0)), BRASS])
	return out


## A square stone keep with merlons, arrow slits and a flag.
static func _keep(p: Vector3, team: Color, w: float = 0.8, h: float = 2.5) -> Array:
	var out: Array = [
		[box(Vector3(w, h, w)), at(p + Vector3(0, h * 0.5, 0)), STONE],
		[box(Vector3(w + 0.12, 0.1, w + 0.12)), at(p + Vector3(0, h + 0.05, 0)), STONE_D],
	]
	out += _quoins(w, w, 0.0, h, p)
	for i in [-1, 0, 1]:
		for j in [-1, 0, 1]:
			if i != 0 or j != 0:
				out.append([box(Vector3(0.17, 0.2, 0.17)), at(p + Vector3(i * (w * 0.5 - 0.02), h + 0.2, j * (w * 0.5 - 0.02))), STONE])
	for f in 4:
		var bs := Basis(Vector3.UP, f * PI * 0.5)
		out.append([box(Vector3(0.06, 0.3, 0.02)), Transform3D(bs, p + bs * Vector3(0, h * 0.62, w * 0.5 + 0.005)), Color("2a2622")])
	out += _flag(p + Vector3(0, h + 0.1, 0), team, 1.1)
	return out


static func town_hall(team: Color) -> ArrayMesh:
	var grand := age >= 3
	var parts: Array = [
		[box(Vector3(3.7, 0.3, 3.3)), at(Vector3(0, 0.15, 0)), STONE_D],
		[box(Vector3(3.1, 0.95, 2.6)), at(Vector3(0, 0.775, 0)), STONE],
		[box(Vector3(3.3, 0.85, 2.8)), at(Vector3(0, 1.67, 0)), STONE if grand else PLASTER],
		[box(Vector3(3.36, 0.1, 2.86)), at(Vector3(0, 1.25, 0)), QUOIN if grand else TIMBER],
		[box(Vector3(0.8, 0.85, 0.06)), at(Vector3(0, 0.72, 1.31)), WOOD],
		[box(Vector3(0.04, 0.85, 0.065)), at(Vector3(0, 0.72, 1.315)), TIMBER],
		[box(Vector3(1.1, 0.12, 0.4)), at(Vector3(0, 0.36, 1.5)), STONE_D],
		[box(Vector3(0.9, 0.1, 0.25)), at(Vector3(0, 0.25, 1.75)), STONE_D],
		[box(Vector3(0.5, 1.3, 0.5)), at(Vector3(1.0, 3.0, -0.6)), STONE],
		[box(Vector3(0.58, 0.08, 0.58)), at(Vector3(1.0, 3.66, -0.6)), STONE_D],
		# Lanterns and barrels by the door.
		[box(Vector3(0.08, 0.14, 0.08)), at(Vector3(-0.55, 1.0, 1.34)), Color(1.0, 0.8, 0.45, 0.5)],
		[box(Vector3(0.08, 0.14, 0.08)), at(Vector3(0.55, 1.0, 1.34)), Color(1.0, 0.8, 0.45, 0.5)],
		[cyl(0.15, 0.17, 0.36, 8), at(Vector3(1.2, 0.48, 1.55)), WOOD],
		[cyl(0.15, 0.17, 0.36, 8), at(Vector3(1.5, 0.48, 1.4)), WOOD],
		[box(Vector3(0.32, 0.28, 0.32)), at(Vector3(-1.25, 0.44, 1.55), Vector3(0, 20, 0)), Color("8a6a44")],
	]
	smoke.append(Vector3(1.0, 3.75, -0.6))
	for x in [-1.1, 1.1]:
		parts += _window(Vector3(x, 0.8, 1.32), team)
	if grand:
		# Citadel: dressed stone throughout, a cornice, a portico and a clock tower.
		parts += _quoins(3.1, 2.6, 0.3, 0.95) + _quoins(3.3, 2.8, 1.3, 0.8)
		parts.append([box(Vector3(3.42, 0.08, 2.92)), at(Vector3(0, 2.08, 0)), QUOIN])
		for x in [-1.25, -0.85, 0.85, 1.25]:
			parts += _window(Vector3(x, 1.7, 1.43), team, 0.22, 0.32)
		parts += _portico(team)
		parts += _clock_tower(Vector3(-0.5, 2.1, 0), team)
		parts += _flag(Vector3(1.45, 3.1, 0), team, 1.1)
	else:
		parts += _frame(3.3, 1.25, 0.85, 1.415)
		parts += _frame(3.3, 1.25, 0.85, -1.415)
		for x in [-1.15, -0.4, 0.4, 1.15]:
			parts += _window(Vector3(x, 1.7, 1.43), team, 0.24, 0.3)
		parts += _banner(Vector3(-0.75, 1.6, 1.45), team)
		parts += _banner(Vector3(0.75, 1.6, 1.45), team)
		if age == 2:
			# Bell cupola.
			parts += [
				[box(Vector3(0.6, 0.5, 0.6)), at(Vector3(-0.5, 3.35, 0)), PLASTER],
				[cyl(0.0, 0.5, 0.45, 4), at(Vector3(-0.5, 3.83, 0), Vector3(0, 45, 0)), SLATE[0]],
				[cyl(0.11, 0.15, 0.2, 8), at(Vector3(-0.5, 3.3, 0.31)), BRASS],
				[cyl(0.015, 0.015, 0.45, 5), at(Vector3(-0.5, 4.25, 0)), BRASS],
				_flag_cloth(Vector3(0.36, 0.22, 0.01), Vector3(-0.32, 4.35, 0), team, -0.5),
			]
		else:
			# Expedition: a plain flag on the ridge and a woodpile.
			parts += _flag(Vector3(-0.6, 3.1, 0), team, 1.4)
			for k in 4:
				parts.append([cyl(0.07, 0.07, 0.6, 6), at(Vector3(-1.55 + (k % 2) * 0.02, 0.4 + (k / 2) * 0.13, -0.3 + (k % 2) * 0.14 + (k / 2) * 0.07), Vector3(90, 0, 0)), Color("8a6440")])
	parts += _roof(3.3, 2.8, 1.1, 2.1, SHINGLE, team)
	return _done(parts)


static func house(team: Color) -> ArrayMesh:
	var tall := age >= 3
	var parts: Array = [
		[box(Vector3(1.7, 0.16, 1.5)), at(Vector3(0, 0.08, 0)), STONE_D],
		[box(Vector3(1.4, 0.3, 1.15)), at(Vector3(0, 0.3, 0)), STONE],
		[box(Vector3(1.4, 0.55, 1.15)), at(Vector3(0, 0.72, 0)), STONE if tall else PLASTER],
		[box(Vector3(0.32, 0.55, 0.05)), at(Vector3(-0.3, 0.5, 0.58)), team],
		[box(Vector3(0.38, 0.06, 0.06)), at(Vector3(-0.3, 0.79, 0.585)), TIMBER],
		[box(Vector3(0.3, 0.07, 0.1)), at(Vector3(0.35, 0.55, 0.62)), Color("7a5a3c")],
		[ball(0.035, 5, 2), at(Vector3(0.27, 0.6, 0.64)), Color("c8503a")],
		[ball(0.035, 5, 2), at(Vector3(0.36, 0.6, 0.64)), Color("e8c050")],
		[ball(0.035, 5, 2), at(Vector3(0.44, 0.6, 0.64)), Color("c8503a")],
	]
	var roof_y := 0.99
	var rw := 1.4
	var rd := 1.15
	if tall:
		# Citadel: a stone ground floor under a jettied, half-timbered upper floor.
		roof_y = 1.5
		rw = 1.52
		rd = 1.27
		parts.append([box(Vector3(1.52, 0.51, 1.27)), at(Vector3(0, 1.245, 0)), PLASTER])
		parts.append([box(Vector3(1.58, 0.06, 1.33)), at(Vector3(0, 0.99, 0)), TIMBER])
		parts += _frame(1.52, 0.99, 0.51, 0.645)
		parts += _window(Vector3(-0.34, 1.26, 0.65), team, 0.22, 0.24)
		parts += _window(Vector3(0.34, 1.26, 0.65), team, 0.22, 0.24)
		parts += _quoins(1.4, 1.15, 0.45, 0.54)
	else:
		parts += _frame(1.4, 0.45, 0.55, 0.58)
	var ctop := roof_y + 0.93
	parts.append([box(Vector3(0.2, ctop - 1.0, 0.22)), at(Vector3(0.45, (ctop + 1.0) * 0.5, -0.25)), STONE])
	parts.append([box(Vector3(0.24, 0.05, 0.26)), at(Vector3(0.45, ctop + 0.02, -0.25)), STONE_D])
	smoke.append(Vector3(0.45, ctop + 0.08, -0.25))
	parts += _window(Vector3(0.35, 0.78, 0.585), team, 0.24, 0.26)
	for k in 4:
		parts.append([box(Vector3(0.05, 0.3, 0.05)), at(Vector3(-0.8 + k * 0.2, 0.15, 0.85)), Color("8a6a44")])
	parts.append([box(Vector3(0.7, 0.04, 0.03)), at(Vector3(-0.5, 0.24, 0.85)), Color("a8845a")])
	for k in 3:
		parts.append([cyl(0.06, 0.06, 0.5, 6), at(Vector3(0.62, 0.1 + k * 0.1, -0.68 + (k % 2) * 0.05), Vector3(0, 0, 90)), Color("8a6440")])
	parts += _roof(rw, rd, 0.6, roof_y, SHINGLE, team)
	return _done(parts)


static func barracks(team: Color) -> ArrayMesh:
	var parts: Array = [
		[box(Vector3(2.9, 0.15, 2.7)), at(Vector3(0, 0.075, 0)), STONE_D],
		[box(Vector3(2.6, 1.05, 1.6)), at(Vector3(0, 0.67, -0.35)), STONE],
		[box(Vector3(0.5, 0.75, 0.06)), at(Vector3(0, 0.52, 0.46)), WOOD],
		[box(Vector3(0.6, 0.08, 0.08)), at(Vector3(0, 0.92, 0.47)), STONE_D],
		[cyl(0.03, 0.035, 2.2, 6), at(Vector3(1.15, 1.1, 0.95)), WOOD],
		_flag_cloth(Vector3(0.6, 0.4, 0.02), Vector3(1.46, 1.95, 0.95), team, 1.15),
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
	if age <= 1:
		# Expedition: a palisade of sharpened stakes along the back.
		for k in 13:
			parts.append([cyl(0.0, 0.07, 1.0, 5), at(Vector3(-1.35 + k * 0.225, 0.5 + (k % 3) * 0.04, -1.28)), WOOD])
	if age >= 3:
		parts += _quoins(2.6, 1.6, 0.15, 1.05, Vector3(0, 0, -0.35))
		parts += _keep(Vector3(-1.0, 0, -0.8), team, 0.8, 2.5)
	parts += _roof(2.6, 1.6, 0.8, 1.19, SLATE, team).map(func(pp: Array) -> Array:
		return [pp[0], Transform3D(pp[1].basis, pp[1].origin + Vector3(0, 0, -0.35)), pp[2]])
	return _done(parts)


## Moves a list of parts by an offset (flags keep their pole and hoist).
static func _shift(parts: Array, d: Vector3) -> Array:
	return parts.map(func(pp: Array) -> Array:
		var out := pp.duplicate()
		out[1] = Transform3D(pp[1].basis, pp[1].origin + d)
		if out.size() > 4 and (int(out[3]) == P_FLAG or int(out[3]) == P_BANNER):
			out[4] = (out[4] as Vector3) + Vector3(0, d.y, d.x)
		return out)


static func _flag(p: Vector3, team: Color, h: float = 2.2) -> Array:
	return [
		[cyl(0.03, 0.035, h, 6), at(p + Vector3(0, h * 0.5, 0)), WOOD],
		_flag_cloth(Vector3(0.56, 0.36, 0.02), p + Vector3(0.3, h - 0.25, 0), team, p.x),
		[ball(0.04, 5, 2), at(p + Vector3(0, h + 0.02, 0)), BRASS],
	]


static func mill(team: Color) -> ArrayMesh:
	var parts: Array = [
		[cyl(1.3, 1.35, 0.15, 12), at(Vector3(0, 0.07, 0)), Color("b8a070")],
		[cyl(0.86, 0.95, 0.8, 10), at(Vector3(0, 0.55, 0)), STONE],
		[cyl(0.74, 0.86, 1.05, 10), at(Vector3(0, 1.47, 0)), PLASTER],
		[cyl(0.88, 0.88, 0.08, 10), at(Vector3(0, 0.98, 0)), TIMBER],
		[cyl(0.0, 0.95, 0.9, 10), at(Vector3(0, 2.4, 0)), SHINGLE[1]],
		[cyl(0.96, 0.96, 0.06, 10), at(Vector3(0, 1.98, 0)), team],
		[box(Vector3(0.36, 0.6, 0.06)), at(Vector3(0, 0.45, 0.93)), WOOD],
	]
	for k in 4:
		parts.append([ball(0.14, 6, 3), at(Vector3(0.75 + (k % 2) * 0.24, 0.2, 0.7 + k * 0.12), Vector3.ZERO, Vector3(1, 1.2, 1)), Color("d8c8a0")])
	parts += _window(Vector3(0, 1.5, 0.82), team, 0.2, 0.26)
	if age >= 3:
		# Citadel: a stone granary in place of the lean-to, and a weathervane.
		var granary: Array = [[box(Vector3(0.95, 0.6, 0.75)), at(Vector3(0, 0.3, 0)), STONE]]
		granary += _quoins(0.95, 0.75, 0.0, 0.6)
		granary += _roof(0.95, 0.75, 0.4, 0.6, SLATE, team)
		parts += _shift(granary, Vector3(-1.05, 0, 0.45))
		parts += _vane(Vector3(0, 2.84, 0), team)
		parts.append([cyl(0.9, 0.9, 0.05, 10), at(Vector3(0, 1.1, 0)), QUOIN])
	else:
		parts += [
			[box(Vector3(1.0, 0.5, 0.7)), at(Vector3(-1.05, 0.3, 0.45)), TIMBER.lightened(0.15)],
			[box(Vector3(1.1, 0.06, 0.8)), at(Vector3(-1.05, 0.6, 0.45), Vector3(0, 0, 8)), SHINGLE[0]],
		]
	return _done(parts)


static func plantation(team: Color) -> ArrayMesh:
	var parts: Array = [[box(Vector3(2.8, 0.08, 2.8)), at(Vector3(0, 0.04, 0)), Color("6e5236")]]
	for row in 5:
		var z := -0.2 + row * 0.33
		parts.append([box(Vector3(2.3, 0.06, 0.16)), at(Vector3(0.15, 0.1, z)), Color("5a4430")])
		for k in 6:
			var x := -0.95 + k * 0.42
			parts.append([ball(0.13, 6, 3), at(Vector3(x, 0.22, z), Vector3.ZERO, Vector3(1, 1.4, 1)), Color("5f7f3a")])
			if (k + row) % 2 == 0:
				parts.append([ball(0.045, 4, 2), at(Vector3(x + 0.05, 0.34, z + 0.03)), Color("e8e2d2")])
	var shed: Array = [
		[box(Vector3(1.0, 0.65, 0.8)), at(Vector3(0, 0.36, 0)), PLASTER],
		[box(Vector3(0.28, 0.45, 0.04)), at(Vector3(0.2, 0.26, 0.41)), team],
	]
	shed += _frame(1.0, 0.04, 0.65, 0.405)
	shed += _roof(1.0, 0.8, 0.45, 0.68, SHINGLE, team)
	parts += _shift(shed, Vector3(-0.8, 0, -1.0))
	if age >= 3:
		# Citadel: low stone walls and a gateway with a flag.
		for side in [-1.39, 1.39]:
			parts.append([box(Vector3(0.12, 0.3, 2.8)), at(Vector3(side, 0.15, 0)), STONE])
			parts.append([box(Vector3(0.16, 0.05, 2.84)), at(Vector3(side, 0.32, 0)), QUOIN])
		for gx in [-0.55, 0.55]:
			parts.append([box(Vector3(0.2, 0.6, 0.2)), at(Vector3(gx, 0.3, 1.35)), STONE])
			parts.append([ball(0.08, 6, 3), at(Vector3(gx, 0.66, 1.35)), BRASS])
		parts += _flag(Vector3(1.2, 0, -1.15), team, 1.6)
	else:
		for side in [-1.39, 1.39]:
			parts.append([box(Vector3(0.05, 0.3, 2.8)), at(Vector3(side, 0.15, 0)), TIMBER])
	return _done(parts)


static func stable(team: Color) -> ArrayMesh:
	var plank := Color("7a5a3a")
	var parts: Array = [
		[box(Vector3(2.8, 0.1, 2.8)), at(Vector3(0, 0.05, 0)), Color("a88a5c")],
		[box(Vector3(2.4, 1.0, 1.6)), at(Vector3(0, 0.6, -0.4)), plank],
		[box(Vector3(0.9, 0.85, 0.06)), at(Vector3(0, 0.52, 0.41)), plank.darkened(0.2)],
		[box(Vector3(0.85, 0.06, 0.07)), at(Vector3(0, 0.52, 0.45), Vector3(0, 0, 45)), TIMBER],
		[box(Vector3(0.85, 0.06, 0.07)), at(Vector3(0, 0.52, 0.45), Vector3(0, 0, -45)), TIMBER],
		[cyl(0.3, 0.3, 0.5, 10), at(Vector3(0.9, 0.3, 0.9), Vector3(0, 0, 90)), Color("d8b860")],
		[box(Vector3(0.5, 0.25, 0.3)), at(Vector3(-1.0, 0.22, 0.85)), Color("6e5a44")],
	]
	for k in 5:
		parts.append([box(Vector3(0.06, 1.0, 0.04)), at(Vector3(-1.0 + k * 0.5, 0.6, 0.41)), TIMBER])
	for k in 7:
		parts.append([box(Vector3(0.06, 0.45, 0.06)), at(Vector3(-1.35 + k * 0.45, 0.25, 1.35)), TIMBER])
	parts.append([box(Vector3(2.8, 0.05, 0.04)), at(Vector3(0, 0.38, 1.35)), TIMBER.lightened(0.1)])
	if age >= 3:
		# Citadel: a stone footing and a louvred cupola with a weathervane.
		parts.append([box(Vector3(2.5, 0.28, 1.7)), at(Vector3(0, 0.24, -0.4)), STONE])
		parts.append([box(Vector3(0.42, 0.36, 0.42)), at(Vector3(0, 2.02, -0.4)), PLASTER])
		parts.append([box(Vector3(0.3, 0.2, 0.44)), at(Vector3(0, 2.04, -0.4)), Color("3a3028")])
		parts.append([cyl(0.0, 0.38, 0.32, 4), at(Vector3(0, 2.36, -0.4), Vector3(0, 45, 0)), SLATE[0]])
		parts += _vane(Vector3(0, 2.5, -0.4), team)
	parts += _shift(_roof(2.4, 1.6, 0.8, 1.1, SHINGLE, team), Vector3(0, 0, -0.4))
	parts += _flag(Vector3(1.3, 0, 0.6), team, 1.8)
	return _done(parts)


static func foundry(team: Color) -> ArrayMesh:
	var furnace := Color(1.0, 0.55, 0.2, 0.5)
	var parts: Array = [
		[box(Vector3(2.8, 0.15, 2.8)), at(Vector3(0, 0.07, 0)), STONE_D],
		[box(Vector3(2.3, 1.2, 1.8)), at(Vector3(0, 0.75, -0.3)), STONE],
		[box(Vector3(0.7, 0.55, 0.06)), at(Vector3(-0.4, 0.43, 0.61)), furnace],
		[box(Vector3(0.82, 0.08, 0.08)), at(Vector3(-0.4, 0.74, 0.63)), STONE_D],
		[box(Vector3(0.42, 2.6, 0.42)), at(Vector3(0.75, 1.5, -0.7)), Color("8a5a48")],
		[box(Vector3(0.5, 0.1, 0.5)), at(Vector3(0.75, 2.84, -0.7)), STONE_D],
		[box(Vector3(0.4, 0.3, 0.3)), at(Vector3(0.6, 0.25, 0.95)), Color("3a3430")],
		[cyl(0.08, 0.12, 0.8, 10), at(Vector3(-0.6, 0.15, 1.0), Vector3(0, 0, 90)), Color("a8803e")],
	]
	smoke.append(Vector3(0.75, 2.95, -0.7))
	for k in 4:
		parts.append([ball(0.09, 6, 3), at(Vector3(0.2 + (k % 2) * 0.18, 0.1 + (k / 2) * 0.15, 1.05)), Color("2e2a28")])
	if age >= 3:
		# A second, taller stack and dressed corners.
		parts.append([box(Vector3(0.34, 2.9, 0.34)), at(Vector3(-0.8, 1.65, -0.85)), Color("8a5a48")])
		parts.append([box(Vector3(0.42, 0.1, 0.42)), at(Vector3(-0.8, 3.12, -0.85)), STONE_D])
		smoke.append(Vector3(-0.8, 3.22, -0.85))
		parts += _quoins(2.3, 1.8, 0.15, 1.2, Vector3(0, 0, -0.3))
	parts += _shift(_roof(2.3, 1.8, 0.7, 1.35, SLATE, team), Vector3(0, 0, -0.3))
	parts += _banner(Vector3(0.55, 1.2, 0.62), team, 0.6)
	return _done(parts)


static func outpost(team: Color) -> ArrayMesh:
	var parts: Array = [[box(Vector3(1.4, 0.12, 1.4)), at(Vector3(0, 0.06, 0)), STONE_D]]
	for lx in [-0.45, 0.45]:
		for lz in [-0.45, 0.45]:
			parts.append([box(Vector3(0.11, 2.4, 0.11)), at(Vector3(lx * 0.9, 1.2, lz * 0.9), Vector3(lz * 4, 0, -lx * 4)), TIMBER])
	for lz in [-0.42, 0.42]:
		parts.append([box(Vector3(1.0, 0.07, 0.07)), at(Vector3(0, 1.0, lz), Vector3(0, 0, 38)), TIMBER])
		parts.append([box(Vector3(1.0, 0.07, 0.07)), at(Vector3(0, 1.0, lz), Vector3(0, 0, -38)), TIMBER])
	if age >= 3:
		# Citadel: the lower storey is walled in stone.
		parts.append([box(Vector3(1.1, 1.3, 1.1)), at(Vector3(0, 0.71, 0)), STONE])
		parts += _quoins(1.1, 1.1, 0.06, 1.3)
		parts.append([box(Vector3(0.3, 0.5, 0.04)), at(Vector3(0, 0.37, 0.56)), WOOD])
		parts.append([box(Vector3(0.06, 0.24, 0.02)), at(Vector3(0.3, 0.95, 0.56)), Color("2a2622")])
		parts.append([box(Vector3(0.06, 0.24, 0.02)), at(Vector3(-0.3, 0.95, 0.56)), Color("2a2622")])
	parts += [
		[box(Vector3(1.3, 0.1, 1.3)), at(Vector3(0, 2.2, 0)), WOOD],
		[box(Vector3(1.3, 0.4, 0.06)), at(Vector3(0, 2.45, 0.62)), WOOD.lightened(0.1)],
		[box(Vector3(1.3, 0.4, 0.06)), at(Vector3(0, 2.45, -0.62)), WOOD.lightened(0.1)],
		[box(Vector3(0.06, 0.4, 1.3)), at(Vector3(0.62, 2.45, 0)), WOOD.lightened(0.1)],
		[box(Vector3(0.06, 0.4, 1.3)), at(Vector3(-0.62, 2.45, 0)), WOOD.lightened(0.1)],
		[box(Vector3(1.32, 0.06, 0.2)), at(Vector3(0, 2.4, 0.66)), team],
	]
	for lx in [-0.6, 0.6]:
		for lz in [-0.6, 0.6]:
			parts.append([box(Vector3(0.07, 0.8, 0.07)), at(Vector3(lx, 2.85, lz)), TIMBER])
	parts.append([cyl(0.0, 1.05, 0.6, 4), at(Vector3(0, 3.5, 0), Vector3(0, 45, 0)), SHINGLE[0]])
	parts += _flag(Vector3(0, 3.6, 0), team, 0.9)
	return _done(parts)


static func station(team: Color) -> ArrayMesh:
	var parts: Array = [
		[box(Vector3(1.9, 0.3, 1.7)), at(Vector3(0, 0.15, 0)), STONE],
		[box(Vector3(1.9, 0.06, 0.4)), at(Vector3(0, 0.33, 0.7)), TIMBER],
		[box(Vector3(1.2, 0.7, 0.8)), at(Vector3(0, 0.65, -0.35)), PLASTER],
		[box(Vector3(0.3, 0.5, 0.04)), at(Vector3(0, 0.55, 0.06)), team],
		[box(Vector3(0.6, 0.16, 0.03)), at(Vector3(0, 1.06, 0.06)), Color("e0c060")],
		[cyl(0.04, 0.04, 1.2, 6), at(Vector3(0.8, 0.9, 0.75)), Color("3a3430")],
		[ball(0.09, 6, 3), at(Vector3(0.8, 1.55, 0.75)), K.AETHER],
	]
	parts += _frame(1.2, 0.3, 0.7, 0.06)
	parts += _shift(_roof(1.2, 0.8, 0.45, 1.0, SLATE, team), Vector3(0, 0, -0.35))
	for x in [-0.8, 0.8]:
		parts.append([box(Vector3(0.06, 0.8, 0.06)), at(Vector3(x, 0.7, 0.8)), TIMBER])
	parts.append([box(Vector3(1.9, 0.06, 0.5)), at(Vector3(0, 1.12, 0.65), Vector3(-10, 0, 0)), SHINGLE[2]])
	if age >= 3:
		# A platform clock on a cast post.
		parts.append([cyl(0.03, 0.04, 1.3, 6), at(Vector3(-0.8, 0.95, 0.75)), Color("3a3430")])
		parts.append([cyl(0.16, 0.16, 0.06, 12), at(Vector3(-0.8, 1.66, 0.75), Vector3(90, 0, 0)), BRASS])
		parts.append([cyl(0.13, 0.13, 0.065, 12), at(Vector3(-0.8, 1.66, 0.75), Vector3(90, 0, 0)), Color("efe6d0")])
	return _done(parts)


static func arsenal(team: Color) -> ArrayMesh:
	var parts: Array = [
		[box(Vector3(2.8, 0.15, 2.8)), at(Vector3(0, 0.07, 0)), STONE_D],
		[box(Vector3(2.4, 1.5, 1.7)), at(Vector3(0, 0.9, -0.3)), STONE],
		[box(Vector3(2.5, 0.12, 1.8)), at(Vector3(0, 1.0, -0.3)), STONE_D],
		[box(Vector3(0.8, 0.85, 0.06)), at(Vector3(0, 0.57, 0.56)), WOOD],
		[box(Vector3(0.9, 0.1, 0.1)), at(Vector3(0, 1.0, 0.58)), STONE_D],
	]
	for k in 6:
		parts.append([box(Vector3(0.24, 0.22, 0.24)), at(Vector3(-1.05 + k * 0.42, 1.76, 0.48)), STONE])
		parts.append([box(Vector3(0.24, 0.22, 0.24)), at(Vector3(-1.05 + k * 0.42, 1.76, -1.08)), STONE])
	for x in [-0.8, 0.8]:
		parts += _window(Vector3(x, 1.25, 0.56), team, 0.2, 0.3)
	for k in 5:
		parts.append([box(Vector3(0.035, 0.75, 0.035)), at(Vector3(0.62 + k * 0.13, 0.45, 0.85), Vector3(-12, 0, 0)), WOOD])
	parts.append([box(Vector3(0.72, 0.06, 0.08)), at(Vector3(0.88, 0.62, 0.9)), TIMBER])
	for p in [Vector3(-0.9, 0.1, 0.9), Vector3(-0.7, 0.1, 0.9), Vector3(-0.8, 0.1, 1.07), Vector3(-0.8, 0.26, 0.95)]:
		parts.append([ball(0.1, 6, 3), at(p), Color("2e2a28")])
	parts += _banner(Vector3(-0.55, 1.5, 0.58), team, 0.8)
	parts += _banner(Vector3(0.55, 1.5, 0.58), team, 0.8)
	if age >= 3:
		# Round corner turrets with slate caps.
		for tx in [-1.2, 1.2]:
			parts.append([cyl(0.27, 0.3, 2.1, 10), at(Vector3(tx, 1.05, 0.5)), STONE])
			parts.append([cyl(0.32, 0.32, 0.08, 10), at(Vector3(tx, 2.1, 0.5)), QUOIN])
			parts.append([cyl(0.0, 0.34, 0.55, 10), at(Vector3(tx, 2.42, 0.5)), SLATE[0]])
			parts.append([ball(0.05, 6, 3), at(Vector3(tx, 2.72, 0.5)), BRASS])
		parts += _flag(Vector3(0, 1.85, -0.3), team, 1.3)
	return _done(parts)


static func market(team: Color) -> ArrayMesh:
	var parts: Array = [[box(Vector3(2.8, 0.08, 2.8)), at(Vector3(0, 0.04, 0)), Color("b8a070")]]
	var stalls := [[Vector3(-0.8, 0, -0.75), 0.0], [Vector3(0.8, 0, -0.75), 0.0], [Vector3(0.85, 0, 0.6), -90.0]]
	if age <= 1:
		stalls.resize(2)
	for st in stalls:
		var p: Vector3 = st[0]
		var b := Basis(Vector3.UP, deg_to_rad(float(st[1])))
		var put := func(mesh: PrimitiveMesh, off: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> void:
			parts.append([mesh, Transform3D(b * Basis.from_euler(rot * PI / 180.0), p + b * off), col])
		put.call(box(Vector3(1.0, 0.42, 0.55)), Vector3(0, 0.23, 0), WOOD)
		for lx in [-0.45, 0.45]:
			put.call(box(Vector3(0.05, 1.0, 0.05)), Vector3(lx, 0.5, 0.3), TIMBER)
			put.call(box(Vector3(0.05, 1.2, 0.05)), Vector3(lx, 0.6, -0.25), TIMBER)
		for k in 4:
			put.call(box(Vector3(0.27, 0.04, 0.75)), Vector3(-0.38 + k * 0.255, 1.12, 0.02), team if k % 2 == 0 else LINEN, Vector3(-14, 0, 0))
		put.call(ball(0.08, 5, 2), Vector3(-0.25, 0.5, 0.1), Color("b8442c"))
		put.call(ball(0.08, 5, 2), Vector3(-0.08, 0.5, 0.12), Color("d8b040"))
		put.call(box(Vector3(0.2, 0.12, 0.2)), Vector3(0.25, 0.51, 0.05), Color("7a5a3a"))
	parts += [
		[cyl(0.2, 0.22, 0.4, 8), at(Vector3(-0.9, 0.2, 0.6)), WOOD],
		[cyl(0.2, 0.22, 0.4, 8), at(Vector3(-0.5, 0.2, 0.95)), WOOD],
		[box(Vector3(0.35, 0.3, 0.35)), at(Vector3(-0.1, 0.15, 1.0)), Color("8a6a44")],
	]
	if age >= 3:
		# Citadel: a fountain with a brass-topped column.
		parts += [
			[cyl(0.42, 0.45, 0.3, 12), at(Vector3(0, 0.15, 0.05)), STONE],
			[cyl(0.36, 0.36, 0.02, 12), at(Vector3(0, 0.31, 0.05)), Color("5a7a8a")],
			[cyl(0.07, 0.09, 0.8, 8), at(Vector3(0, 0.6, 0.05)), LIME],
			[cyl(0.16, 0.08, 0.08, 8), at(Vector3(0, 1.02, 0.05)), STONE],
			[ball(0.07, 6, 3), at(Vector3(0, 1.1, 0.05)), BRASS],
		]
	else:
		parts += [
			[cyl(0.3, 0.32, 0.3, 10), at(Vector3(0, 0.15, 0.05)), STONE],
			[cyl(0.24, 0.24, 0.02, 10), at(Vector3(0, 0.31, 0.05)), GLASS],
		]
	return _done(parts)


static func lodge(team: Color, tribe: int) -> ArrayMesh:
	if tribe == 1:
		var parts: Array = [
			[box(Vector3(1.8, 0.15, 1.8)), at(Vector3(0, 0.07, 0)), STONE_D],
			[box(Vector3(1.4, 0.75, 1.2)), at(Vector3(0, 0.52, 0)), STONE],
			[box(Vector3(0.4, 0.55, 0.05)), at(Vector3(0, 0.42, 0.61)), WOOD],
			[box(Vector3(0.28, 1.0, 0.28)), at(Vector3(0.45, 1.2, -0.3)), Color("7a6f66")],
			[box(Vector3(0.3, 0.2, 0.18)), at(Vector3(-0.6, 0.22, 0.78)), Color("3a3430")],
			[box(Vector3(0.12, 0.1, 0.12)), at(Vector3(-0.6, 0.37, 0.78)), Color("3a3430")],
		]
		parts += _roof(1.4, 1.2, 0.5, 0.9, [Color("5a6a3a"), Color("6a7a44"), Color("4e5c34")], team)
		parts += _flag(Vector3(-0.7, 0, 0.6), team, 1.3)
		return K.combine(parts)
	var hide := Color("c8b08a")
	var parts2: Array = [
		[cyl(0.95, 0.95, 0.08, 12), at(Vector3(0, 0.04, 0)), Color("a88a5c")],
		[cyl(0.0, 0.78, 1.6, 9), at(Vector3(0, 0.84, 0)), hide],
		[cyl(0.64, 0.7, 0.12, 9), at(Vector3(0, 0.55, 0)), team],
		[box(Vector3(0.32, 0.5, 0.04)), at(Vector3(0, 0.27, 0.6), Vector3(-25, 0, 0)), hide.darkened(0.3)],
	]
	for k in 6:
		var a := TAU * k / 6.0
		parts2.append([cyl(0.015, 0.02, 0.5, 4), at(Vector3(cos(a) * 0.08, 1.75, sin(a) * 0.08), Vector3(cos(a) * 18, 0, -sin(a) * 18)), TIMBER])
	parts2 += [
		[box(Vector3(0.05, 0.9, 0.05)), at(Vector3(0.8, 0.45, 0.5)), TIMBER],
		[box(Vector3(0.05, 0.9, 0.05)), at(Vector3(0.8, 0.45, -0.2)), TIMBER],
		[box(Vector3(0.05, 0.05, 0.75)), at(Vector3(0.8, 0.86, 0.15)), TIMBER],
		[box(Vector3(0.02, 0.4, 0.3)), at(Vector3(0.8, 0.64, 0.15)), Color("a86a3a")],
	]
	return K.combine(parts2)


static func village(tribe: int) -> ArrayMesh:
	var parts: Array = [[cyl(1.6, 1.6, 0.06, 14), at(Vector3(0, 0.03, 0)), Color("a88a5c")]]
	var spots := [Vector3(-0.7, 0, -0.6), Vector3(0.8, 0, -0.3), Vector3(-0.2, 0, 0.8)]
	for pp: Vector3 in spots:
		if tribe == 1:
			parts.append([box(Vector3(0.9, 0.55, 0.8)), at(pp + Vector3(0, 0.28, 0)), STONE])
			parts += _shift(_roof(0.9, 0.8, 0.35, 0.55, [Color("5a6a3a"), Color("6a7a44")], Color("4e5c34")), pp)
		else:
			parts.append([cyl(0.0, 0.48, 1.0, 8), at(pp + Vector3(0, 0.5, 0)), Color("c8b08a")])
			parts.append([cyl(0.4, 0.44, 0.08, 8), at(pp + Vector3(0, 0.36, 0)), Color("8e2f2c")])
	parts.append([cyl(0.2, 0.24, 0.08, 8), at(Vector3(0.3, 0.04, 0.1)), STONE_D])
	parts.append([cyl(0.0, 0.12, 0.2, 6), at(Vector3(0.3, 0.16, 0.1)), Color(1.0, 0.55, 0.2, 0.5)])
	return K.combine(parts)


# --- Walls ------------------------------------------------------------------------
## Wall pieces join up with their neighbors, straight or diagonal. variant
## bits: 0-7 connections (N, E, S, W, NE, SE, SW, NW), then post, gate, stone.
const WALL_N := 1
const WALL_E := 2
const WALL_S := 4
const WALL_W := 8
const WALL_NE := 16
const WALL_SE := 32
const WALL_SW := 64
const WALL_NW := 128
const WALL_POST := 256
const WALL_GATE := 512
const WALL_STONE := 1024
## Reach of each connection: to the edge midpoint, or to the corner.
const _WALL_DIRS := [Vector3(0, 0, -0.5), Vector3(0.5, 0, 0), Vector3(0, 0, 0.5), Vector3(-0.5, 0, 0),
	Vector3(0.5, 0, -0.5), Vector3(0.5, 0, 0.5), Vector3(-0.5, 0, 0.5), Vector3(-0.5, 0, -0.5)]
## Connections that draw the shared end log (their opposite stops short).
const _WALL_FULL := [false, true, true, false, false, true, true, false]


static func _yaw_of(v: Vector3) -> float:
	return -rad_to_deg(atan2(v.z, v.x))


static func wall_piece(variant: int, team: Color) -> ArrayMesh:
	var stone := variant & WALL_STONE != 0
	var post := variant & WALL_POST != 0
	var gate := variant & WALL_GATE != 0 and not post
	var conn := variant & 255
	var parts: Array = []
	if gate:
		# The way the wall runs through this tile.
		var axis := Vector3(1, 0, 0)
		if conn & (WALL_E | WALL_W):
			axis = Vector3(1, 0, 0)
		elif conn & (WALL_N | WALL_S):
			axis = Vector3(0, 0, 1)
		elif conn & (WALL_NE | WALL_SW):
			axis = Vector3(1, 0, -1)
		elif conn & (WALL_SE | WALL_NW):
			axis = Vector3(1, 0, 1)
		_gate(parts, axis, stone, team)
	elif stone:
		_stone_wall(parts, conn)
	else:
		_palisade(parts, conn)
	if post:
		if stone:
			parts.append([MeshKit.box(Vector3(0.56, 1.5, 0.56)), MeshKit.at(Vector3(0, 0.75, 0)), STONE_D])
			for k in 4:
				var off := Vector3(0.2 if k % 2 == 0 else -0.2, 0, 0.2 if k < 2 else -0.2)
				parts.append([MeshKit.box(Vector3(0.16, 0.16, 0.16)), MeshKit.at(off + Vector3(0, 1.58, 0)), STONE_D])
			parts.append([MeshKit.box(Vector3(0.58, 0.1, 0.58)), MeshKit.at(Vector3(0, 1.2, 0)), team])
		else:
			parts.append([MeshKit.cyl(0.15, 0.17, 1.4, 7), MeshKit.at(Vector3(0, 0.7, 0)), TIMBER])
			parts.append([MeshKit.cyl(0.0, 0.16, 0.24, 7), MeshKit.at(Vector3(0, 1.52, 0)), TIMBER])
			parts.append([MeshKit.cyl(0.175, 0.175, 0.12, 7), MeshKit.at(Vector3(0, 1.05, 0)), team])
	return MeshKit.combine(parts)


## Sharpened logs from the center out along each connection, about a sixth
## of a tile apart, with two rails behind them.
static func _palisade(parts: Array, conn: int) -> void:
	var spots: Array[Vector3] = [Vector3.ZERO]
	for d in 8:
		if conn & (1 << d) == 0:
			continue
		var v: Vector3 = _WALL_DIRS[d]
		var n := 4 if d >= 4 else 3
		var last := n if _WALL_FULL[d] else n - 1
		for k in range(1, last + 1):
			spots.append(v * (float(k) / n))
		var yaw := _yaw_of(v)
		for y in [0.35, 0.78]:
			parts.append([MeshKit.box(Vector3(v.length(), 0.06, 0.06)), MeshKit.at(v * 0.5 + Vector3(0, y, 0), Vector3(0, yaw, 0)), TIMBER])
	if conn == 0:
		spots.append(Vector3(1.0 / 6.0, 0, 0))
		spots.append(Vector3(-1.0 / 6.0, 0, 0))
	for p in spots:
		var h := 0.95 + fposmod(p.x * 7.3 + p.z * 3.1, 0.12)
		parts.append([MeshKit.cyl(0.075, 0.085, h, 5), MeshKit.at(p + Vector3(0, h * 0.5, 0)), WOOD])
		parts.append([MeshKit.cyl(0.0, 0.075, 0.18, 5), MeshKit.at(p + Vector3(0, h + 0.09, 0)), WOOD])


static func _stone_wall(parts: Array, conn: int) -> void:
	parts.append([MeshKit.box(Vector3(0.38, 1.05, 0.38)), MeshKit.at(Vector3(0, 0.525, 0)), STONE])
	if conn == 0:
		conn = WALL_E | WALL_W
	for d in 8:
		if conn & (1 << d) == 0:
			continue
		var v: Vector3 = _WALL_DIRS[d]
		var yaw := _yaw_of(v)
		var l := v.length()
		parts.append([MeshKit.box(Vector3(l, 1.05, 0.36)), MeshKit.at(v * 0.5 + Vector3(0, 0.525, 0), Vector3(0, yaw, 0)), STONE])
		parts.append([MeshKit.box(Vector3(0.14, 0.14, 0.14)), MeshKit.at(v * 0.6 + Vector3(0, 1.12, 0), Vector3(0, yaw, 0)), STONE_D])
		parts.append([MeshKit.box(Vector3(l + 0.02, 0.04, 0.38)), MeshKit.at(v * 0.5 + Vector3(0, 0.5, 0), Vector3(0, yaw, 0)), STONE_D])


## A plank gate spanning the tile along `axis` (straight or diagonal), with
## iron bands and a team-colored lintel.
static func _gate(parts: Array, axis: Vector3, stone: bool, team: Color) -> void:
	var span := axis.length()
	var yaw := _yaw_of(axis)
	var r := Vector3(0, yaw, 0)
	var door := Color("5a3a22")
	parts.append([MeshKit.box(Vector3(span * 0.98, 0.9, 0.1)), MeshKit.at(Vector3(0, 0.47, 0), r), door])
	for y in [0.25, 0.7]:
		parts.append([MeshKit.box(Vector3(span * 0.99, 0.07, 0.13)), MeshKit.at(Vector3(0, y, 0), r), Color("3a3532")])
	parts.append([MeshKit.box(Vector3(0.03, 0.9, 0.12)), MeshKit.at(Vector3(0, 0.47, 0), r), Color("3a2616")])
	parts.append([MeshKit.box(Vector3(span, 0.14, 0.2)), MeshKit.at(Vector3(0, 1.22, 0), r), STONE if stone else TIMBER])
	parts.append([MeshKit.box(Vector3(span * 0.9, 0.06, 0.21)), MeshKit.at(Vector3(0, 1.32, 0), r), team])


static func building_mesh(type: int, team: Color) -> ArrayMesh:
	match type:
		Defs.B_WALL:
			return wall_piece(WALL_E | WALL_W | WALL_POST, team)
		Defs.B_TOWN_HALL:
			return town_hall(team)
		Defs.B_HOUSE:
			return house(team)
		Defs.B_BARRACKS:
			return barracks(team)
		Defs.B_MILL:
			return mill(team)
		Defs.B_PLANTATION:
			return plantation(team)
		Defs.B_STABLE:
			return stable(team)
		Defs.B_FOUNDRY:
			return foundry(team)
		Defs.B_OUTPOST:
			return outpost(team)
		Defs.B_STATION:
			return station(team)
		Defs.B_ARSENAL:
			return arsenal(team)
		Defs.B_MARKET:
			return market(team)
	return null
