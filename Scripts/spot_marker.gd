extends Node3D

@export var bike: Node3D
@export var status_label: Label
@export var camp_zone: Area3D
@export var game_progress: Node
@export var spot_id: String = "overlook_spot"
@export var spot_radius: float = 3.0
@export var spot_message: String = "Scenic overlook reached — Ride on or head to camp"

var was_near: bool = false

func _process(_delta: float) -> void:
	if not bike or not status_label:
		return
	if camp_zone and camp_zone.get("is_camped"):
		was_near = false
		return

	var flat_bike := Vector2(bike.global_position.x, bike.global_position.z)
	var flat_spot := Vector2(global_position.x, global_position.z)
	var near_spot := flat_bike.distance_to(flat_spot) <= spot_radius

	if near_spot:
		status_label.visible = true
		status_label.text = spot_message
		was_near = true
		if game_progress and game_progress.has_method("mark_discovered"):
			game_progress.mark_discovered(spot_id)
	elif was_near:
		status_label.visible = false
		was_near = false
