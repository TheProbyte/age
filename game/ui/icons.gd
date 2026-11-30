class_name Icons
extends RefCounted
## Vector icons drawn in code (crisp at any screen density). Each icon is
## drawn into a rect on any CanvasItem.

const INK := Color("3b2a14")
## Icons drawn in their own colors; everything else is monochrome gold.
const KEEP_COLOR: Array[String] = ["cancel", "mute", "aether", ""]
static var _mono: ShaderMaterial = null


static func mono_material() -> ShaderMaterial:
	if _mono == null:
		_mono = ShaderMaterial.new()
		_mono.shader = load("res://ui/mono_icon.gdshader")
	return _mono


## Painted icons (SVG files in ui/painted, made by tools/paint_icons.py).
## Names the HUD uses that share a picture map onto one file.
const ALIAS := {"sword": "army", "ship": "ship", "crate": "crate"}
static var _tex: Dictionary = {}


static func texture(name: String) -> Texture2D:
	if name == "":
		return null
	var key: String = ALIAS.get(name, name)
	if not _tex.has(key):
		var path := "res://ui/painted/%s.svg" % key
		_tex[key] = load(path) if ResourceLoader.exists(path) else null
	return _tex[key]


static func draw(ci: CanvasItem, name: String, r: Rect2, tint: Color = Color.WHITE) -> void:
	var tex := texture(name)
	if tex != null:
		var s0 := minf(r.size.x, r.size.y)
		var sq := Rect2(r.get_center() - Vector2(s0, s0) * 0.5, Vector2(s0, s0))
		ci.draw_texture_rect(tex, sq, false, tint)
		return
	var c := r.get_center()
	var s := minf(r.size.x, r.size.y)
	match name:
		"food":
			ci.draw_circle(c + Vector2(0, s * 0.06), s * 0.36, Color("d8433a") * tint)
			ci.draw_circle(c + Vector2(-s * 0.12, -s * 0.04), s * 0.1, Color(1, 1, 1, 0.35))
			ci.draw_line(c + Vector2(0, -s * 0.26), c + Vector2(s * 0.04, -s * 0.42), Color("5a3a22"), s * 0.06)
			_leaf(ci, c + Vector2(s * 0.08, -s * 0.36), s * 0.16, Color("5fae3e") * tint)
		"wood":
			var body := Rect2(c.x - s * 0.4, c.y - s * 0.16, s * 0.68, s * 0.34)
			ci.draw_rect(body, Color("8a5a2b") * tint)
			ci.draw_line(Vector2(body.position.x, c.y - s * 0.03), Vector2(body.end.x, c.y - s * 0.03), Color("6b4220"), s * 0.03)
			ci.draw_circle(Vector2(body.end.x, c.y + s * 0.01), s * 0.17, Color("e0b878") * tint)
			_ring(ci, Vector2(body.end.x, c.y + s * 0.01), s * 0.1, s * 0.025, Color("a87a40"))
			ci.draw_circle(Vector2(body.end.x, c.y + s * 0.01), s * 0.03, Color("a87a40"))
		"gold":
			ci.draw_circle(c, s * 0.4, Color("b8862a") * tint)
			ci.draw_circle(c, s * 0.33, Color("f2c14e") * tint)
			_ring(ci, c, s * 0.24, s * 0.035, Color("c99a2e"))
			ci.draw_circle(c + Vector2(-s * 0.12, -s * 0.12), s * 0.07, Color(1, 1, 1, 0.55))
		"pop":
			var col := Color("4f6d8f") * tint
			ci.draw_circle(c + Vector2(0, -s * 0.16), s * 0.17, col)
			_half_disc(ci, c + Vector2(0, s * 0.36), s * 0.34, col)
		"renown":
			_star(ci, c, s * 0.42, s * 0.18, Color("f2c14e") * tint)
		"ship", "crate":
			var b := Rect2(c - Vector2(s, s) * 0.34, Vector2(s, s) * 0.68)
			ci.draw_rect(b, Color("a8743e") * tint)
			ci.draw_rect(b, Color("5a3a22"), false, s * 0.06)
			ci.draw_line(b.position, b.end, Color("5a3a22"), s * 0.06)
			ci.draw_line(Vector2(b.position.x, b.end.y), Vector2(b.end.x, b.position.y), Color("5a3a22"), s * 0.06)
		"menu":
			for k in 3:
				var y := c.y + (k - 1) * s * 0.22
				ci.draw_line(Vector2(c.x - s * 0.3, y), Vector2(c.x + s * 0.3, y), tint, s * 0.1, true)
		"box":
			var b := Rect2(c - Vector2(s, s) * 0.32, Vector2(s, s) * 0.64)
			_dashed_rect(ci, b, tint, s * 0.07)
		"idle":
			ci.draw_circle(c + Vector2(-s * 0.08, s * 0.05), s * 0.26, Color("f1c9a0") * tint)
			ci.draw_rect(Rect2(c.x - s * 0.4, c.y - s * 0.2, s * 0.64, s * 0.08), Color("b8955a") * tint)
			_text_z(ci, c + Vector2(s * 0.2, -s * 0.18), s * 0.2, tint)
		"army", "sword":
			_sword(ci, c, s, -45.0, tint)
			if name == "army":
				_sword(ci, c, s, 45.0, tint)
		"home":
			var pts := PackedVector2Array([c + Vector2(-s * 0.38, -s * 0.02), c + Vector2(0, -s * 0.38),
				c + Vector2(s * 0.38, -s * 0.02)])
			ci.draw_colored_polygon(pts, Color("3d6fd1") * tint)
			ci.draw_rect(Rect2(c.x - s * 0.28, c.y - s * 0.04, s * 0.56, s * 0.38), Color("f3e2bb") * tint)
			ci.draw_rect(Rect2(c.x - s * 0.07, c.y + s * 0.1, s * 0.14, s * 0.24), Color("6b4528"))
		"hero":
			_star(ci, c, s * 0.42, s * 0.2, Color("f2c14e") * tint)
			ci.draw_circle(c, s * 0.12, Color("b23a3a") * tint)
		"stop":
			ci.draw_rect(Rect2(c - Vector2(s, s) * 0.27, Vector2(s, s) * 0.54), Color("c0392b") * tint)
		"attack":
			_sword(ci, c, s * 1.1, -45.0, tint)
			_star(ci, c + Vector2(s * 0.2, -s * 0.2), s * 0.16, s * 0.07, Color("f29a3a"))
		"sound", "mute":
			var col := Color("fff3d6") * tint
			var sp := PackedVector2Array([c + Vector2(-s * 0.36, -s * 0.12), c + Vector2(-s * 0.16, -s * 0.12),
				c + Vector2(s * 0.06, -s * 0.32), c + Vector2(s * 0.06, s * 0.32), c + Vector2(-s * 0.16, s * 0.12),
				c + Vector2(-s * 0.36, s * 0.12)])
			ci.draw_colored_polygon(sp, col)
			if name == "sound":
				ci.draw_arc(c + Vector2(s * 0.08, 0), s * 0.16, -0.9, 0.9, 8, col, s * 0.06, true)
				ci.draw_arc(c + Vector2(s * 0.08, 0), s * 0.3, -0.9, 0.9, 10, col, s * 0.06, true)
			else:
				var red := Color("ff8a70")
				ci.draw_line(c + Vector2(s * 0.16, -s * 0.14), c + Vector2(s * 0.42, s * 0.14), red, s * 0.08, true)
				ci.draw_line(c + Vector2(s * 0.16, s * 0.14), c + Vector2(s * 0.42, -s * 0.14), red, s * 0.08, true)
		"settings":
			var col := Color("6b5236") * tint
			for k in 8:
				var ang := k * TAU / 8.0
				ci.draw_line(c + Vector2.from_angle(ang) * s * 0.2, c + Vector2.from_angle(ang) * s * 0.4, col, s * 0.14)
			ci.draw_circle(c, s * 0.28, col)
			ci.draw_circle(c, s * 0.12, Color("f3e2bb"))
		"group":
			ci.draw_rect(Rect2(c - Vector2(s, s) * 0.3, Vector2(s, s) * 0.6), tint, false, s * 0.08)
		"cancel":
			ci.draw_line(c - Vector2(s, s) * 0.25, c + Vector2(s, s) * 0.25, Color("c0392b") * tint, s * 0.12, true)
			ci.draw_line(c + Vector2(-s, s) * 0.25, c + Vector2(s, -s) * 0.25, Color("c0392b") * tint, s * 0.12, true)
		"lock":
			_ring(ci, c + Vector2(0, -s * 0.08), s * 0.16, s * 0.06, tint)
			ci.draw_rect(Rect2(c.x - s * 0.24, c.y - s * 0.04, s * 0.48, s * 0.34), tint)
		"age":
			_star(ci, c, s * 0.42, s * 0.3, Color("d9a441") * tint)
			ci.draw_circle(c, s * 0.2, Color("f3e2bb") * tint)
		"ransom":
			draw(ci, "gold", Rect2(r.position + Vector2(s * 0.15, s * 0.15), r.size * 0.7), tint)
			_star(ci, c + Vector2(-s * 0.25, -s * 0.25), s * 0.18, s * 0.08, Color("f2c14e"))
		"rail":
			ci.draw_line(c + Vector2(-s * 0.4, -s * 0.12), c + Vector2(s * 0.4, -s * 0.12), Color("7a8088") * tint, s * 0.06)
			ci.draw_line(c + Vector2(-s * 0.4, s * 0.12), c + Vector2(s * 0.4, s * 0.12), Color("7a8088") * tint, s * 0.06)
			for k in 5:
				var x := c.x + (k - 2) * s * 0.18
				ci.draw_line(Vector2(x, c.y - s * 0.22), Vector2(x, c.y + s * 0.22), Color("6b4528") * tint, s * 0.06)
		"treasure":
			ci.draw_rect(Rect2(c.x - s * 0.34, c.y - s * 0.12, s * 0.68, s * 0.38), Color("8a5a3b") * tint)
			ci.draw_rect(Rect2(c.x - s * 0.36, c.y - s * 0.3, s * 0.72, s * 0.2), Color("6b4220") * tint)
			ci.draw_rect(Rect2(c.x - s * 0.06, c.y - s * 0.14, s * 0.12, s * 0.14), Color("f2c14e"))
		"upgrade":
			var pts := PackedVector2Array([c + Vector2(0, -s * 0.4), c + Vector2(s * 0.34, 0), c + Vector2(s * 0.14, 0),
				c + Vector2(s * 0.14, s * 0.36), c + Vector2(-s * 0.14, s * 0.36), c + Vector2(-s * 0.14, 0), c + Vector2(-s * 0.34, 0)])
			ci.draw_colored_polygon(pts, Color("5fae3e") * tint)
		"aether":
			var pts := PackedVector2Array([c + Vector2(0, -s * 0.42), c + Vector2(s * 0.26, -s * 0.05),
				c + Vector2(0, s * 0.42), c + Vector2(-s * 0.26, -s * 0.05)])
			ci.draw_colored_polygon(pts, Color("3fe0d0") * tint)
			ci.draw_colored_polygon(PackedVector2Array([pts[0], pts[1], c + Vector2(0, -s * 0.05)]), Color("a8fff6") * tint)
			ci.draw_polyline(pts + PackedVector2Array([pts[0]]), Color("1a8f86"), maxf(1.0, s * 0.05), true)
		"bell":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, s * 0.22), c + Vector2(-s * 0.2, -s * 0.2),
				c + Vector2(0, -s * 0.32), c + Vector2(s * 0.2, -s * 0.2), c + Vector2(s * 0.3, s * 0.22)]), Color("d9a441") * tint)
			ci.draw_circle(c + Vector2(0, s * 0.28), s * 0.08, Color("9c6f22"))
		"stance":
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.3, -s * 0.32), c + Vector2(s * 0.3, -s * 0.32),
				c + Vector2(s * 0.3, s * 0.05), c + Vector2(0, s * 0.38), c + Vector2(-s * 0.3, s * 0.05)]), Color("4f6d8f") * tint)
			ci.draw_line(c + Vector2(0, -s * 0.25), c + Vector2(0, s * 0.25), Color("f3e2bb"), s * 0.08)
		"volley":
			for k in 3:
				var o := Vector2((k - 1) * s * 0.22, 0)
				ci.draw_line(c + o + Vector2(-s * 0.1, s * 0.3), c + o + Vector2(s * 0.1, -s * 0.3), Color("6b4528") * tint, s * 0.06, true)
				ci.draw_colored_polygon(PackedVector2Array([c + o + Vector2(s * 0.14, -s * 0.38), c + o + Vector2(s * 0.03, -s * 0.28),
					c + o + Vector2(s * 0.15, -s * 0.24)]), Color("a9b2bc") * tint)
		"trade":
			draw(ci, "food", Rect2(r.position, r.size * 0.6), tint)
			draw(ci, "gold", Rect2(r.position + r.size * 0.4, r.size * 0.6), tint)
		"surge":
			_star(ci, c, s * 0.44, s * 0.16, Color("3fe0d0") * tint)
			ci.draw_circle(c, s * 0.12, Color("e8fffb"))
		"flag":
			ci.draw_line(c + Vector2(-s * 0.2, s * 0.4), c + Vector2(-s * 0.2, -s * 0.4), Color("6b4528"), s * 0.07)
			ci.draw_colored_polygon(PackedVector2Array([c + Vector2(-s * 0.2, -s * 0.38), c + Vector2(s * 0.35, -s * 0.22),
				c + Vector2(-s * 0.2, -s * 0.05)]), Color("f2c14e") * tint)
		_:
			ci.draw_circle(c, s * 0.3, tint)


