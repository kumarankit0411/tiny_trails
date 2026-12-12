class_name AtmosphereController
extends Node

## Smoothly interpolates Studio Ghibli-inspired sky, billowing cumulus clouds,
## directional sun/moon lighting, painted distant Himalayas, fog, starfield,
## and bike headlight intensity across Morning, Golden Hour, Dusk, and Night.

signal preset_changed(label: String)

const PRESET_ORDER: Array[String] = ["morning", "golden_hour", "dusk", "night"]

var _region: WorldRegion
var _bike: BikeController
var _sky_mat: ShaderMaterial
var _env: Environment

var current_preset: String = "golden_hour"
var _preset_index: int = 1
var _blend_speed: float = 1.8

var _cur: Dictionary = {}
var _target: Dictionary = {}
var _snow_intensity: float = 0.0


func set_snow_intensity(amount: float) -> void:
	_snow_intensity = clampf(amount, 0.0, 1.0)


func setup(region: WorldRegion, bike: BikeController, initial_preset: String = "golden_hour") -> void:
	_region = region
	_bike = bike
	if _region == null or _region.world_env == null or _region.world_env.environment == null:
		return

	_env = _region.world_env.environment
	var sky_shader := load("res://Scripts/Shaders/hanle_sky.gdshader")
	if sky_shader is Shader:
		_sky_mat = ShaderMaterial.new()
		_sky_mat.shader = sky_shader as Shader
		var sky := Sky.new()
		sky.sky_material = _sky_mat
		_env.sky = sky

	set_preset(initial_preset, true)


func cycle_preset() -> void:
	_preset_index = (_preset_index + 1) % PRESET_ORDER.size()
	set_preset(PRESET_ORDER[_preset_index], false)


func set_preset(preset_id: String, immediate: bool = false) -> void:
	var idx := PRESET_ORDER.find(preset_id)
	if idx < 0:
		idx = 1
		preset_id = "golden_hour"
	_preset_index = idx
	current_preset = preset_id
	_target = _preset_data(preset_id)
	if immediate or _cur.is_empty():
		_cur = _target.duplicate(true)
		_apply_state(_cur)
	else:
		preset_changed.emit("Time  ·  " + String(_target["label"]))


func is_night_or_dusk() -> bool:
	return current_preset == "dusk" or current_preset == "night"


func _process(delta: float) -> void:
	if _cur.is_empty() or _target.is_empty():
		return
	var w := 1.0 - exp(-_blend_speed * delta)
	for key: String in [
		"sky_top", "sky_mid", "sky_horizon", "ground_bottom", "ground_horizon",
		"sun_halo", "sun_color", "fill_color", "ambient_color", "fog_color",
		"cloud_lit", "cloud_mid", "cloud_shadow",
		"mtn_near_lit", "mtn_near_shadow", "mtn_far_lit", "mtn_far_mid",
		"mtn_far_shadow", "mtn_snow_lit", "mtn_snow_shadow", "mtn_mist",
	]:
		_cur[key] = (_cur[key] as Color).lerp(_target[key] as Color, w)

	for fkey: String in [
		"sun_halo_strength", "star_intensity", "cloud_opacity",
		"sun_energy", "fill_energy", "ambient_energy", "fog_density",
		"headlight", "exposure",
	]:
		_cur[fkey] = lerpf(float(_cur[fkey]), float(_target[fkey]), w)

	_cur["sun_rot"] = (_cur["sun_rot"] as Vector3).lerp(_target["sun_rot"] as Vector3, w)
	_apply_state(_cur)


