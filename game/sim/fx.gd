class_name Fx
extends RefCounted
## Fixed-point helpers for the deterministic simulation.
##
## Every sim position is an integer measured in milli-tiles (1 tile = 1000).
## The simulation never stores floats, so all devices compute the same results.

const ONE := 1000
const HALF := 500
const M32 := 0xFFFFFFFF


## Integer square root (floor). Uses an IEEE sqrt as a starting guess, then
## corrects it so the result is exact on every platform.
static func isqrt(n: int) -> int:
	if n <= 0:
		return 0
	var r := int(sqrt(float(n)))
	while r * r > n:
		r -= 1
	while (r + 1) * (r + 1) <= n:
		r += 1
	return r


static func length(dx: int, dy: int) -> int:
	return isqrt(dx * dx + dy * dy)


## FNV-1a style 32-bit mixing step for the state hash.
static func hash_mix(h: int, v: int) -> int:
	h = (h ^ (v & M32)) & M32
	return (h * 16777619) & M32


static func to_tile(milli: int) -> int:
	# Positions are never negative inside the map; clamp to be safe.
	return milli / ONE if milli >= 0 else -1
