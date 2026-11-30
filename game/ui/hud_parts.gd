class_name HudParts
## Pieces of the v0.11 match HUD, drawn in the war-table style (brass, oxblood,
## parchment). `k` is UI units per mockup pixel, as in FrontEnd.

const T := preload("res://ui/ui_theme.gd")
const NIGHT := Color("120c08")
const EDGE := Color("5a4a30")
const PARCH := Color("ead9ad")
const PARCH_INK := Color("2e2014")


## The Age as a roman numeral in a brass ring that fills while aging up.
class AgeRing:
	extends Control
	var k := 2.0
	var age := 1
	var frac := 0.0

	func _init(p_k: float) -> void:
		k = p_k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(36, 36) * k
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func set_state(p_age: int, p_frac: float) -> void:
		if p_age == age and absf(p_frac - frac) < 0.004:
			return
		age = p_age
		frac = p_frac
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		FrontEnd.fill(self, r, T.R_SM, Color("3a1d19"), T.BRASS, 1.5 * k)
		if frac > 0.0:
			var h := (r.size.y - 4 * k) * frac
			FrontEnd.fill(self, Rect2(Vector2(2 * k, r.size.y - 2 * k - h), Vector2(r.size.x - 4 * k, h)), T.R_SM - 2 * k, Color(0.95, 0.85, 0.57, 0.35))
		FrontEnd.center_text(self, T.title_font(), ["", "I", "II", "III"][clampi(age, 0, 3)], roundi(13 * k),
			Rect2(Vector2.ZERO, size), T.INK)


## Shipment button for the top bar: a crate in a square that fills with blue as
## Renown builds up, glows when a shipment is ready, dims while one is on its way.
class ShipChip:
	extends FrontEnd.Drawn
	var frac := 0.0
	var is_ready := false
	var en_route := false

	func _init(p_k: float) -> void:
		super(p_k)
		custom_minimum_size = Vector2(36, 36) * k
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func update_state(pl: SimWorld.Player) -> void:
		var f := clampf(float(pl.renown) / pl.ship_cost(), 0.0, 1.0)
		var er := pl.ship_card != SimWorld.NO_ID
		var rd := f >= 1.0 and not er
		if absf(f - frac) < 0.004 and er == en_route and rd == is_ready and not rd:
			return
		frac = f
		en_route = er
		is_ready = rd
		queue_redraw()

	func _process(_d: float) -> void:
		if is_ready:
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rad := float(T.R_SM)
		if is_ready:
			var p := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
			FrontEnd.fill(self, r.grow(2 * k + p * 2 * k), rad + 2 * k + p * 2 * k, Color(0.95, 0.85, 0.57, 0.25 + 0.2 * p))
			FrontEnd.fill(self, r, rad, Color("3a2c14"), Color("f3d892"), 1.5 * k)
		else:
			FrontEnd.fill(self, r, rad, NIGHT, EDGE, maxf(1.0, k * 0.75))
			if frac > 0.0 and not en_route:
				# Fill along the bottom edge like a gauge.
				var h := (r.size.y - 4 * k) * frac
				FrontEnd.fill(self, Rect2(Vector2(2 * k, r.size.y - 2 * k - h), Vector2(r.size.x - 4 * k, h)), T.R_SM - 2 * k, Color(0.44, 0.66, 0.78, 0.45))
		var isz := 22.0 * k
		Icons.draw(self, "crate", Rect2((size - Vector2(isz, isz)) * 0.5, Vector2(isz, isz)), Color(1, 1, 1, 0.5 if en_route else 1.0))


