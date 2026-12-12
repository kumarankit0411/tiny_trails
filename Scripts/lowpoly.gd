class_name LowPoly
extends RefCounted

## Small helper library for building the low-poly Hanle patch out of primitives.
## Everything is intentionally cheap: flat colours, simple meshes, no textures.

static var _toon_shader_cache: Shader = null
static var _outline_shader_cache: Shader = null
static var _outline_mat_cache: Dictionary = {}


static func _get_outline_material(width: float) -> ShaderMaterial:
	var key := int(round(width * 1000.0))
	if _outline_mat_cache.has(key):
		return _outline_mat_cache[key] as ShaderMaterial
	if _outline_shader_cache == null:
		var s := load("res://Scripts/Shaders/cozy_outline.gdshader")
		if s is Shader:
			_outline_shader_cache = s as Shader
	if _outline_shader_cache == null:
		return null
	var om := ShaderMaterial.new()
	om.shader = _outline_shader_cache
	om.set_shader_parameter("outline_color", Color(0.16, 0.13, 0.11))
	om.set_shader_parameter("outline_width", width)
	om.set_shader_parameter("fade_start", 60.0)
	om.set_shader_parameter("fade_end", 155.0)
	_outline_mat_cache[key] = om
	return om


static func cozy_toon_material(color: Color, tex: Texture2D = null, outline_width: float = 0.014, top_gradient: float = 0.08, rim: float = 0.12) -> Material:
	if _toon_shader_cache == null:
		var s := load("res://Scripts/Shaders/cozy_toon.gdshader")
		if s is Shader:
			_toon_shader_cache = s as Shader
	if _toon_shader_cache == null:
		var std := StandardMaterial3D.new()
		std.albedo_color = color
		std.albedo_texture = tex
		std.roughness = 0.94
		return std

	var mat := ShaderMaterial.new()
	mat.shader = _toon_shader_cache
	mat.set_shader_parameter("albedo_color", color)
	mat.set_shader_parameter("use_texture", tex != null)
	if tex != null:
		mat.set_shader_parameter("albedo_texture", tex)
	mat.set_shader_parameter("top_gradient", top_gradient)
	mat.set_shader_parameter("rim_strength", rim)
	if outline_width > 0.0005:
		mat.next_pass = _get_outline_material(outline_width)
	return mat


static func material(color: Color, _roughness: float = 0.92, _metallic: float = 0.0, outline_width: float = 0.013) -> Material:
	return cozy_toon_material(color, null, outline_width, 0.08, 0.12)


static func emissive(color: Color, energy: float = 1.5) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.emission_enabled = true
	mat.emission = color
	mat.emission_energy_multiplier = energy
	mat.roughness = 0.4
	return mat

static func unshaded(color: Color, alpha: float = 1.0) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(color.r, color.g, color.b, alpha)
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA if alpha < 1.0 else BaseMaterial3D.TRANSPARENCY_DISABLED
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	return mat

## Axis-aligned solid. Parent it to a uniformly scaled node, or leave scale at 1.
static func static_box(parent: Node3D, size: Vector3, pos: Vector3, name: String = "Solid") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = name
	body.collision_layer = 1
	body.collision_mask = 0
	body.position = pos
	var shape_node := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape_node.shape = box
	body.add_child(shape_node)
	parent.add_child(body)
	return body

