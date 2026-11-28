class_name Hud
extends CanvasLayer
## In-game HUD and dialogs. Every Control is built in code so layout is easy
## to iterate on. The HUD only emits signals; main.gd turns them into commands.

signal command_pressed(action: String, arg: int)
signal util_pressed(action: String)
signal box_mode_toggled(on: bool)
signal card_chosen(deck_idx: int)
signal minister_chosen(idx: int)
signal start_game(difficulty: int)
signal restart_pressed
signal resign_pressed

const PARCH := Color("f4e6c3")
const INK := Color("3b2a14")
const BRASS := Color("c9973f")
const RES_COLORS: Array[Color] = [Color("e0574a"), Color("8a5a2b"), Color("f2c14e")]

var _root: Control
var _res_labels: Array[Label] = []
var _pop_label: Label
var _age_label: Label
var _renown_bar: ProgressBar
var _ship_btn: Button
var _sel_panel: PanelContainer
var _sel_title: Label
var _sel_hp: ProgressBar
var _sel_info: Label
var _cmd_grid: GridContainer
var _util_box: Button
var _place_bar: PanelContainer
var _toast: Label
var _toast_t := 0.0
var _stats: Label
var _box: Panel
var _blocking: Array[Control] = []
var _dialog: Control = null
var _theme: Theme


func _ready() -> void:
	_theme = _make_theme()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _theme
	add_child(_root)
	_build_top_bar()
	_build_selection()
	_build_commands()
	_build_placement()
	_toast = _outlined_label(22)
	_toast.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast.position = Vector2(-300, 64)
	_toast.custom_minimum_size = Vector2(600, 0)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	_root.add_child(_toast)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 12)
	_stats.add_theme_color_override("font_color", Color(1, 1, 1, 0.55))
	_stats.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_stats.position = Vector2(8, -18)
	_stats.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_stats)
	_box = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.95, 0.6, 0.15)
	sb.border_color = Color(1.0, 0.93, 0.55, 0.95)
	sb.set_border_width_all(2)
	_box.add_theme_stylebox_override("panel", sb)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	_root.add_child(_box)


func show_box(rect: Rect2, active: bool) -> void:
	_box.visible = active
	if active:
		_box.position = rect.position
		_box.size = rect.size


func _process(delta: float) -> void:
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)


# --- Construction helpers -----------------------------------------------------

func _outlined_label(size: int) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("fff3d0"))
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 6)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, size: Vector2, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	_blocking.append(b)
	return b


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 18
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("3b2a1c")
	normal.border_color = BRASS
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 6
	normal.content_margin_right = 6
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("4d3826")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("8a6326")
	pressed.border_color = Color("ffe08a")
	var disabled := normal.duplicate() as StyleBoxFlat
	disabled.bg_color = Color("2a211a")
	disabled.border_color = Color("6b5a3e")
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", disabled)
	t.set_color("font_color", "Button", PARCH)
	t.set_color("font_pressed_color", "Button", Color("fffbe9"))
	t.set_color("font_hover_color", "Button", Color("fffbe9"))
	t.set_color("font_disabled_color", "Button", Color("8f8068"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.13, 0.1, 0.07, 0.82)
	panel.border_color = Color(BRASS, 0.8)
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(10)
	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = 6
	panel.content_margin_bottom = 6
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("font_color", "Label", PARCH)
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color("1e1710")
	bar_bg.set_corner_radius_all(5)
	var bar_fill := StyleBoxFlat.new()
	bar_fill.bg_color = Color("6fcf6a")
	bar_fill.set_corner_radius_all(5)
	t.set_stylebox("background", "ProgressBar", bar_bg)
	t.set_stylebox("fill", "ProgressBar", bar_fill)
	return t


func _icon(color: Color, letter: String) -> Control:
	var p := Panel.new()
	p.custom_minimum_size = Vector2(26, 26)
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.border_color = INK
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(13)
	p.add_theme_stylebox_override("panel", sb)
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var l := Label.new()
	l.text = letter
	l.add_theme_font_size_override("font_size", 14)
	l.add_theme_color_override("font_color", Color.WHITE)
	l.add_theme_color_override("font_outline_color", INK)
	l.add_theme_constant_override("outline_size", 4)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.set_anchors_preset(Control.PRESET_FULL_RECT)
	p.add_child(l)
	return p


# --- Top bar ------------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := PanelContainer.new()
	bar.position = Vector2(8, 6)
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var letters := ["F", "W", "G"]
	for r in 3:
		row.add_child(_icon(RES_COLORS[r], letters[r]))
		var l := Label.new()
		l.custom_minimum_size = Vector2(52, 0)
		l.add_theme_font_size_override("font_size", 20)
		row.add_child(l)
		_res_labels.append(l)
	row.add_child(_icon(Color("7d8fa8"), "P"))
	_pop_label = Label.new()
	_pop_label.add_theme_font_size_override("font_size", 20)
	_pop_label.custom_minimum_size = Vector2(70, 0)
	row.add_child(_pop_label)
	_age_label = Label.new()
	_age_label.add_theme_font_size_override("font_size", 18)
	_age_label.add_theme_color_override("font_color", Color("ffe08a"))
	row.add_child(_age_label)

	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	right.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	right.position = Vector2(-8, 6)
	right.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(right)
	var rp := PanelContainer.new()
	rp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(rp)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 2)
	rp.add_child(rv)
	var rl := Label.new()
	rl.text = "Renown"
	rl.add_theme_font_size_override("font_size", 13)
	rv.add_child(rl)
	_renown_bar = ProgressBar.new()
	_renown_bar.custom_minimum_size = Vector2(150, 14)
	_renown_bar.show_percentage = false
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color("6fb7e8")
	fill.set_corner_radius_all(5)
	_renown_bar.add_theme_stylebox_override("fill", fill)
	rv.add_child(_renown_bar)
	_ship_btn = _button("Ship", Vector2(96, 52), func() -> void: util_pressed.emit("ship"))
	right.add_child(_ship_btn)
	right.add_child(_button("Menu", Vector2(80, 52), func() -> void: util_pressed.emit("menu")))