## A stack of message pills under the top bar, newest on top. Plain messages
## fade after a few seconds; the attack pill stays while the attack goes on.
class PillStack:
	extends VBoxContainer
	signal go_pressed
	var k := 2.0
	var _attack: PanelContainer = null
	var _attack_title: Label
	var _attack_sub: Label

	func _init(p_k: float) -> void:
		k = p_k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_theme_constant_override("separation", roundi(6 * k))

	## kind: "info", "good", "idle"
	func push(text: String, kind: String = "info", secs: float = 2.8, icon: String = "") -> void:
		# The same message again just refreshes the old pill.
		for c in get_children():
			if c != _attack and c.has_meta("text") and c.get_meta("text") == text:
				c.set_meta("t", secs)
				return
		var p := PanelContainer.new()
		p.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.set_meta("text", text)
		p.set_meta("t", secs)
		var sb := StyleBoxFlat.new()
		sb.set_corner_radius_all(T.R_SM)
		sb.content_margin_left = 8 * k
		sb.content_margin_right = 12 * k
		sb.content_margin_top = 5 * k
		sb.content_margin_bottom = 5 * k
		sb.set_border_width_all(maxi(1, roundi(k * 0.75)))
		var col := Color("e6dcc6")
		match kind:
			"good":
				sb.bg_color = Color(0.25, 0.42, 0.18, 0.92)
				sb.border_color = Color("8fbf5a")
				col = Color("f4f8ec")
			"idle":
				sb.bg_color = Color(0.07, 0.05, 0.03, 0.92)
				sb.border_color = T.BRASS
				col = Color("f3d892")
			_:
				sb.bg_color = Color(0.07, 0.05, 0.03, 0.9)
				sb.border_color = EDGE
		p.add_theme_stylebox_override("panel", sb)
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", roundi(8 * k))
		h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		p.add_child(h)
		if icon != "":
			h.add_child(Icons.IconRect.new(icon, 20 * k))
		var l := T.label(text, roundi(13 * k), col, T.bold_font())
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.custom_minimum_size.x = minf(T.bold_font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(13 * k)).x + 2, 300 * k)
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		h.add_child(l)
		add_child(p)
		move_child(p, 1 if _attack != null and _attack.visible else 0)
		# At most four plain pills.
		var plain: Array = []
		for c in get_children():
			if c != _attack:
				plain.append(c)
		while plain.size() > 4:
			var old: Node = plain.pop_back()
			old.queue_free()

	func set_attack(on: bool, title: String = "", sub: String = "") -> void:
		if not on:
			if _attack != null:
				_attack.visible = false
			return
		if _attack == null:
			_attack = PanelContainer.new()
			_attack.mouse_filter = Control.MOUSE_FILTER_STOP
			var sb := StyleBoxFlat.new()
			sb.bg_color = Color("7c1c13")
			sb.border_color = T.RED
			sb.set_border_width_all(roundi(1.5 * k))
			sb.set_corner_radius_all(T.R_SM)
			sb.content_margin_left = 8 * k
			sb.content_margin_right = 6 * k
			sb.content_margin_top = 6 * k
			sb.content_margin_bottom = 6 * k
			sb.shadow_color = Color(0, 0, 0, 0.5)
			sb.shadow_size = roundi(6 * k)
			_attack.add_theme_stylebox_override("panel", sb)
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", roundi(8 * k))
			_attack.add_child(h)
			var ic := Icons.IconRect.new("attack", 26 * k)
			ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			h.add_child(ic)
			var v := VBoxContainer.new()
			v.add_theme_constant_override("separation", roundi(2 * k))
			v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			v.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(v)
			_attack_title = T.label("", roundi(13 * k), Color("fff0c4"), T.title_font())
			v.add_child(_attack_title)
			_attack_sub = T.label("", roundi(12 * k), Color("f2c9b8"), T.bold_font())
			v.add_child(_attack_sub)
			var go := FrontEnd.Plaque.new("Go", k * 0.62, true)
			go.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			go.pressed.connect(func() -> void: go_pressed.emit())
			h.add_child(go)
			add_child(_attack)
		_attack.visible = true
		move_child(_attack, 0)
		_attack_title.text = title
		_attack_sub.text = sub

	func attack_rect() -> Rect2:
		return _attack.get_global_rect() if _attack != null and _attack.visible else Rect2()

	func _process(delta: float) -> void:
		for c in get_children():
			if c == _attack or not c.has_meta("t"):
				continue
			var t: float = c.get_meta("t") - delta
			c.set_meta("t", t)
			(c as CanvasItem).modulate.a = clampf(t / 0.4, 0.0, 1.0)
			if t <= 0.0:
				c.queue_free()


