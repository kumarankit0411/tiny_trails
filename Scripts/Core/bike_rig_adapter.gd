class_name BikeRigAdapter
extends RefCounted

## Typed adapter wrapping either a Skeleton3D GLB bike rig or a procedural
## fallback bike hierarchy. Provides one clean API for BikeController,
## dashboard binding (Pass 7), and saddlebag toggling (Pass 9).

var visuals: Node3D
var model_root: Node3D
var skeleton: Skeleton3D
var bone_steer: int = -1
var bone_fork: int = -1
var bone_swing: int = -1
var bone_wheel_f: int = -1
var bone_wheel_r: int = -1
var rest_rot: Array[Quaternion] = []
var rest_pos: Array[Vector3] = []

var front_steer: Node3D
var front_fork_lower: Node3D
var front_wheel: Node3D
var rear_swingarm: Node3D
var rear_shock_spring: Node3D
var rear_wheel: Node3D
var front_fork_lower_rest_pos: Vector3 = Vector3.ZERO
var front_wheel_rest_pos: Vector3 = Vector3.ZERO
var rear_wheel_rest_pos: Vector3 = Vector3.ZERO
var model_scale: float = 1.0
var rider: Node3D
var rider_anim: AnimationPlayer
var dash_mesh: MeshInstance3D
var chain_material: ShaderMaterial
var luggage_nodes: Array[Node3D] = []
var wheel_spin_sign: float = 1.0
var grip_socket_l: Node3D
var grip_socket_r: Node3D
var grip_bone_local_l: Transform3D = Transform3D.IDENTITY
var grip_bone_local_r: Transform3D = Transform3D.IDENTITY
var has_grip_bone_sockets: bool = false

var _wheel_angle_f: float = 0.0
var _wheel_angle_r: float = 0.0
var _chain_offset: float = 0.0


func has_skeleton() -> bool:
	return skeleton != null and bone_steer >= 0 and bone_fork >= 0 and bone_swing >= 0 and bone_wheel_f >= 0 and bone_wheel_r >= 0


func apply_steer(steer_angle: float) -> void:
	if has_skeleton():
		# The rig's local +Y steers right; positive steer input means left.
		skeleton.set_bone_pose_rotation(bone_steer, rest_rot[bone_steer] * Quaternion(Vector3.UP, -steer_angle))
	elif front_steer != null:
		front_steer.rotation.y = steer_angle


func apply_wheel_spin(delta_angle: float) -> void:
	var spin := delta_angle * wheel_spin_sign
	if has_skeleton():
		_wheel_angle_f += spin
		_wheel_angle_r += spin
		skeleton.set_bone_pose_rotation(bone_wheel_f, rest_rot[bone_wheel_f] * Quaternion(Vector3.RIGHT, _wheel_angle_f))
		skeleton.set_bone_pose_rotation(bone_wheel_r, rest_rot[bone_wheel_r] * Quaternion(Vector3.BACK, _wheel_angle_r))
	else:
		if front_wheel != null:
			front_wheel.rotation.x -= spin
		if rear_wheel != null:
			rear_wheel.rotation.x -= spin
	if chain_material != null:
		# Advance chain by exact rear sprocket pitch radius (0.114 m) in lockstep with wheel rotation.
		_chain_offset = fposmod(_chain_offset + delta_angle * 0.114, 100.0)
		chain_material.set_shader_parameter("chain_offset", _chain_offset)


func apply_suspension(fork_comp: float, swing_comp: float) -> void:
	if has_skeleton():
		skeleton.set_bone_pose_position(bone_fork, rest_pos[bone_fork] + Vector3(0.0, -fork_comp, 0.0))
		skeleton.set_bone_pose_rotation(bone_swing, rest_rot[bone_swing] * Quaternion(Vector3.BACK, -swing_comp * 1.3))
		return
	# Node-segmented GLB bikes (e.g. himmy450_rigged.glb):
	# Move FrontForkLower (low mudguard + lower fork sliders + FrontWheel) cleanly along
	# the ~24 deg fork rake axis so the low mudguard stays locked to the tire while upper
	# gold forks & chassis telescope smoothly over it!
	var inv_s := 1.0 / maxf(model_scale, 0.05)
	var fork_travel := Vector3(0.0, fork_comp * 0.90, -fork_comp * 0.43) * inv_s
	if front_fork_lower != null:
		front_fork_lower.position = front_fork_lower_rest_pos + fork_travel
	elif front_wheel != null:
		front_wheel.position = front_wheel_rest_pos + fork_travel
	if rear_swingarm != null:
		# Pivot entire RearSwingarm (arms + chain + guard + caliper + RearWheel) cleanly
		# around the front sprocket axis (0.558 m ahead of rear axle) so the chain stays
		# 100% locked onto both sprockets at every suspension angle!
		rear_swingarm.rotation.x = atan2(swing_comp, 0.558)
	elif rear_wheel != null:
		rear_wheel.position = rear_wheel_rest_pos + Vector3(0.0, swing_comp, 0.0) * inv_s
	if rear_shock_spring != null:
		# Compress/decompress the centered helical coil spring along its shock shaft axis (local Y)
		# in exact lockstep with rear swingarm travel!
		rear_shock_spring.scale.y = clampf(1.0 - swing_comp * 3.2, 0.56, 1.24)


