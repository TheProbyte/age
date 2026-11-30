class_name Atmosphere
extends Node3D
## The sky over a match, for looks only (nothing here touches the sim).
## The sun drifts slowly from cool morning light, through the art style's own
## light, to a warm low evening sun and back again. Each biome has its own
## weather: rain showers over the Verdant forest, snowfall in the Frost
## pines and gusty spells with drifting seed-down on the Prairie. Rain and
## snow dim the light, raise the wind and ring the water. Off on low graphics.

const DAY := 960.0 ## seconds of play for one morning-to-evening drift
const START := 0.25 ## where in the drift a match begins (the style's own light)
const DROPS := 900

enum Kind { RAIN, SNOW, GUSTS }

var enabled := true
var kind := Kind.RAIN
var day_t := START * DAY ## seconds into the drift
var strength := 0.0 ## the weather now, 0 clear .. 1 in full swing
var goal := 0.0
var _left := 0.0 ## seconds until the weather turns
var _env: Environment
var _sun: DirectionalLight3D
var _map_view: MapView
var _rig: CameraRig
var _base := {}
var _base_wind := 0.45
var _rng := RandomNumberGenerator.new()
var _mm: MultiMesh
var _mat: ShaderMaterial
var _push_t := 0.0
var _forced := false


func setup(env: Environment, sun: DirectionalLight3D, map_view: MapView, rig: CameraRig, biome: int, seed_value: int) -> void:
	_env = env
	_sun = sun
	_map_view = map_view
	_rig = rig
	_rng.seed = seed_value * 31 + 7
	_base = {
		"rot": sun.rotation_degrees, "sun": sun.light_color, "energy": sun.light_energy, "shadow": sun.shadow_opacity,
		"amb": env.ambient_light_color, "amb_e": env.ambient_light_energy, "sky": env.background_color,
		"sat": env.adjustment_saturation, "clouds": float(ArtStyle.val("clouds", 1.0)),
	}
	match biome:
		SimMap.BIOME_FROST:
			kind = Kind.SNOW
			_base_wind = 0.35
		SimMap.BIOME_PRAIRIE:
			kind = Kind.GUSTS
			_base_wind = 0.6
		_:
			kind = Kind.RAIN
			_base_wind = 0.45
	_left = _rng.randf_range(100.0, 220.0)
	_build_drops()
	_apply()


## Forces the weather and the hour (for screenshots and tests):
## w 0..1, day 0..1 through the drift (0.25 = the style's own light).
func force(w: float, day: float) -> void:
	_forced = true
	strength = w
	goal = w
	day_t = day * DAY
	_apply()


func set_enabled(on: bool) -> void:
	enabled = on
	visible = on
	_apply()


func tick(delta: float) -> void:
	if not enabled:
		return
	if not _forced and delta > 0.0:
		day_t = fmod(day_t + delta, DAY)
		_left -= delta
		if _left <= 0.0:
			# Clear spells last longer than the showers.
			goal = 1.0 if goal < 0.5 else 0.0
			_left = _rng.randf_range(80.0, 170.0) if goal > 0.5 else _rng.randf_range(200.0, 380.0)
		strength = move_toward(strength, goal, delta / 18.0)
	_push_t -= maxf(delta, 0.05)
	if _push_t <= 0.0:
		_push_t = 0.25
		_apply()
	if _mat != null and _rig != null:
		_mat.set_shader_parameter("focus", _rig.position)
		_mat.set_shader_parameter("span", clampf(_rig.zoom * 2.4, 30.0, 120.0))