## A pill on the screen edge pointing at an attack that's off screen.
class EdgeArrow:
	extends FrontEnd.Drawn
	var dir := Vector2.LEFT
	var count := 0

	func _init(p_k: float) -> void:
		super(p_k)
		custom_minimum_size = Vector2(58, 40) * k
		size = custom_minimum_size
		visible = false

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		FrontEnd.fill(self, r, T.R_SM, Color(0.42, 0.09, 0.06, 0.92), T.RED, 1.5 * k)
		var c := Vector2(13 * k, r.size.y * 0.5)
		var a := atan2(dir.y, dir.x)
		var tip := c + Vector2(cos(a), sin(a)) * 7 * k
		var b1 := c + Vector2(cos(a + 2.5), sin(a + 2.5)) * 7 * k
		var b2 := c + Vector2(cos(a - 2.5), sin(a - 2.5)) * 7 * k
		draw_polyline(PackedVector2Array([b1, tip, b2]), Color("fff0c4"), 2.6 * k, true)
		Icons.draw(self, "attack", Rect2(Vector2(24 * k, (r.size.y - 20 * k) * 0.5), Vector2(20, 20) * k))
		if count > 0:
			FrontEnd.center_text(self, T.title_font(), str(count), roundi(13 * k), Rect2(Vector2(42 * k, 0), Vector2(14 * k, r.size.y)), Color("fff0c4"))


