class_name RiderGearManager
extends RefCounted

## Modular cozy rider wardrobe attached to rider.glb's HumanArmature via
## BoneAttachment3D + Cozy Toon material tinting.
## Supports helmets (ADV peak, retro open-face, mountain beanie), jackets/scarves,
## ADV boots, and chunky riding gloves—visible both in chase and Cockpit views.


static func apply(rider_root: Node3D, loadout: RiderLoadout) -> void:
	if rider_root == null or loadout == null:
		return
	var skel := _find_skeleton(rider_root)
	if skel == null:
		return

	_clear_existing_gear(skel)
	var is_mixamo := skel.find_bone("mixamorig_Hips") >= 0 or skel.find_bone("mixamorig:Hips") >= 0
	if not is_mixamo:
		_apply_clothing_colors(rider_root, loadout)
	_attach_helmet(skel, loadout, is_mixamo)
	if not is_mixamo:
		_attach_torso_gear(skel, loadout)
		_attach_gloves(skel, loadout)
		_attach_boots(skel, loadout)


static func curated_presets() -> Array[Dictionary]:
	return [
		{
			"name": "Changthang Explorer",
			"helmet_style": "adv_peak",
			"helmet_color": Color(0.94, 0.93, 0.89),
			"jacket_style": "adv_touring",
			"jacket_color": Color(0.28, 0.50, 0.36),
			"pants_color": Color(0.23, 0.24, 0.27),
			"boots_color": Color(0.36, 0.24, 0.15),
			"gloves_color": Color(0.26, 0.19, 0.14),
		},
		{
			"name": "Ladakh Retro",
			"helmet_style": "open_face",
			"helmet_color": Color(0.92, 0.84, 0.64),
			"jacket_style": "quilted_puffer",
			"jacket_color": Color(0.76, 0.38, 0.22),
			"pants_color": Color(0.20, 0.24, 0.30),
			"boots_color": Color(0.24, 0.17, 0.13),
			"gloves_color": Color(0.34, 0.23, 0.15),
		},
		{
			"name": "Summit Cozy",
			"helmet_style": "beanie",
			"helmet_color": Color(0.84, 0.44, 0.22),
			"jacket_style": "fleece",
			"jacket_color": Color(0.36, 0.56, 0.34),
			"pants_color": Color(0.24, 0.25, 0.28),
			"boots_color": Color(0.32, 0.22, 0.14),
			"gloves_color": Color(0.25, 0.20, 0.16),
		},
		{
			"name": "Spiti Rally",
			"helmet_style": "adv_peak",
			"helmet_color": Color(0.18, 0.32, 0.54),
			"jacket_style": "adv_touring",
			"jacket_color": Color(0.78, 0.66, 0.44),
			"pants_color": Color(0.22, 0.21, 0.20),
			"boots_color": Color(0.30, 0.19, 0.12),
			"gloves_color": Color(0.18, 0.18, 0.20),
		},
		{
			"name": "Valley Breeze",
			"helmet_style": "none",
			"helmet_color": Color(0.94, 0.93, 0.89),
			"jacket_style": "adv_touring",
			"jacket_color": Color(0.28, 0.50, 0.36),
			"pants_color": Color(0.23, 0.24, 0.27),
			"boots_color": Color(0.36, 0.24, 0.15),
			"gloves_color": Color(0.26, 0.19, 0.14),
		},
	]


static func apply_preset_to_loadout(loadout: RiderLoadout, preset: Dictionary) -> void:
	loadout.helmet_style = String(preset.get("helmet_style", "adv_peak"))
	loadout.helmet_color = preset.get("helmet_color", Color(0.94, 0.93, 0.89))
	loadout.jacket_style = String(preset.get("jacket_style", "adv_touring"))
	loadout.jacket_color = preset.get("jacket_color", Color(0.28, 0.50, 0.36))
	loadout.pants_color = preset.get("pants_color", Color(0.23, 0.24, 0.27))
	loadout.boots_color = preset.get("boots_color", Color(0.36, 0.24, 0.15))
	loadout.gloves_color = preset.get("gloves_color", Color(0.26, 0.19, 0.14))


static func _clear_existing_gear(skel: Skeleton3D) -> void:
	for child in skel.get_children():
		if child.name.begins_with("GearAttach_"):
			skel.remove_child(child)
			child.queue_free()


