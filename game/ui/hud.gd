class_name Hud
extends CanvasLayer
## In-game HUD and dialogs in the "chunky storybook" style. Every Control is
## built in code. Everything sits inside a safe-area container, so phone
## notches and rounded corners never cut it off. The HUD only emits signals;
## main.gd turns them into commands.

signal command_pressed(action: String, arg: int)
signal util_pressed(action: String)
signal box_mode_toggled(on: bool)
signal card_chosen(deck_idx: int)
signal minister_chosen(idx: int)
signal start_game(difficulty: int, faction: int)
signal restart_pressed
signal rematch_pressed ## play the same map again
signal resign_pressed
signal command_long(action: String, arg: int)
signal group_pressed(idx: int)
signal group_assign(idx: int)
signal settings_changed
## The player asked for the performance test (from Settings).
signal bench_requested
signal continue_pressed
signal quit_to_menu(save: bool)
signal quit_desktop ## PC: save the match and close the game
signal coach_next
signal coach_skip
signal update_restart ## an update is installed: save and restart/close

const T := preload("res://ui/ui_theme.gd")

var minimap: Minimap
var _root: Control
var _safe: Control
var _res_labels: Array[Label] = []
var _pop_label: Label
var _pop_col: VBoxContainer ## population, with Aether beneath it on phones held upright
var _pop_sub: Label
var _age_badge: Label
var _age_name: Label
var _age_bar: ProgressBar
var _alert: Label
var _ship: ShipButton
var _sel_panel: PanelContainer
var _sel_portrait: TextureRect
var _sel_icon: Icons.IconRect
var _sel_title: Label
var _sel_hp: ProgressBar
var _sel_hp_text: Label
var _sel_info: Label
var _sel_groups: HBoxContainer
var _cmd_grid: GridContainer
var _util_box: Button
var _idle_badge: Label
var _hero_btn: Button
var _groups_btn: Button
var _groups_pop: PanelContainer
var _groups_row: HBoxContainer
var _size_check: Control
var _res_icons: Array[Control] = []
var _place_bar: PanelContainer
var _toast_panel: PanelContainer
var _toast: Label
var _toast_t := 0.0
var _stats: Label
var _box: Panel
var _blocking: Array[Control] = []
var _dialog: Control = null
var portrait := false
var _res_bar: Control
var _banner_box: Control
var _top_right: Control
var _mini_frame: Control
var _br_box: Control
var _utils_row: HBoxContainer
var _util_btns: Array[Button] = []
# Portrait dock: selection strip + big command grid + utility row.
var _dock: PanelContainer
var _dock_v: VBoxContainer
var _grid_holder: Control
var _strip_tex: TextureRect
var _strip_icon: Icons.IconRect
var _strip_title: Label
var _strip_hp: ProgressBar
var _strip_hp_text: Label
var _strip_status: Label
var _strip_groups: HBoxContainer
var _layout_mode := -1
var _tile_size := Vector2(98, 104)
var _cmd_sig := ""
var _cmd_last: Array = []
var _groups_sig := ""
var _aether_icon: Control
var _aether_label: Label
var _group_btns: Array[Button] = []
var _tip: PanelContainer
var _tip_t := 0.0
# Long-press tracking for buttons.
var _lp_btn: Button = null
var _lp_t := 0.0
var _lp_cb: Callable
var _lp_fired: Dictionary = {} ## button -> true when its long-press fired
var _dialog_pauses := false
## Active layout: "portrait" (slide-up tray), "phone" (slim bottom bar) or
## "desktop" (classic RTS panel with hotkeys).
var layout := ""
var _desktop := false
var _strip: PanelContainer
var _strip_pframe: PanelContainer
var _res_style: StyleBox
var _top_strip: PanelContainer
var _top_row: HBoxContainer
var _age_chip: Label
var _menu_btn: Button
var _tray: PanelContainer
var _tray_v: VBoxContainer
var _dots: HBoxContainer
## Touch layouts: the tiles sit in one row you drag sideways.
var _cmd_clip: Control
var _scroll_track: Control
var _scroll_thumb: Panel
var _scroll_x := 0.0
var _scroll_v := 0.0
var _drag_start := Vector2.INF
var _drag_scroll0 := 0.0
var _drag_active := false
var _drag_last := 0.0
var _drag_last_t := 0
var _ubar: PanelContainer
var _lbar: PanelContainer
var _lbar_row: HBoxContainer
var _dpanel: PanelContainer
var _dpanel_row: HBoxContainer
var _dright: VBoxContainer
var _upill: PanelContainer
var _has_sel := false
var _cmd_cap := 10
var _cmd_pages := 1
var _bottom_top := 0.0
var _swipe_start := Vector2.INF
var _swiped_until := 0
const TILE_KEYS := "QWERTYASDFGH"
const TILE_KEYS_WIDE := "QWERTYUIASDFGHJK"


## The letters for the command tiles, row by row (two rows of 6, or of 8 on wide PC screens).
func tile_keys() -> String:
	return TILE_KEYS_WIDE if layout == "desktop" and _cmd_grid.columns == 8 else TILE_KEYS
var _strip_x: Button
var _sel_x: Button
var _vol_pop: PanelContainer
var _sound_btn: Button
var left_handed := false
# v0.11 match HUD pieces
var _res_subs: Array[Label] = [] ## "N on it" under each resource
var _res_cells: Array[Control] = []
var _age_ring: HudParts.AgeRing
var _ship_chip: HudParts.ShipChip
var _pills: HudParts.PillStack
var _edge: HudParts.EdgeArrow
var _age_banner: HudParts.AgeBanner
var _coach: HudParts.CoachCard
var _extra_v: VBoxContainer ## queue strip + type chips for the selection
var _queue_row: HBoxContainer
var _chips_flow: HFlowContainer
var _extra_sig := ""
var _econ: Dictionary = {}
var _res_pop: PanelContainer = null
var _strip_bar: HudParts.HpBar
var _sel_bar: HudParts.HpBar


func _ready() -> void:
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.theme = T.theme()
	add_child(_root)
	_safe = Control.new()
	_safe.set_anchors_preset(Control.PRESET_FULL_RECT)
	_safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(_safe)
	_desktop = pc_layout()
	# Touch screens get larger text throughout (body text ~18-20 units).
	T.text_boost = 0 if _desktop else 2
	_build_top_left()
	_build_top_center()
	_build_top_right()
	_build_bottom_left()
	_build_bottom_right()
	_build_dock()
	_build_placement()
	_build_toast()
	_build_layouts()
	_build_v11()
	_stats = T.label("", 11 - T.text_boost, Color(1, 1, 1, 0.55))
	_stats.visible = GameConfig.show_fps
	_stats.position = Vector2(8, 62)
	_safe.add_child(_stats)
	_box = Panel.new()
	_box.add_theme_stylebox_override("panel", T.box(Color(1, 0.95, 0.6, 0.15), Color(1, 0.93, 0.55, 0.95), 2, 4))
	_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_box.visible = false
	_root.add_child(_box)
	_size_check = SizeCheck.new()
	_size_check.visible = GameConfig.size_check
	_root.add_child(_size_check)
	get_viewport().size_changed.connect(_apply_safe_area)
	_apply_safe_area()


## Keeps the HUD inside the display's safe area, plus a minimum inset for
## rounded screen corners (which Android doesn't report).
func _apply_safe_area() -> void:
	var vp := get_viewport().get_visible_rect().size
	var win := Vector2(DisplayServer.window_get_size())
	var safe := Rect2(DisplayServer.get_display_safe_area())
	var l := 0.0
	var t := 0.0
	var r := 0.0
	var b := 0.0
	if safe.size.x > 0 and win.x > 0 and safe.size.x <= win.x + 1:
		var sx := vp.x / win.x
		var sy := vp.y / win.y
		l = safe.position.x * sx
		t = safe.position.y * sy
		r = (win.x - safe.end.x) * sx
		b = (win.y - safe.end.y) * sy
	# A small camera hole at the top centre (portrait): use the band beside
	# it for the top bar instead of leaving it empty, keeping a gap under it.
	var old_gap := _cutout_gap
	_cutout_gap = 0.0
	var cut := _top_cutout(win)
	var corner_l := 0.0
	if cut.size.x > 0 and vp.y > vp.x:
		var sx2 := vp.x / win.x
		_cutout_gap = cut.size.x * sx2 + 28.0
		# Sit level with the camera hole, a little below its top edge, and far
		# enough in from the sides that the outer buttons clear the screen's
		# rounded corners (which Android doesn't report: estimated from DPI).
		t = (cut.position.y + cut.size.y * 0.3) * sx2
		var rr := _corner_radius(win) * sx2
		if rr > t:
			corner_l = rr - sqrt(rr * rr - (rr - t) * (rr - t)) + 8.0
	if old_gap != _cutout_gap:
		_layout_mode = -1
	var inset := 0.006 if _desktop else 1.0
	l = maxf(maxf(l, vp.x * 0.035 * inset), corner_l)
	r = maxf(maxf(r, vp.x * 0.035 * inset), corner_l)
	t = maxf(t, vp.y * (0.004 if _cutout_gap > 0.0 else 0.025) * inset)
	b = maxf(b, vp.y * 0.025 * inset)
	_safe.offset_left = l
	_safe.offset_top = t
	_safe.offset_right = -r
	_safe.offset_bottom = -b


var _cutout_gap := 0.0 ## width of the camera-hole gap in the top bar (UI units), 0 if none


## Rounded screen-corner radius in window pixels. Phones don't report it, so
## use a generous physical size (about 10.5 mm, like recent Pixels); none on
## desktop unless a cutout is being simulated for screenshots.
func _corner_radius(win: Vector2) -> float:
	var sim := false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cutout="):
			sim = true
	if not OS.has_feature("mobile") and not sim:
		return 0.0
	var dpi := float(DisplayServer.screen_get_dpi())
	if dpi < 100.0 or sim and not OS.has_feature("mobile"):
		# Simulated on desktop: assume a Pixel 10 Pro XL (about 486 dpi, 1344 px wide).
		return 10.5 / 25.4 * 486.0 * win.x / 1344.0
	return 10.5 / 25.4 * dpi


## The display cutout if it's a small hole near the top centre, in window
## pixels (or --cutout=x,y,w,h to simulate one); empty Rect2 otherwise.
func _top_cutout(win: Vector2) -> Rect2:
	var cuts: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--cutout="):
			var p := a.trim_prefix("--cutout=").split(",")
			if p.size() == 4:
				cuts.append(Rect2(float(p[0]), float(p[1]), float(p[2]), float(p[3])))
	if cuts.is_empty() and OS.has_feature("mobile"):
		cuts = DisplayServer.get_display_cutouts()
	for c: Rect2 in cuts:
		if c.position.y < win.y * 0.12 and c.size.x < win.x * 0.3 and absf(c.get_center().x - win.x * 0.5) < win.x * 0.15:
			return c
	return Rect2()


## Builds the containers the three layouts arrange the HUD pieces into.
func _build_layouts() -> void:
	_res_style = _res_bar.get_theme_stylebox("panel")
	# Top strip: portrait and desktop.
	_top_strip = PanelContainer.new()
	var tsb := T.box(Color(HudParts.NIGHT, 0.94), T.BRASS_DARK, 0, 0, 4, 6)
	tsb.border_width_bottom = 2
	_top_strip.add_theme_stylebox_override("panel", tsb)
	_top_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_top_strip)
	_top_row = HBoxContainer.new()
	_top_row.add_theme_constant_override("separation", 10)
	_top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_strip.add_child(_top_row)
	_age_chip = T.label("I", 17, T.INK, T.title_font())
	_age_chip.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_age_chip.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_age_chip.add_theme_stylebox_override("normal", T.box(T.PARCH, T.BRASS_DARK, 2, 14, 0, 4))
	_age_chip.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	# Portrait: slide-up tray over a bar of round buttons.
	_tray = PanelContainer.new()
	_tray.add_theme_stylebox_override("panel", T.box(Color("1c120c"), Color(T.BRASS, 0.6), 1, 20, 8, 10))
	_tray.mouse_filter = Control.MOUSE_FILTER_STOP
	_safe.add_child(_tray)
	_block(_tray)
	_tray_v = VBoxContainer.new()
	_tray_v.add_theme_constant_override("separation", 8)
	_tray.add_child(_tray_v)
	var hc := CenterContainer.new()
	var handle := Panel.new()
	handle.custom_minimum_size = Vector2(64, 7)
	handle.add_theme_stylebox_override("panel", T.box(T.PARCH_SHADE, T.PARCH_SHADE, 0, 4, 0, 0))
	hc.add_child(handle)
	_tray_v.add_child(hc)
	_dots = HBoxContainer.new()
	_dots.alignment = BoxContainer.ALIGNMENT_CENTER
	_dots.add_theme_constant_override("separation", 8)
	_dots.custom_minimum_size = Vector2(0, 10)
	_cmd_clip = Control.new()
	_cmd_clip.clip_contents = true
	_cmd_clip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_track = Control.new()
	_scroll_track.custom_minimum_size = Vector2(0, 8)
	_scroll_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var track_bg := Panel.new()
	track_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	track_bg.offset_top = 2
	track_bg.offset_bottom = -2
	track_bg.add_theme_stylebox_override("panel", T.box(T.WOOD_DARK, T.WOOD_DARK, 0, 2, 0, 0))
	track_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_track.add_child(track_bg)
	_scroll_thumb = Panel.new()
	_scroll_thumb.add_theme_stylebox_override("panel", T.box(T.BRASS_DARK, T.BRASS_DARK, 0, 2, 0, 0))
	_scroll_thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scroll_track.add_child(_scroll_thumb)
	_ubar = PanelContainer.new()
	var usb := T.box(Color(HudParts.NIGHT, 0.95), T.BRASS_DARK, 0, 0, 0, 8)
	usb.border_width_top = 2
	usb.content_margin_top = 16
	_ubar.add_theme_stylebox_override("panel", usb)
	_ubar.mouse_filter = Control.MOUSE_FILTER_STOP
	_safe.add_child(_ubar)
	_block(_ubar)
	# Phone landscape: one slim bar along the bottom.
	_lbar = PanelContainer.new()
	var lsb := T.box(Color("1c120c"), T.BRASS_DARK, 0, 0, 0, 7)
	lsb.border_width_top = 3
	_lbar.add_theme_stylebox_override("panel", lsb)
	_lbar.mouse_filter = Control.MOUSE_FILTER_STOP
	_safe.add_child(_lbar)
	_block(_lbar)
	_lbar_row = HBoxContainer.new()
	_lbar_row.add_theme_constant_override("separation", 10)
	_lbar.add_child(_lbar_row)
	_upill = PanelContainer.new()
	_upill.add_theme_stylebox_override("panel", T.box(Color(HudParts.NIGHT, 0.88), T.BRASS_DARK, 1, 30, 4, 6))
	_upill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_upill)
	# Desktop: classic full-width panel with a brass top edge.
	_dpanel = PanelContainer.new()
	var dsb := T.box(Color("1c120c"), T.BRASS_DARK, 0, 0, 0, 12)
	dsb.border_width_top = 4
	_dpanel.add_theme_stylebox_override("panel", dsb)
	_dpanel.mouse_filter = Control.MOUSE_FILTER_STOP
	_safe.add_child(_dpanel)
	_block(_dpanel)
	_dpanel_row = HBoxContainer.new()
	_dpanel_row.add_theme_constant_override("separation", 14)
	_dpanel.add_child(_dpanel_row)
	_dright = VBoxContainer.new()
	_dright.add_theme_constant_override("separation", 6)
	_dright.alignment = BoxContainer.ALIGNMENT_CENTER
	for c in [_top_strip, _tray, _ubar, _lbar, _upill, _dpanel]:
		c.visible = false
	_dock.visible = false
	_br_box.visible = false


func _detach(n: Node) -> void:
	if n.get_parent() != null:
		n.get_parent().remove_child(n)


func _spacer() -> Control:
	var c := Control.new()
	c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c


## Positions the HUD blocks inside the safe area for the active layout.
func _apply_layout() -> void:
	var S := _safe.size
	# PC: the portrait layout only for a clearly tall window (see main.gd).
	portrait = S.y > S.x * (1.25 if _desktop else 1.0)
	var mode := "portrait" if portrait else ("desktop" if _desktop else "phone")
	# The PC panel is sized to the width, so it's rebuilt when that changes.
	if mode != layout or _layout_mode < 0 or (mode == "desktop" and absf(S.x - _desk_w) > 1.0):
		_switch_mode(mode, S)
	for c: Control in [_banner_box, _top_right, _toast_panel, _place_bar, _ship, _mini_frame]:
		c.size = c.get_combined_minimum_size()
	var top_h := 0.0
	match layout:
		"portrait":
			_bleed_top(_top_strip, S)
			top_h = _top_strip.size.y + _top_strip.position.y
			_mini_frame.position = Vector2(S.x - _mini_frame.size.x, top_h + 8)
			_ship.position = Vector2(S.x - (_mini_frame.size.x + _ship.size.x) * 0.5, _mini_frame.position.y + _mini_frame.size.y + 6)
			_banner_box.position = Vector2(0, top_h + 8)
			_bleed_bottom(_ubar, S)
			_tray.size = Vector2(S.x, _tray.get_combined_minimum_size().y)
			_tray.position = Vector2(0, _ubar.position.y - _tray.size.y - 6)
			_tray.visible = _has_sel or not _cmd_last.is_empty()
			_bottom_top = _tray.position.y
		"phone":
			_res_bar.size = _res_bar.get_combined_minimum_size()
			_res_bar.position = Vector2.ZERO
			_top_right.position = Vector2(S.x - _top_right.size.x, 0)
			_banner_box.position = Vector2(maxf((S.x - _banner_box.size.x) * 0.5, _res_bar.size.x + 12), 0)
			top_h = _res_bar.size.y
			_bleed_bottom(_lbar, S)
			_upill.size = _upill.get_combined_minimum_size()
			_upill.position = Vector2(0.0 if left_handed else S.x - _upill.size.x, _lbar.position.y - _upill.size.y - 8)
			_bottom_top = _upill.position.y
		"desktop":
			_bleed_top(_top_strip, S)
			top_h = _top_strip.size.y + _top_strip.position.y
			_ship.position = Vector2(S.x - _ship.size.x - 6, top_h + 6)
			_banner_box.position = Vector2((S.x - _banner_box.size.x) * 0.5, top_h + 6)
			_bleed_bottom(_dpanel, S)
			_bottom_top = _dpanel.position.y
	if _groups_pop.visible:
		_groups_pop.size = _groups_pop.get_combined_minimum_size()
		var gr := _groups_btn.get_global_rect()
		var o := _safe.get_global_rect().position
		_groups_pop.position = Vector2(clampf(gr.get_center().x - o.x - _groups_pop.size.x * 0.5, 0, S.x - _groups_pop.size.x),
			gr.position.y - o.y - _groups_pop.size.y - 10)
	var vis_top := _bottom_top
	if layout == "portrait" and not _tray.visible:
		vis_top = _ubar.position.y
	_place_v11(S, top_h, vis_top)
	_toast_panel.position = Vector2((S.x - _toast_panel.size.x) * 0.5, vis_top - _toast_panel.size.y - 12)
	_place_bar.position = Vector2((S.x - _place_bar.size.x) * 0.5, top_h + 64)
	if layout == "portrait" and _place_bar.visible:
		# Portrait: sit above the tray (the minimap owns the top right), with
		# any toast above the bar.
		_place_bar.position.y = vis_top - _place_bar.size.y - 12
		_toast_panel.position.y = _place_bar.position.y - _toast_panel.size.y - 10
	_stats.position = Vector2(4, top_h + 2)


## Stretches a bar past the safe area to the screen edges, keeping its
## contents inside the safe area via the stylebox margins.
func _bleed_top(p: PanelContainer, S: Vector2) -> void:
	var l := _safe.offset_left
	var r := -_safe.offset_right
	var t := _safe.offset_top
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	var key := "%d,%d,%d" % [l, r, t]
	if p.get_meta("bleed", "") != key:
		p.set_meta("bleed", key)
		sb.content_margin_left = l + 10
		sb.content_margin_right = r + 10
		sb.content_margin_top = t + 4
	p.position = Vector2(-l, -t)
	p.size = Vector2(S.x + l + r, p.get_combined_minimum_size().y)


