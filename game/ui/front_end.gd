class_name FrontEnd
extends Control
## The war-table front end: a title page and a New Game page drawn over a
## painted map on a table. It covers the whole screen (the match HUD sits
## hidden behind it) and only emits signals; the HUD wires them up.
##
## Sizes follow the 360x780 mockup: `k` UI units per mockup pixel (2.0 on a
## portrait phone, 1.5 in landscape and on desktop).

signal begin(difficulty: int, faction: int)
signal continue_game
signal open_decks(faction: int)
signal open_settings
signal open_help

const T := preload("res://ui/ui_theme.gd")
const TABLE_TALL := preload("res://ui/brand/table_portrait.jpg")
const TABLE_WIDE := preload("res://ui/brand/table_landscape.jpg")
const LOCK := preload("res://ui/brand/title_lock.png")
const FACTION_ART := [preload("res://ui/brand/faction_aurelian.png"), preload("res://ui/brand/faction_kossar.png")]
const MAP_ART := [preload("res://ui/brand/map_0.jpg"), preload("res://ui/brand/map_1.jpg"), preload("res://ui/brand/map_2.jpg"),
	preload("res://ui/brand/map_3.jpg"), preload("res://ui/brand/map_4.jpg"), preload("res://ui/brand/map_5.jpg")]
const MAP_SHORT := ["Expanse", "River", "Highlands", "Lakes", "Prairie", "Frozen Pass"]
const TRAITS := [
	[["musket", "Musket lines"], ["cannon", "Heavy guns"], ["tower", "Strong forts"]],
	[["horse", "Fast riders"], ["hunt", "Early raids"], ["renown", "Ataman perks"]],
]
const OPP_HINT := [
	"Builds slowly and attacks rarely. Good for learning.",
	"Builds a steady army and attacks every few minutes.",
	"Fast economy, early raids and frequent attacks.",
]
const SIZES := [112, 144, 176]

const INK_DARK := Color("2e2014") ## text on parchment
const INK_FAINT := Color("8c806b")
const BRASS_HI := Color("f3d892")
const EDGE := Color("5a4a30") ## dark brass hairline
const NIGHT := Color("120c08")

var page := "title"
var faction := 0
var difficulty := 1
## Where the HUD keeps clear of notches and rounded corners.
var safe_src: Control
var k := 2.0
var _tall := true
var _bg: TextureRect
var _content: Control
var _save_sub := ""
var _has_save := false
var _flash: Label
var _flash_t := 0.0
var _leaving := false


func _init() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS


func _ready() -> void:
	faction = clampi(GameConfig.faction, 0, Defs.FACTIONS.size() - 1)
	difficulty = clampi(GameConfig.difficulty, 0, 2)
	_read_save()
	_bg = TextureRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_bg)
	_flash = T.label("", 18, T.INK, T.bold_font())
	_flash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_flash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_flash.visible = false
	get_viewport().size_changed.connect(_rebuild)
	_rebuild()


func _read_save() -> void:
	var d := SaveGame.read()
	_has_save = not d.is_empty()
	if not _has_save:
		return
	var f := int((d.get("extra", {}) as Dictionary).get("faction", 0))
	var diff := 1
	var ais: Array = d.get("ais", [])
	if ais.size() > 0 and ais[0] is Dictionary:
		diff = int(ais[0].get("difficulty", 1))
	var tick := int((d.get("world", {}) as Dictionary).get("tick", 0))
	_save_sub = "%s · %s · %d:%02d" % [Defs.FACTIONS[clampi(f, 0, Defs.FACTIONS.size() - 1)]["name"],
		["Easy", "Normal", "Hard"][clampi(diff, 0, 2)], tick / 600, (tick / 10) % 60]


func show_page(p: String) -> void:
	page = p
	_rebuild()
	_content.modulate.a = 0.0
	create_tween().tween_property(_content, "modulate:a", 1.0, 0.16)


## Refreshes the page (after a dialog changed a setting or the deck).
func refresh() -> void:
	_rebuild()


## A short message in a pill near the bottom (the HUD's toasts are hidden).
func flash(text: String, secs: float = 2.2) -> void:
	_flash.text = text
	_flash_t = secs
	_flash.visible = true
	_place_flash()


## Fades the table away as the match starts underneath.
func leave() -> void:
	_leaving = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween().set_parallel(true)
	tw.tween_property(self, "modulate:a", 0.0, 0.45).set_ease(Tween.EASE_IN)
	if _content != null:
		tw.tween_property(_content, "position:y", _content.position.y + 30 * k, 0.45).set_ease(Tween.EASE_IN)
	tw.chain().tween_callback(queue_free)


func _process(delta: float) -> void:
	if _flash_t > 0.0:
		_flash_t -= delta
		_flash.modulate.a = clampf(_flash_t / 0.3, 0.0, 1.0)
		if _flash_t <= 0.0:
			_flash.visible = false


