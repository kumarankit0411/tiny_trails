class_name RiderPoseController
extends Node

## Layers natural, relaxed motorcycling body mechanics on top of either:
## - Mixamo-rigged sculpted riders (rider_cozy.glb) via analytic 2-bone IK locking
##   hands onto exact handlebar grips (following steering) and boots onto exact
##   footpegs (with smooth left-foot-down planting when stopped).
## - Legacy HumanArmature riders (rider.glb) with Ride / FootDown animation clips.

enum State {
	RIDING,
	STOPPED_FOOT_DOWN,
	DISMOUNTED_IDLE,
	CAMP_RELAXING,
}

var state: int = State.STOPPED_FOOT_DOWN
var stop_lean_rad: float = 0.0

var _rider_root: Node3D
var _anim: AnimationPlayer
var _skel: Skeleton3D
var _bike_def: BikeDefinition
var _rig: BikeRigAdapter
var _ride_clip: String = ""
var _stop_clip: String = ""
var _is_mixamo: bool = false
var _skel_to_rider: Basis = Basis.IDENTITY
var _skel_scale: float = 1.0
var _skel_origin_in_rider: Vector3 = Vector3.ZERO

# Shared bone indices (mapped for either Mixamo or HumanArmature)
var _b_hips: int = -1
var _b_spine: int = -1
var _b_spine1: int = -1
var _b_spine2: int = -1
var _b_head: int = -1
var _b_neck: int = -1
var _b_shoulder_l: int = -1
var _b_shoulder_r: int = -1
var _b_upper_arm_l: int = -1
var _b_upper_arm_r: int = -1
var _b_lower_arm_l: int = -1
var _b_lower_arm_r: int = -1
var _b_hand_l: int = -1
var _b_hand_r: int = -1
var _b_fingers_l: Array[int] = []
var _b_fingers_r: Array[int] = []
var _b_up_leg_l: int = -1
var _b_up_leg_r: int = -1
var _b_leg_l: int = -1
var _b_leg_r: int = -1
var _b_foot_l: int = -1
var _b_foot_r: int = -1

var _t: float = 0.0
var _steer_now: float = 0.0
var _smooth_steer: float = 0.0
var _smooth_slope: float = 0.0
var _smooth_speed_f: float = 0.0
var _smooth_throttle: float = 0.0
var _smooth_jolt: float = 0.0
var _foot_down_blend: float = 1.0
var _hide_head: bool = false
var _last_applied: Dictionary = {}
var _last_result: Dictionary = {}


func bind(rider_root: Node3D, anim_player: AnimationPlayer, bike_def: BikeDefinition = null, rig: BikeRigAdapter = null) -> void:
	_rider_root = rider_root
	_anim = anim_player
	_bike_def = bike_def
	_rig = rig
	_skel = _find_skeleton(rider_root) if rider_root != null else null
	_last_applied.clear()
	_last_result.clear()
	_ride_clip = _find_clip("ride")
	_stop_clip = _find_clip("foot")
	_is_mixamo = _find_mixamo_bone("Hips") >= 0
	_compute_skel_frame()

	_b_fingers_l.clear()
	_b_fingers_r.clear()
	if _is_mixamo:
		_b_hips = _find_mixamo_bone("Hips")
		_b_spine = _find_mixamo_bone("Spine")
		_b_spine1 = _find_mixamo_bone("Spine1")
		_b_spine2 = _find_mixamo_bone("Spine2")
		_b_neck = _find_mixamo_bone("Neck")
		_b_head = _find_mixamo_bone("Head")
		_b_shoulder_l = _find_mixamo_bone("LeftShoulder")
		_b_shoulder_r = _find_mixamo_bone("RightShoulder")
		_b_upper_arm_l = _find_mixamo_bone("LeftArm")
		_b_upper_arm_r = _find_mixamo_bone("RightArm")
		_b_lower_arm_l = _find_mixamo_bone("LeftForeArm")
		_b_lower_arm_r = _find_mixamo_bone("RightForeArm")
		_b_hand_l = _find_mixamo_bone("LeftHand")
		_b_hand_r = _find_mixamo_bone("RightHand")
		for idx_name: String in ["Index1", "Index2", "Index3"]:
			var fl := _find_mixamo_bone("LeftHand" + idx_name)
			if fl >= 0:
				_b_fingers_l.append(fl)
			var fr := _find_mixamo_bone("RightHand" + idx_name)
			if fr >= 0:
				_b_fingers_r.append(fr)
		_b_up_leg_l = _find_mixamo_bone("LeftUpLeg")
		_b_up_leg_r = _find_mixamo_bone("RightUpLeg")
		_b_leg_l = _find_mixamo_bone("LeftLeg")
		_b_leg_r = _find_mixamo_bone("RightLeg")
		_b_foot_l = _find_mixamo_bone("LeftFoot")
		_b_foot_r = _find_mixamo_bone("RightFoot")
	else:
		_b_hips = _find_bone("Hips")
		_b_spine = _find_bone("Abdomen")
		_b_spine1 = _find_bone("Torso")
		_b_spine2 = -1
		_b_neck = _find_bone("Neck")
		_b_head = _find_bone("Head")
		_b_upper_arm_l = _find_bone("UpperArm.L")
		_b_upper_arm_r = _find_bone("UpperArm.R")
		_b_lower_arm_l = _find_bone("LowerArm.L")
		_b_lower_arm_r = _find_bone("LowerArm.R")

	set_state(State.STOPPED_FOOT_DOWN, true)
	if _is_mixamo:
		_apply_mixamo_pose()
	_apply_head_visibility()


