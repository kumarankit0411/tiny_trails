class_name BikeController
extends CharacterBody3D

## Arcade ADV motorcycle. Heading stays upright and stable; the visual chassis
## pitches and rolls on a short suspension. The packed track is the easy line,
## the open plain scrubs speed, and the river is a ford.

@export var max_speed: float = 18.0          # m/s, ~65 km/h — a relaxed cruise
@export var reverse_speed: float = 3.0
@export var acceleration: float = 3.8
@export var brake_force: float = 10.0
@export var drag: float = 2.0
@export var gravity: float = 22.0
@export var steering_rate: float = 1.35
@export var max_lean_deg: float = 18.0
@export var wheel_radius: float = 0.36
@export var spawn_position: Vector3 = Vector3.ZERO
@export var spawn_yaw: float = 0.0

var speed: float = 0.0
var fuel: float = 0.82
var gear: int = 1
var photo_locked: bool = false
var camp_locked: bool = false
var in_water: bool = false
var in_snow: bool = false
var on_track: bool = true
var current_surface: SurfaceSample = SurfaceSample.road()

var region: WorldRegion
var terrain: Node3D
var road: Node3D
var bike_def: BikeDefinition
var loadout: RiderLoadout
var rig: BikeRigAdapter

var visuals: Node3D
var rider: Node3D
var rider_anim: AnimationPlayer

var _wheelbase: float = 1.37
var _track_width: float = 0.62
var _fuel_per_meter: float = 0.00018
var _fork_travel_max: float = 0.100
var _swing_travel_max: float = 0.070
var _luggage_sag: float = 0.0

var _steer_angle: float = 0.0
var _fork_comp: float = 0.0
var _fork_vel: float = 0.0
var _swing_comp: float = 0.0
var _swing_vel: float = 0.0
var _lean: float = 0.0
var _pitch: float = 0.0
var _pitch_vel: float = 0.0
var _roll: float = 0.0
var _suspension_y: float = 0.0
var _chassis_vel_y: float = 0.0
var _prev_front_h: float = 0.0
var _prev_rear_h: float = 0.0
var _has_prev_wheels: bool = false
var _was_grounded: bool = true
var _last_air_vy: float = 0.0
var _susp_jolt: float = 0.0
var _travel_dir: Vector3 = Vector3.FORWARD
var _splash: CPUParticles3D
var _splash_wing_l: CPUParticles3D
var _splash_wing_r: CPUParticles3D
var _water_mist: CPUParticles3D
var _splash_fan_l: MeshInstance3D
var _splash_fan_r: MeshInstance3D
var _splash_fan_mat: ShaderMaterial
var _splash_fan_intensity: float = 0.0
var _droplet_tex: ImageTexture
var _mist_tex: ImageTexture
var _dust: CPUParticles3D
var _gravel: CPUParticles3D
var _snow_spray: CPUParticles3D
var _breath_puff: CPUParticles3D
var _headlight: SpotLight3D
var _headlight_strength: float = 0.0
var _dashboard: BikeDashboard
var rider_pose: RiderPoseController
var snow_trail: SnowTrail
var rpm_norm: float = 0.12
var ambient_temp_c: float = 8.0
var _wet_timer: float = 0.0
var _wake_strength: float = 0.0

func _ready() -> void:
	collision_layer = 2
	collision_mask = 1
	floor_snap_length = 1.0
	floor_max_angle = deg_to_rad(50.0)
	safe_margin = 0.02
	up_direction = Vector3.UP

	if loadout == null:
		loadout = RiderLoadout.default_loadout()
	if bike_def == null:
		bike_def = BikeRegistry.get_by_id(loadout.bike_id)

	rebuild_bike(bike_def, loadout)
	_droplet_tex = _make_droplet_texture()
	_mist_tex = _make_mist_texture()
	_splash = _make_splash()
	_splash_wing_l = _make_water_wing(-1.0)
	_splash_wing_r = _make_water_wing(1.0)
	_water_mist = _make_water_mist()
	_build_splash_fans()
	_dust = _make_dust()
	_gravel = _make_gravel()
	_snow_spray = _make_snow_spray()
	_breath_puff = _make_breath_puff()
	global_position = spawn_position
	rotation.y = spawn_yaw
	_travel_dir = Vector3(-sin(spawn_yaw), 0.0, -cos(spawn_yaw))


func rebuild_bike(new_def: BikeDefinition, new_loadout: RiderLoadout = null) -> void:
	bike_def = new_def if new_def != null else BikeRegistry.kestrel_230()
	if new_loadout != null:
		loadout = new_loadout
	elif loadout == null:
		loadout = RiderLoadout.default_loadout()

	if visuals != null and is_instance_valid(visuals):
		if visuals.get_parent() == self:
			remove_child(visuals)
		visuals.queue_free()
		visuals = null
	_headlight = null

	_apply_definition_stats()
	rig = BikeBuilder.build_rig(self, bike_def, loadout, true)
	visuals = rig.visuals
	rider = rig.rider
	rider_anim = rig.rider_anim
	_attach_headlight()
	_setup_dashboard()
	if rider_pose == null or not is_instance_valid(rider_pose):
		rider_pose = RiderPoseController.new()
		rider_pose.name = "RiderPose"
		add_child(rider_pose)
	rider_pose.bind(rider, rider_anim, bike_def, rig)


func _setup_dashboard() -> void:
	if _dashboard == null or not is_instance_valid(_dashboard):
		_dashboard = BikeDashboard.new()
		_dashboard.name = "BikeDashboard"
		add_child(_dashboard)
	var style := bike_def.dash_style if bike_def != null else "rectangular"
	_dashboard.bind(rig.dash_mesh if rig != null else null, style)


func _attach_headlight() -> void:
	if visuals == null:
		return
	_headlight = SpotLight3D.new()
	_headlight.name = "HeadlightBeam"
	_headlight.position = Vector3(0.0, 1.15, -0.92)
	_headlight.rotation_degrees = Vector3(-9.0, 0.0, 0.0)
	_headlight.light_color = Color(1.0, 0.90, 0.72)
	_headlight.spot_range = 46.0
	_headlight.spot_angle = 38.0
	_headlight.spot_attenuation = 1.25
	_headlight.shadow_enabled = false
	visuals.add_child(_headlight)
	set_headlight_strength(_headlight_strength)


