extends Node3D

@export var move_speed: float = 6.0
@export var turn_speed: float = 2.5

func _process(delta: float) -> void:
	var turn_input := Input.get_axis("ui_right", "ui_left")
	var move_input := Input.get_axis("ui_down", "ui_up")

	rotate_y(turn_input * turn_speed * delta)
	translate(Vector3(0.0, 0.0, -move_input * move_speed * delta))
