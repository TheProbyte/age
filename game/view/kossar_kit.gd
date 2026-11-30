class_name KossarKit
extends RefCounted
## Kossar Hosts architecture. In the first Age the Host lives in felt yurts;
## from the second it raises log halls with carved, whitewashed gables,
## painted window frames and plank roofs; in the third the halls gain upper
## floors, galleries, tented watchtowers and roofs of silvered aspen shingle.

const K := preload("res://view/mesh_kit.gd")
const M := preload("res://view/mesh_kit2.gd")

const GROUND := Color("a88a5c")
const LOG := Color("7a5a3c")
const LOG_L := Color("8a6946")
const LOG_D := Color("4e3a28")
const BOARD := Color("5e4632")
const CARVE := Color("e8dcc0") ## whitewashed carving
const RED := Color("8e2f2c")
const DOOR := Color("a8452c")
const CLAY := Color("8a5a48")
const FELT := Color("d6c8aa")
const FELT_ROOF := [Color("cdbd9c"), Color("c2b190"), Color("d6c8aa")]
const PLANKS := [Color("6e5236"), Color("7a5c3e"), Color("634a32")]
const ASPEN := [Color("9a958a"), Color("a7a296"), Color("8e897e")]


static func cyl(t: float, b: float, h: float, s: int = 8) -> CylinderMesh:
	return K.cyl(t, b, h, s)


static func ball(r: float, s: int = 8, rings: int = 4) -> SphereMesh:
	return K.ball(r, s, rings)


static func box(v: Vector3) -> BoxMesh:
	return K.box(v)


static func at(p: Vector3, r: Vector3 = Vector3.ZERO, s: Vector3 = Vector3.ONE) -> Transform3D:
	return K.at(p, r, s)


## Roofing for the Age: felt, then planks, then aspen shingle.
static func _pal(age: int) -> Array:
	return FELT_ROOF if age <= 1 else (PLANKS if age == 2 else ASPEN)


# --- Pieces -----------------------------------------------------------------------

## A felt yurt with lattice bands, a ribbed roof, a crown and a painted door.
static func _yurt(r: float, h: float, pos: Vector3, team: Color, smoke: bool = false) -> Array:
	var out: Array = [
		[cyl(r, r * 1.02, h, 14), at(pos + Vector3(0, h * 0.5, 0)), FELT],
		[cyl(r * 1.015, r * 1.015, h * 0.12, 14), at(pos + Vector3(0, h * 0.25, 0)), team],
		[cyl(r * 1.015, r * 1.015, h * 0.06, 14), at(pos + Vector3(0, h * 0.82, 0)), RED],
		[cyl(0.0, r * 1.12, r * 0.6, 14), at(pos + Vector3(0, h + r * 0.3, 0)), Color("bfae8c")],
		[cyl(r * 0.2, r * 0.24, r * 0.1, 10), at(pos + Vector3(0, h + r * 0.58, 0)), M.WOOD],
		[box(Vector3(r * 0.42, h * 0.72, 0.05)), at(pos + Vector3(0, h * 0.36, r * 0.99)), DOOR],
		[box(Vector3(r * 0.5, 0.05, 0.06)), at(pos + Vector3(0, h * 0.74, r * 1.0)), M.BRASS],
	]
	for k in 8:
		var a := TAU * k / 8.0
		var d := Vector3(cos(a), 0, sin(a))
		out.append([box(Vector3(0.025, 0.02, r * 1.1)), Transform3D(Basis(Vector3.UP, -a + PI * 0.5) * Basis(Vector3.RIGHT, 0.5),
			pos + d * r * 0.55 + Vector3(0, h + r * 0.3, 0)), M.WOOD])
	if smoke:
		M.smoke.append(pos + Vector3(0, h + r * 0.66, 0))
	return out


## A horsetail standard: a pole with a brass tip, a black tail and a pennant.
static func _horsetail(pos: Vector3, team: Color, h: float = 2.3) -> Array:
	return [
		[cyl(0.03, 0.03, h, 5), at(pos + Vector3(0, h * 0.5, 0)), M.WOOD],
		[cyl(0.0, 0.08, 0.2, 5), at(pos + Vector3(0, h + 0.1, 0)), M.BRASS],
		[cyl(0.11, 0.025, 0.55, 6), at(pos + Vector3(0, h - 0.28, 0)), Color("3a2c22")],
		M._flag_cloth(Vector3(0.42, 0.3, 0.02), pos + Vector3(0.23, h - 0.7, 0), team, pos.x),
	]