func set_headlight_strength(strength: float) -> void:
	_headlight_strength = clampf(strength, 0.0, 1.0)
	if _headlight != null and is_instance_valid(_headlight):
		_headlight.visible = _headlight_strength > 0.02
		_headlight.light_energy = _headlight_strength * 6.5


func is_headlight_on() -> bool:
	return _headlight_strength > 0.05


func get_altitude_m() -> int:
	if region != null:
		return region.get_elevation_m(global_position.y)
	return 4500 + int(round(global_position.y))


func set_saddlebags_loaded(loaded: bool) -> void:
	if loadout == null:
		loadout = RiderLoadout.default_loadout()
	loadout.saddlebags_loaded = loaded
	_apply_definition_stats()
	if rig != null:
		rig.set_luggage_visible(loaded)


func _apply_definition_stats() -> void:
	if bike_def == null:
		return
	var loaded := loadout != null and loadout.saddlebags_loaded
	var total_mass := bike_def.kerb_weight_kg + (bike_def.luggage_weight_kg if loaded else 0.0)
	var mass_ratio := bike_def.kerb_weight_kg / maxf(total_mass, 1.0)

	max_speed = bike_def.max_speed
	reverse_speed = bike_def.reverse_speed
	acceleration = bike_def.acceleration * lerpf(1.0, mass_ratio, 0.75)
	brake_force = bike_def.brake_force * lerpf(1.0, mass_ratio, 0.40)
	drag = bike_def.drag
	steering_rate = bike_def.steering_rate * (0.94 if loaded else 1.0)
	max_lean_deg = bike_def.max_lean_deg
	wheel_radius = bike_def.wheel_radius
	_wheelbase = bike_def.wheelbase
	_track_width = bike_def.track_width
	_fuel_per_meter = bike_def.fuel_per_meter * (1.06 if loaded else 1.0)
	_fork_travel_max = bike_def.fork_travel_max
	_swing_travel_max = bike_def.swing_travel_max
	_luggage_sag = 0.012 if loaded else 0.0

func _physics_process(delta: float) -> void:
	if photo_locked:
		velocity = Vector3.ZERO
		return
	if camp_locked:
		speed = 0.0
		velocity = Vector3.ZERO
		_stop_all_particles()
		if visuals != null:
			_roll = lerp_angle(_roll, deg_to_rad(10.5), 1.0 - exp(-6.0 * delta))
			visuals.rotation.z = _roll
		return

	# The collider stays upright. Slope lives on the visual chassis.
	var yaw := rotation.y
	rotation = Vector3(0.0, yaw, 0.0)
	var forward := -global_transform.basis.z
	forward.y = 0.0
	if forward.length_squared() < 0.0001:
		forward = Vector3(0.0, 0.0, -1.0)
	forward = forward.normalized()

	current_surface = _sample_current_surface()
	on_track = current_surface.is_track()
	in_water = current_surface.is_water()
	in_snow = current_surface.is_snow()

	var grip: float = current_surface.grip
	var drag_mul: float = current_surface.drag
	var speed_cap: float = max_speed * current_surface.speed_cap_mul

	var throttle := Input.get_action_strength("accelerate") - Input.get_action_strength("brake")
	var steer := Input.get_axis("steer_right", "steer_left")
	var powered := fuel > 0.004
	if throttle > 0.01 and powered:
		speed += acceleration * grip * throttle * delta
	elif throttle < -0.01:
		if speed > 0.4:
			var brake_grip := lerpf(0.65, 1.0, grip)
			speed -= brake_force * brake_grip * delta
		elif powered:
			speed -= acceleration * 0.55 * grip * delta
	else:
		# Gentle hydraulic resistance when coasting through water (never a glue-like stall).
		var hydro_extra := (current_surface.water_depth * 0.65) if in_water else 0.0
		speed = move_toward(speed, 0.0, drag * (drag_mul + hydro_extra) * delta)

	speed -= _slope_along(forward) * 8.0 * delta
	# Smooth momentum bleed toward surface cap so entering water crossings keeps exhilarating carry!
	if speed > speed_cap:
		speed = move_toward(speed, speed_cap, 4.2 * delta)
	elif speed < -reverse_speed:
		speed = -reverse_speed
	if absf(speed) > 0.05:
		fuel = maxf(0.0, fuel - absf(speed) * _fuel_per_meter * delta)

	var speed_factor := clampf(absf(speed) / max_speed, 0.0, 1.0)
	var steer_gain := lerpf(1.0, 0.32, speed_factor) * current_surface.steer_gain_mul
	var direction := signf(speed) if absf(speed) > 0.1 else 0.0
	rotation.y += steer * steering_rate * steer_gain * direction * delta

	var target_lean := steer * deg_to_rad(max_lean_deg) * clampf(absf(speed) / 8.0, 0.0, 1.0)
	_lean = lerp_angle(_lean, target_lean, 1.0 - exp(-7.0 * delta))

	if rig != null:
		var max_bar := deg_to_rad(22.0) if rig.has_skeleton() else deg_to_rad(20.0)
		var target_steer := steer * max_bar * lerpf(1.0, 0.55, speed_factor)
		_steer_angle = lerp_angle(_steer_angle, target_steer, 1.0 - exp(-10.0 * delta))
		rig.apply_steer(_steer_angle)
		rig.apply_wheel_spin(speed * delta / maxf(wheel_radius, 0.1))

	forward = -global_transform.basis.z
	forward.y = 0.0
	forward = forward.normalized()
	if absf(speed) < 0.8 or current_surface.lateral_slip <= 0.01:
		_travel_dir = forward
	else:
		var slip_align := lerpf(12.0, 2.8, clampf(current_surface.lateral_slip, 0.0, 1.0))
		_travel_dir = _travel_dir.lerp(forward, 1.0 - exp(-slip_align * delta)).normalized()
	velocity.x = _travel_dir.x * speed
	velocity.z = _travel_dir.z * speed
	if is_on_floor():
		velocity.y = 0.0
	else:
		velocity.y -= gravity * delta
	move_and_slide()

	# Only a real wall scrubs speed. Floor contacts used to trip this every
	# time the box crossed a triangle edge.
	if _hit_wall():
		var along := Vector3(velocity.x, 0.0, velocity.z).dot(forward)
		if speed > 0.2:
			speed = minf(speed, maxf(along, 0.0))
		elif speed < -0.2:
			speed = maxf(speed, minf(along, 0.0))

	var slope_now := _slope_along(forward)
	_apply_suspension(delta, speed_factor, throttle)
	if rider_pose != null:
		rider_pose.update_pose(delta, speed, max_speed, _steer_angle, slope_now, throttle, _susp_jolt)
	gear = clampi(int(1.0 + speed_factor * 5.0), 1, 6)
	_update_dashboard(delta, speed_factor, throttle)
	_update_water_and_snow_fx(delta, forward)
	_update_track_debris()

	if global_position.y < -30.0 or Input.is_action_just_pressed("reset_bike"):
		reset_to_spawn()


