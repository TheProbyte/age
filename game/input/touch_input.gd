class_name TouchInput
extends Node
## Turns raw touch and mouse input into RTS gestures.
##
## Touch:
##   tap                   select a unit, or order the selection to move there
##   double-tap            select all your units of that type on screen
##   one-finger drag       pan (in Box mode: box-select)
##   hold 0.35s, then drag box-select
##   long-press (0.55s)    info / attack-move (see main.gd)
##   drag while placing    moves the building ghost
##   two-finger pinch/drag zoom + pan
##   two-finger twist      snap-rotate the camera 90°
## Mouse and keyboard (PC):
##   left click / drag     select / box-select
##   Shift / Ctrl + click  add to selection / all of a type (main.gd)
##   right click           move / gather / attack (Ctrl: attack-move, Shift: waypoint)
##   wheel, middle drag    zoom, pan
##   screen edges          pan
##   arrows, PgUp / PgDn   pan, rotate (letters are command hotkeys)
##   more hotkeys in main.gd (_unhandled_input)

signal tapped(pos: Vector2, from_mouse: bool)
signal double_tapped(pos: Vector2)
signal command(pos: Vector2)
signal box_changed(rect: Rect2, active: bool)
signal box_finished(rect: Rect2)
signal hovered(pos: Vector2)
signal long_pressed(pos: Vector2)
signal place_drag(pos: Vector2)

const TAP_MAX_TIME := 0.35
const DOUBLE_TAP_TIME := 0.32
const TWIST_SNAP := deg_to_rad(38.0)
const HOLD_BOX := 0.35
const LONG_PRESS := 0.55

var rig: CameraRig
var hud: Hud
var box_mode := false
var placing := false

var _touches: Dictionary = {} ## index -> {start, pos, time, moved}
var _drag_px := 14.0
var _box_active := false
var _last_tap_time := -10.0
var _last_tap_pos := Vector2.ZERO
var _pinch_dist := 0.0
var _pinch_mid := Vector2.ZERO
var _pinch_angle := 0.0
var _twist := 0.0
var _mouse_left := false
var _mouse_start := Vector2.ZERO
var _mouse_dragging := false
var _mouse_mid := false
var _mouse_time := 0.0
var _mouse_long := false
## Desktop builds only: touchscreens never get edge scrolling.
var _edge_scroll := OS.has_feature("pc") and not DisplayServer.is_touchscreen_available() \
	and DisplayServer.get_name() != "headless"


func _ready() -> void:
	var dpi := DisplayServer.screen_get_dpi()
	_drag_px = maxf(10.0, 14.0 * dpi / 160.0) if dpi > 0 else 14.0


func _now() -> float:
	return Time.get_ticks_msec() / 1000.0


func _process(delta: float) -> void:
	# Long-press: one finger held still.
	if _touches.size() == 1:
		for k in _touches:
			var t: Dictionary = _touches[k]
			if not t["moved"] and not t.get("long", false) and _now() - float(t["time"]) >= LONG_PRESS:
				t["long"] = true
				t["moved"] = true
				long_pressed.emit(t["pos"])
	# A held mouse button is just a slow click on PC (no surprise attack-move);
	# the hold still works where the touch layout is forced onto a mouse.
	if _mouse_left and not _mouse_dragging and not _mouse_long and _now() - _mouse_time >= LONG_PRESS \
			and not (hud != null and hud.is_desktop()):
		_mouse_long = true
		long_pressed.emit(_mouse_start)
	# Nothing moves the camera behind a menu or dialog.
	if hud != null and hud.dialog_open():
		return
	var v := Vector2.ZERO
	# Arrow keys pan (letters are command hotkeys).
	if Input.is_key_pressed(KEY_LEFT):
		v.x -= 1
	if Input.is_key_pressed(KEY_RIGHT):
		v.x += 1
	if Input.is_key_pressed(KEY_UP):
		v.y -= 1
	if Input.is_key_pressed(KEY_DOWN):
		v.y += 1
	# Edge scrolling with the mouse on PC (only while the window has focus).
	if _edge_scroll and DisplayServer.window_is_focused() and not _mouse_mid:
		var vp := get_viewport()
		var mp := vp.get_mouse_position()
		var sz := vp.get_visible_rect().size
		var m := 6.0
		if mp.x >= 0 and mp.y >= 0 and mp.x <= sz.x and mp.y <= sz.y:
			if mp.x < m:
				v.x -= 1
			elif mp.x > sz.x - m:
				v.x += 1
			if mp.y < m:
				v.y -= 1
			elif mp.y > sz.y - m:
				v.y += 1
	if v != Vector2.ZERO:
		rig.pan_world(rig.screen_dir_to_world(v.normalized()) * rig.zoom * delta * GameConfig.pan_speed)


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_on_touch(event)
	elif event is InputEventScreenDrag:
		_on_drag(event)
	elif event is InputEventMouse:
		# Skip mouse events that Godot generates from touches.
		if event.device == InputEvent.DEVICE_ID_EMULATION:
			return
		if event is InputEventMouseButton:
			_on_mouse_button(event)
		elif event is InputEventMouseMotion:
			_on_mouse_motion(event)
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_PAGEUP or event.keycode == KEY_BRACKETLEFT:
			rig.rotate_step(-1)
		elif event.keycode == KEY_PAGEDOWN or event.keycode == KEY_BRACKETRIGHT:
			rig.rotate_step(1)


# --- Touch --------------------------------------------------------------------

