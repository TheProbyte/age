class_name IntentBadge
extends Control
## A small floating label ("⛏ Mine gold") pinned above the target of the
## command just given, so it is obvious what the units are going to do.
## main.gd moves it every frame to the projected world point.

const LIFE := 1.5
const T := preload("res://ui/ui_theme.gd")

var verb := ""
var icon := ""
var tint := Color.WHITE
var _t := LIFE


func _init() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	visible = false


func show_intent(text: String, icon_name: String, col: Color) -> void:
	verb = text
	icon = icon_name
	tint = col
	_t = 0.0
	visible = true
	var f := T.bold_font()
	var w := f.get_string_size(verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	size = Vector2(w + 74, 50)
	queue_redraw()


## Anchors the badge's bottom tip to a screen point (already in UI units).
func place(screen: Vector2) -> void:
	var rise := 14.0 * minf(_t / 0.25, 1.0)
	position = screen - Vector2(size.x * 0.5, size.y + 22 + rise)


func _process(delta: float) -> void:
	if not visible:
		return
	_t += delta
	if _t >= LIFE:
		visible = false
		return
	# Pop in, hold, fade out.
	var a := minf(_t / 0.12, 1.0) * clampf((LIFE - _t) / 0.4, 0.0, 1.0)
	modulate.a = a
	var pop := 1.0 + 0.18 * maxf(0.0, 1.0 - _t / 0.18)
	pivot_offset = Vector2(size.x * 0.5, size.y)
	scale = Vector2.ONE * pop


func _draw() -> void:
	var r := Rect2(Vector2.ZERO, size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = T.PARCH
	sb.border_color = tint
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(4)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 4
	draw_style_box(sb, r)
	# Pointer down to the target.
	var c := Vector2(size.x * 0.5, size.y)
	draw_colored_polygon(PackedVector2Array([c + Vector2(-9, -1), c + Vector2(9, -1), c + Vector2(0, 12)]), tint)
	Icons.draw(self, icon, Rect2(8, 7, 36, 36))
	draw_string(T.bold_font(), Vector2(54, 34), verb, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, T.INK)