func _update_dashboard(delta: float, speed_factor: float, throttle: float) -> void:
	# Realistic per-gear sawtooth RPM curve + gentle single-cylinder idle pulse.
	var gear_span := 1.0 / 6.0
	var gear_low := float(gear - 1) * gear_span
	var in_gear := clampf((speed_factor - gear_low) / gear_span, 0.0, 1.0)
	var idle_pulse := 0.11 + sin(Time.get_ticks_msec() * 0.024) * 0.015
	var target_rpm := idle_pulse
	if absf(speed) > 0.45:
		target_rpm = clampf(lerpf(0.28, 0.88, in_gear) + maxf(throttle, 0.0) * 0.10, 0.15, 0.98)
	elif throttle > 0.05 and fuel > 0.004:
		target_rpm = lerpf(idle_pulse, 0.42, throttle)
	rpm_norm = lerpf(rpm_norm, target_rpm, 1.0 - exp(-10.0 * delta))

	# High-altitude temperature drops with elevation, snow cover, and nightfall.
	var alt := get_altitude_m()
	var base_temp := 12.0 - float(max(alt - 3800, 0)) * 0.006
	if in_snow or (region != null and region.snow_cover > 0.25):
		base_temp -= 7.5
	if is_headlight_on():
		base_temp -= 5.0
	ambient_temp_c = lerpf(ambient_temp_c, base_temp, 1.0 - exp(-1.5 * delta))

	if _dashboard != null and is_instance_valid(_dashboard):
		_dashboard.update_telemetry(
			speed_kmh(),
			gear,
			rpm_norm,
			fuel,
			alt,
			ambient_temp_c,
			is_headlight_on(),
			absf(speed) < 0.45
		)

func reset_to_spawn() -> void:
	global_position = spawn_position
	rotation = Vector3(0.0, spawn_yaw, 0.0)
	speed = 0.0
	velocity = Vector3.ZERO
	_travel_dir = Vector3(-sin(spawn_yaw), 0.0, -cos(spawn_yaw))
	_pitch = 0.0
	_pitch_vel = 0.0
	_roll = 0.0
	_lean = 0.0
	_suspension_y = 0.0
	_chassis_vel_y = 0.0
	_steer_angle = 0.0
	_fork_comp = 0.0
	_fork_vel = 0.0
	_swing_comp = 0.0
	_swing_vel = 0.0
	_has_prev_wheels = false
	_was_grounded = true
	_last_air_vy = 0.0
	_susp_jolt = 0.0
	_wet_timer = 0.0
	_wake_strength = 0.0
	if region != null:
		region.set_water_wake(Vector3(0.0, -999.0, 0.0), 0.0)
	if snow_trail != null and is_instance_valid(snow_trail):
		snow_trail.break_strip()
	if rig != null:
		rig.reset_pose()
	_stop_all_particles()
	if rider_pose != null:
		rider_pose.set_state(RiderPoseController.State.STOPPED_FOOT_DOWN, true)

func speed_kmh() -> float:
	return absf(speed) * 3.6

func _sample_current_surface() -> SurfaceSample:
	if region != null:
		return region.sample_surface(global_position)
	var track := road == null or not road.has_method("on_track") or bool(road.on_track(global_position.x, global_position.z))
	if terrain != null and terrain.has_method("sample_surface"):
		return terrain.sample_surface(global_position.x, global_position.z, track, 0.0)
	var ford := 0.0
	if terrain != null and terrain.has_method("ford_amount"):
		ford = float(terrain.ford_amount(global_position.x, global_position.z))
	if ford > 0.05:
		return SurfaceSample.water(ford)
	return SurfaceSample.road() if track else SurfaceSample.dirt()

func _slope_along(forward: Vector3) -> float:
	if region == null and (terrain == null or not terrain.has_method("mesh_height_at")):
		return 0.0
	var ahead := global_position + forward * 2.0
	var behind := global_position - forward * 2.0
	var rise := _ground_height(ahead) - _ground_height(behind)
	return clampf(rise / 4.0, -0.45, 0.45)

