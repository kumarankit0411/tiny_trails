class_name BikeBuilder
extends RefCounted

## Builds the fictional Kestrel 230 — a rounded, rally-style ADV bike and rider.
## The hero model is authored in Blender and exported as a rigged GLB: its
## armature carries the steering, fork travel, rear swingarm and wheel spin so
## the suspension really moves. A primitive build remains as a safe fallback.

const TIRE := Color(0.07, 0.07, 0.075)
const RIM := Color(0.64, 0.65, 0.66)
const BLACK := Color(0.10, 0.10, 0.11)
const METAL := Color(0.52, 0.53, 0.54)
const DARK_METAL := Color(0.30, 0.31, 0.32)
const SEAT := Color(0.10, 0.10, 0.11)
const GLASS := Color(0.62, 0.78, 0.82, 0.30)
const WHITE := Color(0.94, 0.94, 0.90)
const BLUE := Color(0.16, 0.36, 0.66)
const ACCENT := Color(0.90, 0.36, 0.20)
const LUGGAGE := Color(0.42, 0.35, 0.25)
const PANT := Color(0.17, 0.18, 0.20)
const BOOT := Color(0.27, 0.19, 0.13)
const GLOVE := Color(0.18, 0.15, 0.12)

const IMPORTED_BIKE := "res://Assets/Models/Bike/kestrel230.glb"
const IMPORTED_RIDER := "res://Assets/Models/Rider/rider_cozy.glb"

static func build(parent: Node3D, body_color: Color = BLUE, with_rider: bool = true) -> Dictionary:
	var bike_def := BikeRegistry.kestrel_230()
	bike_def.primary_color = body_color
	var loadout := RiderLoadout.default_loadout()
	var adapter := build_rig(parent, bike_def, loadout, with_rider)
	return adapter.to_legacy_dict()


static func build_rig(parent: Node3D, bike_def: BikeDefinition = null, loadout: RiderLoadout = null, with_rider: bool = true) -> BikeRigAdapter:
	var def := bike_def if bike_def != null else BikeRegistry.kestrel_230()
	var gear := loadout if loadout != null else RiderLoadout.default_loadout()
	var imported := _build_imported_rig(parent, def, gear, with_rider)
	if imported != null:
		return imported
	return _build_procedural_rig(parent, def, gear, with_rider)


## Loads a Blender/Tripo-authored bike GLB (supports 5-bone skeletal rigs,
## node-segmented rigs, and single-mesh sculpted GLBs cleanly).
static func _build_imported_rig(parent: Node3D, bike_def: BikeDefinition, loadout: RiderLoadout, with_rider: bool) -> BikeRigAdapter:
	var model_path := bike_def.model_path
	if model_path.is_empty() or not ResourceLoader.exists(model_path):
		return null
	var packed = load(model_path)
	if not (packed is PackedScene):
		return null

	var visuals := Node3D.new()
	visuals.name = "Visuals"
	parent.add_child(visuals)
	var model := (packed as PackedScene).instantiate() as Node3D
	model.name = bike_def.display_name.replace(" ", "")
	model.rotation.y = bike_def.model_yaw_offset
	model.scale = Vector3.ONE * bike_def.model_scale
	model.position.y = bike_def.model_y_offset
	visuals.add_child(model)

	for hidden_name in bike_def.hidden_meshes:
		_hide_mesh(model, hidden_name)

	var skeleton := _find_skeleton(model)
	var has_5bone := false
	var rest_rot: Array[Quaternion] = []
	var rest_pos: Array[Vector3] = []
	var bone_steer := -1
	var bone_fork := -1
	var bone_swing := -1
	var bone_wheel_f := -1
	var bone_wheel_r := -1

	if skeleton != null:
		bone_steer = skeleton.find_bone(bike_def.bone_steer)
		bone_fork = skeleton.find_bone(bike_def.bone_fork)
		bone_swing = skeleton.find_bone(bike_def.bone_swing)
		bone_wheel_f = skeleton.find_bone(bike_def.bone_wheel_f)
		bone_wheel_r = skeleton.find_bone(bike_def.bone_wheel_r)
		if bone_steer >= 0 and bone_fork >= 0 and bone_swing >= 0 and bone_wheel_f >= 0 and bone_wheel_r >= 0:
			has_5bone = true
			for i in skeleton.get_bone_count():
				var rest := skeleton.get_bone_rest(i)
				rest_rot.append(rest.basis.get_rotation_quaternion())
				rest_pos.append(rest.origin)

	# Attach rider at 1:1 world scale (inside model for 1:1 rigged bikes, or on visuals for scaled GLBs).
	var rider_parts: Array = [null, null]
	if with_rider:
		if is_equal_approx(bike_def.model_scale, 1.0):
			rider_parts = _add_imported_rider(model, bike_def)
		else:
			var rider_anchor := Node3D.new()
			rider_anchor.name = "RiderAnchor"
			rider_anchor.rotation.y = PI
			visuals.add_child(rider_anchor)
			rider_parts = _add_imported_rider(rider_anchor, bike_def)

	var adapter := BikeRigAdapter.new()
	adapter.visuals = visuals
	adapter.model_root = model
	if has_5bone:
		adapter.skeleton = skeleton
		adapter.bone_steer = bone_steer
		adapter.bone_fork = bone_fork
		adapter.bone_swing = bone_swing
		adapter.bone_wheel_f = bone_wheel_f
		adapter.bone_wheel_r = bone_wheel_r
		adapter.rest_rot = rest_rot
		adapter.rest_pos = rest_pos
	else:
		# Optional node-segmented GLB support (FrontSteer / FrontForkLower / FrontWheel / RearSwingarm / RearWheel).
		adapter.front_steer = _find_node3d_by_hint(model, "frontsteer")
		adapter.front_fork_lower = _find_node3d_by_hint(model, "frontforklower")
		adapter.front_wheel = _find_node3d_by_hint(model, "frontwheel")
		adapter.rear_swingarm = _find_node3d_by_hint(model, "rearswingarm")
		adapter.rear_shock_spring = _find_node3d_by_hint(model, "monoshockspring")
		adapter.rear_wheel = _find_node3d_by_hint(model, "rearwheel")
		adapter.model_scale = bike_def.model_scale
		if adapter.front_fork_lower != null:
			adapter.front_fork_lower_rest_pos = adapter.front_fork_lower.position
		if adapter.front_wheel != null:
			adapter.front_wheel_rest_pos = adapter.front_wheel.position
		if adapter.rear_wheel != null:
			adapter.rear_wheel_rest_pos = adapter.rear_wheel.position

	adapter.rider = rider_parts[0] as Node3D
	adapter.rider_anim = rider_parts[1] as AnimationPlayer
	adapter.wheel_spin_sign = bike_def.wheel_spin_sign
	adapter.dash_mesh = _find_mesh_by_hint(model, bike_def.dash_mesh_name)
	adapter.luggage_nodes = _find_luggage_nodes(model, bike_def.luggage_mesh_names)

	# If an imported bike GLB has no built-in dash screen or panniers, attach clean cozy ones!
	if adapter.dash_mesh == null:
		adapter.dash_mesh = _attach_fallback_dash(visuals, bike_def)
	if adapter.luggage_nodes.is_empty():
		adapter.luggage_nodes = _attach_fallback_panniers(visuals, bike_def)

	adapter.set_luggage_visible(loadout.saddlebags_loaded)
	_apply_cozy_toon_materials(model, bike_def.dash_mesh_name)
	adapter.chain_material = _bind_drive_chain_shader(model)
	adapter.setup_grip_sockets(bike_def)
	if adapter.rider != null:
		_apply_cozy_toon_materials(adapter.rider, "")
		RiderGearManager.apply(adapter.rider, loadout)
	return adapter