static func box(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, name: String = "Box") -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = material(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func capsule(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, name: String = "Capsule") -> MeshInstance3D:
	var mesh := CapsuleMesh.new()
	mesh.radius = radius
	mesh.height = maxf(height, radius * 2.05)
	mesh.radial_segments = 18
	mesh.rings = 8
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = material(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func _basis_align_y(dir: Vector3) -> Basis:
	var y_axis := dir.normalized()
	var ref := Vector3.RIGHT if absf(y_axis.dot(Vector3.UP)) > 0.98 else Vector3.UP
	var x_axis := ref.cross(y_axis).normalized()
	var z_axis := x_axis.cross(y_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)

static func capsule_between(parent: Node3D, a: Vector3, b: Vector3, radius: float, color: Color, name: String = "Capsule") -> MeshInstance3D:
	var mid := (a + b) * 0.5
	var diff := b - a
	var length := diff.length()
	var mi := capsule(parent, radius, maxf(length, radius * 2.05), mid, color, Vector3.ZERO, name)
	if length > 0.0005:
		mi.basis = _basis_align_y(diff)
	return mi

static func cylinder(parent: Node3D, radius: float, height: float, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, sides: int = 18, name: String = "Cylinder") -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = material(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func sphere(parent: Node3D, radius: float, pos: Vector3, color: Color, scale: Vector3 = Vector3.ONE, name: String = "Sphere") -> MeshInstance3D:
	var mesh := SphereMesh.new()
	mesh.radius = radius
	mesh.height = radius * 2.0
	mesh.radial_segments = 20
	mesh.rings = 10
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = material(color)
	mi.position = pos
	mi.scale = scale
	parent.add_child(mi)
	return mi

static func prism(parent: Node3D, size: Vector3, pos: Vector3, color: Color, rot: Vector3 = Vector3.ZERO, name: String = "Prism") -> MeshInstance3D:
	var mesh := PrismMesh.new()
	mesh.size = size
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = mesh
	mi.material_override = material(color)
	mi.position = pos
	mi.rotation = rot
	parent.add_child(mi)
	return mi

static func label(parent: Node3D, text: String, pos: Vector3, size: int, color: Color, rot: Vector3 = Vector3.ZERO, name: String = "Label3D") -> Label3D:
	var lbl := Label3D.new()
	lbl.name = name
	lbl.text = text
	lbl.font_size = size
	lbl.pixel_size = 0.006
	lbl.outline_size = 8
	lbl.outline_modulate = Color(0.12, 0.09, 0.06, 0.85)
	lbl.modulate = color
	lbl.position = pos
	lbl.rotation = rot
	lbl.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	lbl.no_depth_test = false
	lbl.double_sided = true
	parent.add_child(lbl)
	return lbl

static var _rock_mesh_cache: Dictionary = {}
static var _flag_shader_cache: Shader = null


static func faceted_rock_mesh(variant: int = 0) -> ArrayMesh:
	var key := variant % 3
	if _rock_mesh_cache.has(key):
		return _rock_mesh_cache[key] as ArrayMesh

	# Build a 1-subdivision icosphere with deterministic angular rock facets
	# and flat per-face normals so every boulder catches crisp sunlit planes.
	var phi := (1.0 + sqrt(5.0)) * 0.5
	var base_verts: Array[Vector3] = [
		Vector3(-1, phi, 0).normalized(), Vector3(1, phi, 0).normalized(),
		Vector3(-1, -phi, 0).normalized(), Vector3(1, -phi, 0).normalized(),
		Vector3(0, -1, phi).normalized(), Vector3(0, 1, phi).normalized(),
		Vector3(0, -1, -phi).normalized(), Vector3(0, 1, -phi).normalized(),
		Vector3(phi, 0, -1).normalized(), Vector3(phi, 0, 1).normalized(),
		Vector3(-phi, 0, -1).normalized(), Vector3(-phi, 0, 1).normalized(),
	]
	var base_tris := [
		[0, 11, 5], [0, 5, 1], [0, 1, 7], [0, 7, 10], [0, 10, 11],
		[1, 5, 9], [5, 11, 4], [11, 10, 2], [10, 7, 6], [7, 1, 8],
		[3, 9, 4], [3, 4, 2], [3, 2, 6], [3, 6, 8], [3, 8, 9],
		[4, 9, 5], [2, 4, 11], [6, 2, 10], [8, 6, 7], [9, 8, 1],
	]

	var rng := RandomNumberGenerator.new()
	rng.seed = 4100 + key * 733
	var displaced: Array[Vector3] = []
	for v in base_verts:
		var jitter := rng.randf_range(0.74, 1.18)
		var dv := v * jitter
		if dv.y < -0.25:
			dv.y *= 0.72
		displaced.append(dv)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for tri in base_tris:
		var a: Vector3 = displaced[int(tri[0])]
		var b: Vector3 = displaced[int(tri[1])]
		var c: Vector3 = displaced[int(tri[2])]
		var ab := (a + b).normalized() * rng.randf_range(0.84, 1.08)
		var bc := (b + c).normalized() * rng.randf_range(0.84, 1.08)
		var ca := (c + a).normalized() * rng.randf_range(0.84, 1.08)
		_add_flat_tri(st, a, ab, ca)
		_add_flat_tri(st, ab, b, bc)
		_add_flat_tri(st, ca, bc, c)
		_add_flat_tri(st, ab, bc, ca)

	var mesh := st.commit()
	_rock_mesh_cache[key] = mesh
	return mesh


static func _add_flat_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.dot(a + b + c) < 0.0:
		var tmp := b
		b = c
		c = tmp
		n = -n
	st.set_normal(n)
	st.add_vertex(a)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_normal(n)
	st.add_vertex(c)


static func prayer_flags(parent: Node3D, from: Vector3, to: Vector3, count: int = 18, sag: float = 1.2, name: String = "PrayerFlags") -> Node3D:
	var root := Node3D.new()
	root.name = name
	parent.add_child(root)
	var colors := [
		Color(0.14, 0.44, 0.88), # blue - sky
		Color(0.95, 0.94, 0.90), # white - air
		Color(0.88, 0.22, 0.16), # red - fire
		Color(0.16, 0.64, 0.34), # green - water
		Color(0.98, 0.74, 0.14), # yellow - earth
	]

	if _flag_shader_cache == null:
		var s := load("res://Scripts/Shaders/prayer_flag.gdshader")
		if s is Shader:
			_flag_shader_cache = s as Shader

	var flag_mesh := QuadMesh.new()
	flag_mesh.size = Vector2(0.56, 0.80)
	flag_mesh.subdivide_width = 3
	flag_mesh.subdivide_depth = 3

	var rope_pts := PackedVector3Array()
	var rope_steps := maxi(10, count / 2)
	for s_i in rope_steps + 1:
		var rt := float(s_i) / float(rope_steps)
		var rp := from.lerp(to, rt)
		rp.y -= sin(rt * PI) * sag
		rope_pts.append(rp)
	rope(root, rope_pts, Color(0.28, 0.22, 0.16), 0.015)

	var line_yaw := atan2(to.x - from.x, to.z - from.z) + PI * 0.5
	for i in count:
		var t := float(i) / float(max(count - 1, 1))
		var p := from.lerp(to, t)
		p.y -= sin(t * PI) * sag + 0.40
		var flag := MeshInstance3D.new()
		flag.mesh = flag_mesh
		var col: Color = colors[i % colors.size()]
		if _flag_shader_cache != null:
			var sm := ShaderMaterial.new()
			sm.shader = _flag_shader_cache
			sm.set_shader_parameter("flag_color", col)
			sm.set_shader_parameter("phase_offset", float(i) * 0.85)
			sm.set_shader_parameter("wind_speed", 5.2 + float(i % 3) * 0.35)
			sm.set_shader_parameter("wind_strength", 0.15)
			flag.material_override = sm
		else:
			flag.material_override = unshaded(col, 0.96)
		flag.position = p
		flag.rotation.y = line_yaw
		flag.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(flag)
	return root

static func rope(parent: Node3D, points: PackedVector3Array, color: Color, radius: float = 0.018) -> void:
	var rope_mat := material(color, 0.96, 0.0, 0.0)
	for i in range(points.size() - 1):
		var a := points[i]
		var b := points[i + 1]
		var mid := (a + b) * 0.5
		var dir := b - a
		var length := dir.length()
		if length < 0.001:
			continue
		var mi := cylinder(parent, radius, length, mid, color, Vector3.ZERO, 6, "Rope")
		mi.material_override = rope_mat
		mi.basis = _basis_align_y(dir)

static func house(parent: Node3D, pos: Vector3, rot_y: float, scale_f: float, wall_color: Color, name: String = "House") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	root.rotation.y = rot_y
	root.scale = Vector3.ONE * scale_f
	parent.add_child(root)

	var w := 7.0
	var d := 5.2
	var h := 3.2
	var maroon := Color(0.46, 0.14, 0.12)
	var timber := Color(0.26, 0.17, 0.10)
	var stone := Color(0.52, 0.47, 0.41)

	# Grounded stone base skirt so slight terrain slopes never expose gaps.
	box(root, Vector3(w + 0.3, 0.9, d + 0.3), Vector3(0, -0.15, 0), stone, Vector3.ZERO, "Plinth")
	box(root, Vector3(w, h, d), Vector3(0, h * 0.5, 0), wall_color, Vector3.ZERO, "Walls")
	# Traditional Ladakhi maroon frieze (shing-tsag) + mud parapet.
	box(root, Vector3(w + 0.25, 0.34, d + 0.25), Vector3(0, h - 0.02, 0), maroon, Vector3.ZERO, "Frieze")
	box(root, Vector3(w + 0.72, 0.20, d + 0.72), Vector3(0, h + 0.22, 0), wall_color.darkened(0.18), Vector3.ZERO, "Roof")
	box(root, Vector3(w + 0.86, 0.20, 0.26), Vector3(0, h + 0.40, d * 0.5 + 0.22), wall_color.darkened(0.30), Vector3.ZERO, "Parapet")
	# Exposed roof timber beam stubs along the front eaves.
	for bi in 5:
		var bx := -2.6 + float(bi) * 1.3
		box(root, Vector3(0.14, 0.14, 0.45), Vector3(bx, h + 0.12, d * 0.5 + 0.22), timber, Vector3.ZERO, "BeamEnd")

	# Wooden lintel, door, and painted Ladakhi window trims (with cozy warm glow).
	box(root, Vector3(1.28, 2.12, 0.16), Vector3(0, 1.06, d * 0.5 + 0.02), Color(0.24, 0.14, 0.09), Vector3.ZERO, "Door")
	box(root, Vector3(1.85, 0.24, 0.26), Vector3(0, 2.24, d * 0.5 + 0.04), maroon.lightened(0.08), Vector3.ZERO, "Lintel")
	var warm_win := emissive(Color(1.0, 0.68, 0.30), 0.72)
	var win_idx := 0
	for x in [-2.05, 2.05]:
		box(root, Vector3(1.12, 0.94, 0.14), Vector3(x, 1.72, d * 0.5 + 0.02), timber, Vector3.ZERO, "WindowFrame")
		box(root, Vector3(1.26, 0.16, 0.18), Vector3(x, 2.24, d * 0.5 + 0.04), maroon, Vector3.ZERO, "WindowCrown")
		var pane := box(root, Vector3(0.76, 0.62, 0.16), Vector3(x, 1.72, d * 0.5 + 0.03), Color(0.14, 0.18, 0.22), Vector3.ZERO, "WindowGlass")
		if win_idx == 0:
			pane.material_override = warm_win
		win_idx += 1

	# Stacked firewood on roof + prayer flag pole.
	box(root, Vector3(1.6, 0.36, 0.95), Vector3(-1.8, h + 0.50, 0.6), Color(0.40, 0.26, 0.13), Vector3.ZERO, "Firewood")
	cylinder(root, 0.07, 2.9, Vector3(w * 0.5 - 0.2, h + 1.45, -d * 0.5 + 0.2), timber, Vector3.ZERO, 8, "FlagPole")
	static_box(root, Vector3(w, h, d), Vector3(0, h * 0.5, 0), "HouseBody")
	return root

static func stupa(parent: Node3D, pos: Vector3, scale_f: float, name: String = "Stupa") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	root.scale = Vector3.ONE * scale_f
	parent.add_child(root)
	var white := Color(0.95, 0.93, 0.88)
	var maroon := Color(0.48, 0.15, 0.12)
	box(root, Vector3(3.4, 0.8, 3.4), Vector3(0, 0.2, 0), white.darkened(0.10), Vector3.ZERO, "Base")
	box(root, Vector3(2.8, 1.8, 2.8), Vector3(0, 1.5, 0), white, Vector3.ZERO, "Body")
	box(root, Vector3(2.92, 0.24, 2.92), Vector3(0, 2.38, 0), maroon, Vector3.ZERO, "Band")
	sphere(root, 1.1, Vector3(0, 2.85, 0), white, Vector3(1.0, 0.74, 1.0), "Dome")
	cylinder(root, 0.18, 1.8, Vector3(0, 4.15, 0), Color(0.88, 0.68, 0.20), Vector3.ZERO, 8, "Spire")
	for i in 3:
		cylinder(root, 0.55 - i * 0.1, 0.12, Vector3(0, 3.60 + i * 0.22, 0), Color(0.88, 0.68, 0.20), Vector3.ZERO, 10, "Ring")
	static_box(root, Vector3(2.6, 3.4, 2.6), Vector3(0, 1.7, 0), "StupaBody")
	return root

static func tent(parent: Node3D, pos: Vector3, rot_y: float, color: Color, name: String = "Tent") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)
	prism(root, Vector3(3.2, 2.2, 3.8), Vector3(0, 1.1, 0), color, Vector3.ZERO, "Canvas")
	box(root, Vector3(0.9, 1.35, 0.06), Vector3(0, 0.67, 1.92), color.darkened(0.45), Vector3.ZERO, "Door")
	cylinder(root, 0.03, 2.0, Vector3(-1.55, 1.0, -1.9), Color(0.35, 0.25, 0.15), Vector3(0, 0, 0.12), 6, "Pole")
	cylinder(root, 0.03, 2.0, Vector3(1.55, 1.0, -1.9), Color(0.35, 0.25, 0.15), Vector3(0, 0, -0.12), 6, "Pole")
	static_box(root, Vector3(2.6, 1.8, 3.2), Vector3(0, 0.9, 0), "TentBody")
	return root

static func campfire(parent: Node3D, pos: Vector3, name: String = "Campfire") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	var flicker_script := load("res://Scripts/Core/campfire_flicker.gd")
	if flicker_script is Script:
		root.set_script(flicker_script)
	parent.add_child(root)

	# Faceted stone ring.
	var stone_mesh := faceted_rock_mesh(0)
	var stone_mat := material(Color(0.44, 0.39, 0.34), 1.0)
	for i in 7:
		var a := TAU * float(i) / 7.0
		var st_mi := MeshInstance3D.new()
		st_mi.name = "Stone"
		st_mi.mesh = stone_mesh
		st_mi.material_override = stone_mat
		st_mi.position = Vector3(cos(a) * 0.78, 0.11, sin(a) * 0.78)
		st_mi.rotation.y = a
		st_mi.scale = Vector3(0.24, 0.14, 0.20)
		root.add_child(st_mi)

	# Crossed logs + glowing charcoal bed.
	box(root, Vector3(1.18, 0.13, 0.13), Vector3(0, 0.10, 0), Color(0.24, 0.14, 0.08), Vector3(0, 0.55, 0.12), "Log")
	box(root, Vector3(1.12, 0.13, 0.13), Vector3(0, 0.11, 0), Color(0.20, 0.11, 0.06), Vector3(0, -0.68, -0.10), "Log")
	box(root, Vector3(0.95, 0.11, 0.11), Vector3(0, 0.14, 0.05), Color(0.26, 0.15, 0.09), Vector3(0.15, 1.55, 0.0), "Log")
	var coals := cylinder(root, 0.44, 0.06, Vector3(0, 0.04, 0), Color(0.9, 0.24, 0.05), Vector3.ZERO, 8, "Coals")
	coals.material_override = emissive(Color(1.0, 0.28, 0.06), 1.6)

	# Layered faceted flame cones for cozy stylized fire.
	var flame_specs := [
		{"pos": Vector3(0.0, 0.42, 0.0), "r": 0.28, "h": 0.74, "col": Color(1.0, 0.42, 0.08), "e": 2.4},
		{"pos": Vector3(0.11, 0.34, 0.07), "r": 0.18, "h": 0.50, "col": Color(1.0, 0.62, 0.14), "e": 2.8},
		{"pos": Vector3(-0.08, 0.32, -0.06), "r": 0.16, "h": 0.46, "col": Color(1.0, 0.80, 0.28), "e": 3.2},
	]
	for i in flame_specs.size():
		var fs: Dictionary = flame_specs[i]
		var cone := CylinderMesh.new()
		cone.top_radius = 0.01
		cone.bottom_radius = float(fs["r"])
		cone.height = float(fs["h"])
		cone.radial_segments = 6
		cone.rings = 1
		var mi := MeshInstance3D.new()
		mi.name = "Flame_%d" % i
		mi.mesh = cone
		mi.position = fs["pos"]
		mi.material_override = emissive(fs["col"], float(fs["e"]))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)

	# Rising warm glowing embers.
	var embers := CPUParticles3D.new()
	embers.name = "Embers"
	embers.amount = 16
	embers.lifetime = 1.6
	embers.randomness = 0.5
	embers.direction = Vector3(0.15, 1.0, 0.05)
	embers.spread = 28.0
	embers.initial_velocity_min = 0.7
	embers.initial_velocity_max = 1.5
	embers.gravity = Vector3(0.18, 0.35, 0.06)
	embers.scale_amount_min = 0.03
	embers.scale_amount_max = 0.06
	var em_mesh := BoxMesh.new()
	em_mesh.size = Vector3(0.045, 0.045, 0.045)
	em_mesh.material = emissive(Color(1.0, 0.56, 0.14), 3.4)
	embers.mesh = em_mesh
	embers.position = Vector3(0.0, 0.45, 0.0)
	embers.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(embers)

	smoke_plume(root, Vector3(0.0, 0.85, 0.0), 0.75, "FireSmoke")

	var light := OmniLight3D.new()
	light.light_color = Color(1.0, 0.54, 0.20)
	light.light_energy = 3.2
	light.omni_range = 12.0
	light.position = Vector3(0, 1.3, 0)
	light.shadow_enabled = true
	root.add_child(light)
	return root


static func smoke_plume(parent: Node3D, pos: Vector3, scale_f: float = 1.0, name: String = "SmokePlume") -> CPUParticles3D:
	var smoke := CPUParticles3D.new()
	smoke.name = name
	smoke.amount = 14
	smoke.lifetime = 3.4
	smoke.preprocess = 1.8
	smoke.randomness = 0.35
	smoke.direction = Vector3(0.32, 1.0, 0.14)
	smoke.spread = 16.0
	smoke.initial_velocity_min = 0.55 * scale_f
	smoke.initial_velocity_max = 1.05 * scale_f
	smoke.gravity = Vector3(0.18, 0.10, 0.08)
	smoke.scale_amount_min = 0.20 * scale_f
	smoke.scale_amount_max = 0.58 * scale_f
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 1.0])
	fade.colors = PackedColorArray([
		Color(0.95, 0.93, 0.90, 0.0),
		Color(0.92, 0.90, 0.88, 0.34),
		Color(0.90, 0.90, 0.92, 0.0),
	])
	smoke.color_ramp = fade
	var sm_mesh := faceted_rock_mesh(2).duplicate() as ArrayMesh
	var sm_mat := StandardMaterial3D.new()
	sm_mat.albedo_color = Color(0.95, 0.93, 0.90, 0.55)
	sm_mat.vertex_color_use_as_albedo = true
	sm_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sm_mat.roughness = 1.0
	sm_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	sm_mesh.surface_set_material(0, sm_mat)
	smoke.mesh = sm_mesh
	smoke.position = pos
	smoke.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(smoke)
	return smoke