## Dual-wheel 2nd-order spring-damper suspension model.
## Independently probes front & rear contact patches (terrain + bridges + visible road
## stones + world-space micro-undulations) so front hits bounce & rebound first, followed
## a beat later by the rear shock—plus real brake dive, throttle squat, and landing thump.
func _apply_suspension(delta: float, speed_factor: float, throttle: float) -> void:
	if visuals == null:
		return
	var dt := minf(delta, 0.04)
	var yaw := rotation.y
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var origin := global_position

	var front_pos := origin + forward * (_wheelbase * 0.5)
	var rear_pos := origin - forward * (_wheelbase * 0.5)
	var front_h := _sample_wheel_ground(front_pos)
	var rear_h := _sample_wheel_ground(rear_pos)
	var right_h := _ground_height(origin + right * (_track_width * 0.5))
	var left_h := _ground_height(origin - right * (_track_width * 0.5))

	if not _has_prev_wheels:
		_prev_front_h = front_h
		_prev_rear_h = rear_h
		_has_prev_wheels = true

	# Compute true upward hit velocity at each tire when climbing rocks, curbs, or washboards.
	var inv_dt := 1.0 / maxf(dt, 0.004)
	var v_hit_f := clampf((front_h - _prev_front_h) * inv_dt, -4.0, 5.5)
	var v_hit_r := clampf((rear_h - _prev_rear_h) * inv_dt, -4.0, 5.5)
	_prev_front_h = front_h
	_prev_rear_h = rear_h

	# Detect airborne droop and juicy cushioned landing compression!
	var grounded := is_on_floor()
	if not grounded:
		_last_air_vy = minf(_last_air_vy, velocity.y)
	elif not _was_grounded:
		var impact := clampf(-_last_air_vy * 0.24, 0.0, 2.2)
		_fork_vel += impact * 1.15
		_swing_vel += impact * 1.05
		_chassis_vel_y -= impact * 0.72
		_last_air_vy = 0.0
	_was_grounded = grounded

	# Weight transfer from braking (front dive) and throttle (rear squat).
	var powered := fuel > 0.004
	var brake_load := clampf(-throttle, 0.0, 1.0) if speed > 0.45 else 0.0
	var accel_load := clampf(throttle, 0.0, 1.0) if (powered and speed >= -0.2) else 0.0
	var base_slope := clampf(atan2(front_h - rear_h, _wheelbase), -0.52, 0.52)

	# 1. Front Fork Spring-Damper (long-travel plush ADV USD fork: k=105, c=13.2 -> crisp hit + 1 gentle rebound)
	var fork_static := base_slope * 0.16 + brake_load * (_fork_travel_max * 0.92) - accel_load * (_fork_travel_max * 0.34)
	if not grounded:
		fork_static = -0.042
	# Inject vertical bump impulse whenever front tire hits a rock or rises sharply!
	var front_bump_kick := maxf(v_hit_f - 0.35, 0.0) * (0.28 + 0.35 * speed_factor)
	if not grounded:
		front_bump_kick = 0.0
	_fork_vel += front_bump_kick * 8.5 * dt
	var fork_acc := 105.0 * (fork_static - _fork_comp) - 13.2 * _fork_vel
	_fork_vel += fork_acc * dt
	_fork_comp = clampf(_fork_comp + _fork_vel * dt, -0.048, _fork_travel_max * 1.25)

	# 2. Rear Mono-Shock Spring-Damper (k=92, c=12.6 -> plush soak-up + luggage sag)
	var swing_static := -base_slope * 0.14 + accel_load * (_swing_travel_max * 0.88) - brake_load * (_swing_travel_max * 0.32) + _luggage_sag
	if not grounded:
		swing_static = -0.036
	var rear_bump_kick := maxf(v_hit_r - 0.35, 0.0) * (0.26 + 0.32 * speed_factor)
	if not grounded:
		rear_bump_kick = 0.0
	_swing_vel += rear_bump_kick * 8.0 * dt
	var swing_acc := 92.0 * (swing_static - _swing_comp) - 12.6 * _swing_vel
	_swing_vel += swing_acc * dt
	_swing_comp = clampf(_swing_comp + _swing_vel * dt, -0.042, _swing_travel_max * 1.25)

	# 3. Sprung Chassis Heave Spring-Damper (absorbs bumps while wheels travel underneath)
	var ground_mid := (front_h + rear_h) * 0.5
	var wheel_avg_comp := (_fork_comp + _swing_comp) * 0.5
	var target_heave := clampf(ground_mid - origin.y, -0.22, 0.30) - wheel_avg_comp * 0.62
	var heave_acc := 88.0 * (target_heave - _suspension_y) - 12.2 * _chassis_vel_y
	_chassis_vel_y += heave_acc * dt
	_suspension_y = clampf(_suspension_y + _chassis_vel_y * dt, -0.24, 0.34)

	# 4. Dynamic Chassis Pitch Spring-Damper (terrain slope + brake dive + accel squat + front rock kick!)
	# Positive rotation.x raises the nose (-Z):
	# - Front wheel hitting a rock kicks nose UP (+), braking dives nose DOWN (-), accel lifts nose (+)!
	var rock_pitch_kick := clampf((_fork_comp - _swing_comp) * 0.68, -0.14, 0.14)
	var dynamic_pitch := -brake_load * deg_to_rad(5.8) + accel_load * deg_to_rad(4.2) + rock_pitch_kick
	var target_pitch := clampf(base_slope + dynamic_pitch, -0.58, 0.58)
	# Also feed direct angular impulse when the front wheel slaps a rock first!
	if grounded:
		_pitch_vel += (front_bump_kick * 2.2 - rear_bump_kick * 1.7) * dt
	var pitch_acc := 82.0 * (target_pitch - _pitch) - 11.4 * _pitch_vel
	_pitch_vel += pitch_acc * dt
	_pitch = clampf(_pitch + _pitch_vel * dt, -0.60, 0.60)

	# 5. Roll (cross-slope + corner lean + stopped left foot lean)
	var stop_lean := rider_pose.stop_lean_rad if rider_pose != null else 0.0
	var target_roll := clampf(atan2(right_h - left_h, _track_width), -0.26, 0.26)
	_roll = lerp_angle(_roll, target_roll + _lean + stop_lean, 1.0 - exp(-8.5 * dt))

	visuals.rotation.x = _pitch
	visuals.rotation.z = _roll
	visuals.position.y = _suspension_y

	# Export signed vertical suspension jolt for subtle rider body absorption!
	_susp_jolt = clampf(_chassis_vel_y * 0.45 + (_fork_comp + _swing_comp) * 0.85, -0.35, 0.35)

	# Drive visual wheel / fork / swingarm travel on BOTH skeletal and segmented GLB bikes!
	if rig != null:
		rig.apply_suspension(_fork_comp, _swing_comp)


