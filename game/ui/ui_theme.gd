class_name UITheme
extends RefCounted
## "Iron & Oxblood": dark iron frames, oxblood leather cards, gold hairlines,
## Cinzel titles and Spectral text. Square corners and thin borders.
## (Names are historical: PARCH is the card color, WOOD the frame color.)

const PARCH := Color("3a1d19") ## oxblood card / button
const PARCH_DARK := Color("2a1411") ## pressed card
const PARCH_SHADE := Color("5a2e27") ## handles, slider tracks
const INK := Color("efe6d2") ## text on cards
const INK_SOFT := Color("bfb29a")
const WOOD := Color("2a1a12") ## walnut panel
const WOOD_DARK := Color("140d09")
const WOOD_LIGHT := Color("3f2a1d")
const BRASS := Color("c8a050")
const BRASS_DARK := Color("8a6a2e")
const RED := Color("e07a6a")
const GREEN := Color("6f9a4a")
const SKY := Color("6fa8c8")
const CREAM := Color("efe6d2")
const HOVER := Color("4a2621") ## hovered / highlighted card
const FRAME := Color("241311") ## inset portrait frames
const LINE := Color("6b5536") ## dark brass hairline
const MAX_RADIUS := 12
## One corner rule for the whole game: R_SM for anything you tap or read at a
## glance (buttons, tiles, chips, pills, badges), R_LG for the containers that
## hold them (tray, sheets, cards, pop-overs). No circles or pills.
const R_SM := 12
const R_LG := 20
const MAX_BORDER := 2

static var _body: FontFile
static var _bold: FontFile
static var _title: FontFile
static var _theme: Theme


static func body_font() -> Font:
	if _body == null:
		_body = load("res://ui/fonts/spectral-latin-400-normal.woff")
	return _body


static func bold_font() -> Font:
	if _bold == null:
		_bold = load("res://ui/fonts/spectral-latin-600-normal.woff")
	return _bold


static func title_font() -> Font:
	if _title == null:
		_title = load("res://ui/fonts/cinzel-latin-700-normal.woff")
	return _title


static func box(bg: Color, border: Color, bw: int, radius: int, shadow: int = 0, pad: int = 8) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(mini(bw, MAX_BORDER))
	sb.set_corner_radius_all(0 if radius <= 0 else (R_LG if radius >= 18 else R_SM))
	sb.corner_detail = 6
	sb.anti_aliasing = true
	if shadow > 0:
		sb.shadow_color = Color(0, 0, 0, 0.4)
		shadow = mini(shadow, 4)
		sb.shadow_size = shadow
		sb.shadow_offset = Vector2(0, shadow * 0.5)
	sb.content_margin_left = pad
	sb.content_margin_right = pad
	sb.content_margin_top = pad * 0.75
	sb.content_margin_bottom = pad * 0.75
	return sb


static func parchment_panel(radius: int = 14, pad: int = 10) -> StyleBoxFlat:
	return box(PARCH, BRASS_DARK, 1, radius, 6, pad)


static func wood_panel(radius: int = 14, pad: int = 8) -> StyleBoxFlat:
	var sb := box(WOOD, LINE, 1, radius, 6, pad)
	return sb


static func theme() -> Theme:
	if _theme != null:
		return _theme
	var t := Theme.new()
	t.default_font = body_font()
	t.default_font_size = 18
	# Parchment buttons with wooden rims.
	t.set_stylebox("normal", "Button", box(PARCH, BRASS_DARK, 1, 4, 3, 6))
	t.set_stylebox("hover", "Button", box(HOVER, BRASS, 1, 4, 3, 6))
	t.set_stylebox("pressed", "Button", box(PARCH_DARK, BRASS, 1, 4, 1, 6))
	t.set_stylebox("hover_pressed", "Button", box(PARCH_DARK, BRASS, 1, 4, 1, 6))
	t.set_stylebox("disabled", "Button", box(Color("1f1410"), Color("4a3c28"), 1, 4, 0, 6))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_color("font_color", "Button", INK)
	t.set_color("font_hover_color", "Button", INK)
	t.set_color("font_pressed_color", "Button", INK)
	t.set_color("font_hover_pressed_color", "Button", INK)
	t.set_color("font_disabled_color", "Button", Color("8a8070"))
	t.set_font("font", "Button", bold_font())
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", parchment_panel())
	t.set_stylebox("panel", "Panel", parchment_panel())
	t.set_stylebox("background", "ProgressBar", box(Color("2a1d12"), WOOD_DARK, 2, 6, 0, 0))
	t.set_stylebox("fill", "ProgressBar", box(GREEN, Color(0, 0, 0, 0), 0, 6, 0, 0))
	_theme = t
	return t


## Extra points for all text on touch screens (set by the HUD at start).
static var text_boost := 0


static func label(text: String, size: int, color: Color = INK, font: Font = null) -> Label:
	var l := Label.new()
	l.text = text
	# Spectral runs small and thin; keep body text readable on phones.
	if font != _title:
		size = maxi(size + 1 + text_boost, 13 + text_boost)
	else:
		size += text_boost / 2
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
