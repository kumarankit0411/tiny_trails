extends Node3D

## Cozy idle & periodic grazing animation for the low-poly Changthang horses.

var _t: float = 0.0
var _base_y: float = 0.0
var _head: Node3D
var _muzzle: Node3D
var _tail: Node3D
var _neck: Node3D
var _head_base_pos: Vector3 = Vector3.ZERO
var _muzzle_base_pos: Vector3 = Vector3.ZERO
var _neck_base_rot_x: float = -0.45
var _phase: float = 0.0


func _ready() -> void:
	_base_y = position.y
	_head = get_node_or_null("Head") as Node3D
	_muzzle = get_node_or_null("Muzzle") as Node3D
	_tail = get_node_or_null("Tail") as Node3D
	_neck = get_node_or_null("Neck") as Node3D
	if _head:
		_head_base_pos = _head.position
	if _muzzle:
		_muzzle_base_pos = _muzzle.position
	if _neck:
		_neck_base_rot_x = _neck.rotation.x
	_phase = randf() * TAU


func _process(delta: float) -> void:
	_t += delta
	position.y = _base_y + sin(_t * 1.5 + _phase) * 0.012
	if _tail:
		var swish := sin(_t * 2.2 + _phase) * 0.28 + sin(_t * 5.7 + _phase) * 0.08
		_tail.rotation.z = swish

	# Periodic relaxed grazing dip (smoothly lowers head every ~12 seconds).
	var graze_wave := smoothstep(0.35, 0.85, sin(_t * 0.45 + _phase))
	var nibble := sin(_t * 5.2 + _phase) * 0.03 * graze_wave
	if _neck:
		_neck.rotation.x = _neck_base_rot_x - graze_wave * 0.42
		_neck.rotation.z = sin(_t * 0.8 + _phase) * 0.02
	if _head:
		_head.position = _head_base_pos + Vector3(0.0, -graze_wave * 0.42 + nibble, -graze_wave * 0.14)
		_head.rotation.x = sin(_t * 0.7 + _phase) * 0.05 + graze_wave * 0.35
	if _muzzle:
		_muzzle.position = _muzzle_base_pos + Vector3(0.0, -graze_wave * 0.46 + nibble, -graze_wave * 0.16)
