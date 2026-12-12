class_name GameSession
extends Node3D

## Location-agnostic ride session coordinator.
## Loads any LocationDefinition into a WorldRegion, then spawns the bike,
## chase/photo camera, and HUD wired cleanly to that region.

const BIKE_SCENE := preload("res://Scenes/Bike.tscn")
const CAMERA_SCRIPT := preload("res://Scripts/ride_camera.gd")
const HUD_SCRIPT := preload("res://Scripts/hud.gd")

@export var initial_location_id: String = "hanle"

var current_location: LocationDefinition
var loadout: RiderLoadout = RiderLoadout.default_loadout()
var region: WorldRegion
var bike: BikeController
var ride_cam: Camera3D
var hud: CanvasLayer
var atmosphere: AtmosphereController
var snow_mode: SnowModeController
var snow_trail: SnowTrail
var luggage_mgr: LuggageManager
var camp_mgr: CampManager
var soundscape: SoundscapeManager

var _announced_empty: bool = false
var _was_fording: bool = false
var _was_in_snow: bool = false
var _gear_preset_idx: int = 0


func _ready() -> void:
	InputSetup.ensure()
	load_location(initial_location_id)


func load_location(location_id: String) -> void:
	var loc_def := LocationRegistry.get_by_id(location_id)
	load_location_definition(loc_def)


func load_location_definition(loc_def: LocationDefinition) -> void:
	if loc_def == null:
		push_error("GameSession: cannot load null LocationDefinition")
		return

	_teardown_session()
	current_location = loc_def
	_announced_empty = false
	_was_fording = false
	_was_in_snow = false

	region = _instantiate_region(loc_def)
	if region == null:
		push_error("GameSession: failed to instantiate region for location '%s'" % loc_def.id)
		return
	add_child(region)
	region.build_region(loc_def)

	_spawn_bike()
	_setup_camera()
	_setup_hud()
	_setup_atmosphere()
	_setup_snow_mode()
	_setup_luggage()
	_setup_camp()
	_setup_soundscape()


func _teardown_session() -> void:
	for node in [soundscape, camp_mgr, luggage_mgr, snow_mode, snow_trail, atmosphere, hud, ride_cam, bike, region]:
		if is_instance_valid(node):
			if node.get_parent() == self:
				remove_child(node)
			node.queue_free()
	soundscape = null
	camp_mgr = null
	luggage_mgr = null
	snow_mode = null
	snow_trail = null
	atmosphere = null
	hud = null
	ride_cam = null
	bike = null
	region = null


func _instantiate_region(loc_def: LocationDefinition) -> WorldRegion:
	if loc_def.region_script_path.is_empty():
		return null
	var script_res := load(loc_def.region_script_path)
	if not (script_res is GDScript):
		return null
	var instance: Variant = (script_res as GDScript).new()
	if instance is WorldRegion:
		return instance as WorldRegion
	return null


func _spawn_bike() -> void:
	if loadout == null:
		loadout = RiderLoadout.default_loadout()
	bike = BIKE_SCENE.instantiate() as BikeController
	bike.region = region
	bike.terrain = region.terrain
	bike.road = region.road
	bike.loadout = loadout
	bike.bike_def = BikeRegistry.get_by_id(loadout.bike_id)
	bike.spawn_position = region.get_spawn_position()
	bike.spawn_yaw = region.get_spawn_yaw()
	add_child(bike)
	var motes := LowPoly.ambient_motes(bike, "SunlitMotes")
	motes.position = Vector3(0.0, 3.2, -5.0)
	snow_trail = SnowTrail.new()
	add_child(snow_trail)
	bike.snow_trail = snow_trail
	bike.global_position = bike.spawn_position
	bike.rotation.y = bike.spawn_yaw
	bike.reset_to_spawn()


func _setup_camera() -> void:
	ride_cam = CAMERA_SCRIPT.new()
	ride_cam.name = "RideCamera"
	if current_location != null:
		ride_cam.screenshot_prefix = current_location.screenshot_prefix
	add_child(ride_cam)
	ride_cam.setup(bike)


func _setup_hud() -> void:
	hud = HUD_SCRIPT.new()
	hud.name = "HUD"
	add_child(hud)
	hud.setup(bike, ride_cam)
	if current_location != null and hud.has_method("set_location"):
		hud.set_location(current_location)


func _setup_atmosphere() -> void:
	atmosphere = AtmosphereController.new()
	atmosphere.name = "Atmosphere"
	add_child(atmosphere)
	var default_tod := current_location.default_time_of_day if current_location != null else "golden_hour"
	atmosphere.setup(region, bike, default_tod)
	if hud != null and hud.has_method("show_toast"):
		atmosphere.preset_changed.connect(hud.show_toast)


func _setup_snow_mode() -> void:
	snow_mode = SnowModeController.new()
	snow_mode.name = "SnowMode"
	add_child(snow_mode)
	snow_mode.setup(region, bike, atmosphere, 0)
	if hud != null and hud.has_method("show_toast"):
		snow_mode.weather_changed.connect(hud.show_toast)


func _setup_luggage() -> void:
	luggage_mgr = LuggageManager.new()
	luggage_mgr.name = "LuggageManager"
	add_child(luggage_mgr)
	luggage_mgr.setup(region, bike)
	if hud != null and hud.has_method("show_toast"):
		luggage_mgr.bags_changed.connect(hud.show_toast)


func _setup_camp() -> void:
	camp_mgr = CampManager.new()
	camp_mgr.name = "CampManager"
	add_child(camp_mgr)
	camp_mgr.setup(region, bike, luggage_mgr)
	if hud != null and hud.has_method("show_toast"):
		camp_mgr.camp_message.connect(hud.show_toast)
	if ride_cam != null and ride_cam.has_method("set_camp_focus"):
		camp_mgr.camp_state_changed.connect(ride_cam.set_camp_focus)


