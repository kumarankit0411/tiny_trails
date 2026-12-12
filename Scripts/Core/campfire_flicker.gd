extends Node3D

## Lightweight cozy flame & warm light flicker for low-poly campfires.

var _t: float = 0.0
var _phase: float = 0.0
var _light: OmniLight3D
var _base_energy: float = 2.6
var _stoke_boost: float = 0.0
var _flames: Array[Node3D] = []
var _base_scales: Array[Vector3] = []


func _ready() -> void:
	_phase = randf() * TAU
	for child in get_children():
		if child is OmniLight3D:
			_light = child as OmniLight3D
			_base_energy = _light.light_energy
		elif child is Node3D and child.name.begins_with("Flame"):
			_flames.append(child as Node3D)
			_base_scales.append((child as Node3D).scale)


func stoke(amount: float = 0.55) -> void:
	_stoke_boost = minf(_stoke_boost + amount, 1.35)


func _process(delta: float) -> void:
	_t += delta
	_stoke_boost = maxf(0.0, _stoke_boost - delta * 0.055)
	var boost_mul := 1.0 + _stoke_boost * 0.55
	var pulse := sin(_t * 6.8 + _phase) * 0.5 + sin(_t * 11.3 + _phase * 1.9) * 0.35 + sin(_t * 3.1) * 0.15
	if _light != null:
		_light.light_energy = _base_energy * boost_mul * (0.90 + pulse * 0.14)
	for i in _flames.size():
		var f := _flames[i]
		var bs := _base_scales[i]
		var w := sin(_t * (7.5 + float(i) * 2.2) + _phase + float(i) * 1.4)
		f.scale = Vector3(
			bs.x * (0.94 + w * 0.08) * (1.0 + _stoke_boost * 0.16),
			bs.y * (0.92 + w * 0.16) * (1.0 + _stoke_boost * 0.36),
			bs.z * (0.94 - w * 0.08) * (1.0 + _stoke_boost * 0.16)
		)
		f.rotation.y += delta * (0.65 if i % 2 == 0 else -0.5)