## One entry of a building's queue: portrait, group size and progress. Tap to cancel.
class QueueChip:
	extends FrontEnd.Drawn
	var tex: Texture2D
	var icon_name := ""
	var label := ""
	var prog := -1.0

	func _init(p_k: float, p_tex: Texture2D, p_icon: String, p_text: String, p_prog: float, wide: bool) -> void:
		super(p_k)
		tex = p_tex
		icon_name = p_icon
		label = p_text
		prog = p_prog
		var tw := T.title_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12 * k)).x
		custom_minimum_size = Vector2(maxf(40 * k + tw, 64 * k if wide else 0.0), 40 * k)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		FrontEnd.fill(self, r, T.R_SM, NIGHT if not _down else Color("2a1411"), EDGE, maxf(1.0, k * 0.75))
		if prog >= 0.0:
			FrontEnd.fill(self, Rect2(Vector2(k, k), Vector2((r.size.x - 2 * k) * prog, r.size.y - 2 * k)), T.R_SM - k, Color(0.44, 0.66, 0.78, 0.3))
		var isz := 30 * k
		var ir := Rect2(Vector2(4 * k, (r.size.y - isz) * 0.5), Vector2(isz, isz))
		if tex != null:
			draw_texture_rect(tex, ir, false)
		else:
			Icons.draw(self, icon_name, ir.grow(-3 * k))
		var f := T.title_font()
		var fs := roundi(12 * k)
		var y := (r.size.y - (f.get_ascent(fs) + f.get_descent(fs))) * 0.5 + f.get_ascent(fs)
		draw_string(f, Vector2(ir.end.x + 4 * k, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, T.INK)


## A unit type in a mixed selection: portrait, count and name. Tap keeps only
## this type; hold drops it.
class TypeChip:
	extends FrontEnd.Drawn
	var tex: Texture2D
	var count := 0
	var label := ""

	func _init(p_k: float, p_tex: Texture2D, p_count: int, p_label: String) -> void:
		super(p_k)
		tex = p_tex
		count = p_count
		label = p_label
		var f := T.title_font()
		var w := 48 * k + f.get_string_size(str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(14 * k)).x \
			+ T.bold_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12.5 * k)).x + 6 * k
		custom_minimum_size = Vector2(w, 44 * k)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		FrontEnd.fill(self, r, T.R_SM, Color("2a1712") if not _down else Color("3a1d19"), T.BRASS, 1.5 * k)
		var d := 36 * k
		var cr := Rect2(Vector2(3 * k, (r.size.y - d) * 0.5), Vector2(d, d))
		FrontEnd.fill(self, cr, T.R_SM - 3 * k, NIGHT)
		if tex != null:
			draw_texture_rect(tex, cr, false)
		var f := T.title_font()
		var fs := roundi(14 * k)
		var y := (r.size.y - (f.get_ascent(fs) + f.get_descent(fs))) * 0.5 + f.get_ascent(fs)
		var x := cr.end.x + 5 * k
		draw_string(f, Vector2(x, y), str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, fs, T.INK)
		x += f.get_string_size(str(count), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 5 * k
		draw_string(T.bold_font(), Vector2(x, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12.5 * k), T.INK_SOFT)


## The "Colony Age" ribbon that drops in when an Age is reached.
class AgeBanner:
	extends Control
	var k := 2.0
	var title := ""
	var sub := ""
	var _t := 0.0

	func _init(p_k: float) -> void:
		k = p_k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		visible = false
		custom_minimum_size = Vector2(300, 80) * k
		size = custom_minimum_size

	func play(p_title: String, p_sub: String) -> void:
		title = p_title
		sub = p_sub
		_t = 0.0
		visible = true
		queue_redraw()

	func _process(delta: float) -> void:
		if not visible:
			return
		_t += delta
		modulate.a = clampf(_t / 0.25, 0.0, 1.0) * clampf((4.0 - _t) / 0.5, 0.0, 1.0)
		if _t >= 4.0:
			visible = false

	func _draw() -> void:
		var w := 280.0 * k
		var h := 48.0 * k
		var x0 := (size.x - w) * 0.5
		var n := w * 0.07
		var pts := PackedVector2Array([Vector2(x0, 0), Vector2(x0 + w, 0), Vector2(x0 + w - n, h * 0.5),
			Vector2(x0 + w, h), Vector2(x0, h), Vector2(x0 + n, h * 0.5)])
		var top := Color("c9412f")
		var bot := Color("6a160f")
		draw_polygon(pts, PackedColorArray([top, top, top.lerp(bot, 0.5), bot, bot, top.lerp(bot, 0.5)]))
		FrontEnd.center_text(self, T.title_font(), title.to_upper(), roundi(22 * k), Rect2(Vector2(x0, 0), Vector2(w, h)), Color("fff0c4"))
		if sub != "":
			var f := T.body_font()
			var fs := roundi(13 * k)
			var tw := f.get_string_size(sub, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 20 * k
			var sr := Rect2(Vector2((size.x - tw) * 0.5, h + 6 * k), Vector2(tw, 22 * k))
			FrontEnd.fill(self, sr, T.R_SM, Color(0.07, 0.05, 0.03, 0.82))
			FrontEnd.center_text(self, f, sub, fs, sr, Color("fff0c4"))


## A first-match step card on parchment: step dots, title, text, Next / Skip.
class CoachCard:
	extends PanelContainer
	signal next_pressed
	signal skip_pressed
	var k := 2.0
	var _step: Label
	var _title: Label
	var _text: Label
	var _dots: HBoxContainer

	func _init(p_k: float) -> void:
		k = p_k
		mouse_filter = Control.MOUSE_FILTER_STOP
		var sb := StyleBoxFlat.new()
		sb.bg_color = PARCH
		sb.border_color = T.BRASS_DARK
		sb.set_border_width_all(roundi(1.5 * k))
		sb.set_corner_radius_all(T.R_LG)
		sb.set_content_margin_all(12 * k)
		sb.shadow_color = Color(0, 0, 0, 0.5)
		sb.shadow_size = roundi(8 * k)
		add_theme_stylebox_override("panel", sb)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", roundi(6 * k))
		add_child(v)
		var head := HBoxContainer.new()
		v.add_child(head)
		_step = T.label("", roundi(11 * k), Color("6b4a1e"), T.title_font())
		_step.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_step.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		head.add_child(_step)
		var skip := _Link.new(k, "Skip")
		skip.pressed.connect(func() -> void: skip_pressed.emit())
		head.add_child(skip)
		_title = T.label("", roundi(18 * k), PARCH_INK, T.title_font())
		v.add_child(_title)
		_text = T.label("", roundi(15 * k), PARCH_INK, T.body_font())
		_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(_text)
		var foot := HBoxContainer.new()
		foot.add_theme_constant_override("separation", roundi(6 * k))
		v.add_child(foot)
		_dots = HBoxContainer.new()
		_dots.add_theme_constant_override("separation", roundi(6 * k))
		_dots.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_dots.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		foot.add_child(_dots)
		var nx := FrontEnd.Plaque.new("Next", k * 0.62, true)
		nx.pressed.connect(func() -> void: next_pressed.emit())
		foot.add_child(nx)

	func set_step(i: int, n: int, title: String, text: String, last: bool) -> void:
		_step.text = "FIRST STEPS · %d OF %d" % [i + 1, n]
		_title.text = title
		_text.text = text
		for c in _dots.get_children():
			c.queue_free()
		for d in n:
			var p := Panel.new()
			p.custom_minimum_size = Vector2(18 if d == i else 6, 5) * k
			var sb := StyleBoxFlat.new()
			sb.bg_color = T.BRASS_DARK if d == i else Color("c9b585")
			sb.set_corner_radius_all(roundi(3 * k))
			p.add_theme_stylebox_override("panel", sb)
			p.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_dots.add_child(p)
		var nx := (get_child(0).get_child(3) as HBoxContainer).get_child(1) as FrontEnd.Plaque
		nx.label = "Done" if last else "Next"
		nx.queue_redraw()


class _Link:
	extends FrontEnd.Drawn
	var label := ""

	func _init(p_k: float, p_text: String) -> void:
		super(p_k)
		label = p_text
		custom_minimum_size = Vector2(T.bold_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(13 * k)).x + 16 * k, 30 * k)

	func _draw() -> void:
		var f := T.bold_font()
		var fs := roundi(13 * k)
		FrontEnd.center_text(self, f, label, fs, Rect2(Vector2.ZERO, size), Color("5a3a1a"))
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y := size.y * 0.5 + f.get_descent(fs) + k
		draw_line(Vector2((size.x - w) * 0.5, y), Vector2((size.x + w) * 0.5, y), Color("5a3a1a"), maxf(1.0, k * 0.7))


## A health / progress bar with its numbers centred in it exactly.
class HpBar:
	extends Control
	var frac := 1.0
	var text := ""
	var fill := Color("6f9a4a")
	var font_size := 14

	func _init(p_font: int = 14) -> void:
		font_size = p_font
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_bar(p_frac: float, p_text: String, p_fill: Color) -> void:
		if is_equal_approx(p_frac, frac) and p_text == text and p_fill == fill:
			return
		frac = clampf(p_frac, 0.0, 1.0)
		text = p_text
		fill = p_fill
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rad := minf(4.0, r.size.y * 0.3)
		FrontEnd.fill(self, r, rad, Color("120c08"), Color("3a2c1c"), 1.0)
		if frac > 0.0:
			FrontEnd.fill(self, Rect2(Vector2(1, 1), Vector2((r.size.x - 2) * frac, r.size.y - 2)), rad, fill)
		if text != "":
			var f := T.bold_font()
			# Outline first so the numbers read on any fill colour.
			var asc := f.get_ascent(font_size)
			var desc := f.get_descent(font_size)
			var y := (r.size.y - (asc + desc)) * 0.5 + asc
			draw_string_outline(f, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font_size, 4, Color(0, 0, 0, 0.75))
			draw_string(f, Vector2(0, y), text, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, font_size, T.CREAM)