static func _find_node3d_by_hint(node: Node, needle: String) -> Node3D:
	if node is Node3D and needle in node.name.to_lower():
		return node as Node3D
	for child in node.get_children():
		var found := _find_node3d_by_hint(child, needle)
		if found != null:
			return found
	return null


static func _attach_fallback_dash(visuals: Node3D, bike_def: BikeDefinition) -> MeshInstance3D:
	var dash := MeshInstance3D.new()
	dash.name = "DashScreen"
	if bike_def.dash_style == "round":
		var disc := CylinderMesh.new()
		disc.top_radius = 0.056
		disc.bottom_radius = 0.056
		disc.height = 0.012
		disc.radial_segments = 24
		dash.mesh = disc
		dash.position = Vector3(0.0, 1.15, -0.58)
		dash.rotation = Vector3(0.95, 0.0, 0.0)
	else:
		var q := QuadMesh.new()
		q.size = Vector2(0.14, 0.075)
		dash.mesh = q
		dash.position = Vector3(0.0, 1.14, -0.56)
		dash.rotation = Vector3(-0.48, 0.0, 0.0)
	visuals.add_child(dash)
	return dash


static func _attach_fallback_panniers(visuals: Node3D, bike_def: BikeDefinition) -> Array[Node3D]:
	var out: Array[Node3D] = []
	var alu := Color(0.76, 0.77, 0.76)
	var trim := Color(0.18, 0.18, 0.20)
	var accent := bike_def.primary_color
	for side: float in [-1.0, 1.0]:
		var p := Node3D.new()
		p.name = "PannierL" if side < 0.0 else "PannierR"
		p.position = Vector3(side * 0.34, 0.72, 0.60)
		visuals.add_child(p)
		LowPoly.box(p, Vector3(0.20, 0.34, 0.42), Vector3.ZERO, alu, Vector3.ZERO, "Box")
		LowPoly.box(p, Vector3(0.215, 0.06, 0.435), Vector3(0.0, 0.185, 0.0), trim, Vector3.ZERO, "Lid")
		LowPoly.box(p, Vector3(0.21, 0.04, 0.30), Vector3(0.0, 0.0, 0.0), accent, Vector3.ZERO, "AccentStripe")
		out.append(p)
	return out


static func _apply_cozy_toon_materials(root: Node, dash_hint: String) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		var lower_name := mi.name.to_lower()
		# Preserve transparent glass/windscreen, dash screen, and animated drive chain materials.
		var is_dash := not dash_hint.is_empty() and dash_hint.to_lower() in lower_name
		if not is_dash and not ("drivechain" in lower_name) and not ("glass" in lower_name) and not ("screen" in lower_name) and not ("wind" in lower_name) and not ("lens" in lower_name):
			var mesh := mi.mesh
			if mesh != null:
				for surf in mesh.get_surface_count():
					var orig := mi.get_active_material(surf)
					if orig is BaseMaterial3D:
						var bm := orig as BaseMaterial3D
						if bm.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED or bm.emission_enabled:
							continue
						var toon := LowPoly.cozy_toon_material(bm.albedo_color, bm.albedo_texture, 0.0055, 0.06, 0.14)
						mi.set_surface_override_material(surf, toon)
	for child in root.get_children():
		_apply_cozy_toon_materials(child, dash_hint)


static func _bind_drive_chain_shader(model: Node) -> ShaderMaterial:
	var chain_mi := _find_mesh_by_hint(model, "drivechain")
	if chain_mi == null:
		return null
	var sh := load("res://Scripts/Shaders/drive_chain.gdshader") as Shader
	if sh == null:
		return null
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("chain_offset", 0.0)
	chain_mi.material_override = mat
	return mat


static func _hide_mesh(node: Node, target: String) -> void:
	if node.name == target and node is MeshInstance3D:
		(node as MeshInstance3D).visible = false
	for child in node.get_children():
		_hide_mesh(child, target)


static func _add_imported_rider(parent: Node3D, bike_def: BikeDefinition) -> Array:
	var rider_path := bike_def.rider_model_path if not bike_def.rider_model_path.is_empty() else IMPORTED_RIDER
	if not ResourceLoader.exists(rider_path):
		return [null, null]
	var packed = load(rider_path)
	if not (packed is PackedScene):
		return [null, null]
	var rider := (packed as PackedScene).instantiate() as Node3D
	rider.name = "Rider"
	rider.position = bike_def.rider_seat_offset
	rider.scale = Vector3.ONE * bike_def.rider_scale
	parent.add_child(rider)
	return [rider, _find_anim_player(rider)]


static func _find_anim_player(node: Node) -> AnimationPlayer:
	if node is AnimationPlayer:
		return node as AnimationPlayer
	for child in node.get_children():
		var found := _find_anim_player(child)
		if found:
			return found
	return null


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found:
			return found
	return null