## Log walls: courses of round logs that cross and stick out at the corners,
## on a footprint w by d centred on c (c.y is where the bottom log rests).
static func _logs(w: float, d: float, h: float, c: Vector3) -> Array:
	var r := 0.06
	var n := maxi(int(h / (r * 2.05)), 2)
	var step := h / n
	var out: Array = [[box(Vector3(w - 0.05, h, d - 0.05)), at(c + Vector3(0, h * 0.5, 0)), LOG_D]]
	for i in n:
		var y := step * (i + 0.5)
		var col: Color = LOG if i % 2 == 0 else LOG_L
		for s: float in [-1.0, 1.0]:
			out.append([cyl(r, r, w + 0.2, 6), at(c + Vector3(0, y, s * (d * 0.5 - r * 0.3)), Vector3(0, 0, 90)), col])
			if i < n - 1:
				out.append([cyl(r, r, d + 0.2, 6), at(c + Vector3(s * (w * 0.5 - r * 0.3), y + step * 0.5, 0), Vector3(90, 0, 0)),
					LOG_L if i % 2 == 0 else LOG])
	return out


## A steep plank roof (ridge along X) with whitewashed carved bargeboards and
## a fringe of pendants, a hanging "towel" board under each apex and a carved
## horse-head finial at each end of the ridge log.
static func _carved_roof(w: float, d: float, h: float, base_y: float, pal: Array, team: Color) -> Array:
	var out: Array = M._roof(w, d, h, base_y, pal, BOARD)
	var half := d * 0.5
	var ov := 0.16
	var ang := atan2(h, half)
	var run := half + ov
	var drop := h + ov * h / half
	var eave := base_y - ov * h / half
	var slope := sqrt(run * run + drop * drop)
	for gx: float in [-1.0, 1.0]:
		var x := gx * (w * 0.5 + 0.17)
		for side: float in [-1.0, 1.0]:
			var b := Basis(Vector3.RIGHT, ang * side)
			out.append([box(Vector3(0.045, 0.13, slope + 0.08)), Transform3D(b, Vector3(x, eave + drop * 0.5 - 0.02, side * run * 0.5)), CARVE])
			for k in 3:
				var t := (k + 1) / 4.0
				out.append([box(Vector3(0.035, 0.08, 0.05)), at(Vector3(x, eave + drop * t - 0.11, side * run * (1.0 - t))), team])
		out.append([box(Vector3(0.04, h * 0.5, 0.13)), at(Vector3(x, base_y + h * 0.72, 0)), CARVE])
		out.append([box(Vector3(0.045, 0.09, 0.18)), at(Vector3(x, base_y + h * 0.45, 0)), team])
		# The ridge log ends in a horse's head reaching out past the gable.
		out.append([box(Vector3(0.34, 0.08, 0.075)), at(Vector3(x + gx * 0.1, base_y + h + 0.15, 0), Vector3(0, 0, gx * 38)), CARVE])
		out.append([box(Vector3(0.15, 0.08, 0.065)), at(Vector3(x + gx * 0.27, base_y + h + 0.27, 0), Vector3(0, 0, -gx * 25)), CARVE])
	out.append([cyl(0.07, 0.07, w + 0.42, 6), at(Vector3(0, base_y + h + 0.06, 0), Vector3(0, 0, 90)), LOG])
	return out


## A window in a carved, whitewashed frame with a pointed cap, a sill and
## painted shutters, on a wall facing +Z.
static func _cwin(p: Vector3, team: Color, w: float = 0.24, h: float = 0.28) -> Array:
	var out: Array = [
		[box(Vector3(w + 0.12, h + 0.1, 0.04)), at(p), CARVE],
		[box(Vector3(w, h, 0.05)), at(p + Vector3(0, 0, 0.006)), M.GLASS],
		[box(Vector3(0.02, h, 0.056)), at(p + Vector3(0, 0, 0.01)), CARVE],
		[box(Vector3(w * 0.5, h + 0.04, 0.03)), at(p + Vector3(-w * 0.82, 0, 0.012)), team],
		[box(Vector3(w * 0.5, h + 0.04, 0.03)), at(p + Vector3(w * 0.82, 0, 0.012)), team],
		[box(Vector3(w + 0.22, 0.04, 0.08)), at(p + Vector3(0, -h * 0.5 - 0.07, 0.02)), CARVE],
	]
	out += M._tri(w + 0.22, 0.15, 0.045, p + Vector3(0, h * 0.5 + 0.05, 0.004), CARVE)
	return out