func _apply_state(s: Dictionary) -> void:
	var snow_cool := Color(0.84, 0.91, 0.98) if not is_night_or_dusk() else Color(0.24, 0.30, 0.44)
	var fog_col: Color = (s["fog_color"] as Color).lerp(snow_cool, _snow_intensity * 0.45)
	var fog_den: float = float(s["fog_density"]) + _snow_intensity * 0.00105

	var sun_rot_deg: Vector3 = s["sun_rot"] as Vector3
	var sun_rot_rad := Vector3(deg_to_rad(sun_rot_deg.x), deg_to_rad(sun_rot_deg.y), deg_to_rad(sun_rot_deg.z))
	# DirectionalLight3D shines along -Z, so +Z points directly toward the sun!
	var sun_dir := Basis.from_euler(sun_rot_rad).z.normalized()

	var cl_lit: Color = (s["cloud_lit"] as Color).lerp(snow_cool, _snow_intensity * 0.18)
	var cl_mid: Color = (s["cloud_mid"] as Color).lerp(snow_cool, _snow_intensity * 0.22)
	var cl_shd: Color = (s["cloud_shadow"] as Color).lerp(snow_cool.darkened(0.22), _snow_intensity * 0.20)

	if _sky_mat != null:
		_sky_mat.set_shader_parameter("sky_top_color", (s["sky_top"] as Color).lerp(snow_cool.darkened(0.18), _snow_intensity * 0.28))
		_sky_mat.set_shader_parameter("sky_mid_color", (s["sky_mid"] as Color).lerp(snow_cool, _snow_intensity * 0.30))
		_sky_mat.set_shader_parameter("sky_horizon_color", (s["sky_horizon"] as Color).lerp(snow_cool, _snow_intensity * 0.35))
		_sky_mat.set_shader_parameter("ground_bottom_color", s["ground_bottom"])
		_sky_mat.set_shader_parameter("ground_horizon_color", (s["ground_horizon"] as Color).lerp(snow_cool, _snow_intensity * 0.40))
		_sky_mat.set_shader_parameter("sun_halo_color", s["sun_halo"])
		_sky_mat.set_shader_parameter("sun_halo_strength", float(s["sun_halo_strength"]) * (1.0 - _snow_intensity * 0.35))
		_sky_mat.set_shader_parameter("star_intensity", float(s["star_intensity"]) * (1.0 - _snow_intensity * 0.50))
		_sky_mat.set_shader_parameter("cloud_lit_color", cl_lit)
		_sky_mat.set_shader_parameter("cloud_mid_color", cl_mid)
		_sky_mat.set_shader_parameter("cloud_shadow_color", cl_shd)
		_sky_mat.set_shader_parameter("cloud_opacity", clampf(float(s["cloud_opacity"]) + _snow_intensity * 0.12, 0.0, 1.0))

	if _env != null:
		_env.ambient_light_color = (s["ambient_color"] as Color).lerp(snow_cool, _snow_intensity * 0.25)
		_env.ambient_light_energy = float(s["ambient_energy"])
		_env.fog_light_color = fog_col
		_env.fog_density = fog_den
		_env.tonemap_exposure = float(s["exposure"])

	if _region != null:
		if _region.sun_light != null:
			_region.sun_light.rotation_degrees = sun_rot_deg
			_region.sun_light.light_color = s["sun_color"]
			_region.sun_light.light_energy = float(s["sun_energy"]) * (1.0 - _snow_intensity * 0.14)
		if _region.fill_light != null:
			_region.fill_light.light_color = s["fill_color"]
			_region.fill_light.light_energy = float(s["fill_energy"])
		if _region.sky_clouds != null:
			_region.sky_clouds.set_palette(cl_lit, cl_mid, cl_shd, s["sun_halo"] as Color, sun_dir)
		if _region.distant_mountains != null:
			var sn_lit: Color = s["mtn_snow_lit"] as Color
			var n_lit: Color = (s["mtn_near_lit"] as Color).lerp(sn_lit, _snow_intensity * 0.55)
			var n_shd: Color = (s["mtn_near_shadow"] as Color).lerp(s["mtn_snow_shadow"] as Color, _snow_intensity * 0.45)
			_region.distant_mountains.set_atmosphere_palette(
				n_lit,
				n_shd,
				s["mtn_far_lit"] as Color,
				s["mtn_far_mid"] as Color,
				s["mtn_far_shadow"] as Color,
				sn_lit,
				s["mtn_snow_shadow"] as Color,
				(s["mtn_mist"] as Color).lerp(snow_cool, _snow_intensity * 0.35),
				sun_dir
			)

	if _bike != null and is_instance_valid(_bike) and _bike.has_method("set_headlight_strength"):
		var hl := maxf(float(s["headlight"]), _snow_intensity * 0.35)
		_bike.set_headlight_strength(hl)


