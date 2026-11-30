class_name BeastKit
extends RefCounted
## Rigged animal bodies. Every four-legged animal is built from the same
## parts so one rig (beast_rig.gdshaderinc) can walk, trot, gallop and graze
## it: four legs that each bend halfway down, a neck and head, a tail, and a
## body with a rounded chest and rump. +Z is forward, the ground is y = 0.

const K := preload("res://view/mesh_kit.gd")

const LEG_FL := 20
const LEG_FR := 21
const LEG_HL := 22
const LEG_HR := 23
const HEAD := 24 ## neck, head and anything on it (antlers, horns, ears)
const TAIL := 25

## Where a cavalry horse's neck meets its body: things fixed to the head
## (armor, antlers) use this pivot with HEAD so they move with it.
const HORSE_NECK := Vector3(0, 0.78, 0.3)


## Legs and torso. o: len (body length), hip (top of the legs), depth and
## girth (torso height and width), leg (thickness), coat, legc (lower legs),
## hoof, splay (how far apart the legs stand, 0..1 of the girth).
static func body(o: Dictionary) -> Array:
	var ln: float = o["len"]
	var hip: float = o["hip"]
	var dep: float = o["depth"]
	var gir: float = o["girth"]
	var lg: float = o["leg"]
	var coat: Color = o["coat"]
	var legc: Color = o.get("legc", coat.darkened(0.15))
	var hoof: Color = o.get("hoof", Color("2a221c"))
	var splay: float = o.get("splay", 0.3)
	var parts: Array = []
	var ids := [LEG_FL, LEG_FR, LEG_HL, LEG_HR]
	for k in 4:
		var front := k < 2
		var x := gir * splay * (-1.0 if k % 2 == 0 else 1.0)
		var z := ln * (0.33 if front else -0.33)
		var piv := Vector3(0, hip, z)
		var top := hip + dep * 0.3
		var kh := hip * 0.5
		var upper: Color = o.get("upper", coat)
		parts.append([K.box(Vector3(lg, top - kh + 0.02, lg * 1.2)), K.at(Vector3(x, (top + kh) * 0.5, z)), upper, ids[k], piv])
		parts.append([K.box(Vector3(lg * 0.68, kh - 0.03, lg * 0.75)), K.at(Vector3(x, (kh + 0.03) * 0.5 + 0.01, z)), legc, ids[k], piv])
		parts.append([K.box(Vector3(lg * 0.82, 0.045, lg * 0.95)), K.at(Vector3(x, 0.022, z + 0.008)), hoof, ids[k], piv])
	var cy := hip + dep * 0.45
	parts.append([K.box(Vector3(gir * 0.92, dep * 0.9, ln * 0.7)), K.at(Vector3(0, cy, 0)), coat])
	parts.append([K.ball(0.5, 8, 4), K.at(Vector3(0, cy + dep * 0.03, ln * 0.3), Vector3.ZERO, Vector3(gir, dep, ln * 0.42)), o.get("chest", coat)])
	parts.append([K.ball(0.5, 8, 4), K.at(Vector3(0, cy, -ln * 0.3), Vector3.ZERO, Vector3(gir * 0.96, dep * 0.95, ln * 0.4)), coat])
	if o.has("belly"):
		parts.append([K.box(Vector3(gir * 0.7, 0.03, ln * 0.5)), K.at(Vector3(0, hip + dep * 0.02, 0)), o["belly"]])
	return parts


## A neck rising from `base` at `pitch` degrees above horizontal, and a head
## at its end tilted `tilt` degrees down. Returns {"parts", "head" (center),
## "top" (crown of the head, for antlers), "front" (tip of the muzzle)}.
static func neck_head(base: Vector3, nlen: float, pitch: float, nthick: float, hsize: Vector3, tilt: float,
		coat: Color, muzzle: Color) -> Dictionary:
	var a := deg_to_rad(pitch)
	var dir := Vector3(0, sin(a), cos(a))
	var end := base + dir * nlen
	var parts: Array = []
	parts.append([K.box(Vector3(nthick, nthick * 1.15, nlen + nthick * 0.4)), K.at(base + dir * nlen * 0.5, Vector3(-pitch, 0, 0)), coat, HEAD, base])
	var t := deg_to_rad(tilt)
	var hdir := Vector3(0, -sin(t), cos(t))
	var head := end + hdir * hsize.z * 0.35
	parts.append([K.box(hsize), K.at(head, Vector3(tilt, 0, 0)), coat, HEAD, base])
	var front := head + hdir * hsize.z * 0.5
	parts.append([K.box(Vector3(hsize.x * 0.78, hsize.y * 0.7, hsize.z * 0.32)), K.at(front - hdir * hsize.z * 0.06 - Vector3(0, hsize.y * 0.08, 0), Vector3(tilt, 0, 0)),
		muzzle, HEAD, base])
	var top := head + Vector3(0, hsize.y * 0.5, 0) - hdir * hsize.z * 0.2
	return {"parts": parts, "head": head, "top": top, "front": front}