static var _boulder_mesh_cache: Dictionary = {}


static func rounded_boulder_mesh(variant: int = 0) -> ArrayMesh:
	var key := variant % 3
	if _boulder_mesh_cache.has(key):
		return _boulder_mesh_cache[key] as ArrayMesh

	# Smooth, plump, softly sculpted cushion boulder (like cozy storybook rocks).
	# Smooth normals guarantee seamless, unbroken charcoal ink outlines.
	var src := SphereMesh.new()
	src.radius = 1.0
	src.height = 2.0
	src.radial_segments = 16
	src.rings = 10

	var mdt := MeshDataTool.new()
	var arr_mesh := ArrayMesh.new()
	arr_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, src.get_mesh_arrays())
	mdt.create_from_surface(arr_mesh, 0)

	var phase := float(key) * 2.15 + 0.7
	for i in mdt.get_vertex_count():
		var v := mdt.get_vertex(i)
		var bump := 1.0 \
			+ sin(v.x * 2.1 + phase) * 0.08 \
			+ cos(v.z * 2.4 - phase * 0.8) * 0.08 \
			+ sin((v.x + v.y) * 1.9 + phase) * 0.05
		v *= bump
		# Gently flatten the bottom so the boulder nestles cozily into the earth.
		if v.y < -0.18:
			v.y = lerpf(v.y, -0.42, 0.55)
		mdt.set_vertex(i, v)

	var out := ArrayMesh.new()
	mdt.commit_to_surface(out)
	var st := SurfaceTool.new()
	st.create_from(out, 0)
	st.generate_normals()
	var final_mesh := st.commit()
	_boulder_mesh_cache[key] = final_mesh
	return final_mesh