func _bleed_bottom(p: PanelContainer, S: Vector2) -> void:
	var l := _safe.offset_left
	var r := -_safe.offset_right
	var b := -_safe.offset_bottom
	var sb := p.get_theme_stylebox("panel") as StyleBoxFlat
	var key := "%d,%d,%d" % [l, r, b]
	if p.get_meta("bleed", "") != key:
		p.set_meta("bleed", key)
		sb.content_margin_left = l + 10
		sb.content_margin_right = r + 10
		sb.content_margin_bottom = b + 8
	var h := p.get_combined_minimum_size().y
	p.position = Vector2(-l, S.y + b - h)
	p.size = Vector2(S.x + l + r, h)


## Moves the HUD pieces into the containers of a layout and sizes them.
func _switch_mode(mode: String, S: Vector2) -> void:
	layout = mode
	_layout_mode = 1
	_top_fit_key = ""
	for n: Node in [_res_bar, _sound_btn, _menu_btn, _ship, _mini_frame, _strip, _sel_panel, _cmd_grid,
			_utils_row, _age_chip, _dots, _cmd_clip, _scroll_track, _age_ring, _ship_chip, _extra_v]:
		_detach(n)
	_scroll_x = 0.0
	_scroll_v = 0.0
	# Population lives in the resource row unless the camera gap moves it.
	var res_row := _res_icons[0].get_parent()
	var pop_icon: Control = _res_icons[3]
	if pop_icon.get_parent() != res_row:
		_detach(pop_icon)
		_detach(_pop_col)
		res_row.add_child(pop_icon)
		res_row.add_child(_pop_col)
		res_row.move_child(_aether_icon, -1)
		res_row.move_child(_aether_label, -1)
	for b: Button in _util_btns + [_groups_btn]:
		_detach(b)
	_groups_pop.visible = false
	if mode == "desktop":
		# Dragging always draws a box with a mouse, so no Box button.
		for b in _util_btns:
			if b != _util_box:
				_utils_row.add_child(b)
	else:
		# Idle, Army, Pathfinder, Town Hall, Box, Groups.
		for k in [1, 2, 3, 4, 0]:
			_utils_row.add_child(_util_btns[k])
		_utils_row.add_child(_groups_btn)
		for g in _group_btns:
			_groups_row.add_child(g)
	# Resource readout size per layout.
	var res_font: int = {"portrait": 24 if _cutout_gap > 0.0 else 27, "phone": 25, "desktop": 22}[mode]
	var res_icon: float = {"portrait": 32.0 if _cutout_gap > 0.0 else 36.0, "phone": 34.0, "desktop": 30.0}[mode]
	for l in _res_labels:
		l.add_theme_font_size_override("font_size", res_font)
		l.custom_minimum_size.x = res_font * (2.0 if mode == "portrait" else 2.2)
	for l in _res_subs:
		l.add_theme_font_size_override("font_size", roundi(res_font * 0.62))
	_pop_label.add_theme_font_size_override("font_size", res_font)
	_pop_label.custom_minimum_size.x = res_font * (2.4 if mode == "portrait" else 2.7)
	_pop_sub.add_theme_font_size_override("font_size", roundi(res_font * 0.62))
	(_res_icons[0].get_parent() as HBoxContainer).add_theme_constant_override("separation", (4 if _cutout_gap > 0.0 else 6) if mode != "desktop" else 8)
	for ic in _res_icons:
		ic.custom_minimum_size = Vector2(res_icon, res_icon)
	for holder: Node in [_top_row, _lbar_row, _dpanel_row, _dright, _upill, _ubar]:
		for c in holder.get_children():
			if c != _dright:
				c.queue_free()
		if holder == _dpanel_row:
			_detach(_dright)
	_top_strip.visible = mode != "phone"
	_top_right.visible = mode == "phone"
	_tray.visible = mode == "portrait"
	_ubar.visible = mode == "portrait"
	_lbar.visible = mode == "phone"
	_upill.visible = mode == "phone"
	_dpanel.visible = mode == "desktop"
	_strip_groups.visible = mode == "portrait"
	_cmd_grid.add_theme_constant_override("h_separation", 6)
	_cmd_grid.add_theme_constant_override("v_separation", 6)
	match mode:
		"portrait":
			_res_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			_top_row.add_child(_res_bar)
			_top_row.add_child(_spacer())
			var tb := 72.0
			if _cutout_gap > 0.0:
				# Population moves right of the camera hole.
				_detach(pop_icon)
				_detach(_pop_col)
				_top_row.add_child(pop_icon)
				_top_row.add_child(_pop_col)
				tb = 54.0
			_top_row.add_child(_age_ring)
			_top_row.add_child(_ship_chip)
			_top_row.add_child(_menu_btn)
			_top_row.add_theme_constant_override("separation", 6 if _cutout_gap > 0.0 else 12)
			_resize_round(_sound_btn, tb)
			_resize_round(_menu_btn, tb)
			_age_ring.custom_minimum_size = Vector2(tb, tb)
			_ship_chip.custom_minimum_size = Vector2(tb, tb)
			_safe.add_child(_mini_frame)
			minimap.custom_minimum_size = Vector2(170, 170)
			_safe.add_child(_ship)
			_ship.visible = false
			_strip.custom_minimum_size = Vector2(0, 92)
			_strip_pframe.custom_minimum_size = Vector2(72, 72)
			_resize_round(_strip_x, 76)
			_tray_v.add_child(_strip)
			_tray_v.add_child(_extra_v)
			_tray_v.add_child(_cmd_clip)
			_cmd_clip.add_child(_cmd_grid)
			_tray_v.add_child(_scroll_track)
			_ubar.add_child(_utils_row)
			_utils_row.alignment = BoxContainer.ALIGNMENT_CENTER
			# Six buttons across, smaller when a large interface size leaves less room.
			var ub := clampf(floorf((S.x - 24 - 5 * 14) / 6.0), 60.0, 88.0)
			_utils_row.add_theme_constant_override("separation", 18 if ub >= 88.0 else 14)
			for b: Button in _util_btns + [_groups_btn]:
				_resize_round(b, ub)
			# Four tiles and a slice of the next, so it's clear the row scrolls.
			_cmd_cap = 999
			_cmd_grid.add_theme_constant_override("h_separation", 8)
			var clip_w := S.x - 2 * 10 - 8
			var w := floorf((clip_w - 3 * 8) / 3.6)
			_tile_size = Vector2(w, 150)
			_cmd_clip.custom_minimum_size = Vector2(clip_w, _tile_size.y * 2 + 8)
		"phone":
			_res_bar.add_theme_stylebox_override("panel", _res_style)
			_safe.add_child(_res_bar)
			_ship.visible = true
			for n: Control in [_ship, _sound_btn, _menu_btn]:
				_top_right.add_child(n)
			_safe.add_child(_extra_v)
			_resize_round(_sound_btn, 68)
			_resize_round(_menu_btn, 68)
			minimap.custom_minimum_size = Vector2(104, 104)
			_lbar_row.add_child(_mini_frame)
			_strip.custom_minimum_size = Vector2(320, 0)
			_strip_pframe.custom_minimum_size = Vector2(64, 64)
			_resize_round(_strip_x, 68)
			_lbar_row.add_child(_strip)
			_lbar_row.add_child(_cmd_clip)
			_cmd_clip.add_child(_cmd_grid)
			_upill.add_child(_utils_row)
			_utils_row.alignment = BoxContainer.ALIGNMENT_CENTER
			_utils_row.add_theme_constant_override("separation", 10)
			for b: Button in _util_btns + [_groups_btn]:
				_resize_round(b, 72)
			_tile_size = Vector2(100, 104)
			var avail := S.x - 2 * 7 - 118 - 320 - 3 * 10
			_cmd_cap = 999
			_cmd_clip.custom_minimum_size = Vector2(avail, _tile_size.y)
		"desktop":
			_res_bar.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
			_top_row.add_child(_res_bar)
			_top_row.add_child(_spacer())
			_top_row.add_child(_age_chip)
			_top_row.add_child(_spacer())
			_top_row.add_child(_sound_btn)
			_top_row.add_child(_menu_btn)
			_resize_round(_sound_btn, 40)
			_resize_round(_menu_btn, 40)
			_age_chip.custom_minimum_size = Vector2(0, 0)
			_safe.add_child(_ship)
			_ship.visible = true
			(_sel_info.get_parent() as Control).add_child(_extra_v)
			minimap.custom_minimum_size = Vector2(200, 200)
			_dpanel_row.add_child(_mini_frame)
			_sel_panel.size_flags_vertical = Control.SIZE_FILL
			_dpanel_row.add_child(_sel_panel)
			_dpanel_row.add_child(_dright)
			_dright.add_child(_cmd_grid)
			_dright.add_child(_utils_row)
			_utils_row.alignment = BoxContainer.ALIGNMENT_END
			_utils_row.add_theme_constant_override("separation", 6)
			for b in _util_btns:
				_resize_round(b, 40)
			# Two rows of 8 when the screen is wide enough (every Settler
			# building fits without paging), else two rows of 6.
			var cols := 8 if S.x >= 1380 else 6
			_cmd_cap = cols * 2
			_cmd_grid.columns = cols
			_tile_size = Vector2(84, 82)
			# Fixed width so the selection panel doesn't resize with the card,
			# and one fixed height for the whole panel.
			_dright.custom_minimum_size = Vector2(cols * _tile_size.x + (cols - 1) * 6, 0)
			_dpanel.custom_minimum_size.y = 236
			# The selection panel takes the width between, up to 900; on very
			# wide screens the three blocks sit together in the middle.
			_desk_w = S.x
			var sel_w := S.x - 24 - 208 - _dright.custom_minimum_size.x - 2 * 14
			_sel_panel.custom_minimum_size.x = clampf(sel_w, 360.0, 900.0)
			_sel_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL if sel_w <= 900.0 else Control.SIZE_FILL
			_dpanel_row.alignment = BoxContainer.ALIGNMENT_CENTER
	# The grid keeps a fixed footprint so panels never grow or shrink with the card.
	if mode == "desktop":
		var cols := _cmd_grid.columns
		_cmd_grid.custom_minimum_size = Vector2(cols * _tile_size.x + (cols - 1) * 8, 2 * _tile_size.y + 6)
	else:
		_cmd_grid.custom_minimum_size = Vector2.ZERO
	_sel_panel.clip_contents = true
	_sel_info.max_lines_visible = 3
	for gb in _group_btns:
		if mode != "desktop":
			_resize_round(gb, 88.0 if mode == "portrait" else 76.0)
		gb.add_theme_font_size_override("font_size", int(gb.custom_minimum_size.x * 0.4))
	_label_utils(mode != "desktop", 17 if mode == "portrait" else 14)
	_update_hotkey_tips()
	_cmd_sig = ""
	_extra_sig = ""
	set_commands(_cmd_last)


func _update_hotkey_tips() -> void:
	var keys := ["Box select", "Next idle Settler (Z) · all idle: Shift+Z", "Army (X) · idle soldiers: Shift+X", "Pathfinder (C)", "Town Hall (V)",
		"Group 1 (Ctrl+1 saves)", "Group 2 (Ctrl+2 saves)", "Group 3 (Ctrl+3 saves)"]
	for i in mini(_util_btns.size(), keys.size()):
		_util_btns[i].tooltip_text = keys[i] if layout == "desktop" else ""
	_ship.tooltip_text = "Capital shipment (B)" if layout == "desktop" else ""
	_menu_btn.tooltip_text = "Menu (Esc)" if layout == "desktop" else ""
	_sound_btn.tooltip_text = "Sound" if layout == "desktop" else ""


## Presses the visible command tile at index i (desktop hotkeys).
func press_tile(i: int, batch: bool = false) -> void:
	var tiles := _cmd_grid.get_children()
	if i < 0 or i >= tiles.size():
		return
	var t := tiles[i] as Button
	if t != null and not t.disabled and not t.is_queued_for_deletion():
		if batch and t is CommandTile and (t as CommandTile).batch_btn != null:
			(t as CommandTile).batch_btn.pressed.emit()
		else:
			t.pressed.emit()


func _input(e: InputEvent) -> void:
	# PC: an info card stays up until you click somewhere else.
	if layout == "desktop" and _tip != null and _tip.visible and e is InputEventMouseButton and e.pressed \
			and not _tip.get_global_rect().has_point(e.position):
		_tip.visible = false
	# Touch layouts: drag the tile row sideways (with momentum on release).
	if layout == "desktop" or _cmd_clip == null or not _cmd_clip.is_visible_in_tree():
		return
	var pos := Vector2.ZERO
	if e is InputEventScreenTouch:
		pos = e.position
		if e.pressed:
			_drag_begin(pos)
		else:
			_drag_end()
	elif e is InputEventMouseButton and e.button_index == MOUSE_BUTTON_LEFT and e.device != InputEvent.DEVICE_ID_EMULATION:
		pos = e.position
		if e.pressed:
			_drag_begin(pos)
		else:
			_drag_end()
	elif e is InputEventScreenDrag:
		_drag_move(e.position)
	elif e is InputEventMouseMotion and e.device != InputEvent.DEVICE_ID_EMULATION and (e.button_mask & MOUSE_BUTTON_MASK_LEFT):
		_drag_move(e.position)


func _drag_begin(pos: Vector2) -> void:
	if _cmd_clip.get_global_rect().has_point(pos) and _scroll_max() > 0.0:
		_drag_start = pos
		_drag_scroll0 = _scroll_x
		_drag_active = false
		_scroll_v = 0.0
		_drag_last = _scroll_x
		_drag_last_t = Time.get_ticks_msec()
	else:
		_drag_start = Vector2.INF


func _drag_move(pos: Vector2) -> void:
	if _drag_start == Vector2.INF:
		return
	var dx := pos.x - _drag_start.x
	if not _drag_active and absf(dx) > 14.0 and absf(dx) > absf(pos.y - _drag_start.y):
		_drag_active = true
		_lp_btn = null # a drag is not a long-press
	if _drag_active:
		var target := _drag_scroll0 - dx
		var mx := _scroll_max()
		# Rubber band past either end.
		if target < 0.0:
			target *= 0.35
		elif target > mx:
			target = mx + (target - mx) * 0.35
		var now := Time.get_ticks_msec()
		var dt := maxf(float(now - _drag_last_t) / 1000.0, 0.001)
		_scroll_v = lerpf(_scroll_v, (target - _drag_last) / dt, 0.5)
		_drag_last = target
		_drag_last_t = now
		_scroll_x = target
		_swiped_until = now + 200


func _drag_end() -> void:
	if _drag_active:
		_swiped_until = Time.get_ticks_msec() + 200
	_drag_active = false
	_drag_start = Vector2.INF


func _scroll_max() -> float:
	if _cmd_clip == null:
		return 0.0
	var n := _cmd_grid.columns if layout == "portrait" else _cmd_grid.get_child_count()
	n = mini(n, _cmd_grid.get_child_count())
	var content := n * _tile_size.x + maxf(n - 1, 0) * 8.0
	return maxf(content - _cmd_clip.size.x, 0.0)


## Momentum, settling on a tile edge, and the position bar.
func _update_scroll(delta: float) -> void:
	if _cmd_clip == null or not _cmd_clip.is_inside_tree():
		return
	var mx := _scroll_max()
	if not _drag_active:
		_scroll_x += _scroll_v * delta
		_scroll_v *= pow(0.02, delta)
		var step := _tile_size.x + 8.0
		var target := clampf(_scroll_x, 0.0, mx)
		if absf(_scroll_v) < 220.0:
			# Settle on the nearest tile edge, or the very end of the row.
			var snap := clampf(roundf(_scroll_x / step) * step, 0.0, mx)
			target = mx if absf(_scroll_x - mx) < absf(_scroll_x - snap) else snap
			_scroll_v = 0.0
		_scroll_x = lerpf(_scroll_x, target, 1.0 - exp(-14.0 * delta)) if (absf(_scroll_v) < 220.0 or _scroll_x < 0.0 or _scroll_x > mx) else _scroll_x
	_cmd_grid.position = Vector2(-roundf(_scroll_x), 0)
	if _scroll_track != null and _scroll_track.is_inside_tree():
		var w := _scroll_track.size.x
		_scroll_track.modulate.a = 1.0 if mx > 0.0 else 0.0
		if mx > 0.0 and w > 0.0:
			var vis := _cmd_clip.size.x / (_cmd_clip.size.x + mx)
			var tw := maxf(w * vis, 24.0)
			_scroll_thumb.size = Vector2(tw, _scroll_track.size.y)
			_scroll_thumb.position = Vector2((w - tw) * clampf(_scroll_x / mx, 0.0, 1.0), 0)


func set_left_handed(on: bool) -> void:
	left_handed = on
	_layout_mode = -1


## Fraction of the screen height covered by the bottom HUD (keeps the camera
## framing what you're doing above it). Constant per layout so the view never
## jumps when the selection changes.
func bottom_cover() -> float:
	var vp := get_viewport().get_visible_rect().size
	if vp.y <= 0:
		return 0.0
	# Portrait: only the bottom bar counts, so opening or closing the tray
	# never moves the camera.
	var top := _ubar.position.y if layout == "portrait" else _bottom_top
	return clampf((vp.y - (_safe.position.y + top)) / vp.y, 0.0, 0.6)


func _resize_round(b: Button, size: float) -> void:
	b.custom_minimum_size = Vector2(size, size)
	var r := int(size / 2)
	for st in ["normal", "hover", "pressed", "hover_pressed"]:
		var sb := b.get_theme_stylebox(st) as StyleBoxFlat
		if sb != null:
			sb = sb.duplicate()
			sb.set_corner_radius_all(T.R_SM)
			b.add_theme_stylebox_override(st, sb)
	b.size = b.custom_minimum_size
	for c in b.get_children():
		if c is Icons.IconRect:
			_center_icon(c)


## Anchors an icon to the middle 60% of its button so it stays centered at any size.
func _center_icon(ic: Control) -> void:
	ic.custom_minimum_size = Vector2.ZERO
	ic.anchor_left = 0.2
	ic.anchor_top = 0.2
	ic.anchor_right = 0.8
	ic.anchor_bottom = 0.8
	ic.offset_left = 0
	ic.offset_top = 0
	ic.offset_right = 0
	ic.offset_bottom = 0


func _process(delta: float) -> void:
	_apply_layout()
	_update_scroll(delta)
	if _lp_btn != null:
		if not is_instance_valid(_lp_btn) or not _lp_btn.is_pressed():
			_lp_btn = null
		else:
			_lp_t += delta
			if _lp_t >= 0.5:
				_lp_fired[_lp_btn] = true
				var cb := _lp_cb
				_lp_btn = null
				AudioManager.buzz(20)
				cb.call()
	if _tip != null and _tip.visible:
		_tip_t -= delta
		# PC: the card stays until the mouse moves on (see _input).
		if _tip_t <= 0.0 and not _desktop:
			_tip.visible = false
	if _hover_tile != null:
		if not is_instance_valid(_hover_tile) or not _hover_tile.is_visible_in_tree():
			_end_hover(_hover_tile)
		elif _hover_t > 0.0:
			_hover_t -= delta
			if _hover_t <= 0.0:
				_show_hover_tip()
	if _toast_t > 0.0:
		_toast_t -= delta
		_toast_panel.modulate.a = clampf(_toast_t * 2.0, 0.0, 1.0)
		_toast_panel.visible = _toast_t > 0.0


# --- Helpers ------------------------------------------------------------------

func _add_long_press(b: Button, on_long: Callable) -> void:
	b.button_down.connect(func() -> void:
		_lp_btn = b
		_lp_t = 0.0
		_lp_cb = on_long)


## True (and resets) if this button's press was a long-press.
func _consume_long(b: Button) -> bool:
	if _lp_fired.has(b):
		_lp_fired.erase(b)
		return true
	return false


# --- Tooltip --------------------------------------------------------------------

## A parchment info card. Optional action button (e.g. "Train 5").
func show_tip(title: String, lines: Array, action_label: String = "", action: Callable = Callable()) -> void:
	if _tip != null:
		_blocking.erase(_tip)
		_tip.queue_free()
	_tip = PanelContainer.new()
	_tip.add_theme_stylebox_override("panel", T.box(T.PARCH, T.BRASS_DARK, 3, 14, 10, 12))
	_tip.mouse_filter = Control.MOUSE_FILTER_STOP
	_safe.add_child(_tip)
	_block(_tip)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	_tip.add_child(v)
	v.add_child(T.label(title, 20, T.INK, T.title_font()))
	for l in lines:
		var lab := T.label(str(l), 15, T.INK_SOFT)
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.custom_minimum_size = Vector2(340 if _desktop else 520, 0)
		v.add_child(lab)
	if action_label != "":
		var b := text_button(action_label, Vector2(160, 48) if _desktop else Vector2(280, 76), func() -> void:
			_tip.visible = false
			action.call(), 17)
		v.add_child(b)
	_tip_t = 6.0
	await get_tree().process_frame
	if not is_instance_valid(_tip):
		return
	_tip.size = _tip.get_combined_minimum_size()
	var S := _safe.size
	var y := minf((S.y - _tip.size.y) * 0.45, _bottom_top - _tip.size.y - 16) if not portrait else _bottom_top - _tip.size.y - 16
	_tip.position = Vector2((S.x - _tip.size.x) * 0.5, maxf(y, 70))