## A pair of ears at the crown.
static func ears(top: Vector3, base: Vector3, col: Color, size: float = 0.07, spread: float = 0.06) -> Array:
	var out: Array = []
	for side in [-1.0, 1.0]:
		out.append([K.cyl(0.0, size * 0.4, size, 4), K.at(top + Vector3(side * spread, size * 0.4, -0.02), Vector3(-10, 0, side * -30)), col, HEAD, base])
	return out


## A tail hanging from `root` at `droop` degrees below horizontal (pointing back).
static func tail(root: Vector3, tlen: float, droop: float, thick: float, col: Color, tuft: Color = Color(0, 0, 0, 0)) -> Array:
	var d := deg_to_rad(droop)
	var dir := Vector3(0, -sin(d), -cos(d))
	var out: Array = [[K.box(Vector3(thick, thick, tlen)), K.at(root + dir * tlen * 0.5, Vector3(droop, 0, 0)), col, TAIL, root]]
	if tuft.a > 0.0:
		out.append([K.ball(0.5, 6, 3), K.at(root + dir * tlen, Vector3.ZERO, Vector3(thick * 2.0, thick * 2.6, thick * 2.0)), tuft, TAIL, root])
	return out


## Branching antlers on the crown (elk, caribou, Glowstag).
static func antlers(top: Vector3, base: Vector3, col: Color, size: float = 1.0, forward: float = 0.0) -> Array:
	var out: Array = []
	for side in [-1.0, 1.0]:
		var beam := top + Vector3(side * 0.05, 0.12 * size, forward * size)
		out.append([K.box(Vector3(0.03, 0.3 * size, 0.03)), K.at(beam + Vector3(side * 0.05 * size, 0.04 * size, 0), Vector3(-12, 0, side * -28)), col, HEAD, base])
		for t in 3:
			var p := beam + Vector3(side * (0.09 + t * 0.03) * size, (0.1 + t * 0.08) * size, (0.03 - t * 0.04) * size)
			out.append([K.box(Vector3(0.022, 0.14 * size, 0.022)), K.at(p, Vector3(-35 + t * 25, 0, side * -60)), col, HEAD, base])
	return out


# --- Game animals (resource nodes, drawn with beast.gdshader) -------------------

static func elk() -> ArrayMesh:
	var coat := Color("9a6a42")
	var dark := Color("5a3a22")
	var parts := body({"len": 0.62, "hip": 0.36, "depth": 0.26, "girth": 0.25, "leg": 0.055, "coat": coat,
		"legc": coat.darkened(0.25), "belly": coat.lightened(0.15)})
	var nh := neck_head(Vector3(0, 0.6, 0.24), 0.28, 58, 0.12, Vector3(0.11, 0.11, 0.23), 30, dark, coat.darkened(0.35))
	parts += nh["parts"]
	parts += ears(nh["top"], Vector3(0, 0.6, 0.24), coat, 0.07)
	parts += antlers(nh["top"], Vector3(0, 0.6, 0.24), Color("e8dcc2"), 1.0)
	parts.append([K.box(Vector3(0.2, 0.16, 0.06)), K.at(Vector3(0, 0.5, -0.31)), Color("e8dcc2")])
	parts += tail(Vector3(0, 0.56, -0.33), 0.08, 50, 0.05, Color("e8dcc2"))
	return K.combine(parts)


static func caribou() -> ArrayMesh:
	var coat := Color("8a7a66")
	var pale := Color("e8e2d6")
	var parts := body({"len": 0.58, "hip": 0.34, "depth": 0.25, "girth": 0.24, "leg": 0.052, "coat": coat, "legc": pale.darkened(0.15),
		"chest": pale, "belly": pale})
	var nh := neck_head(Vector3(0, 0.56, 0.22), 0.24, 50, 0.13, Vector3(0.11, 0.1, 0.22), 32, pale, coat.lightened(0.1))
	parts += nh["parts"]
	parts += ears(nh["top"], Vector3(0, 0.56, 0.22), coat, 0.06)
	parts += antlers(nh["top"], Vector3(0, 0.56, 0.22), pale.darkened(0.1), 1.15, 0.03)
	parts += tail(Vector3(0, 0.52, -0.31), 0.07, 45, 0.05, pale)
	return K.combine(parts)