func set_head_hidden(hidden: bool) -> void:
	_hide_head = hidden
	_apply_head_visibility()


func _apply_head_visibility() -> void:
	var s := Vector3(0.001, 0.001, 0.001) if _hide_head else Vector3.ONE
	if _skel != null:
		if _b_head >= 0:
			_skel.set_bone_pose_scale(_b_head, s)
		if _b_neck >= 0:
			_skel.set_bone_pose_scale(_b_neck, s)
	elif _rider_root != null:
		for part_name: String in ["Head", "Hair", "HairBack", "Eye", "Nose", "Neck", "HelmetRoot"]:
			var n := _rider_root.get_node_or_null(part_name)
			if n is Node3D:
				(n as Node3D).visible = not _hide_head


func set_state(new_state: int, immediate: bool = false) -> void:
	if state == new_state and not immediate:
		return
	state = new_state
	if immediate:
		_foot_down_blend = 1.0 if state == State.STOPPED_FOOT_DOWN else 0.0
		if _is_mixamo:
			_apply_mixamo_pose()
	if _anim == null:
		return
	var blend := 0.0 if immediate else 0.35
	match state:
		State.RIDING:
			if not _ride_clip.is_empty():
				_anim.play(_ride_clip, blend)
		State.STOPPED_FOOT_DOWN, State.DISMOUNTED_IDLE, State.CAMP_RELAXING:
			if not _stop_clip.is_empty():
				_anim.play(_stop_clip, blend)


func update_pose(delta: float, speed: float, max_speed: float, steer_angle: float, slope: float, throttle: float, susp_jolt: float = 0.0) -> void:
	_t += delta
	var spd := absf(speed)
	var speed_f := clampf(spd / maxf(max_speed, 1.0), 0.0, 1.0)

	# Auto-transition between FootDown and Ride when mounted.
	if state == State.RIDING and spd < 0.55:
		set_state(State.STOPPED_FOOT_DOWN)
	elif state == State.STOPPED_FOOT_DOWN and spd > 1.15:
		set_state(State.RIDING)

	var target_stop_lean := deg_to_rad(4.6) if state == State.STOPPED_FOOT_DOWN else 0.0
	stop_lean_rad = lerpf(stop_lean_rad, target_stop_lean, 1.0 - exp(-5.5 * delta))

	var target_fd := 1.0 if state == State.STOPPED_FOOT_DOWN else 0.0
	_foot_down_blend = lerpf(_foot_down_blend, target_fd, 1.0 - exp(-7.5 * delta))

	_steer_now = steer_angle
	_smooth_steer = lerpf(_smooth_steer, steer_angle, 1.0 - exp(-10.0 * delta))
	_smooth_slope = lerpf(_smooth_slope, slope, 1.0 - exp(-6.0 * delta))
	_smooth_speed_f = lerpf(_smooth_speed_f, speed_f, 1.0 - exp(-6.0 * delta))
	_smooth_throttle = lerpf(_smooth_throttle, throttle, 1.0 - exp(-7.0 * delta))
	_smooth_jolt = lerpf(_smooth_jolt, clampf(susp_jolt, -0.35, 0.35), 1.0 - exp(-16.0 * delta))

	if _skel == null:
		return

	if _is_mixamo:
		_apply_mixamo_pose()
		if _hide_head:
			_apply_head_visibility()
		return

	# Legacy HumanArmature additive posing on top of Ride / FootDown clips.
	var breath := sin(_t * 2.0) * 0.014
	var idle_look := sin(_t * 0.65) * 0.14 if state == State.STOPPED_FOOT_DOWN else 0.0

	var look_yaw := _smooth_steer * 0.62 + idle_look
	var head_pitch := clampf(-_smooth_slope * 0.32 + breath * 0.5, -0.22, 0.22)
	_add_bone_rot(_b_neck, Quaternion.from_euler(Vector3(head_pitch * 0.4, look_yaw * 0.45, 0.0)))
	_add_bone_rot(_b_head, Quaternion.from_euler(Vector3(head_pitch * 0.6, look_yaw * 0.55, -_smooth_steer * 0.14)))

	var torso_pitch := clampf(_smooth_slope * 0.28 - _smooth_throttle * 0.06 + breath, -0.20, 0.22)
	var torso_roll := -_smooth_steer * 0.18 * _smooth_speed_f
	_add_bone_rot(_b_spine, Quaternion.from_euler(Vector3(torso_pitch * 0.45, 0.0, torso_roll * 0.45)))
	_add_bone_rot(_b_spine1, Quaternion.from_euler(Vector3(torso_pitch * 0.55, look_yaw * 0.18, torso_roll * 0.55)))

	if state == State.RIDING or state == State.STOPPED_FOOT_DOWN:
		var bar_push := clampf(_smooth_steer * 0.52, -0.28, 0.28)
		_add_bone_rot(_b_upper_arm_l, Quaternion.from_euler(Vector3(bar_push * 0.55, bar_push * 0.35, 0.0)))
		_add_bone_rot(_b_upper_arm_r, Quaternion.from_euler(Vector3(-bar_push * 0.55, bar_push * 0.35, 0.0)))
		_add_bone_rot(_b_lower_arm_l, Quaternion.from_euler(Vector3(-bar_push * 0.35, 0.0, 0.0)))
		_add_bone_rot(_b_lower_arm_r, Quaternion.from_euler(Vector3(bar_push * 0.35, 0.0, 0.0)))

	if _hide_head:
		_apply_head_visibility()