func update_top(pl: SimWorld.Player, under_attack: bool) -> void:
	for r in 3:
		_res_labels[r].text = str(pl.res[r] / Fx.ONE)
	_pop_label.text = "%d/%d" % [pl.pop, pl.pop_cap]
	_pop_label.add_theme_color_override("font_color", Color("ff8a70") if pl.pop >= pl.pop_cap else PARCH)
	var age_text := "%s Age" % Defs.AGE_NAMES[pl.age]
	if pl.aging_left > 0:
		var total := Defs.AGE_TIME[pl.age + 1]
		age_text += "  ->  %s %d%%" % [Defs.AGE_NAMES[pl.age + 1], 100 - pl.aging_left * 100 / total]
	_age_label.text = age_text
	var cost := pl.ship_cost()
	_renown_bar.max_value = cost
	_renown_bar.value = mini(pl.renown, cost)
	if pl.ship_card != SimWorld.NO_ID:
		_ship_btn.text = "En route"
		_ship_btn.disabled = true
	else:
		_ship_btn.disabled = pl.renown < cost
		_ship_btn.text = "Ship!" if pl.renown >= cost else "Ship"
	if pl.renown >= cost and pl.ship_card == SimWorld.NO_ID:
		var k := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 180.0)
		_ship_btn.modulate = Color(1, 1, 1).lerp(Color(1.4, 1.25, 0.7), k)
	else:
		_ship_btn.modulate = Color.WHITE
	if under_attack:
		_age_label.text += "   UNDER ATTACK!"


func set_stats(text: String) -> void:
	_stats.text = text


func toast(text: String, secs: float = 2.5) -> void:
	_toast.text = text
	_toast_t = secs


# --- Selection panel ----------------------------------------------------------