static func moose() -> ArrayMesh:
	var coat := Color("3e2c20")
	var parts := body({"len": 0.72, "hip": 0.6, "depth": 0.34, "girth": 0.32, "leg": 0.075, "coat": coat,
		"legc": Color("8a7a66")})
	# A humped shoulder.
	parts.append([K.ball(0.5, 8, 4), K.at(Vector3(0, 0.98, 0.2), Vector3.ZERO, Vector3(0.3, 0.24, 0.32)), coat])
	var base := Vector3(0, 0.92, 0.32)
	var nh := neck_head(base, 0.2, 30, 0.17, Vector3(0.14, 0.15, 0.34), 40, coat, coat.lightened(0.12))
	parts += nh["parts"]
	parts += ears(nh["top"], base, coat, 0.07, 0.08)
	var top: Vector3 = nh["top"]
	# Broad palmate antlers, cupped upward, with tines along the rim.
	var bone := Color("d6c8a8")
	for side in [-1.0, 1.0]:
		parts.append([K.box(Vector3(0.06, 0.03, 0.04)), K.at(top + Vector3(side * 0.08, 0.03, 0.0)), bone, HEAD, base])
		parts.append([K.box(Vector3(0.2, 0.025, 0.12)), K.at(top + Vector3(side * 0.19, 0.09, -0.01), Vector3(0, 0, side * -38)), bone, HEAD, base])
		for t in 4:
			var tp := top + Vector3(side * (0.24 + t * 0.012), 0.16 + t * 0.012, -0.05 + t * 0.035)
			parts.append([K.box(Vector3(0.018, 0.07, 0.018)), K.at(tp, Vector3(0, 0, side * -20)), bone, HEAD, base])
	# The bell under the chin.
	parts.append([K.box(Vector3(0.05, 0.13, 0.04)), K.at((nh["head"] as Vector3) + Vector3(0, -0.14, -0.03)), coat.darkened(0.2), HEAD, base])
	parts += tail(Vector3(0, 0.86, -0.38), 0.06, 40, 0.05, coat)
	return K.combine(parts)


static func bison() -> ArrayMesh:
	var hide := Color("4a3424")
	var shag := Color("6b4a30")
	var parts := body({"len": 0.74, "hip": 0.32, "depth": 0.4, "girth": 0.42, "leg": 0.1, "coat": hide,
		"legc": hide.darkened(0.2), "upper": shag, "chest": shag})
	# The great hump and shaggy shoulders.
	parts.append([K.ball(0.5, 8, 4), K.at(Vector3(0, 0.8, 0.14), Vector3.ZERO, Vector3(0.44, 0.42, 0.44)), shag])
	var base := Vector3(0, 0.6, 0.38)
	var nh := neck_head(base, 0.12, -20, 0.22, Vector3(0.24, 0.24, 0.24), 25, hide.darkened(0.1), shag.darkened(0.2))
	parts += nh["parts"]
	var head: Vector3 = nh["head"]
	for side in [-1.0, 1.0]:
		parts.append([K.cyl(0.0, 0.035, 0.13, 4), K.at(head + Vector3(side * 0.15, 0.1, -0.02), Vector3(0, 0, side * -65)), Color("d8ccb2"), HEAD, base])
	parts.append([K.box(Vector3(0.12, 0.14, 0.08)), K.at(head + Vector3(0, -0.16, 0.06)), shag.darkened(0.15), HEAD, base])
	parts += tail(Vector3(0, 0.64, -0.4), 0.22, 60, 0.035, hide, shag.darkened(0.2))
	return K.combine(parts)