func _deselect_button(size: float) -> Button:
	var b := round_button("cancel", size, func() -> void: util_pressed.emit("deselect"), false)
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.tooltip_text = "Deselect"
	return b


# --- Quick volume popup -------------------------------------------------------------

## Closes the volume popup and tooltip; true if anything was open.
func close_popups() -> bool:
	var any := false
	if _vol_pop != null and _vol_pop.visible:
		_vol_pop.visible = false
		GameConfig.save_settings()
		any = true
	if _tip != null and _tip.visible:
		_tip.visible = false
		any = true
	return any


func toggle_volume_popup() -> void:
	if _vol_pop != null and _vol_pop.visible:
		close_popups()
		return
	if _vol_pop == null:
		_vol_pop = PanelContainer.new()
		_vol_pop.add_theme_stylebox_override("panel", T.box(T.PARCH, T.WOOD_DARK, 3, 16, 10, 14))
		_vol_pop.mouse_filter = Control.MOUSE_FILTER_STOP
		_safe.add_child(_vol_pop)
		_block(_vol_pop)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 8)
		_vol_pop.add_child(v)
		v.add_child(T.label("Sound", 20, T.INK, T.title_font()))
		_volume_rows(v)
	_vol_pop.visible = true
	_vol_pop.size = _vol_pop.get_combined_minimum_size()
	_vol_pop.position = Vector2(_safe.size.x - _vol_pop.size.x, _top_right.position.y + _top_right.size.y + 8)


## Music and effects sliders plus a mute switch; changes apply live.
func _volume_rows(v: VBoxContainer) -> void:
	for kind in ["Music", "Effects"]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		v.add_child(row)
		var l := T.label(kind, 17, T.INK, T.bold_font())
		l.custom_minimum_size = Vector2(80, 0)
		row.add_child(l)
		var sl := _slider(GameConfig.music if kind == "Music" else GameConfig.sfx)
		row.add_child(sl)
		var pct := T.label("", 15, T.INK_SOFT, T.bold_font())
		pct.custom_minimum_size = Vector2(48, 0)
		pct.text = "%d%%" % roundi(sl.value * 100)
		row.add_child(pct)
		var is_music: bool = kind == "Music"
		sl.value_changed.connect(func(val: float) -> void:
			pct.text = "%d%%" % roundi(val * 100)
			if is_music:
				GameConfig.music = val
			else:
				GameConfig.sfx = val
			_push_audio()
			if not is_music:
				AudioManager.play("tap", null, 0.0, 120))
		sl.drag_ended.connect(func(_changed: bool) -> void: GameConfig.save_settings())
	var mute := CheckButton.new()
	mute.text = "Mute all"
	mute.button_pressed = GameConfig.muted
	mute.focus_mode = Control.FOCUS_NONE
	mute.add_theme_font_override("font", T.bold_font())
	mute.add_theme_font_size_override("font_size", 17)
	mute.add_theme_color_override("font_color", T.INK)
	mute.add_theme_color_override("font_pressed_color", T.INK)
	mute.add_theme_color_override("font_hover_color", T.INK)
	mute.custom_minimum_size = Vector2(0, 48)
	mute.toggled.connect(func(on: bool) -> void:
		GameConfig.muted = on
		_push_audio()
		GameConfig.save_settings())
	v.add_child(mute)


func _push_audio() -> void:
	if AudioManager.inst != null:
		AudioManager.inst.music_volume = GameConfig.music
		AudioManager.inst.sfx_volume = GameConfig.sfx
		AudioManager.inst.muted = GameConfig.muted
		AudioManager.inst.apply_volumes()
	if _sound_btn != null:
		for c in _sound_btn.get_children():
			if c is Icons.IconRect:
				(c as Icons.IconRect).set_icon("mute" if GameConfig.muted or (GameConfig.music <= 0.0 and GameConfig.sfx <= 0.0) else "sound")


func _slider(value: float) -> HSlider:
	var sl := HSlider.new()
	sl.min_value = 0.0
	sl.max_value = 1.0
	sl.step = 0.05
	sl.value = value
	sl.custom_minimum_size = Vector2(220, 44)
	sl.focus_mode = Control.FOCUS_NONE
	sl.add_theme_stylebox_override("slider", T.box(T.PARCH_SHADE, T.WOOD, 2, 6, 0, 4))
	sl.add_theme_stylebox_override("grabber_area", T.box(T.BRASS, T.BRASS_DARK, 2, 6, 0, 4))
	sl.add_theme_stylebox_override("grabber_area_highlight", T.box(T.BRASS, T.BRASS_DARK, 2, 6, 0, 4))
	var knob := _knob_texture()
	sl.add_theme_icon_override("grabber", knob)
	sl.add_theme_icon_override("grabber_highlight", knob)
	return sl


static var _knob: Texture2D = null


static func _knob_texture() -> Texture2D:
	if _knob != null:
		return _knob
	var n := 34
	var img := Image.create(n, n, false, Image.FORMAT_RGBA8)
	var c := Vector2(n / 2.0 - 0.5, n / 2.0 - 0.5)
	for y in n:
		for x in n:
			var d := Vector2(x, y).distance_to(c)
			var col := Color(0, 0, 0, 0)
			if d < n * 0.5 - 1:
				col = Color("43291a")
			if d < n * 0.5 - 4:
				col = Color("fff3d6")
			if d < n * 0.5 - 9:
				col = Color("d9a441")
			img.set_pixel(x, y, col)
	_knob = ImageTexture.create_from_image(img)
	return _knob


func hide_tip() -> void:
	if _tip != null:
		_tip.visible = false


func _block(c: Control) -> Control:
	_blocking.append(c)
	if c is BaseButton:
		(c as BaseButton).pressed.connect(func() -> void: AudioManager.play("tap", null, -6.0))
	return c


func round_button(icon: String, size: float, cb: Callable, wood: bool = true) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(size, size)
	b.focus_mode = Control.FOCUS_NONE
	var r := T.R_SM
	if wood:
		b.add_theme_stylebox_override("normal", T.box(Color("2a1712"), T.BRASS_DARK, 2, r, 3, 0))
		b.add_theme_stylebox_override("hover", T.box(T.WOOD_LIGHT, T.BRASS, 2, r, 3, 0))
		b.add_theme_stylebox_override("pressed", T.box(T.BRASS_DARK, T.BRASS, 1, r, 1, 0))
		b.add_theme_stylebox_override("hover_pressed", T.box(T.BRASS_DARK, T.BRASS, 1, r, 1, 0))
	else:
		b.add_theme_stylebox_override("normal", T.box(T.PARCH, T.BRASS_DARK, 1, r, 3, 0))
		b.add_theme_stylebox_override("hover", T.box(T.HOVER, T.BRASS, 1, r, 3, 0))
		b.add_theme_stylebox_override("pressed", T.box(T.PARCH_DARK, T.BRASS_DARK, 3, r, 1, 0))
	b.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	b.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var ic := Icons.IconRect.new(icon, 0)
	ic.tint = T.CREAM if icon == "menu" or icon == "box" else Color.WHITE
	_center_icon(ic)
	b.add_child(ic)
	b.pressed.connect(cb)
	_block(b)
	return b


func text_button(text: String, size: Vector2, cb: Callable, font_size: int = 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = size
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	b.pressed.connect(cb)
	_block(b)
	return b


func _badge(parent: Control, pos: Vector2) -> Label:
	var l := T.label("", 13, T.CREAM, T.bold_font())
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.custom_minimum_size = Vector2(24, 24)
	# Pinned to the parent's top-right corner whatever its size.
	l.anchor_left = 1.0
	l.anchor_right = 1.0
	l.offset_left = -20
	l.offset_right = 4
	l.offset_top = pos.y
	l.offset_bottom = pos.y + 24
	var sb := T.box(T.RED, T.WOOD_DARK, 2, 12, 0, 0)
	l.add_theme_stylebox_override("normal", sb)
	l.visible = false
	parent.add_child(l)
	return l


# --- Top bar --------------------------------------------------------------------

func _build_top_left() -> void:
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", T.wood_panel(16, 10))
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(bar)
	_res_bar = bar
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	var icons := ["food", "wood", "gold"]
	for r in 3:
		var ri := Icons.IconRect.new(icons[r], 30)
		_res_icons.append(ri)
		row.add_child(ri)
		var col := VBoxContainer.new()
		col.add_theme_constant_override("separation", 0)
		col.alignment = BoxContainer.ALIGNMENT_CENTER
		col.mouse_filter = Control.MOUSE_FILTER_STOP
		var rr := r
		col.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and not e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
				show_res_popover(rr))
		_block(col)
		row.add_child(col)
		var l := T.label("0", 22, T.CREAM, T.bold_font())
		l.custom_minimum_size = Vector2(56, 0)
		l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(l)
		_res_labels.append(l)
		var sub := T.label("", 11, Color("cfc2a8"), T.bold_font())
		sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		col.add_child(sub)
		_res_subs.append(sub)
		_res_cells.append(col)
	var pi := Icons.IconRect.new("pop", 30)
	_res_icons.append(pi)
	row.add_child(pi)
	_pop_col = VBoxContainer.new()
	_pop_col.add_theme_constant_override("separation", 0)
	_pop_col.alignment = BoxContainer.ALIGNMENT_CENTER
	_pop_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(_pop_col)
	_pop_label = T.label("0/0", 22, T.CREAM, T.bold_font())
	_pop_label.custom_minimum_size = Vector2(68, 0)
	_pop_col.add_child(_pop_label)
	_pop_sub = T.label("", 11, Color("a8fff6"), T.bold_font())
	_pop_sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pop_col.add_child(_pop_sub)
	_aether_icon = Icons.IconRect.new("aether", 30)
	_aether_icon.visible = false
	row.add_child(_aether_icon)
	_aether_label = T.label("0", 22, Color("a8fff6"), T.bold_font())
	_aether_label.visible = false
	row.add_child(_aether_label)


func _build_top_center() -> void:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(v)
	_banner_box = v
	var banner := PanelContainer.new()
	banner.add_theme_stylebox_override("panel", T.box(T.PARCH, T.WOOD, 4, 22, 6, 12))
	banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(banner)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	banner.add_child(row)
	_age_badge = T.label("I", 18, T.CREAM, T.title_font())
	_age_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_age_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_age_badge.custom_minimum_size = Vector2(38, 34)
	_age_badge.add_theme_stylebox_override("normal", T.box(T.BRASS_DARK, T.WOOD_DARK, 2, 17, 0, 2))
	row.add_child(_age_badge)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	_age_name = T.label("Expedition Age", 20, T.INK, T.title_font())
	col.add_child(_age_name)
	_age_bar = ProgressBar.new()
	_age_bar.custom_minimum_size = Vector2(180, 8)
	_age_bar.show_percentage = false
	_age_bar.add_theme_stylebox_override("fill", T.box(T.BRASS, Color(0, 0, 0, 0), 0, 4, 0, 0))
	_age_bar.visible = false
	col.add_child(_age_bar)
	_alert = T.outlined("UNDER ATTACK!  (tap)", 18, Color("ff6a50"), T.bold_font())
	_alert.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_alert.visible = false
	_alert.mouse_filter = Control.MOUSE_FILTER_STOP
	_alert.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			util_pressed.emit("alert_jump"))
	_block(_alert)
	v.add_child(_alert)


func _build_top_right() -> void:
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(row)
	_top_right = row
	_ship = ShipButton.new()
	_ship.pressed.connect(func() -> void: util_pressed.emit("ship"))
	row.add_child(_ship)
	_block(_ship)
	_sound_btn = round_button("mute" if GameConfig.muted else "sound", 56, func() -> void: toggle_volume_popup())
	_sound_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(_sound_btn)
	var menu := round_button("menu", 56, func() -> void: util_pressed.emit("menu"))
	menu.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	row.add_child(menu)
	_menu_btn = menu


var _top_fit_key := ""

## Upright phones: shrinks the top row's readouts and buttons until the row
## fits the screen width (big numbers, Aether, a large interface size).
func _fit_top_portrait() -> void:
	if layout != "portrait" or _top_row.get_parent() == null:
		return
	var key := "%s|%s|%s|%s|%s|%d" % [_res_labels[0].text.length(), _res_labels[1].text.length(),
		_res_labels[2].text.length(), _pop_label.text.length(), _pop_sub.text.length(), roundi(_safe.size.x)]
	if key == _top_fit_key:
		return
	_top_fit_key = key
	# The strip bleeds past the safe area and pads 10 inside it on each side.
	var avail := _safe.size.x - 20.0
	var base: int = 24 if _cutout_gap > 0.0 else 27
	var f := base
	while true:
		var k := float(f) / base
		for l in _res_labels:
			l.add_theme_font_size_override("font_size", f)
			l.custom_minimum_size.x = 0.0 if f < base else f * 2.0
		for l in _res_subs:
			l.add_theme_font_size_override("font_size", roundi(f * 0.62))
		_pop_label.add_theme_font_size_override("font_size", f)
		_pop_label.custom_minimum_size.x = 0.0 if f < base else f * 2.4
		_pop_sub.add_theme_font_size_override("font_size", roundi(f * 0.62))
		var ic := (32.0 if _cutout_gap > 0.0 else 36.0) * k
		for icn in _res_icons:
			icn.custom_minimum_size = Vector2(ic, ic)
		# The round buttons give way faster than the numbers.
		var tb := (54.0 if _cutout_gap > 0.0 else 72.0) * maxf(1.0 - (1.0 - k) * 2.0, 0.72)
		_resize_round(_menu_btn, tb)
		_age_ring.custom_minimum_size = Vector2(tb, tb)
		_ship_chip.custom_minimum_size = Vector2(tb, tb)
		if _top_row.get_combined_minimum_size().x <= avail or f <= 16:
			break
		f -= 1
	if OS.get_cmdline_user_args().has("--debugwidth"):
		print("top row fit: font %d of %d, row %.0f of %.0f" % [f, base, _top_row.get_combined_minimum_size().x, avail])


func update_top(pl: SimWorld.Player, under_attack: bool) -> void:
	for r in 3:
		_res_labels[r].text = str(pl.res[r] / Fx.ONE)
	_pop_label.text = "%d/%d" % [pl.pop, pl.pop_cap]
	if _desktop:
		_pop_label.mouse_filter = Control.MOUSE_FILTER_PASS
		_pop_label.tooltip_text = "Population / room in Houses. Shipments, Ministers and treasures\ncan take you over the limit; train more once there's room again."
		var need := pl.ship_cost()
		_ship.tooltip_text = "Capital shipment (B): %d / %d Renown" % [mini(pl.renown, need) / Fx.ONE, need / Fx.ONE] \
			if pl.ship_card == SimWorld.NO_ID else "Capital shipment (B): one is on its way"
	_pop_label.add_theme_color_override("font_color", Color("ff9a80") if pl.pop >= pl.pop_cap else T.CREAM)
	var show_ae := pl.aether > 0 or pl.age >= Defs.MAX_AGE
	# Upright phones have no room for another column: Aether sits under population.
	var stack := layout == "portrait"
	_aether_icon.visible = show_ae and not stack
	_aether_label.visible = show_ae and not stack
	_aether_label.text = str(pl.aether / Fx.ONE)
	_pop_sub.text = ("%d aether" % (pl.aether / Fx.ONE)) if show_ae and stack else ""
	_fit_top_portrait()
	_age_badge.text = ["", "I", "II", "III"][pl.age]
	_age_name.text = "%s Age" % Defs.AGE_NAMES[pl.age]
	_age_bar.visible = pl.aging_left > 0
	if pl.aging_left > 0:
		var total := Defs.AGE_TIME[pl.age + 1]
		_age_bar.max_value = total
		_age_bar.value = total - pl.aging_left
		_age_name.text = "To the %s Age" % Defs.AGE_NAMES[pl.age + 1]
	# The big Age banner shows in the phone layout, elsewhere only while aging up.
	var banner := _banner_box.get_child(0) as Control
	banner.visible = layout == "phone" or pl.aging_left > 0
	var roman: String = ["", "I", "II", "III"][pl.age]
	if pl.aging_left > 0:
		var pct := 100 - pl.aging_left * 100 / Defs.AGE_TIME[pl.age + 1]
		_age_chip.text = "  %s > %s  %d%%  " % [roman, ["", "I", "II", "III"][pl.age + 1], pct]
	elif layout == "desktop":
		_age_chip.text = "  %s  -  %s Age  " % [roman, Defs.AGE_NAMES[pl.age]]
	else:
		_age_chip.text = "  %s  " % roman
	_alert.visible = false
	_ship.update_state(pl)
	_ship_chip.update_state(pl)
	_age_ring.set_state(pl.age, 0.0 if pl.aging_left <= 0 else 1.0 - float(pl.aging_left) / Defs.AGE_TIME[pl.age + 1])


func set_stats(text: String) -> void:
	_stats.visible = GameConfig.show_fps
	_size_check.visible = GameConfig.size_check
	if _stats.visible:
		_stats.text = text


# --- v0.11 match HUD pieces ------------------------------------------------------

func _build_v11() -> void:
	var k := 1.8 if not _desktop else 1.3
	_age_ring = HudParts.AgeRing.new(k)
	_ship_chip = HudParts.ShipChip.new(k)
	_ship_chip.pressed.connect(func() -> void: util_pressed.emit("ship"))
	_block(_ship_chip)
	_pills = HudParts.PillStack.new(k)
	_pills.go_pressed.connect(func() -> void: util_pressed.emit("alert_jump"))
	_safe.add_child(_pills)
	_edge = HudParts.EdgeArrow.new(k)
	_edge.pressed.connect(func() -> void: util_pressed.emit("alert_jump"))
	_safe.add_child(_edge)
	_block(_edge)
	_age_banner = HudParts.AgeBanner.new(k)
	_safe.add_child(_age_banner)
	_coach = HudParts.CoachCard.new(k)
	_coach.visible = false
	_coach.next_pressed.connect(func() -> void: coach_next.emit())
	_coach.skip_pressed.connect(func() -> void: coach_skip.emit())
	_safe.add_child(_coach)
	_block(_coach)
	_extra_v = VBoxContainer.new()
	_extra_v.add_theme_constant_override("separation", 8)
	_extra_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extra_v.visible = false
	_queue_row = HBoxContainer.new()
	_queue_row.add_theme_constant_override("separation", 6)
	_queue_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extra_v.add_child(_queue_row)
	_chips_flow = HFlowContainer.new()
	_chips_flow.add_theme_constant_override("h_separation", 8)
	_chips_flow.add_theme_constant_override("v_separation", 8)
	_chips_flow.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_extra_v.add_child(_chips_flow)
	_toast_panel.visible = false


## Positions the pills, edge arrow, Age banner, coach card and (phone) the
## queue / type chips row for the current layout.
func _place_v11(S: Vector2, top_h: float, vis_top: float) -> void:
	var left := 0.0
	var right := S.x
	if layout == "portrait":
		right = _mini_frame.position.x - 10
	elif layout == "phone":
		right = S.x - _top_right.size.x - 10
	var pw := minf(right - left, 560.0)
	_pills.size = Vector2(pw, _pills.get_combined_minimum_size().y)
	_pills.position = Vector2(left, top_h + 8 + (_res_bar.size.y if layout == "phone" else 0.0))
	for c in _pills.get_children():
		(c as Control).size_flags_horizontal = Control.SIZE_SHRINK_BEGIN if c.has_meta("text") else Control.SIZE_FILL
	var by := top_h + 8
	if layout == "portrait":
		by = _mini_frame.position.y + _mini_frame.size.y + 14
	elif layout == "phone":
		by = top_h + _res_bar.size.y + 10
	_age_banner.position = Vector2((S.x - _age_banner.size.x) * 0.5, by)
	if _coach.visible:
		var cw := minf(S.x, 640.0)
		_coach.size = Vector2(cw, 0)
		_coach.size = Vector2(cw, _coach.get_combined_minimum_size().y)
		_coach.position = Vector2((S.x - cw) * 0.5, vis_top - _coach.size.y - 14)
	if layout == "phone" and _extra_v.visible:
		_extra_v.size = Vector2(minf(S.x - _upill.size.x - 20, 760), 0)
		_extra_v.size = Vector2(_extra_v.size.x, _extra_v.get_combined_minimum_size().y)
		_extra_v.position = Vector2(0.0 if not left_handed else S.x - _extra_v.size.x, _lbar.position.y - _extra_v.size.y - 8)
	if _edge.visible:
		_edge.size = _edge.custom_minimum_size