static func _find_mesh_by_hint(node: Node, hint: String) -> MeshInstance3D:
	if hint.is_empty():
		return null
	var needle := hint.to_lower()
	if node is MeshInstance3D and needle in node.name.to_lower():
		return node as MeshInstance3D
	for child in node.get_children():
		var found := _find_mesh_by_hint(child, hint)
		if found != null:
			return found
	return null


static func _find_luggage_nodes(root: Node, hints: PackedStringArray) -> Array[Node3D]:
	var out: Array[Node3D] = []
	_collect_luggage_nodes(root, hints, out)
	return out


static func _collect_luggage_nodes(node: Node, hints: PackedStringArray, out: Array[Node3D]) -> void:
	if node is Node3D:
		var lower := node.name.to_lower()
		for h in hints:
			if not h.is_empty() and h.to_lower() in lower:
				out.append(node as Node3D)
				return
	for child in node.get_children():
		_collect_luggage_nodes(child, hints, out)


static func _build_procedural_rig(parent: Node3D, bike_def: BikeDefinition, loadout: RiderLoadout, with_rider: bool) -> BikeRigAdapter:
	var dict: Dictionary
	if bike_def.procedural_style == "tourer":
		dict = _build_sherpa_450(parent, bike_def, loadout, with_rider)
	else:
		dict = _build_procedural(parent, bike_def.primary_color, with_rider)
	var adapter := BikeRigAdapter.new()
	adapter.visuals = dict["visuals"] as Node3D
	adapter.model_root = adapter.visuals
	adapter.front_steer = dict["front_steer"] as Node3D
	adapter.front_wheel = dict["front_wheel"] as Node3D
	adapter.rear_wheel = dict["rear_wheel"] as Node3D
	adapter.rider = dict["rider"] as Node3D
	adapter.rider_anim = dict.get("rider_anim") as AnimationPlayer
	adapter.wheel_spin_sign = bike_def.wheel_spin_sign
	adapter.dash_mesh = _find_mesh_by_hint(adapter.visuals, bike_def.dash_mesh_name)
	adapter.luggage_nodes = _find_luggage_nodes(adapter.visuals, bike_def.luggage_mesh_names)
	adapter.set_luggage_visible(loadout.saddlebags_loaded)
	adapter.setup_grip_sockets(bike_def)
	return adapter


