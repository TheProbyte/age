class_name WildlifeKit
extends RefCounted
## Meshes for the game animals of each biome, the Aether-touched guardians
## and the small background creatures. Low-poly boxes and balls in the same
## style as MeshKit; +Z is forward.

const K := preload("res://view/mesh_kit.gd")


## Wild turkey: a round bronze body, a banded fan tail and a red wattle.
static func turkey() -> ArrayMesh:
	var bronze := Color("5a4030")
	var parts: Array = []
	for lx in [-0.05, 0.05]:
		parts.append([K.box(Vector3(0.025, 0.16, 0.025)), K.at(Vector3(lx, 0.08, 0)), Color("b88a52")])
	parts += [
		[K.ball(0.16, 7, 4), K.at(Vector3(0, 0.25, 0), Vector3.ZERO, Vector3(1.0, 0.95, 1.2)), bronze],
		[K.box(Vector3(0.05, 0.16, 0.05)), K.at(Vector3(0, 0.37, 0.13), Vector3(-15, 0, 0)), Color("8a9aa8")],
		[K.ball(0.045, 6, 3), K.at(Vector3(0, 0.46, 0.16)), Color("8a9aa8")],
		[K.box(Vector3(0.025, 0.06, 0.03)), K.at(Vector3(0, 0.42, 0.2)), Color("c8322e")],
		[K.box(Vector3(0.02, 0.02, 0.05)), K.at(Vector3(0, 0.46, 0.21)), Color("d6b46a")],
	]
	# The fan tail.
	for k in 7:
		var a := -54.0 + k * 18.0
		parts.append([K.box(Vector3(0.05, 0.24, 0.02)), K.at(Vector3(sin(deg_to_rad(a)) * 0.09, 0.36, -0.16),
			Vector3(-20, 0, -a)), Color("6a4a32") if k % 2 == 0 else Color("4a3424")])
	parts.append([K.box(Vector3(0.3, 0.03, 0.025)), K.at(Vector3(0, 0.46, -0.175), Vector3(-20, 0, 0)), Color("d8c8a8")])
	return K.combine(parts)


## Plains bison: a humped, shaggy front, a low head with short horns.
static func bison() -> ArrayMesh:
	var hide := Color("4a3424")
	var shag := Color("6b4a30")
	var parts: Array = []
	for lx in [-0.16, 0.16]:
		for lz in [-0.32, 0.26]:
			parts.append([K.box(Vector3(0.11, 0.34, 0.11)), K.at(Vector3(lx, 0.17, lz)), hide.darkened(0.25)])
	parts += [
		[K.box(Vector3(0.42, 0.36, 0.7)), K.at(Vector3(0, 0.5, -0.06)), hide],
		[K.ball(0.36, 7, 4), K.at(Vector3(0, 0.66, 0.22), Vector3.ZERO, Vector3(1.05, 1.0, 1.0)), shag],
		[K.box(Vector3(0.26, 0.26, 0.26)), K.at(Vector3(0, 0.46, 0.5), Vector3(20, 0, 0)), hide.darkened(0.1)],
		[K.box(Vector3(0.2, 0.18, 0.12)), K.at(Vector3(0, 0.3, 0.5)), shag.darkened(0.1)],
		[K.cyl(0.0, 0.035, 0.12, 4), K.at(Vector3(-0.15, 0.58, 0.52), Vector3(0, 0, 60)), Color("d8ccb2")],
		[K.cyl(0.0, 0.035, 0.12, 4), K.at(Vector3(0.15, 0.58, 0.52), Vector3(0, 0, -60)), Color("d8ccb2")],
		[K.box(Vector3(0.04, 0.04, 0.22)), K.at(Vector3(0, 0.6, -0.48), Vector3(40, 0, 0)), hide],
	]
	return K.combine(parts)


## Moose: long legs, a heavy muzzle and broad, flat antlers.
static func moose() -> ArrayMesh:
	var coat := Color("3e2c20")
	var parts: Array = []
	for lx in [-0.12, 0.12]:
		for lz in [-0.26, 0.26]:
			parts.append([K.box(Vector3(0.07, 0.6, 0.07)), K.at(Vector3(lx, 0.3, lz)), Color("8a7a66")])
	parts += [
		[K.box(Vector3(0.32, 0.32, 0.72)), K.at(Vector3(0, 0.78, 0)), coat],
		[K.box(Vector3(0.3, 0.2, 0.2)), K.at(Vector3(0, 0.92, 0.28)), coat.darkened(0.1)],
		[K.box(Vector3(0.14, 0.18, 0.18)), K.at(Vector3(0, 0.94, 0.42), Vector3(-25, 0, 0)), coat],
		[K.box(Vector3(0.13, 0.13, 0.3)), K.at(Vector3(0, 1.02, 0.58), Vector3(15, 0, 0)), coat.lightened(0.05)],
		[K.box(Vector3(0.05, 0.12, 0.04)), K.at(Vector3(0, 0.86, 0.5)), coat.darkened(0.2)],
	]
	for side in [-1.0, 1.0]:
		parts.append([K.box(Vector3(0.28, 0.03, 0.16)), K.at(Vector3(side * 0.2, 1.16, 0.46), Vector3(0, 0, side * -22)), Color("d6c8a8")])
		for t in 3:
			parts.append([K.box(Vector3(0.025, 0.08, 0.025)), K.at(Vector3(side * (0.26 + t * 0.05), 1.22 + t * 0.015, 0.42 + t * 0.04)), Color("d6c8a8")])
	return K.combine(parts)


