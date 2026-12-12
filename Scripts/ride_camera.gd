extends Camera3D

## Smooth GTA-style 360-degree orbit & chase camera, plus a freeze-frame photo mode.
## Hold Left or Right Mouse Button and drag to orbit 360° around the bike & rider at
## any time (stopped or riding), scroll wheel to zoom in/out, double-click to recenter.

signal photo_saved(path: String)
signal capture_started
signal capture_finished
signal view_changed(label: String)

@export var distance: float = 2.45
@export var height: float = 1.38
@export var lateral: float = -0.85
@export var look_height: float = 1.05
@export var look_ahead: float = 0.35
@export var base_fov: float = 55.0
@export var speed_fov: float = 2.5

## Close back-left first, so the rider and the bike fill the frame on spawn.
const _VIEWS: Array[Dictionary] = [
	{
		"name": "Rider",
		"distance": 2.45,
		"height": 1.38,
		"lateral": -0.85,
		"look_height": 1.05,
		"look_ahead": 0.35,
		"fov": 55.0,
		"cockpit": false,
	},
	{
		"name": "Follow",
		"distance": 3.55,
		"height": 1.52,
		"lateral": 0.25,
		"look_height": 0.98,
		"look_ahead": 0.15,
		"fov": 50.0,
		"cockpit": false,
	},
	{
		"name": "Cockpit",
		"distance": 0.0,
		"height": 1.56,
		"lateral": 0.0,
		"look_height": 1.20,
		"look_ahead": 4.2,
		"fov": 64.0,
		"cockpit": true,
	},
]

var target: Node3D
var photo_active: bool = false
var camp_active: bool = false
var view_index: int = 0
var screenshot_prefix: String = "ride"

var _is_cockpit: bool = false
var _smooth: Vector3 = Vector3.ZERO
var _initialized: bool = false

# Free 360° GTA-style ride orbit state
var _free_orbit_active: bool = false
var _free_dragging: bool = false
var _free_yaw: float = 0.0       # world yaw around bike
var _free_pitch: float = 0.22    # elevation angle (rad)
var _free_radius: float = 3.0    # zoom distance (1.6 m .. 8.5 m)
var _free_idle_timer: float = 0.0

# Photo & camp orbit state
var _orbit_yaw: float = 0.0
var _orbit_pitch: float = 0.16
var _orbit_radius: float = 9.0
var _photo_focus: Vector3 = Vector3.ZERO
var _camp_focus: Vector3 = Vector3.ZERO
var _camp_orbit_angle: float = 0.6
var _dragging: bool = false

func _ready() -> void:
	current = true
	near = 0.06
	far = 15000.0
	_apply_view(_VIEWS[view_index])

func setup(t: Node3D) -> void:
	target = t
	_initialized = false
	_free_orbit_active = false
	_sync_rider_visibility()

func set_camp_focus(active: bool, focus_pos: Vector3) -> void:
	camp_active = active
	_camp_focus = focus_pos
	_initialized = false
	_free_orbit_active = false
	if active and target != null:
		_camp_orbit_angle = target.global_rotation.y + 0.65
	_sync_rider_visibility()

func _process(delta: float) -> void:
	if photo_active:
		_update_photo(delta)
	elif camp_active:
		_update_camp(delta)
	elif _is_cockpit:
		_update_cockpit(delta)
	else:
		_update_chase(delta)

func _update_camp(delta: float) -> void:
	_camp_orbit_angle += delta * 0.10
	var radius := 7.6
	var h := 2.4 + sin(_camp_orbit_angle * 1.4) * 0.25
	var desired := _camp_focus + Vector3(sin(_camp_orbit_angle) * radius, h, cos(_camp_orbit_angle) * radius)
	if not _initialized:
		_smooth = desired
		_initialized = true
	else:
		_smooth = _smooth.lerp(desired, 1.0 - exp(-3.5 * delta))
	global_position = _smooth
	if global_position.distance_to(_camp_focus) > 0.2:
		look_at(_camp_focus, Vector3.UP)
	fov = lerpf(fov, 48.0, 1.0 - exp(-3.0 * delta))