## Stylized cozy low-poly Sherpa 450 (Himalayan 450 homage):
## Round LED rally headlight, high beak, gold USD forks, circular Tripper dash,
## sculpted Kamet sand-gold teardrop tank, signature tubular tank exoskeleton,
## stepped touring saddle, removable ADV panniers, and animated CC0 rider.
static func _build_sherpa_450(parent: Node3D, bike_def: BikeDefinition, loadout: RiderLoadout, with_rider: bool) -> Dictionary:
	var visuals := Node3D.new()
	visuals.name = "Visuals"
	parent.add_child(visuals)

	var body_col := bike_def.primary_color
	var charcoal := Color(0.15, 0.16, 0.18)
	var fork_gold := Color(0.76, 0.61, 0.28)
	var chrome := Color(0.74, 0.75, 0.76)
	var saddle_col := Color(0.14, 0.12, 0.11)
	var pannier_alu := Color(0.76, 0.77, 0.76)
	var pannier_trim := Color(0.18, 0.18, 0.19)

	# Beefier 17" rear / 21" front stance.
	var rear_wheel := _wheel(visuals, Vector3(0, 0.37, 0.78), 0.37, 0.18, false, "RearWheel")

	var front_steer := Node3D.new()
	front_steer.name = "FrontSteer"
	front_steer.position = Vector3(0, 1.02, -0.74)
	visuals.add_child(front_steer)

	# Inverted gold USD front forks.
	for x in [-0.155, 0.155]:
		LowPoly.capsule_between(front_steer, Vector3(x, 0.15, 0.02), Vector3(x, -0.26, 0.02), 0.044, fork_gold, "ForkUpper")
		LowPoly.capsule_between(front_steer, Vector3(x, -0.26, 0.02), Vector3(x, -0.62, 0.02), 0.034, chrome, "ForkLower")
	LowPoly.capsule(front_steer, 0.046, 0.38, Vector3(0, 0.12, 0.02), charcoal, Vector3(0, 0, PI * 0.5), "TopClamp")
	LowPoly.capsule(front_steer, 0.046, 0.36, Vector3(0, -0.22, 0.02), charcoal, Vector3(0, 0, PI * 0.5), "BottomClamp")

	# Signature high beak + low mudguard.
	var beak := LowPoly.sphere(front_steer, 1.0, Vector3(0, -0.14, -0.34), body_col, Vector3(0.21, 0.055, 0.38), "HighBeak")
	beak.rotation.x = -0.20
	var mudguard := LowPoly.sphere(front_steer, 1.0, Vector3(0, -0.36, -0.08), charcoal, Vector3(0.18, 0.045, 0.34), "LowFender")
	mudguard.rotation.x = -0.10

	# Iconic round Himalayan LED headlight with chrome ring.
	var housing := LowPoly.cylinder(front_steer, 0.165, 0.14, Vector3(0, 0.24, -0.21), charcoal, Vector3(PI * 0.5, 0, 0), 22, "HeadlightHousing")
	housing.rotation.x = PI * 0.5
	var rim := LowPoly.cylinder(front_steer, 0.170, 0.028, Vector3(0, 0.24, -0.275), chrome, Vector3(PI * 0.5, 0, 0), 22, "HeadlightRim")
	rim.rotation.x = PI * 0.5
	var lens := LowPoly.cylinder(front_steer, 0.140, 0.016, Vector3(0, 0.24, -0.29), Color(1.0, 0.95, 0.80), Vector3(PI * 0.5, 0, 0), 20, "HeadlightLens")
	lens.rotation.x = PI * 0.5
	lens.material_override = LowPoly.emissive(Color(1.0, 0.94, 0.78), 1.6)

	# Tall touring clear windscreen.
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = GLASS
	screen_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	screen_mat.roughness = 0.08
	screen_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var screen := LowPoly.box(front_steer, Vector3(0.42, 0.44, 0.020), Vector3(0, 0.58, -0.06), Color.WHITE, Vector3(-0.30, 0, 0), "Windscreen")
	screen.material_override = screen_mat

	# Round circular Tripper-style 3D instrument pod!
	var pod := LowPoly.cylinder(front_steer, 0.105, 0.048, Vector3(0, 0.43, 0.05), charcoal, Vector3(0.95, 0, 0), 20, "DashPod")
	pod.rotation.x = 0.95
	var dash_q := QuadMesh.new()
	dash_q.size = Vector2(0.165, 0.165)
	var dash_mi := MeshInstance3D.new()
	dash_mi.name = "DashScreen_GEO"
	dash_mi.mesh = dash_q
	dash_mi.position = Vector3(0, 0.452, 0.072)
	dash_mi.rotation = Vector3(-0.62, 0.0, 0.0)
	front_steer.add_child(dash_mi)

	# Wide adventure handlebars, handguards, and round retro mirrors.
	LowPoly.capsule(front_steer, 0.024, 0.84, Vector3(0, 0.42, 0.14), charcoal, Vector3(0, 0, PI * 0.5), "Handlebar")
	for x in [-0.39, 0.39]:
		LowPoly.cylinder(front_steer, 0.036, 0.16, Vector3(x, 0.42, 0.14), BLACK, Vector3(0, 0, PI * 0.5), 12, "Grip")
		LowPoly.box(front_steer, Vector3(0.17, 0.09, 0.04), Vector3(x * 1.02, 0.43, 0.02), charcoal, Vector3(0, x * 0.5, 0), "Handguard")
		LowPoly.capsule_between(front_steer, Vector3(x * 0.84, 0.47, 0.13), Vector3(x * 0.96, 0.67, 0.10), 0.012, charcoal, "MirrorStem")
		LowPoly.cylinder(front_steer, 0.068, 0.022, Vector3(x * 0.98, 0.70, 0.10), charcoal, Vector3(PI * 0.5, 0, 0), 16, "Mirror")

	var front_wheel := _wheel(front_steer, Vector3(0, -0.63, 0.0), 0.39, 0.14, true, "FrontWheel")

	# 452 cc liquid-cooled engine block, radiator, and aluminum bash plate.
	LowPoly.box(visuals, Vector3(0.38, 0.44, 0.54), Vector3(0, 0.58, 0.0), charcoal, Vector3.ZERO, "Engine")
	LowPoly.box(visuals, Vector3(0.34, 0.28, 0.08), Vector3(0, 0.78, -0.44), DARK_METAL, Vector3(0.14, 0, 0), "Radiator")
	LowPoly.box(visuals, Vector3(0.46, 0.05, 0.58), Vector3(0, 0.34, -0.02), chrome, Vector3(0.12, 0, 0), "SkidPlate")

	# Tubular steel frame & swingarm.
	for sx in [-1.0, 1.0]:
		LowPoly.capsule_between(visuals, Vector3(sx * 0.15, 0.94, -0.34), Vector3(sx * 0.16, 0.54, 0.30), 0.026, charcoal, "FrameTube")
		LowPoly.capsule_between(visuals, Vector3(sx * 0.15, 0.44, 0.24), Vector3(sx * 0.15, 0.38, 0.76), 0.036, DARK_METAL, "Swingarm")
		# Iconic Himalayan tubular tank guard exoskeleton!
		LowPoly.capsule_between(visuals, Vector3(sx * 0.28, 0.96, -0.50), Vector3(sx * 0.34, 0.88, -0.14), 0.022, charcoal, "TankExoskeleton")
		LowPoly.capsule_between(visuals, Vector3(sx * 0.34, 0.88, -0.14), Vector3(sx * 0.30, 0.56, -0.24), 0.022, charcoal, "TankExoskeleton")
		LowPoly.capsule_between(visuals, Vector3(sx * 0.28, 0.96, -0.50), Vector3(sx * 0.26, 0.62, -0.48), 0.022, charcoal, "TankExoskeleton")
		LowPoly.box(visuals, Vector3(0.19, 0.045, 0.09), Vector3(sx * 0.32, 0.46, 0.18), METAL, Vector3.ZERO, "Footpeg")

	# Sculpted bulbous 17L teardrop fuel tank in Kamet/Hanle sand-gold.
	var tank := LowPoly.sphere(visuals, 1.0, Vector3(0, 0.98, -0.20), body_col, Vector3(0.32, 0.28, 0.48), "FuelTank")
	tank.rotation.x = -0.10
	LowPoly.box(visuals, Vector3(0.14, 0.035, 0.54), Vector3(0, 1.18, -0.21), charcoal, Vector3(-0.08, 0, 0), "TankStripe")
	LowPoly.cylinder(visuals, 0.055, 0.025, Vector3(0, 1.21, -0.34), chrome, Vector3.ZERO, 12, "FuelCap")

	# Stepped touring saddle & tail rack.
	var rider_seat := LowPoly.capsule(visuals, 0.18, 0.56, Vector3(0, 0.97, 0.26), saddle_col, Vector3(PI * 0.5, 0, 0), "Seat")
	rider_seat.scale = Vector3(0.96, 1.0, 0.66)
	var pillion := LowPoly.capsule(visuals, 0.16, 0.34, Vector3(0, 1.04, 0.68), saddle_col, Vector3(PI * 0.5, 0, 0), "PillionSeat")
	pillion.scale = Vector3(0.90, 1.0, 0.66)
	LowPoly.box(visuals, Vector3(0.46, 0.045, 0.46), Vector3(0, 1.08, 0.84), charcoal, Vector3.ZERO, "TailRack")

	# Upswept stainless rally exhaust.
	LowPoly.capsule_between(visuals, Vector3(0.20, 0.54, -0.22), Vector3(0.30, 0.66, 0.62), 0.044, chrome, "Header")
	LowPoly.capsule(visuals, 0.095, 0.46, Vector3(0.32, 0.72, 0.78), chrome.darkened(0.08), Vector3(PI * 0.44, 0, 0), "Muffler")

	# Removable aluminum ADV expedition panniers + olive dry-bag (matched to luggage_mesh_names!).
	for sx in [-1.0, 1.0]:
		LowPoly.box(visuals, Vector3(0.24, 0.38, 0.46), Vector3(sx * 0.38, 0.82, 0.66), pannier_alu, Vector3.ZERO, "Pannier")
		LowPoly.box(visuals, Vector3(0.26, 0.08, 0.48), Vector3(sx * 0.38, 1.03, 0.66), pannier_trim, Vector3.ZERO, "PannierStrap")
	var dry_bag := LowPoly.capsule(visuals, 0.15, 0.56, Vector3(0, 1.18, 0.84), Color(0.32, 0.44, 0.28), Vector3(0, 0, PI * 0.5), "DryBag")
	dry_bag.scale = Vector3(1.0, 0.90, 0.90)
	for dz in [0.74, 0.94]:
		LowPoly.box(visuals, Vector3(0.30, 0.032, 0.04), Vector3(0, 1.18, dz), charcoal, Vector3.ZERO, "DryBagStrap")

	# Tail light.
	var tail_light := LowPoly.box(visuals, Vector3(0.18, 0.06, 0.035), Vector3(0, 0.98, 1.06), Color(0.85, 0.14, 0.10), Vector3.ZERO, "TailLight")
	tail_light.material_override = LowPoly.emissive(Color(1.0, 0.20, 0.12), 1.4)

	# Mount the real animated CC0 rider + cozy wardrobe onto the Sherpa 450!
	var rider_node: Node3D = null
	var rider_anim: AnimationPlayer = null
	if with_rider:
		var rider_mount := Node3D.new()
		rider_mount.name = "RiderMount"
		rider_mount.rotation.y = PI
		rider_mount.position = Vector3(0.0, -0.02, -0.04)
		visuals.add_child(rider_mount)
		var rp := _add_imported_rider(rider_mount, bike_def)
		rider_node = rp[0] as Node3D
		rider_anim = rp[1] as AnimationPlayer
		if rider_node != null:
			_apply_cozy_toon_materials(rider_node, "")
			RiderGearManager.apply(rider_node, loadout)
		else:
			rider_node = _build_rider(visuals, body_col)

	return {
		"visuals": visuals,
		"front_steer": front_steer,
		"front_wheel": front_wheel,
		"rear_wheel": rear_wheel,
		"handlebar": front_steer,
		"rider": rider_node,
		"rider_anim": rider_anim,
	}