static func _apply_clothing_colors(node: Node, loadout: RiderLoadout) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		var mesh := mi.mesh
		if mesh != null:
			for surf in mesh.get_surface_count():
				var base_mat := mesh.surface_get_material(surf)
				var mat_name := base_mat.resource_name.to_lower() if base_mat != null else ""
				if "shirt" in mat_name:
					mi.set_surface_override_material(surf, LowPoly.cozy_toon_material(loadout.jacket_color, null, 0.0065, 0.08, 0.14))
				elif "pants" in mat_name:
					mi.set_surface_override_material(surf, LowPoly.cozy_toon_material(loadout.pants_color, null, 0.0065, 0.06, 0.10))
	for child in node.get_children():
		_apply_clothing_colors(child, loadout)


static func _attach_helmet(skel: Skeleton3D, loadout: RiderLoadout, is_mixamo: bool = false) -> void:
	if loadout.helmet_style == "none":
		return
	var head_bone := "Head"
	if is_mixamo:
		head_bone = "mixamorig_Head" if skel.find_bone("mixamorig_Head") >= 0 else "mixamorig:Head"
	if skel.find_bone(head_bone) < 0:
		return
	var attach := _make_bone_attach(skel, head_bone, "GearAttach_Helmet")
	var root := Node3D.new()
	root.name = "HelmetRoot"
	root.position = Vector3(0.0, 0.125, 0.015) if is_mixamo else Vector3(0.0, 0.11, 0.0)
	if is_mixamo:
		root.scale = Vector3.ONE * 0.94
	attach.add_child(root)

	# Auto-prefer sculpted GLB helmets if dropped into Assets/Models/helmet/ or Assets/Models/Gear/.
	var candidates: Array[String] = []
	if loadout.helmet_style == "adv_peak":
		candidates = [
			"res://Assets/Models/helmet/adv-helmet.glb",
			"res://Assets/Models/helmet/adv_helmet.glb",
			"res://Assets/Models/Gear/adv_helmet.glb",
		]
	elif loadout.helmet_style == "open_face":
		candidates = [
			"res://Assets/Models/helmet/retro-helmet.glb",
			"res://Assets/Models/helmet/retro_helmet.glb",
			"res://Assets/Models/Gear/retro_helmet.glb",
		]
	for glb_path: String in candidates:
		if ResourceLoader.exists(glb_path):
			var packed = load(glb_path)
			if packed is PackedScene:
				var h := (packed as PackedScene).instantiate() as Node3D
				h.name = "SculptedHelmet"
				h.scale = Vector3(0.520, 0.540, 0.526)
				h.position = Vector3(0.0, -0.212, 0.058)
				h.rotation_degrees = Vector3(4.0, 0.0, 0.0)
				root.add_child(h)
				BikeBuilder._apply_cozy_toon_materials(h, "")
				return

	var col := loadout.helmet_color
	var dark := Color(0.14, 0.14, 0.16)
	var goggles_lens := Color(0.22, 0.34, 0.44)
	var accent := loadout.jacket_color.lightened(0.08)

	match loadout.helmet_style:
		"open_face":
			# Cozy retro 3/4 open-face helmet leaving the face warmly visible.
			var shell := LowPoly.sphere(root, 0.168, Vector3(0.0, 0.03, -0.015), col, Vector3(0.98, 1.02, 1.04), "HelmetShell")
			shell.material_override = LowPoly.cozy_toon_material(col, null, 0.007, 0.12, 0.18)
			LowPoly.box(root, Vector3(0.045, 0.025, 0.33), Vector3(0.0, 0.180, -0.01), accent, Vector3.ZERO, "RacingStripe")
			# Goggles resting up on the forehead brow.
			LowPoly.box(root, Vector3(0.22, 0.075, 0.055), Vector3(0.0, 0.095, 0.145), dark, Vector3(-0.22, 0.0, 0.0), "GoggleFrame")
			LowPoly.box(root, Vector3(0.18, 0.052, 0.060), Vector3(0.0, 0.095, 0.150), goggles_lens, Vector3(-0.22, 0.0, 0.0), "GoggleLens")
			LowPoly.cylinder(root, 0.170, 0.036, Vector3(0.0, 0.06, -0.015), dark, Vector3.ZERO, 16, "GoggleStrap")
		"beanie":
			# Warm knitted Himalayan mountain beanie with cuffed rim & pom-pom.
			var cap := LowPoly.sphere(root, 0.158, Vector3(0.0, 0.065, -0.01), col, Vector3(1.0, 0.85, 1.02), "BeanieDome")
			cap.material_override = LowPoly.cozy_toon_material(col, null, 0.007, 0.14, 0.12)
			var cuff := LowPoly.cylinder(root, 0.162, 0.058, Vector3(0.0, 0.038, -0.01), col.darkened(0.14), Vector3(-0.08, 0.0, 0.0), 16, "BeanieCuff")
			cuff.material_override = LowPoly.cozy_toon_material(col.darkened(0.14), null, 0.006, 0.08, 0.10)
			var pom := LowPoly.sphere(root, 0.048, Vector3(0.0, 0.215, -0.04), col.lightened(0.20), Vector3.ONE, "BeaniePom")
			pom.material_override = LowPoly.cozy_toon_material(col.lightened(0.20), null, 0.006, 0.14, 0.14)
		_:
			# Cozy ADV dual-sport helmet with extended peak, chin guard, and goggles.
			var shell := LowPoly.sphere(root, 0.176, Vector3(0.0, 0.035, -0.01), col, Vector3(0.98, 1.02, 1.08), "AdvShell")
			shell.material_override = LowPoly.cozy_toon_material(col, null, 0.007, 0.12, 0.18)
			# Extended sun peak.
			var peak := LowPoly.box(root, Vector3(0.22, 0.022, 0.17), Vector3(0.0, 0.162, 0.150), accent, Vector3(0.18, 0.0, 0.0), "AdvPeak")
			peak.material_override = LowPoly.cozy_toon_material(accent, null, 0.006, 0.08, 0.12)
			# Chin bar & vent.
			var chin := LowPoly.box(root, Vector3(0.20, 0.095, 0.13), Vector3(0.0, -0.048, 0.132), col.darkened(0.06), Vector3(0.12, 0.0, 0.0), "AdvChin")
			chin.material_override = LowPoly.cozy_toon_material(col.darkened(0.06), null, 0.006, 0.06, 0.10)
			LowPoly.box(root, Vector3(0.09, 0.038, 0.03), Vector3(0.0, -0.052, 0.198), dark, Vector3.ZERO, "ChinVent")
			# Goggles across the visor opening.
			LowPoly.box(root, Vector3(0.23, 0.088, 0.06), Vector3(0.0, 0.038, 0.152), dark, Vector3.ZERO, "GoggleFrame")
			var lens := LowPoly.box(root, Vector3(0.19, 0.064, 0.065), Vector3(0.0, 0.038, 0.158), goggles_lens, Vector3.ZERO, "GoggleLens")
			lens.material_override = LowPoly.cozy_toon_material(goggles_lens, null, 0.0, 0.18, 0.30)
			LowPoly.cylinder(root, 0.178, 0.038, Vector3(0.0, 0.038, -0.01), dark, Vector3.ZERO, 16, "GoggleStrap")