## A painted plank door in a carved frame, its sill at p (wall facing +Z).
static func _door(p: Vector3, team: Color, w: float = 0.42, h: float = 0.62) -> Array:
	var out: Array = [
		[box(Vector3(w + 0.12, h + 0.06, 0.04)), at(p + Vector3(0, h * 0.5 + 0.03, 0)), CARVE],
		[box(Vector3(w, h, 0.05)), at(p + Vector3(0, h * 0.5, 0.006)), DOOR],
		[box(Vector3(0.025, h, 0.056)), at(p + Vector3(0, h * 0.5, 0.01)), LOG_D],
		[box(Vector3(w * 0.8, 0.05, 0.058)), at(p + Vector3(0, h * 0.7, 0.012)), team],
	]
	out += M._tri(w + 0.24, 0.2, 0.045, p + Vector3(0, h + 0.06, 0.004), CARVE)
	return out


## A log hall on a stone footing: walls, a door and carved windows on the
## front (+Z), a carved roof, and a clay chimney. Two floors get a gallery
## over the door. gable_front turns the ridge to run front to back, so the
## carved gable faces the street.
static func _hall(c: Vector3, w: float, d: float, h: float, team: Color, pal: Array, floors: int = 1,
		door_dx: float = 0.0, gable_front: bool = false, chimney: bool = true) -> Array:
	var foot := 0.16
	var out: Array = [[box(Vector3(w + 0.22, foot, d + 0.22)), at(c + Vector3(0, foot * 0.5, 0)), M.STONE_D]]
	out += _logs(w, d, h, c + Vector3(0, foot, 0))
	var fz := c.z + d * 0.5 + 0.07
	var dh := minf(0.62, h * 0.8)
	if door_dx < 50.0:
		out += _door(Vector3(c.x + door_dx, c.y + foot, fz), team, 0.42, dh)
	var per := h / floors
	var nwin := maxi(int(w / 0.62), 1)
	for f in floors:
		var y := c.y + foot + per * (f + 0.55) + (0.04 if floors == 1 else 0.0)
		for k in nwin:
			var x := (k - (nwin - 1) * 0.5) * (w / nwin)
			if f == 0 and door_dx < 50.0 and absf(x - door_dx) < 0.42:
				continue
			out += _cwin(Vector3(c.x + x, y, fz), team, 0.22, minf(0.28, per * 0.42))
	if floors >= 2:
		# A gallery with a carved rail over the door.
		var by := c.y + foot + per
		var gw := minf(w * 0.6, 1.6)
		out.append([box(Vector3(gw, 0.05, 0.36)), at(Vector3(c.x + door_dx, by, fz + 0.16)), BOARD])
		out.append([box(Vector3(gw, 0.04, 0.04)), at(Vector3(c.x + door_dx, by + 0.26, fz + 0.32)), CARVE])
		for k in 6:
			out.append([box(Vector3(0.03, 0.24, 0.03)), at(Vector3(c.x + door_dx - gw * 0.5 + 0.04 + k * (gw - 0.08) / 5.0, by + 0.14, fz + 0.32)), CARVE])
		for sx: float in [-1.0, 1.0]:
			out.append([box(Vector3(0.07, by - c.y, 0.07)), at(Vector3(c.x + door_dx + sx * (gw * 0.5 - 0.04), c.y + (by - c.y) * 0.5, fz + 0.3)), LOG])
	var top := foot + h
	var rh: float
	if gable_front:
		rh = w * 0.62
		var roof := _carved_roof(d, w, rh, top, pal, team)
		var turn := Basis(Vector3.UP, PI * 0.5)
		for pp: Array in roof:
			out.append([pp[0], Transform3D(turn * pp[1].basis, c + turn * pp[1].origin), pp[2]])
		# A small attic window in the carved gable.
		out += _cwin(Vector3(c.x, c.y + top + rh * 0.3, c.z + d * 0.5 + 0.06), team, 0.16, 0.18)
	else:
		rh = d * 0.62
		out += M._shift(_carved_roof(w, d, rh, top, pal, team), c)
	if chimney:
		var cx := c.x + (w * 0.28 if not gable_front else w * 0.2)
		var cz := c.z - (d * 0.18 if not gable_front else d * 0.25)
		var ctop := top + rh + 0.28
		out.append([box(Vector3(0.22, ctop - top + 0.2, 0.22)), at(Vector3(cx, c.y + (top - 0.2 + ctop) * 0.5, cz)), CLAY])
		out.append([box(Vector3(0.28, 0.06, 0.28)), at(Vector3(cx, c.y + ctop, cz)), M.STONE_D])
		M.smoke.append(Vector3(cx, c.y + ctop + 0.08, cz))
	return out


