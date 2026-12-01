class_name SceneryKit
extends RefCounted
## Low-poly scenery meshes for the land: extra trees per biome and the small
## ground cover (ferns, tall grass, shrubs, snow drifts, fences). Purely
## visual: the sim never sees any of it.

const K := preload("res://view/mesh_kit.gd")


## Verdant oak: a thick trunk and a broad, lumpy crown.
static func oak() -> ArrayMesh:
	var bark := Color("5a3f2a")
	return K.combine([
		[K.cyl(0.09, 0.15, 0.6, 6), K.at(Vector3(0, 0.3, 0)), bark],
		[K.box(Vector3(0.06, 0.32, 0.06)), K.at(Vector3(0.12, 0.62, 0), Vector3(0, 0, -38)), bark],
		[K.box(Vector3(0.06, 0.3, 0.06)), K.at(Vector3(-0.1, 0.64, 0.05), Vector3(0, 0, 34)), bark],
		[K.ball(0.44, 7, 4), K.at(Vector3(0, 0.98, 0), Vector3.ZERO, Vector3(1.3, 0.78, 1.3)), Color("4f8a3a")],
		[K.ball(0.32, 6, 3), K.at(Vector3(0.34, 1.02, 0.12)), Color("5f9a45")],
		[K.ball(0.3, 6, 3), K.at(Vector3(-0.32, 0.98, -0.12)), Color("467f34")],
		[K.ball(0.28, 6, 3), K.at(Vector3(0.06, 1.24, -0.2)), Color("6aa64c")],
		[K.ball(0.26, 6, 3), K.at(Vector3(-0.12, 1.16, 0.3)), Color("5a9442")],
	])


## Prairie cottonwood: a tall pale trunk that forks into a high, open crown.
static func cottonwood() -> ArrayMesh:
	var bark := Color("8a7d6c")
	return K.combine([
		[K.cyl(0.07, 0.12, 0.95, 6), K.at(Vector3(0, 0.47, 0)), bark],
		[K.box(Vector3(0.06, 0.5, 0.06)), K.at(Vector3(0.16, 1.05, 0), Vector3(0, 0, -30)), bark],
		[K.box(Vector3(0.05, 0.45, 0.05)), K.at(Vector3(-0.14, 1.05, 0.06), Vector3(10, 0, 28)), bark],
		[K.ball(0.36, 7, 4), K.at(Vector3(0.28, 1.4, 0.04), Vector3.ZERO, Vector3(1.2, 0.8, 1.1)), Color("9fb34e")],
		[K.ball(0.32, 6, 3), K.at(Vector3(-0.26, 1.36, 0.1), Vector3.ZERO, Vector3(1.1, 0.8, 1.1)), Color("b5c25a")],
		[K.ball(0.28, 6, 3), K.at(Vector3(0.0, 1.62, -0.14)), Color("8ba344")],
		[K.ball(0.22, 6, 3), K.at(Vector3(0.1, 1.3, 0.32)), Color("a9bb52")],
	])


## Frost fir: the tall fir with snow lying on every tier.
static func snowy_fir() -> ArrayMesh:
	var snow := Color("f4f8fa")
	var trunk := Color("5a4434")
	var parts: Array = [[K.cyl(0.06, 0.09, 0.4, 5), K.at(Vector3(0, 0.2, 0)), trunk]]
	var tiers := [[0.45, 0.6, 0.65], [0.38, 0.55, 0.95], [0.3, 0.5, 1.25], [0.2, 0.45, 1.55]]
	for k in tiers.size():
		var t: Array = tiers[k]
		var rot := Vector3(0, 25.0 * (k % 2), 0)
		parts.append([K.cyl(0.0, t[0], t[1], 7), K.at(Vector3(0, t[2], 0), rot), Color("2c5e3e").lightened(k * 0.04)])
		parts.append([K.cyl(0.0, t[0] * 0.8, t[1] * 0.3, 7), K.at(Vector3(0, t[2] + t[1] * 0.2, 0), rot), snow])
	return K.combine(parts)


## A low fern: fronds fanning out and up.
static func fern(col: Color) -> ArrayMesh:
	var parts: Array = []
	for k in 6:
		var a := k * 60.0 + (k % 2) * 17.0
		var d := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
		parts.append([K.box(Vector3(0.07, 0.012, 0.34)), K.at(d * 0.15 + Vector3(0, 0.08, 0), Vector3(-28, a, 0)),
			col.lightened(0.06 * (k % 3))])
	return K.combine(parts)