## Computes clean, drift-free rider-space bone rotations + exact analytic 2-bone IK
## for Mixamo skeletons so gloved hands lock onto the exact handlebar grips and boots
## rest squarely on the exact footpegs (or plant flat on the road when stopped).
func _apply_mixamo_pose() -> void:
	if _skel == null:
		return

	var breath := sin(_t * 2.0) * 0.014
	var idle_look := sin(_t * 0.65) * 0.14 if state == State.STOPPED_FOOT_DOWN else 0.0

	if state == State.CAMP_RELAXING:
		_apply_mixamo_camp_pose(breath)
		return
	if state == State.DISMOUNTED_IDLE:
		_skel.reset_bone_poses()
		return

	# --- 1. Hips, Relaxed Upright ADV Touring Spine, Dropped Shoulders & Gaze ---
	# Big ADV tourer cruising posture:
	# - Settled comfortably back in the contoured touring saddle (not jammed onto the tank!).
	# - Relaxed, tall upright torso (~11-12 deg gentle touring posture, open chest).
	# - Dropped, loose shoulders; relaxed lower elbows; level horizon-scanning gaze.
	# - Subtle knee/hip bump absorption and smooth reach follow-through at full steering lock.
	var jolt_drop := clampf(_smooth_jolt * 0.10, -0.028, 0.038)
	var steer_hip_x := -_steer_now * 0.09
	var steer_hip_z := absf(_steer_now) * 0.085
	_set_mixamo_hip_offset(Vector3(0.035 * _foot_down_blend + steer_hip_x, -0.055 * _foot_down_blend - jolt_drop, steer_hip_z))
	_set_mixamo_rot(_b_hips, Vector3(deg_to_rad(8.0), 0.0, 0.0))

	var torso_pitch := clampf(_smooth_slope * 0.16 - _smooth_throttle * 0.06 + _smooth_jolt * 0.18 + breath, -0.16, 0.20)
	var lock_lean := absf(_steer_now) * 0.48
	# Subtle counter-weight roll toward the outer grip at low-speed steering lock (+Z tilts right/-X)
	# blended smoothly into natural corner body-lean at speed.
	var steer_counter_roll := _steer_now * lerpf(0.32, 0.10, _smooth_speed_f)
	var torso_roll := steer_counter_roll - _steer_now * 0.10 * _smooth_speed_f
	var torso_steer_yaw := _steer_now * 0.20
	var look_yaw := _smooth_steer * 0.55 + idle_look

	# Relaxed upright big-ADV cruising back (~12 deg total, tall & effortless!).
	var sp_pitch := deg_to_rad(3.0) + torso_pitch * 0.35 + lock_lean * 0.26
	var sp1_pitch := deg_to_rad(1.5) + torso_pitch * 0.35 + lock_lean * 0.36
	var sp2_pitch := deg_to_rad(-1.0) + torso_pitch * 0.30 + lock_lean * 0.38
	var sp2_yaw := torso_steer_yaw * 0.40
	var sp2_roll := torso_roll * 0.40

	_set_mixamo_rot(_b_spine, Vector3(sp_pitch, torso_steer_yaw * 0.22, torso_roll * 0.25))
	_set_mixamo_rot(_b_spine1, Vector3(sp1_pitch, torso_steer_yaw * 0.38, torso_roll * 0.35))
	_set_mixamo_rot(_b_spine2, Vector3(sp2_pitch, sp2_yaw, sp2_roll))

	# Level, poised head gazing comfortably across the Himalayan valley.
	var head_pitch := clampf(deg_to_rad(-11.5) - _smooth_slope * 0.18 - lock_lean * 0.78 + breath * 0.30, -0.52, 0.18)
	var head_yaw_comp := look_yaw - torso_steer_yaw * 0.78
	_set_mixamo_rot(_b_neck, Vector3(head_pitch * 0.45, head_yaw_comp * 0.45, -torso_roll * 0.35))
	_set_mixamo_rot(_b_head, Vector3(head_pitch * 0.55, head_yaw_comp * 0.55, -torso_roll * 0.45 - _smooth_steer * 0.10))

	# Dropped, completely relaxed touring shoulders.
	var sh_yaw_l := deg_to_rad(-6.0) + _steer_now * 0.12
	var sh_yaw_r := deg_to_rad(6.0) + _steer_now * 0.12
	_set_mixamo_rot(_b_shoulder_l, Vector3(deg_to_rad(3.0), sh_yaw_l, deg_to_rad(5.0)))
	_set_mixamo_rot(_b_shoulder_r, Vector3(deg_to_rad(3.0), sh_yaw_r, deg_to_rad(-5.0)))

	# Natural adult sleeve reach (+16% along upper/forearm rest bone vectors — zero glove
	# distortion!) so the stylized cozy rider can sit relaxed far back in a big ADV saddle
	# with softly bent touring elbows and 0-mm handlebar grip lock even at full steering lock.
	_set_arm_reach_scale(1.16)

	# --- 2. Analytic 2-Bone Arm IK -> Rigidly Stitched to Live Handlebar Grip Sockets! ---
	var seat_off := _rider_root.position if _rider_root != null else Vector3.ZERO
	var r_scale := maxf(_rider_root.scale.x, 0.1) if _rider_root != null else 1.0
	var grip_base := _bike_def.rider_grip_target if _bike_def != null else Vector3(0.35, 1.15, 0.28)
	var peg_base := _bike_def.rider_peg_target if _bike_def != null else Vector3(0.24, 0.36, -0.10)

	var grip_l_xform := Transform3D.IDENTITY
	var grip_r_xform := Transform3D.IDENTITY
	if _rig != null and _rig.has_live_grip_sockets():
		# Read the exact live 3D transform of the handlebar's left & right grip sockets
		# (0-frame lag, exact steering pivot, exact rake axis!).
		grip_l_xform = _rig.get_grip_transform_in_rider_space(_rider_root, true)
		grip_r_xform = _rig.get_grip_transform_in_rider_space(_rider_root, false)
	else:
		var steer_pivot := Vector3(0.0, grip_base.y, grip_base.z + 0.08)
		var steer_basis := Basis(Vector3.UP, _steer_now)
		var gl := (steer_pivot + steer_basis * (Vector3(grip_base.x, grip_base.y, grip_base.z) - steer_pivot) - seat_off) / r_scale
		var gr := (steer_pivot + steer_basis * (Vector3(-grip_base.x, grip_base.y, grip_base.z) - steer_pivot) - seat_off) / r_scale
		grip_l_xform = Transform3D(steer_basis, gl)
		grip_r_xform = Transform3D(steer_basis, gr)

	# Place wrist right behind the rubber grip in the GRIP'S OWN rotated frame so the
	# hollow of each closed gloved fist wraps directly around the handlebar tube at every steer angle!
	var wrist_l_rider := grip_l_xform.origin + grip_l_xform.basis * Vector3(0.0, -0.014, -0.075)
	var wrist_r_rider := grip_r_xform.origin + grip_r_xform.basis * Vector3(0.0, -0.014, -0.075)

	# Jointly verify both arms have comfortable reach (never lets one side overwrite the other!).
	_ensure_both_arms_reach(wrist_l_rider, wrist_r_rider, sh_yaw_l, sh_yaw_r, sp2_pitch, sp2_yaw, sp2_roll, head_pitch, head_yaw_comp)

	# Relaxed, softly dropped ADV touring elbows (natural highway cruising bend, not stiff motocross wings).
	var elbow_pole_l := (grip_l_xform.basis * Vector3(0.62, -0.74, -0.26)).normalized()
	var elbow_pole_r := (grip_r_xform.basis * Vector3(-0.62, -0.74, -0.26)).normalized()

	_solve_two_bone_ik(
		_b_upper_arm_l, _b_lower_arm_l, _b_hand_l,
		wrist_l_rider,
		elbow_pole_l,
		true
	)
	_solve_two_bone_ik(
		_b_upper_arm_r, _b_lower_arm_r, _b_hand_r,
		wrist_r_rider,
		elbow_pole_r,
		true
	)

	# Pronate hands so palms face DOWN onto the horizontal handlebar grips, thumbs tucked
	# inward against the controls, and knuckles up—locked 1:1 to the exact handlebar basis!
	var hand_l_basis := grip_l_xform.basis * Basis(Vector3.UP, deg_to_rad(14.0)) * Basis(Vector3.RIGHT, deg_to_rad(-88.0)) * Basis(Vector3.UP, deg_to_rad(-76.0))
	var hand_r_basis := grip_r_xform.basis * Basis(Vector3.UP, deg_to_rad(-14.0)) * Basis(Vector3.RIGHT, deg_to_rad(-88.0)) * Basis(Vector3.UP, deg_to_rad(76.0))
	_align_bone_basis(_b_hand_l, hand_l_basis)
	_align_bone_basis(_b_hand_r, hand_r_basis)

	# Curl all finger segments tightly around the front & underside of the grips!
	_curl_hand_fingers(_b_fingers_l, true, 1.05)
	_curl_hand_fingers(_b_fingers_r, false, 1.05)

	# --- 3. Analytic 2-Bone Leg IK -> Relaxed Touring Knee Angle & Balls of Feet on Pegs ---
	# Convert bike-local peg & ground coordinates cleanly into rider-root local space (accounting for r_scale!).
	var ankle_r_rider := (Vector3(-peg_base.x, peg_base.y + 0.105, peg_base.z - 0.068) - seat_off) / r_scale
	var ankle_l_peg := (Vector3(peg_base.x, peg_base.y + 0.105, peg_base.z - 0.068) - seat_off) / r_scale
	# Keep the left boot sole planted cleanly ON the road/ground surface (zero sink at r_scale = 1.05..1.12!).
	var ground_y := 0.155 * r_scale
	if _bike_def != null and not is_equal_approx(_bike_def.model_scale, 1.0):
		ground_y += _bike_def.model_y_offset
	var ankle_l_ground := (Vector3(peg_base.x + 0.17, ground_y, peg_base.z + 0.05) - seat_off) / r_scale
	var ankle_l_rider := ankle_l_peg.lerp(ankle_l_ground, _foot_down_blend)

	# Relaxed touring knees lightly resting by the sculpted tank cutouts.
	var knee_pole_r := Vector3(-0.22, 0.16, 0.96).normalized()
	var knee_pole_l := Vector3(lerpf(0.22, 0.52, _foot_down_blend), 0.16, lerpf(0.96, 0.80, _foot_down_blend)).normalized()

	_solve_two_bone_ik(_b_up_leg_r, _b_leg_r, _b_foot_r, ankle_r_rider, knee_pole_r, false)
	_solve_two_bone_ik(_b_up_leg_l, _b_leg_l, _b_foot_l, ankle_l_rider, knee_pole_l, false)

	# Slight natural heel-down / toes-parallel poise on pegs; flat & stable when left foot is down.
	_align_bone_world(_b_foot_r, Vector3(deg_to_rad(10.0), deg_to_rad(-3.0), 0.0))
	var l_foot_pitch := lerpf(deg_to_rad(10.0), deg_to_rad(0.0), _foot_down_blend)
	var l_foot_yaw := lerpf(deg_to_rad(3.0), deg_to_rad(12.0), _foot_down_blend)
	_align_bone_world(_b_foot_l, Vector3(l_foot_pitch, l_foot_yaw, 0.0))