static func _build_procedural(parent: Node3D, body_color: Color, with_rider: bool) -> Dictionary:
	var visuals := Node3D.new()
	visuals.name = "Visuals"
	parent.add_child(visuals)

	var white := WHITE
	var blue := body_color

	# ------------------------------------------------------------------
	# Wheels / steering
	# ------------------------------------------------------------------
	var rear_wheel := _wheel(visuals, Vector3(0, 0.37, 0.72), 0.37, 0.16, false, "RearWheel")

	var front_steer := Node3D.new()
	front_steer.name = "FrontSteer"
	front_steer.position = Vector3(0, 0.98, -0.68)
	visuals.add_child(front_steer)

	# Fork tubes: silver uppers, black sliders, rubber gaiters.
	for x in [-0.145, 0.145]:
		LowPoly.capsule_between(front_steer, Vector3(x, 0.13, 0.02), Vector3(x, -0.28, 0.02), 0.035, METAL, "ForkUpper")
		LowPoly.capsule_between(front_steer, Vector3(x, -0.28, 0.02), Vector3(x, -0.57, 0.02), 0.048, BLACK, "ForkLower")
		LowPoly.cylinder(front_steer, 0.062, 0.13, Vector3(x, -0.34, 0.02), BLACK, Vector3.ZERO, 14, "ForkBoot")
	LowPoly.capsule(front_steer, 0.045, 0.36, Vector3(0, 0.10, 0.02), BLACK, Vector3(0, 0, PI * 0.5), "TopClamp")
	LowPoly.capsule(front_steer, 0.045, 0.34, Vector3(0, -0.24, 0.02), BLACK, Vector3(0, 0, PI * 0.5), "BottomClamp")

	# High front fender / beak.
	var fender := LowPoly.sphere(front_steer, 1.0, Vector3(0, -0.29, -0.17), white, Vector3(0.24, 0.055, 0.46), "FrontFender")
	fender.rotation.x = -0.12
	var beak := LowPoly.sphere(front_steer, 1.0, Vector3(0, -0.20, -0.51), white, Vector3(0.17, 0.045, 0.28), "Beak")
	beak.rotation.x = -0.28

	# Round rally headlight with a four-LED face.
	var housing := LowPoly.cylinder(front_steer, 0.155, 0.13, Vector3(0, 0.22, -0.19), BLACK, Vector3(PI * 0.5, 0, 0), 20, "HeadlightHousing")
	housing.rotation.x = PI * 0.5
	var rim := LowPoly.cylinder(front_steer, 0.135, 0.025, Vector3(0, 0.22, -0.26), METAL, Vector3(PI * 0.5, 0, 0), 20, "HeadlightRim")
	rim.rotation.x = PI * 0.5
	var lens := LowPoly.cylinder(front_steer, 0.108, 0.018, Vector3(0, 0.22, -0.275), Color(0.96, 0.92, 0.76), Vector3(PI * 0.5, 0, 0), 18, "HeadlightLens")
	lens.rotation.x = PI * 0.5
	lens.material_override = LowPoly.emissive(Color(1.0, 0.90, 0.62), 0.8)
	var led := LowPoly.emissive(Color(1.0, 0.98, 0.88), 2.4)
	for lx in [-0.042, 0.042]:
		for ly in [-0.032, 0.032]:
			var dot := LowPoly.box(front_steer, Vector3(0.045, 0.045, 0.018), Vector3(lx, 0.22 + ly, -0.286), Color.WHITE, Vector3.ZERO, "LED")
			dot.material_override = led

	# Tall tinted windscreen, made from two slightly angled panels.
	var screen_mat := StandardMaterial3D.new()
	screen_mat.albedo_color = GLASS
	screen_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	screen_mat.roughness = 0.08
	screen_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	var screen_low := LowPoly.box(front_steer, Vector3(0.40, 0.36, 0.022), Vector3(0, 0.54, -0.03), Color.WHITE, Vector3(-0.22, 0, 0), "Screen")
	screen_low.material_override = screen_mat
	var screen_top := LowPoly.box(front_steer, Vector3(0.32, 0.24, 0.020), Vector3(0, 0.80, 0.03), Color.WHITE, Vector3(-0.34, 0, 0), "Screen")
	screen_top.material_override = screen_mat
	LowPoly.box(front_steer, Vector3(0.44, 0.035, 0.06), Vector3(0, 0.38, -0.02), BLACK, Vector3.ZERO, "ScreenStay")
	for x in [-0.18, 0.18]:
		LowPoly.capsule_between(front_steer, Vector3(x, 0.38, 0.0), Vector3(x, 0.52, -0.02), 0.012, METAL, "ScreenBrace")

	# Compact ADV instrument housing + live dashboard screen surface.
	LowPoly.box(front_steer, Vector3(0.24, 0.13, 0.045), Vector3(0, 0.45, 0.045), BLACK, Vector3(-0.42, 0, 0), "DashHousing")
	var dash_q := QuadMesh.new()
	dash_q.size = Vector2(0.21, 0.105)
	var dash_mi := MeshInstance3D.new()
	dash_mi.name = "DashScreen_GEO"
	dash_mi.mesh = dash_q
	dash_mi.position = Vector3(0, 0.462, 0.072)
	dash_mi.rotation = Vector3(-0.42, 0.0, 0.0)
	front_steer.add_child(dash_mi)

	# Handlebar, grips, mirrors, handguards.
	LowPoly.capsule(front_steer, 0.022, 0.76, Vector3(0, 0.46, 0.12), METAL, Vector3(0, 0, PI * 0.5), "Handlebar")
	for x in [-0.36, 0.36]:
		LowPoly.cylinder(front_steer, 0.035, 0.15, Vector3(x, 0.46, 0.12), BLACK, Vector3(0, 0, PI * 0.5), 12, "Grip")
		var guard := LowPoly.sphere(front_steer, 1.0, Vector3(x * 1.03, 0.48, 0.03), white, Vector3(0.13, 0.10, 0.16), "Handguard")
		guard.rotation.y = x * 0.45
		LowPoly.box(front_steer, Vector3(0.18, 0.07, 0.03), Vector3(x * 1.03, 0.48, -0.10), blue, Vector3(0, 0, x * 0.5), "HandguardTrim")
		LowPoly.capsule_between(front_steer, Vector3(x * 0.88, 0.55, 0.10), Vector3(x * 0.98, 0.70, 0.08), 0.012, METAL, "MirrorStem")
		LowPoly.sphere(front_steer, 0.075, Vector3(x * 0.99, 0.72, 0.08), BLACK, Vector3(1.0, 0.7, 0.55), "Mirror")
		LowPoly.sphere(front_steer, 0.035, Vector3(x * 0.97, 0.34, -0.08), Color(1.0, 0.55, 0.18), Vector3.ONE, "Indicator")

	var front_wheel := _wheel(front_steer, Vector3(0, -0.61, 0.0), 0.37, 0.15, true, "FrontWheel")

	# ------------------------------------------------------------------
	# Frame / body
	# ------------------------------------------------------------------
	# Engine and gearbox.
	LowPoly.box(visuals, Vector3(0.34, 0.38, 0.48), Vector3(0, 0.58, 0.03), DARK_METAL, Vector3.ZERO, "Engine")
	LowPoly.sphere(visuals, 1.0, Vector3(0.17, 0.61, 0.02), Color(0.36, 0.37, 0.38), Vector3(0.12, 0.20, 0.24), "EngineCover")
	LowPoly.sphere(visuals, 1.0, Vector3(-0.17, 0.61, 0.02), Color(0.36, 0.37, 0.38), Vector3(0.12, 0.20, 0.24), "EngineCover")
	LowPoly.cylinder(visuals, 0.13, 0.20, Vector3(0, 0.78, -0.04), METAL, Vector3(0.12, 0, 0), 16, "CylinderHead")
	for i in 4:
		LowPoly.cylinder(visuals, 0.155, 0.018, Vector3(0, 0.73 + i * 0.045, -0.04), BLACK, Vector3(0.12, 0, 0), 14, "CoolingFin")

	# Frame and swingarm.
	LowPoly.capsule_between(visuals, Vector3(0.13, 0.90, -0.30), Vector3(0.13, 0.55, 0.28), 0.025, BLACK, "FrameTube")
	LowPoly.capsule_between(visuals, Vector3(-0.13, 0.90, -0.30), Vector3(-0.13, 0.55, 0.28), 0.025, BLACK, "FrameTube")
	LowPoly.capsule_between(visuals, Vector3(0.14, 0.43, 0.22), Vector3(0.14, 0.38, 0.70), 0.035, METAL, "Swingarm")
	LowPoly.capsule_between(visuals, Vector3(-0.14, 0.43, 0.22), Vector3(-0.14, 0.38, 0.70), 0.035, METAL, "Swingarm")
	var shock := LowPoly.cylinder(visuals, 0.055, 0.40, Vector3(0, 0.62, 0.44), ACCENT, Vector3(0.32, 0, 0), 14, "Shock")
	shock.material_override = LowPoly.material(ACCENT, 0.55, 0.2)
	LowPoly.box(visuals, Vector3(0.035, 0.10, 0.56), Vector3(-0.17, 0.41, 0.49), BLACK, Vector3.ZERO, "ChainGuard")

	# Fuel tank: a soft white/blue volume with a blue stripe and side panels.
	var tank := LowPoly.sphere(visuals, 1.0, Vector3(0, 0.94, -0.16), white, Vector3(0.34, 0.28, 0.48), "FuelTank")
	tank.rotation.x = -0.06
	LowPoly.sphere(visuals, 1.0, Vector3(0.245, 0.86, -0.18), blue, Vector3(0.16, 0.22, 0.40), "TankPanel")
	LowPoly.sphere(visuals, 1.0, Vector3(-0.245, 0.86, -0.18), blue, Vector3(0.16, 0.22, 0.40), "TankPanel")
	LowPoly.box(visuals, Vector3(0.30, 0.045, 0.56), Vector3(0, 1.075, -0.17), blue, Vector3.ZERO, "TankStripe")
	LowPoly.sphere(visuals, 0.06, Vector3(0, 1.11, -0.42), METAL, Vector3(1.0, 0.8, 1.0), "FuelCap")

	# Seat and tail.
	var seat := LowPoly.capsule(visuals, 0.17, 0.60, Vector3(0, 1.00, 0.30), SEAT, Vector3(PI * 0.5, 0, 0), "Seat")
	seat.scale = Vector3(0.88, 1.0, 0.72)
	var pillion := LowPoly.capsule(visuals, 0.15, 0.30, Vector3(0, 1.02, 0.69), SEAT, Vector3(PI * 0.5, 0, 0), "PassengerSeat")
	pillion.scale = Vector3(0.82, 1.0, 0.72)
	LowPoly.sphere(visuals, 1.0, Vector3(0, 0.98, 0.62), white, Vector3(0.165, 0.10, 0.29), "Tail")
	LowPoly.sphere(visuals, 1.0, Vector3(0, 0.92, 0.73), blue, Vector3(0.14, 0.07, 0.19), "TailPanel")

	# Rear fender, rack, soft luggage, dry bag.
	var rear_fender := LowPoly.sphere(visuals, 1.0, Vector3(0, 0.67, 0.86), white, Vector3(0.175, 0.06, 0.30), "RearFender")
	rear_fender.rotation.x = -0.12
	LowPoly.box(visuals, Vector3(0.44, 0.045, 0.42), Vector3(0, 1.10, 0.77), METAL, Vector3.ZERO, "Rack")
	for x in [-0.35, 0.35]:
		var bag := LowPoly.capsule(visuals, 0.16, 0.34, Vector3(x, 0.83, 0.61), LUGGAGE, Vector3(PI * 0.5, 0, 0), "Pannier")
		bag.scale = Vector3(0.55, 1.0, 1.0)
		LowPoly.box(visuals, Vector3(0.035, 0.28, 0.28), Vector3(x * 1.06, 0.83, 0.61), LUGGAGE.darkened(0.18), Vector3.ZERO, "PannierStrap")
	var dry_bag := LowPoly.capsule(visuals, 0.15, 0.54, Vector3(0, 1.17, 0.76), Color(0.30, 0.36, 0.25), Vector3(0, 0, PI * 0.5), "DryBag")
	dry_bag.scale = Vector3(1.0, 0.9, 0.9)
	for z in [0.66, 0.86]:
		LowPoly.box(visuals, Vector3(0.30, 0.03, 0.04), Vector3(0, 1.17, z), BLACK, Vector3.ZERO, "DryBagStrap")

	# Exhaust and heat shield.
	LowPoly.capsule_between(visuals, Vector3(0.18, 0.55, -0.22), Vector3(0.28, 0.61, 0.58), 0.042, METAL, "Header")
	var muffler := LowPoly.capsule(visuals, 0.085, 0.42, Vector3(0.30, 0.66, 0.72), DARK_METAL, Vector3(PI * 0.5, 0, 0), "Muffler")
	muffler.scale = Vector3(0.9, 1.0, 0.9)
	LowPoly.box(visuals, Vector3(0.10, 0.04, 0.28), Vector3(0.30, 0.77, 0.58), METAL, Vector3.ZERO, "HeatShield")

	# Crash bars, footpegs, skid plate.
	LowPoly.capsule_between(visuals, Vector3(0.36, 0.82, -0.20), Vector3(0.40, 0.47, -0.43), 0.018, ACCENT, "CrashBar")
	LowPoly.capsule_between(visuals, Vector3(-0.36, 0.82, -0.20), Vector3(-0.40, 0.47, -0.43), 0.018, ACCENT, "CrashBar")
	LowPoly.box(visuals, Vector3(0.18, 0.045, 0.08), Vector3(0.30, 0.47, 0.18), METAL, Vector3.ZERO, "Footpeg")
	LowPoly.box(visuals, Vector3(0.18, 0.045, 0.08), Vector3(-0.30, 0.47, 0.18), METAL, Vector3.ZERO, "Footpeg")
	LowPoly.box(visuals, Vector3(0.44, 0.045, 0.55), Vector3(0, 0.34, 0.02), METAL, Vector3.ZERO, "SkidPlate")

	# Tail light.
	var tail_light := LowPoly.box(visuals, Vector3(0.16, 0.06, 0.035), Vector3(0, 0.97, 1.01), Color(0.75, 0.10, 0.08), Vector3.ZERO, "TailLight")
	tail_light.material_override = LowPoly.emissive(Color(1.0, 0.16, 0.10), 1.2)

	var rig := {
		"visuals": visuals,
		"front_steer": front_steer,
		"front_wheel": front_wheel,
		"rear_wheel": rear_wheel,
		"handlebar": front_steer,
		"rider": null,
	}
	if with_rider:
		rig["rider"] = _build_rider(visuals, blue)
	return rig