static func rock(parent: Node3D, pos: Vector3, scale_v: Vector3, color: Color, name: String = "Rock") -> MeshInstance3D:
	var variant := int(absf(pos.x * 13.0 + pos.z * 7.0)) % 3
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = rounded_boulder_mesh(variant)
	mi.position = pos
	mi.scale = scale_v
	mi.rotation = Vector3(randf() * 0.14, randf() * TAU, randf() * 0.14)
	mi.material_override = cozy_toon_material(color, null, 0.016, 0.14, 0.14)
	parent.add_child(mi)
	var bulk := maxf(scale_v.x, maxf(scale_v.y, scale_v.z))
	if bulk >= 0.95:
		var size := Vector3(maxf(scale_v.x, 0.4) * 1.25, maxf(scale_v.y, 0.25) * 0.85, maxf(scale_v.z, 0.4) * 1.25)
		static_box(parent, size, pos + Vector3(0.0, scale_v.y * 0.12, 0.0), "RockBody")
	return mi


static func mani_wall(parent: Node3D, pos: Vector3, rot_y: float, length: float = 5.4, name: String = "ManiWall") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	var base_stone := Color(0.56, 0.51, 0.44)
	var slate := Color(0.68, 0.65, 0.60)
	var white_stone := Color(0.92, 0.90, 0.85)
	box(root, Vector3(length, 1.05, 0.95), Vector3(0, 0.45, 0), base_stone, Vector3.ZERO, "WallBase")
	box(root, Vector3(length + 0.15, 0.14, 1.08), Vector3(0, 1.02, 0), slate, Vector3.ZERO, "WallCap")
	var slabs := int(length * 2.2)
	for i in slabs:
		var sx := -length * 0.44 + (float(i) / float(max(slabs - 1, 1))) * length * 0.88
		var col := white_stone if i % 3 == 0 else slate.darkened(0.08 * float(i % 2))
		box(root, Vector3(0.32, 0.24, 0.16), Vector3(sx, 1.18, float(i % 3 - 1) * 0.18), col, Vector3(0.12, 0.25 * float(i % 4), 0.08), "ManiSlab")
	static_box(root, Vector3(length, 1.1, 1.0), Vector3(0, 0.55, 0), "ManiWallBody")
	return root