static func _attach_torso_gear(skel: Skeleton3D, loadout: RiderLoadout) -> void:
	if skel.find_bone("Torso") < 0:
		return
	var attach := _make_bone_attach(skel, "Torso", "GearAttach_Torso")

	# Cozy mountain neck scarf / collar wrap.
	var scarf_col := Color(0.76, 0.30, 0.18)
	if loadout.jacket_color.r > 0.65:
		scarf_col = Color(0.20, 0.34, 0.48)
	var collar := LowPoly.cylinder(attach, 0.115, 0.075, Vector3(0.0, 0.25, 0.01), scarf_col, Vector3(0.08, 0.0, 0.0), 14, "ScarfWrap")
	collar.material_override = LowPoly.cozy_toon_material(scarf_col, null, 0.006, 0.10, 0.10)
	var tail := LowPoly.box(attach, Vector3(0.085, 0.22, 0.035), Vector3(0.07, 0.16, -0.14), scarf_col.darkened(0.06), Vector3(0.24, 0.12, -0.12), "ScarfTail")
	tail.material_override = LowPoly.cozy_toon_material(scarf_col.darkened(0.06), null, 0.005, 0.08, 0.08)

	# Compact cozy ADV daypack strapped to the rider's back.
	var pack_col := Color(0.32, 0.38, 0.26)
	var pack := LowPoly.capsule(attach, 0.125, 0.30, Vector3(0.0, 0.10, -0.17), pack_col, Vector3.ZERO, "DayPack")
	pack.scale = Vector3(1.12, 1.0, 0.62)
	pack.material_override = LowPoly.cozy_toon_material(pack_col, null, 0.006, 0.10, 0.10)
	var flap := LowPoly.box(attach, Vector3(0.22, 0.075, 0.12), Vector3(0.0, 0.22, -0.175), pack_col.darkened(0.14), Vector3(0.12, 0.0, 0.0), "PackFlap")
	flap.material_override = LowPoly.cozy_toon_material(pack_col.darkened(0.14), null, 0.005, 0.08, 0.08)