## Samples true contact height under a single tire: physics raycast (bridges, terrain, boulders)
## + visible road stones + deterministic world-space gravel/dirt/riverbed micro-undulations.
func _sample_wheel_ground(at: Vector3) -> float:
	var h := _ground_height(at)
	var space := get_world_3d().direct_space_state
	if space != null:
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(at.x, at.y + 1.35, at.z),
			Vector3(at.x, at.y - 1.65, at.z)
		)
		q.collision_mask = 1
		var hit := space.intersect_ray(q)
		if not hit.is_empty():
			var hp: Vector3 = hit["position"]
			if hp.y > h - 0.15:
				h = hp.y

	# Add visible road stone bumps so rolling over any trail stone kicks front then rear!
	if region != null:
		h += region.get_bump_height(at.x, at.z)
	elif road != null and road.has_method("sample_stone_bump"):
		h += float(road.sample_stone_bump(at.x, at.z))

	# Add world-space surface roughness (same (x,z) hits front first, then rear!)
	h += _surface_micro_bump(at.x, at.z)
	return h


## Deterministic world-space surface undulations (washboard, gravel stones, riverbed cobbles).
## Because this depends on world (x, z) rather than time, the front tire hits each bump
## first and the rear tire hits the exact same bump wheelbase/speed seconds later!
func _surface_micro_bump(x: float, z: float) -> float:
	var amp := lerpf(0.0015, 0.052, current_surface.bumpiness)
	if in_water:
		amp = maxf(amp, 0.055)
	if amp < 0.004:
		return 0.0
	var w1 := sin(x * 1.45 + z * 1.95) * cos(x * 0.85 - z * 1.35)
	var w2 := sin(x * 3.10 - z * 2.75) * 0.45
	# Occasional sharper cobble peaks so dirt & gravel feel lively under the forks!
	var cobble := pow(maxf(0.0, sin(x * 2.3 + z * 2.1) * sin(x * 1.7 - z * 2.9)), 3.0) * 1.85
	return (w1 * 0.55 + w2 * 0.30 + cobble) * amp

func _hit_wall() -> bool:
	for i in get_slide_collision_count():
		if get_slide_collision(i).get_normal().y < 0.42:
			return true
	return false

func _ground_height(at: Vector3) -> float:
	if region != null:
		return region.get_terrain_height(at.x, at.z)
	if terrain != null and terrain.has_method("mesh_height_at"):
		return float(terrain.mesh_height_at(at.x, at.z))
	return global_position.y

func _stop_all_particles() -> void:
	for p in [_splash, _splash_wing_l, _splash_wing_r, _water_mist, _dust, _gravel, _snow_spray, _breath_puff]:
		if p != null and is_instance_valid(p):
			p.emitting = false
	_splash_fan_intensity = 0.0
	if _splash_fan_l != null:
		_splash_fan_l.visible = false
	if _splash_fan_r != null:
		_splash_fan_r.visible = false

func _update_water_and_snow_fx(delta: float, forward: Vector3) -> void:
	var spd := absf(speed)
	var depth := current_surface.water_depth if in_water else 0.0

	# 1. River ford wake ripples, twin outward V-fan tire curtains, rooster tail, and sunlit mist.
	if in_water:
		_wet_timer = 6.5
		var target_wake := clampf(depth * 0.50 + clampf(spd / 8.5, 0.0, 1.0) * 0.72, 0.25, 1.0)
		_wake_strength = lerpf(_wake_strength, target_wake, 1.0 - exp(-9.0 * delta))
	else:
		_wet_timer = maxf(0.0, _wet_timer - delta)
		_wake_strength = lerpf(_wake_strength, 0.0, 1.0 - exp(-3.5 * delta))

	if region != null:
		if _wake_strength > 0.01:
			region.set_water_wake(global_position + forward * 0.35, _wake_strength)
		else:
			region.set_water_wake(Vector3(0.0, -999.0, 0.0), 0.0)

	var speed_n := clampf(spd / 13.5, 0.0, 1.0)
	var depth_n := clampf(depth * 1.45, 0.45, 1.0)
	var ford_kick := clampf(speed_n * depth_n, 0.0, 1.0)

	# Rear rooster tail (continues flinging wet droplets briefly after exiting the crossing).
	if _splash != null:
		_splash.emitting = (in_water and spd > 0.75) or (_wet_timer > 4.4 and spd > 3.2)
		_splash.initial_velocity_min = lerpf(2.0, 4.8, ford_kick)
		_splash.initial_velocity_max = lerpf(3.4, 8.2, ford_kick)

	# Twin outward V-fan water curtains blasting cleanly left & right off the front tire!
	var wing_emit := in_water and spd > 1.15
	for wing: CPUParticles3D in [_splash_wing_l, _splash_wing_r]:
		if wing != null:
			wing.emitting = wing_emit
			wing.initial_velocity_min = lerpf(2.2, 5.0, ford_kick)
			wing.initial_velocity_max = lerpf(3.8, 7.6, ford_kick)

	# Sunlit billowing mist cloud hanging behind fast crossings.
	if _water_mist != null:
		_water_mist.emitting = in_water and spd > 3.0
		_water_mist.initial_velocity_min = lerpf(1.2, 3.2, ford_kick)
		_water_mist.initial_velocity_max = lerpf(2.2, 5.2, ford_kick)

	# Sculpted Studio Ghibli animated water-sheet wings peeling outward from the front tire.
	var target_fan := clampf((spd - 1.4) / 8.5, 0.0, 1.0) * depth_n if in_water else 0.0
	_splash_fan_intensity = lerpf(_splash_fan_intensity, target_fan, 1.0 - exp(-10.0 * delta))
	var show_fans := _splash_fan_intensity > 0.03
	if _splash_fan_mat != null:
		_splash_fan_mat.set_shader_parameter("intensity", _splash_fan_intensity)
		_splash_fan_mat.set_shader_parameter("scroll_speed", lerpf(2.8, 6.2, speed_n))
	var fan_scale := Vector3(
		lerpf(0.35, 1.25, _splash_fan_intensity),
		lerpf(0.30, 1.18, _splash_fan_intensity),
		lerpf(0.45, 1.25, _splash_fan_intensity)
	)
	if _splash_fan_l != null:
		_splash_fan_l.visible = show_fans
		_splash_fan_l.scale = fan_scale
	if _splash_fan_r != null:
		_splash_fan_r.visible = show_fans
		_splash_fan_r.scale = fan_scale

	# 2. Rear-wheel powder snow spray.
	if _snow_spray != null:
		var snow_kick := clampf((spd - 1.2) / 10.0, 0.0, 1.0)
		var deep_mul := 1.35 if current_surface.type == SurfaceSample.Type.DEEP_SNOW else 1.0
		_snow_spray.emitting = in_snow and spd > 1.2
		_snow_spray.initial_velocity_min = lerpf(0.8, 2.4, snow_kick) * deep_mul
		_snow_spray.initial_velocity_max = lerpf(1.8, 4.5, snow_kick) * deep_mul

	# 3. Terrain-conforming tire tracks in snow OR brief wet tracks right after fording.
	if snow_trail != null and is_instance_valid(snow_trail):
		if (in_snow or (_wet_timer > 0.2 and not in_water)) and spd > 0.4:
			var yaw := rotation.y
			var right := Vector3(cos(yaw), 0.0, -sin(yaw))
			var rear_world := global_position - forward * 0.72
			rear_world.y = _ground_height(rear_world)
			if in_snow:
				var deep := current_surface.type == SurfaceSample.Type.DEEP_SNOW
				var rut_col := Color(0.68, 0.76, 0.86) if deep else Color(0.75, 0.81, 0.88)
				var rut_alpha := 0.56 if deep else 0.42
				snow_trail.add_sample(rear_world, right, rut_col, rut_alpha)
			else:
				var wet_alpha := clampf(_wet_timer / 6.5, 0.0, 1.0) * 0.42
				snow_trail.add_sample(rear_world, right, Color(0.32, 0.26, 0.20), wet_alpha)
		else:
			snow_trail.break_strip()

	# 4. Cozy cold-air breath puffs when stopped or creeping slowly in freezing mountain air.
	if _breath_puff != null:
		var cold := ambient_temp_c < 3.5 or in_snow or (region != null and region.snow_cover > 0.25)
		_breath_puff.emitting = cold and spd < 2.2 and not camp_locked and (rider == null or rider.visible)