## Wild turkey: two legs (the hind pair in the rig, so they step alternately),
## a pecking head and a fanned tail.
static func turkey() -> ArrayMesh:
	var bronze := Color("5a4030")
	var parts: Array = []
	for k in 2:
		var x := -0.05 if k == 0 else 0.05
		var id := LEG_HL if k == 0 else LEG_HR
		var piv := Vector3(0, 0.17, 0)
		parts.append([K.box(Vector3(0.028, 0.17, 0.028)), K.at(Vector3(x, 0.09, 0)), Color("b88a52"), id, piv])
		parts.append([K.box(Vector3(0.05, 0.015, 0.07)), K.at(Vector3(x, 0.008, 0.02)), Color("b88a52"), id, piv])
	parts.append([K.ball(0.5, 8, 4), K.at(Vector3(0, 0.27, 0), Vector3.ZERO, Vector3(0.3, 0.27, 0.36)), bronze])
	parts.append([K.ball(0.5, 6, 3), K.at(Vector3(-0.12, 0.27, -0.02), Vector3.ZERO, Vector3(0.06, 0.16, 0.26)), bronze.darkened(0.15)])
	parts.append([K.ball(0.5, 6, 3), K.at(Vector3(0.12, 0.27, -0.02), Vector3.ZERO, Vector3(0.06, 0.16, 0.26)), bronze.darkened(0.15)])
	var base := Vector3(0, 0.32, 0.12)
	parts.append([K.box(Vector3(0.05, 0.16, 0.05)), K.at(base + Vector3(0, 0.07, 0.02), Vector3(-15, 0, 0)), Color("8a9aa8"), HEAD, base])
	parts.append([K.ball(0.045, 6, 3), K.at(base + Vector3(0, 0.16, 0.05)), Color("8a9aa8"), HEAD, base])
	parts.append([K.box(Vector3(0.025, 0.06, 0.03)), K.at(base + Vector3(0, 0.11, 0.08)), Color("c8322e"), HEAD, base])
	parts.append([K.box(Vector3(0.02, 0.02, 0.05)), K.at(base + Vector3(0, 0.16, 0.1)), Color("d6b46a"), HEAD, base])
	var root := Vector3(0, 0.3, -0.16)
	for k in 7:
		var a := -54.0 + k * 18.0
		parts.append([K.box(Vector3(0.05, 0.25, 0.02)), K.at(root + Vector3(sin(deg_to_rad(a)) * 0.09, 0.07, -0.01), Vector3(-20, 0, -a)),
			Color("6a4a32") if k % 2 == 0 else Color("4a3424"), TAIL, root])
	parts.append([K.box(Vector3(0.3, 0.03, 0.025)), K.at(root + Vector3(0, 0.17, -0.015), Vector3(-20, 0, 0)), Color("d8c8a8"), TAIL, root])
	return K.combine(parts)


# --- Unit animals (drawn with unit.gdshader, animation class 6) ----------------

static func wolf() -> ArrayMesh:
	var c := Color("8d8f94")
	var parts := body({"len": 0.62, "hip": 0.3, "depth": 0.2, "girth": 0.2, "leg": 0.05, "coat": c,
		"legc": c.darkened(0.1), "hoof": c.darkened(0.3), "belly": c.lightened(0.25), "chest": c.lightened(0.12)})
	var base := Vector3(0, 0.46, 0.26)
	var nh := neck_head(base, 0.16, 35, 0.13, Vector3(0.15, 0.13, 0.18), 5, c, c.lightened(0.2))
	parts += nh["parts"]
	parts += ears(nh["top"], base, c, 0.08, 0.05)
	var front: Vector3 = nh["front"]
	parts.append([K.box(Vector3(0.03, 0.03, 0.02)), K.at(front + Vector3(0, -0.01, 0.03)), Color("1e1a16"), HEAD, base])
	var head: Vector3 = nh["head"]
	for side in [-1.0, 1.0]:
		parts.append([K.box(Vector3(0.03, 0.03, 0.02)), K.at(head + Vector3(side * 0.045, 0.03, 0.09)), Color("f2c14e"), HEAD, base])
	parts += tail(Vector3(0, 0.4, -0.3), 0.3, 35, 0.07, c, c.lightened(0.15))
	return K.combine(parts)


static func bear() -> ArrayMesh:
	var c := Color("6b4a32")
	var parts := body({"len": 0.8, "hip": 0.32, "depth": 0.46, "girth": 0.5, "leg": 0.13, "coat": c, "legc": c.darkened(0.1),
		"hoof": c.darkened(0.35), "splay": 0.28})
	parts.append([K.ball(0.5, 8, 4), K.at(Vector3(0, 0.86, 0.12), Vector3.ZERO, Vector3(0.48, 0.34, 0.5)), c])
	var base := Vector3(0, 0.66, 0.38)
	var nh := neck_head(base, 0.12, 10, 0.24, Vector3(0.28, 0.26, 0.26), 8, c, Color("a07a58"))
	parts += nh["parts"]
	parts += ears(nh["top"], base, c, 0.07, 0.1)
	var head: Vector3 = nh["head"]
	for side in [-1.0, 1.0]:
		parts.append([K.box(Vector3(0.03, 0.03, 0.02)), K.at(head + Vector3(side * 0.07, 0.04, 0.13)), Color("1e1a16"), HEAD, base])
	parts += tail(Vector3(0, 0.62, -0.42), 0.06, 30, 0.07, c)
	return K.combine(parts)


