class_name ArtStyle
extends RefCounted
## Visual style presets: lighting, color grading, ground palette, team colors
## and unit proportions. The sim is unaffected; this is purely how the world
## looks. Chosen in Settings (applies when a match starts).

const PRESETS := {
	"toybox": {
		"name": "Toybox", "desc": "Bright, saturated and chunky - the original look.",
		"sky": "9fc6d9", "sun_rot": Vector3(-55, -30, 0), "sun": "fff1d6", "sun_energy": 1.15,
		"ambient": "c9d6e8", "ambient_energy": 0.55, "shadow": 0.55,
		"sat": 1.0, "contrast": 1.0, "bright": 1.0,
		"teams": ["3d6fd1", "d14a3d", "3dae5a", "d1a53d"],
		"head": 0.17, "stretch": 1.0, "ink": 0.0, "tint": "ffffff", "pal_sat": 1.0, "clouds": 1.0,
	},
	"golden": {
		"models": "v2", "name": "Golden Frontier", "desc": "Warm late-afternoon light, muted earth tones, taller figures.",
		"sky": "c7b48c", "sun_rot": Vector3(-30, -52, 0), "sun": "ffcf8f", "sun_energy": 1.4,
		"ambient": "93a6c4", "ambient_energy": 0.5, "shadow": 0.72,
		"sat": 0.84, "contrast": 1.12, "bright": 0.98,
		"teams": ["2f4f86", "8e2f2c", "3c6e45", "a87d2a"],
		"head": 0.145, "stretch": 1.1, "ink": 0.3, "tint": "f4e2b6", "pal_sat": 0.72, "clouds": 1.0,
	},
	"oldworld": {
		"models": "v2", "name": "Old World", "desc": "Overcast and grounded: soft light, desaturated greens, slate tones.",
		"sky": "a8b0b2", "sun_rot": Vector3(-62, -20, 0), "sun": "e6eaee", "sun_energy": 0.8,
		"ambient": "b9c1c5", "ambient_energy": 0.85, "shadow": 0.38,
		"sat": 0.7, "contrast": 1.08, "bright": 0.97,
		"teams": ["35507a", "7a2e2a", "3f5e44", "8a7135"],
		"head": 0.14, "stretch": 1.14, "ink": 0.2, "tint": "cdd5c4", "pal_sat": 0.6, "clouds": 0.6,
	},
	"storybook": {
		"models": "v2", "name": "Storybook Ink", "desc": "Parchment-toned grading with inked edges, like an illustrated map.",
		"sky": "efe2c4", "sun_rot": Vector3(-50, -35, 0), "sun": "fff4e0", "sun_energy": 1.1,
		"ambient": "e2d6be", "ambient_energy": 0.65, "shadow": 0.5,
		"sat": 0.88, "contrast": 1.04, "bright": 1.0,
		"teams": ["2c5aa8", "b8382c", "2f8a4f", "c79a2a"],
		"head": 0.165, "stretch": 1.0, "ink": 1.0, "tint": "f6ebd2", "pal_sat": 0.85, "clouds": 0.5,
		"grade": ["2a1e14", "fff4dc"],
	},
	"dusk": {
		"models": "v2", "name": "Aether Dusk", "desc": "Twilight blues and a low orange sun; Aether and lamps glow.",
		"sky": "3c3a5c", "sun_rot": Vector3(-20, -62, 0), "sun": "ff9f62", "sun_energy": 1.45,
		"ambient": "6c6cb8", "ambient_energy": 0.7, "shadow": 0.65,
		"sat": 1.0, "contrast": 1.12, "bright": 0.95, "glow": true,
		"teams": ["4a7ad8", "d8584a", "4ab86a", "e0b04a"],
		"head": 0.16, "stretch": 1.05, "ink": 0.25, "tint": "b9bce0", "pal_sat": 0.85, "clouds": 0.8,
	},
}
const ORDER: Array[String] = ["toybox", "golden", "oldworld", "storybook", "dusk"]

static var current := "golden"
## How much of the style's warm tint reaches the ground palette. Snow maps
## turn it down so the snow stays white instead of going sandy.
static var tint_scale := 1.0


static func get_style() -> Dictionary:
	return PRESETS.get(current, PRESETS["toybox"])


static func val(key: String, default: Variant = null) -> Variant:
	return get_style().get(key, default)


static func color(key: String) -> Color:
	return Color(str(get_style().get(key, "ffffff")))


## Ground and scenery colors pass through the style's palette tint.
static func grade_palette(c: Color) -> Color:
	var s: Dictionary = get_style()
	var g := c.get_luminance()
	var out := Color(g, g, g).lerp(c, float(s.get("pal_sat", 1.0)))
	var t := Color.WHITE.lerp(Color(str(s.get("tint", "ffffff"))), tint_scale)
	return Color(out.r * t.r, out.g * t.g, out.b * t.b, c.a)


## High-contrast teams (Settings): told apart by everyone, red-green colour
## blindness included.
const CONTRAST_TEAMS := ["2f6fe4", "f2a516", "e8e8e8", "8a3fd1"]


static func team_colors() -> Array[Color]:
	var out: Array[Color] = []
	for h in (CONTRAST_TEAMS if GameConfig.team_contrast else get_style()["teams"]):
		out.append(Color(str(h)))
	return out


## Applies lighting and grading to the world environment and sun.
static func apply_environment(env: Environment, sun: DirectionalLight3D) -> void:
	var s: Dictionary = get_style()
	if current != "toybox":
		env.background_color = Color(str(s["sky"]))
	env.ambient_light_color = Color(str(s["ambient"]))
	env.ambient_light_energy = float(s["ambient_energy"])
	env.adjustment_enabled = true
	env.adjustment_saturation = float(s["sat"])
	env.adjustment_contrast = float(s["contrast"])
	env.adjustment_brightness = float(s["bright"])
	if s.has("grade"):
		var grad := Gradient.new()
		grad.set_color(0, Color(str(s["grade"][0])))
		grad.set_color(1, Color(str(s["grade"][1])))
		var gt := GradientTexture1D.new()
		gt.gradient = grad
		gt.width = 256
		env.adjustment_color_correction = gt
	env.glow_enabled = bool(s.get("glow", false))
	if env.glow_enabled:
		env.glow_intensity = 0.7
		env.glow_bloom = 0.05
		env.glow_hdr_threshold = 0.9
	sun.rotation_degrees = s["sun_rot"]
	sun.light_color = Color(str(s["sun"]))
	sun.light_energy = float(s["sun_energy"])
	sun.shadow_opacity = float(s["shadow"])
	RenderingServer.global_shader_parameter_set("ink_amt", float(s.get("ink", 0.0)))
