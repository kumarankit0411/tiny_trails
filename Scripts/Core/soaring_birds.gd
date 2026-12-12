class_name SoaringBirds
extends Node3D

## Stylized low-poly Himalayan eagles / choughs lazily circling high above the valley.

var _birds: Array[Dictionary] = []


func add_bird(center: Vector3, radius: float, altitude: float, speed: float, phase: float = 0.0) -> void:
	var root := Node3D.new()
	root.name = "SoaringBird"
	add_child(root)

	var body_col := Color(0.20, 0.16, 0.14)
	var wing_col := Color(0.28, 0.22, 0.18)
	LowPoly.box(root, Vector3(0.28, 0.18, 0.95), Vector3.ZERO, body_col, Vector3.ZERO, "Body")

	var wing_l := Node3D.new()
	wing_l.position = Vector3(-0.12, 0.02, 0.0)
	root.add_child(wing_l)
	LowPoly.box(wing_l, Vector3(1.15, 0.05, 0.42), Vector3(-0.56, 0.0, 0.04), wing_col, Vector3(0.0, 0.14, 0.0), "WingL")

	var wing_r := Node3D.new()
	wing_r.position = Vector3(0.12, 0.02, 0.0)
	root.add_child(wing_r)
	LowPoly.box(wing_r, Vector3(1.15, 0.05, 0.42), Vector3(0.56, 0.0, 0.04), wing_col, Vector3(0.0, -0.14, 0.0), "WingR")

	# Disable shadows on tiny high-altitude birds to keep shadow map crisp.
	_disable_shadows(root)

	_birds.append({
		"node": root,
		"wing_l": wing_l,
		"wing_r": wing_r,
		"center": center,
		"radius": radius,
		"altitude": altitude,
		"speed": speed,
		"angle": phase,
		"flap_t": phase * 3.0,
	})


func _disable_shadows(node: Node) -> void:
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for child in node.get_children():
		_disable_shadows(child)


func _process(delta: float) -> void:
	for b in _birds:
		b["angle"] = float(b["angle"]) + float(b["speed"]) * delta
		b["flap_t"] = float(b["flap_t"]) + delta
		var a: float = float(b["angle"])
		var r: float = float(b["radius"])
		var center: Vector3 = b["center"]
		var alt: float = float(b["altitude"]) + sin(a * 2.0) * 3.2
		var pos := Vector3(center.x + cos(a) * r, alt, center.z + sin(a) * r)
		var next_pos := Vector3(center.x + cos(a + 0.05) * r, alt, center.z + sin(a + 0.05) * r)
		var root: Node3D = b["node"]
		root.position = pos
		root.look_at(next_pos, Vector3.UP)
		root.rotate_object_local(Vector3.FORWARD, -0.24)

		# Mostly gliding with an occasional gentle wingbeat.
		var t: float = float(b["flap_t"])
		var beat := maxf(0.0, sin(t * 0.55) - 0.55) * 2.2
		var flap := sin(t * 7.5) * 0.34 * beat + 0.08
		(b["wing_l"] as Node3D).rotation.z = -flap
		(b["wing_r"] as Node3D).rotation.z = flap