func _setup_soundscape() -> void:
	soundscape = SoundscapeManager.new()
	soundscape.name = "Soundscape"
	add_child(soundscape)
	soundscape.setup(region, bike, camp_mgr, snow_mode)
	if hud != null and hud.has_method("show_toast"):
		soundscape.mute_changed.connect(hud.show_toast)


func cycle_bike() -> void:
	if bike == null or (camp_mgr != null and camp_mgr.is_camped):
		return
	var bikes := BikeRegistry.get_all()
	var idx := 0
	for i in bikes.size():
		if bikes[i].id == loadout.bike_id:
			idx = i
			break
	var next_bike := bikes[(idx + 1) % bikes.size()]
	loadout.bike_id = next_bike.id
	bike.rebuild_bike(next_bike, loadout)
	if soundscape != null:
		soundscape.set_bike_profile(next_bike.id)
		soundscape.play_ui_soft()
	if ride_cam != null and ride_cam.has_method("setup"):
		ride_cam.setup(bike)
	if hud != null:
		hud.show_toast("Bike  ·  %s (%s)" % [next_bike.display_name, next_bike.subtitle])


func cycle_gear() -> void:
	if bike == null or (camp_mgr != null and camp_mgr.is_camped):
		return
	var presets := RiderGearManager.curated_presets()
	_gear_preset_idx = (_gear_preset_idx + 1) % presets.size()
	var preset := presets[_gear_preset_idx]
	RiderGearManager.apply_preset_to_loadout(loadout, preset)
	if bike.rider != null:
		RiderGearManager.apply(bike.rider, loadout)
	if soundscape != null:
		soundscape.play_ui_soft()
	if hud != null:
		hud.show_toast("Gear  ·  " + String(preset["name"]))


func cycle_location() -> void:
	var locs := LocationRegistry.get_all()
	if locs.size() <= 1:
		return
	var idx := 0
	var cur_id := current_location.id if current_location != null else ""
	for i in locs.size():
		if locs[i].id == cur_id:
			idx = i
			break
	var next_loc := locs[(idx + 1) % locs.size()]
	load_location_definition(next_loc)
	if soundscape != null:
		soundscape.play_ui_soft()
	if hud != null:
		hud.show_toast("Arrived  ·  %s (%s)" % [next_loc.display_name, next_loc.subtitle])


func _process(_delta: float) -> void:
	if bike == null or hud == null or region == null:
		return

	if soundscape != null and Input.is_action_just_pressed("toggle_mute"):
		soundscape.toggle_mute()
	if atmosphere != null and Input.is_action_just_pressed("cycle_time"):
		atmosphere.cycle_preset()
		if soundscape != null:
			soundscape.play_ui_soft()
	if snow_mode != null:
		if Input.is_action_just_pressed("toggle_snow"):
			snow_mode.cycle_mode()
			if soundscape != null:
				soundscape.play_ui_soft()
		if hud.has_method("set_frost_intensity"):
			hud.set_frost_intensity(snow_mode.get_frost_intensity())

	if ride_cam == null or not ride_cam.photo_active:
		if Input.is_action_just_pressed("cycle_location"):
			cycle_location()
			return
		if camp_mgr != null and Input.is_action_just_pressed("camp_toggle"):
			camp_mgr.try_toggle_camp()
		if camp_mgr == null or not camp_mgr.is_camped:
			if luggage_mgr != null and Input.is_action_just_pressed("toggle_bags"):
				luggage_mgr.try_toggle_bags()
				if soundscape != null:
					soundscape.play_ui_soft()
			if Input.is_action_just_pressed("cycle_bike"):
				cycle_bike()
			if Input.is_action_just_pressed("cycle_gear"):
				cycle_gear()

	if ride_cam != null and ride_cam.photo_active:
		hud.show_prompt("")
	elif camp_mgr != null and camp_mgr.is_camped:
		hud.show_prompt("E  ·  stoke bonfire      T  ·  pass time      N  ·  snow      K  ·  pack up")
		if Input.is_action_just_pressed("interact"):
			camp_mgr.stoke_fire()
			if soundscape != null:
				soundscape.play_stoke()
	else:
		var refuel_spot := region.find_nearby_refuel_spot(bike.global_position)
		if not refuel_spot.is_empty():
			hud.show_prompt(String(refuel_spot.get("prompt", "E  ·  refuel")))
			if Input.is_action_just_pressed("interact"):
				bike.fuel = 1.0
				_announced_empty = false
				if soundscape != null:
					soundscape.play_ui_soft()
				hud.show_toast(String(refuel_spot.get("toast", "Tank filled")))
				hud.show_prompt("")
		elif luggage_mgr != null and luggage_mgr.is_near_dropped(bike.global_position) and absf(bike.speed) < 0.75:
			hud.show_prompt("B / E  ·  load saddlebags onto bike")
			if Input.is_action_just_pressed("interact"):
				luggage_mgr.load_onto_bike()
				if soundscape != null:
					soundscape.play_ui_soft()
				hud.show_prompt("")
		else:
			hud.show_prompt("")

	if bike.fuel <= 0.004 and not _announced_empty:
		_announced_empty = true
		hud.show_toast("Tank empty  ·  coast to a refuel stop")
	if bike.in_water and not _was_fording and absf(bike.speed) > 0.5:
		hud.show_toast("Ford  ·  steady throttle through the stream")
	_was_fording = bike.in_water
	if bike.in_snow and not _was_in_snow and absf(bike.speed) > 0.5:
		hud.show_toast("Snow  ·  easy on the throttle")
	_was_in_snow = bike.in_snow