## Labels under the bottom buttons on touch screens ("Idle", "Army" ...).
func _label_utils(on: bool, font: int) -> void:
	var names := {0: "Select", 1: "Idle", 2: "Army", 3: "Pathfinder", 4: "Home"}
	var btns: Array = []
	for i in names:
		btns.append([_util_btns[i], names[i]])
	btns.append([_groups_btn, "Groups"])
	for pair: Array in btns:
		var b: Button = pair[0]
		var cap: Label = b.get_node_or_null("Cap")
		if cap == null:
			cap = T.label(pair[1], font, T.CREAM, T.bold_font())
			cap.name = "Cap"
			cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cap.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cap.anchor_left = 0.0
			cap.anchor_right = 1.0
			cap.anchor_top = 1.0
			cap.anchor_bottom = 1.0
			b.add_child(cap)
		cap.visible = on
		cap.add_theme_font_size_override("font_size", font)
		cap.offset_left = -12
		cap.offset_right = 12
		cap.offset_top = -font - 6
		cap.offset_bottom = -3
		for c in b.get_children():
			if c is Icons.IconRect:
				_center_icon(c)
				if on:
					c.anchor_top = 0.1
					c.anchor_bottom = 0.66
					c.anchor_left = 0.22
					c.anchor_right = 0.78
		if b == _groups_btn:
			b.text = "" if on else "1·2·3"
			if on and b.get_node_or_null("GIcon") == null:
				var gi := Icons.IconRect.new("group", 0)
				gi.name = "GIcon"
				b.add_child(gi)
				_center_icon(gi)
				gi.anchor_top = 0.1
				gi.anchor_bottom = 0.66
				gi.anchor_left = 0.22
				gi.anchor_right = 0.78
			var gi2 := b.get_node_or_null("GIcon")
			if gi2 != null:
				gi2.visible = on


## The queue strip (buildings) and type chips (mixed selections).
## data["queue"]: [{portrait, icon, text, prog}]; data["types"]: [{portrait, count, name, type}]
func _update_extra(data: Dictionary) -> void:
	var q: Array = data.get("queue", [])
	var types: Array = data.get("types", [])
	var sig := str(q) + "|" + str(types) + str(Portraits.ready) + layout
	if sig == _extra_sig:
		return
	_extra_sig = sig
	var k := 1.8 if layout != "desktop" else 1.2
	for c in _queue_row.get_children():
		_blocking.erase(c)
		c.queue_free()
	for c in _chips_flow.get_children():
		_blocking.erase(c)
		c.queue_free()
	for i in q.size():
		var e: Dictionary = q[i]
		var chip := HudParts.QueueChip.new(k, Portraits.get_tex(e.get("portrait", "")), e.get("icon", "upgrade"),
			e.get("text", ""), float(e.get("prog", -1.0)), i == 0)
		var idx := i
		chip.pressed.connect(func() -> void: command_pressed.emit("cancel_i", idx))
		chip.tooltip_text = "Click to cancel (refunded)" if _desktop else ""
		_block(chip)
		_queue_row.add_child(chip)
	if not q.is_empty():
		var hint := T.label("tap to cancel" if layout != "desktop" else "click to cancel", 13 if layout != "desktop" else 11, T.INK_SOFT, T.body_font())
		hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_queue_row.add_child(hint)
	# PC: many kinds at once show counts only (names in the tooltip) to stay on one row.
	var short := layout == "desktop" and types.size() > 4
	for t: Dictionary in types:
		var chip := HudParts.TypeChip.new(k * (0.85 if layout == "phone" else 1.0), Portraits.get_tex(t.get("portrait", "")),
			int(t.get("count", 0)), "" if short else t.get("name", ""))
		chip.tooltip_text = t.get("name", "") if layout == "desktop" else ""
		var ty: int = t.get("type", 0)
		chip.pressed.connect(func() -> void:
			if not _consume_long(chip):
				command_pressed.emit("keep_type", ty))
		_add_long_press(chip, func() -> void: command_long.emit("drop_type", ty))
		_block(chip)
		_chips_flow.add_child(chip)
	_queue_row.visible = not q.is_empty()
	_chips_flow.visible = not types.is_empty()
	_extra_v.visible = not q.is_empty() or not types.is_empty()


## Economy readout from main: gatherers per resource, rates per minute,
## breakdown rows and idle Settlers.
## econ: {on: [f, w, g], rate: [f, w, g], rows: [[[icon, text, n], ...] x3], idle: n}
var _clock_label: Label


func set_clock(text: String) -> void:
	if _clock_label != null:
		_clock_label.text = text


func set_econ(econ: Dictionary) -> void:
	_econ = econ
	var on: Array = econ.get("on", [0, 0, 0])
	for r in 3:
		_res_subs[r].text = "%d on it" % int(on[r])
	# An open resource pop-over follows the numbers instead of freezing them.
	if _res_pop != null and is_instance_valid(_res_pop) and Time.get_ticks_msec() - _res_pop_t > 1000:
		var rr: int = _res_pop.get_meta("r", 0)
		_close_res_pop()
		show_res_popover(rr)


func show_res_popover(r: int) -> void:
	if _res_pop != null:
		var same: bool = _res_pop.get_meta("r", -1) == r
		_close_res_pop()
		if same:
			return
	var k := 1.8 if not _desktop else 1.2
	_res_pop = PanelContainer.new()
	_res_pop.set_meta("r", r)
	_res_pop_t = Time.get_ticks_msec()
	var sb := StyleBoxFlat.new()
	sb.bg_color = HudParts.PARCH
	sb.border_color = T.BRASS_DARK
	sb.set_border_width_all(roundi(1.5 * k))
	sb.set_corner_radius_all(T.R_LG)
	sb.set_content_margin_all(12 * k)
	sb.shadow_color = Color(0, 0, 0, 0.55)
	sb.shadow_size = roundi(8 * k)
	_res_pop.add_theme_stylebox_override("panel", sb)
	_res_pop.mouse_filter = Control.MOUSE_FILTER_STOP
	_safe.add_child(_res_pop)
	_block(_res_pop)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", roundi(8 * k))
	_res_pop.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := T.label("%s %d" % [Defs.RES_NAMES[r], int((_econ.get("res", [0, 0, 0]) as Array)[r])], roundi(17 * k), HudParts.PARCH_INK, T.title_font())
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	var rate: Array = _econ.get("rate", [0, 0, 0])
	head.add_child(T.label("+%d / min" % int(rate[r]), roundi(14 * k), Color("3f6a2e"), T.bold_font()))
	var line := ColorRect.new()
	line.color = Color("c9b585")
	line.custom_minimum_size = Vector2(0, maxf(1.0, k * 0.6))
	v.add_child(line)
	var rows: Array = (_econ.get("rows", [[], [], []]) as Array)[r]
	if rows.is_empty():
		v.add_child(T.label("Nobody is gathering %s." % Defs.RES_NAMES[r].to_lower(), roundi(14 * k), HudParts.PARCH_INK, T.body_font()))
	for row: Array in rows:
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", roundi(8 * k))
		h.add_child(Icons.IconRect.new(row[0], 22 * k))
		var l := T.label(row[1], roundi(14 * k), HudParts.PARCH_INK, T.bold_font())
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(l)
		h.add_child(T.label(str(row[2]), roundi(14 * k), HudParts.PARCH_INK, T.title_font()))
		v.add_child(h)
	var idle := int(_econ.get("idle", 0))
	if idle > 0:
		var h2 := HBoxContainer.new()
		h2.add_theme_constant_override("separation", roundi(8 * k))
		h2.add_child(Icons.IconRect.new("idle", 22 * k))
		var l2 := T.label("Idle Settlers", roundi(14 * k), Color("8e2318"), T.bold_font())
		l2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h2.add_child(l2)
		h2.add_child(T.label(str(idle), roundi(14 * k), Color("8e2318"), T.title_font()))
		v.add_child(h2)
		var send := FrontEnd.Plaque.new("Send idle Settlers to %s" % Defs.RES_NAMES[r].to_lower(), k * 0.66, true)
		send.pressed.connect(func() -> void:
			_close_res_pop()
			util_pressed.emit("idle_res_%d" % r))
		_block(send)
		v.add_child(send)
	_res_pop.custom_minimum_size.x = 250 * k
	_res_pop.size = _res_pop.get_combined_minimum_size()
	var cell := _res_cells[r].get_global_rect()
	var o := _safe.get_global_rect().position
	_res_pop.position = Vector2(clampf(cell.position.x - o.x - 20, 0, _safe.size.x - _res_pop.size.x), cell.end.y - o.y + 12)


func _close_res_pop() -> void:
	if _res_pop != null:
		_blocking.erase(_res_pop)
		_res_pop.queue_free()
		_res_pop = null


## The attack alert: a red pill with Go, plus an arrow on the screen edge when
## the fight is off screen (screen_pos in UI units, or Vector2.INF if unknown).
func set_attack(on: bool, title: String = "", sub: String = "", screen_pos: Vector2 = Vector2.INF, count: int = 0) -> void:
	_pills.set_attack(on, title, sub)
	if not on or screen_pos == Vector2.INF:
		_edge.visible = false
		return
	var S := _safe.size
	var o := _safe.get_global_rect().position
	var p := screen_pos - o
	var margin := 40.0
	var inside := Rect2(Vector2(0, 0), S).grow(-margin).has_point(p)
	if inside:
		_edge.visible = false
		return
	var c := S * 0.5
	var d := (p - c).normalized()
	_edge.dir = d
	_edge.count = count
	_edge.visible = true
	_edge.size = _edge.custom_minimum_size
	var half := _edge.size * 0.5
	var top := maxf(140.0, _pills.position.y + _pills.size.y + 12.0)
	var bottom := _bottom_top - 20.0
	var pos := c + d * maxf(S.x, S.y)
	pos.x = clampf(pos.x, half.x + 6, S.x - half.x - 6)
	pos.y = clampf(pos.y, top + half.y, maxf(bottom - half.y, top + half.y))
	_edge.position = pos - half
	_edge.queue_redraw()


func age_banner(title: String, sub: String) -> void:
	_age_banner.play(title, sub)


func show_coach(i: int, n: int, title: String, text: String) -> void:
	_coach.set_step(i, n, title, text, i == n - 1)
	_coach.visible = true


func hide_coach() -> void:
	_coach.visible = false


# --- Toast ----------------------------------------------------------------------

func _build_toast() -> void:
	_toast_panel = PanelContainer.new()
	_toast_panel.add_theme_stylebox_override("panel", T.box(T.WOOD, T.BRASS_DARK, 3, 18, 6, 14))
	_toast_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_panel.visible = false
	_safe.add_child(_toast_panel)
	_toast = T.label("", 19, T.CREAM, T.bold_font())
	_toast_panel.add_child(_toast)


## A full-screen card shown while a new map is generated (that blocks for a
## moment, more on phones).
func show_loading(map_name: String) -> void:
	var cover := ColorRect.new()
	cover.color = Color("120c08")
	cover.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(cover)
	var cc := CenterContainer.new()
	cc.set_anchors_preset(Control.PRESET_FULL_RECT)
	cover.add_child(cc)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	cc.add_child(box)
	var t := T.label("Surveying the land", 30, T.BRASS, T.title_font())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(t)
	var n := T.label(map_name, 22, T.CREAM, T.body_font())
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(n)


func toast(text: String, secs: float = 2.6) -> void:
	if front_end_open():
		_front.flash(text, secs)
		return
	var kind := "info"
	var icon := ""
	var low := text.to_lower()
	if low.contains("completed") or low.contains("arrived") or low.contains("reached") or low.contains("researched"):
		kind = "good"
		icon = "crate" if low.contains("shipment") else "upgrade"
	elif low.contains("idle"):
		kind = "idle"
		icon = "idle"
	_pills.push(text, kind, secs, icon)


# --- Bottom left: minimap + selection -------------------------------------------

func _build_bottom_left() -> void:
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", T.box(HudParts.NIGHT, T.BRASS, 2, 8, 4, 5))
	_safe.add_child(frame)
	_mini_frame = frame
	minimap = Minimap.new()
	minimap.custom_minimum_size = Vector2(172, 172)
	frame.add_child(minimap)
	_block(frame)
	# The match clock sits in the minimap's corner.
	_clock_label = T.outlined("0:00", 13, T.CREAM, T.bold_font())
	_clock_label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_clock_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_clock_label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_clock_label.position = Vector2(-4, -2)
	_clock_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.add_child(_clock_label)

	_sel_panel = PanelContainer.new()
	_sel_panel.add_theme_stylebox_override("panel", T.parchment_panel(16, 10))
	_sel_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	_sel_panel.custom_minimum_size = Vector2(360, 0)
	_sel_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sel_panel.visible = false
	_safe.add_child(_sel_panel)
	_block(_sel_panel)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	_sel_panel.add_child(h)
	var pframe := PanelContainer.new()
	pframe.add_theme_stylebox_override("panel", T.box(T.FRAME, T.WOOD, 3, 12, 0, 2))
	pframe.custom_minimum_size = Vector2(92, 92)
	pframe.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	h.add_child(pframe)
	_sel_portrait = TextureRect.new()
	_sel_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sel_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_sel_portrait.custom_minimum_size = Vector2(84, 84)
	pframe.add_child(_sel_portrait)
	_sel_icon = Icons.IconRect.new("", 84)
	pframe.add_child(_sel_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(v)
	_sel_title = T.label("", 21, T.INK, T.bold_font())
	v.add_child(_sel_title)
	var hp_holder := Control.new()
	hp_holder.custom_minimum_size = Vector2(230, 20)
	v.add_child(hp_holder)
	_sel_bar = HudParts.HpBar.new(13)
	_sel_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_holder.add_child(_sel_bar)
	_sel_hp = ProgressBar.new()
	_sel_hp.show_percentage = false
	_sel_hp.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_holder.add_child(_sel_hp)
	_sel_hp_text = T.outlined("", 13, T.CREAM, T.bold_font())
	_sel_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sel_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_sel_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_holder.add_child(_sel_hp_text)
	_sel_hp.visible = false
	_sel_hp_text.visible = false
	_sel_info = T.label("", 15, T.INK_SOFT)
	_sel_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sel_info.custom_minimum_size = Vector2(240, 0)
	v.add_child(_sel_info)
	_sel_groups = HBoxContainer.new()
	_sel_groups.add_theme_constant_override("separation", 4)
	v.add_child(_sel_groups)
	_sel_x = _deselect_button(48)
	h.add_child(_sel_x)


var _overview := ""
var _res_pop_t := 0
## PC: hover tooltips for command tiles. main sets the provider:
## (action, arg, tile data) -> {title, lines, key} or {}.
var tip_provider: Callable
var _hover_tile: Control = null
var _hover_data: Dictionary = {}
var _hover_t := 0.0
var _hover_tip: PanelContainer = null
var _desk_w := -1.0 ## width the PC panel was laid out for

func _begin_hover(tile: Control, action: String, arg: int, data: Dictionary) -> void:
	_hover_tile = tile
	_hover_data = {"action": action, "arg": arg, "tile": data}
	_hover_t = 0.3


func _end_hover(tile: Control) -> void:
	if tile == _hover_tile or tile == null:
		_hover_tile = null
		if _hover_tip != null:
			_hover_tip.queue_free()
			_hover_tip = null


## A tooltip just above the hovered tile: name and hotkey, cost, stats, why it's locked.
func _show_hover_tip() -> void:
	if not tip_provider.is_valid() or _hover_tile == null:
		return
	var info: Dictionary = tip_provider.call(_hover_data["action"], _hover_data["arg"], _hover_data["tile"])
	if info.is_empty():
		return
	if _hover_tip != null:
		_hover_tip.queue_free()
	_hover_tip = PanelContainer.new()
	var sb := T.box(T.PARCH, T.BRASS_DARK, 2, 10, 8, 10)
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 6
	_hover_tip.add_theme_stylebox_override("panel", sb)
	_hover_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(_hover_tip)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 3)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_tip.add_child(v)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	v.add_child(head)
	head.add_child(T.label(str(info.get("title", "")), 17, T.INK, T.title_font()))
	var key: String = info.get("key", "")
	if key != "":
		var kc := T.label(key, 13, T.CREAM, T.bold_font())
		kc.add_theme_stylebox_override("normal", T.box(T.WOOD_DARK, T.BRASS_DARK, 1, 4, 6, 1))
		kc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head.add_child(kc)
	for l in info.get("lines", []):
		var lab := T.label(str(l), 13, T.INK_SOFT)
		lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		lab.custom_minimum_size = Vector2(320, 0)
		v.add_child(lab)
	_hover_tip.size = _hover_tip.get_combined_minimum_size()
	var o := _safe.get_global_rect().position
	var r := _hover_tile.get_global_rect()
	var S := _safe.size
	var x := clampf(r.get_center().x - o.x - _hover_tip.size.x * 0.5, 6.0, S.x - _hover_tip.size.x - 6.0)
	var y := r.position.y - o.y - _hover_tip.size.y - 8.0
	_hover_tip.position = Vector2(x, maxf(y, 6.0))


var _hover_tag: Label = null

## PC: a small name-and-health tag beside the cursor ("" hides it).
func set_hover_tag(text: String, screen_pos: Vector2) -> void:
	if text == "":
		if _hover_tag != null:
			_hover_tag.visible = false
		return
	if _hover_tag == null:
		_hover_tag = T.outlined("", 13, T.CREAM, T.bold_font())
		_hover_tag.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(_hover_tag)
	_hover_tag.text = text
	_hover_tag.visible = true
	_hover_tag.size = _hover_tag.get_combined_minimum_size()
	_hover_tag.global_position = screen_pos + Vector2(18, 14)


## PC: what the empty selection panel shows (idle Settlers, army, clock).
func set_overview(text: String) -> void:
	_overview = text
	if not _has_sel and layout == "desktop":
		_sel_info.text = text


## data: {title, portrait, icon, hp, hp_text, info, groups: [[portrait, count]]}
func show_selection(data: Dictionary) -> void:
	_update_strip(data)
	_update_extra(data)
	_has_sel = not data.is_empty()
	_sel_panel.visible = layout == "desktop"
	# PC: Esc and clicking the ground deselect, so no big X in the panel.
	_sel_x.visible = _has_sel and layout != "desktop"
	# PC keeps the panel one height: two lines of jobs, and the type buttons
	# below stand in for the small portrait row.
	var typed := layout == "desktop" and data.has("types")
	_sel_info.max_lines_visible = 2 if typed else 3
	_sel_groups.visible = not typed
	if data.is_empty():
		_sel_title.text = "Nothing selected"
		_sel_info.text = "Click a unit or building, or drag to box-select."
		if layout == "desktop" and _overview != "":
			_sel_info.text = _overview
		_sel_portrait.visible = false
		_sel_icon.visible = true
		_sel_icon.set_icon("flag")
		_sel_hp.get_parent().visible = false
		for c in _sel_groups.get_children():
			c.queue_free()
		_groups_sig = ""
		return
	_sel_title.text = data.get("title", "")
	var tex: Texture2D = Portraits.get_tex(data.get("portrait", ""))
	_sel_portrait.texture = tex
	_sel_portrait.visible = tex != null
	_sel_icon.visible = tex == null
	_sel_icon.set_icon(data.get("icon", "flag") if tex == null else "")
	var hp: float = data.get("hp", -1.0)
	_sel_hp.get_parent().visible = hp >= 0.0
	_sel_hp.max_value = 1.0
	_sel_hp.value = hp
	var fill := T.GREEN if hp > 0.5 else (T.BRASS if hp > 0.25 else T.RED)
	if data.get("progress", false):
		fill = T.BRASS
	_sel_hp.add_theme_stylebox_override("fill", T.box(fill, Color(0, 0, 0, 0), 0, 6, 0, 0))
	_sel_hp_text.text = data.get("hp_text", "")
	_sel_bar.set_bar(hp, data.get("hp_text", ""), fill)
	_sel_info.text = data.get("info", "")
	var gsig := str(data.get("groups", [])) + str(Portraits.ready)
	if gsig == _groups_sig:
		return
	_groups_sig = gsig
	for c in _sel_groups.get_children():
		c.queue_free()
	for g: Array in data.get("groups", []):
		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override("panel", T.box(T.FRAME, T.WOOD, 2, 8, 0, 1))
		_sel_groups.add_child(slot)
		var tr := TextureRect.new()
		tr.texture = Portraits.get_tex(g[0])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(40, 40)
		slot.add_child(tr)
		var n := T.outlined(str(g[1]), 14, T.CREAM, T.bold_font())
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		slot.add_child(n)