## The HUD's safe area, with at least the mockup's own margins (and clear of
## a camera hole at the top).
func _safe_rect() -> Rect2:
	var vp := get_viewport_rect().size
	var r := Rect2(Vector2.ZERO, vp)
	if safe_src != null and is_instance_valid(safe_src) and safe_src.get_global_rect().size.x > 0:
		r = safe_src.get_global_rect()
	var l := maxf(r.position.x, 12.0 * k)
	var t := maxf(r.position.y, (34.0 if _tall else 12.0) * k)
	var rr := maxf(vp.x - r.end.x, 12.0 * k)
	var b := maxf(vp.y - r.end.y, 14.0 * k)
	return Rect2(l, t, vp.x - l - rr, vp.y - t - b)


func _rebuild() -> void:
	if _leaving:
		return
	var vp := get_viewport_rect().size
	_tall = vp.y > vp.x
	k = minf(vp.x / 360.0, vp.y / 780.0) if _tall else clampf(vp.y / (640.0 if Hud.pc_layout() else 500.0), 1.0, 2.0)
	_bg.texture = TABLE_TALL if _tall else TABLE_WIDE
	if _content != null:
		_content.queue_free()
	_content = Control.new()
	_content.set_anchors_preset(Control.PRESET_FULL_RECT)
	_content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_content)
	if page == "new":
		_build_new()
	else:
		_build_title()
	if _flash.get_parent() != null:
		_flash.get_parent().remove_child(_flash)
	add_child(_flash)
	_flash.add_theme_font_size_override("font_size", roundi(15 * k))
	var sb := T.box(Color(NIGHT, 0.92), T.BRASS_DARK, 1, 4, 4, roundi(10 * k))
	sb.set_corner_radius_all(T.R_SM)
	_flash.add_theme_stylebox_override("normal", sb)
	_place_flash()


func _place_flash() -> void:
	var vp := get_viewport_rect().size
	_flash.reset_size()
	var s := _flash.get_combined_minimum_size()
	_flash.size = s
	_flash.position = Vector2((vp.x - s.x) * 0.5, _safe_rect().end.y - s.y - (110 if page == "new" else 20) * k)


# --- Title page ---------------------------------------------------------------

func _build_title() -> void:
	var vp := get_viewport_rect().size
	var safe := _safe_rect()
	var lock := TextureRect.new()
	lock.texture = LOCK
	lock.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	lock.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	lock.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var lw := minf(400.0 * k, vp.x)
	lock.size = Vector2(lw, lw * LOCK.get_height() / LOCK.get_width())
	lock.position = Vector2((vp.x - lw) * 0.5, safe.position.y + (vp.y * 0.07 if _tall else -4.0 * k))
	_content.add_child(lock)

	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", roundi(12 * k))
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_content.add_child(stack)
	var cont: Plaque = null
	if _has_save:
		cont = Plaque.new("Continue", k, true, "", _save_sub)
		cont.pressed.connect(func() -> void: continue_game.emit())
	var newc := Plaque.new("New Game", k, not _has_save)
	newc.pressed.connect(func() -> void: show_page("new"))
	if _tall:
		if cont != null:
			stack.add_child(cont)
		stack.add_child(newc)
	else:
		var r1 := _hrow(stack, 12)
		if cont != null:
			r1.add_child(cont)
		r1.add_child(newc)
		for c in r1.get_children():
			(c as Control).size_flags_horizontal = Control.SIZE_EXPAND_FILL
			(c as Control).size_flags_stretch_ratio = 1.0
	var r2 := _hrow(stack, 10)
	var decks := Plaque.new("Decks", k, false, "crate")
	decks.small = true
	decks.pressed.connect(func() -> void: open_decks.emit(faction))
	var sets := Plaque.new("Settings", k, false, "settings")
	sets.small = true
	sets.pressed.connect(func() -> void: open_settings.emit())
	var row_btns: Array[Plaque] = [decks, sets]
	# PC: a way out of the game from the title page.
	if Hud.pc_layout():
		var quit := Plaque.new("Quit", k, false)
		quit.small = true
		quit.pressed.connect(func() -> void:
			GameConfig.remember_window()
			GameConfig.save_settings()
			get_tree().quit())
		row_btns.append(quit)
	for b: Plaque in row_btns:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r2.add_child(b)
	var help := Plaque.new("How to play", k, false)
	help.small = true
	help.pressed.connect(func() -> void: open_help.emit())
	stack.add_child(help)
	var ver := T.label("v%s" % GameVersion.VERSION, roundi(12.5 * k), INK_FAINT)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stack.add_child(ver)
	var w := (safe.size.x - 2.0 * 6.0 * k) if _tall else minf(560.0 * k, safe.size.x)
	var h := stack.get_combined_minimum_size().y
	stack.size = Vector2(w, h)
	stack.position = Vector2((vp.x - w) * 0.5, safe.end.y - h - (14 if _tall else 6) * k)


# --- New Campaign page --------------------------------------------------------