## A log watchtower: a log crib, an open lookout with corner posts and a
## carved rail, a tented roof, a brass spike and a horsetail.
static func _tower(p: Vector3, w: float, h: float, team: Color, pal: Array) -> Array:
	var out: Array = [[box(Vector3(w + 0.16, 0.14, w + 0.16)), at(p + Vector3(0, 0.07, 0)), M.STONE_D]]
	out += _logs(w, w, h, p + Vector3(0, 0.14, 0))
	var y := p.y + 0.14 + h
	var ww := w + 0.3
	out.append([box(Vector3(ww, 0.07, ww)), at(Vector3(p.x, y + 0.035, p.z)), BOARD])
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			out.append([box(Vector3(0.07, 0.55, 0.07)), at(Vector3(p.x + sx * (ww * 0.5 - 0.04), y + 0.32, p.z + sz * (ww * 0.5 - 0.04))), LOG])
		out.append([box(Vector3(ww, 0.05, 0.04)), at(Vector3(p.x, y + 0.24, p.z + sx * (ww * 0.5 - 0.03))), CARVE])
		out.append([box(Vector3(0.04, 0.05, ww)), at(Vector3(p.x + sx * (ww * 0.5 - 0.03), y + 0.24, p.z)), CARVE])
	# Slit windows in the crib.
	for f in 4:
		var bs := Basis(Vector3.UP, f * PI * 0.5)
		out.append([box(Vector3(0.07, 0.24, 0.03)), Transform3D(bs, Vector3(p.x, y - h * 0.35, p.z) + bs * Vector3(0, 0, w * 0.5 + 0.07)), Color("2a2622")])
	var rr := ww * 0.78
	out.append([cyl(0.0, rr, ww * 0.85, 4), at(Vector3(p.x, y + 0.6 + ww * 0.425, p.z), Vector3(0, 45, 0)), pal[0]])
	out.append([cyl(rr * 1.02, rr * 1.02, 0.05, 4), at(Vector3(p.x, y + 0.6, p.z), Vector3(0, 45, 0)), team])
	out += _horsetail(Vector3(p.x, y + 0.6 + ww * 0.8, p.z), team, 0.9)
	return out


## Kossar rugs laid out on the ground, with a border.
static func _rug(p: Vector3, size: Vector2, col: Color, border: Color, yaw: float = 0.0) -> Array:
	var b := Basis(Vector3.UP, deg_to_rad(yaw))
	return [
		[box(Vector3(size.x, 0.02, size.y)), Transform3D(b, p + Vector3(0, 0.09, 0)), border],
		[box(Vector3(size.x - 0.12, 0.025, size.y - 0.12)), Transform3D(b, p + Vector3(0, 0.095, 0)), col],
		[box(Vector3(size.x * 0.3, 0.03, size.y * 0.3)), Transform3D(b * Basis(Vector3.UP, PI * 0.25), p + Vector3(0, 0.1, 0)), border],
	]


static func _woodpile(p: Vector3) -> Array:
	var out: Array = []
	for k in 5:
		out.append([cyl(0.055, 0.055, 0.45, 6), at(p + Vector3(0, 0.06 + (k / 3) * 0.1, (k % 3) * 0.11 - 0.11 + (k / 3) * 0.055), Vector3(0, 0, 90)), Color("8a6440")])
	return out