func _update_track_debris() -> void:
	var dry_ground := not in_water and not in_snow
	var moving := dry_ground and absf(speed) > 1.6
	var kick := clampf((absf(speed) - 1.6) / 10.0, 0.0, 1.0)
	if _dust:
		_dust.emitting = moving
		_dust.initial_velocity_min = lerpf(0.4, 1.6, kick)
		_dust.initial_velocity_max = lerpf(1.2, 3.4, kick)
	if _gravel:
		var loose := on_track or current_surface.type == SurfaceSample.Type.GRAVEL
		_gravel.emitting = moving and loose and absf(speed) > 4.0
		_gravel.initial_velocity_min = lerpf(1.2, 2.4, kick)
		_gravel.initial_velocity_max = lerpf(2.2, 4.8, kick)

func _make_dust() -> CPUParticles3D:
	var dust := CPUParticles3D.new()
	dust.name = "TrackDust"
	dust.emitting = false
	dust.amount = 48
	dust.lifetime = 1.15
	dust.preprocess = 0.0
	dust.randomness = 0.45
	dust.direction = Vector3(0.0, 0.55, 1.0)
	dust.spread = 34.0
	dust.gravity = Vector3(0.0, -0.35, 0.0)
	dust.damping_min = 0.6
	dust.damping_max = 1.4
	dust.scale_amount_min = 0.10
	dust.scale_amount_max = 0.30
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
	fade.colors = PackedColorArray([
		Color(0.78, 0.66, 0.46, 0.0),
		Color(0.76, 0.64, 0.44, 0.34),
		Color(0.72, 0.62, 0.46, 0.0),
	])
	dust.color_ramp = fade
	var mesh := SphereMesh.new()
	mesh.radius = 0.15
	mesh.height = 0.24
	mesh.radial_segments = 6
	mesh.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.80, 0.68, 0.48, 0.55)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mesh.material = mat
	dust.mesh = mesh
	dust.position = Vector3(0.0, 0.28, 0.85)
	dust.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(dust)
	return dust

func _make_gravel() -> CPUParticles3D:
	var gravel := CPUParticles3D.new()
	gravel.name = "TrackGravel"
	gravel.emitting = false
	gravel.amount = 18
	gravel.lifetime = 0.42
	gravel.randomness = 0.55
	gravel.explosiveness = 0.05
	gravel.direction = Vector3(0.0, 0.9, 1.0)
	gravel.spread = 46.0
	gravel.gravity = Vector3(0.0, -11.0, 0.0)
	gravel.scale_amount_min = 0.035
	gravel.scale_amount_max = 0.09
	var mesh := BoxMesh.new()
	mesh.size = Vector3(0.08, 0.05, 0.07)
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.55, 0.44, 0.30)
	mat.roughness = 1.0
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	mesh.material = mat
	gravel.mesh = mesh
	gravel.position = Vector3(0.0, 0.22, 0.78)
	gravel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(gravel)
	return gravel

func _make_droplet_texture() -> ImageTexture:
	var size := 48
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var cx := float(size - 1) * 0.5
	for y in size:
		var ny := (float(y) - cx) / cx # -1 top tip .. +1 bottom rounded head
		for x in size:
			var nx := (float(x) - cx) / cx
			# Teardrop taper: sleek narrow tail at top, plump round droplet near bottom.
			var width_mul := lerpf(0.38, 1.0, smoothstep(-1.0, 0.45, ny))
			var sx := nx / maxf(width_mul, 0.25)
			var sy := (ny - 0.12) * 1.08
			var r := sqrt(sx * sx + sy * sy)
			var a := clampf(1.0 - smoothstep(0.32, 0.96, r), 0.0, 1.0)
			var core := clampf(1.0 - smoothstep(0.0, 0.65, r), 0.0, 1.0)
			var col := Color(0.80, 0.95, 1.0).lerp(Color(1.0, 1.0, 1.0), core)
			img.set_pixel(x, y, Color(col.r, col.g, col.b, a))
	return ImageTexture.create_from_image(img)