# --- Bottom right: utilities + command card ---------------------------------------

func _build_bottom_right() -> void:
	var box := VBoxContainer.new()
	box.alignment = BoxContainer.ALIGNMENT_END
	box.add_theme_constant_override("separation", 8)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_safe.add_child(box)
	_br_box = box
	var utils := HBoxContainer.new()
	utils.alignment = BoxContainer.ALIGNMENT_END
	utils.add_theme_constant_override("separation", 8)
	utils.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(utils)
	_utils_row = utils
	_util_box = round_button("box", 58, func() -> void: pass)
	_util_box.toggle_mode = true
	_util_box.toggled.connect(func(on: bool) -> void: box_mode_toggled.emit(on))
	utils.add_child(_util_box)
	var idle: Button
	idle = round_button("idle", 58, func() -> void:
		if not _consume_long(idle):
			util_pressed.emit("idle"))
	_add_long_press(idle, func() -> void: util_pressed.emit("idle_all"))
	_idle_badge = _badge(idle, Vector2(38, -4))
	utils.add_child(idle)
	var army: Button
	army = round_button("army", 58, func() -> void:
		if not _consume_long(army):
			util_pressed.emit("army"))
	_add_long_press(army, func() -> void: util_pressed.emit("army_idle"))
	utils.add_child(army)
	_hero_btn = round_button("hero", 58, func() -> void: util_pressed.emit("hero"))
	utils.add_child(_hero_btn)
	utils.add_child(round_button("home", 58, func() -> void: util_pressed.emit("home")))
	for g in 3:
		var gi := g
		var gb := round_button("", 58, func() -> void:
			if not _consume_long(_group_btns[gi]):
				group_pressed.emit(gi), false)
		gb.text = str(g + 1)
		gb.add_theme_font_override("font", T.title_font())
		gb.add_theme_font_size_override("font_size", 24)
		_add_long_press(gb, func() -> void: group_assign.emit(gi))
		_group_btns.append(gb)
		utils.add_child(gb)
	for c in utils.get_children():
		_util_btns.append(c as Button)
	# Touch layouts fold groups 1-3 into one button with a pop-up row.
	_groups_btn = round_button("", 58, func() -> void:
		_groups_pop.visible = not _groups_pop.visible
		_apply_layout())
	_groups_btn.text = "1·2·3"
	_groups_btn.add_theme_font_override("font", T.title_font())
	_groups_btn.add_theme_font_size_override("font_size", 20)
	_groups_btn.add_theme_color_override("font_color", T.CREAM)
	_groups_pop = PanelContainer.new()
	_groups_pop.add_theme_stylebox_override("panel", T.box(T.WOOD, T.BRASS_DARK, 2, 4, 6, 10))
	_groups_pop.mouse_filter = Control.MOUSE_FILTER_STOP
	_groups_pop.visible = false
	_safe.add_child(_groups_pop)
	_block(_groups_pop)
	_groups_row = HBoxContainer.new()
	_groups_row.add_theme_constant_override("separation", 12)
	_groups_pop.add_child(_groups_row)
	for gb in _group_btns:
		gb.pressed.connect(func() -> void: _groups_pop.visible = false)
	_cmd_grid = GridContainer.new()
	_cmd_grid.columns = 5
	_cmd_grid.add_theme_constant_override("h_separation", 6)
	_cmd_grid.add_theme_constant_override("v_separation", 6)
	_cmd_grid.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cmd_grid.size_flags_horizontal = Control.SIZE_SHRINK_END
	box.add_child(_cmd_grid)


func set_idle_count(n: int) -> void:
	_idle_badge.visible = n > 0
	_idle_badge.text = str(n)


func set_hero_state(knocked_out: bool) -> void:
	_hero_btn.modulate = Color(1, 0.55, 0.5) if knocked_out else Color.WHITE


## commands: Array of {label, portrait, icon, cost, action, arg, enabled,
## lock, badge, toggled, afford}
var _cmd_page := 0
var _cmd_actions_sig := ""


func set_commands(commands: Array) -> void:
	# Rebuilding tiles mid-tap can swallow the tap, so only rebuild on change.
	_cmd_last = commands
	# The portrait dock holds two rows; longer cards get pages with a "More" tile.
	var acts := ""
	for c: Dictionary in commands:
		acts += "%s:%d," % [c["action"], c.get("arg", 0)]
	if acts != _cmd_actions_sig:
		_cmd_actions_sig = acts
		_cmd_page = 0
		_scroll_x = 0.0
		_scroll_v = 0.0
	if layout != "desktop":
		_cmd_grid.columns = maxi(commands.size(), 1)
		if layout == "portrait" and commands.size() > 3:
			_cmd_grid.columns = (commands.size() + 1) / 2
		if layout == "portrait":
			var rows := 2 if commands.size() > 3 else 1
			_cmd_clip.custom_minimum_size.y = _tile_size.y * rows + 8 * (rows - 1)
		_cmd_clip.visible = not commands.is_empty()
		if _scroll_track != null:
			_scroll_track.visible = not commands.is_empty()
	var cap := _cmd_cap
	_cmd_pages = 1
	if commands.size() > cap:
		var per := cap - 1
		var pages := ceili(commands.size() / float(per))
		_cmd_pages = pages
		_cmd_page = _cmd_page % pages
		var view := commands.slice(_cmd_page * per, (_cmd_page + 1) * per)
		view.append({"label": "More", "icon": "menu", "action": "_more", "sub": "page %d/%d" % [_cmd_page + 1, pages]})
		commands = view
	else:
		_cmd_page = 0
	if layout == "desktop":
		var keyed: Array = []
		for k in commands.size():
			var c2: Dictionary = (commands[k] as Dictionary).duplicate()
			var keys := tile_keys()
			if k < keys.length():
				c2["key"] = keys[k]
			keyed.append(c2)
		commands = keyed
	_update_dots()
	var sig := str(commands) + str(_tile_size) + str(Portraits.ready)
	if sig == _cmd_sig:
		return
	_cmd_sig = sig
	for c in _cmd_grid.get_children():
		_blocking.erase(c)
		_cmd_grid.remove_child(c)
		c.queue_free()
	for c: Dictionary in commands:
		var action: String = c["action"]
		var arg: int = c.get("arg", 0)
		var tile := CommandTile.new(c, _tile_size)
		tile.pressed.connect(func() -> void:
			if _consume_long(tile) or Time.get_ticks_msec() < _swiped_until:
				return
			if action == "_more":
				_cmd_page += 1
				_cmd_sig = ""
				set_commands.call_deferred(_cmd_last)
				return
			command_pressed.emit(action, arg))
		_add_long_press(tile, func() -> void: command_long.emit(action, arg))
		if layout == "desktop":
			# Hover explains the tile; right-click does what a long press does.
			var td: Dictionary = c
			tile.mouse_entered.connect(func() -> void: _begin_hover(tile, action, arg, td))
			tile.mouse_exited.connect(func() -> void: _end_hover(tile))
			tile.gui_input.connect(func(e: InputEvent) -> void:
				if e is InputEventMouseButton and e.pressed and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_RIGHT:
					_end_hover(tile)
					command_long.emit(action, arg))
		if tile.batch_btn != null:
			tile.batch_btn.pressed.connect(func() -> void:
				if Time.get_ticks_msec() >= _swiped_until:
					command_pressed.emit("train_batch", arg))
			_block(tile.batch_btn)
		_block(tile)
		_cmd_grid.add_child(tile)
	# Empty slots keep the classic grid shape on the desktop panel.
	if layout == "desktop":
		var slots := _cmd_cap
		for k in range(commands.size(), slots):
			var e := Panel.new()
			e.custom_minimum_size = _tile_size
			e.add_theme_stylebox_override("panel", T.box(Color(0.16, 0.1, 0.05, 0.35), Color(0.16, 0.1, 0.05, 0.6), 2, 12, 0, 0))
			e.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_cmd_grid.add_child(e)


func _update_dots() -> void:
	if _dots == null:
		return
	var sig := "%d/%d" % [_cmd_page, _cmd_pages]
	if _dots.get_meta("sig", "") == sig:
		return
	_dots.set_meta("sig", sig)
	for c in _dots.get_children():
		c.queue_free()
	if _cmd_pages <= 1:
		return
	for k in _cmd_pages:
		var d := Panel.new()
		d.custom_minimum_size = Vector2(22 if k == _cmd_page else 10, 10)
		d.add_theme_stylebox_override("panel", T.box(T.PARCH if k == _cmd_page else T.WOOD_LIGHT, T.WOOD_DARK, 0, 5, 0, 0))
		d.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_dots.add_child(d)


func open_groups_popup() -> void:
	_groups_pop.visible = true


func set_box_mode(on: bool) -> void:
	_util_box.set_pressed_no_signal(on)


func show_box(rect: Rect2, active: bool) -> void:
	_box.visible = active
	if active:
		_box.position = rect.position
		_box.size = rect.size


# --- Portrait dock ------------------------------------------------------------------

func _build_dock() -> void:
	_dock = PanelContainer.new()
	_dock.add_theme_stylebox_override("panel", T.box(Color("1c120c"), Color(T.BRASS, 0.6), 1, 20, 10, 10))
	_dock.mouse_filter = Control.MOUSE_FILTER_STOP
	_dock.visible = false
	_safe.add_child(_dock)
	_block(_dock)
	_dock_v = VBoxContainer.new()
	_dock_v.add_theme_constant_override("separation", 10)
	_dock.add_child(_dock_v)
	# Selection strip: fixed height so the dock never jumps.
	var strip := PanelContainer.new()
	_strip = strip
	strip.add_theme_stylebox_override("panel", T.box(T.PARCH, T.WOOD_DARK, 3, 14, 0, 8))
	strip.custom_minimum_size = Vector2(0, 84)
	strip.mouse_filter = Control.MOUSE_FILTER_STOP
	# Tapping the strip centers the camera on the selection.
	strip.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			util_pressed.emit("focus_sel"))
	_dock_v.add_child(strip)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	strip.add_child(h)
	var pframe := PanelContainer.new()
	pframe.add_theme_stylebox_override("panel", T.box(T.FRAME, T.WOOD, 2, 10, 0, 1))
	pframe.custom_minimum_size = Vector2(66, 66)
	pframe.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(pframe)
	_strip_pframe = pframe
	_strip_tex = TextureRect.new()
	_strip_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_strip_tex.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_strip_tex.custom_minimum_size = Vector2(62, 62)
	pframe.add_child(_strip_tex)
	_strip_icon = Icons.IconRect.new("flag", 62)
	pframe.add_child(_strip_icon)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 2)
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_child(v)
	_strip_title = T.label("", 20, T.INK, T.bold_font())
	_strip_title.clip_text = true
	_strip_title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_strip_title)
	var hp_holder := Control.new()
	hp_holder.custom_minimum_size = Vector2(0, 20)
	v.add_child(hp_holder)
	_strip_bar = HudParts.HpBar.new(14)
	_strip_bar.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_holder.add_child(_strip_bar)
	_strip_hp = ProgressBar.new()
	_strip_hp.show_percentage = false
	_strip_hp.set_anchors_preset(Control.PRESET_FULL_RECT)
	hp_holder.add_child(_strip_hp)
	_strip_hp_text = T.outlined("", 12, T.CREAM, T.bold_font())
	_strip_hp_text.set_anchors_preset(Control.PRESET_FULL_RECT)
	_strip_hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_strip_hp_text.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	hp_holder.add_child(_strip_hp_text)
	_strip_hp.visible = false
	_strip_hp_text.visible = false
	_strip_status = T.label("", 16, T.INK_SOFT)
	_strip_status.clip_text = true
	_strip_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	v.add_child(_strip_status)
	_strip_groups = HBoxContainer.new()
	_strip_groups.add_theme_constant_override("separation", 4)
	_strip_groups.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(_strip_groups)
	# Big, obvious "done with this selection" button.
	_strip_x = _deselect_button(56)
	h.add_child(_strip_x)
	_grid_holder = Control.new()
	_grid_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dock_v.add_child(_grid_holder)
	_update_strip({})


func _update_strip(data: Dictionary) -> void:
	_strip_x.visible = not data.is_empty()
	if data.is_empty():
		_strip_title.text = "Nothing selected"
		_strip_status.text = "Tap a unit or building - or use the buttons below"
		_strip_tex.visible = false
		_strip_icon.visible = true
		_strip_icon.set_icon("flag")
		_strip_hp.get_parent().visible = false
		for c in _strip_groups.get_children():
			c.queue_free()
		return
	_strip_title.text = data.get("title", "")
	var tex: Texture2D = Portraits.get_tex(data.get("portrait", ""))
	_strip_tex.texture = tex
	_strip_tex.visible = tex != null
	_strip_icon.visible = tex == null
	_strip_icon.set_icon(data.get("icon", "flag") if tex == null else "")
	var hp: float = data.get("hp", -1.0)
	_strip_hp.get_parent().visible = hp >= 0.0
	_strip_hp.max_value = 1.0
	_strip_hp.value = hp
	var fill := T.GREEN if hp > 0.5 else (T.BRASS if hp > 0.25 else T.RED)
	if data.get("progress", false):
		fill = T.BRASS
	_strip_hp.add_theme_stylebox_override("fill", T.box(fill, Color(0, 0, 0, 0), 0, 6, 0, 0))
	_strip_hp_text.text = data.get("hp_text", "")
	_strip_bar.set_bar(hp, data.get("hp_text", ""), fill)
	# One line of status: the first line of the info text.
	var info: String = data.get("info", "")
	_strip_status.text = data.get("status", info.split("\n")[0] if info != "" else "")
	var gsig := "strip" + str(data.get("groups", [])) + str(Portraits.ready)
	if _strip_groups.get_meta("sig", "") == gsig:
		return
	_strip_groups.set_meta("sig", gsig)
	for c in _strip_groups.get_children():
		c.queue_free()
	var groups: Array = [] if data.has("types") else data.get("groups", [])
	for k in mini(groups.size(), 4):
		var g: Array = groups[k]
		var slot := PanelContainer.new()
		slot.add_theme_stylebox_override("panel", T.box(T.FRAME, T.WOOD, 2, 8, 0, 1))
		_strip_groups.add_child(slot)
		var tr := TextureRect.new()
		tr.texture = Portraits.get_tex(g[0])
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(44, 44)
		slot.add_child(tr)
		var n := T.outlined(str(g[1]), 14, T.CREAM, T.bold_font())
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		n.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
		slot.add_child(n)


# --- Placement bar ----------------------------------------------------------------

func _build_placement() -> void:
	_place_bar = PanelContainer.new()
	_place_bar.add_theme_stylebox_override("panel", T.parchment_panel(18, 10))
	_place_bar.visible = false
	_safe.add_child(_place_bar)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	_place_bar.add_child(h)
	_place_text = T.label("Tap where to build", 19, T.INK, T.bold_font())
	h.add_child(_place_text)
	# PC places with a click and cancels with right-click or Esc: no buttons.
	if not _desktop:
		var bs := Vector2(130, 72)
		h.add_child(text_button("Build", bs, func() -> void: util_pressed.emit("place_ok")))
		h.add_child(text_button("Cancel", bs, func() -> void: util_pressed.emit("place_cancel")))
	else:
		_place_text.add_theme_font_size_override("font_size", 15)


var _place_text: Label


func show_placement(on: bool) -> void:
	_place_bar.visible = on


func set_place_text(t: String) -> void:
	_place_text.text = t


# --- Input blocking -----------------------------------------------------------------

## True if a screen position is over an interactive HUD element (or a dialog
## is open), so world input should ignore it.
func is_over_ui(pos: Vector2) -> bool:
	if _dialog != null or front_end_open():
		return true
	if _res_pop != null and not _res_pop.get_global_rect().has_point(pos):
		var on_cell := false
		for c in _res_cells:
			if c.get_global_rect().has_point(pos):
				on_cell = true
		if not on_cell:
			_close_res_pop()
			return true
	if _tip != null and _tip.visible and not _tip.get_global_rect().has_point(pos):
		_tip.visible = false
		return true
	if _vol_pop != null and _vol_pop.visible and not _vol_pop.get_global_rect().has_point(pos) \
			and not _sound_btn.get_global_rect().has_point(pos):
		close_popups()
		return true
	for c in _blocking:
		if is_instance_valid(c) and c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


## True for the mouse-and-keyboard layout (a PC without a touch screen).
func is_desktop() -> bool:
	return _desktop


## Whether this device gets the mouse-and-keyboard layout (--layout=touch or
## --layout=desktop overrides it).
static func pc_layout() -> bool:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--layout="):
			return a.trim_prefix("--layout=") == "desktop"
	return OS.has_feature("pc") and not DisplayServer.is_touchscreen_available()


func dialog_open() -> bool:
	return _dialog != null


# --- Dialogs ----------------------------------------------------------------------

## True while a dialog that pauses the match (pause menu, settings) is open.
func game_paused() -> bool:
	return _dialog != null and _dialog_pauses


func set_group_counts(counts: Array) -> void:
	for g in _group_btns.size():
		var n: int = counts[g]
		_group_btns[g].modulate = Color(1, 1, 1, 1.0 if n > 0 else 0.55)
		_group_btns[g].tooltip_text = "Group %d: %d" % [g + 1, n]


## PC keys inside a dialog: 1-9 press these buttons in order, Enter the main one.
var _dialog_keys: Array[Button] = []
var _dialog_primary: Button = null


## Handles a key press for the open dialog; true if it was used.
func dialog_key(k: InputEventKey) -> bool:
	if _dialog == null:
		return false
	if (k.keycode == KEY_ENTER or k.keycode == KEY_KP_ENTER) and is_instance_valid(_dialog_primary) and not _dialog_primary.disabled:
		_dialog_primary.pressed.emit()
		return true
	var n := -1
	if k.keycode >= KEY_1 and k.keycode <= KEY_9:
		n = int(k.keycode - KEY_1)
	elif k.keycode >= KEY_KP_1 and k.keycode <= KEY_KP_9:
		n = int(k.keycode - KEY_KP_1)
	if n >= 0 and n < _dialog_keys.size() and is_instance_valid(_dialog_keys[n]) and not _dialog_keys[n].disabled:
		_dialog_keys[n].pressed.emit()
		return true
	return false


func close_dialog() -> void:
	_dialog_keys.clear()
	_dialog_primary = null
	_dialog_pauses = false
	_dialog_head = null
	_sheet_dismiss = Callable()
	_sheet_slide = null
	if _dialog != null:
		_dialog.queue_free()
		_dialog = null


var _dialog_head: HBoxContainer = null ## the open dialog's title row
var _sheet_dismiss := Callable() ## what dragging the open sheet down does
var _sheet_drag0 := INF
var _sheet_slide: Control = null


## Size factor for the sheet widgets (UI units per mockup pixel).
func ui_k() -> float:
	if _desktop:
		return 1.3
	return 2.0 if portrait else 1.5


