class_name Minimap
extends Control
## Minimap: terrain, fog, units, buildings, treasures and the camera view.
## It rotates with the camera so "up" on the minimap matches the screen.
## Tap or drag to move the camera.

signal jump_to(world_pos: Vector3)
signal order_at(world_pos: Vector3) ## right-click: send the selection there

var world: SimWorld
var fog: FogOfWar
var rig: CameraRig
var local_player := 0
var _terrain_img: Image
var _terrain_tex: ImageTexture
var _dirty := false
var _dragging := false
var _pings: Array = [] ## [world xz, age]


func ping(p: Vector3) -> void:
	_pings.append([Vector2(p.x, p.z), 0.0])

const C_GRASS := Color("8cb85a")
const C_FOREST := Color("3f6e32")
const C_ROCK := Color("9a9486")
const C_BUILD := Color("c9b27a")
const C_WATER := Color("4f8fb4")


func setup(p_world: SimWorld, p_fog: FogOfWar, p_rig: CameraRig) -> void:
	world = p_world
	fog = p_fog
	rig = p_rig
	var m := world.map
	_terrain_img = Image.create(m.width, m.height, false, Image.FORMAT_RGBA8)
	for y in m.height:
		for x in m.width:
			_terrain_img.set_pixel(x, y, _shaded(m, x, y, _tile_color(m.get_tile(x, y))))
	for p in m.rail_path.size() - 1:
		var a := m.rail_path[p]
		var b := m.rail_path[p + 1]
		var n := maxi(absi(b.x - a.x), absi(b.y - a.y))
		for k in n + 1:
			var q := a + (b - a) * k / maxi(n, 1)
			_terrain_img.set_pixel(q.x, q.y, Color("7a6a5a"))
	_terrain_tex = ImageTexture.create_from_image(_terrain_img)
	mouse_filter = Control.MOUSE_FILTER_STOP
	clip_contents = true


func _tile_color(t: int) -> Color:
	match t:
		SimMap.T_FOREST:
			return C_FOREST
		SimMap.T_ROCK, SimMap.T_NODE:
			return C_ROCK
		SimMap.T_BUILDING:
			return C_BUILD
		SimMap.T_WATER:
			return C_WATER
		SimMap.T_FORD:
			return C_WATER.lightened(0.35)
		SimMap.T_BRIDGE:
			return Color("8a6a46")
		SimMap.T_CLIFF:
			return Color("5c5248")
	if world != null and world.map.biome != SimMap.BIOME_VERDANT:
		return MapView.palette(world.map.biome)["grass_a"]
	return C_GRASS


var _redraw_t := 0.0


## Higher ground is drawn a little lighter, so plateaus and ridges show.
func _shaded(m: SimMap, x: int, y: int, c: Color) -> Color:
	var lv := m.level_at(x, y)
	return c.lightened(0.07 * lv) if lv > 0 else c


func tree_cut(x: int, y: int) -> void:
	_terrain_img.set_pixel(x, y, _shaded(world.map, x, y, _tile_color(SimMap.T_GRASS)) if world != null else _tile_color(SimMap.T_GRASS))
	_dirty = true


func _process(delta: float) -> void:
	for pg in _pings:
		pg[1] = float(pg[1]) + delta
	_pings = _pings.filter(func(pg: Array) -> bool: return float(pg[1]) < 3.0)
	if _dirty:
		_terrain_tex.update(_terrain_img)
		_dirty = false
	# ~20 Hz is plenty for a minimap and saves battery.
	_redraw_t += delta
	if _redraw_t >= 0.05 or not _pings.is_empty():
		_redraw_t = 0.0
		queue_redraw()


func _yaw() -> float:
	return rig.rotation.y if rig != null else 0.0


## World tile coords -> local minimap coords.
func _to_local(p: Vector2) -> Vector2:
	var m := world.map
	var c := Vector2(m.width, m.height) * 0.5
	var sc := minf(size.x, size.y) / (m.width * 1.42)
	return size * 0.5 + (p - c).rotated(_yaw()) * sc