static func _wheel(parent: Node3D, pos: Vector3, radius: float, width: float, is_front: bool, name: String) -> Node3D:
	var pivot := Node3D.new()
	pivot.name = name
	pivot.position = pos
	parent.add_child(pivot)

	LowPoly.cylinder(pivot, radius, width, Vector3.ZERO, TIRE, Vector3(0, 0, PI * 0.5), 32, "Tire")
	LowPoly.cylinder(pivot, radius * 0.63, width * 1.04, Vector3.ZERO, RIM, Vector3(0, 0, PI * 0.5), 24, "Rim")
	LowPoly.cylinder(pivot, 0.075, width * 1.14, Vector3.ZERO, BLACK, Vector3(0, 0, PI * 0.5), 14, "Hub")
	var disc := LowPoly.cylinder(pivot, radius * 0.54, 0.018, Vector3.ZERO, Color(0.58, 0.59, 0.60), Vector3(0, 0, PI * 0.5), 20, "Disc")
	disc.position.x = width * 0.55 if is_front else -width * 0.55
	for i in 8:
		var a := TAU * float(i) / 8.0
		LowPoly.box(pivot, Vector3(width * 0.52, 0.024, radius * 1.02), Vector3.ZERO, RIM, Vector3(a, 0, 0), "Spoke")
	for i in 16:
		var a := TAU * float(i) / 16.0
		var block := LowPoly.box(pivot, Vector3(width * 1.04, 0.042, 0.068), Vector3(0, cos(a) * radius, sin(a) * radius), TIRE, Vector3(a, 0, 0), "Tread")
		block.rotation.x = a
	return pivot