static func tarchen_mast(parent: Node3D, pos: Vector3, height: float = 6.2, name: String = "TarchenMast") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	parent.add_child(root)

	cylinder(root, 0.08, height, Vector3(0, height * 0.5, 0), Color(0.36, 0.24, 0.15), Vector3.ZERO, 8, "MastPole")
	# Small rounded cairn around mast base.
	var stone_m := rounded_boulder_mesh(1)
	var st_mat := cozy_toon_material(Color(0.66, 0.59, 0.50), null, 0.012, 0.12, 0.10)
	for i in 4:
		var a := TAU * float(i) / 4.0
		var s := MeshInstance3D.new()
		s.mesh = stone_m
		s.material_override = st_mat
		s.position = Vector3(cos(a) * 0.36, 0.14, sin(a) * 0.36)
		s.scale = Vector3(0.30, 0.22, 0.28)
		root.add_child(s)

	# Vertical fluttering cloth banner strip (darchog).
	var banner := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.55, height * 0.66)
	q.subdivide_width = 2
	q.subdivide_depth = 6
	banner.mesh = q
	if _flag_shader_cache == null:
		var s := load("res://Scripts/Shaders/prayer_flag.gdshader")
		if s is Shader:
			_flag_shader_cache = s as Shader
	if _flag_shader_cache != null:
		var sm := ShaderMaterial.new()
		sm.shader = _flag_shader_cache
		sm.set_shader_parameter("flag_color", Color(0.95, 0.94, 0.90))
		sm.set_shader_parameter("phase_offset", pos.x * 0.13)
		sm.set_shader_parameter("wind_speed", 4.6)
		sm.set_shader_parameter("wind_strength", 0.12)
		banner.material_override = sm
	else:
		banner.material_override = unshaded(Color(0.95, 0.94, 0.90), 0.96)
	banner.position = Vector3(0.32, height * 0.62, 0.0)
	banner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(banner)
	return root