func _apply_mixamo_camp_pose(breath: float) -> void:
	_set_arm_reach_scale(1.0)
	# Cozy seated campfire pose: sitting on camp log, leaning slightly forward warming hands.
	_set_mixamo_hip_offset(Vector3(0.0, -0.34, 0.0))
	_set_mixamo_rot(_b_hips, Vector3(deg_to_rad(4.0), 0.0, 0.0))
	_set_mixamo_rot(_b_spine, Vector3(deg_to_rad(6.0) + breath, 0.0, 0.0))
	_set_mixamo_rot(_b_spine1, Vector3(deg_to_rad(7.0) + breath, 0.0, 0.0))
	_set_mixamo_rot(_b_spine2, Vector3(deg_to_rad(5.0), 0.0, 0.0))
	_set_mixamo_rot(_b_neck, Vector3(deg_to_rad(-6.0), sin(_t * 0.45) * 0.08, 0.0))
	_set_mixamo_rot(_b_head, Vector3(deg_to_rad(-6.0), sin(_t * 0.45) * 0.10, 0.0))

	_set_mixamo_rot(_b_shoulder_l, Vector3(deg_to_rad(4.0), deg_to_rad(-6.0), 0.0))
	_set_mixamo_rot(_b_shoulder_r, Vector3(deg_to_rad(4.0), deg_to_rad(6.0), 0.0))

	# Hands gently held out warming over the crackling bonfire.
	_solve_two_bone_ik(_b_upper_arm_l, _b_lower_arm_l, _b_hand_l, Vector3(0.16, 0.72, 0.42), Vector3(0.65, -0.65, -0.35).normalized(), true)
	_solve_two_bone_ik(_b_upper_arm_r, _b_lower_arm_r, _b_hand_r, Vector3(-0.16, 0.72, 0.42), Vector3(-0.65, -0.65, -0.35).normalized(), true)

	# Boots resting comfortably on the ground in front of the camp log.
	_solve_two_bone_ik(_b_up_leg_l, _b_leg_l, _b_foot_l, Vector3(0.16, 0.12, 0.36), Vector3(0.22, 0.25, 0.94).normalized(), false)
	_solve_two_bone_ik(_b_up_leg_r, _b_leg_r, _b_foot_r, Vector3(-0.16, 0.12, 0.36), Vector3(-0.22, 0.25, 0.94).normalized(), false)
	_align_bone_world(_b_foot_l, Vector3(0.0, deg_to_rad(10.0), 0.0))
	_align_bone_world(_b_foot_r, Vector3(0.0, deg_to_rad(-10.0), 0.0))