func _build_selection() -> void:
	_sel_panel = PanelContainer.new()
	_sel_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	_sel_panel.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_sel_panel.position = Vector2(8, -24)
	_sel_panel.custom_minimum_size = Vector2(330, 0)
	_sel_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sel_panel.visible = false
	_root.add_child(_sel_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_sel_panel.add_child(v)
	_sel_title = Label.new()
	_sel_title.add_theme_font_size_override("font_size", 20)
	_sel_title.add_theme_color_override("font_color", Color("ffe08a"))
	v.add_child(_sel_title)
	_sel_hp = ProgressBar.new()
	_sel_hp.custom_minimum_size = Vector2(300, 12)
	_sel_hp.show_percentage = false
	v.add_child(_sel_hp)
	_sel_info = Label.new()
	_sel_info.add_theme_font_size_override("font_size", 15)
	_sel_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sel_info.custom_minimum_size = Vector2(310, 0)
	v.add_child(_sel_info)


func show_selection(title: String, hp_frac: float, info: String) -> void:
	_sel_panel.visible = title != ""
	_sel_title.text = title
	_sel_hp.visible = hp_frac >= 0.0
	_sel_hp.max_value = 1.0
	_sel_hp.value = hp_frac
	_sel_info.text = info


# --- Command card -------------------------------------------------------------

func _build_commands() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	box.position = Vector2(-8, -8)
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	var utils := HBoxContainer.new()
	utils.alignment = BoxContainer.ALIGNMENT_END
	utils.add_theme_constant_override("separation", 8)
	utils.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(utils)
	_util_box = _button("Box", Vector2(84, 50), func() -> void: pass)
	_util_box.toggle_mode = true
	_util_box.toggled.connect(func(on: bool) -> void: box_mode_toggled.emit(on))
	utils.add_child(_util_box)
	utils.add_child(_button("Idle", Vector2(84, 50), func() -> void: util_pressed.emit("idle")))
	utils.add_child(_button("Army", Vector2(84, 50), func() -> void: util_pressed.emit("army")))
	utils.add_child(_button("Home", Vector2(84, 50), func() -> void: util_pressed.emit("home")))
	_cmd_grid = GridContainer.new()
	_cmd_grid.columns = 4
	_cmd_grid.add_theme_constant_override("h_separation", 6)
	_cmd_grid.add_theme_constant_override("v_separation", 6)
	_cmd_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_cmd_grid)


## commands: Array of {label, sub, action, arg, enabled, badge}
func set_commands(commands: Array) -> void:
	for c in _cmd_grid.get_children():
		_blocking.erase(c)
		c.queue_free()
	for c: Dictionary in commands:
		var label: String = c["label"]
		if c.get("sub", "") != "":
			label += "\n" + str(c["sub"])
		var action: String = c["action"]
		var arg: int = c.get("arg", 0)
		var b := _button(label, Vector2(116, 62), func() -> void: command_pressed.emit(action, arg))
		b.add_theme_font_size_override("font_size", 15)
		b.disabled = not c.get("enabled", true)
		if c.get("toggled", false):
			b.add_theme_stylebox_override("normal", _theme.get_stylebox("pressed", "Button"))
		if c.get("badge", 0) > 0:
			var badge := Label.new()
			badge.text = str(c["badge"])
			badge.add_theme_font_size_override("font_size", 14)
			badge.add_theme_color_override("font_color", Color("ffe08a"))
			badge.position = Vector2(96, 0)
			b.add_child(badge)
		_cmd_grid.add_child(b)


func set_box_mode(on: bool) -> void:
	_util_box.set_pressed_no_signal(on)


# --- Placement bar ------------------------------------------------------------