func _build_new() -> void:
	var vp := get_viewport_rect().size
	var safe := _safe_rect()
	# Header: back button and title.
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(12 * k))
	head.mouse_filter = Control.MOUSE_FILTER_IGNORE
	head.position = Vector2(safe.position.x, safe.position.y - (20 if _tall else 4) * k)
	head.size = Vector2(safe.size.x, 44 * k)
	_content.add_child(head)
	var back := BackButton.new(k)
	back.pressed.connect(func() -> void: show_page("title"))
	head.add_child(back)
	var ht := T.label("New Game", roundi(22 * k), T.INK, T.title_font())
	ht.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	ht.add_theme_constant_override("shadow_offset_y", roundi(2 * k))
	ht.add_theme_constant_override("shadow_outline_size", roundi(4 * k))
	head.add_child(ht)

	# Begin, fixed at the bottom.
	var start := Plaque.new("Begin", k, true)
	start.pressed.connect(func() -> void:
		GameConfig.faction = faction
		GameConfig.difficulty = difficulty
		begin.emit(difficulty, faction))
	var sw := safe.size.x if _tall else minf(420.0 * k, safe.size.x)
	var sh := start.get_combined_minimum_size().y
	start.size = Vector2(sw, sh)
	start.position = Vector2((vp.x - sw) * 0.5, safe.end.y - sh - 8 * k)
	_content.add_child(start)

	# The options card between them.
	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.09, 0.06, 0.04, 0.93)
	sb.border_color = Color(T.BRASS, 0.45)
	sb.set_border_width_all(maxi(1, roundi(k * 0.75)))
	sb.set_corner_radius_all(T.R_LG)
	sb.shadow_color = Color(0, 0, 0, 0.5)
	sb.shadow_size = roundi(10 * k)
	sb.set_content_margin_all(12 * k)
	card.add_theme_stylebox_override("panel", sb)
	var top := head.position.y + head.size.y + 12 * k
	var bottom := start.position.y - 12 * k
	var cw := safe.size.x + 8 * k
	card.position = Vector2((vp.x - cw) * 0.5, top)
	card.size = Vector2(cw, bottom - top)
	_content.add_child(card)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	card.add_child(sc)
	var v: BoxContainer
	var left: VBoxContainer
	var right: VBoxContainer
	var third: VBoxContainer
	# Upright: one column. Landscape: side and land; on a wide screen the
	# opponent gets a third column so nothing needs scrolling.
	var wide := not _tall and card.size.x >= 1050.0 * k
	if _tall:
		left = _vbox()
		sc.add_child(left)
		right = left
		third = left
		v = left
	else:
		v = HBoxContainer.new()
		v.add_theme_constant_override("separation", roundi(18 * k))
		sc.add_child(v)
		left = _vbox()
		right = _vbox()
		v.add_child(left)
		v.add_child(right)
		third = right
		if wide:
			third = _vbox()
			v.add_child(third)
			third.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL

	left.add_child(_sec("Choose your side"))
	var fr := _hrow(left, 9)
	for f in Defs.FACTIONS.size():
		var ff := f
		var fc := FactionCard.new(k, f, f == faction)
		fc.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		fc.pressed.connect(func() -> void:
			faction = ff
			GameConfig.faction = ff
			_rebuild())
		fr.add_child(fc)

	right.add_child(_sec("Land"))
	var mt := clampi(GameConfig.map_type, 0, MAP_ART.size() - 1)
	for row in 2:
		var br := _hrow(right, 8)
		for col in 3:
			var b := row * 3 + col
			var chip := BiomeChip.new(k, MAP_ART[b], MAP_SHORT[b], b == mt, 60.0 if _tall else 50.0)
			chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			chip.pressed.connect(func() -> void:
				GameConfig.map_type = b
				GameConfig.save_settings()
				_rebuild())
			br.add_child(chip)
	var land := T.label(MapGen.BLURB[mt], roundi(13.5 * k), T.INK_SOFT, T.body_font())
	land.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(land)
	var size_i := maxi(0, SIZES.find(GameConfig.map_size))
	var seg := Segment.new(k, ["Small", "Medium", "Large"], size_i if SIZES.has(GameConfig.map_size) else 1)
	seg.changed.connect(func(i: int) -> void:
		GameConfig.map_size = SIZES[i]
		GameConfig.save_settings())
	right.add_child(seg)
	var deck := DeckRow.new(k, faction)
	deck.pressed.connect(func() -> void: open_decks.emit(faction))
	(left if wide else right).add_child(deck)
	third.add_child(_sec("Opponent"))
	var hint := T.label(OPP_HINT[difficulty], roundi(13.5 * k), T.INK_SOFT, T.body_font())
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var opp := Segment.new(k, ["Easy", "Normal", "Hard"], difficulty)
	opp.changed.connect(func(i: int) -> void:
		difficulty = i
		GameConfig.difficulty = i
		GameConfig.save_settings()
		hint.text = OPP_HINT[i])
	third.add_child(opp)
	third.add_child(hint)
	# Who they are and how they play, how the match starts, and a Treaty.
	var opt := func(label: String, names: Array, sel: int, cb: Callable) -> void:
		third.add_child(_sub(label))
		var sg := Segment.new(k * 0.85, names, sel)
		sg.changed.connect(func(i: int) -> void:
			cb.call(i)
			GameConfig.save_settings())
		third.add_child(sg)
	var fac_names: Array = ["Other side"]
	for fd: Dictionary in Defs.FACTIONS:
		fac_names.append(str(fd["name"]).split(" ")[0])
	opt.call("Their side", fac_names, GameConfig.ai_faction + 1, func(i: int) -> void: GameConfig.ai_faction = i - 1)
	opt.call("Their style", ["Random", "Rusher", "Boomer", "Turtle"], GameConfig.ai_style + 1,
		func(i: int) -> void: GameConfig.ai_style = i - 1)
	opt.call("Start", ["Standard", "Quick Frontier"], GameConfig.start_mode, func(i: int) -> void: GameConfig.start_mode = i)
	var treaties := [0, 5, 10, 15]
	opt.call("Treaty (no fighting)", ["None", "5 min", "10 min", "15 min"], maxi(0, treaties.find(GameConfig.treaty_min)),
		func(i: int) -> void: GameConfig.treaty_min = treaties[i])