## Exact analytic 2-bone IK solver in Skeleton3D space.
## Resets the 2-bone chain to its clean rest orientation first (eliminating twist drift),
## solves the exact Law-of-Cosines mid-joint position toward target_rider along pole_rider,
## and applies exact swing rotations to bones A (upper) and B (lower).
func _solve_two_bone_ik(
	b_a: int, b_b: int, b_c: int,
	target_rider: Vector3, pole_rider: Vector3,
	_is_arm: bool
) -> void:
	if b_a < 0 or b_b < 0 or b_c < 0 or _skel == null:
		return

	# Reset upper & lower bones to rest orientation so there is zero twist accumulation.
	_skel.set_bone_pose_rotation(b_a, _skel.get_bone_rest(b_a).basis.orthonormalized().get_rotation_quaternion())
	_skel.set_bone_pose_rotation(b_b, _skel.get_bone_rest(b_b).basis.orthonormalized().get_rotation_quaternion())

	var pos_a := _skel.get_bone_global_pose(b_a).origin
	var pos_b := _skel.get_bone_global_pose(b_b).origin
	var pos_c := _skel.get_bone_global_pose(b_c).origin

	var len1 := pos_a.distance_to(pos_b)
	var len2 := pos_b.distance_to(pos_c)
	if len1 < 0.0001 or len2 < 0.0001:
		return

	# Convert Rider-Root local target & pole into Skeleton3D space.
	var target_skel := _rider_point_to_skel(target_rider)
	var pole_skel := (_skel_to_rider.inverse() * pole_rider).normalized()

	var to_target := target_skel - pos_a
	var raw_dist := to_target.length()
	if raw_dist < 0.0001:
		return

	var min_d := absf(len1 - len2) + 0.02 * (len1 + len2)
	var max_d := (len1 + len2) * (0.998 if _is_arm else 0.992)
	var d := clampf(raw_dist, min_d, max_d)
	var dir_at := to_target / raw_dist
	var clamped_target := pos_a + dir_at * d

	# Law of Cosines for mid-joint B position.
	var x_proj := (len1 * len1 - len2 * len2 + d * d) / (2.0 * d)
	var h := sqrt(maxf(0.0, len1 * len1 - x_proj * x_proj))

	var pole_perp := pole_skel - dir_at * pole_skel.dot(dir_at)
	if pole_perp.length_squared() < 0.0001:
		pole_perp = dir_at.cross(Vector3.UP)
		if pole_perp.length_squared() < 0.0001:
			pole_perp = dir_at.cross(Vector3.RIGHT)
	pole_perp = pole_perp.normalized()

	var desired_b := pos_a + dir_at * x_proj + pole_perp * h

	# Step 1: Swing bone A so (pos_b - pos_a) points directly at (desired_b - pos_a).
	var cur_dir1 := (pos_b - pos_a).normalized()
	var des_dir1 := (desired_b - pos_a).normalized()
	var swing1 := Quaternion(cur_dir1, des_dir1)
	_apply_skel_swing(b_a, swing1)

	# Step 2: Re-read updated B & C, then swing bone B so (pos_c - pos_b) hits clamped_target!
	var new_b := _skel.get_bone_global_pose(b_b).origin
	var new_c := _skel.get_bone_global_pose(b_c).origin
	var cur_dir2 := (new_c - new_b).normalized()
	var des_dir2 := (clamped_target - new_b).normalized()
	var swing2 := Quaternion(cur_dir2, des_dir2)
	_apply_skel_swing(b_b, swing2)