static func _ring(ci: CanvasItem, c: Vector2, r: float, w: float, col: Color) -> void:
	ci.draw_arc(c, r, 0.0, TAU, 32, col, w, true)


static func _half_disc(ci: CanvasItem, c: Vector2, r: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 17:
		var a := PI + PI * k / 16.0
		pts.append(c + Vector2(cos(a), sin(a)) * r)
	ci.draw_colored_polygon(pts, col)


static func _star(ci: CanvasItem, c: Vector2, ro: float, ri: float, col: Color) -> void:
	var pts := PackedVector2Array()
	for k in 10:
		var a := -PI * 0.5 + PI * k / 5.0
		var rr := ro if k % 2 == 0 else ri
		pts.append(c + Vector2(cos(a), sin(a)) * rr)
	ci.draw_colored_polygon(pts, col)
	ci.draw_polyline(pts + PackedVector2Array([pts[0]]), col.darkened(0.35), maxf(1.0, ro * 0.08), true)


static func _leaf(ci: CanvasItem, c: Vector2, size: float, col: Color) -> void:
	ci.draw_colored_polygon(PackedVector2Array([c, c + Vector2(size, -size * 0.4), c + Vector2(size * 1.4, size * 0.1),
		c + Vector2(size * 0.5, size * 0.3)]), col)


static func _sword(ci: CanvasItem, c: Vector2, s: float, deg: float, tint: Color) -> void:
	var d := Vector2.UP.rotated(deg_to_rad(deg))
	var n := d.orthogonal()
	ci.draw_line(c - d * s * 0.3, c + d * s * 0.4, Color("d6dde4") * tint, s * 0.09, true)
	ci.draw_line(c - d * s * 0.22 - n * s * 0.14, c - d * s * 0.22 + n * s * 0.14, Color("9c6f22") * tint, s * 0.08, true)
	ci.draw_line(c - d * s * 0.22, c - d * s * 0.4, Color("6b4528") * tint, s * 0.08, true)


static func _dashed_rect(ci: CanvasItem, b: Rect2, col: Color, w: float) -> void:
	var corners := [b.position, Vector2(b.end.x, b.position.y), b.end, Vector2(b.position.x, b.end.y)]
	for k in 4:
		var a: Vector2 = corners[k]
		var e: Vector2 = corners[(k + 1) % 4]
		for t in 4:
			var t0 := t / 4.0
			ci.draw_line(a.lerp(e, t0), a.lerp(e, t0 + 0.14), col, w, true)


static func _text_z(ci: CanvasItem, p: Vector2, s: float, col: Color) -> void:
	ci.draw_polyline(PackedVector2Array([p, p + Vector2(s, 0), p + Vector2(0, s), p + Vector2(s, s)]), col, s * 0.22, true)


## A Control that draws one icon.
class IconRect:
	extends Control
	var icon := ""
	var tint := Color.WHITE

	func _init(p_icon: String = "", size: float = 28.0) -> void:
		icon = p_icon
		custom_minimum_size = Vector2(size, size)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		_update_material()

	func set_icon(n: String) -> void:
		icon = n
		_update_material()
		queue_redraw()

	func _update_material() -> void:
		texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		material = null if icon in Icons.KEEP_COLOR or Icons.texture(icon) != null else Icons.mono_material()

	func _draw() -> void:
		if icon != "":
			Icons.draw(self, icon, Rect2(Vector2.ZERO, size), tint)
