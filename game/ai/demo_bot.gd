class_name DemoBot
extends RefCounted
## A placeholder opponent for the Phase 0 spike. It splits its units into
## groups and keeps marching them to random spots, which stress-tests
## pathfinding. Like every player, it acts only through commands, and it
## reads only sim state, so it stays deterministic in multiplayer.

var player: int
var rng: DetRng
var groups: int
var period: int


func _init(p_player: int, seed_value: int, p_groups: int = 6, p_period: int = 90) -> void:
	player = p_player
	rng = DetRng.new(seed_value)
	groups = p_groups
	period = p_period


func think(world: SimWorld) -> void:
	# Stagger groups across the period so flow-field builds don't all land
	# on the same tick.
	var phase := world.tick % period
	var step := period / groups
	if phase % step != 0:
		return
	var g := phase / step
	if g >= groups:
		return
	var ids: Array[int] = []
	for i in world.unit_count:
		if world.u_alive[i] == 1 and world.u_owner[i] == player and i % groups == g:
			ids.append(i)
	if ids.is_empty():
		return
	var tile := world.map.random_passable(rng)
	world.queue_command({
		"t": "move", "p": player, "u": ids,
		"x": tile.x * Fx.ONE + Fx.HALF, "y": tile.y * Fx.ONE + Fx.HALF,
	}, world.tick + 1)