## Smoothly scales upper-arm and forearm segment lengths along their rest bone vectors
## (keeping gloves/hands unstretched!) so the rider reaches wide ADV handlebars comfortably
## from a relaxed back-in-the-saddle touring seat position.
func _set_arm_reach_scale(mul: float) -> void:
	if _skel == null:
		return
	for b_idx: int in [_b_lower_arm_l, _b_hand_l, _b_lower_arm_r, _b_hand_r]:
		if b_idx >= 0:
			_skel.set_bone_pose_position(b_idx, _skel.get_bone_rest(b_idx).origin * mul)


## Jointly checks BOTH arms against their exact handlebar wrist targets so neither side
## overwrites the other, adding only the minimal gentle forward/outward chest follow-through
## needed when turning near full steering lock.
func _ensure_both_arms_reach(
	target_l_rider: Vector3, target_r_rider: Vector3,
	base_yaw_l: float, base_yaw_r: float,
	sp2_pitch: float, sp2_yaw: float, sp2_roll: float,
	head_pitch: float, head_yaw_comp: float
) -> void:
	if _skel == null:
		return
	var def_l := _arm_reach_shortfall(_b_upper_arm_l, _b_lower_arm_l, _b_hand_l, target_l_rider)
	var def_r := _arm_reach_shortfall(_b_upper_arm_r, _b_lower_arm_r, _b_hand_r, target_r_rider)
	if def_l <= 0.0 and def_r <= 0.0:
		return
	if _b_spine2 >= 0:
		var max_def := maxf(def_l, def_r)
		var chest_pitch := clampf(max_def * 2.5, 0.0, deg_to_rad(18.0))
		# Roll gently toward whichever grip needs more reach (-roll for left, +roll for right).
		var chest_roll := clampf((def_r - def_l) * 2.2, -deg_to_rad(14.0), deg_to_rad(14.0))
		_set_mixamo_rot(_b_spine2, Vector3(sp2_pitch + chest_pitch, sp2_yaw, sp2_roll + chest_roll))
		_set_mixamo_rot(_b_neck, Vector3((head_pitch - chest_pitch) * 0.45, head_yaw_comp * 0.45, -chest_roll * 0.45))
		_set_mixamo_rot(_b_head, Vector3((head_pitch - chest_pitch) * 0.55, head_yaw_comp * 0.55, -chest_roll * 0.55))
	# Mild per-side clavicle follow-through if either side is still marginally tight.
	var rem_l := _arm_reach_shortfall(_b_upper_arm_l, _b_lower_arm_l, _b_hand_l, target_l_rider)
	if rem_l > 0.0 and _b_shoulder_l >= 0:
		var extra_l := clampf(rem_l * 1.6, 0.0, deg_to_rad(12.0))
		_set_mixamo_rot(_b_shoulder_l, Vector3(deg_to_rad(3.0), base_yaw_l - extra_l, deg_to_rad(5.0)))
	var rem_r := _arm_reach_shortfall(_b_upper_arm_r, _b_lower_arm_r, _b_hand_r, target_r_rider)
	if rem_r > 0.0 and _b_shoulder_r >= 0:
		var extra_r := clampf(rem_r * 1.6, 0.0, deg_to_rad(12.0))
		_set_mixamo_rot(_b_shoulder_r, Vector3(deg_to_rad(3.0), base_yaw_r + extra_r, deg_to_rad(-5.0)))