func _on_touch(e: InputEventScreenTouch) -> void:
	if e.pressed:
		if hud.is_over_ui(e.position):
			return
		_touches[e.index] = {"start": e.position, "pos": e.position, "time": _now(), "moved": false}
		if _touches.size() == 2:
			_begin_pinch()
			_cancel_box()
		return

	if not _touches.has(e.index):
		return
	var t: Dictionary = _touches[e.index]
	var count := _touches.size()
	_touches.erase(e.index)
	if count == 1:
		if _box_active:
			_box_active = false
			box_finished.emit(_rect(t["start"], e.position))
			box_changed.emit(Rect2(), false)
		elif not t["moved"] and _now() - float(t["time"]) < TAP_MAX_TIME:
			_emit_tap(e.position, false)
	elif _touches.size() == 1:
		# Going from pinch back to one finger: don't let that finger tap or jump.
		for k in _touches:
			var rest: Dictionary = _touches[k]
			rest["moved"] = true
			rest["start"] = rest["pos"]


func _on_drag(e: InputEventScreenDrag) -> void:
	if not _touches.has(e.index):
		return
	var t: Dictionary = _touches[e.index]
	var prev: Vector2 = t["pos"]
	t["pos"] = e.position
	if _touches.size() == 1:
		if t.get("long", false):
			return
		if not t["moved"] and (e.position - (t["start"] as Vector2)).length() > _drag_px:
			t["moved"] = true
			# Box-select with the Box toggle, or by holding still briefly first.
			if not placing and (box_mode or _now() - float(t["time"]) >= HOLD_BOX):
				_box_active = true
		if t["moved"]:
			if placing:
				place_drag.emit(e.position)
			elif _box_active:
				box_changed.emit(_rect(t["start"], e.position), true)
			else:
				rig.pan_screen(prev, e.position)
	elif _touches.size() >= 2:
		t["moved"] = true
		_update_pinch()


func _two() -> Array:
	var keys := _touches.keys()
	keys.sort()
	return [(_touches[keys[0]] as Dictionary)["pos"], (_touches[keys[1]] as Dictionary)["pos"]]


func _begin_pinch() -> void:
	var p := _two()
	var a: Vector2 = p[0]
	var b: Vector2 = p[1]
	_pinch_dist = maxf(1.0, a.distance_to(b))
	_pinch_mid = (a + b) * 0.5
	_pinch_angle = (b - a).angle()
	_twist = 0.0
	for k in _touches:
		(_touches[k] as Dictionary)["moved"] = true


func _update_pinch() -> void:
	var p := _two()
	var a: Vector2 = p[0]
	var b: Vector2 = p[1]
	var dist := maxf(1.0, a.distance_to(b))
	var mid := (a + b) * 0.5
	var angle := (b - a).angle()
	rig.zoom_by(_pinch_dist / dist, mid)
	rig.pan_screen(_pinch_mid, mid)
	_twist += wrapf(angle - _pinch_angle, -PI, PI)
	if absf(_twist) > TWIST_SNAP:
		rig.rotate_step(-1 if _twist > 0.0 else 1)
		_twist = 0.0
	_pinch_dist = dist
	_pinch_mid = mid
	_pinch_angle = angle


# --- Mouse --------------------------------------------------------------------

func _on_mouse_button(e: InputEventMouseButton) -> void:
	if e.pressed and hud.is_over_ui(e.position):
		return
	match e.button_index:
		MOUSE_BUTTON_LEFT:
			if e.pressed:
				_mouse_left = true
				_mouse_dragging = false
				_mouse_long = false
				_mouse_time = _now()
				_mouse_start = e.position
				if e.double_click:
					double_tapped.emit(e.position)
					_mouse_left = false
			elif _mouse_left:
				_mouse_left = false
				if _mouse_long:
					pass
				elif _mouse_dragging:
					box_finished.emit(_rect(_mouse_start, e.position))
					box_changed.emit(Rect2(), false)
				else:
					tapped.emit(e.position, true)
		MOUSE_BUTTON_RIGHT:
			if e.pressed:
				command.emit(e.position)
		MOUSE_BUTTON_MIDDLE:
			_mouse_mid = e.pressed
		MOUSE_BUTTON_WHEEL_UP:
			if e.pressed:
				rig.zoom_by(0.9, e.position)
		MOUSE_BUTTON_WHEEL_DOWN:
			if e.pressed:
				rig.zoom_by(1.1, e.position)


func _on_mouse_motion(e: InputEventMouseMotion) -> void:
	hovered.emit(e.position)
	if _mouse_mid:
		rig.pan_screen(e.position - e.relative, e.position)
	elif _mouse_left and not _mouse_long:
		if not _mouse_dragging and (e.position - _mouse_start).length() > 6.0:
			_mouse_dragging = true
		if _mouse_dragging:
			box_changed.emit(_rect(_mouse_start, e.position), true)


# --- Helpers ------------------------------------------------------------------

func _emit_tap(pos: Vector2, from_mouse: bool) -> void:
	var now := _now()
	if now - _last_tap_time < DOUBLE_TAP_TIME and pos.distance_to(_last_tap_pos) < _drag_px * 3.0:
		double_tapped.emit(pos)
		_last_tap_time = -10.0
		return
	_last_tap_time = now
	_last_tap_pos = pos
	tapped.emit(pos, from_mouse)


func _cancel_box() -> void:
	if _box_active:
		_box_active = false
		box_changed.emit(Rect2(), false)


func _rect(a: Vector2, b: Vector2) -> Rect2:
	return Rect2(a, Vector2.ZERO).expand(b)
