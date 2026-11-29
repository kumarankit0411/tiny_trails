extends Area3D

@export var bike: Node3D
@export var prompt_label: Label
@export var trigger_radius: float = 3.0

func _ready() -> void:
	if prompt_label:
		prompt_label.visible = false

func _process(_delta: float) -> void:
	if not bike or not prompt_label:
		return
	var flat_bike_pos := Vector2(bike.global_position.x, bike.global_position.z)
	var flat_camp_pos := Vector2(global_position.x, global_position.z)
	var dist := flat_bike_pos.distance_to(flat_camp_pos)
	prompt_label.visible = dist <= trigger_radius