static func _rack(p: Vector3, n: int = 4) -> Array:
	var out: Array = []
	for k in n:
		out.append([box(Vector3(0.035, 0.9, 0.035)), at(p + Vector3(k * 0.16, 0.45, 0), Vector3(-12, 0, 0)), M.WOOD])
		out.append([cyl(0.0, 0.03, 0.12, 4), at(p + Vector3(k * 0.16, 0.95, 0.1)), M.STEEL])
	out.append([box(Vector3(n * 0.16 + 0.1, 0.05, 0.06)), at(p + Vector3((n - 1) * 0.08, 0.65, 0.04)), M.TIMBER])
	return out


# --- Buildings --------------------------------------------------------------------

## The Kossar building for an Age, or null where the shared Aurelian model
## serves (walls, lodges, villages, Well Towers).
static func building(type: int, team: Color, age: int) -> ArrayMesh:
	var pal := _pal(age)
	match type:
		Defs.B_TOWN_HALL:
			var parts: Array = [[cyl(1.9, 1.9, 0.08, 16), at(Vector3(0, 0.04, 0)), GROUND]]
			if age <= 1:
				parts += _yurt(1.25, 1.1, Vector3(0, 0, -0.2), team, true) + _yurt(0.55, 0.6, Vector3(1.2, 0, 1.0), team)
				parts += _yurt(0.5, 0.55, Vector3(-1.3, 0, 0.9), team) + _horsetail(Vector3(0.6, 0, 1.4), team)
				parts += _horsetail(Vector3(-0.4, 0, 1.5), team)
				parts.append([box(Vector3(0.9, 0.05, 0.6)), at(Vector3(0.1, 0.07, 1.25)), RED])
			elif age == 2:
				parts += _hall(Vector3(-0.2, 0, -0.45), 2.6, 1.5, 1.05, team, pal)
				parts += _yurt(0.5, 0.55, Vector3(1.35, 0, 1.15), team)
				parts += _horsetail(Vector3(-1.1, 0, 1.2), team) + _horsetail(Vector3(0.6, 0, 1.4), team)
				parts += _rug(Vector3(-0.2, 0, 0.75), Vector2(1.1, 0.7), RED, team)
			else:
				parts += _hall(Vector3(-0.3, 0, -0.45), 2.6, 1.6, 1.75, team, pal, 2)
				parts += _tower(Vector3(1.4, 0, -0.95), 0.72, 2.5, team, pal)
				parts += _yurt(0.45, 0.5, Vector3(1.35, 0, 1.2), team)
				parts += _horsetail(Vector3(-1.4, 0, 1.25), team, 2.7) + _horsetail(Vector3(0.75, 0, 1.45), team, 2.7)
				parts += _rug(Vector3(-0.3, 0, 0.85), Vector2(1.3, 0.7), RED, team)
			return K.combine(parts)
		Defs.B_HOUSE:
			var parts: Array = [[cyl(1.0, 1.0, 0.05, 12), at(Vector3(0, 0.02, 0)), GROUND]]
			if age <= 1:
				parts += _yurt(0.7, 0.6, Vector3.ZERO, team, true)
			else:
				var tall := age >= 3
				parts += _hall(Vector3(-0.05, 0, -0.1), 1.15, 1.25, 0.72 if tall else 0.6, team, pal, 1, -0.25, true)
				parts += _woodpile(Vector3(0.72, 0, 0.35))
				if tall:
					# A fenced front garden and a bench by the door.
					for k in 5:
						parts.append([box(Vector3(0.04, 0.28, 0.04)), at(Vector3(-0.8 + k * 0.2, 0.14, 0.88)), Color("8a6a44")])
					parts.append([box(Vector3(0.84, 0.035, 0.03)), at(Vector3(-0.4, 0.22, 0.88)), CARVE])
					parts.append([box(Vector3(0.4, 0.05, 0.14)), at(Vector3(0.3, 0.2, 0.68)), BOARD])
			return K.combine(parts)
		Defs.B_BARRACKS:
			var parts: Array = [[cyl(1.4, 1.4, 0.05, 14), at(Vector3(0, 0.02, 0)), GROUND]]
			if age <= 1:
				parts += _yurt(0.95, 0.85, Vector3(-0.3, 0, -0.3), team) + _horsetail(Vector3(1.0, 0, 0.9), team)
				parts += _rack(Vector3(0.55, 0, -0.7))
			else:
				parts += _hall(Vector3(-0.15, 0, -0.45), 2.2, 1.15, 0.85, team, pal, 1, 0.0, false, false)
				parts += _rack(Vector3(-1.1, 0, 0.6), 5)
				if age >= 3:
					parts += _tower(Vector3(1.0, 0, 0.75), 0.58, 1.7, team, pal)
				else:
					parts += _horsetail(Vector3(1.0, 0, 0.9), team)
				# A practice post wrapped in straw.
				parts.append([box(Vector3(0.06, 0.7, 0.06)), at(Vector3(0.2, 0.35, 0.85)), M.TIMBER])
				parts.append([cyl(0.1, 0.1, 0.36, 8), at(Vector3(0.2, 0.55, 0.85)), Color("c8b070")])
			return K.combine(parts)
		Defs.B_STABLE:
			var parts: Array = [[cyl(1.4, 1.4, 0.05, 14), at(Vector3(0, 0.02, 0)), GROUND]]
			for k in 12:
				var a := TAU * k / 12.0
				var pp := Vector3(cos(a) * 1.3, 0, sin(a) * 1.3)
				parts.append([box(Vector3(0.06, 0.6, 0.06)), at(pp + Vector3(0, 0.3, 0)), M.TIMBER])
				parts.append([box(Vector3(0.7, 0.05, 0.05)), Transform3D(Basis(Vector3.UP, -a + PI * 0.5 - TAU / 24.0),
					Vector3(cos(a + TAU / 24.0), 0, sin(a + TAU / 24.0)) * 1.27 + Vector3(0, 0.45, 0)), M.TIMBER])
			if age <= 1:
				parts += _yurt(0.55, 0.55, Vector3(-0.4, 0, -0.4), team)
			else:
				parts += _hall(Vector3(-0.2, 0, -0.42), 1.35, 0.75, 0.7, team, pal, 1, 0.0, false, false)
				if age >= 3:
					parts += _horsetail(Vector3(0.75, 0, -0.55), team)
			parts.append([cyl(0.3, 0.3, 0.45, 10), at(Vector3(0.5, 0.25, 0.45), Vector3(0, 0, 90)), Color("d8b860")])
			parts.append([box(Vector3(0.6, 0.14, 0.2)), at(Vector3(-0.35, 0.12, 0.6)), BOARD])
			return K.combine(parts)
		Defs.B_FOUNDRY:
			var parts: Array = [[cyl(1.4, 1.4, 0.05, 14), at(Vector3(0, 0.02, 0)), Color("8d877a")]]
			if age >= 3:
				parts += _hall(Vector3(-0.45, 0, -0.45), 1.5, 1.05, 0.85, team, pal, 1, 0.0, false, false)
			else:
				parts += _yurt(0.8, 0.75, Vector3(-0.4, 0, -0.3), team)
			parts += [
				[box(Vector3(0.8, 0.7, 0.7)), at(Vector3(0.65, 0.35, 0.3)), M.STONE],
				[box(Vector3(0.3, 2.0, 0.3)), at(Vector3(0.78, 1.25, 0.05)), CLAY],
				[box(Vector3(0.36, 0.06, 0.36)), at(Vector3(0.78, 2.27, 0.05)), M.STONE_D],
				[box(Vector3(0.4, 0.3, 0.04)), at(Vector3(0.65, 0.3, 0.66)), Color(1.0, 0.55, 0.2, 0.5)],
				[cyl(0.07, 0.1, 0.7, 8), at(Vector3(-0.3, 0.25, 1.0), Vector3(90, 0, 0)), Color("8a6a3a")],
				[box(Vector3(0.22, 0.16, 0.12)), at(Vector3(0.1, 0.3, 0.85)), Color("3a3430")],
				[box(Vector3(0.1, 0.22, 0.08)), at(Vector3(0.1, 0.11, 0.85)), Color("3a3430")],
			]
			M.smoke.append(Vector3(0.78, 2.36, 0.05))
			return K.combine(parts)
		Defs.B_MILL:
			# A log mill: the sail hub sits where MeshKit.mill_blades expects it.
			var parts: Array = [
				[cyl(1.3, 1.35, 0.1, 12), at(Vector3(0, 0.05, 0)), Color("b8a070")],
				[box(Vector3(1.5, 0.2, 1.5)), at(Vector3(0, 0.1, 0)), M.STONE_D],
				[box(Vector3(0.3, 0.3, 0.12)), at(Vector3(0, 1.65, 0.72)), BOARD],
				[cyl(0.06, 0.06, 0.3, 6), at(Vector3(0, 1.65, 0.85), Vector3(90, 0, 0)), M.TIMBER],
			]
			parts += _logs(1.3, 1.3, 1.75, Vector3(0, 0.2, 0))
			parts += _door(Vector3(0.35, 0.2, 0.72), team, 0.36, 0.55)
			parts += _cwin(Vector3(-0.35, 1.1, 0.72), team, 0.18, 0.22)
			if age <= 1:
				parts += M._roof(1.3, 1.3, 0.7, 1.95, pal, RED)
			else:
				parts += _carved_roof(1.3, 1.3, 0.7, 1.95, pal, team)
			for k in 4:
				parts.append([ball(0.14, 6, 3), at(Vector3(-0.75 - (k % 2) * 0.24, 0.2, 0.75 + k * 0.1), Vector3.ZERO, Vector3(1, 1.2, 1)), Color("d8c8a0")])
			if age >= 3:
				var shed := _logs(0.7, 0.6, 0.5, Vector3(0, 0.0, 0)) + M._roof(0.7, 0.6, 0.35, 0.5, pal, team)
				parts += M._shift(shed, Vector3(-1.0, 0, -0.65))
				parts += _horsetail(Vector3(0.95, 0, -0.85), team)
			return K.combine(parts)
		Defs.B_PLANTATION:
			var parts: Array = [[box(Vector3(2.8, 0.08, 2.8)), at(Vector3(0, 0.04, 0)), Color("6e5236")]]
			for row in 5:
				var z := -0.2 + row * 0.33
				parts.append([box(Vector3(2.3, 0.06, 0.16)), at(Vector3(0.15, 0.1, z)), Color("5a4430")])
				for k in 6:
					var x := -0.95 + k * 0.42
					parts.append([ball(0.13, 6, 3), at(Vector3(x, 0.22, z), Vector3.ZERO, Vector3(1, 1.4, 1)), Color("5f7f3a")])
					if (k + row) % 2 == 0:
						parts.append([ball(0.045, 4, 2), at(Vector3(x + 0.05, 0.34, z + 0.03)), Color("e8e2d2")])
			if age <= 1:
				parts += _yurt(0.5, 0.5, Vector3(-0.8, 0, -1.0), team)
			else:
				parts += _hall(Vector3(-0.75, 0, -1.0), 1.0, 0.65, 0.55, team, pal, 1, 0.0, false, false)
			# Wattle fences down the sides.
			for side: float in [-1.39, 1.39]:
				parts.append([box(Vector3(0.06, 0.32, 2.8)), at(Vector3(side, 0.16, 0)), Color("8a7050")])
			if age >= 3:
				parts += _horsetail(Vector3(1.2, 0, -1.15), team, 1.8)
			return K.combine(parts)
		Defs.B_OUTPOST:
			var parts: Array = []
			if age <= 1:
				parts += _tower(Vector3.ZERO, 0.85, 1.3, team, pal)
			else:
				parts += _tower(Vector3.ZERO, 0.95, 1.75 if age == 2 else 2.0, team, pal)
			return K.combine(parts)
		Defs.B_STATION:
			var parts: Array = [
				[box(Vector3(1.9, 0.3, 1.7)), at(Vector3(0, 0.15, 0)), M.STONE],
				[box(Vector3(1.9, 0.06, 0.4)), at(Vector3(0, 0.33, 0.7)), BOARD],
				[cyl(0.04, 0.04, 1.2, 6), at(Vector3(0.8, 0.9, 0.75)), Color("3a3430")],
				[ball(0.09, 6, 3), at(Vector3(0.8, 1.55, 0.75)), K.AETHER],
			]
			parts += _hall(Vector3(-0.1, 0.3, -0.35), 1.25, 0.8, 0.62, team, pal, 1, 0.0, false, false)
			return K.combine(parts)
		Defs.B_ARSENAL:
			var parts: Array = [
				[box(Vector3(2.8, 0.15, 2.8)), at(Vector3(0, 0.07, 0)), M.STONE_D],
				[box(Vector3(2.3, 0.65, 1.45)), at(Vector3(0, 0.47, -0.35)), M.STONE],
				[box(Vector3(0.7, 0.55, 0.05)), at(Vector3(0, 0.42, 0.39)), DOOR],
				[box(Vector3(0.8, 0.07, 0.07)), at(Vector3(0, 0.72, 0.4)), M.STONE_D],
			]
			parts += _hall(Vector3(0, 0.7, -0.35), 2.2, 1.35, 0.6, team, pal, 1, 99.0, false, false)
			parts += _rack(Vector3(0.55, 0, 0.75), 4)
			for p in [Vector3(-0.9, 0.1, 0.9), Vector3(-0.7, 0.1, 0.9), Vector3(-0.8, 0.1, 1.07), Vector3(-0.8, 0.26, 0.95)]:
				parts.append([ball(0.1, 6, 3), at(p), Color("2e2a28")])
			if age >= 3:
				parts += _tower(Vector3(1.1, 0, -1.05), 0.5, 1.6, team, pal)
			else:
				parts += _horsetail(Vector3(-1.1, 0, 0.75), team)
			return K.combine(parts)
		Defs.B_MARKET:
			var parts: Array = [[box(Vector3(2.8, 0.08, 2.8)), at(Vector3(0, 0.04, 0)), Color("b8a070")]]
			parts += _rug(Vector3(0.05, 0, 0.3), Vector2(0.9, 0.6), RED, team, 10.0)
			parts += _rug(Vector3(-0.1, 0, 1.05), Vector2(0.7, 0.5), team, CARVE, -15.0)
			var stalls := [[Vector3(-0.8, 0, -0.75), 0.0], [Vector3(0.85, 0, -0.7), 0.0], [Vector3(0.95, 0, 0.6), -90.0]]
			if age <= 1:
				stalls.resize(2)
			for st: Array in stalls:
				var p: Vector3 = st[0]
				var b := Basis(Vector3.UP, deg_to_rad(float(st[1])))
				var put := func(mesh: PrimitiveMesh, off: Vector3, col: Color, rot: Vector3 = Vector3.ZERO) -> void:
					parts.append([mesh, Transform3D(b * Basis.from_euler(rot * PI / 180.0), p + b * off), col])
				put.call(box(Vector3(0.95, 0.38, 0.5)), Vector3(0, 0.21, 0), BOARD)
				for lx: float in [-0.45, 0.45]:
					put.call(box(Vector3(0.05, 1.0, 0.05)), Vector3(lx, 0.5, 0.3), M.TIMBER)
					put.call(box(Vector3(0.05, 1.2, 0.05)), Vector3(lx, 0.6, -0.25), M.TIMBER)
				# A felt awning striped in the team's color, with a red fringe.
				for k in 3:
					put.call(box(Vector3(0.34, 0.04, 0.78)), Vector3(-0.34 + k * 0.34, 1.12, 0.02), FELT if k == 1 else team, Vector3(-14, 0, 0))
				put.call(box(Vector3(1.02, 0.09, 0.03)), Vector3(0, 1.14, 0.41), RED)
				put.call(box(Vector3(0.6, 0.03, 0.34)), Vector3(0, 0.41, 0.05), [RED, team][int(p.x > 0)])
				put.call(ball(0.08, 5, 2), Vector3(-0.25, 0.48, 0.1), Color("b8442c"))
				put.call(box(Vector3(0.2, 0.12, 0.2)), Vector3(0.25, 0.48, 0.05), Color("7a5a3a"))
			if age >= 3:
				# A small log trading house on the west side, facing the stalls.
				var turn := Basis(Vector3.UP, PI * 0.5)
				for pp: Array in _hall(Vector3.ZERO, 1.0, 0.75, 0.6, team, pal, 1, 0.0, true, false):
					parts.append([pp[0], Transform3D(turn * pp[1].basis, turn * pp[1].origin + Vector3(-1.0, 0, 0.45)), pp[2]])
			else:
				parts += _yurt(0.45, 0.5, Vector3(-0.95, 0, 0.75), team)
			parts += [
				[cyl(0.2, 0.22, 0.4, 8), at(Vector3(0.1, 0.2, 1.1)), M.WOOD],
				[box(Vector3(0.35, 0.3, 0.35)), at(Vector3(0.5, 0.15, 1.15), Vector3(0, 25, 0)), Color("8a6a44")],
			]
			return K.combine(parts)
	return null