## Opens a dialog and returns the box to fill. On touch screens it is a sheet
## that slides up from the bottom (grab handle, title, close); on desktop a
## centred card.
func _open_dialog(title: String, subtitle: String = "", closable: bool = true) -> VBoxContainer:
	if _desktop:
		return _open_card(title, subtitle, closable)
	close_dialog()
	var k := ui_k()
	var vp := get_viewport().get_visible_rect().size
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.02, 0.01, 0.55)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	_dialog = dim
	AudioManager.play("open", null, -8.0)
	var slide := Control.new()
	slide.set_anchors_preset(Control.PRESET_FULL_RECT)
	slide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(slide)
	var sheet := PanelContainer.new()
	var w := minf(vp.x, 500.0 * k)
	sheet.anchor_left = 0.5
	sheet.anchor_right = 0.5
	sheet.anchor_top = 1.0
	sheet.anchor_bottom = 1.0
	sheet.offset_left = -w * 0.5
	sheet.offset_right = w * 0.5
	sheet.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color("1c120c")
	sb.border_color = T.BRASS
	sb.border_width_top = roundi(2 * k)
	sb.corner_radius_top_left = T.R_LG
	sb.corner_radius_top_right = T.R_LG
	sb.corner_detail = 10
	sb.anti_aliasing = true
	sb.shadow_color = Color(0, 0, 0, 0.6)
	sb.shadow_size = roundi(14 * k)
	var bottom_inset := maxf(vp.y - _safe.get_global_rect().end.y, 0.0)
	sb.content_margin_left = 18 * k + maxf(_safe.offset_left - (vp.x - w) * 0.5, 0.0)
	sb.content_margin_right = 18 * k + maxf(-_safe.offset_right - (vp.x - w) * 0.5, 0.0)
	sb.content_margin_top = 8 * k
	sb.content_margin_bottom = 20 * k + bottom_inset
	sheet.add_theme_stylebox_override("panel", sb)
	slide.add_child(sheet)
	if OS.get_cmdline_user_args().has("--debugwidth"):
		get_tree().create_timer(0.6).timeout.connect(func() -> void:
			if is_instance_valid(sheet):
				print("DEBUGSHEET %s sheet=%d screen=%d %s" % [title, sheet.size.x, vp.x, "OVERFLOW" if sheet.size.x > vp.x + 1 else "ok"])
				if sheet.size.x > vp.x + 1:
					for c in sheet.find_children("*", "Control", true, false):
						var cc := c as Control
						if cc.get_combined_minimum_size().x > vp.x - 80:
							print("DEBUGWIDE %d %s %s %s" % [cc.get_combined_minimum_size().x, cc.get_class(), cc.name, (cc as Label).text.substr(0, 30) if cc is Label else ""]))
	_sheet_slide = slide
	_sheet_dismiss = close_dialog if closable else Callable()
	_sheet_drag0 = INF
	sheet.gui_input.connect(func(e: InputEvent) -> void: _sheet_drag(e, slide, sheet))
	if closable:
		dim.gui_input.connect(func(e: InputEvent) -> void:
			if e is InputEventMouseButton and not e.pressed and not sheet.get_global_rect().has_point((e as InputEventMouseButton).global_position):
				close_dialog())
	var outer := VBoxContainer.new()
	outer.add_theme_constant_override("separation", roundi(8 * k))
	sheet.add_child(outer)
	var grab := Panel.new()
	grab.custom_minimum_size = Vector2(54, 5) * k
	grab.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var gsb := StyleBoxFlat.new()
	gsb.bg_color = Color("6b5536")
	gsb.set_corner_radius_all(roundi(3 * k))
	grab.add_theme_stylebox_override("panel", gsb)
	grab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer.add_child(grab)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", roundi(10 * k))
	outer.add_child(head)
	_dialog_head = head
	var t := T.label(title, roundi(22 * k), T.INK, T.title_font())
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	t.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	t.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	head.add_child(t)
	if closable:
		var x := CloseX.new(k)
		x.pressed.connect(close_dialog)
		head.add_child(x)
	if subtitle != "":
		var s2 := T.label(subtitle, roundi(13.5 * k), T.INK_SOFT)
		s2.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		# Wraps to whatever width the sheet has (a fixed width overflowed
		# narrow screens).
		s2.custom_minimum_size = Vector2(minf(w - 40 * k, _sheet_avail()), 0)
		outer.add_child(s2)
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	outer.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", roundi(10 * k))
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(v)
	_fit_sheet.call_deferred(sc, v, vp.y * 0.86 - 140 * k)
	# Slide up.
	slide.position.y = vp.y * 0.35
	dim.modulate.a = 0.0
	var tw := dim.create_tween().set_parallel(true)
	tw.tween_property(slide, "position:y", 0.0, 0.22).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(dim, "modulate:a", 1.0, 0.15)
	return v