## A small label above a row of choices.
func _sub(text: String) -> Control:
	var l := T.label(text, roundi(12.5 * k), T.INK_SOFT, T.bold_font())
	return l


func _vbox() -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", roundi(8 * k))
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return v


func _hrow(parent: Control, sep: float) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", roundi(sep * k))
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(h)
	return h


func _sec(text: String) -> Control:
	var l := T.label(text.to_upper(), roundi(12 * k), T.BRASS, T.title_font())
	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_top", roundi(4 * k))
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_child(l)
	return m


# --- Drawing helpers ----------------------------------------------------------

## A rounded rectangle filled with a vertical gradient. `stops` is a list of
## [t, Color] with t from 0 (top) to 1 (bottom).
static func grad_rrect(ci: CanvasItem, r: Rect2, radius: float, stops: Array) -> void:
	radius = minf(radius, minf(r.size.x, r.size.y) * 0.5)
	var ys: Array[float] = []
	for i in 7:
		var a := float(i) / 6.0
		ys.append(radius * (1.0 - cos(a * PI * 0.5)))
		ys.append(r.size.y - radius * (1.0 - cos(a * PI * 0.5)))
	for s: Array in stops:
		ys.append(float(s[0]) * r.size.y)
	ys.sort()
	var prev_y := -1.0
	var pts := PackedVector2Array()
	var cols := PackedColorArray()
	var rows: Array = []
	for y in ys:
		if y - prev_y < 0.01:
			continue
		prev_y = y
		var inset := 0.0
		if y < radius:
			var dy := radius - y
			inset = radius - sqrt(maxf(radius * radius - dy * dy, 0.0))
		elif y > r.size.y - radius:
			var dy2 := y - (r.size.y - radius)
			inset = radius - sqrt(maxf(radius * radius - dy2 * dy2, 0.0))
		rows.append([y, inset, _grad_at(stops, y / r.size.y)])
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		pts = PackedVector2Array([
			r.position + Vector2(a[1], a[0]), r.position + Vector2(r.size.x - a[1], a[0]),
			r.position + Vector2(r.size.x - b[1], b[0]), r.position + Vector2(b[1], b[0])])
		cols = PackedColorArray([a[2], a[2], b[2], b[2]])
		ci.draw_polygon(pts, cols)


static func _grad_at(stops: Array, t: float) -> Color:
	if t <= float(stops[0][0]):
		return stops[0][1]
	for i in stops.size() - 1:
		var t0 := float(stops[i][0])
		var t1 := float(stops[i + 1][0])
		if t <= t1:
			return (stops[i][1] as Color).lerp(stops[i + 1][1], (t - t0) / maxf(t1 - t0, 0.0001))
	return stops[stops.size() - 1][1]


static func outline(ci: CanvasItem, r: Rect2, radius: float, col: Color, w: float) -> void:
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = col
	sb.set_border_width_all(maxi(1, roundi(w)))
	sb.set_corner_radius_all(roundi(radius))
	sb.corner_detail = 8
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


static func fill(ci: CanvasItem, r: Rect2, radius: float, col: Color, border: Color = Color.TRANSPARENT, w: float = 0.0) -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = col
	sb.border_color = border
	sb.set_border_width_all(roundi(w))
	sb.set_corner_radius_all(roundi(radius))
	sb.corner_detail = 8
	sb.anti_aliasing = true
	ci.draw_style_box(sb, r)


static func center_text(ci: CanvasItem, font: Font, text: String, size: int, rect: Rect2, col: Color) -> void:
	var asc := font.get_ascent(size)
	var desc := font.get_descent(size)
	var y := rect.position.y + (rect.size.y - (asc + desc)) * 0.5 + asc
	ci.draw_string(font, Vector2(rect.position.x, y), text, HORIZONTAL_ALIGNMENT_CENTER, rect.size.x, size, col)