static func glowstag() -> ArrayMesh:
	var coat := Color("c8d2dc")
	var parts := body({"len": 0.86, "hip": 0.5, "depth": 0.34, "girth": 0.32, "leg": 0.07, "coat": coat,
		"legc": coat.darkened(0.1), "hoof": Color("5a6270"), "belly": Color("f2f6fa")})
	var base := Vector3(0, 0.82, 0.33)
	var nh := neck_head(base, 0.36, 60, 0.15, Vector3(0.14, 0.14, 0.3), 30, coat, coat.lightened(0.1))
	parts += nh["parts"]
	parts += ears(nh["top"], base, coat, 0.08)
	var head: Vector3 = nh["head"]
	for side in [-1.0, 1.0]:
		parts.append([K.box(Vector3(0.035, 0.035, 0.02)), K.at(head + Vector3(side * 0.05, 0.03, 0.12)), K.AETHER, HEAD, base])
	parts += antlers(nh["top"], base, K.AETHER, 1.5)
	parts.append([K.box(Vector3(0.22, 0.16, 0.07)), K.at(Vector3(0, 0.72, -0.43)), Color("f2f6fa")])
	parts += tail(Vector3(0, 0.78, -0.45), 0.1, 50, 0.06, Color("f2f6fa"))
	return K.combine(parts)


static func crystalback() -> ArrayMesh:
	var fur := Color("3a3038")
	var parts := body({"len": 1.05, "hip": 0.4, "depth": 0.6, "girth": 0.66, "leg": 0.17, "coat": fur, "legc": fur.darkened(0.1),
		"hoof": fur.darkened(0.4), "splay": 0.28})
	parts.append([K.ball(0.5, 8, 4), K.at(Vector3(0, 1.08, 0.12), Vector3.ZERO, Vector3(0.64, 0.42, 0.66)), fur])
	var base := Vector3(0, 0.84, 0.5)
	var nh := neck_head(base, 0.15, 10, 0.3, Vector3(0.36, 0.33, 0.34), 8, fur, Color("6a5a62"))
	parts += nh["parts"]
	parts += ears(nh["top"], base, fur, 0.09, 0.13)
	var head: Vector3 = nh["head"]
	for side in [-1.0, 1.0]:
		parts.append([K.box(Vector3(0.045, 0.045, 0.02)), K.at(head + Vector3(side * 0.09, 0.05, 0.17)), K.AETHER, HEAD, base])
	var shards := [Vector3(0, 1.4, -0.05), Vector3(-0.2, 1.3, 0.15), Vector3(0.22, 1.32, -0.25), Vector3(-0.15, 1.3, -0.4), Vector3(0.12, 1.36, 0.25)]
	for k in shards.size():
		var p: Vector3 = shards[k]
		parts.append([K.cyl(0.0, 0.08 + (k % 2) * 0.03, 0.42 - (k % 3) * 0.08, 5), K.at(p, Vector3((k - 2) * 9.0, k * 30.0, (k % 3 - 1) * 14.0)), K.AETHER])
	parts += tail(Vector3(0, 0.8, -0.55), 0.07, 30, 0.09, fur)
	return K.combine(parts)


## A cavalry horse (parts, so riders and gear can be added). Its back is at
## the height the rider's saddle expects (about 0.84).
static func horse(coat: Color, saddle_team: Color, leather: Color) -> Array:
	var dark := coat.darkened(0.45)
	var parts := body({"len": 0.74, "hip": 0.56, "depth": 0.3, "girth": 0.3, "leg": 0.075, "coat": coat,
		"legc": coat.darkened(0.12), "splay": 0.38})
	var nh := neck_head(HORSE_NECK, 0.42, 52, 0.13, Vector3(0.11, 0.12, 0.3), 58, coat, coat.darkened(0.2))
	parts += nh["parts"]
	parts += ears(nh["top"], HORSE_NECK, coat, 0.08, 0.04)
	# The mane along the top of the neck.
	var a := deg_to_rad(52.0)
	var dir := Vector3(0, sin(a), cos(a))
	parts.append([K.box(Vector3(0.04, 0.06, 0.44)), K.at(HORSE_NECK + dir * 0.22 + Vector3(0, 0.07, -0.05), Vector3(-52, 0, 0)), dark, HEAD, HORSE_NECK])
	parts += tail(Vector3(0, 0.8, -0.37), 0.42, 62, 0.06, dark)
	parts += [
		[K.box(Vector3(0.34, 0.03, 0.38)), K.at(Vector3(0, 0.84, -0.02)), saddle_team],
		[K.box(Vector3(0.24, 0.06, 0.26)), K.at(Vector3(0, 0.87, -0.02)), leather],
	]
	return parts