func _make_mist_texture() -> ImageTexture:
	var size := 48
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var cx := float(size - 1) * 0.5
	for y in size:
		for x in size:
			var dx := (float(x) - cx) / cx
			var dy := (float(y) - cx) / cx
			var r := sqrt(dx * dx + dy * dy)
			var a := pow(clampf(1.0 - r, 0.0, 1.0), 1.8)
			img.set_pixel(x, y, Color(0.95, 0.99, 1.0, a))
	return ImageTexture.create_from_image(img)


func _make_water_droplet_material(alpha_mul: float = 0.92) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _droplet_tex
	mat.albedo_color = Color(0.92, 0.98, 1.0, alpha_mul)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	return mat


func _make_crossed_droplet_mesh(w: float, h: float, alpha_mul: float = 0.92) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var hw := w * 0.5
	var hh := h * 0.5
	# Two perpendicular quads around Y so velocity-aligned streaks stay crisp from all 360° angles.
	for plane_i in range(2):
		var a := Vector3(-hw, -hh, 0.0) if plane_i == 0 else Vector3(0.0, -hh, -hw)
		var b := Vector3(hw, -hh, 0.0) if plane_i == 0 else Vector3(0.0, -hh, hw)
		var c := Vector3(hw, hh, 0.0) if plane_i == 0 else Vector3(0.0, hh, hw)
		var d := Vector3(-hw, hh, 0.0) if plane_i == 0 else Vector3(0.0, hh, -hw)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(a)
		st.set_uv(Vector2(1.0, 1.0)); st.add_vertex(b)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(c)
		st.set_uv(Vector2(0.0, 1.0)); st.add_vertex(a)
		st.set_uv(Vector2(1.0, 0.0)); st.add_vertex(c)
		st.set_uv(Vector2(0.0, 0.0)); st.add_vertex(d)
	var mesh := st.commit()
	mesh.surface_set_material(0, _make_water_droplet_material(alpha_mul))
	return mesh


## High-arc rear tire rooster tail shooting cleanly up & back behind the tail plate.
func _make_splash() -> CPUParticles3D:
	var splash := CPUParticles3D.new()
	splash.name = "FordRoosterTail"
	splash.emitting = false
	splash.amount = 108
	splash.lifetime = 0.54
	splash.randomness = 0.32
	splash.direction = Vector3(0.0, 0.80, 1.15).normalized()
	splash.spread = 22.0
	splash.initial_velocity_min = 2.2
	splash.initial_velocity_max = 6.2
	splash.gravity = Vector3(0.0, -11.2, 0.0)
	splash.damping_min = 0.25
	splash.damping_max = 0.65
	splash.particle_flag_align_y = true
	splash.scale_amount_min = 0.50
	splash.scale_amount_max = 1.15
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	ramp.colors = PackedColorArray([
		Color(0.76, 0.94, 1.0, 0.95),
		Color(0.97, 0.99, 1.0, 0.92),
		Color(0.90, 0.97, 1.0, 0.60),
		Color(0.86, 0.95, 1.0, 0.0),
	])
	splash.color_ramp = ramp
	splash.mesh = _make_crossed_droplet_mesh(0.085, 0.24, 0.92)
	splash.position = Vector3(0.0, 0.14, 0.72)
	splash.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(splash)
	return splash


## Twin angled left/right V-fan water curtains blasting cleanly OUTWARD from the front tire.
func _make_water_wing(side: float) -> CPUParticles3D:
	var wing := CPUParticles3D.new()
	wing.name = "FordWaterWingL" if side < 0.0 else "FordWaterWingR"
	wing.emitting = false
	wing.amount = 124
	wing.lifetime = 0.52
	wing.randomness = 0.28
	wing.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	wing.emission_box_extents = Vector3(0.04, 0.06, 0.14)
	# Crisp outward V-angle: strongly sideways away from the tire, arcing upward & slightly back!
	wing.direction = Vector3(side * 1.18, 0.72, 0.34).normalized()
	wing.spread = 17.5
	wing.initial_velocity_min = 2.4
	wing.initial_velocity_max = 6.4
	wing.gravity = Vector3(0.0, -11.8, 0.0)
	wing.damping_min = 0.35
	wing.damping_max = 0.85
	wing.particle_flag_align_y = true
	wing.scale_amount_min = 0.55
	wing.scale_amount_max = 1.25
	var sc := Curve.new()
	sc.add_point(Vector2(0.0, 0.42))
	sc.add_point(Vector2(0.32, 1.18))
	sc.add_point(Vector2(1.0, 0.50))
	wing.scale_amount_curve = sc
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.20, 0.74, 1.0])
	ramp.colors = PackedColorArray([
		Color(0.74, 0.93, 0.99, 0.96),
		Color(0.98, 1.0, 1.0, 0.94),
		Color(0.92, 0.98, 1.0, 0.58),
		Color(0.88, 0.96, 1.0, 0.0),
	])
	wing.color_ramp = ramp
	wing.mesh = _make_crossed_droplet_mesh(0.095, 0.25, 0.94)
	wing.position = Vector3(side * 0.11, 0.14, -0.74)
	wing.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(wing)
	return wing