## A Button that draws itself; the theme's boxes are cleared.
class Drawn:
	extends Button
	var k := 2.0
	var _down := false

	func _init(p_k: float) -> void:
		k = p_k
		focus_mode = Control.FOCUS_NONE
		for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())
		button_down.connect(func() -> void:
			_down = true
			queue_redraw())
		button_up.connect(func() -> void:
			_down = false
			queue_redraw())
		pressed.connect(func() -> void: AudioManager.play("tap", null, -6.0))
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)


## Big menu button: oxblood leather with a brass edge, or polished brass for
## the main choice. Optional icon and a second smaller line.
class Plaque:
	extends Drawn
	var label := ""
	var sub := ""
	var icon_name := ""
	var primary := false
	var small := false:
		set(v):
			small = v
			_size()

	func _init(p_text: String, p_k: float, p_primary: bool = false, p_icon: String = "", p_sub: String = "") -> void:
		super(p_k)
		label = p_text
		primary = p_primary
		icon_name = p_icon
		sub = p_sub
		_size()

	func _size() -> void:
		var h := 52.0 if small else (66.0 if sub != "" else 58.0)
		var f := T.title_font()
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, _fs()).x + 36.0 * k
		if icon_name != "":
			w += 34.0 * k
		custom_minimum_size = Vector2(w, h * k)

	func _fs() -> int:
		return roundi((15.0 if small else (20.0 if sub != "" else 18.0)) * k)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var off := 2.0 * k if _down else 0.0
		var body := Rect2(Vector2(0, off), Vector2(r.size.x, r.size.y - 3.0 * k))
		var rad := float(T.R_SM)
		# Drop shadow and the plaque's thickness.
		FrontEnd.fill(self, Rect2(Vector2(0, 4.0 * k), Vector2(r.size.x, r.size.y - 2.0 * k)), rad, Color(0, 0, 0, 0.35))
		FrontEnd.fill(self, Rect2(Vector2(0, 3.0 * k), body.size), rad, Color("4a3412") if primary else Color("0e0806"))
		var hl := 1.08 if is_hovered() and not _down else 1.0
		if primary:
			FrontEnd.grad_rrect(self, body, rad, [[0.0, Color("f6dc94") * hl], [0.45, Color("d1a957") * hl], [1.0, Color("9a7430") * hl]])
			FrontEnd.outline(self, body, rad, Color("fff0c4"), 1.5 * k)
		else:
			FrontEnd.grad_rrect(self, body, rad, [[0.0, Color("5a2c24") * hl], [0.6, Color("3a1d19") * hl], [1.0, Color("2a1411") * hl]])
			FrontEnd.outline(self, body, rad, T.BRASS, 1.5 * k)
		draw_line(body.position + Vector2(rad, 1.5 * k), Vector2(body.end.x - rad, body.position.y + 1.5 * k),
			Color(1, 1, 1, 0.55) if primary else Color(1, 0.9, 0.7, 0.18), maxf(1.0, k * 0.75))
		var ink := Color("2a1a0c") if primary else T.INK
		var f := T.title_font()
		var fs := _fs()
		if sub != "":
			var top := Rect2(body.position + Vector2(0, body.size.y * 0.1), Vector2(body.size.x, body.size.y * 0.5))
			FrontEnd.center_text(self, f, label, fs, top, ink)
			var bot := Rect2(body.position + Vector2(8 * k, body.size.y * 0.56), Vector2(body.size.x - 16 * k, body.size.y * 0.36))
			FrontEnd.center_text(self, T.bold_font(), sub, roundi(12.5 * k), bot, Color(ink, 0.8))
			return
		var tw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var isz := 26.0 * k if icon_name != "" else 0.0
		var gap := 8.0 * k if icon_name != "" else 0.0
		var x0 := body.position.x + (body.size.x - tw - isz - gap) * 0.5
		if icon_name != "":
			Icons.draw(self, icon_name, Rect2(Vector2(x0, body.get_center().y - isz * 0.5), Vector2(isz, isz)))
		if not primary:
			FrontEnd.center_text(self, f, label, fs, Rect2(Vector2(x0 + isz + gap, body.position.y + k), Vector2(tw, body.size.y)), Color(0, 0, 0, 0.8))
		FrontEnd.center_text(self, f, label, fs, Rect2(Vector2(x0 + isz + gap, body.position.y), Vector2(tw, body.size.y)), ink)


class BackButton:
	extends Drawn

	func _init(p_k: float) -> void:
		super(p_k)
		custom_minimum_size = Vector2(44, 44) * k
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var c := size * 0.5
		FrontEnd.fill(self, Rect2(Vector2(k, k), size - Vector2(2 * k, 2 * k)), T.R_SM, Color(0.08, 0.05, 0.03, 0.85 if not _down else 1.0), T.BRASS, 1.5 * k)
		var a := 7.0 * k
		var pts := PackedVector2Array([c + Vector2(a * 0.5, -a), c + Vector2(-a * 0.6, 0), c + Vector2(a * 0.5, a)])
		draw_polyline(pts, T.INK, 2.6 * k, true)


