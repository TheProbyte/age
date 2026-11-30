class_name WildlifeKit
extends RefCounted
## Meshes for the small background creatures (rabbits, fish, butterflies,
## songbirds). The rigged game animals and guardians are in BeastKit.

const K := preload("res://view/mesh_kit.gd")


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
