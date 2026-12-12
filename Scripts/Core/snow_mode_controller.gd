class_name SnowModeController
extends Node

## Manages High-Pass Snow Mode across any WorldRegion:
## Smoothly transitions terrain & road snow cover, drives a bike/camera-following
## gentle Himalayan snowfall emitter, cools atmospheric mist, and exposes frost intensity.

signal weather_changed(label: String)

const MODES: Array[Dictionary] = [
	{"id": "clear", "label": "Clear Mountain Air", "cover": 0.0, "fall": 0.0},
	{"id": "light_snow", "label": "Light Flurries  ·  Dusted Pass", "cover": 0.44, "fall": 0.45},
	{"id": "heavy_snow", "label": "High-Pass Snow Mode", "cover": 0.88, "fall": 1.0},
]

var mode_index: int = 0
var snow_cover: float = 0.0
var snowfall_intensity: float = 0.0

var _target_cover: float = 0.0
var _target_fall: float = 0.0
var _region: WorldRegion
var _bike: BikeController
var _atmosphere: AtmosphereController
var _snow_particles: CPUParticles3D


func setup(region: WorldRegion, bike: BikeController, atmosphere: AtmosphereController, initial_mode: int = 0) -> void:
	teardown()
	_region = region
	_bike = bike
	_atmosphere = atmosphere
	_build_snowfall_emitter()
	set_mode(initial_mode, true)


func cycle_mode() -> void:
	var next_idx := (mode_index + 1) % MODES.size()
	set_mode(next_idx, false)


func set_mode(idx: int, immediate: bool = false) -> void:
	mode_index = clampi(idx, 0, MODES.size() - 1)
	var m: Dictionary = MODES[mode_index]
	_target_cover = float(m["cover"])
	_target_fall = float(m["fall"])
	if immediate:
		snow_cover = _target_cover
		snowfall_intensity = _target_fall
		_apply_all()
	else:
		weather_changed.emit("Weather  ·  " + String(m["label"]))


func get_frost_intensity() -> float:
	var local_snow := 0.0
	if _bike != null and is_instance_valid(_bike) and _bike.in_snow:
		local_snow = clampf(_bike.current_surface.snow_depth, 0.25, 1.0)
	return clampf(maxf(snowfall_intensity * 0.85, local_snow * 0.72), 0.0, 1.0)


func teardown() -> void:
	if _snow_particles != null and is_instance_valid(_snow_particles):
		if _snow_particles.get_parent() != null:
			_snow_particles.get_parent().remove_child(_snow_particles)
		_snow_particles.queue_free()
	_snow_particles = null


func _process(delta: float) -> void:
	var w := 1.0 - exp(-1.6 * delta)
	snow_cover = lerpf(snow_cover, _target_cover, w)
	snowfall_intensity = lerpf(snowfall_intensity, _target_fall, w)

	# Snap cleanly to zero when clear so there's no lingering micro-drift.
	if _target_cover <= 0.001 and snow_cover < 0.004:
		snow_cover = 0.0
	if _target_fall <= 0.001 and snowfall_intensity < 0.004:
		snowfall_intensity = 0.0

	_apply_all()
	_update_emitter_anchor()


func _apply_all() -> void:
	if _region != null and is_instance_valid(_region):
		_region.set_snow_cover(snow_cover)
	if _atmosphere != null and is_instance_valid(_atmosphere):
		_atmosphere.set_snow_intensity(snowfall_intensity)
	if _snow_particles != null and is_instance_valid(_snow_particles):
		var active := snowfall_intensity > 0.03
		_snow_particles.emitting = active
		_snow_particles.scale_amount_min = lerpf(0.03, 0.045, snowfall_intensity)
		_snow_particles.scale_amount_max = lerpf(0.06, 0.11, snowfall_intensity)
		_snow_particles.initial_velocity_min = lerpf(1.2, 2.2, snowfall_intensity)
		_snow_particles.initial_velocity_max = lerpf(2.2, 3.8, snowfall_intensity)


func _update_emitter_anchor() -> void:
	if _snow_particles == null or not is_instance_valid(_snow_particles):
		return
	if _bike != null and is_instance_valid(_bike):
		var yaw := _bike.global_rotation.y
		var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
		_snow_particles.global_position = _bike.global_position + forward * 5.0 + Vector3(0.0, 9.5, 0.0)


func _build_snowfall_emitter() -> void:
	if _region == null:
		return
	var p := CPUParticles3D.new()
	p.name = "AlpineSnowfall"
	p.local_coords = false
	p.emitting = false
	p.amount = 260
	p.lifetime = 4.6
	p.preprocess = 1.5
	p.randomness = 0.45
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(18.0, 3.0, 18.0)
	p.direction = Vector3(0.28, -1.0, 0.15)
	p.spread = 22.0
	p.gravity = Vector3(0.15, -0.35, 0.0)
	p.damping_min = 0.25
	p.damping_max = 0.65
	p.scale_amount_min = 0.04
	p.scale_amount_max = 0.10

	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.18, 0.80, 1.0])
	fade.colors = PackedColorArray([
		Color(0.96, 0.98, 1.0, 0.0),
		Color(0.96, 0.98, 1.0, 0.88),
		Color(0.92, 0.96, 1.0, 0.82),
		Color(0.92, 0.96, 1.0, 0.0),
	])
	p.color_ramp = fade

	var flake := SphereMesh.new()
	flake.radius = 0.45
	flake.height = 0.90
	flake.radial_segments = 5
	flake.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.97, 0.98, 1.0, 0.92)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	flake.material = mat
	p.mesh = flake
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	_region.add_child(p)
	_snow_particles = p