## One side's card: their troops, name and three traits. The name block has
## the same height on both cards, so the trait rows line up across them.
class FactionCard:
	extends Drawn
	var on := false
	var _box: VBoxContainer

	func _init(p_k: float, f: int, p_on: bool) -> void:
		super(p_k)
		on = p_on
		_box = VBoxContainer.new()
		_box.add_theme_constant_override("separation", roundi(4 * k))
		_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.set_anchors_preset(Control.PRESET_FULL_RECT)
		_box.offset_left = 8 * k
		_box.offset_right = -8 * k
		_box.offset_top = 6 * k
		_box.offset_bottom = -8 * k
		add_child(_box)
		var art := TextureRect.new()
		art.texture = FACTION_ART[f]
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.custom_minimum_size = Vector2(0, 80 * k)
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_box.add_child(art)
		var fs := roundi(14.5 * k)
		var name := T.label(Defs.FACTIONS[f]["name"], fs, INK_DARK, T.title_font())
		name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		name.add_theme_constant_override("line_spacing", roundi(-2 * k))
		var name_h := T.title_font().get_height(fs) * 2.0
		name.custom_minimum_size = Vector2(10, name_h)
		_box.add_child(name)
		var tl := VBoxContainer.new()
		tl.add_theme_constant_override("separation", roundi(3 * k))
		tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pad := MarginContainer.new()
		pad.add_theme_constant_override("margin_left", roundi(4 * k))
		pad.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pad.add_child(tl)
		_box.add_child(pad)
		var row_h := 0.0
		for t: Array in TRAITS[f]:
			var h := HBoxContainer.new()
			h.add_theme_constant_override("separation", roundi(6 * k))
			h.mouse_filter = Control.MOUSE_FILTER_IGNORE
			h.add_child(Icons.IconRect.new(t[0], 20 * k))
			var l := T.label(t[1], roundi(13 * k), INK_DARK, T.bold_font())
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			h.add_child(l)
			tl.add_child(h)
			row_h = maxf(20 * k, T.bold_font().get_height(roundi(13 * k)))
		if on:
			var tick := Tick.new(k)
			tick.anchor_left = 1.0
			tick.anchor_right = 1.0
			tick.offset_left = -16 * k
			tick.offset_right = 8 * k
			tick.offset_top = -8 * k
			tick.offset_bottom = 16 * k
			add_child(tick)
		var total := 6 * k + 80 * k + 4 * k + name_h + 4 * k + 3 * row_h + 6 * k + 8 * k
		custom_minimum_size = Vector2(120 * k, total)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var rad := float(T.R_SM)
		FrontEnd.fill(self, Rect2(Vector2(0, 3 * k), r.size), rad, Color("0e0806"))
		if on:
			for i in 4:
				var g := (4 - i) * 3.0 * k
				FrontEnd.fill(self, r.grow(g), rad + g, Color(0.94, 0.78, 0.43, 0.07))
		FrontEnd.grad_rrect(self, r, rad, [[0.0, Color("f3e4bf")], [0.55, Color("e8d4a4")], [1.0, Color("d9c08a")]])
		if on:
			FrontEnd.outline(self, r.grow(2 * k), rad + 2 * k, T.BRASS, 2 * k)
			FrontEnd.outline(self, r, rad, Color("fff0c4"), 2.5 * k)
		else:
			FrontEnd.outline(self, r, rad, T.BRASS_DARK, 1.5 * k)


## Draws the selected card's tick above the card's children.
class Tick:
	extends Control
	var k := 2.0

	func _init(p_k: float) -> void:
		k = p_k
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(24, 24) * k
		size = custom_minimum_size

	func _draw() -> void:
		var c := size * 0.5
		var rr := 12 * k
		var br := Rect2(c - Vector2(rr, rr), Vector2(rr, rr) * 2)
		FrontEnd.fill(self, br, T.R_SM * 0.75, Color("d1a957"), Color("fff0c4"), 1.5 * k)
		var a := 5.0 * k
		draw_polyline(PackedVector2Array([c + Vector2(-a, 0), c + Vector2(-a * 0.25, a * 0.75), c + Vector2(a, -a * 0.7)]), Color("2a1a0c"), 2.2 * k, true)


class BiomeChip:
	extends Drawn
	var tex: Texture2D
	var label := ""
	var on := false

	func _init(p_k: float, p_tex: Texture2D, p_text: String, p_on: bool, h: float = 64.0) -> void:
		super(p_k)
		tex = p_tex
		label = p_text
		on = p_on
		custom_minimum_size = Vector2(60 * k, h * k)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		# Cover-fit the painted thumbnail.
		var ts := Vector2(tex.get_size())
		var s := maxf(r.size.x / ts.x, r.size.y / ts.y)
		var src_size := r.size / s
		draw_texture_rect_region(tex, r, Rect2((ts - src_size) * 0.5, src_size))
		var band := Rect2(Vector2(0, r.size.y * 0.55), Vector2(r.size.x, r.size.y * 0.45))
		draw_polygon(PackedVector2Array([band.position, Vector2(band.end.x, band.position.y), band.end, Vector2(band.position.x, band.end.y)]),
			PackedColorArray([Color(0.08, 0.05, 0.03, 0), Color(0.08, 0.05, 0.03, 0), Color(0.08, 0.05, 0.03, 0.88), Color(0.08, 0.05, 0.03, 0.88)]))
		FrontEnd.center_text(self, T.title_font(), label, roundi(12 * k), Rect2(Vector2(0, r.size.y - 22 * k), Vector2(r.size.x, 20 * k)), T.INK)
		if not on:
			draw_rect(r, Color(0.05, 0.03, 0.02, 0.25))
			FrontEnd.outline(self, r, T.R_SM, EDGE, 1.5 * k)
		else:
			FrontEnd.outline(self, r.grow(2 * k), T.R_SM + 2 * k, T.BRASS, 2 * k)
			FrontEnd.outline(self, r, T.R_SM, Color("fff0c4"), 2.5 * k)


