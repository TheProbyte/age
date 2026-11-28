class_name DetRng
extends RefCounted
## Deterministic xorshift32 RNG. All values stay below 2^32 so there's no
## signed overflow and results are identical on every platform.

var state: int


func _init(seed_value: int = 1) -> void:
	state = seed_value & Fx.M32
	if state == 0:
		state = 0x9E3779B9


func next_u32() -> int:
	var x := state
	x ^= (x << 13) & Fx.M32
	x ^= x >> 17
	x ^= (x << 5) & Fx.M32
	state = x
	return x


## Random int in [lo, hi). Returns lo if the range is empty.
func range_int(lo: int, hi: int) -> int:
	if hi <= lo:
		return lo
	return lo + next_u32() % (hi - lo)


func chance(percent: int) -> bool:
	return next_u32() % 100 < percent