func _build_placement() -> void:
	_place_bar = PanelContainer.new()
	_place_bar.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_place_bar.position = Vector2(-230, 66)
	_place_bar.visible = false
	_root.add_child(_place_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_place_bar.add_child(h)
	var l := Label.new()
	l.text = "Tap the ground to place"
	l.add_theme_font_size_override("font_size", 17)
	h.add_child(l)
	h.add_child(_button("Build", Vector2(90, 48), func() -> void: util_pressed.emit("place_ok")))
	h.add_child(_button("Cancel", Vector2(90, 48), func() -> void: util_pressed.emit("place_cancel")))


func show_placement(on: bool) -> void:
	_place_bar.visible = on


# --- Input blocking -----------------------------------------------------------

## True if a screen position is over an interactive HUD element (or a dialog
## is open), so world input should ignore it.
func is_over_ui(pos: Vector2) -> bool:
	if _dialog != null:
		return true
	for c in _blocking:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


func dialog_open() -> bool:
	return _dialog != null


# --- Dialogs ------------------------------------------------------------------

func close_dialog() -> void:
	if _dialog != null:
		_dialog.queue_free()
		_dialog = null


func _open_dialog(title: String, subtitle: String = "") -> VBoxContainer:
	close_dialog()
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.04, 0.02, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	_dialog = dim
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("2b2016")
	sb.border_color = BRASS
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(16)
	sb.content_margin_left = 22
	sb.content_margin_right = 22
	sb.content_margin_top = 16
	sb.content_margin_bottom = 16
	panel.add_theme_stylebox_override("panel", sb)
	center.add_child(panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	panel.add_child(v)
	var t := _outlined_label(30)
	t.text = title
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	if subtitle != "":
		var s := Label.new()
		s.text = subtitle
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.add_theme_font_size_override("font_size", 16)
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size = Vector2(560, 0)
		v.add_child(s)
	return v


func show_start_menu() -> void:
	var v := _open_dialog("IRON FRONTIER",
		"Lead the Aurelian Empire into the Verdant Expanse. Gather, build, advance through the Ages, call shipments from the Capital - and destroy the rival Town Hall.")
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	var names := ["Easy", "Normal", "Hard"]
	for d in 3:
		var dd := d
		var b := _button("%s\nopponent" % names[d], Vector2(160, 84), func() -> void:
			close_dialog()
			start_game.emit(dd))
		b.add_theme_font_size_override("font_size", 20)
		h.add_child(b)
	var help := Label.new()
	help.text = "Tap a unit to select it, tap the ground to move. Tap resources with Settlers to gather.\nOne finger pans, pinch zooms, twist rotates. Box: drag to select many."
	help.add_theme_font_size_override("font_size", 14)
	help.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.add_theme_color_override("font_color", Color("c9b98f"))
	v.add_child(help)


func show_pause_menu() -> void:
	var v := _open_dialog("Paused")
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	h.add_child(_button("Resume", Vector2(150, 64), func() -> void: close_dialog()))
	h.add_child(_button("Restart", Vector2(150, 64), func() -> void:
		close_dialog()
		restart_pressed.emit()))
	h.add_child(_button("Resign", Vector2(150, 64), func() -> void:
		close_dialog()
		resign_pressed.emit()))


func show_cards(pl: SimWorld.Player) -> void:
	var v := _open_dialog("Capital Shipment", "Choose a card. It arrives at your Town Hall shortly.")
	var grid := GridContainer.new()
	grid.columns = 6
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for k in pl.deck.size():
		var card: Dictionary = Defs.CARDS[pl.deck[k]]
		var idx := k
		var age: int = card["age"]
		var text := "%s\n%s" % [card["name"], card["desc"]]
		if age > 1:
			text += "\n" + Defs.AGE_NAMES[age] + " Age"
		var b := _button(text, Vector2(158, 92), func() -> void:
			close_dialog()
			card_chosen.emit(idx))
		b.add_theme_font_size_override("font_size", 13)
		b.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		b.disabled = pl.used[k] == 1 or age > pl.age
		if pl.used[k] == 1:
			b.text = "%s\n(sent)" % card["name"]
		grid.add_child(b)
	var close := _button("Close", Vector2(140, 52), func() -> void: close_dialog())
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(close)
	v.add_child(row)


func show_ministers(next_age: int) -> void:
	var cost: Array = Defs.AGE_COST[next_age]
	var v := _open_dialog("Advance to the %s Age" % Defs.AGE_NAMES[next_age],
		"Cost: %s. Choose a Minister - each brings a reward when the Age is reached." % Defs.cost_text(cost))
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 12)
	v.add_child(h)
	var opts: Array = Defs.MINISTERS[next_age]
	for k in opts.size():
		var m: Dictionary = opts[k]
		var idx := k
		var b := _button("%s\n%s" % [m["name"], m["desc"]], Vector2(200, 90), func() -> void:
			close_dialog()
			minister_chosen.emit(idx))
		b.add_theme_font_size_override("font_size", 16)
		h.add_child(b)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_child(_button("Cancel", Vector2(140, 52), func() -> void: close_dialog()))
	v.add_child(row)


func show_game_over(won: bool, summary: String) -> void:
	var v := _open_dialog("Victory!" if won else "Defeat", summary)
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	h.add_child(_button("Play Again", Vector2(170, 64), func() -> void:
		close_dialog()
		restart_pressed.emit()))
	h.add_child(_button("Watch", Vector2(150, 64), func() -> void: close_dialog()))