## Caribou: grey-brown with a white neck mane and tall branching antlers.
static func caribou() -> ArrayMesh:
	var coat := Color("8a7a66")
	var pale := Color("e8e2d6")
	var parts: Array = []
	for lx in [-0.09, 0.09]:
		for lz in [-0.21, 0.21]:
			parts.append([K.box(Vector3(0.06, 0.36, 0.06)), K.at(Vector3(lx, 0.18, lz)), pale.darkened(0.15)])
	parts += [
		[K.box(Vector3(0.25, 0.25, 0.6)), K.at(Vector3(0, 0.47, 0)), coat],
		[K.box(Vector3(0.17, 0.24, 0.16)), K.at(Vector3(0, 0.62, 0.28), Vector3(-30, 0, 0)), pale],
		[K.box(Vector3(0.12, 0.11, 0.22)), K.at(Vector3(0, 0.76, 0.4)), coat.lightened(0.08)],
		[K.box(Vector3(0.18, 0.1, 0.12)), K.at(Vector3(0, 0.42, -0.3)), pale],
	]
	for side in [-1.0, 1.0]:
		parts.append([K.box(Vector3(0.025, 0.3, 0.025)), K.at(Vector3(side * 0.07, 0.95, 0.34), Vector3(-15, 0, side * -18)), pale.darkened(0.1)])
		parts.append([K.box(Vector3(0.02, 0.14, 0.02)), K.at(Vector3(side * 0.12, 1.06, 0.28), Vector3(-40, 0, side * -40)), pale.darkened(0.1)])
		parts.append([K.box(Vector3(0.02, 0.12, 0.02)), K.at(Vector3(side * 0.04, 0.84, 0.47), Vector3(60, 0, 0)), pale.darkened(0.1)])
	return K.combine(parts)


## Glowstag (guardian unit): a pale stag with antlers of living Aether.
static func glowstag() -> ArrayMesh:
	var coat := Color("c8d2dc")
	var parts: Array = K._quad_beast(coat, 0.9, 0.95, 0.34)
	parts += [
		[K.box(Vector3(0.15, 0.3, 0.15)), K.at(Vector3(0, 0.86, 0.32), Vector3(-30, 0, 0)), coat],
		[K.box(Vector3(0.14, 0.13, 0.26)), K.at(Vector3(0, 1.02, 0.46)), coat.lightened(0.1)],
		[K.box(Vector3(0.03, 0.03, 0.02)), K.at(Vector3(-0.05, 1.06, 0.58)), K.AETHER],
		[K.box(Vector3(0.03, 0.03, 0.02)), K.at(Vector3(0.05, 1.06, 0.58)), K.AETHER],
		[K.box(Vector3(0.18, 0.12, 0.14)), K.at(Vector3(0, 0.62, -0.42)), Color("f2f6fa")],
	]
	for side in [-1.0, 1.0]:
		parts.append([K.box(Vector3(0.035, 0.42, 0.035)), K.at(Vector3(side * 0.12, 1.3, 0.4), Vector3(-10, 0, side * -25)), K.AETHER])
		for t in 3:
			parts.append([K.box(Vector3(0.025, 0.18, 0.025)), K.at(Vector3(side * (0.16 + t * 0.06), 1.36 + t * 0.07, 0.36 + t * 0.04),
				Vector3(-35, 0, side * -55)), K.AETHER])
	return K.combine(parts)