func _arm_reach_shortfall(b_upper: int, b_lower: int, b_hand: int, target_rider: Vector3) -> float:
	if b_upper < 0 or b_lower < 0 or b_hand < 0 or _skel == null:
		return 0.0
	var pos_a := _skel.get_bone_global_pose(b_upper).origin
	var pos_b := _skel.get_bone_global_pose(b_lower).origin
	var pos_c := _skel.get_bone_global_pose(b_hand).origin
	var arm_len := pos_a.distance_to(pos_b) + pos_b.distance_to(pos_c)
	if arm_len < 0.0001:
		return 0.0
	var dist := pos_a.distance_to(_rider_point_to_skel(target_rider))
	var safe_reach := arm_len * 0.975
	return maxf(0.0, (dist - safe_reach) / arm_len)


## Applies a skeleton-space swing quaternion onto bone_idx cleanly in bone-local space.
func _apply_skel_swing(bone_idx: int, swing_skel: Quaternion) -> void:
	var cur_g := _skel.get_bone_global_pose(bone_idx).basis.orthonormalized()
	var delta_local := cur_g.inverse() * Basis(swing_skel) * cur_g
	var cur_local := _skel.get_bone_pose_rotation(bone_idx)
	_skel.set_bone_pose_rotation(bone_idx, (cur_local * delta_local.get_rotation_quaternion()).normalized())


## Sets a terminal bone (Foot or Hand) to an exact rider-space orientation relative
## to its standing rest pose—keeping boot soles flat regardless of leg bend!
func _align_bone_world(bone_idx: int, rider_euler: Vector3) -> void:
	_align_bone_basis(bone_idx, Basis.from_euler(rider_euler))


func _align_bone_basis(bone_idx: int, r_rider: Basis) -> void:
	if bone_idx < 0 or _skel == null:
		return
	var p_idx := _skel.get_bone_parent(bone_idx)
	var parent_g := _skel.get_bone_global_pose(p_idx).basis.orthonormalized() if p_idx >= 0 else Basis.IDENTITY
	var rest_g := _skel.get_bone_global_rest(bone_idx).basis.orthonormalized()
	var r_skel := _skel_to_rider.inverse() * r_rider * _skel_to_rider
	var desired_g := r_skel * rest_g
	var local_b := parent_g.inverse() * desired_g
	_skel.set_bone_pose_rotation(bone_idx, local_b.orthonormalized().get_rotation_quaternion())