static func km_milestone(parent: Node3D, pos: Vector3, rot_y: float, km_text: String = "HANLE", name: String = "Milestone") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	root.rotation.y = rot_y
	parent.add_child(root)

	# Iconic Indian BRO yellow-top whitewashed highway milestone.
	box(root, Vector3(0.52, 0.56, 0.24), Vector3(0, 0.28, 0), Color(0.94, 0.93, 0.89), Vector3.ZERO, "StoneWhite")
	box(root, Vector3(0.54, 0.28, 0.25), Vector3(0, 0.66, 0), Color(0.96, 0.74, 0.12), Vector3.ZERO, "StoneYellow")
	if not km_text.is_empty():
		var l := label(root, km_text, Vector3(0, 0.34, 0.135), 24, Color(0.14, 0.12, 0.10), Vector3.ZERO, "KmText")
		l.pixel_size = 0.004
		l.outline_size = 0
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return root

static func horse(parent: Node3D, pos: Vector3, rot_y: float, body_color: Color, scale_f: float = 1.0, name: String = "Horse") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	root.rotation.y = rot_y
	root.scale = Vector3.ONE * scale_f
	parent.add_child(root)

	var dark := body_color.darkened(0.35)
	var light := body_color.lightened(0.16)
	# body
	sphere(root, 0.52, Vector3(0, 1.15, 0), body_color, Vector3(1.55, 0.92, 0.72), "Body")
	# neck and head
	var neck := box(root, Vector3(0.42, 0.95, 0.42), Vector3(0, 1.55, -0.62), body_color, Vector3(0.55, 0, 0), "Neck")
	neck.rotation.x = -0.45
	sphere(root, 0.30, Vector3(0, 1.94, -0.92), body_color, Vector3(1.0, 0.8, 1.35), "Head")
	box(root, Vector3(0.34, 0.42, 0.30), Vector3(0, 1.90, -1.18), light, Vector3.ZERO, "Muzzle")
	# ears
	for x in [-0.13, 0.13]:
		prism(root, Vector3(0.12, 0.22, 0.08), Vector3(x, 2.15, -0.86), dark, Vector3(0.1, 0, 0), "Ear")
	# legs
	for x in [-0.36, 0.36]:
		for z in [-0.56, 0.56]:
			cylinder(root, 0.075, 1.05, Vector3(x, 0.52, z), dark, Vector3.ZERO, 6, "Leg")
	# tail
	prism(root, Vector3(0.16, 0.8, 0.16), Vector3(0, 1.25, 0.72), dark, Vector3(0.5, 0, 0), "Tail")
	# mane
	box(root, Vector3(0.10, 0.55, 0.16), Vector3(0, 1.75, -0.60), dark, Vector3(-0.4, 0, 0), "Mane")
	return root

static func tree(parent: Node3D, pos: Vector3, scale_f: float, leaf_color: Color, style: int = 0, name: String = "Tree") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	root.scale = Vector3.ONE * scale_f
	parent.add_child(root)

	var bark := Color(0.45, 0.32, 0.21)
	var trunk_mesh := CylinderMesh.new()
	trunk_mesh.top_radius = 0.11
	trunk_mesh.bottom_radius = 0.21
	trunk_mesh.height = 2.6
	trunk_mesh.radial_segments = 10
	var trunk_mi := MeshInstance3D.new()
	trunk_mi.name = "Trunk"
	trunk_mi.mesh = trunk_mesh
	trunk_mi.position = Vector3(0, 1.3, 0)
	trunk_mi.material_override = cozy_toon_material(bark, null, 0.012, 0.08, 0.06)
	root.add_child(trunk_mi)
	static_box(root, Vector3(0.42, 2.4, 0.42), Vector3(0, 1.2, 0), "TrunkBody")
	cylinder(root, 0.065, 1.0, Vector3(0.24, 2.1, 0.0), bark, Vector3(0, 0, -0.55), 8, "Branch")
	cylinder(root, 0.055, 0.85, Vector3(-0.20, 2.25, 0.1), bark, Vector3(0, 0, 0.5), 8, "Branch")

	# Fluffy, rounded painterly foliage clouds with soft top-to-bottom lighting.
	var puff_mesh := rounded_boulder_mesh(2)
	if style == 0:
		var offsets := [
			Vector3(0.0, 3.25, 0.0),
			Vector3(0.82, 2.85, 0.34),
			Vector3(-0.78, 2.95, -0.26),
			Vector3(0.18, 2.80, -0.78),
			Vector3(-0.22, 2.75, 0.76),
		]
		for i in offsets.size():
			var r := 1.15 - float(i) * 0.07
			var c := leaf_color.lightened(0.06 * float(i % 3))
			var mi := MeshInstance3D.new()
			mi.name = "Canopy"
			mi.mesh = puff_mesh
			mi.position = offsets[i]
			mi.scale = Vector3(r, r * 0.94, r)
			mi.rotation.y = float(i) * 1.1
			mi.material_override = cozy_toon_material(c, null, 0.014, 0.22, 0.16)
			root.add_child(mi)
	else:
		# Soft rounded Himalayan poplar tiers.
		var tiers := [
			{"p": Vector3(0, 2.85, 0), "s": Vector3(0.92, 1.32, 0.92), "l": 0.0},
			{"p": Vector3(0.10, 3.85, -0.06), "s": Vector3(0.82, 1.20, 0.82), "l": 0.06},
			{"p": Vector3(-0.06, 4.72, 0.05), "s": Vector3(0.64, 1.00, 0.64), "l": 0.12},
		]
		for i in tiers.size():
			var t: Dictionary = tiers[i]
			var mi := MeshInstance3D.new()
			mi.name = "Canopy"
			mi.mesh = puff_mesh
			mi.position = t["p"]
			mi.scale = t["s"]
			mi.rotation.y = float(i) * 1.4
			mi.material_override = cozy_toon_material(leaf_color.lightened(float(t["l"])), null, 0.014, 0.22, 0.16)
			root.add_child(mi)
	return root