## Drag a sheet down by its handle, title or background: past a third of
## its height (or a quick flick) it closes, otherwise it springs back.
func _sheet_drag(e: InputEvent, slide: Control, sheet: Control) -> void:
	if not _sheet_dismiss.is_valid():
		return
	if e is InputEventMouseButton and (e as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		var mb := e as InputEventMouseButton
		if mb.pressed:
			_sheet_drag0 = mb.global_position.y
			slide.set_meta("t0", Time.get_ticks_msec())
		elif _sheet_drag0 != INF:
			var dy := mb.global_position.y - _sheet_drag0
			_sheet_drag0 = INF
			var dt := maxf(float(Time.get_ticks_msec() - int(slide.get_meta("t0", 0))) / 1000.0, 0.01)
			var flick := dy > 40.0 and dy / dt > 900.0
			if dy > sheet.size.y * 0.3 or flick:
				var cb := _sheet_dismiss
				var tw := slide.create_tween()
				tw.tween_property(slide, "position:y", sheet.size.y + 40.0, 0.16).set_ease(Tween.EASE_IN)
				tw.tween_callback(func() -> void:
					if is_instance_valid(slide) and slide == _sheet_slide:
						cb.call())
			else:
				slide.create_tween().tween_property(slide, "position:y", 0.0, 0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	elif e is InputEventMouseMotion and _sheet_drag0 != INF and ((e as InputEventMouseMotion).button_mask & MOUSE_BUTTON_MASK_LEFT):
		var dy2 := (e as InputEventMouseMotion).global_position.y - _sheet_drag0
		# Follows the finger down; resists going up.
		slide.position.y = dy2 if dy2 > 0.0 else dy2 * 0.2


func _fit_sheet(sc: ScrollContainer, v: Control, cap: float) -> void:
	if not is_instance_valid(sc) or not is_instance_valid(v):
		return
	sc.custom_minimum_size = Vector2(0, minf(v.get_combined_minimum_size().y, cap))


func _open_card(title: String, subtitle: String = "", closable: bool = true) -> VBoxContainer:
	close_dialog()
	var dim := ColorRect.new()
	dim.color = Color(0.06, 0.04, 0.02, 0.6)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	_root.add_child(dim)
	_dialog = dim
	AudioManager.play("open", null, -8.0)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.add_child(center)
	var outer := PanelContainer.new()
	outer.add_theme_stylebox_override("panel", T.box(T.WOOD, T.WOOD_DARK, 4, 24, 16, 8))
	center.add_child(outer)
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", T.box(T.PARCH, T.BRASS_DARK, 3, 18, 0, 22))
	outer.add_child(panel)
	# Tall dialogs scroll instead of running off small screens.
	var sc := ScrollContainer.new()
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(sc)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	sc.add_child(v)
	_fit_dialog.call_deferred(sc, v)
	var head := HBoxContainer.new()
	head.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_child(head)
	_dialog_head = head
	var t := T.label(title, 32, T.INK, T.title_font())
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(t)
	if closable:
		head.add_child(round_button("cancel", 44, func() -> void: close_dialog(), false))
	if subtitle != "":
		var s := T.label(subtitle, 17, T.INK_SOFT)
		s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		s.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		s.custom_minimum_size = Vector2(minf(620, _safe.size.x - 120), 0)
		v.add_child(s)
	return v


## The round ✕ at the top right of a sheet.
class CloseX:
	extends FrontEnd.Drawn

	func _init(p_k: float) -> void:
		super(p_k)
		custom_minimum_size = Vector2(40, 40) * k
		size_flags_vertical = Control.SIZE_SHRINK_CENTER

	func _draw() -> void:
		var c := size * 0.5
		FrontEnd.fill(self, Rect2(Vector2(k, k), size - Vector2(2 * k, 2 * k)), T.R_SM, Color("120c08") if not _down else Color("2a1411"), Color("6b5536"), 1.5 * k)
		var a := 6.0 * k
		draw_line(c + Vector2(-a, -a), c + Vector2(a, a), T.RED, 2.4 * k, true)
		draw_line(c + Vector2(a, -a), c + Vector2(-a, a), T.RED, 2.4 * k, true)


## Sizes a dialog's scroll area to its content, capped to the screen.
func _fit_dialog(sc: ScrollContainer, v: Control) -> void:
	if not is_instance_valid(sc) or not is_instance_valid(v):
		return
	var need := v.get_combined_minimum_size()
	var avail := get_viewport().get_visible_rect().size.y - 140.0
	sc.custom_minimum_size = Vector2(need.x, minf(need.y, avail))


## The width a sheet's contents have on this screen: the sheet, less its
## margins (and a scroll bar), and the rounded-corner insets. Unlimited on
## desktop, where dialogs are cards that size to fit.
func _sheet_avail(scrolls: bool = false) -> float:
	if _desktop:
		return 100000.0
	var k := ui_k()
	var vp := get_viewport().get_visible_rect().size
	var sheet_w := minf(vp.x, 500.0 * k)
	var avail := sheet_w - (52.0 if scrolls else 37.0) * k
	if sheet_w >= vp.x - 1.0:
		avail -= maxf(_safe.offset_left, 0.0) + maxf(-_safe.offset_right, 0.0)
	return avail


## How many tiles of a given width fit across a sheet, and how wide each can
## be (they shrink a little rather than drop a column).
func _fit_columns(avail: float, tile: float, sep: float, most: int, least_w: float) -> Vector2:
	var cols := most
	while cols > 1 and cols * least_w + (cols - 1) * sep > avail:
		cols -= 1
	var w := minf(tile, floorf((avail - (cols - 1) * sep) / cols))
	return Vector2(cols, w)


func _row(v: Control, sep: int = 14) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.alignment = BoxContainer.ALIGNMENT_CENTER
	h.add_theme_constant_override("separation", sep)
	v.add_child(h)
	return h


var _menu_faction := 0


var _front: FrontEnd = null


## The war-table title screen (and its New Campaign page). It stays up while
## Settings or the deck builder open over it.
func show_start_menu(faction: int = 0, page: String = "") -> void:
	close_dialog()
	if _front != null and is_instance_valid(_front):
		_front.refresh()
		if page != "":
			_front.show_page(page)
		return
	_menu_faction = faction
	AudioManager.set_mode("menu")
	_front = FrontEnd.new()
	_front.safe_src = _safe
	if page != "":
		_front.page = page
	_root.add_child(_front)
	_root.move_child(_front, _safe.get_index() + 1)
	_front.begin.connect(func(d: int, f: int) -> void:
		_menu_faction = f
		AudioManager.set_mode("match")
		_front.leave()
		_front = null
		start_game.emit(d, f))
	_front.continue_game.connect(func() -> void:
		continue_pressed.emit())
	_front.open_decks.connect(func(f: int) -> void:
		_menu_faction = f
		show_deck_builder(f))
	_front.open_settings.connect(func() -> void: show_settings(true))
	_front.open_help.connect(func() -> void: show_how_to_play())


func front_end_open() -> bool:
	return _front != null and is_instance_valid(_front)


func show_pause_menu(clock: String = "") -> void:
	var k := ui_k()
	var v := _open_dialog("Paused", "", _desktop)
	_dialog_pauses = true
	_sheet_dismiss = close_dialog # drag the sheet down to resume
	if clock != "" and _dialog_head != null:
		var c := T.label(clock, roundi(15 * k), T.INK_SOFT, T.bold_font())
		c.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		_dialog_head.add_child(c)
		_dialog_head.move_child(c, 1)
	v.add_theme_constant_override("separation", roundi(12 * k))
	var res := FrontEnd.Plaque.new("Resume", k, true)
	res.pressed.connect(close_dialog)
	v.add_child(res)
	if res is Button:
		_dialog_primary = res
	var st := FrontEnd.Plaque.new("Settings", k, false, "settings")
	st.small = true
	st.pressed.connect(func() -> void: show_settings(false))
	var rs := FrontEnd.Plaque.new("Restart", k, false, "age")
	rs.small = true
	# Side by side, or one above the other on a narrow screen.
	var side := st.get_combined_minimum_size().x + rs.get_combined_minimum_size().x + 10 * k <= _sheet_avail()
	var r2: BoxContainer = HBoxContainer.new() if side else VBoxContainer.new()
	r2.add_theme_constant_override("separation", roundi((10 if side else 12) * k))
	v.add_child(r2)
	rs.pressed.connect(func() -> void:
		close_dialog()
		restart_pressed.emit())
	for b2: Control in [st, rs]:
		b2.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		r2.add_child(b2)
	var q := FrontEnd.Plaque.new("Save & quit to menu", k)
	if q.get_combined_minimum_size().x > _sheet_avail():
		q.label = "Save & quit"
		q._size()
	q.pressed.connect(func() -> void:
		close_dialog()
		quit_to_menu.emit(true))
	v.add_child(q)
	if _desktop:
		var qd := FrontEnd.Plaque.new("Save & quit to desktop", k)
		qd.small = true
		qd.pressed.connect(func() -> void: quit_desktop.emit())
		v.add_child(qd)
	var htp := TextLink.new(k, "How to play")
	htp.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	htp.pressed.connect(func() -> void: show_how_to_play())
	v.add_child(htp)
	var rg := TextLink.new(k, "Resign")
	rg.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	rg.pressed.connect(func() -> void:
		close_dialog()
		resign_pressed.emit())
	v.add_child(rg)
	if _desktop:
		for c2 in v.get_children():
			if c2 is Control and not c2 == _dialog_head:
				(c2 as Control).custom_minimum_size.x = maxf((c2 as Control).custom_minimum_size.x, 420)


const CONTROLS := [
	["Select", "Left-click · drag a box · double-click or Ctrl+click: all of that type on screen"],
	["Add to selection", "Shift+click or Shift+drag"],
	["Orders", "Right-click: move, gather, build, attack, set a rally point"],
	["Attack-move", "Ctrl+right-click, or the Attack-move tile then a click"],
	["Waypoints", "Shift+right-click adds a stop to the route"],
	["Build", "Pick a building, left-click to place · Shift+click places another · right-click or Esc cancels"],
	["Command tiles", "Q W E R T Y U I / A S D F G H J K · Shift: a bigger batch · right-click a tile: auto-repeat and details"],
	["Groups", "Ctrl+1..0 saves · Shift+number adds · number selects · press twice to look"],
	["Idle Settler", "Z or . · Shift+Z: every idle Settler"], ["Army", "X · Shift+X: idle soldiers only"], ["Pathfinder", "C"], ["Town Hall", "V or Home"],
	["Shipment", "B"], ["Last alert", "Space"], ["Cancel queue", "Delete"],
	["Camera", "Arrows, screen edges or middle-drag · wheel zooms · PgUp / PgDn or [ ] rotate"],
	["Minimap", "Left-click looks there · right-click sends the selection"],
	["Menu", "Esc, P, Pause or F10 (pauses the match)"],
	["Fullscreen", "F11 or Alt+Enter"],
]


const HOW_TO_PLAY := [
	["The goal", "Destroy the enemy Town Hall. Lose yours and you have 60 seconds to raise a new one, or the match is lost."],
	["Economy", "Settlers gather food (hunts, berries, then Mills), wood (trees) and gold (mines, then Plantations). Houses make room for more people. Keep your Town Hall training Settlers."],
	["Ages", "Advance on the Town Hall: the Colony Age opens Stables, Markets and more shipments, the Citadel Age guns, Well Towers and the Aether Surge. Each Age-up lets you choose a Minister's reward."],
	["Counters", "Line infantry beat cavalry; skirmishers beat infantry; heavy cavalry ride down skirmishers and guns; pikes stop cavalry and break buildings; field guns blast infantry; long guns hunt guns. Your troops aim at what they counter best."],
	["Shipments", "Gathering, treasures and age-ups earn Renown. When the crate fills, pick a card from your deck: Settlers, troops or supplies arrive at the Town Hall."],
	["Pathfinder", "Your hero scouts, claims treasures (clear the guards first) and builds Trading Lodges and Rail Stations. Knocked out instead of killed: a friendly unit revives them."],
	["The frontier", "Trading Lodges beside native villages ally a tribe; Rail Stations earn gold and Renown from every caravan; Well Towers draw Aether."],
	["Defence", "Outposts and walls slow raids. Ring the Town Bell to shelter nearby Settlers: the Town Hall shoots harder for each one."],
]
const HOW_TOUCH := ["Touch", "Tap to select, tap the map to give an order. Drag to look around, pinch to zoom, twist to turn. Long-press for details and attack-move. Double-tap selects every unit of a type."]


## How the game works, in one scrollable sheet (title page and pause menu).
func show_how_to_play() -> void:
	var k := ui_k()
	var v := _open_dialog("How to play", "", true)
	var rows: Array = HOW_TO_PLAY.duplicate()
	if not _desktop:
		rows.append(HOW_TOUCH)
	for row: Array in rows:
		v.add_child(T.label(str(row[0]), roundi(15 * k), T.INK, T.title_font()))
		var d := T.label(str(row[1]), roundi(13.5 * k), T.INK_SOFT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = minf(560.0 * k, _sheet_avail() - 8)
		v.add_child(d)
	if _desktop:
		var keys := FrontEnd.Plaque.new("Keyboard and mouse (F1)", k)
		keys.small = true
		keys.pressed.connect(func() -> void: show_controls())
		v.add_child(keys)
	var done := FrontEnd.Plaque.new("Done", k, true)
	done.pressed.connect(close_dialog)
	v.add_child(done)
	_dialog_primary = done


## PC: every mouse button and key in one sheet (F1).
func show_controls() -> void:
	var k := ui_k()
	var v := _open_dialog("Keyboard and mouse", "", true)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", roundi(18 * k))
	grid.add_theme_constant_override("v_separation", roundi(6 * k))
	v.add_child(grid)
	for row: Array in CONTROLS:
		grid.add_child(T.label(str(row[0]), roundi(14 * k), T.INK, T.bold_font()))
		var d := T.label(str(row[1]), roundi(14 * k), T.INK_SOFT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		d.custom_minimum_size.x = 520 * k
		grid.add_child(d)
	var done := FrontEnd.Plaque.new("Done", k, true)
	done.pressed.connect(close_dialog)
	v.add_child(done)


## A quiet underlined text button (for Resign, so it is hard to hit by accident).
class TextLink:
	extends FrontEnd.Drawn
	var label := ""

	func _init(p_k: float, p_text: String) -> void:
		super(p_k)
		label = p_text
		var w := T.bold_font().get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, roundi(15 * k)).x
		custom_minimum_size = Vector2(w + 32 * k, 40 * k)

	func _draw() -> void:
		var fs := roundi(15 * k)
		var f := T.bold_font()
		var col := T.RED if not _down else T.RED.darkened(0.3)
		var r := Rect2(Vector2.ZERO, size)
		FrontEnd.center_text(self, f, label, fs, r, col)
		var w := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var y := r.get_center().y + f.get_descent(fs) + 2 * k
		draw_line(Vector2((r.size.x - w) * 0.5, y), Vector2((r.size.x + w) * 0.5, y), Color(col, 0.7), maxf(1.0, k * 0.7))


# --- Settings ------------------------------------------------------------------

func show_settings(from_menu: bool) -> void:
	var k := ui_k()
	var back := func() -> void:
		if from_menu:
			show_start_menu(_menu_faction)
		else:
			show_pause_menu()
	var v := _open_dialog("Settings")
	_dialog_pauses = not from_menu
	v.add_theme_constant_override("separation", roundi(4 * k))
	# Closing the sheet goes back where it came from.
	if _dialog_head != null and _dialog_head.get_child_count() > 1:
		var x := _dialog_head.get_child(_dialog_head.get_child_count() - 1)
		if x is BaseButton:
			for cn in (x as BaseButton).pressed.get_connections():
				(x as BaseButton).pressed.disconnect(cn["callable"])
			(x as BaseButton).pressed.connect(back)
	_sheet_dismiss = back
	var changed := func() -> void:
		GameConfig.save_settings()
		settings_changed.emit()
	# PC: two columns (Display on the left; Sound, Controls and Updates on the
	# right) so the card fits the screen instead of scrolling.
	var cur: Array = [v]
	var col1: VBoxContainer = null
	var col2: VBoxContainer = null
	if _desktop:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", roundi(28 * k))
		v.add_child(hb)
		var c1 := VBoxContainer.new()
		col2 = VBoxContainer.new()
		for c: VBoxContainer in [c1, col2]:
			c.add_theme_constant_override("separation", roundi(4 * k))
			c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hb.add_child(c)
		cur[0] = c1
		col1 = c1
	var grp := func(text: String) -> void:
		if col2 != null:
			cur[0] = col2 if text in ["Screen", "Updates"] else col1
		var m := MarginContainer.new()
		m.add_theme_constant_override("margin_top", roundi(8 * k))
		var gv := VBoxContainer.new()
		gv.add_theme_constant_override("separation", roundi(4 * k))
		m.add_child(gv)
		gv.add_child(T.label(text.to_upper(), roundi(11.5 * k), T.BRASS, T.title_font()))
		var line := ColorRect.new()
		line.color = Color("3a2c1c")
		line.custom_minimum_size = Vector2(0, maxf(1.0, k * 0.75))
		gv.add_child(line)
		(cur[0] as Container).add_child(m)
	var avail := _sheet_avail(true)
	var row := func(text: String, ctl: Control) -> void:
		var l := T.label(text, roundi(15 * k), T.INK, T.body_font())
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var lw := l.get_theme_font("font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1,
			l.get_theme_font_size("font_size")).x
		if lw + 12 * k + ctl.get_combined_minimum_size().x > avail:
			# Too narrow for both side by side: the label goes above its control.
			var vb := VBoxContainer.new()
			vb.add_theme_constant_override("separation", roundi(4 * k))
			l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			vb.add_child(l)
			ctl.size_flags_horizontal = Control.SIZE_SHRINK_END
			if ctl is FrontEnd.Segment and ctl.custom_minimum_size.x > avail:
				ctl.custom_minimum_size.x = avail # options squeeze closer
			vb.add_child(ctl)
			var pad := MarginContainer.new()
			pad.add_theme_constant_override("margin_top", roundi(6 * k))
			pad.add_theme_constant_override("margin_bottom", roundi(4 * k))
			pad.add_child(vb)
			(cur[0] as Container).add_child(pad)
			return
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", roundi(12 * k))
		h.custom_minimum_size.y = 44 * k
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		if _desktop:
			l.custom_minimum_size.x = lw # the card grows to fit every label
		h.add_child(l)
		ctl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		h.add_child(ctl)
		(cur[0] as Container).add_child(h)
	var seg := func(opts: Array, sel: int, cb: Callable) -> Control:
		var sg := FrontEnd.Segment.new(k, opts, sel)
		sg.custom_minimum_size.y = 36 * k
		sg.changed.connect(func(i: int) -> void:
			cb.call(i)
			changed.call())
		return sg
	var tog := func(on: bool, cb: Callable) -> Control:
		var tg := FrontEnd.Toggle.new(k, on)
		tg.toggled.connect(func(o: bool) -> void:
			cb.call(o)
			changed.call())
		return tg

	grp.call("Display")
	row.call("Graphics", seg.call(["Low", "Med", "High"], GameConfig.quality, func(i: int) -> void:
		GameConfig.apply_preset(i)
		# Show the details the preset just set.
		show_settings.call_deferred(from_menu)))
	var scales := [0.7, 0.85, 1.0]
	var rs := scales.find(GameConfig.render_scale)
	row.call("3D resolution", seg.call(["70%", "85%", "100%"], rs if rs >= 0 else 2, func(i: int) -> void:
		GameConfig.render_scale = scales[i]))
	row.call("Shadows", seg.call(["Off", "Simple", "Soft"], GameConfig.shadows, func(i: int) -> void: GameConfig.shadows = i))
	row.call("Smooth edges", tog.call(GameConfig.antialias, func(o: bool) -> void: GameConfig.antialias = o))
	row.call("Grass and flowers", seg.call(["Off", "Some", "Lots"],
		0 if not GameConfig.ground_cover else (2 if GameConfig.grass_full else 1), func(i: int) -> void:
			GameConfig.ground_cover = i > 0
			GameConfig.grass_full = i == 2))
	row.call("Weather and sky", tog.call(GameConfig.weather, func(o: bool) -> void: GameConfig.weather = o))
	row.call("Wildlife", tog.call(GameConfig.wildlife, func(o: bool) -> void: GameConfig.wildlife = o))
	var test := FrontEnd.Plaque.new("Run", k, false)
	test.small = true
	test.pressed.connect(func() -> void:
		close_dialog()
		bench_requested.emit())
	row.call("Performance test", test)
	var names: Array = []
	for id in ArtStyle.ORDER:
		names.append(ArtStyle.PRESETS[id]["name"])
	var cy := FrontEnd.Cycle.new(k, names, maxi(0, ArtStyle.ORDER.find(GameConfig.art_style)))
	cy.changed.connect(func(i: int) -> void:
		GameConfig.art_style = ArtStyle.ORDER[i]
		changed.call())
	if _desktop:
		grp.call("Screen")
	row.call("Art style", cy)
	# Max: as fast as the screen refreshes. Higher caps use more battery.
	var caps := [30, 60, 90, 120, 0]
	var ci := caps.find(GameConfig.fps_cap)
	row.call("Frame cap", seg.call(["30", "60", "90", "120", "Max"], ci if ci >= 0 else 1, func(i: int) -> void:
		GameConfig.fps_cap = caps[i]))
	if _desktop:
		# PC: 60% to 130% in tens, 100% being the size picked for the screen.
		var dsteps := [0.6, 0.7, 0.8, 0.9, 1.0, 1.1, 1.2, 1.3]
		var dnames: Array = []
		for step: float in dsteps:
			dnames.append("%d%%" % roundi(step * 100.0))
		var di := 4
		for j in dsteps.size():
			if absf(dsteps[j] - GameConfig.ui_scale) < 0.051:
				di = j
		var dcy := FrontEnd.Cycle.new(k, dnames, di)
		dcy.changed.connect(func(i: int) -> void:
			GameConfig.ui_scale = dsteps[i]
			changed.call())
		row.call("Interface size", dcy)
	else:
		var steps := [0.85, 1.0, 1.15, 1.3]
		var si := steps.find(GameConfig.ui_scale)
		row.call("Interface size", seg.call(["S", "Auto", "L", "XL"], si if si >= 0 else 1, func(i: int) -> void:
			GameConfig.ui_scale = steps[i]))
	row.call("Show FPS", tog.call(GameConfig.show_fps, func(o: bool) -> void: GameConfig.show_fps = o))
	row.call("Team colours", seg.call(["Standard", "High contrast"], 1 if GameConfig.team_contrast else 0, func(i: int) -> void:
		GameConfig.team_contrast = i == 1
		toast("Team colours change from the next match")))
	row.call("Health bars", seg.call(["When hurt", "Always"], 1 if GameConfig.bars_always else 0, func(i: int) -> void:
		GameConfig.bars_always = i == 1))
	if _desktop:
		var wcy := FrontEnd.Cycle.new(k, ["Windowed", "Borderless", "Fullscreen"], GameConfig.window_mode)
		wcy.changed.connect(func(i: int) -> void:
			GameConfig.remember_window()
			GameConfig.window_mode = i
			GameConfig.apply_window_mode()
			changed.call())
		row.call("Window", wcy)
		row.call("VSync", tog.call(GameConfig.vsync, func(o: bool) -> void:
			GameConfig.vsync = o
			GameConfig.apply_window_mode()))

	grp.call("Sound")
	for kind in ["Music", "Effects"]:
		var is_music: bool = kind == "Music"
		var sl := _slider(GameConfig.music if is_music else GameConfig.sfx)
		sl.custom_minimum_size = Vector2(150 * k, 30 * k)
		sl.value_changed.connect(func(val: float) -> void:
			if is_music:
				GameConfig.music = val
			else:
				GameConfig.sfx = val
			_push_audio()
			if not is_music:
				AudioManager.play("tap", null, 0.0, 120))
		sl.drag_ended.connect(func(_c: bool) -> void: GameConfig.save_settings())
		row.call(kind, sl)
	row.call("Mute all", tog.call(GameConfig.muted, func(o: bool) -> void:
		GameConfig.muted = o
		_push_audio()))
	# Phone-only rows stay off the PC settings.
	if not _desktop:
		row.call("Vibration", tog.call(GameConfig.haptics, func(o: bool) -> void: GameConfig.haptics = o))

	grp.call("Controls")
	if not _desktop:
		row.call("Tap on ground", seg.call(["Moves", "Deselects"], 0 if GameConfig.tap_ground_moves else 1, func(i: int) -> void:
			GameConfig.tap_ground_moves = i == 0))
	row.call("Settlers after a job", seg.call(["Deselect", "Stay"], 0 if GameConfig.deselect_after_job else 1, func(i: int) -> void:
		GameConfig.deselect_after_job = i == 0))
	var speeds := [0.6, 1.0, 1.5]
	var spi := 1
	for j in speeds.size():
		if absf(speeds[j] - GameConfig.pan_speed) < 0.05:
			spi = j
	row.call("Camera speed", seg.call(["Slow", "Normal", "Fast"], spi, func(i: int) -> void:
		GameConfig.pan_speed = speeds[i]))
	var again := text_button("Show again", Vector2(150 * k / 1.2, 34 * k), func() -> void:
		GameConfig.coach_done = false
		GameConfig.save_settings()
		toast("The first steps will guide you again"), roundi(14 * k))
	row.call("First steps", again)
	if _desktop:
		var keys := text_button("Show keys (F1)", Vector2(200 * k / 1.2, 34 * k), func() -> void: show_controls(), roundi(14 * k))
		row.call("Keyboard and mouse", keys)
	else:
		row.call("Left-handed", tog.call(GameConfig.left_handed, func(o: bool) -> void: GameConfig.left_handed = o))
		row.call("Touch size check", tog.call(GameConfig.size_check, func(o: bool) -> void: GameConfig.size_check = o))

	grp.call("Updates")
	_updates_section(cur[0], k)

	var done := FrontEnd.Plaque.new("Done", k, true)
	done.pressed.connect(back)
	var dm := MarginContainer.new()
	dm.add_theme_constant_override("margin_top", roundi(10 * k))
	dm.add_child(done)
	v.add_child(dm)


var _updater: Updater = null


func updater() -> Updater:
	if _updater == null:
		_updater = Updater.new()
		add_child(_updater)
	return _updater


## Version line, status and one button that does the next step: check,
## download, get the new app, or restart into the update.
func _updates_section(v: VBoxContainer, k: float) -> void:
	var up := updater()
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", roundi(12 * k))
	h.custom_minimum_size.y = 52 * k
	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.alignment = BoxContainer.ALIGNMENT_CENTER
	var ver := T.label("", roundi(15 * k), T.INK, T.body_font())
	var msg := T.label("", roundi(13 * k), T.INK_SOFT, T.body_font())
	# Both wrap, so the row never gets wider than a narrow screen.
	ver.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	msg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info.add_child(ver)
	info.add_child(msg)
	h.add_child(info)
	var btn := FrontEnd.Plaque.new("Check for updates", k, false)
	btn.small = true
	btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	h.add_child(btn)
	v.add_child(h)
	var refresh := func() -> void:
		ver.text = up.version_text()
		msg.text = up.message
		msg.visible = up.message != ""
		var text := "Check for updates"
		var st := up.state
		btn.disabled = st == Updater.State.CHECKING or st == Updater.State.DOWNLOADING
		if st == Updater.State.CHECKING:
			text = "Checking…"
		elif st == Updater.State.DOWNLOADING:
			text = "%d%%" % roundi(up.progress * 100.0)
		elif st == Updater.State.AVAILABLE:
			text = "Download"
		elif st == Updater.State.NEEDS_APP:
			text = "Get the new app"
		elif st == Updater.State.READY:
			text = "Close Verdant" if OS.has_feature("mobile") else "Restart"
		if btn.label != text:
			btn.label = text
			btn._size()
		btn.queue_redraw()
	btn.pressed.connect(func() -> void:
		if up.state == Updater.State.AVAILABLE:
			up.download()
		elif up.state == Updater.State.NEEDS_APP:
			up.open_app_page()
		elif up.state == Updater.State.READY:
			update_restart.emit()
		else:
			up.check())
	up.changed.connect(refresh)
	btn.tree_exiting.connect(func() -> void: up.changed.disconnect(refresh))
	refresh.call()


# --- Deck builder -------------------------------------------------------------

var _deck_edit: Array = []


func show_deck_builder(faction: int, keep: bool = false) -> void:
	if not keep:
		_deck_edit = GameConfig.deck_for(faction).duplicate()
	var pool: Array = Defs.FACTIONS[faction]["cards"]
	var tall := _safe.size.y > _safe.size.x
	var v := _open_dialog("Deck  %d/%d" % [_deck_edit.size(), Defs.DECK_SIZE],
		("%s: click cards to add or remove them. You ship from these %d cards during a match." if _desktop else "%s: tap cards to add or remove them. You ship from these %d cards during a match.") % [Defs.FACTIONS[faction]["name"], Defs.DECK_SIZE])
	var sc := ScrollContainer.new()
	var fit := _fit_columns(minf(_sheet_avail(true) - 12.0, 624.0 if tall else 960.0), 150.0, 6.0, 4 if tall else 6, 128.0)
	sc.custom_minimum_size = Vector2(fit.x * fit.y + (fit.x - 1) * 6 + 12, 640 if tall else 330)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var grid := GridContainer.new()
	grid.columns = int(fit.x)
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 6)
	sc.add_child(grid)
	for cid in pool:
		var id := int(cid)
		var card: Dictionary = Defs.CARDS[id]
		var on := _deck_edit.has(id)
		var b := Button.new()
		b.custom_minimum_size = Vector2(fit.y, 80)
		b.focus_mode = Control.FOCUS_NONE
		if on:
			b.add_theme_stylebox_override("normal", T.box(T.HOVER, T.BRASS, 2, 4, 4, 6))
			b.add_theme_stylebox_override("hover", T.box(T.HOVER, T.BRASS, 2, 4, 4, 6))
		else:
			b.modulate = Color(1, 1, 1, 0.62)
		b.pressed.connect(func() -> void:
			if _deck_edit.has(id):
				_deck_edit.erase(id)
			elif _deck_edit.size() < Defs.DECK_SIZE:
				_deck_edit.append(id)
			var sv := sc.scroll_vertical
			show_deck_builder(faction, true)
			_restore_scroll.call_deferred(sv))
		_block(b)
		var cv := VBoxContainer.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.offset_left = 4
		cv.offset_right = -4
		cv.offset_top = 4
		cv.add_theme_constant_override("separation", 1)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)
		var name_l := T.label("%s  %s" % [card["name"], ["", "I", "II", "III"][int(card["age"])]], 13, T.INK, T.bold_font())
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(name_l)
		var d := T.label(card["desc"], 11, T.INK_SOFT)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(d)
		grid.add_child(b)
	var h := _row(v)
	var bw := minf(150.0, floorf((_sheet_avail() - 28.0) / 3.0))
	h.add_child(text_button("Default", Vector2(bw, 58), func() -> void:
		_deck_edit = (Defs.FACTIONS[faction]["deck"] as Array).duplicate()
		show_deck_builder(faction, true)))
	var save := text_button("Save", Vector2(bw, 58), func() -> void:
		GameConfig.save_deck(faction, _deck_edit.duplicate())
		toast("Deck saved")
		show_start_menu(_menu_faction))
	save.disabled = _deck_edit.size() != Defs.DECK_SIZE
	h.add_child(save)
	h.add_child(text_button("Back", Vector2(bw, 58), func() -> void: show_start_menu(_menu_faction)))


func _restore_scroll(sv: int) -> void:
	if _dialog == null:
		return
	for sc in _dialog.find_children("*", "ScrollContainer", true, false):
		(sc as ScrollContainer).scroll_vertical = sv


func _card_art(card: Dictionary) -> Control:
	if card.has("units"):
		var tr := TextureRect.new()
		tr.texture = Portraits.get_tex("u%d" % int(card["units"][0][0]))
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.custom_minimum_size = Vector2(70, 70)
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		if tr.texture != null:
			return tr
	var icon := "upgrade"
	if card.has("res"):
		var res: Array = card["res"]
		icon = "food" if int(res[0]) > 0 else ("wood" if int(res[1]) > 0 else "gold")
	elif card.has("units"):
		icon = "army"
	var ic := Icons.IconRect.new(icon, 62)
	return ic


func show_cards(pl: SimWorld.Player) -> void:
	var v := _open_dialog("Capital Shipment", "Choose a card - it arrives at your Town Hall shortly.")
	var grid := GridContainer.new()
	var fit := _fit_columns(_sheet_avail(true), 150.0, 8.0, 4 if _safe.size.y > _safe.size.x else 6, 128.0)
	grid.columns = int(fit.x)
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	v.add_child(grid)
	for k in pl.deck.size():
		var card: Dictionary = Defs.CARDS[pl.deck[k]]
		var idx := k
		var age: int = card["age"]
		var b := Button.new()
		b.custom_minimum_size = Vector2(fit.y, 150)
		b.focus_mode = Control.FOCUS_NONE
		b.disabled = pl.used[k] == 1 or age > pl.age
		b.pressed.connect(func() -> void:
			close_dialog()
			card_chosen.emit(idx))
		_block(b)
		if not b.disabled:
			_dialog_keys.append(b)
		var cv := VBoxContainer.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.offset_left = 6
		cv.offset_right = -6
		cv.offset_top = 6
		cv.offset_bottom = -6
		cv.add_theme_constant_override("separation", 2)
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)
		var art := CenterContainer.new()
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.add_child(_card_art(card))
		cv.add_child(art)
		var name_l := T.label(card["name"], 14, T.INK, T.bold_font())
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(name_l)
		var d := T.label(card["desc"], 12, T.INK_SOFT)
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cv.add_child(d)
		if age > 1:
			var seal := T.label(["", "I", "II", "III"][age], 13, T.CREAM, T.title_font())
			seal.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			seal.custom_minimum_size = Vector2(30, 24)
			seal.add_theme_stylebox_override("normal", T.box(T.BRASS_DARK, T.WOOD_DARK, 2, 12, 0, 1))
			seal.position = Vector2(112, 6)
			b.add_child(seal)
		if pl.used[k] == 1:
			var stamp := T.outlined("SENT", 26, Color("d0402e"), T.title_font())
			stamp.rotation = -0.35
			stamp.position = Vector2(30, 55)
			b.add_child(stamp)
		grid.add_child(b)


func show_ministers(next_age: int, faction: int = 0) -> void:
	var cost: Array = Defs.AGE_COST[next_age]
	var leader: String = Defs.FACTIONS[faction]["leader"]
	var v := _open_dialog("Advance to the %s Age" % Defs.AGE_NAMES[next_age],
		"Cost: %s. Choose an %s - their reward arrives when the Age is reached." % [Defs.cost_text(cost), leader] if leader == "Ataman"
		else "Cost: %s. Choose a %s - their reward arrives when the Age is reached." % [Defs.cost_text(cost), leader])
	var opts: Array = Defs.leaders(faction)[next_age]
	# Side by side when they fit, otherwise in a grid of two.
	var fit := _fit_columns(_sheet_avail(), 210.0, 14.0, opts.size(), 170.0)
	var h: Container
	if int(fit.x) >= opts.size():
		h = _row(v)
	else:
		var g := GridContainer.new()
		g.columns = int(fit.x)
		g.add_theme_constant_override("h_separation", 14)
		g.add_theme_constant_override("v_separation", 14)
		g.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		v.add_child(g)
		h = g
	for k in opts.size():
		var m: Dictionary = opts[k]
		var idx := k
		var b := Button.new()
		b.custom_minimum_size = Vector2(fit.y, 170)
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func() -> void:
			close_dialog()
			minister_chosen.emit(idx))
		_block(b)
		_dialog_keys.append(b)
		if _desktop:
			b.tooltip_text = "Key %d" % (k + 1)
		var cv := VBoxContainer.new()
		cv.set_anchors_preset(Control.PRESET_FULL_RECT)
		cv.alignment = BoxContainer.ALIGNMENT_CENTER
		cv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		b.add_child(cv)
		var art := CenterContainer.new()
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.add_child(_card_art(m))
		cv.add_child(art)
		var n := T.label(m["name"], 18, T.INK, T.title_font())
		n.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(n)
		var d := T.label(m["desc"], 15, T.INK_SOFT, T.bold_font())
		d.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		cv.add_child(d)
		h.add_child(b)


## The end of a match: a ribbon and wax seal over the field, four stats and
## two clear choices. `stats` holds time, kills, gathered, losses and the
## enemy's name.
## The performance test's results, to read or copy; Done goes to the title.
func show_bench_results(text: String) -> void:
	var k := ui_k()
	var v := _open_dialog("Performance test", "Two full armies in the rain", false)
	_dialog_pauses = true
	var l := T.label(text, roundi(14 * k), T.INK, T.body_font())
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size.x = minf(280 * k, get_viewport().get_visible_rect().size.x - 60 * k)
	v.add_child(l)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", roundi(10 * k))
	var copy := FrontEnd.Plaque.new("Copy", k, false)
	copy.pressed.connect(func() -> void:
		DisplayServer.clipboard_set(text)
		toast("Copied"))
	row.add_child(copy)
	var done := FrontEnd.Plaque.new("Done", k, true)
	done.pressed.connect(func() -> void: quit_to_menu.emit(false))
	row.add_child(done)
	v.add_child(row)


