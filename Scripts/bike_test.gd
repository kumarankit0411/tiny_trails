extends Node3D

@export var move_speed: float = 6.0
@export var turn_speed: float = 2.5
@export var max_lean_deg: float = 22.0
@export var lean_speed: float = 8.0
@export var wheel_spin_speed: float = 10.0
@export var max_steer_deg: float = 18.0

@onready var visuals: Node3D = $Visuals
@onready var front_wheel: Node3D = $Visuals/FrontWheel
@onready var rear_wheel: Node3D = $Visuals/RearWheel

func _process(delta: float) -> void:
	var turn_input := Input.get_axis("ui_right", "ui_left")
	var move_input := Input.get_axis("ui_down", "ui_up")

	rotate_y(turn_input * turn_speed * delta)
	translate(Vector3(0.0, 0.0, -move_input * move_speed * delta))

	if visuals:
		var target_roll := deg_to_rad(turn_input * max_lean_deg)
		visuals.rotation.z = lerp(visuals.rotation.z, target_roll, lean_speed * delta)

	if front_wheel:
		front_wheel.rotation.y = lerp(front_wheel.rotation.y, deg_to_rad(turn_input * max_steer_deg), 10.0 * delta)
		front_wheel.rotate_object_local(Vector3.UP, move_input * wheel_spin_speed * delta)

	if rear_wheel:
		rear_wheel.rotate_object_local(Vector3.UP, move_input * wheel_spin_speed * delta)