## A row of mutually exclusive choices with the chosen one in brass.
class Segment:
	extends Control
	signal changed(i: int)
	var k := 2.0
	var options: Array = []
	var sel := 0

	func _init(p_k: float, p_options: Array, p_sel: int) -> void:
		k = p_k
		options = p_options
		sel = p_sel
		mouse_filter = Control.MOUSE_FILTER_STOP
		var w := 36.0 * k
		for o in options:
			w = maxf(w, T.title_font().get_string_size(str(o), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(14 * k)).x + 22 * k)
		custom_minimum_size = Vector2(w * options.size() + 3 * k * (options.size() + 1), 42 * k)

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT \
				and not e.pressed:
			var i := clampi(int((e as InputEventMouseButton).position.x / (size.x / options.size())), 0, options.size() - 1)
			accept_event()
			if i != sel:
				sel = i
				AudioManager.play("tap", null, -6.0)
				queue_redraw()
				changed.emit(i)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		FrontEnd.fill(self, r, T.R_SM, NIGHT, EDGE, maxf(1.0, k * 0.75))
		var pad := 3.0 * k
		var cw := (r.size.x - pad * (options.size() + 1)) / options.size()
		for i in options.size():
			var c := Rect2(Vector2(pad + i * (cw + pad), pad), Vector2(cw, r.size.y - 2 * pad))
			if i == sel:
				FrontEnd.grad_rrect(self, c, T.R_SM - pad, [[0.0, Color("f1d58e")], [1.0, Color("b8913f")]])
				draw_line(c.position + Vector2(6 * k, k), Vector2(c.end.x - 6 * k, c.position.y + k), Color(1, 1, 1, 0.5), maxf(1.0, k * 0.6))
			FrontEnd.center_text(self, T.title_font(), options[i], roundi(14 * k), c, Color("2a1a0c") if i == sel else T.INK_SOFT)


