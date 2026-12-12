class_name LuggageManager
extends Node

## Manages physical loading & unloading of the bike's adventure saddlebags
## and rolled tent dry-bag. Unloading lightens the bike for nimble exploring;
## carrying or setting bags nearby enables pitching camp in Pass 12.

signal bags_changed(message: String)

var mounted: bool = true
var dropped_position: Vector3 = Vector3.ZERO

var _region: WorldRegion
var _bike: BikeController
var _dropped_prop: Node3D


func setup(region: WorldRegion, bike: BikeController) -> void:
	clear_dropped()
	_region = region
	_bike = bike
	mounted = bike.loadout.saddlebags_loaded if (bike != null and bike.loadout != null) else true


func can_pitch_camp(at_pos: Vector3) -> bool:
	if mounted:
		return true
	if _dropped_prop != null and is_instance_valid(_dropped_prop):
		return Vector2(at_pos.x, at_pos.z).distance_to(Vector2(dropped_position.x, dropped_position.z)) <= 8.5
	return false


func is_near_dropped(world_pos: Vector3) -> bool:
	if mounted or _dropped_prop == null or not is_instance_valid(_dropped_prop):
		return false
	return Vector2(world_pos.x, world_pos.z).distance_to(Vector2(dropped_position.x, dropped_position.z)) <= 4.5


func try_toggle_bags() -> void:
	if _bike == null or not is_instance_valid(_bike):
		return
	if absf(_bike.speed) > 0.75:
		bags_changed.emit("Stop the bike to load or unload saddlebags")
		return

	if mounted:
		unload_beside_bike()
	elif is_near_dropped(_bike.global_position):
		load_onto_bike()
	else:
		bags_changed.emit("Ride back to your unloaded saddlebags to pick them up")


func unload_beside_bike() -> void:
	if not mounted or _bike == null or _region == null:
		return
	mounted = false
	_bike.set_saddlebags_loaded(false)

	var yaw := _bike.global_rotation.y
	var right := Vector3(cos(yaw), 0.0, -sin(yaw))
	var pos := _bike.global_position + right * 1.45
	pos.y = _region.get_terrain_height(pos.x, pos.z)
	dropped_position = pos

	clear_dropped()
	_dropped_prop = _build_grounded_bags(pos, yaw + 0.35)
	_region.add_child(_dropped_prop)
	bags_changed.emit("Saddlebags unloaded  ·  bike feels lighter")


func load_onto_bike() -> void:
	if mounted or _bike == null:
		return
	mounted = true
	clear_dropped()
	_bike.set_saddlebags_loaded(true)
	bags_changed.emit("Saddlebags loaded  ·  camp kit packed")


func clear_dropped() -> void:
	if _dropped_prop != null and is_instance_valid(_dropped_prop):
		if _dropped_prop.get_parent() != null:
			_dropped_prop.get_parent().remove_child(_dropped_prop)
		_dropped_prop.queue_free()
	_dropped_prop = null


func _build_grounded_bags(pos: Vector3, rot_y: float) -> Node3D:
	var root := Node3D.new()
	root.name = "UnloadedSaddlebags"
	root.position = pos
	root.rotation.y = rot_y

	var bag_body := Color(0.92, 0.91, 0.87)
	var bag_lid := Color(0.18, 0.42, 0.74)
	if _bike != null and _bike.bike_def != null:
		bag_lid = _bike.bike_def.primary_color
	var strap := Color(0.20, 0.17, 0.14)
	var dry_bag := Color(0.32, 0.44, 0.28)

	# Two cozy adventure panniers resting on the earth.
	LowPoly.box(root, Vector3(0.46, 0.36, 0.26), Vector3(-0.24, 0.18, 0.0), bag_body, Vector3(0.0, 0.18, 0.06), "PannierL")
	LowPoly.box(root, Vector3(0.48, 0.08, 0.28), Vector3(-0.24, 0.38, 0.0), bag_lid, Vector3(0.0, 0.18, 0.06), "PannierLidL")
	LowPoly.box(root, Vector3(0.46, 0.36, 0.26), Vector3(0.26, 0.18, 0.08), bag_body, Vector3(0.0, -0.24, -0.05), "PannierR")
	LowPoly.box(root, Vector3(0.48, 0.08, 0.28), Vector3(0.26, 0.38, 0.08), bag_lid, Vector3(0.0, -0.24, -0.05), "PannierLidR")

	# Rolled olive tent dry-bag resting on top.
	LowPoly.capsule(root, 0.13, 0.56, Vector3(0.0, 0.52, 0.04), dry_bag, Vector3(0.0, 0.08, PI * 0.5), "TentRoll")
	for sx in [-0.14, 0.14]:
		LowPoly.cylinder(root, 0.136, 0.035, Vector3(sx, 0.52, 0.04), strap, Vector3(0.0, 0.08, PI * 0.5), 12, "RollStrap")

	return root