## A clump of tall grass blades.
static func tall_grass(a: Color, b: Color, h: float = 0.42) -> ArrayMesh:
	# A soft mound at the base so the clump reads as a tuft from above.
	var parts: Array = [[K.ball(0.17, 6, 2), K.at(Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(1.15, 0.6, 1.05)), b]]
	# Mostly upright blades packed close together, leaning only slightly out.
	for k in 8:
		var ang := k * 137.5
		var r := 0.025 + (k % 4) * 0.028
		var d := Vector3(sin(deg_to_rad(ang)), 0, cos(deg_to_rad(ang))) * r
		var hh := h * (0.72 + (k % 3) * 0.16)
		var blade := K.cyl(0.0, 0.04, hh, 3)
		blade.cap_bottom = false # hidden in the mound
		parts.append([blade, K.at(d + Vector3(0, hh * 0.5, 0), Vector3(d.z * 110.0, ang, -d.x * 110.0)),
			a if k % 3 != 0 else b])
	return K.combine(parts)


## A grey-green sage shrub (Prairie).
static func sage() -> ArrayMesh:
	return K.combine([
		[K.ball(0.2, 6, 3), K.at(Vector3(0, 0.13, 0), Vector3.ZERO, Vector3(1.2, 0.7, 1.1)), Color("8f9a78")],
		[K.ball(0.14, 6, 3), K.at(Vector3(0.16, 0.12, 0.06), Vector3.ZERO, Vector3(1, 0.8, 1)), Color("a3ab88")],
		[K.ball(0.12, 5, 2), K.at(Vector3(-0.13, 0.1, -0.08)), Color("7d886a")],
	])


## A sunflower or two (Prairie).
static func sunflower() -> ArrayMesh:
	var stem := Color("6f8a3a")
	return K.combine([
		[K.box(Vector3(0.025, 0.5, 0.025)), K.at(Vector3(0, 0.25, 0)), stem],
		[K.cyl(0.09, 0.09, 0.02, 8), K.at(Vector3(0, 0.52, 0.02), Vector3(70, 0, 0)), Color("f2c230")],
		[K.cyl(0.04, 0.04, 0.03, 6), K.at(Vector3(0, 0.52, 0.035), Vector3(70, 0, 0)), Color("5a3a1e")],
		[K.box(Vector3(0.022, 0.38, 0.022)), K.at(Vector3(0.12, 0.19, 0.05)), stem],
		[K.cyl(0.07, 0.07, 0.02, 8), K.at(Vector3(0.12, 0.4, 0.07), Vector3(70, 0, 0)), Color("f2c230")],
	])


## A soft snow drift (Frost), in the ground's own snow color so it reads as
## a mound with a shadow, not a white stone.
static func snow_drift(snow: Color) -> ArrayMesh:
	return K.combine([
		[K.ball(0.5, 8, 3), K.at(Vector3(0, -0.02, 0), Vector3.ZERO, Vector3(1.7, 0.16, 1.0)), snow],
		[K.ball(0.32, 7, 3), K.at(Vector3(0.45, -0.02, 0.14), Vector3.ZERO, Vector3(1.3, 0.18, 1.0)), snow.darkened(0.02)],
	])


## Bare twigs poking out of the snow (Frost).
static func dead_shrub() -> ArrayMesh:
	var col := Color("6b5a48")
	var parts: Array = []
	for k in 6:
		var a := k * 60.0 + 12.0
		var tilt := 18.0 + (k % 3) * 10.0
		var hh := 0.22 + (k % 2) * 0.1
		var d := Vector3(sin(deg_to_rad(a)), 0, cos(deg_to_rad(a)))
		parts.append([K.cyl(0.006, 0.014, hh, 3), K.at(d * 0.05 + Vector3(0, hh * 0.5, 0), Vector3(d.z * tilt, 0, -d.x * tilt)), col])
	parts.append([K.ball(0.1, 5, 2), K.at(Vector3(0, 0.0, 0), Vector3.ZERO, Vector3(1.4, 0.4, 1.2)), Color("f2f6f8")])
	return K.combine(parts)


## One split-rail fence segment, one tile long along x.
static func fence(broken: bool = false) -> ArrayMesh:
	var wood := Color("8a6f52")
	var dark := Color("6e5640")
	var parts: Array = [
		[K.box(Vector3(0.07, 0.55, 0.07)), K.at(Vector3(-0.5, 0.27, 0)), dark],
		[K.box(Vector3(1.04, 0.05, 0.04)), K.at(Vector3(0, 0.22, 0)), wood],
	]
	if broken:
		# The top rail has come down at one end.
		parts.append([K.box(Vector3(1.04, 0.05, 0.04)), K.at(Vector3(0.02, 0.24, 0.05), Vector3(0, 6, -24)), wood])
	else:
		parts.append([K.box(Vector3(0.07, 0.55, 0.07)), K.at(Vector3(0.5, 0.27, 0)), dark])
		parts.append([K.box(Vector3(1.04, 0.05, 0.04)), K.at(Vector3(0, 0.43, 0)), wood])
	return K.combine(parts)