class DeckRow:
	extends Drawn
	var text_name := ""
	var count := 0

	func _init(p_k: float, f: int) -> void:
		super(p_k)
		var d := GameConfig.deck_for(f)
		count = d.size()
		text_name = "Standard" if d == (Defs.FACTIONS[f]["deck"] as Array) else "Custom"
		custom_minimum_size = Vector2(200 * k, 46 * k)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		FrontEnd.fill(self, r, T.R_SM, Color(0.23, 0.11, 0.1, 0.75 if not _down else 0.95), EDGE, maxf(1.0, k * 0.75))
		var isz := 26 * k
		Icons.draw(self, "crate", Rect2(Vector2(12 * k, (r.size.y - isz) * 0.5), Vector2(isz, isz)))
		var fs := roundi(14.5 * k)
		var f := T.body_font()
		var fb := T.bold_font()
		var x := 12 * k + isz + 10 * k
		var y := (r.size.y - (f.get_ascent(fs) + f.get_descent(fs))) * 0.5 + f.get_ascent(fs)
		draw_string(f, Vector2(x, y), "Deck: ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, T.INK_SOFT)
		x += f.get_string_size("Deck: ", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(fb, Vector2(x, y), text_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, T.INK)
		x += fb.get_string_size(text_name, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		draw_string(f, Vector2(x, y), " · %d cards" % count, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, T.INK_SOFT)
		var ch := 7.0 * k
		var c := Vector2(r.size.x - 18 * k, r.size.y * 0.5)
		draw_polyline(PackedVector2Array([c + Vector2(-ch * 0.5, -ch), c + Vector2(ch * 0.5, 0), c + Vector2(-ch * 0.5, ch)]), T.BRASS, 2.4 * k, true)


## An on/off switch: a brass knob in a dark track that turns green when on.
class Toggle:
	extends Control
	signal toggled(on: bool)
	var k := 2.0
	var on := false

	func _init(p_k: float, p_on: bool) -> void:
		k = p_k
		on = p_on
		mouse_filter = Control.MOUSE_FILTER_STOP
		custom_minimum_size = Vector2(52, 30) * k
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			accept_event()
			on = not on
			AudioManager.play("tap", null, -6.0)
			queue_redraw()
			toggled.emit(on)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, custom_minimum_size)
		r.position.y = (size.y - r.size.y) * 0.5
		FrontEnd.fill(self, r, T.R_SM, Color("3f6a2e") if on else NIGHT, Color("8fbf5a") if on else EDGE, 1.5 * k)
		var kr := 11.0 * k
		var c := Vector2(r.end.x - 4 * k - kr if on else r.position.x + 4 * k + kr, r.get_center().y)
		var kb := Rect2(c - Vector2(kr, kr), Vector2(kr, kr) * 2)
		if on:
			FrontEnd.grad_rrect(self, kb, T.R_SM - 3 * k, [[0.0, Color("fff0c4")], [1.0, Color("c8a050")]])
		else:
			FrontEnd.fill(self, kb, T.R_SM - 3 * k, Color("6b5536"))


## Picks one of many options by stepping: ‹ name ›. Tap the left half to go
## back, the right half to go on.
class Cycle:
	extends Control
	signal changed(i: int)
	var k := 2.0
	var options: Array = []
	var sel := 0

	func _init(p_k: float, p_options: Array, p_sel: int) -> void:
		k = p_k
		options = p_options
		sel = p_sel
		mouse_filter = Control.MOUSE_FILTER_STOP
		var w := 0.0
		for o in options:
			w = maxf(w, T.title_font().get_string_size(str(o), HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(12.5 * k)).x)
		custom_minimum_size = Vector2(w + 64 * k, 36 * k)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT and not e.pressed:
			accept_event()
			var step := -1 if (e as InputEventMouseButton).position.x < size.x * 0.5 else 1
			sel = posmod(sel + step, options.size())
			AudioManager.play("tap", null, -6.0)
			queue_redraw()
			changed.emit(sel)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		FrontEnd.fill(self, r, T.R_SM, NIGHT, EDGE, maxf(1.0, k * 0.75))
		FrontEnd.center_text(self, T.title_font(), str(options[sel]), roundi(12.5 * k), r, T.INK)
		var a := 5.0 * k
		for side in [-1, 1]:
			var c := Vector2(r.size.x * 0.5 + side * (r.size.x * 0.5 - 14 * k), r.size.y * 0.5)
			draw_polyline(PackedVector2Array([c + Vector2(-side * a * 0.5, -a), c + Vector2(side * a * 0.5, 0), c + Vector2(-side * a * 0.5, a)]), T.BRASS, 2.2 * k, true)


## The wax-sealed banner over the end-of-match screen.
class Ribbon:
	extends Control
	var k := 2.0
	var text := ""
	var won := true

	func _init(p_k: float, p_text: String, p_won: bool) -> void:
		k = p_k
		text = p_text
		won = p_won
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		custom_minimum_size = Vector2(300, 64 + 62) * k

	func _draw() -> void:
		var w := 300.0 * k
		var h := 64.0 * k
		var x0 := (size.x - w) * 0.5
		var notch := w * 0.08
		var pts := PackedVector2Array([Vector2(x0, 0), Vector2(x0 + w, 0), Vector2(x0 + w - notch, h * 0.5),
			Vector2(x0 + w, h), Vector2(x0, h), Vector2(x0 + notch, h * 0.5)])
		var top := Color("c9412f") if won else Color("4a4d55")
		var bot := Color("6a160f") if won else Color("1f2024")
		draw_colored_polygon(PackedVector2Array([pts[0] + Vector2(0, 5 * k), pts[1] + Vector2(0, 5 * k), pts[3] + Vector2(0, 5 * k), pts[4] + Vector2(0, 5 * k)]), Color(0, 0, 0, 0.4))
		draw_polygon(pts, PackedColorArray([top, top, top.lerp(bot, 0.5), bot, bot, top.lerp(bot, 0.5)]))
		FrontEnd.center_text(self, T.title_font(), text.to_upper(), roundi(30 * k), Rect2(Vector2(x0, -4 * k), Vector2(w, h)), Color("4a0f0a") if won else Color("0a0a0c"))
		FrontEnd.center_text(self, T.title_font(), text.to_upper(), roundi(30 * k), Rect2(Vector2(x0, -6 * k), Vector2(w, h)), Color("fff0c4"))
		# Wax seal hanging from the ribbon.
		var c := Vector2(size.x * 0.5, h + 16 * k)
		var rr := 42.0 * k
		draw_circle(c + Vector2(0, 4 * k), rr, Color(0, 0, 0, 0.45))
		var wax := Color("9c2a20") if won else Color("3a3c44")
		for i in 12:
			var a := TAU * i / 12.0
			draw_circle(c + Vector2(cos(a), sin(a)) * rr * 0.86, rr * 0.2, wax.darkened(0.15))
		draw_circle(c, rr * 0.92, wax)
		draw_circle(c + Vector2(-rr * 0.18, -rr * 0.22), rr * 0.55, wax.lightened(0.12))
		draw_arc(c, rr * 0.72, 0, TAU, 48, wax.darkened(0.35), 3 * k, true)
		FrontEnd.center_text(self, T.title_font(), "V", roundi(40 * k), Rect2(c - Vector2(rr, rr), Vector2(rr, rr) * 2), Color("f2c9b8") if won else Color("c9ccd4"))
