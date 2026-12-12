class_name CampManager
extends Node

## Interactive cozy camping & Relax Mode loop:
## Stop on dry flat ground with your saddlebags -> pitch a glowing expedition
## tent & crackling bonfire -> bike rests on kickstand -> rider relaxes by the
## fire in a warm beanie with chai -> pack up cleanly whenever ready to ride.

signal camp_state_changed(is_camped: bool, focus_pos: Vector3)
signal camp_message(msg: String)

var is_camped: bool = false
var camp_center: Vector3 = Vector3.ZERO

var _region: WorldRegion
var _bike: BikeController
var _luggage: LuggageManager
var _camp_root: Node3D
var _fire_node: Node3D


func setup(region: WorldRegion, bike: BikeController, luggage: LuggageManager) -> void:
	teardown()
	_region = region
	_bike = bike
	_luggage = luggage


func can_pitch_here() -> Dictionary:
	if _bike == null or _region == null:
		return {"ok": false, "reason": ""}
	if is_camped:
		return {"ok": true, "reason": "packed"}
	if absf(_bike.speed) > 0.7:
		return {"ok": false, "reason": "Stop the bike before pitching camp"}
	if _bike.in_water:
		return {"ok": false, "reason": "Too wet here — ride onto dry ground to camp"}
	if _luggage != null and not _luggage.can_pitch_camp(_bike.global_position):
		return {"ok": false, "reason": "You need your saddlebags nearby to pitch camp"}

	# Check local slope so the tent & bonfire sit level.
	var p := _bike.global_position
	var h0 := _region.get_terrain_height(p.x, p.z)
	var hx := _region.get_terrain_height(p.x + 2.5, p.z)
	var hz := _region.get_terrain_height(p.x, p.z + 2.5)
	if absf(hx - h0) > 0.95 or absf(hz - h0) > 0.95:
		return {"ok": false, "reason": "Too steep here — find a flatter spot to camp"}

	return {"ok": true, "reason": ""}


func try_toggle_camp() -> void:
	if is_camped:
		pack_up()
		return
	var check := can_pitch_here()
	if not bool(check["ok"]):
		var reason := String(check["reason"])
		if not reason.is_empty():
			camp_message.emit(reason)
		return
	pitch_camp()


func stoke_fire() -> void:
	if not is_camped or _fire_node == null or not is_instance_valid(_fire_node):
		return
	if _fire_node.has_method("stoke"):
		_fire_node.stoke(0.65)
	camp_message.emit("Bonfire stoked  ·  sparks rise into the mountain air")


func pitch_camp() -> void:
	if is_camped or _bike == null or _region == null:
		return
	is_camped = true

	# Park the bike onto its kickstand and hide mounted rider.
	_bike.camp_locked = true
	_bike.speed = 0.0
	_bike.velocity = Vector3.ZERO
	if _bike.rider != null and is_instance_valid(_bike.rider):
		_bike.rider.visible = false
	if _luggage != null and _luggage.mounted:
		_luggage.unload_beside_bike()

	var yaw := _bike.global_rotation.y
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var forward := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var base := _bike.global_position + right * 4.2 + forward * 1.4
	base.y = _region.get_terrain_height(base.x, base.z)
	camp_center = base

	_camp_root = Node3D.new()
	_camp_root.name = "PlayerCamp"
	_camp_root.position = base
	_camp_root.rotation.y = yaw + 0.35
	_region.add_child(_camp_root)

	# 1. Cozy expedition tent with warm interior lantern glow.
	var tent_world := _camp_root.to_global(Vector3(1.8, 0.0, -1.6))
	var tent_y := _region.get_terrain_height(tent_world.x, tent_world.z) - base.y
	var tent := LowPoly.tent(_camp_root, Vector3(1.8, tent_y, -1.6), -0.42, Color(0.86, 0.44, 0.20), "PlayerTent")
	var lantern := OmniLight3D.new()
	lantern.name = "TentLantern"
	lantern.light_color = Color(1.0, 0.72, 0.34)
	lantern.light_energy = 1.6
	lantern.omni_range = 6.5
	lantern.position = Vector3(0.0, 1.05, 0.2)
	tent.add_child(lantern)

	# 2. Crackling bonfire right at the heart of camp.
	var fire_world := _camp_root.to_global(Vector3(0.0, 0.0, 0.6))
	var fire_y := _region.get_terrain_height(fire_world.x, fire_world.z) - base.y
	_fire_node = LowPoly.campfire(_camp_root, Vector3(0.0, fire_y, 0.6), "PlayerBonfire")

	# 3. Cozy wooden log bench, woven blanket mat, camp kettle & steaming chai mug.
	var mat_pos := Vector3(-1.35, 0.0, 0.9)
	var mat_w := _camp_root.to_global(mat_pos)
	var mat_y := _region.get_terrain_height(mat_w.x, mat_w.z) - base.y
	LowPoly.box(_camp_root, Vector3(1.35, 0.06, 0.95), Vector3(mat_pos.x, mat_y + 0.04, mat_pos.z), Color(0.68, 0.28, 0.22), Vector3(0, 0.35, 0), "CampBlanket")
	LowPoly.cylinder(_camp_root, 0.20, 0.95, Vector3(-1.55, mat_y + 0.20, 0.85), Color(0.42, 0.28, 0.17), Vector3(PI * 0.5, 0.42, 0), 10, "CampLogSeat")

	# Camp stove rock, metal kettle, and cozy enamel chai mug.
	LowPoly.box(_camp_root, Vector3(0.45, 0.08, 0.38), Vector3(-0.75, mat_y + 0.06, 1.35), Color(0.54, 0.50, 0.46), Vector3(0, 0.2, 0), "CampTray")
	LowPoly.cylinder(_camp_root, 0.11, 0.18, Vector3(-0.82, mat_y + 0.18, 1.32), Color(0.28, 0.32, 0.34), Vector3.ZERO, 10, "CampKettle")
	LowPoly.cylinder(_camp_root, 0.055, 0.095, Vector3(-0.62, mat_y + 0.14, 1.40), Color(0.95, 0.92, 0.84), Vector3.ZERO, 8, "ChaiMug")

	# 4. Relaxing cozy rider sitting beside the fire in a warm beanie!
	_spawn_camp_rider(Vector3(-1.42, mat_y + 0.02, 0.78))

	# Small line of cozy camp prayer flags between tent pole & bike side.
	LowPoly.cylinder(_camp_root, 0.04, 2.6, Vector3(-2.6, mat_y + 1.3, -1.2), Color(0.36, 0.24, 0.15), Vector3.ZERO, 6, "CampFlagPole")
	LowPoly.prayer_flags(_camp_root, Vector3(-2.6, mat_y + 2.45, -1.2), Vector3(1.8, tent_y + 2.25, -1.6), 10, 0.45, "CampFlags")

	camp_state_changed.emit(true, _camp_root.to_global(Vector3(0.0, fire_y + 0.9, 0.4)))
	camp_message.emit("Camp pitched  ·  relax by the fire (T for starry night · K to pack up)")


