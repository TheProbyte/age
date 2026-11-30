class_name FogOfWar
extends RefCounted
## Fog of war for the local player (view-side). It stamps the sight of owned
## units and buildings into a visibility grid. The grid feeds a texture that
## every world shader samples through the `fog_tex` global, plus the minimap.

const VISIBLE := 255
const EXPLORED := 118
const HIDDEN := 0

var w: int
var h: int
var vis := PackedByteArray()
var explored := PackedByteArray()
var image: Image
var texture: ImageTexture
var mini_image: Image ## RGBA overlay for the minimap
var mini_texture: ImageTexture
var enabled := true
var _circles: Dictionary = {} ## radius -> PackedInt32Array of dx, dy pairs


func _init(width: int, height: int) -> void:
	w = width
	h = height
	vis.resize(w * h)
	explored.resize(w * h)
	image = Image.create(w, h, false, Image.FORMAT_L8)
	texture = ImageTexture.create_from_image(image)
	mini_image = Image.create(w, h, false, Image.FORMAT_RGBA8)
	mini_texture = ImageTexture.create_from_image(mini_image)
	RenderingServer.global_shader_parameter_set("fog_tex", texture)
	RenderingServer.global_shader_parameter_set("fog_size", Vector2(w, h))


func _circle(r: int) -> PackedInt32Array:
	if _circles.has(r):
		return _circles[r]
	var pts := PackedInt32Array()
	for dy in range(-r, r + 1):
		for dx in range(-r, r + 1):
			if dx * dx + dy * dy <= r * r + r:
				pts.append(dx)
				pts.append(dy)
	_circles[r] = pts
	return pts


func update(world: SimWorld, player: int) -> void:
	vis.fill(0)
	if not enabled:
		vis.fill(1)
		explored.fill(1)
	else:
		for i in world.entity_count:
			if world.e_alive[i] == 0 or world.e_owner[i] != player:
				continue
			var kind := world.e_kind[i]
			var r := 0
			if kind == Defs.K_UNIT:
				r = int(Defs.UNITS[world.e_type[i]]["los"]) / Fx.ONE + world.sight_bonus(i)
			elif kind == Defs.K_BUILDING:
				r = 10 if world.e_type[i] == Defs.B_TOWN_HALL else 6 + int(Defs.BUILDINGS[world.e_type[i]]["size"])
			else:
				continue
			var cx := world.e_x[i] / Fx.ONE
			var cy := world.e_y[i] / Fx.ONE
			var pts := _circle(r)
			var n := pts.size()
			var k := 0
			while k < n:
				var x := cx + pts[k]
				var y := cy + pts[k + 1]
				k += 2
				if x >= 0 and y >= 0 and x < w and y < h:
					var t := y * w + x
					vis[t] = 1
					explored[t] = 1
	var data := PackedByteArray()
	data.resize(w * h)
	var mdata := PackedByteArray()
	mdata.resize(w * h * 4)
	for t in w * h:
		var v := VISIBLE if vis[t] == 1 else (EXPLORED if explored[t] == 1 else HIDDEN)
		data[t] = v
		mdata[t * 4 + 3] = 0 if vis[t] == 1 else (110 if explored[t] == 1 else 215)
	image.set_data(w, h, false, Image.FORMAT_L8, data)
	texture.update(image)
	mini_image.set_data(w, h, false, Image.FORMAT_RGBA8, mdata)
	mini_texture.update(mini_image)


func is_visible(px: int, py: int) -> bool:
	var x := px / Fx.ONE
	var y := py / Fx.ONE
	return x >= 0 and y >= 0 and x < w and y < h and vis[y * w + x] == 1


func is_explored(px: int, py: int) -> bool:
	var x := px / Fx.ONE
	var y := py / Fx.ONE
	return x >= 0 and y >= 0 and x < w and y < h and explored[y * w + x] == 1
