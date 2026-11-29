extends Area3D

@export var bike: Node3D
@export var prompt_label: Label
@export var trigger_radius: float = 3.0
@export var overlook_spot: Node3D
@export var game_progress: Node
@export var tent_visual: Node3D

var is_camped: bool = false

func _ready() -> void:
	if prompt_label:
		prompt_label.visible = false

func _process(_delta: float) -> void:
	if not bike or not prompt_label:
		return

	var flat_bike_pos := Vector2(bike.global_position.x, bike.global_position.z)
	var flat_camp_pos := Vector2(global_position.x, global_position.z)
	var in_range := flat_bike_pos.distance_to(flat_camp_pos) <= trigger_radius

	if not in_range and not is_camped:
		if not _is_bike_near_overlook():
			prompt_label.visible = false
		return

	prompt_label.visible = true

	if in_range and Input.is_action_just_pressed("ui_accept"):
		is_camped = not is_camped
		_apply_camp_state()

	if is_camped:
		prompt_label.text = "Camp pitched — Press Enter to pack up"
	else:
		prompt_label.text = "Press Enter to pitch camp"

func _apply_camp_state() -> void:
	if bike and bike.has_method("set_process"):
		bike.set_process(not is_camped)
	if tent_visual:
		tent_visual.visible = is_camped
	if is_camped and game_progress and game_progress.has_method("mark_discovered"):
		game_progress.mark_discovered("camp_site")
		
func _is_bike_near_overlook() -> bool:
	if not overlook_spot or not bike:
		return false
	var flat_bike := Vector2(bike.global_position.x, bike.global_position.z)
	var flat_spot := Vector2(overlook_spot.global_position.x, overlook_spot.global_position.z)
	return flat_bike.distance_to(flat_spot) <= 3.0