func pack_up() -> void:
	if not is_camped:
		return
	is_camped = false
	teardown()
	if _bike != null and is_instance_valid(_bike):
		_bike.camp_locked = false
		if _bike.rider != null and is_instance_valid(_bike.rider):
			_bike.rider.visible = true
		if _bike.rider_pose != null:
			_bike.rider_pose.set_state(RiderPoseController.State.STOPPED_FOOT_DOWN, true)
	if _luggage != null and not _luggage.mounted:
		_luggage.load_onto_bike()
	camp_state_changed.emit(false, Vector3.ZERO)
	camp_message.emit("Camp packed  ·  back on the trail")


func teardown() -> void:
	is_camped = false
	_fire_node = null
	if _camp_root != null and is_instance_valid(_camp_root):
		if _camp_root.get_parent() != null:
			_camp_root.get_parent().remove_child(_camp_root)
		_camp_root.queue_free()
	_camp_root = null


func _spawn_camp_rider(local_pos: Vector3) -> void:
	var rider_path := BikeBuilder.IMPORTED_RIDER
	if not ResourceLoader.exists(rider_path):
		return
	var packed = load(rider_path)
	if not (packed is PackedScene):
		return
	var r := (packed as PackedScene).instantiate() as Node3D
	r.name = "CampRider"
	r.position = local_pos
	# Face warmly toward the bonfire at (0, 0, 0.6).
	r.rotation.y = atan2(-local_pos.x, 0.6 - local_pos.z)
	_camp_root.add_child(r)

	BikeBuilder._apply_cozy_toon_materials(r, "")

	# Wear the player's jacket/pants/boots, swapping helmet -> warm knitted mountain beanie!
	var camp_gear := RiderLoadout.default_loadout()
	if _bike != null and _bike.loadout != null:
		camp_gear.jacket_style = _bike.loadout.jacket_style
		camp_gear.jacket_color = _bike.loadout.jacket_color
		camp_gear.pants_color = _bike.loadout.pants_color
		camp_gear.boots_color = _bike.loadout.boots_color
		camp_gear.gloves_color = _bike.loadout.gloves_color
	camp_gear.helmet_style = "beanie"
	camp_gear.helmet_color = Color(0.86, 0.44, 0.22)
	RiderGearManager.apply(r, camp_gear)

	var anim := BikeBuilder._find_anim_player(r)
	var pose := RiderPoseController.new()
	pose.name = "CampRiderPose"
	r.add_child(pose)
	pose.bind(r, anim)
	pose.set_state(RiderPoseController.State.CAMP_RELAXING, true)
