class_name UITheme
extends RefCounted
## The "chunky storybook" UI look: parchment and wood panels with brass
## accents, rounded Fredoka text and Cinzel Decorative titles.

const PARCH := Color("f3e2bb")
const PARCH_DARK := Color("e0c793")
const PARCH_SHADE := Color("cdb07a")
const INK := Color("3b2a14")
const INK_SOFT := Color("6b5333")
const WOOD := Color("6b4528")
const WOOD_DARK := Color("43291a")
const WOOD_LIGHT := Color("8a5c36")
const BRASS := Color("d9a441")
const BRASS_DARK := Color("9c6f22")
const RED := Color("c0392b")
const GREEN := Color("5fae3e")
const SKY := Color("6fb7e8")
const CREAM := Color("fff3d6")

static var _body: FontFile
static var _bold: FontFile
static var _title: FontFile
static var _theme: Theme


static func body_font() -> Font:
	if _body == null:
		_body = load("res://ui/fonts/fredoka-latin-500-normal.woff")
	return _body


static func bold_font() -> Font:
	if _bold == null:
		_bold = load("res://ui/fonts/fredoka-latin-600-normal.woff")
	return _bold


static func title_font() -> Font:
	if _title == null:
		_title = load("res://ui/fonts/cinzel-decorative-latin-700-normal.woff")
	return _title


static func box(bg: Color, border: Color, bw: int, radius: int, shadow: int = 0, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(radius)
	sb.corner_detail = 6
	sb.anti_aliasing = true
	if shadow > 0:
		sb.shadow_color = Color(0, 0, 0, 0.35)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.5)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.75
	sb.content_margin_bottom = pad * 0.75
	return sb


static func parchment_panel(radius: int = 14, pad: int = 10) -> StyleBoxFlat:
	return box(PARCH, WOOD, 4, radius, 8, pad)


static func wood_panel(radius: int = 14, pad: int = 8) -> StyleBoxFlat:
	var sb := box(WOOD, WOOD_DARK, 3, radius, 8, pad)
	return sb


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 18
	# Parchment buttons with wooden rims.
	t.set_stylebox("normal", "Button", box(PARCH, WOOD, 3, 12, 4, 6))
	t.set_stylebox("hover", "Button", box(CREAM, WOOD, 3, 12, 4, 6))
	t.set_stylebox("pressed", "Button", box(PARCH_DARK, BRASS_DARK, 3, 12, 1, 6))
	t.set_stylebox("hover_pressed", "Button", box(PARCH_DARK, BRASS_DARK, 3, 12, 1, 6))
	t.set_stylebox("disabled", "Button", box(Color("cbbf9f"), Color("8a7a62"), 3, 12, 0, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("7d6e55"))
	t.set_font("font", "Button", bold_font())
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", parchment_panel())
	t.set_stylebox("panel", "Panel", parchment_panel())
	t.set_stylebox("background", "ProgressBar", box(Color("2a1d12"), WOOD_DARK, 2, 6, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(GREEN, Color(0, 0, 0, 0), 0, 6, 0, 0))
	_theme = t
	return t


static func label(text: String, size: int, color: Color = INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if font != null:
		l.add_theme_font_override("font", font)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func outlined(text: String, size: int, color: Color = CREAM, font: Font = null) -> Label:
	var l := label(text, size, color, font)
	l.add_theme_color_override("font_outline_color", WOOD_DARK)
	l.add_theme_constant_override("outline_size", maxi(4, size / 4))
	return l