static func _attach_gloves(skel: Skeleton3D, loadout: RiderLoadout) -> void:
	var glove_mat := LowPoly.cozy_toon_material(loadout.gloves_color, null, 0.005, 0.08, 0.10)
	var cuff_mat := LowPoly.cozy_toon_material(loadout.gloves_color.darkened(0.16), null, 0.005, 0.06, 0.08)
	for side: String in ["L", "R"]:
		var bone_name: String = "Palm." + side
		if skel.find_bone(bone_name) < 0:
			continue
		var attach := _make_bone_attach(skel, bone_name, "GearAttach_Glove_" + side)
		var mitt := LowPoly.sphere(attach, 0.056, Vector3(0.0, 0.04, 0.0), loadout.gloves_color, Vector3(1.05, 1.25, 0.92), "GloveMitt")
		mitt.material_override = glove_mat
		var cuff := LowPoly.cylinder(attach, 0.048, 0.065, Vector3(0.0, -0.02, 0.0), loadout.gloves_color, Vector3.ZERO, 10, "GloveCuff")
		cuff.material_override = cuff_mat


static func _attach_boots(skel: Skeleton3D, loadout: RiderLoadout) -> void:
	var boot_mat := LowPoly.cozy_toon_material(loadout.boots_color, null, 0.006, 0.10, 0.12)
	var sole_mat := LowPoly.cozy_toon_material(Color(0.12, 0.11, 0.11), null, 0.005, 0.04, 0.06)
	for side: String in ["L", "R"]:
		var bone_name: String = "Foot." + side
		if skel.find_bone(bone_name) < 0:
			continue
		var attach := _make_bone_attach(skel, bone_name, "GearAttach_Boot_" + side)
		var upper := LowPoly.capsule(attach, 0.068, 0.22, Vector3(0.0, 0.04, 0.05), loadout.boots_color, Vector3(PI * 0.45, 0.0, 0.0), "BootUpper")
		upper.scale = Vector3(0.95, 1.0, 0.88)
		upper.material_override = boot_mat
		var shin := LowPoly.cylinder(attach, 0.062, 0.18, Vector3(0.0, 0.09, -0.02), loadout.boots_color.darkened(0.08), Vector3.ZERO, 10, "BootCuff")
		shin.material_override = boot_mat
		var sole := LowPoly.box(attach, Vector3(0.12, 0.032, 0.24), Vector3(0.0, -0.015, 0.05), Color(0.12, 0.11, 0.11), Vector3.ZERO, "BootSole")
		sole.material_override = sole_mat


static func _compute_armature_scale(skel: Skeleton3D) -> float:
	var s := 1.0
	var cur: Node = skel
	while cur != null and cur is Node3D:
		s *= absf((cur as Node3D).scale.x)
		if cur.name == "Rider" or cur.name == "CampRider":
			break
		cur = cur.get_parent()
	return clampf(s, 0.002, 10.0)


static func _make_bone_attach(skel: Skeleton3D, bone_name: String, node_name: String) -> Node3D:
	var ba := BoneAttachment3D.new()
	ba.name = node_name
	skel.add_child(ba)
	ba.bone_idx = skel.find_bone(bone_name)
	ba.bone_name = bone_name
	var inv_s := 1.0 / _compute_armature_scale(skel)
	var holder := Node3D.new()
	holder.name = "GearScaleRoot"
	holder.scale = Vector3.ONE * inv_s
	ba.add_child(holder)
	return holder


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for child in node.get_children():
		var found := _find_skeleton(child)
		if found != null:
			return found
	return null
