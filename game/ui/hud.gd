class_name Hud
extends CanvasLayer
## Phase 0 HUD: a debug stats panel, a selection readout, and thumb-reachable
## buttons. Every Control is built in code, so it's easy to iterate on.

signal box_mode_toggled(on: bool)
signal select_all_pressed
signal clear_pressed
signal rotate_pressed(dir: int)
signal spawn_pressed
signal home_pressed

var _root: Control
var _stats: Label
var _sel_label: Label
var _box: Panel
var _buttons: Array[Control] = []
var _box_btn: Button


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = _make_theme()
	add_child(_root)

	var stats_panel := PanelContainer.new()
	stats_panel.position = Vector2(12, 12)
	stats_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(stats_panel)
	_stats = Label.new()
	_stats.add_theme_font_size_override("font_size", 15)
	stats_panel.add_child(_stats)

	var title := Label.new()
	title.text = "IRON FRONTIER  ·  Phase 0 tech spike"
	title.add_theme_font_size_override("font_size", 16)
	title.add_theme_color_override("font_color", Color("fff3d0"))
	title.add_theme_color_override("font_outline_color", Color("3b2a14"))
	title.add_theme_constant_override("outline_size", 6)
	title.set_anchors_preset(Control.PRESET_CENTER_TOP)
	title.position = Vector2(-150, 12)
	title.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(title)

	_sel_label = Label.new()
	_sel_label.add_theme_font_size_override("font_size", 20)
	_sel_label.add_theme_color_override("font_color", Color("fff3d0"))
	_sel_label.add_theme_color_override("font_outline_color", Color("3b2a14"))
	_sel_label.add_theme_constant_override("outline_size", 6)
	_sel_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_sel_label.position = Vector2(-120, -46)
	_sel_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_sel_label)

	# Right-thumb action grid.
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	grid.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	grid.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	grid.grow_vertical = Control.GROW_DIRECTION_BEGIN
	grid.position = Vector2(-12, -12)
	_root.add_child(grid)

	_box_btn = _add_button(grid, "Box", func() -> void: pass)
	_box_btn.toggle_mode = true
	_box_btn.toggled.connect(func(on: bool) -> void: box_mode_toggled.emit(on))
	_add_button(grid, "All", func() -> void: select_all_pressed.emit())
	_add_button(grid, "Clear", func() -> void: clear_pressed.emit())
	_add_button(grid, "Rot ◀", func() -> void: rotate_pressed.emit(-1))
	_add_button(grid, "Rot ▶", func() -> void: rotate_pressed.emit(1))
	_add_button(grid, "Home", func() -> void: home_pressed.emit())
	_add_button(grid, "+100", func() -> void: spawn_pressed.emit())

	_box = Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1.0, 0.95, 0.6, 0.15)
	sb.border_color = Color(1.0, 0.93, 0.55, 0.95)
	sb.set_border_width_all(2)
	_box.add_theme_stylebox_override("panel", sb)
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	_root.add_child(_box)


func _add_button(parent: Control, text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(104, 64)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(cb)
	parent.add_child(b)
	_buttons.append(b)
	return b


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font_size = 20
	var normal := StyleBoxFlat.new()
	normal.bg_color = Color("3b2a1c")
	normal.border_color = Color("c9973f")
	normal.set_border_width_all(3)
	normal.set_corner_radius_all(10)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = Color("4d3826")
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = Color("8a6326")
	pressed.border_color = Color("ffe08a")
	t.set_stylebox("normal", "Button", normal)
	t.set_stylebox("hover", "Button", hover)
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_color("font_color", "Button", Color("f4e6c3"))
	t.set_color("font_pressed_color", "Button", Color("fffbe9"))
	t.set_color("font_hover_color", "Button", Color("fffbe9"))
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color(0.1, 0.08, 0.06, 0.6)
	panel.set_corner_radius_all(8)
	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = 6
	panel.content_margin_bottom = 6
	t.set_stylebox("panel", "PanelContainer", panel)
	t.set_color("font_color", "Label", Color("f4e6c3"))
	return t


## True if a screen position is over an interactive HUD element.
func is_over_ui(pos: Vector2) -> bool:
	for b in _buttons:
		if b.is_visible_in_tree() and b.get_global_rect().has_point(pos):
			return true
	return false


func set_stats(text: String) -> void:
	_stats.text = text


func set_selection(count: int) -> void:
	_sel_label.text = "" if count == 0 else "%d selected  -  tap ground to move" % count


func show_box(rect: Rect2, active: bool) -> void:
	_box.visible = active
	if active:
		_box.position = rect.position
		_box.size = rect.size


func set_box_mode(on: bool) -> void:
	_box_btn.set_pressed_no_signal(on)
