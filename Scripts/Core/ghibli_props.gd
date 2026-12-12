class_name GhibliProps
extends RefCounted

## Reusable loader for Blender-sculpted Studio Ghibli low-poly Himalayan props
## and storybook hero landmarks (Hanle -> Umling La -> Demchok & Spiti Valley).
## Upgrades imported GLB surfaces to LowPoly.cozy_toon_material() while keeping
## glowing warm emissive windows intact.

const PROPS_PATH := "res://Assets/Models/Props/"
const LANDMARKS_PATH := "res://Assets/Models/Landmarks/"

static var _scene_cache: Dictionary = {}


static func _get_scene(full_path: String) -> PackedScene:
	if _scene_cache.has(full_path):
		return _scene_cache[full_path] as PackedScene
	var res := load(full_path)
	if res is PackedScene:
		_scene_cache[full_path] = res
		return res as PackedScene
	push_warning("GhibliProps: missing GLB at " + full_path)
	return null


static func spawn(
	parent: Node3D,
	prop_id: String,
	pos: Vector3,
	yaw: float = 0.0,
	scale_vec: Vector3 = Vector3.ONE,
	node_name: String = "",
	add_outline: bool = true
) -> Node3D:
	return _spawn_from_path(parent, PROPS_PATH + prop_id + ".glb", prop_id, pos, yaw, scale_vec, node_name, add_outline)


static func spawn_landmark(
	parent: Node3D,
	landmark_id: String,
	pos: Vector3,
	yaw: float = 0.0,
	scale_vec: Vector3 = Vector3.ONE,
	node_name: String = "",
	add_outline: bool = true
) -> Node3D:
	return _spawn_from_path(parent, LANDMARKS_PATH + landmark_id + ".glb", landmark_id, pos, yaw, scale_vec, node_name, add_outline)


static func _spawn_from_path(
	parent: Node3D,
	full_path: String,
	default_name: String,
	pos: Vector3,
	yaw: float,
	scale_vec: Vector3,
	node_name: String,
	add_outline: bool
) -> Node3D:
	var packed := _get_scene(full_path)
	if packed == null:
		return null
	var inst := packed.instantiate() as Node3D
	if inst == null:
		return null
	inst.name = node_name if node_name != "" else default_name
	inst.position = pos
	inst.rotation.y = yaw
	inst.scale = scale_vec
	parent.add_child(inst)
	_apply_cozy_toon_recursive(inst, add_outline)
	return inst


static func _apply_cozy_toon_recursive(node: Node, add_outline: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh != null:
			for s_idx: int in range(mesh.get_surface_count()):
				var src_mat := mi.get_active_material(s_idx)
				var col := Color(0.85, 0.80, 0.72)
				var tex: Texture2D = null
				var is_emissive := false
				if src_mat is BaseMaterial3D:
					var bm := src_mat as BaseMaterial3D
					col = bm.albedo_color
					tex = bm.albedo_texture
					if bm.emission_enabled and bm.emission_energy_multiplier > 0.2:
						is_emissive = true
				if is_emissive:
					mi.set_surface_override_material(s_idx, LowPoly.emissive(col, 1.05))
				else:
					mi.set_surface_override_material(s_idx, LowPoly.cozy_toon_material(col, tex, 0.013 if add_outline else 0.0))
	for child in node.get_children():
		_apply_cozy_toon_recursive(child, add_outline)