## Light, wind, water and drops for the hour and the weather.
func _apply() -> void:
	if _env == null:
		return
	var on := enabled
	var w := strength if on else 0.0
	# 0 = morning, 0.5 = the style's light, 1 = evening; back again.
	var k := 0.5 - 0.5 * cos(day_t / DAY * TAU) if on else 0.5
	var ends := absf(k - 0.5) * 2.0
	var rot: Vector3 = _base["rot"]
	rot.y += (k - 0.5) * 60.0
	rot.x = minf(rot.x + ends * 12.0, -14.0)
	_sun.rotation_degrees = rot
	var sun_col: Color = _base["sun"]
	sun_col = sun_col.lerp(Color("e8eef8"), clampf(0.5 - k, 0.0, 0.5) * 0.5)
	sun_col = sun_col.lerp(Color("ffa860"), clampf(k - 0.5, 0.0, 0.5) * 0.6)
	var amb: Color = _base["amb"]
	amb = amb.lerp(Color("c8d4ec"), clampf(0.5 - k, 0.0, 0.5) * 0.3)
	amb = amb.lerp(Color("e0b890"), clampf(k - 0.5, 0.0, 0.5) * 0.3)
	var sky: Color = _base["sky"]
	var energy := float(_base["energy"]) * (1.0 - 0.12 * ends)
	var amb_e := float(_base["amb_e"])
	var shadow := float(_base["shadow"])
	var sat := float(_base["sat"])
	var clouds := float(_base["clouds"])
	var wind := _base_wind
	match kind:
		Kind.RAIN:
			energy *= 1.0 - 0.45 * w
			shadow *= 1.0 - 0.6 * w
			amb_e *= 1.0 + 0.2 * w
			amb = amb.lerp(Color("a8b0b8"), 0.4 * w)
			sky = sky.lerp(Color("8a929a"), 0.45 * w)
			sat *= 1.0 - 0.18 * w
			clouds += 0.6 * w
			wind += 0.4 * w
		Kind.SNOW:
			energy *= 1.0 - 0.3 * w
			shadow *= 1.0 - 0.45 * w
			amb_e *= 1.0 + 0.15 * w
			amb = amb.lerp(Color("d8e0ea"), 0.35 * w)
			sky = sky.lerp(Color("c8d0d8"), 0.4 * w)
			clouds *= 1.0 - 0.5 * w
			wind += 0.15 * w
		Kind.GUSTS:
			wind += 0.4 * w
	_sun.light_color = sun_col
	_sun.light_energy = energy
	_sun.shadow_opacity = shadow
	_env.ambient_light_color = amb
	_env.ambient_light_energy = amb_e
	_env.background_color = sky
	_env.adjustment_saturation = sat
	if on:
		RenderingServer.global_shader_parameter_set("cloud_amt", clouds)
	MapView.set_wind(clampf(wind, 0.0, 1.0))
	if _map_view != null:
		_map_view.set_sun_dir(Basis.from_euler(rot * (PI / 180.0)) * Vector3(0, 0, 1))
		_map_view.set_rain(w if kind == Kind.RAIN else 0.0)
	if _mat != null:
		var amount := w * (0.35 if kind == Kind.GUSTS else 1.0)
		_mat.set_shader_parameter("amount", amount)
		_mat.set_shader_parameter("drift", Vector2(0.6 + wind * 2.2, 0.3 + wind * 0.6))
		visible = on and amount > 0.001


func _build_drops() -> void:
	var mesh: Mesh
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://view/weather.gdshader")
	match kind:
		Kind.RAIN:
			mesh = MeshKit.box(Vector3(0.018, 0.6, 0.018))
			_mat.set_shader_parameter("fall", 11.0)
			_mat.set_shader_parameter("tint", Color(0.8, 0.86, 0.94, 0.5))
		Kind.SNOW:
			mesh = MeshKit.box(Vector3(0.085, 0.085, 0.085))
			_mat.set_shader_parameter("fall", 1.3)
			_mat.set_shader_parameter("flutter", 0.35)
			_mat.set_shader_parameter("tint", Color(0.97, 0.98, 1.0, 0.85))
		Kind.GUSTS:
			mesh = MeshKit.box(Vector3(0.05, 0.05, 0.05))
			_mat.set_shader_parameter("fall", 0.6)
			_mat.set_shader_parameter("flutter", 0.6)
			_mat.set_shader_parameter("tint", Color(0.98, 0.96, 0.88, 0.8))
	mesh.surface_set_material(0, _mat)
	_mm = MultiMesh.new()
	_mm.transform_format = MultiMesh.TRANSFORM_3D
	_mm.use_custom_data = true
	_mm.mesh = mesh
	_mm.instance_count = DROPS
	var r := RandomNumberGenerator.new()
	r.seed = 99
	for i in DROPS:
		_mm.set_instance_transform(i, Transform3D.IDENTITY)
		_mm.set_instance_custom_data(i, Color(r.randf(), r.randf(), r.randf(), r.randf()))
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = _mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mmi.custom_aabb = AABB(Vector3(-500, -50, -500), Vector3(1000, 200, 1000))
	add_child(mmi)
	visible = false