func reset_pose() -> void:
	if visuals != null:
		visuals.rotation = Vector3.ZERO
		visuals.position.y = 0.0
	if has_skeleton():
		skeleton.set_bone_pose_rotation(bone_steer, rest_rot[bone_steer])
		skeleton.set_bone_pose_rotation(bone_swing, rest_rot[bone_swing])
		skeleton.set_bone_pose_position(bone_fork, rest_pos[bone_fork])
	else:
		if front_steer != null:
			front_steer.rotation.y = 0.0
		if front_fork_lower != null:
			front_fork_lower.position = front_fork_lower_rest_pos
		if front_wheel != null:
			front_wheel.position = front_wheel_rest_pos
		if rear_swingarm != null:
			rear_swingarm.rotation.x = 0.0
		if rear_shock_spring != null:
			rear_shock_spring.scale = Vector3.ONE
		if rear_wheel != null:
			rear_wheel.position = rear_wheel_rest_pos


func set_luggage_visible(visible: bool) -> void:
	for node in luggage_nodes:
		if is_instance_valid(node):
			node.visible = visible


## Binds rigid left/right handlebar grip sockets directly to the actual steering
## node (FrontSteer) or steering bone (bone_steer) in its rest pose so rider hand
## IK tracks the handlebar mesh 1:1 with zero pivot error or frame lag.
func setup_grip_sockets(bike_def: BikeDefinition) -> void:
	grip_socket_l = null
	grip_socket_r = null
	has_grip_bone_sockets = false
	if bike_def == null or visuals == null or rider == null:
		return
	var rider_parent := rider.get_parent() as Node3D
	if rider_parent == null:
		return

	var grip_base := bike_def.rider_grip_target
	var rider_parent_in_v := _transform_relative_to_visuals(rider_parent)
	var grip_l_in_v := rider_parent_in_v * Transform3D(Basis.IDENTITY, Vector3(grip_base.x, grip_base.y, grip_base.z))
	var grip_r_in_v := rider_parent_in_v * Transform3D(Basis.IDENTITY, Vector3(-grip_base.x, grip_base.y, grip_base.z))

	if has_skeleton():
		var steer_rest_in_v := _transform_relative_to_visuals(skeleton) * skeleton.get_bone_global_rest(bone_steer)
		var inv_steer := steer_rest_in_v.affine_inverse()
		grip_bone_local_l = inv_steer * grip_l_in_v
		grip_bone_local_r = inv_steer * grip_r_in_v
		has_grip_bone_sockets = true
	elif front_steer != null:
		var steer_rest_in_v := _transform_relative_to_visuals(front_steer)
		var inv_steer := steer_rest_in_v.affine_inverse()
		var sock_l := Marker3D.new()
		sock_l.name = "GripSocketL"
		sock_l.transform = inv_steer * grip_l_in_v
		front_steer.add_child(sock_l)
		grip_socket_l = sock_l

		var sock_r := Marker3D.new()
		sock_r.name = "GripSocketR"
		sock_r.transform = inv_steer * grip_r_in_v
		front_steer.add_child(sock_r)
		grip_socket_r = sock_r


func has_live_grip_sockets() -> bool:
	if has_skeleton() and has_grip_bone_sockets:
		return true
	return grip_socket_l != null and is_instance_valid(grip_socket_l) and grip_socket_r != null and is_instance_valid(grip_socket_r)


## Returns the exact synchronous live Transform3D of the left or right handlebar
## grip expressed in rider_root's local coordinate space (+X left, +Y up, +Z fwd).
func get_grip_transform_in_rider_space(rider_root: Node3D, is_left: bool) -> Transform3D:
	if rider_root == null or visuals == null:
		return Transform3D.IDENTITY
	var rider_in_v := _transform_relative_to_visuals(rider_root)
	var grip_in_v := Transform3D.IDENTITY
	if has_skeleton() and has_grip_bone_sockets:
		var skel_in_v := _transform_relative_to_visuals(skeleton)
		var bone_pose := skeleton.get_bone_global_pose(bone_steer)
		var local_t := grip_bone_local_l if is_left else grip_bone_local_r
		grip_in_v = skel_in_v * bone_pose * local_t
	else:
		var sock := grip_socket_l if is_left else grip_socket_r
		if sock == null or not is_instance_valid(sock):
			return Transform3D.IDENTITY
		grip_in_v = _transform_relative_to_visuals(sock)
	var in_rider := rider_in_v.affine_inverse() * grip_in_v
	return Transform3D(in_rider.basis.orthonormalized(), in_rider.origin)


func _transform_relative_to_visuals(node: Node3D) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur: Node = node
	while cur != null and cur is Node3D and cur != visuals:
		t = (cur as Node3D).transform * t
		cur = cur.get_parent()
	return t


func to_legacy_dict() -> Dictionary:
	return {
		"visuals": visuals,
		"skeleton": skeleton,
		"bone_steer": bone_steer,
		"bone_fork": bone_fork,
		"bone_swing": bone_swing,
		"bone_wheel_f": bone_wheel_f,
		"bone_wheel_r": bone_wheel_r,
		"rest_rot": rest_rot,
		"rest_pos": rest_pos,
		"front_steer": front_steer,
		"front_wheel": front_wheel,
		"rear_wheel": rear_wheel,
		"handlebar": front_steer,
		"rider": rider,
		"rider_anim": rider_anim,
		"wheel_spin_sign": wheel_spin_sign,
	}