static func _build_rider(parent: Node3D, bike_color: Color) -> Node3D:
	var root := Node3D.new()
	root.name = "Rider"
	parent.add_child(root)

	var sweater := Color(0.24, 0.46, 0.30)
	var skin := Color(0.77, 0.57, 0.42)
	var hair := Color(0.28, 0.15, 0.09)
	var scarf := Color(0.64, 0.26, 0.16)

	# Hips, sweater, and shoulders. The face stays visible.
	var hips := LowPoly.capsule(root, 0.17, 0.30, Vector3(0, 1.03, 0.18), PANT, Vector3.ZERO, "Hips")
	hips.scale = Vector3(1.05, 0.95, 0.9)
	var torso := LowPoly.capsule(root, 0.22, 0.52, Vector3(0, 1.36, 0.10), sweater, Vector3.ZERO, "Torso")
	torso.scale = Vector3(1.0, 1.0, 0.74)
	torso.rotation.x = -0.08
	for x in [-0.20, 0.20]:
		LowPoly.sphere(root, 0.11, Vector3(x, 1.52, 0.06), sweater.lightened(0.03), Vector3(1.0, 0.9, 0.85), "Shoulder")
	LowPoly.box(root, Vector3(0.34, 0.045, 0.04), Vector3(0, 1.30, -0.04), bike_color, Vector3(-0.08, 0, 0), "SweaterStripe")
	LowPoly.cylinder(root, 0.09, 0.07, Vector3(0, 1.58, 0.02), sweater.darkened(0.1), Vector3.ZERO, 12, "Collar")
	LowPoly.box(root, Vector3(0.14, 0.32, 0.045), Vector3(0.12, 1.40, -0.01), scarf, Vector3(0.2, 0.15, 0.05), "Scarf")

	LowPoly.cylinder(root, 0.068, 0.08, Vector3(0, 1.64, 0.01), skin, Vector3.ZERO, 12, "Neck")
	var head := LowPoly.sphere(root, 0.155, Vector3(0, 1.76, -0.01), skin, Vector3(0.96, 1.05, 0.98), "Head")
	head.rotation.x = -0.05
	LowPoly.sphere(root, 0.162, Vector3(0, 1.85, 0.03), hair, Vector3(1.02, 0.62, 1.02), "Hair")
	LowPoly.sphere(root, 0.11, Vector3(0, 1.74, 0.09), hair, Vector3(1.2, 0.95, 0.62), "HairBack")
	for x in [-0.05, 0.05]:
		LowPoly.sphere(root, 0.016, Vector3(x, 1.778, -0.132), Color(0.14, 0.10, 0.08), Vector3.ONE, "Eye")
	LowPoly.sphere(root, 0.018, Vector3(0, 1.745, -0.148), skin.darkened(0.1), Vector3(0.85, 0.7, 0.75), "Nose")

	# Arms reach the grips, which rest near (±0.36, 1.44, -0.56).
	LowPoly.capsule_between(root, Vector3(0.20, 1.50, 0.04), Vector3(0.34, 1.40, -0.22), 0.062, sweater, "UpperArm")
	LowPoly.capsule_between(root, Vector3(-0.20, 1.50, 0.04), Vector3(-0.34, 1.40, -0.22), 0.062, sweater, "UpperArm")
	LowPoly.capsule_between(root, Vector3(0.34, 1.40, -0.22), Vector3(0.36, 1.43, -0.50), 0.048, sweater.darkened(0.05), "Forearm")
	LowPoly.capsule_between(root, Vector3(-0.34, 1.40, -0.22), Vector3(-0.36, 1.43, -0.50), 0.048, sweater.darkened(0.05), "Forearm")
	LowPoly.sphere(root, 0.052, Vector3(0.36, 1.435, -0.54), GLOVE, Vector3(1.05, 0.78, 1.15), "Glove")
	LowPoly.sphere(root, 0.052, Vector3(-0.36, 1.435, -0.54), GLOVE, Vector3(1.05, 0.78, 1.15), "Glove")

	# Legs and boots.
	LowPoly.capsule_between(root, Vector3(0.16, 1.02, 0.18), Vector3(0.27, 0.80, 0.02), 0.095, PANT, "Thigh")
	LowPoly.capsule_between(root, Vector3(-0.16, 1.02, 0.18), Vector3(-0.27, 0.80, 0.02), 0.095, PANT, "Thigh")
	LowPoly.capsule_between(root, Vector3(0.27, 0.80, 0.02), Vector3(0.30, 0.52, 0.18), 0.080, PANT, "Shin")
	LowPoly.capsule_between(root, Vector3(-0.27, 0.80, 0.02), Vector3(-0.30, 0.52, 0.18), 0.080, PANT, "Shin")
	for x in [-0.30, 0.30]:
		var boot := LowPoly.sphere(root, 1.0, Vector3(x, 0.47, 0.17), BOOT, Vector3(0.085, 0.075, 0.20), "Boot")
		boot.rotation.y = 0.10 * signf(x)
		LowPoly.sphere(root, 0.075, Vector3(x, 0.44, 0.03), BOOT, Vector3(1.0, 0.7, 1.0), "BootToe")
		LowPoly.box(root, Vector3(0.16, 0.035, 0.23), Vector3(x, 0.40, 0.15), BLACK, Vector3.ZERO, "Sole")

	# Small ADV backpack.
	var pack := LowPoly.capsule(root, 0.16, 0.32, Vector3(0, 1.40, 0.33), Color(0.30, 0.36, 0.23), Vector3.ZERO, "Backpack")
	pack.scale = Vector3(0.84, 0.94, 0.55)
	LowPoly.box(root, Vector3(0.04, 0.40, 0.04), Vector3(0.12, 1.42, 0.20), Color(0.26, 0.28, 0.19), Vector3.ZERO, "Strap")
	LowPoly.box(root, Vector3(0.04, 0.40, 0.04), Vector3(-0.12, 1.42, 0.20), Color(0.26, 0.28, 0.19), Vector3.ZERO, "Strap")
	return root