func _preset_data(preset_id: String) -> Dictionary:
	match preset_id:
		"morning":
			# Vibrant anime blue sky & crisp cerulean/cobalt Himalayan ridges!
			return {
				"label": "Crisp Morning",
				"sky_top": Color(0.11, 0.44, 0.90),
				"sky_mid": Color(0.28, 0.68, 0.97),
				"sky_horizon": Color(0.76, 0.93, 0.99),
				"ground_bottom": Color(0.56, 0.60, 0.58),
				"ground_horizon": Color(0.76, 0.90, 0.95),
				"sun_halo": Color(1.0, 0.98, 0.90),
				"sun_halo_strength": 0.62,
				"star_intensity": 0.0,
				"cloud_lit": Color(1.0, 1.0, 0.98),
				"cloud_mid": Color(0.86, 0.94, 1.0),
				"cloud_shadow": Color(0.46, 0.68, 0.93),
				"cloud_opacity": 0.96,
				"mtn_near_lit": Color(0.76, 0.74, 0.64),
				"mtn_near_shadow": Color(0.24, 0.48, 0.82),
				"mtn_far_lit": Color(0.46, 0.76, 0.94),
				"mtn_far_mid": Color(0.22, 0.54, 0.88),
				"mtn_far_shadow": Color(0.12, 0.36, 0.78),
				"mtn_snow_lit": Color(0.98, 0.99, 1.0),
				"mtn_snow_shadow": Color(0.40, 0.68, 0.94),
				"mtn_mist": Color(0.78, 0.93, 0.99),
				"sun_rot": Vector3(-38.0, 42.0, 0.0),
				"sun_color": Color(1.0, 0.98, 0.92),
				"sun_energy": 1.44,
				"fill_color": Color(0.54, 0.76, 0.98),
				"fill_energy": 0.46,
				"ambient_color": Color(0.64, 0.78, 0.94),
				"ambient_energy": 0.78,
				"fog_color": Color(0.74, 0.90, 0.98),
				"fog_density": 0.00016,
				"headlight": 0.0,
				"exposure": 1.03,
			}
		"dusk":
			# Painterly Ghibli apricot-and-indigo mountain dusk!
			return {
				"label": "Blue-Hour Dusk",
				"sky_top": Color(0.12, 0.20, 0.48),
				"sky_mid": Color(0.38, 0.36, 0.62),
				"sky_horizon": Color(0.98, 0.66, 0.50),
				"ground_bottom": Color(0.24, 0.22, 0.30),
				"ground_horizon": Color(0.68, 0.46, 0.48),
				"sun_halo": Color(1.0, 0.68, 0.44),
				"sun_halo_strength": 1.12,
				"star_intensity": 0.42,
				"cloud_lit": Color(1.0, 0.82, 0.66),
				"cloud_mid": Color(0.84, 0.62, 0.68),
				"cloud_shadow": Color(0.36, 0.34, 0.58),
				"cloud_opacity": 0.88,
				"mtn_near_lit": Color(0.86, 0.58, 0.46),
				"mtn_near_shadow": Color(0.28, 0.30, 0.52),
				"mtn_far_lit": Color(0.72, 0.56, 0.68),
				"mtn_far_mid": Color(0.40, 0.38, 0.64),
				"mtn_far_shadow": Color(0.20, 0.22, 0.48),
				"mtn_snow_lit": Color(1.0, 0.84, 0.72),
				"mtn_snow_shadow": Color(0.42, 0.44, 0.70),
				"mtn_mist": Color(0.82, 0.58, 0.58),
				"sun_rot": Vector3(-11.0, -72.0, 0.0),
				"sun_color": Color(1.0, 0.68, 0.46),
				"sun_energy": 0.92,
				"fill_color": Color(0.44, 0.54, 0.86),
				"fill_energy": 0.38,
				"ambient_color": Color(0.42, 0.46, 0.72),
				"ambient_energy": 0.54,
				"fog_color": Color(0.66, 0.54, 0.68),
				"fog_density": 0.00022,
				"headlight": 0.65,
				"exposure": 1.04,
			}
		"night":
			# Hanle Dark Sky Reserve: crystal Milky Way & moonlit indigo silhouettes.
			return {
				"label": "Hanle Dark Sky",
				"sky_top": Color(0.018, 0.030, 0.082),
				"sky_mid": Color(0.036, 0.062, 0.145),
				"sky_horizon": Color(0.082, 0.125, 0.245),
				"ground_bottom": Color(0.032, 0.042, 0.072),
				"ground_horizon": Color(0.068, 0.096, 0.175),
				"sun_halo": Color(0.78, 0.88, 1.0),
				"sun_halo_strength": 0.48,
				"star_intensity": 1.0,
				"cloud_lit": Color(0.22, 0.30, 0.46),
				"cloud_mid": Color(0.14, 0.20, 0.34),
				"cloud_shadow": Color(0.07, 0.10, 0.20),
				"cloud_opacity": 0.18,
				"mtn_near_lit": Color(0.15, 0.21, 0.34),
				"mtn_near_shadow": Color(0.06, 0.09, 0.17),
				"mtn_far_lit": Color(0.16, 0.24, 0.40),
				"mtn_far_mid": Color(0.10, 0.16, 0.30),
				"mtn_far_shadow": Color(0.05, 0.09, 0.19),
				"mtn_snow_lit": Color(0.36, 0.46, 0.64),
				"mtn_snow_shadow": Color(0.14, 0.20, 0.36),
				"mtn_mist": Color(0.08, 0.13, 0.25),
				"sun_rot": Vector3(-34.0, 122.0, 0.0),
				"sun_color": Color(0.66, 0.78, 0.98),
				"sun_energy": 0.34,
				"fill_color": Color(0.24, 0.34, 0.58),
				"fill_energy": 0.24,
				"ambient_color": Color(0.18, 0.26, 0.44),
				"ambient_energy": 0.38,
				"fog_color": Color(0.08, 0.12, 0.23),
				"fog_density": 0.00018,
				"headlight": 1.0,
				"exposure": 1.12,
			}
		_:
			# Signature Studio Ghibli sunlit Ladakh valley (warm golden light + azure sky + cobalt peaks!).
			return {
				"label": "Golden Hour",
				"sky_top": Color(0.14, 0.46, 0.88),
				"sky_mid": Color(0.32, 0.69, 0.96),
				"sky_horizon": Color(0.86, 0.93, 0.92),
				"ground_bottom": Color(0.62, 0.56, 0.46),
				"ground_horizon": Color(0.84, 0.88, 0.86),
				"sun_halo": Color(1.0, 0.95, 0.80),
				"sun_halo_strength": 0.78,
				"star_intensity": 0.0,
				"cloud_lit": Color(1.0, 0.99, 0.93),
				"cloud_mid": Color(0.88, 0.94, 0.99),
				"cloud_shadow": Color(0.48, 0.69, 0.92),
				"cloud_opacity": 0.96,
				"mtn_near_lit": Color(0.80, 0.74, 0.62),
				"mtn_near_shadow": Color(0.26, 0.48, 0.80),
				"mtn_far_lit": Color(0.48, 0.77, 0.94),
				"mtn_far_mid": Color(0.24, 0.56, 0.88),
				"mtn_far_shadow": Color(0.13, 0.38, 0.78),
				"mtn_snow_lit": Color(0.99, 0.98, 0.95),
				"mtn_snow_shadow": Color(0.42, 0.69, 0.93),
				"mtn_mist": Color(0.82, 0.93, 0.96),
				"sun_rot": Vector3(-30.0, -48.0, 0.0),
				"sun_color": Color(1.0, 0.95, 0.82),
				"sun_energy": 1.42,
				"fill_color": Color(0.54, 0.74, 0.98),
				"fill_energy": 0.46,
				"ambient_color": Color(0.66, 0.76, 0.90),
				"ambient_energy": 0.76,
				"fog_color": Color(0.76, 0.89, 0.96),
				"fog_density": 0.00016,
				"headlight": 0.0,
				"exposure": 1.03,
			}