## Crystalback (guardian unit): a huge bear with Aether crystals in its back.
static func crystalback() -> ArrayMesh:
	var fur := Color("3a3038")
	var parts: Array = K._quad_beast(fur, 1.25, 1.0, 0.62)
	parts += [
		[K.ball(0.5, 7, 4), K.at(Vector3(0, 0.92, -0.1), Vector3.ZERO, Vector3(1.1, 0.9, 1.3)), fur],
		[K.ball(0.27, 7, 4), K.at(Vector3(0, 0.95, 0.68)), fur],
		[K.box(Vector3(0.17, 0.14, 0.2)), K.at(Vector3(0, 0.88, 0.9)), Color("6a5a62")],
		[K.box(Vector3(0.04, 0.04, 0.02)), K.at(Vector3(-0.09, 1.04, 0.9)), K.AETHER],
		[K.box(Vector3(0.04, 0.04, 0.02)), K.at(Vector3(0.09, 1.04, 0.9)), K.AETHER],
	]
	var shards := [Vector3(0, 1.38, -0.05), Vector3(-0.2, 1.28, 0.15), Vector3(0.22, 1.3, -0.25), Vector3(-0.15, 1.3, -0.4), Vector3(0.12, 1.34, 0.25)]
	for k in shards.size():
		var p: Vector3 = shards[k]
		parts.append([K.cyl(0.0, 0.08 + (k % 2) * 0.03, 0.42 - (k % 3) * 0.08, 5), K.at(p, Vector3((k - 2) * 9.0, k * 30.0, (k % 3 - 1) * 14.0)), K.AETHER])
	return K.combine(parts)


## A small brown rabbit (background life).
static func rabbit() -> ArrayMesh:
	var c := Color("8a6e52")
	return K.combine([
		[K.ball(0.09, 6, 3), K.at(Vector3(0, 0.08, -0.02), Vector3.ZERO, Vector3(1.0, 0.9, 1.3)), c],
		[K.ball(0.055, 6, 3), K.at(Vector3(0, 0.14, 0.1)), c],
		[K.box(Vector3(0.02, 0.09, 0.03)), K.at(Vector3(-0.02, 0.22, 0.09), Vector3(-15, 0, 8)), c.lightened(0.1)],
		[K.box(Vector3(0.02, 0.09, 0.03)), K.at(Vector3(0.02, 0.22, 0.09), Vector3(-15, 0, -8)), c.lightened(0.1)],
		[K.ball(0.03, 5, 2), K.at(Vector3(0, 0.1, -0.13)), Color("f0ece4")],
	])


## A silvery fish mid-leap (background life).
static func fish() -> ArrayMesh:
	return K.combine([
		[K.ball(0.07, 6, 3), K.at(Vector3.ZERO, Vector3.ZERO, Vector3(0.6, 0.8, 2.0)), Color("a8b8c4")],
		[K.box(Vector3(0.01, 0.08, 0.06)), K.at(Vector3(0, 0, -0.16)), Color("8a9aa8")],
	])


## A butterfly: two pairs of wings (background life).
static func butterfly(col: Color) -> ArrayMesh:
	return K.combine([
		[K.box(Vector3(0.07, 0.005, 0.06)), K.at(Vector3(-0.04, 0, 0.01), Vector3(0, 0, 25)), col],
		[K.box(Vector3(0.07, 0.005, 0.06)), K.at(Vector3(0.04, 0, 0.01), Vector3(0, 0, -25)), col],
		[K.box(Vector3(0.05, 0.005, 0.04)), K.at(Vector3(-0.03, 0, -0.04), Vector3(0, 0, 25)), col.darkened(0.15)],
		[K.box(Vector3(0.05, 0.005, 0.04)), K.at(Vector3(0.03, 0, -0.04), Vector3(0, 0, -25)), col.darkened(0.15)],
		[K.box(Vector3(0.012, 0.012, 0.09)), K.at(Vector3.ZERO), Color("2a2420")],
	])


## A small dark songbird, wings folded (it sits and pecks on the ground).
static func ground_bird() -> ArrayMesh:
	var c := Color("4a4038")
	return K.combine([
		[K.ball(0.05, 6, 3), K.at(Vector3(0, 0.05, 0), Vector3.ZERO, Vector3(0.9, 0.9, 1.4)), c],
		[K.ball(0.03, 5, 2), K.at(Vector3(0, 0.08, 0.06)), c.lightened(0.1)],
		[K.box(Vector3(0.012, 0.012, 0.03)), K.at(Vector3(0, 0.08, 0.1)), Color("d6b46a")],
		[K.box(Vector3(0.04, 0.01, 0.06)), K.at(Vector3(0, 0.06, -0.08), Vector3(15, 0, 0)), c.darkened(0.2)],
	])


## The same bird in flight, wings spread.
static func flying_bird() -> ArrayMesh:
	var c := Color("4a4038")
	return K.combine([
		[K.ball(0.05, 6, 3), K.at(Vector3.ZERO, Vector3.ZERO, Vector3(0.8, 0.8, 1.5)), c],
		[K.box(Vector3(0.24, 0.01, 0.06)), K.at(Vector3(0, 0.01, 0)), c.darkened(0.1)],
		[K.box(Vector3(0.04, 0.01, 0.06)), K.at(Vector3(0, 0, -0.08)), c.darkened(0.2)],
	])