static func bush(parent: Node3D, pos: Vector3, scale_f: float, color: Color, name: String = "Bush") -> Node3D:
	var root := Node3D.new()
	root.name = name
	root.position = pos
	root.scale = Vector3.ONE * scale_f
	parent.add_child(root)
	var mesh := rounded_boulder_mesh(1)
	var puffs := [
		{"p": Vector3(0, 0.44, 0), "s": Vector3(0.68, 0.52, 0.66), "c": color},
		{"p": Vector3(0.40, 0.34, 0.18), "s": Vector3(0.52, 0.42, 0.50), "c": color.darkened(0.06)},
		{"p": Vector3(-0.36, 0.32, -0.20), "s": Vector3(0.48, 0.38, 0.46), "c": color.lightened(0.06)},
	]
	for i in puffs.size():
		var pf: Dictionary = puffs[i]
		var mi := MeshInstance3D.new()
		mi.name = "Leaf"
		mi.mesh = mesh
		mi.position = pf["p"]
		mi.scale = pf["s"]
		mi.rotation.y = float(i) * 1.3
		mi.material_override = cozy_toon_material(pf["c"], null, 0.012, 0.18, 0.14)
		root.add_child(mi)
	return root


static func flower_mesh() -> ArrayMesh:
	# Delicate cozy 4-petal alpine saucer bloom (bright petals + warm golden center).
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var center := Vector3(0.0, 0.02, 0.0)
	var r := 0.13
	var dirs: Array[Vector3] = [
		Vector3(1.0, 0.0, 0.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(-1.0, 0.0, 0.0),
		Vector3(0.0, 0.0, -1.0),
	]
	for i in 4:
		var a := dirs[i] * r + Vector3(0.0, 0.035, 0.0)
		var b := dirs[(i + 1) % 4] * r + Vector3(0.0, 0.035, 0.0)
		var mid := (a + b) * 0.62 + Vector3(0.0, 0.04, 0.0)
		# Center golden eye fading to pale petals.
		st.set_color(Color(1.0, 0.86, 0.34))
		st.set_normal(Vector3.UP)
		st.add_vertex(center)
		st.set_color(Color(1.0, 1.0, 1.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(a)
		st.set_color(Color(1.0, 1.0, 1.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(mid)
		st.set_color(Color(1.0, 0.86, 0.34))
		st.set_normal(Vector3.UP)
		st.add_vertex(center)
		st.set_color(Color(1.0, 1.0, 1.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(mid)
		st.set_color(Color(1.0, 1.0, 1.0))
		st.set_normal(Vector3.UP)
		st.add_vertex(b)
	return st.commit()


static func ambient_motes(parent: Node3D, name: String = "SunlitMotes") -> CPUParticles3D:
	var motes := CPUParticles3D.new()
	motes.name = name
	motes.amount = 64
	motes.lifetime = 6.5
	motes.preprocess = 4.0
	motes.randomness = 0.6
	motes.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	motes.emission_box_extents = Vector3(26.0, 7.0, 26.0)
	motes.direction = Vector3(0.8, 0.15, 0.25)
	motes.spread = 35.0
	motes.initial_velocity_min = 0.25
	motes.initial_velocity_max = 0.75
	motes.gravity = Vector3(0.04, 0.02, 0.02)
	motes.scale_amount_min = 0.04
	motes.scale_amount_max = 0.09
	var fade := Gradient.new()
	fade.offsets = PackedFloat32Array([0.0, 0.25, 0.75, 1.0])
	fade.colors = PackedColorArray([
		Color(1.0, 0.94, 0.72, 0.0),
		Color(1.0, 0.94, 0.72, 0.75),
		Color(1.0, 0.92, 0.68, 0.75),
		Color(1.0, 0.92, 0.68, 0.0),
	])
	motes.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.08, 0.08)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.albedo_color = Color(1.0, 0.95, 0.76, 0.9)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	q.material = m
	motes.mesh = q
	motes.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(motes)
	return motes

static func grass_blade_mesh() -> ArrayMesh:
	return ghibli_grass_clump_mesh()


## Lush 14-blade slender arched Studio Ghibli grass carpet clump (spanning ~0.75 m
## with thin graceful curving blades so meadows blend seamlessly without chunky triangles).
static func ghibli_grass_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9103
	for i: int in range(14):
		var ang := TAU * float(i) / 14.0 + rng.randf_range(-0.18, 0.18)
		var rad := rng.randf_range(0.04, 0.36)
		var ox := cos(ang) * rad
		var oz := sin(ang) * rad
		var yaw := ang + rng.randf_range(-0.55, 0.55)
		var hw := rng.randf_range(0.032, 0.048)
		var h := rng.randf_range(0.36, 0.64)
		var bend := rng.randf_range(0.14, 0.28)
		_add_arched_blade(st, Vector3(ox, 0.0, oz), yaw, hw, h, bend, false)
	return st.commit()


## Iconic tall feathery Himalayan golden barley / wheat sheaf clump (14 slender arching
## stalks spanning ~0.82 m with delicate golden grain heads—like Studio Ghibli wheat fields!).
static func ghibli_barley_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 9207
	for i: int in range(14):
		var ang := TAU * float(i) / 14.0 + rng.randf_range(-0.16, 0.16)
		var rad := rng.randf_range(0.04, 0.40)
		var ox := cos(ang) * rad
		var oz := sin(ang) * rad
		var yaw := ang + rng.randf_range(-0.45, 0.45)
		var hw := rng.randf_range(0.026, 0.038)
		var h := rng.randf_range(0.76, 1.08)
		var bend := rng.randf_range(0.22, 0.38)
		_add_arched_blade(st, Vector3(ox, 0.0, oz), yaw, hw, h, bend, true)
	return st.commit()


## Swaying 3-stem alpine wildflower clump: UV.x = 0.0 on green stems, UV.x = 1.0 on cupped 5-petal blooms.
static func ghibli_wildflower_clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var stems: Array[Array] = [
		[Vector3(0.0, 0.0, 0.0), Vector3(0.04, 0.52, 0.03), 0.135],
		[Vector3(0.11, 0.0, -0.07), Vector3(0.18, 0.42, -0.12), 0.115],
		[Vector3(-0.10, 0.0, 0.08), Vector3(-0.17, 0.46, 0.13), 0.125],
	]
	for s_info: Array in stems:
		var base: Vector3 = s_info[0] as Vector3
		var top: Vector3 = s_info[1] as Vector3
		var r: float = float(s_info[2])
		var sw := 0.024
		# Crossed slender green stem quads (UV.x = 0.0 -> shaded as stem_color).
		_add_uv_tri(st, base + Vector3(-sw, 0.0, 0.0), base + Vector3(sw, 0.0, 0.0), top + Vector3(0.0, -0.02, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.92), Vector3.UP)
		_add_uv_tri(st, base + Vector3(0.0, 0.0, -sw), base + Vector3(0.0, 0.0, sw), top + Vector3(0.0, -0.02, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.0), Vector2(0.0, 0.92), Vector3.UP)
		# Cupped 5-petal blossom at top (UV.x = 1.0 -> tinted by MultiMesh instance color!).
		for pi: int in range(5):
			var a0 := TAU * float(pi) / 5.0
			var a1 := TAU * float(pi + 1) / 5.0
			var am := (a0 + a1) * 0.5
			var p0 := top + Vector3(cos(a0) * r * 0.55, 0.03, sin(a0) * r * 0.55)
			var p1 := top + Vector3(cos(a1) * r * 0.55, 0.03, sin(a1) * r * 0.55)
			var tip := top + Vector3(cos(am) * r * 1.08, 0.065, sin(am) * r * 1.08)
			_add_uv_tri(st, top, p0, tip, Vector2(1.0, 0.80), Vector2(1.0, 0.94), Vector2(1.0, 1.0), Vector3.UP)
			_add_uv_tri(st, top, tip, p1, Vector2(1.0, 0.80), Vector2(1.0, 1.0), Vector2(1.0, 0.94), Vector3.UP)
	return st.commit()


static func _add_arched_blade(
	st: SurfaceTool, offset: Vector3, yaw: float, half_w: float, height: float, bend: float, plump_head: bool
) -> void:
	var right := Vector3(cos(yaw), 0.0, sin(yaw))
	var fwd := Vector3(-sin(yaw), 0.0, cos(yaw))
	var n := (fwd * 0.35 + Vector3.UP).normalized()

	var p0_l := offset - right * half_w
	var p0_r := offset + right * half_w
	var w1 := half_w * (0.95 if plump_head else 0.72)
	var p1_c := offset + Vector3(0.0, height * 0.52, 0.0) + fwd * (bend * 0.32)
	var p1_l := p1_c - right * w1
	var p1_r := p1_c + right * w1

	if plump_head:
		# Lower stalk -> plump golden barley ear -> tapered tip.
		var w2 := half_w * 1.18
		var p2_c := offset + Vector3(0.0, height * 0.78, 0.0) + fwd * (bend * 0.68)
		var p2_l := p2_c - right * w2
		var p2_r := p2_c + right * w2
		var tip := offset + Vector3(0.0, height, 0.0) + fwd * bend
		_add_uv_tri(st, p0_l, p0_r, p1_r, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.52), n)
		_add_uv_tri(st, p0_l, p1_r, p1_l, Vector2(0.0, 0.0), Vector2(1.0, 0.52), Vector2(0.0, 0.52), n)
		_add_uv_tri(st, p1_l, p1_r, p2_r, Vector2(0.0, 0.52), Vector2(1.0, 0.52), Vector2(1.0, 0.78), n)
		_add_uv_tri(st, p1_l, p2_r, p2_l, Vector2(0.0, 0.52), Vector2(1.0, 0.78), Vector2(0.0, 0.78), n)
		_add_uv_tri(st, p2_l, p2_r, tip, Vector2(0.0, 0.78), Vector2(1.0, 0.78), Vector2(0.5, 1.0), n)
	else:
		var tip := offset + Vector3(0.0, height, 0.0) + fwd * bend
		_add_uv_tri(st, p0_l, p0_r, p1_r, Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 0.52), n)
		_add_uv_tri(st, p0_l, p1_r, p1_l, Vector2(0.0, 0.0), Vector2(1.0, 0.52), Vector2(0.0, 0.52), n)
		_add_uv_tri(st, p1_l, p1_r, tip, Vector2(0.0, 0.52), Vector2(1.0, 0.52), Vector2(0.5, 1.0), n)


static func _add_uv_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, n: Vector3) -> void:
	st.set_color(Color.WHITE)
	st.set_uv(ua)
	st.set_normal(n)
	st.add_vertex(a)
	st.set_color(Color.WHITE)
	st.set_uv(ub)
	st.set_normal(n)
	st.add_vertex(b)
	st.set_color(Color.WHITE)
	st.set_uv(uc)
	st.set_normal(n)
	st.add_vertex(c)

static func settle_on_terrain(node: Node3D, terrain: Node3D, y_offset: float = 0.0) -> void:
	if terrain and terrain.has_method("mesh_height_at"):
		var p := node.position
		p.y = terrain.mesh_height_at(p.x, p.z) + y_offset
		node.position = p
	elif terrain and terrain.has_method("height_at"):
		var p := node.position
		p.y = terrain.height_at(p.x, p.z) + y_offset
		node.position = p