func _to_world(local: Vector2) -> Vector2:
	var m := world.map
	var c := Vector2(m.width, m.height) * 0.5
	var sc := minf(size.x, size.y) / (m.width * 1.42)
	return c + ((local - size * 0.5) / sc).rotated(-_yaw())


func _draw() -> void:
	if world == null:
		return
	var m := world.map
	var sc := minf(size.x, size.y) / (m.width * 1.42)
	draw_set_transform(size * 0.5, _yaw(), Vector2(sc, sc))
	var rect := Rect2(-m.width * 0.5, -m.height * 0.5, m.width, m.height)
	draw_texture_rect(_terrain_tex, rect, false)
	# Entities.
	var ox := -m.width * 0.5
	var oy := -m.height * 0.5
	for i in world.entity_count:
		if world.e_alive[i] == 0:
			continue
		var kind := world.e_kind[i]
		var x := world.e_x[i] / 1000.0 + ox
		var y := world.e_y[i] / 1000.0 + oy
		var owner := world.e_owner[i]
		if kind == Defs.K_UNIT:
			if owner != local_player and not fog.is_visible(world.e_x[i], world.e_y[i]):
				continue
			var col := UnitView.team_color(owner).lightened(0.15)
			draw_rect(Rect2(x - 0.9, y - 0.9, 1.8, 1.8), col)
		elif kind == Defs.K_BUILDING:
			if owner != local_player and not fog.is_explored(world.e_x[i], world.e_y[i]):
				continue
			var sz := float(Defs.BUILDINGS[world.e_type[i]]["size"])
			var col := Color("e8dcc2") if owner == Defs.GAIA else UnitView.team_color(owner)
			draw_rect(Rect2(x - sz * 0.5 - 0.4, y - sz * 0.5 - 0.4, sz + 0.8, sz + 0.8), Color(0, 0, 0, 0.6))
			draw_rect(Rect2(x - sz * 0.5, y - sz * 0.5, sz, sz), col)
		elif kind == Defs.K_TREASURE:
			if fog.is_explored(world.e_x[i], world.e_y[i]):
				draw_circle(Vector2(x, y), 1.3, Color("f2c14e"))
		elif kind == Defs.K_RESOURCE and world.e_type[i] == Defs.N_MINE:
			if fog.is_explored(world.e_x[i], world.e_y[i]):
				draw_rect(Rect2(x - 1, y - 1, 2, 2), Color("f2d06e"))
	draw_texture_rect(fog.mini_texture, rect, false)
	# Camera view outline.
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if rig != null and rig.cam != null:
		var vs := get_viewport().get_visible_rect().size
		var corners := [Vector2.ZERO, Vector2(vs.x, 0), vs, Vector2(0, vs.y)]
		var pts := PackedVector2Array()
		for c in corners:
			var g := rig.flat_point(c)
			pts.append(_to_local(Vector2(g.x, g.z)))
		pts.append(pts[0])
		draw_polyline(pts, Color(1, 1, 1, 0.9), 1.6, true)
	for pg in _pings:
		var c := _to_local(pg[0])
		var k := fmod(float(pg[1]), 1.0)
		draw_arc(c, 4.0 + k * 16.0, 0.0, TAU, 24, Color(1.0, 0.25, 0.2, 1.0 - k), 2.5, true)
		draw_circle(c, 3.0, Color(1.0, 0.3, 0.25))


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed:
		var wp := _to_world(event.position)
		order_at.emit(Vector3(wp.x, 0, wp.y))
		accept_event()
		return
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		_dragging = event.pressed
		if event.pressed:
			_jump(event.position)
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		_jump(event.position)
		accept_event()


func _jump(local: Vector2) -> void:
	var wp := _to_world(local)
	jump_to.emit(Vector3(wp.x, 0, wp.y))