## Curls Mixamo mitten-finger bones (Index1/2/3) inward toward the palm to tightly
## grip the motorcycle handlebar. In rest A-pose, left fingers extend along -Y and
## bend toward the palm (-X in rider space) via a negative rotation around +Z (left)
## or positive rotation around +Z (right).
func _curl_hand_fingers(finger_bones: Array[int], is_left: bool, strength: float) -> void:
	if _skel == null or finger_bones.is_empty():
		return
	var angles_deg: Array[float] = [62.0, 74.0, 56.0]
	var sign_z: float = -1.0 if is_left else 1.0
	for i: int in range(finger_bones.size()):
		var b_idx: int = finger_bones[i]
		var deg: float = angles_deg[mini(i, angles_deg.size() - 1)] * strength
		# Apply curl cleanly in bone-local space relative to rest pose so it works
		# identically at any hand pronation or steering angle!
		var g_rest := _skel.get_bone_global_rest(b_idx).basis.orthonormalized()
		var curl_rider := Basis(Vector3.BACK, deg_to_rad(deg * sign_z))
		var curl_skel := _skel_to_rider.inverse() * curl_rider * _skel_to_rider
		var curl_bone := g_rest.inverse() * curl_skel * g_rest
		var rest_q := _skel.get_bone_rest(b_idx).basis.orthonormalized().get_rotation_quaternion()
		_skel.set_bone_pose_rotation(b_idx, (rest_q * curl_bone.get_rotation_quaternion()).normalized())


func _rider_point_to_skel(p_rider: Vector3) -> Vector3:
	return (_skel_to_rider.inverse() * (p_rider - _skel_origin_in_rider)) / maxf(_skel_scale, 0.001)


func _set_mixamo_hip_offset(rider_offset: Vector3) -> void:
	if _b_hips < 0 or _skel == null:
		return
	var rest_pos := _skel.get_bone_rest(_b_hips).origin
	var skel_offset := (_skel_to_rider.inverse() * rider_offset) / maxf(_skel_scale, 0.001)
	_skel.set_bone_pose_position(_b_hips, rest_pos + skel_offset)


## Applies a desired rider-root-space Euler rotation (XYZ) cleanly onto a Mixamo
## bone relative to its rest pose, compensating for Mixamo bone rolls & armature axes.
func _set_mixamo_rot(bone_idx: int, rider_euler: Vector3) -> void:
	if bone_idx < 0 or _skel == null:
		return
	var r_rider := Basis.from_euler(rider_euler)
	var r_skel := _skel_to_rider.inverse() * r_rider * _skel_to_rider
	var g_rest := _skel.get_bone_global_rest(bone_idx).basis.orthonormalized()
	var r_bone := g_rest.inverse() * r_skel * g_rest
	var rest_q := _skel.get_bone_rest(bone_idx).basis.orthonormalized().get_rotation_quaternion()
	var final_q := (rest_q * r_bone.get_rotation_quaternion()).normalized()
	_skel.set_bone_pose_rotation(bone_idx, final_q)


func _compute_skel_frame() -> void:
	_skel_to_rider = Basis.IDENTITY
	_skel_scale = 1.0
	_skel_origin_in_rider = Vector3.ZERO
	if _skel == null or _rider_root == null:
		return
	var t_accum := Transform3D.IDENTITY
	var cur: Node = _skel
	while cur != null and cur is Node3D and cur != _rider_root:
		var n3 := cur as Node3D
		t_accum = n3.transform * t_accum
		cur = cur.get_parent()
	_skel_to_rider = t_accum.basis.orthonormalized()
	_skel_scale = clampf(t_accum.basis.get_scale().x, 0.002, 10.0)
	_skel_origin_in_rider = t_accum.origin


func _add_bone_rot(bone_idx: int, delta_rot: Quaternion) -> void:
	if bone_idx < 0 or _skel == null:
		return
	var cur := _skel.get_bone_pose_rotation(bone_idx)
	var base := cur
	if _last_result.has(bone_idx) and cur.is_equal_approx(_last_result[bone_idx] as Quaternion):
		base = cur * (_last_applied[bone_idx] as Quaternion).inverse()
	var next_rot := (base * delta_rot).normalized()
	_skel.set_bone_pose_rotation(bone_idx, next_rot)
	_last_applied[bone_idx] = delta_rot
	_last_result[bone_idx] = next_rot


func _find_bone(bone_name: String) -> int:
	if _skel == null:
		return -1
	return _skel.find_bone(bone_name)


func _find_mixamo_bone(suffix: String) -> int:
	if _skel == null:
		return -1
	for prefix: String in ["mixamorig_", "mixamorig:", ""]:
		var idx := _skel.find_bone(prefix + suffix)
		if idx >= 0 and (prefix != "" or _skel.find_bone("LeftUpLeg") >= 0):
			return idx
	return -1


func _find_clip(needle: String) -> String:
	if _anim == null:
		return ""
	for anim_name in _anim.get_animation_list():
		if needle in anim_name.to_lower():
			return anim_name
	return ""


func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null