func _update_cockpit(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var anchor: Node3D = target
	if target is BikeController and (target as BikeController).visuals != null:
		anchor = (target as BikeController).visuals
	var eye_local := Vector3(0.0, 1.56, 0.06)
	var look_local := Vector3(0.0, 1.16, -3.2)
	var desired := anchor.to_global(eye_local)
	var look := anchor.to_global(look_local)
	if not _initialized:
		_smooth = desired
		_initialized = true
	else:
		_smooth = _smooth.lerp(desired, 1.0 - exp(-18.0 * delta))
	global_position = _smooth
	if global_position.distance_to(look) > 0.1:
		look_at(look, Vector3.UP)
	var sf := 0.0
	if target.has_method("speed_kmh"):
		sf = clampf(target.speed_kmh() / 65.0, 0.0, 1.0)
	fov = lerpf(fov, base_fov + speed_fov * 1.5 * sf, 1.0 - exp(-5.0 * delta))

func _update_chase(delta: float) -> void:
	if target == null or not is_instance_valid(target):
		return
	var yaw := target.global_rotation.y
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var focus := target.global_position + Vector3(0.0, look_height, 0.0)

	var bike_speed_kmh := 0.0
	if target.has_method("speed_kmh"):
		bike_speed_kmh = float(target.speed_kmh())

	# GTA-style auto-recenter: when riding forward and not dragging for 2.2 s,
	# gently drift back behind the bike; when stopped, stay wherever you orbited!
	if _free_orbit_active and not _free_dragging:
		if bike_speed_kmh > 7.5:
			_free_idle_timer += delta
			if _free_idle_timer > 2.2:
				var behind_yaw := atan2(-forward.x, -forward.z)
				_free_yaw = lerp_angle(_free_yaw, behind_yaw, 1.0 - exp(-2.4 * delta))
				_free_pitch = lerpf(_free_pitch, 0.24, 1.0 - exp(-2.4 * delta))
				if absf(angle_difference(_free_yaw, behind_yaw)) < 0.04:
					_free_orbit_active = false
		else:
			_free_idle_timer = 0.0

	var desired: Vector3
	var look: Vector3
	if _free_orbit_active:
		var offset := Vector3(
			cos(_free_pitch) * sin(_free_yaw),
			sin(_free_pitch),
			cos(_free_pitch) * cos(_free_yaw)
		) * _free_radius
		desired = focus + offset
		look = focus
	else:
		var behind := -forward * distance
		desired = target.global_position + behind + right * lateral + Vector3(0.0, height, 0.0)
		look = target.global_position + forward * look_ahead + Vector3(0.0, look_height, 0.0)

	# Pull the camera in if terrain is between it and the bike.
	var from := target.global_position + Vector3(0.0, 0.95, 0.0)
	var space := get_world_3d().direct_space_state
	if space != null:
		var query := PhysicsRayQueryParameters3D.create(from, desired)
		query.collision_mask = 1
		var hit := space.intersect_ray(query)
		if not hit.is_empty():
			var dir := (from - desired).normalized()
			desired = hit["position"] + dir * 0.45

	var follow_rate := 16.0 if _free_orbit_active else 7.5
	if not _initialized:
		_smooth = desired
		_initialized = true
	else:
		_smooth = _smooth.lerp(desired, 1.0 - exp(-follow_rate * delta))

	global_position = _smooth
	if global_position.distance_to(look) > 0.15:
		look_at(look, Vector3.UP)

	var sf := clampf(bike_speed_kmh / 65.0, 0.0, 1.0)
	var target_fov := base_fov + speed_fov * sf
	fov = lerpf(fov, target_fov, 1.0 - exp(-4.0 * delta))

func _update_photo(delta: float) -> void:
	var offset := Vector3(
		cos(_orbit_pitch) * sin(_orbit_yaw),
		sin(_orbit_pitch),
		cos(_orbit_pitch) * cos(_orbit_yaw)
	) * _orbit_radius
	global_position = _photo_focus + offset
	if global_position.distance_to(_photo_focus) > 0.2:
		look_at(_photo_focus, Vector3.UP)
	fov = lerpf(fov, 52.0, 1.0 - exp(-6.0 * delta))

func _enter_free_orbit() -> void:
	if _free_orbit_active or target == null or not is_instance_valid(target):
		return
	var focus := target.global_position + Vector3(0.0, look_height, 0.0)
	var to_cam := global_position - focus
	_free_radius = clampf(to_cam.length(), 1.6, 8.5)
	if to_cam.length() > 0.1:
		_free_yaw = atan2(to_cam.x, to_cam.z)
		_free_pitch = clampf(asin(clampf(to_cam.y / to_cam.length(), -1.0, 1.0)), -0.25, 1.15)
	_free_orbit_active = true
	_free_idle_timer = 0.0

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("cycle_camera") and not photo_active and not camp_active:
		_free_orbit_active = false
		_free_dragging = false
		_cycle_view()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("photo_mode"):
		_set_photo(not photo_active)
		get_viewport().set_input_as_handled()
		return

	if photo_active:
		if event.is_action_pressed("ui_cancel"):
			_set_photo(false)
			get_viewport().set_input_as_handled()
			return
		if event.is_action_pressed("photo_capture"):
			capture()
			get_viewport().set_input_as_handled()
			return
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
				_dragging = mb.pressed
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_orbit_radius = maxf(1.8, _orbit_radius - 0.8)
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_orbit_radius = minf(28.0, _orbit_radius + 0.8)
		elif event is InputEventMouseMotion and _dragging:
			var mm := event as InputEventMouseMotion
			_orbit_yaw -= mm.relative.x * 0.006
			_orbit_pitch = clampf(_orbit_pitch - mm.relative.y * 0.004, -0.45, 1.3)
		return

	# GTA-style free 360° orbit & zoom during normal riding or stopped!
	if not camp_active and not _is_cockpit:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT or mb.button_index == MOUSE_BUTTON_RIGHT:
				if mb.pressed and mb.double_click:
					_free_orbit_active = false
					_free_dragging = false
				else:
					_free_dragging = mb.pressed
					if mb.pressed:
						_enter_free_orbit()
						_free_idle_timer = 0.0
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
				_enter_free_orbit()
				_free_radius = maxf(1.55, _free_radius - 0.35)
				_free_idle_timer = 0.0
			elif mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_enter_free_orbit()
				_free_radius = minf(8.5, _free_radius + 0.35)
				_free_idle_timer = 0.0
		elif event is InputEventMouseMotion and _free_dragging:
			var mm := event as InputEventMouseMotion
			_enter_free_orbit()
			_free_yaw -= mm.relative.x * 0.0065
			_free_pitch = clampf(_free_pitch + mm.relative.y * 0.0048, -0.22, 1.15)
			_free_idle_timer = 0.0

func _set_photo(active: bool) -> void:
	if target == null or not is_instance_valid(target):
		return
	photo_active = active
	if active:
		_photo_focus = _camp_focus if camp_active else (target.global_position + Vector3(0.0, 0.95, 0.0))
		var to_cam := global_position - _photo_focus
		_orbit_radius = clampf(to_cam.length(), 2.2, 26.0)
		if to_cam.length() > 0.1:
			_orbit_yaw = atan2(to_cam.x, to_cam.z)
			_orbit_pitch = clampf(asin(clampf(to_cam.y / to_cam.length(), -1.0, 1.0)), -0.45, 1.2)
	else:
		_initialized = false
	if target is BikeController:
		target.photo_locked = active
	_sync_rider_visibility()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _cycle_view() -> void:
	view_index = (view_index + 1) % _VIEWS.size()
	_apply_view(_VIEWS[view_index])
	_initialized = false
	_sync_rider_visibility()
	view_changed.emit("Camera  ·  " + String(_VIEWS[view_index]["name"]))

func _apply_view(v: Dictionary) -> void:
	distance = float(v["distance"])
	height = float(v["height"])
	lateral = float(v["lateral"])
	look_height = float(v["look_height"])
	look_ahead = float(v["look_ahead"])
	base_fov = float(v["fov"])
	_is_cockpit = bool(v.get("cockpit", false))

func _sync_rider_visibility() -> void:
	if target is BikeController:
		var bc := target as BikeController
		var hide_head := _is_cockpit and not photo_active and not camp_active
		if bc.rider != null and is_instance_valid(bc.rider):
			bc.rider.visible = not camp_active
		if bc.rider_pose != null and is_instance_valid(bc.rider_pose):
			bc.rider_pose.set_head_hidden(hide_head)

func capture() -> void:
	var dir := "user://screenshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(dir))
	var stamp := Time.get_datetime_string_from_system().replace(":", "-")
	var prefix := screenshot_prefix if not screenshot_prefix.is_empty() else "ride"
	var path := "%s/%s_%s.png" % [dir, prefix, stamp]
	capture_started.emit()
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	if img != null:
		img.save_png(path)
		print("Saved photo: ", ProjectSettings.globalize_path(path))
		photo_saved.emit(path)
	capture_finished.emit()
