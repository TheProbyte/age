class_name CameraRig
extends Node3D
## Orthographic RTS camera. The rig sits on the ground at the focus point and
## the camera orbits it at a fixed pitch. Rotation snaps in 90° steps and
## zooming changes the orthographic size.

const PITCH_DEG := 52.0
const DISTANCE := 120.0
const ZOOM_MIN := 6.0
const ZOOM_MAX := 60.0

var cam: Camera3D
var zoom := 18.0
var bounds := Rect2(0, 0, 160, 160)
var _yaw := deg_to_rad(45.0)
var _target_yaw := deg_to_rad(45.0)


func _ready() -> void:
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = zoom
	cam.near = 1.0
	cam.far = 400.0
	add_child(cam)
	_apply()


func _process(delta: float) -> void:
	if absf(_yaw - _target_yaw) > 0.0005:
		_yaw = lerpf(_yaw, _target_yaw, 1.0 - exp(-delta * 12.0))
		_apply()


func _apply() -> void:
	rotation = Vector3(0, _yaw, 0)
	var p := deg_to_rad(PITCH_DEG)
	var offset := Vector3(0, sin(p), cos(p)) * DISTANCE
	cam.transform = Transform3D(Basis(), offset).looking_at(Vector3.ZERO, Vector3.UP)
	cam.size = zoom
	_update_offset()


## The point on the terrain under a screen position (follows the hills).
func ground_point(screen: Vector2) -> Vector3:
	return Ground.ray(cam.project_ray_origin(screen), cam.project_ray_normal(screen))


## The point on the flat y = 0 plane under a screen position. Panning and
## zooming use this so dragging stays smooth over cliffs and hills.
func flat_point(screen: Vector2) -> Vector3:
	var o := cam.project_ray_origin(screen)
	var d := cam.project_ray_normal(screen)
	if absf(d.y) < 0.0001:
		return Vector3(o.x, 0, o.z)
	var t := -o.y / d.y
	return o + d * t


## Moves the camera so the ground under `from` ends up under `to`
## ("grab the map" panning).
func pan_screen(from: Vector2, to: Vector2) -> void:
	var delta := flat_point(from) - flat_point(to)
	position += Vector3(delta.x, 0, delta.z)
	_clamp()


func pan_world(v: Vector3) -> void:
	position += Vector3(v.x, 0, v.z)
	_clamp()


## Zooms by a factor while keeping the ground under `focus` fixed.
func zoom_by(factor: float, focus: Vector2) -> void:
	var before := flat_point(focus)
	zoom = clampf(zoom * factor, ZOOM_MIN, ZOOM_MAX)
	cam.size = zoom
	_update_offset()
	var after := flat_point(focus)
	position += Vector3(before.x - after.x, 0, before.z - after.z)
	_clamp()


var portrait := false
## Fraction of the screen covered by UI at the bottom; the view centers above it.
var bottom_cover := 0.0


## In portrait the zoom value describes the visible width (the short side).
func set_portrait(on: bool) -> void:
	if on != portrait:
		zoom = clampf(zoom * (0.8 if on else 1.25), ZOOM_MIN, ZOOM_MAX)
	portrait = on
	cam.keep_aspect = Camera3D.KEEP_WIDTH if on else Camera3D.KEEP_HEIGHT
	_apply()


## Shifts the camera so the focus point sits in the middle of the visible
## area above the bottom UI.
func _update_offset() -> void:
	if cam == null:
		return
	var vp := get_viewport().get_visible_rect().size
	var world_h := zoom * (vp.y / maxf(vp.x, 1.0) if portrait else 1.0)
	cam.v_offset = -bottom_cover * 0.5 * world_h


func set_zoom(z: float) -> void:
	zoom = clampf(z, ZOOM_MIN, ZOOM_MAX)
	cam.size = zoom
	_update_offset()


func rotate_step(dir: int) -> void:
	_target_yaw += dir * PI * 0.5


func focus_on(p: Vector3) -> void:
	# The rig looks at the y = 0 plane: slide a raised point down the view
	# direction so things on hills still land in the middle of the screen.
	if cam != null and cam.is_inside_tree() and absf(p.y) > 0.01:
		var f := -cam.global_transform.basis.z
		if f.y < -0.05:
			p += f * (p.y / -f.y)
	position = Vector3(p.x, 0, p.z)
	_clamp()


## Converts a screen-space direction to a ground direction, for keyboard panning.
func screen_dir_to_world(v: Vector2) -> Vector3:
	var right := Vector3(cos(_yaw), 0, -sin(_yaw))
	var down := Vector3(sin(_yaw), 0, cos(_yaw))
	return right * v.x + down * v.y


## Keeps the view over the map: the wider the view, the further the focus
## stays from the edge, so zoomed out it doesn't show much beyond the map.
func _clamp() -> void:
	var m := minf(zoom * 0.45, minf(bounds.size.x, bounds.size.y) * 0.4)
	position.x = clampf(position.x, bounds.position.x + m, bounds.end.x - m)
	position.z = clampf(position.z, bounds.position.y + m, bounds.end.y - m)