## Sunlit fine mist plume drifting outward & behind fast water crossings.
func _make_water_mist() -> CPUParticles3D:
	var mist := CPUParticles3D.new()
	mist.name = "FordWaterMist"
	mist.emitting = false
	mist.amount = 46
	mist.lifetime = 0.76
	mist.randomness = 0.45
	mist.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	mist.emission_box_extents = Vector3(0.42, 0.12, 0.55)
	mist.direction = Vector3(0.0, 0.55, 0.85).normalized()
	mist.spread = 52.0
	mist.initial_velocity_min = 1.4
	mist.initial_velocity_max = 3.8
	mist.gravity = Vector3(0.0, -2.0, 0.0)
	mist.damping_min = 1.0
	mist.damping_max = 2.0
	mist.scale_amount_min = 0.35
	mist.scale_amount_max = 0.85
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.28, 1.0])
	ramp.colors = PackedColorArray([
		Color(0.94, 0.99, 1.0, 0.0),
		Color(0.96, 0.99, 1.0, 0.42),
		Color(0.92, 0.97, 1.0, 0.0),
	])
	mist.color_ramp = ramp
	var mesh := QuadMesh.new()
	mesh.size = Vector2(0.68, 0.68)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = _mist_tex
	mat.albedo_color = Color(0.95, 0.99, 1.0, 0.65)
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mesh.material = mat
	mist.mesh = mesh
	mist.position = Vector3(0.0, 0.24, -0.18)
	mist.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mist)
	return mist


## Sculpted twin Ghibli curved water-wing ribbons peeling outward left & right off the front tire.
func _build_splash_fans() -> void:
	var sh := load("res://Scripts/Shaders/water_splash_fan.gdshader") as Shader
	if sh == null:
		return
	_splash_fan_mat = ShaderMaterial.new()
	_splash_fan_mat.shader = sh
	_splash_fan_mat.set_shader_parameter("intensity", 0.0)
	_splash_fan_l = _create_splash_fan_mesh(-1.0)
	_splash_fan_r = _create_splash_fan_mesh(1.0)


func _create_splash_fan_mesh(side: float) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs_u := 10
	var segs_v := 6
	var grid: Array = []
	for iu in range(segs_u + 1):
		var u := float(iu) / float(segs_u) # 0 = front leading crest -> 1 = rear trailing edge
		var row: Array[Vector3] = []
		for iv in range(segs_v + 1):
			var v := float(iv) / float(segs_v) # 0 = tire water contact -> 1 = outer curling crest
			# Parabolic wave wing: peels sharply outward (±X), rises cleanly then curls over at v -> 1!
			var x := side * (0.06 + v * (0.58 + u * 0.56))
			var y := 0.03 + sin(v * PI * 0.72) * (0.42 + u * 0.34) - v * v * 0.14
			var z := -0.05 + u * (0.52 + v * 0.48) + v * 0.16
			row.append(Vector3(x, y, z))
		grid.append(row)

	for iu in range(segs_u):
		var u0 := float(iu) / float(segs_u)
		var u1 := float(iu + 1) / float(segs_u)
		for iv in range(segs_v):
			var v0 := float(iv) / float(segs_v)
			var v1 := float(iv + 1) / float(segs_v)
			var p00: Vector3 = (grid[iu] as Array)[iv]
			var p10: Vector3 = (grid[iu + 1] as Array)[iv]
			var p01: Vector3 = (grid[iu] as Array)[iv + 1]
			var p11: Vector3 = (grid[iu + 1] as Array)[iv + 1]
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v0)); st.add_vertex(p10)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v0)); st.add_vertex(p00)
			st.set_uv(Vector2(u1, v1)); st.add_vertex(p11)
			st.set_uv(Vector2(u0, v1)); st.add_vertex(p01)
	st.generate_normals()

	var mi := MeshInstance3D.new()
	mi.name = "SplashFanL" if side < 0.0 else "SplashFanR"
	mi.mesh = st.commit()
	mi.material_override = _splash_fan_mat
	mi.position = Vector3(0.0, 0.08, -0.74)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.visible = false
	add_child(mi)
	return mi

func _make_snow_spray() -> CPUParticles3D:
	var spray := CPUParticles3D.new()
	spray.name = "SnowSpray"
	spray.emitting = false
	spray.amount = 46
	spray.lifetime = 0.75
	spray.randomness = 0.45
	spray.direction = Vector3(0.0, 0.65, 1.0)
	spray.spread = 38.0
	spray.gravity = Vector3(0.0, -4.8, 0.0)
	spray.damping_min = 0.4
	spray.damping_max = 1.0
	spray.scale_amount_min = 0.07
	spray.scale_amount_max = 0.22
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([
		Color(0.96, 0.98, 1.0, 0.0),
		Color(0.95, 0.97, 1.0, 0.75),
		Color(0.88, 0.93, 0.98, 0.0),
	])
	spray.color_ramp = fade
	var mesh := SphereMesh.new()
	mesh.radius = 0.11
	mesh.height = 0.20
	mesh.radial_segments = 6
	mesh.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.96, 0.98, 1.0, 0.82)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mesh.material = mat
	spray.mesh = mesh
	spray.position = Vector3(0.0, 0.24, 0.84)
	spray.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(spray)
	return spray

func _make_breath_puff() -> CPUParticles3D:
	var puff := CPUParticles3D.new()
	puff.name = "ColdBreath"
	puff.emitting = false
	puff.amount = 6
	puff.lifetime = 1.4
	puff.explosiveness = 0.15
	puff.randomness = 0.35
	puff.direction = Vector3(0.12, 0.45, -0.85)
	puff.spread = 22.0
	puff.initial_velocity_min = 0.18
	puff.initial_velocity_max = 0.36
	puff.gravity = Vector3(0.0, 0.12, 0.0)
	puff.scale_amount_min = 0.05
	puff.scale_amount_max = 0.16
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.30, 1.0])
	fade.colors = PackedColorArray([
		Color(0.96, 0.98, 1.0, 0.0),
		Color(0.95, 0.98, 1.0, 0.32),
		Color(0.95, 0.98, 1.0, 0.0),
	])
	puff.color_ramp = fade
	var mesh := SphereMesh.new()
	mesh.radius = 0.09
	mesh.height = 0.18
	mesh.radial_segments = 6
	mesh.rings = 2
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.98, 1.0, 0.45)
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mesh.material = mat
	puff.mesh = mesh
	puff.position = Vector3(0.0, 1.44, -0.10)
	puff.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(puff)
	return puff
