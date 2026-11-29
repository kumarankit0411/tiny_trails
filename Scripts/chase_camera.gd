extends Camera3D

@export var target: Node3D
@export var offset: Vector3 = Vector3(0.0, 2.8, 5.5)
@export var follow_speed: float = 6.0
@export var look_ahead: Vector3 = Vector3(0.0, 0.8, -2.0)

func _process(delta: float) -> void:
	if not target:
		return
	var desired_pos := target.global_transform * offset
	global_position = global_position.lerp(desired_pos, follow_speed * delta)
	var look_target := target.global_transform * look_ahead
	look_at(look_target, Vector3.UP)