func show_game_over(won: bool, stats: Dictionary) -> void:
	close_dialog()
	var k := ui_k()
	var dim := Control.new()
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	dim.draw.connect(func() -> void:
		var r := dim.get_rect()
		dim.draw_rect(r, Color(0.03, 0.02, 0.01, 0.62)))
	_root.add_child(dim)
	_dialog = dim
	var vp := get_viewport().get_visible_rect().size
	k = minf(k, (vp.y - 40.0) / 920.0)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dim.add_child(center)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", roundi(12 * k))
	center.add_child(col)
	var cw := minf(_safe.size.x - 24 * k, 340 * k)
	col.custom_minimum_size.x = cw
	var rb := FrontEnd.Ribbon.new(k, "Victory" if won else "Defeat", won)
	col.add_child(rb)
	var line := T.label(("The %s have fallen. The Expanse is yours." if won else "Your Town Hall has fallen to the %s.") % stats.get("enemy", "enemy"),
		roundi(15 * k), Color("2e2014"), T.body_font())
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lsb := T.box(Color(0.92, 0.85, 0.68, 0.94), Color(0, 0, 0, 0), 0, 4, 3, roundi(12 * k))
	lsb.set_corner_radius_all(T.R_SM)
	line.add_theme_stylebox_override("normal", lsb)
	col.add_child(line)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", roundi(8 * k))
	grid.add_theme_constant_override("v_separation", roundi(8 * k))
	col.add_child(grid)
	var items := [["idle", stats.get("time", "0:00"), "Time"], ["attack", str(stats.get("kills", 0)), "Enemies beaten"],
		["gold", _thousands(int(stats.get("gathered", 0))), "Gathered"], ["cancel", str(stats.get("losses", 0)), "Units lost"]]
	for it: Array in items:
		var p := PanelContainer.new()
		var psb := T.box(Color(0.08, 0.05, 0.035, 0.9), Color("5a4a30"), 1, 4, 0, roundi(10 * k))
		psb.set_corner_radius_all(T.R_SM)
		p.add_theme_stylebox_override("panel", psb)
		p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", roundi(8 * k))
		p.add_child(h)
		h.add_child(Icons.IconRect.new(it[0], 34 * k))
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tv.add_child(T.label(it[1], roundi(18 * k), T.INK, T.title_font()))
		tv.add_child(T.label(it[2], roundi(12.5 * k), T.INK_SOFT, T.body_font()))
		h.add_child(tv)
		grid.add_child(p)
	# You against the enemy.
	var tab: Dictionary = stats.get("table", {})
	if not tab.is_empty():
		var tp := PanelContainer.new()
		var tsb := T.box(Color(0.08, 0.05, 0.035, 0.9), Color("5a4a30"), 1, 4, 0, roundi(10 * k))
		tsb.set_corner_radius_all(T.R_SM)
		tp.add_theme_stylebox_override("panel", tsb)
		col.add_child(tp)
		var tg := GridContainer.new()
		tg.columns = 3
		tg.add_theme_constant_override("h_separation", roundi(14 * k))
		tg.add_theme_constant_override("v_separation", roundi(2 * k))
		tp.add_child(tg)
		for hd: String in ["", "You", stats.get("enemy", "Enemy")]:
			var hl := T.label(hd, roundi(12.5 * k), T.BRASS, T.bold_font())
			hl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			tg.add_child(hl)
		var labels: Array = tab["labels"]
		for i in labels.size():
			tg.add_child(T.label(str(labels[i]), roundi(12.5 * k), Color("cfc2a8"), T.body_font()))
			for side: String in ["you", "them"]:
				var vl := T.label(str((tab[side] as Array)[i]), roundi(12.5 * k), T.CREAM, T.bold_font())
				vl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
				vl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				tg.add_child(vl)
	var gap := Control.new()
	gap.custom_minimum_size.y = 6 * k
	col.add_child(gap)
	var again := FrontEnd.Plaque.new("Play again", k, true)
	again.pressed.connect(func() -> void:
		close_dialog()
		restart_pressed.emit())
	col.add_child(again)
	var same := FrontEnd.Plaque.new("Rematch on this map", k)
	same.small = true
	same.pressed.connect(func() -> void:
		close_dialog()
		rematch_pressed.emit())
	col.add_child(same)
	var menu := FrontEnd.Plaque.new("Main menu", k)
	menu.pressed.connect(func() -> void:
		close_dialog()
		quit_to_menu.emit(false))
	col.add_child(menu)
	var watch := TextLink.new(k, "Keep watching")
	watch.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	watch.pressed.connect(close_dialog)
	col.add_child(watch)
	# Drop in.
	col.modulate.a = 0.0
	center.position.y = -40 * k
	var tw := col.create_tween().set_parallel(true)
	tw.tween_property(col, "modulate:a", 1.0, 0.35)
	tw.tween_property(center, "position:y", 0.0, 0.45).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


static func _thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out


# --- Custom controls --------------------------------------------------------------

## Round Ship button with a Renown progress ring around a crate.
class ShipButton:
	extends Control
	signal pressed
	var frac := 0.0
	var is_ready := false
	var en_route := false

	func _init() -> void:
		custom_minimum_size = Vector2(84, 96)
		mouse_filter = Control.MOUSE_FILTER_STOP

	func update_state(pl: SimWorld.Player) -> void:
		var cost := pl.ship_cost()
		frac = clampf(float(pl.renown) / cost, 0.0, 1.0)
		en_route = pl.ship_card != SimWorld.NO_ID
		is_ready = frac >= 1.0 and not en_route
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(6, 4, 72, 72)
		var pulse := 0.5 + 0.5 * sin(Time.get_ticks_msec() / 160.0) if is_ready else 0.0
		if is_ready:
			draw_rect(r.grow(3.0 + pulse * 2.0), Color(0.85, 0.65, 0.3, 0.35))
		draw_rect(r, UITheme.WOOD if not en_route else UITheme.WOOD_DARK)
		draw_rect(r, UITheme.BRASS if is_ready else UITheme.LINE, false, 1.5)
		var bar := Rect2(r.position.x + 6, r.end.y - 10, (r.size.x - 12) * frac, 4)
		draw_rect(Rect2(r.position.x + 6, r.end.y - 10, r.size.x - 12, 4), UITheme.WOOD_DARK)
		draw_rect(bar, UITheme.BRASS if is_ready else UITheme.SKY)
		Icons.draw(self, "crate", Rect2(r.get_center() - Vector2(20, 24), Vector2(40, 40)), Color(1, 0.92, 0.75))
		var font := UITheme.title_font()
		var text := "En route" if en_route else ("SHIP!" if is_ready else "Ship")
		var tw := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		draw_string_outline(font, Vector2(42 - tw * 0.5, 94), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 5, UITheme.WOOD_DARK)
		draw_string(font, Vector2(42 - tw * 0.5, 94), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, UITheme.CREAM)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			pressed.emit()
			accept_event()


## A command-card tile: portrait or icon, name, and a row of costs.
class CommandTile:
	extends Button
	const TT := preload("res://ui/ui_theme.gd")
	var batch_btn: Button = null
	var _style := "ok"
	var _prog := -1.0 ## training / research progress of this tile's item, -1 if none
	var _busy := "" ## time left, drawn beside the progress bar
	var _busy_fs := 14
	var _badge_w := 0.0 ## room the queue-count badge takes at the top right

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		var k := clampf(size.y / 90.0, 0.8, 2.2)
		var rad := float(TT.R_SM)
		var down := get_draw_mode() == DRAW_PRESSED or get_draw_mode() == DRAW_HOVER_PRESSED
		var body := Rect2(Vector2(0, 2 * k if down else 0.0), Vector2(r.size.x, r.size.y - 2 * k))
		FrontEnd.fill(self, Rect2(Vector2(0, 2 * k), body.size), rad, Color("0e0806"))
		var hl := 1.08 if is_hovered() and not down else 1.0
		match _style:
			"age":
				FrontEnd.grad_rrect(self, body, rad, [[0.0, Color("f6dc94") * hl], [0.45, Color("d1a957") * hl], [1.0, Color("9a7430") * hl]])
				FrontEnd.outline(self, body, rad, Color("fff0c4"), 1.5 * k)
			"lock":
				FrontEnd.fill(self, body, rad, Color("1f1410"), Color("4a3c28"), 1.5 * k)
			"dim":
				FrontEnd.grad_rrect(self, body, rad, [[0.0, Color("3a221d") * hl], [1.0, Color("2a1612") * hl]])
				FrontEnd.outline(self, body, rad, Color("6b5536"), 1.5 * k)
			"on":
				FrontEnd.grad_rrect(self, body, rad, [[0.0, Color("5a2c24") * hl], [0.6, Color("3a1d19") * hl], [1.0, Color("2a1411") * hl]])
				FrontEnd.outline(self, body.grow(1.5 * k), rad + 1.5 * k, TT.BRASS, 1.5 * k)
				FrontEnd.outline(self, body, rad, Color("fff0c4"), 2.0 * k)
			_:
				FrontEnd.grad_rrect(self, body, rad, [[0.0, Color("5a2c24") * hl], [0.6, Color("3a1d19") * hl], [1.0, Color("2a1411") * hl]])
				FrontEnd.outline(self, body, rad, TT.BRASS, 1.5 * k)
		if _style != "lock" and _style != "age":
			draw_line(body.position + Vector2(rad, 1.5 * k), Vector2(body.end.x - rad, body.position.y + 1.5 * k), Color(1, 0.9, 0.7, 0.16), maxf(1.0, k * 0.75))
		if _prog >= 0.0:
			# In production: a blue bar along the bottom and a blue edge.
			var bh := 6.0 * k
			var tw := 0.0
			if _busy != "":
				tw = TT.bold_font().get_string_size(_busy, HORIZONTAL_ALIGNMENT_LEFT, -1, _busy_fs).x + 6 * k
			var br := Rect2(body.position + Vector2(8 * k, 6 * k), Vector2(body.size.x - 16 * k - tw - _badge_w, bh))
			if _busy != "":
				var f := TT.bold_font()
				var y := br.get_center().y + (f.get_ascent(_busy_fs) - f.get_descent(_busy_fs)) * 0.5
				draw_string_outline(f, Vector2(br.end.x + 6 * k, y), _busy, HORIZONTAL_ALIGNMENT_LEFT, -1, _busy_fs, 3, Color(0, 0, 0, 0.7))
				draw_string(f, Vector2(br.end.x + 6 * k, y), _busy, HORIZONTAL_ALIGNMENT_LEFT, -1, _busy_fs, Color("9fd0ea"))
			FrontEnd.fill(self, br, bh * 0.5, Color("120c08"))
			FrontEnd.fill(self, Rect2(br.position, Vector2(br.size.x * clampf(_prog, 0.0, 1.0), bh)), bh * 0.5, Color("6fa8c8"))
			FrontEnd.outline(self, body, rad, Color("6fa8c8"), 2.0 * k)

	func _init(c: Dictionary, tile: Vector2 = Vector2(98, 104)) -> void:
		custom_minimum_size = tile
		var big := tile.x > 110 and tile.y > 100
		var huge := tile.x > 150 and tile.y >= 116
		var compact := tile.y < 96
		focus_mode = Control.FOCUS_NONE
		disabled = not c.get("enabled", true)
		# Plaque look, drawn in _draw: ready (oxblood, brass edge), short of a
		# resource (dimmer), locked (dark), Age Up (polished brass), or on.
		var afford0: Array = c.get("afford", [true, true, true])
		var short := false
		var cost0: Array = c.get("cost", [])
		for r in mini(cost0.size(), 3):
			if int(cost0[r]) > 0 and not afford0[r]:
				short = true
		if c.get("aether", 0) > 0 and not c.get("aether_ok", true):
			short = true
		if c.get("lock", "") != "" or disabled:
			_style = "lock"
		elif c.get("action", "") == "age":
			_style = "age"
		elif c.get("toggled", false):
			_style = "on"
		elif short:
			_style = "dim"
		elif c.get("cancel", false):
			_style = "dim"
		for st in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT)
		v.offset_top = 4
		v.offset_bottom = -4
		# Batch strip down the right edge: "x5" trains a whole batch.
		var bn: int = c.get("batch", 0)
		if bn > 1 and not disabled:
			var sw := clampf(tile.x * 0.28, 26.0, 50.0)
			v.offset_right = -sw
			batch_btn = Button.new()
			batch_btn.focus_mode = Control.FOCUS_NONE
			batch_btn.text = "×%d" % bn
			batch_btn.add_theme_font_override("font", TT.title_font())
			batch_btn.add_theme_font_size_override("font_size", 20 if tile.x > 150 else 14)
			batch_btn.add_theme_color_override("font_color", TT.CREAM)
			batch_btn.add_theme_stylebox_override("normal", TT.box(TT.PARCH_DARK, TT.BRASS_DARK, 1, 2, 0, 0))
			batch_btn.add_theme_stylebox_override("hover", TT.box(TT.HOVER, TT.BRASS, 1, 2, 0, 0))
			batch_btn.add_theme_stylebox_override("pressed", TT.box(TT.BRASS_DARK, TT.BRASS, 1, 2, 0, 0))
			batch_btn.position = Vector2(tile.x - sw - 2, 2)
			batch_btn.size = Vector2(sw, tile.y - 4)
			batch_btn.tooltip_text = "Train a batch of %d (Shift + key)" % bn
			add_child(batch_btn)
		v.add_theme_constant_override("separation", 0)
		v.alignment = BoxContainer.ALIGNMENT_CENTER
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(v)
		var art := CenterContainer.new()
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		art.custom_minimum_size = Vector2(0, 66 if huge else (60 if big else (38 if compact else 52)))
		v.add_child(art)
		var tex: Texture2D = Portraits.get_tex(c.get("portrait", ""))
		if tex != null:
			var tr := TextureRect.new()
			tr.texture = tex
			tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			tr.custom_minimum_size = Vector2(76, 66) if huge else (Vector2(66, 60) if big else (Vector2(44, 38) if compact else Vector2(56, 52)))
			tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if disabled or c.get("lock", "") != "":
				tr.modulate = Color(0.45, 0.42, 0.4, 0.55)
			art.add_child(tr)
		else:
			art.add_child(Icons.IconRect.new(c.get("icon", "flag"), 52 if huge else (30 if compact else 40)))
		var fs := 18 if huge else (15 if big else (12 if compact else 13))
		var cs := 19 if huge else (15 if big else 12)
		var ci := 24.0 if huge else (18.0 if big else 14.0)
		var ink := Color("2a1a0c") if _style == "age" else (Color("a89c86") if _style == "lock" else TT.INK)
		var short_col := Color("8e2318") if _style == "age" else Color("ff9d8c")
		var name_l := TT.label(c.get("label", ""), fs, ink, TT.title_font())
		name_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_l.clip_text = true
		name_l.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		# Long names shrink a little before they trim.
		var fsz := name_l.get_theme_font_size("font_size")
		var room := tile.x - 10.0
		while fsz > 11 and TT.title_font().get_string_size(name_l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x > room:
			fsz -= 1
		name_l.add_theme_font_size_override("font_size", fsz)
		name_l.custom_minimum_size = Vector2(tile.x - 8, 0)
		v.add_child(name_l)
		var cost: Array = c.get("cost", [])
		var lock: String = c.get("lock", "")
		_prog = float(c.get("prog", -1.0))
		var busy: String = c.get("busy", "")
		if busy != "" and c.get("action", "") == "research":
			cost = []
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", 2)
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(row)
		if lock != "":
			var li := Icons.IconRect.new("lock", ci)
			row.add_child(li)
			row.add_child(TT.label(lock, cs, Color("a89c86"), TT.bold_font()))
		elif not cost.is_empty():
			var icons := ["food", "wood", "gold"]
			var afford: Array = c.get("afford", [true, true, true])
			for r in 3:
				if int(cost[r]) <= 0:
					continue
				row.add_child(Icons.IconRect.new(icons[r], ci))
				row.add_child(TT.label(str(cost[r]), cs, ink if afford[r] else short_col, TT.bold_font()))
			if int(c.get("aether", 0)) > 0:
				row.add_child(Icons.IconRect.new("aether", ci))
				row.add_child(TT.label(str(c["aether"]), cs, ink if c.get("aether_ok", true) else short_col, TT.bold_font()))
		elif c.get("sub", "") != "":
			row.add_child(TT.label(c["sub"], cs, TT.INK_SOFT))
		if busy != "" and c.get("action", "") == "train":
			# Drawn beside the progress bar (see _draw): no extra line.
			_busy = busy.trim_prefix("Training ")
			_busy_fs = cs - 2
			busy = ""
		if busy != "":
			var bl2 := TT.label(busy, cs - 1, Color("9fd0ea"), TT.bold_font())
			bl2.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl2.mouse_filter = Control.MOUSE_FILTER_IGNORE
			if cost.is_empty() and lock == "":
				for ch in row.get_children():
					ch.queue_free()
				row.add_child(bl2)
			else:
				v.add_child(bl2)
		var badge: int = c.get("badge", 0)
		if badge > 0:
			_badge_w = 22.0
			var bl := TT.label(str(badge), 13, TT.CREAM, TT.bold_font())
			bl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			bl.custom_minimum_size = Vector2(24, 24)
			bl.position = Vector2(tile.x - 24 - (batch_btn.size.x if batch_btn != null else 0.0), -2)
			bl.add_theme_stylebox_override("normal", TT.box(TT.BRASS_DARK, TT.WOOD_DARK, 2, 12, 0, 0))
			add_child(bl)
		if c.has("key"):
			var kl := TT.label(c["key"], 11, TT.WOOD_DARK, TT.bold_font())
			kl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			kl.custom_minimum_size = Vector2(18, 18)
			kl.position = Vector2(3, 3)
			kl.add_theme_stylebox_override("normal", TT.box(TT.BRASS, TT.BRASS_DARK, 1, 2, 0, 0))
			kl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(kl)
		if c.get("repeat", false):
			var rl := TT.outlined("↻", 18, TT.BRASS, TT.bold_font())
			rl.position = Vector2(4, 0)
			add_child(rl)
		if c.get("cancel", false):
			var x := Icons.IconRect.new("cancel", 22)
			x.position = Vector2(tile.x - 24, 2)
			x.mouse_filter = Control.MOUSE_FILTER_IGNORE
			add_child(x)
			modulate = Color(1.0, 0.92, 0.88)


## Debug overlay (Settings > Touch size check): outlines every visible button
## with its smaller side in millimetres. Green is 9 mm or more, amber 7-9 mm,
## red under 7 mm.
class SizeCheck:
	extends Control
	const TT := preload("res://ui/ui_theme.gd")

	func _init() -> void:
		set_anchors_preset(Control.PRESET_FULL_RECT)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _process(_d: float) -> void:
		if visible:
			queue_redraw()

	static func mm_per_unit(vp: Viewport) -> float:
		var px := float(DisplayServer.window_get_size().x) / maxf(vp.get_visible_rect().size.x, 1.0)
		return px / maxf(float(DisplayServer.screen_get_dpi()), 1.0) * 25.4

	func _draw() -> void:
		var k := mm_per_unit(get_viewport())
		var f := TT.bold_font()
		_walk(get_parent(), k, f)
		var msg := "1 UI unit = %.3f mm  (%d dpi)" % [k, DisplayServer.screen_get_dpi()]
		draw_rect(Rect2(8, size.y * 0.5 - 22, 330, 30), Color(0, 0, 0, 0.6))
		draw_string(f, Vector2(14, size.y * 0.5), msg, HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color.WHITE)

	func _walk(n: Node, k: float, f: Font) -> void:
		for c in n.get_children():
			if c == self or not (c is Control) or not (c as Control).is_visible_in_tree():
				continue
			if c is BaseButton:
				var r: Rect2 = (c as Control).get_global_rect()
				var mm := minf(r.size.x, r.size.y) * k
				var col := Color(0.3, 1, 0.4) if mm >= 9.0 else (Color(1, 0.75, 0.2) if mm >= 7.0 else Color(1, 0.3, 0.3))
				draw_rect(r, col, false, 2.0)
				draw_rect(Rect2(r.position, Vector2(40, 18)), Color(0, 0, 0, 0.65))
				draw_string(f, r.position + Vector2(3, 14), "%.1f" % mm, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, col)
			_walk(c, k, f)
