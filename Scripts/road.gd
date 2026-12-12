class_name HanleRoad
extends Node3D

## Smooth spline-driven Himalayan roadbed supporting multi-surface profiles
## (BRO blacktop tarmac, broken tarmac, gravel, bad scree patches, water crossings)
## with a dedicated trimesh physics collider so the bike rides silky-smooth
## with zero coarse-terrain bumps, zero ground gaps, and exact boot contact.

@export var width: float = 4.8
@export var shoulder: float = 2.0
@export var surface_style: String = "gravel"
@export var use_spline_elevation: bool = false
@export var build_collider: bool = false
@export var junction_flare_start_m: float = 0.0
@export var junction_y_bias: float = 0.0
@export var visual_start_clip_m: float = 0.0
@export var scatter_stones_enabled: bool = true
@export var place_milestones_enabled: bool = true
@export var terrain_path: NodePath

## Optional per-segment surface profile array loaded from route JSON:
## [{ "t0": 0.0, "t1": 0.2, "surface": "tarmac"|"broken_tarmac"|"gravel"|"bad_patch"|"water_crossing", "roughness": 0.05 }]
var surface_zones: Array = []
## Optional circular cutouts [Vector3(x, z, radius)] where a unified RoadJunction replaces this road's mesh!
var junction_cutouts: Array[Vector3] = []

var terrain: Node3D
var centerline: PackedVector2Array = PackedVector2Array()
var centerline_y: PackedFloat32Array = PackedFloat32Array()
var centerline_t: PackedFloat32Array = PackedFloat32Array()
var cross_sections: Array = []
var cross_tangents: PackedVector2Array = PackedVector2Array()
var seg_clipped: PackedByteArray = PackedByteArray()
var track_half: float = 2.6

var _aabb_min: Vector2 = Vector2.ZERO
var _aabb_max: Vector2 = Vector2.ZERO
var _seg_grid: Dictionary = {}
const _SEG_CELL: float = 32.0

var _road_shader_mat: ShaderMaterial
var _stone_cells: Dictionary = {}


func build(points: PackedVector3Array) -> void:
	if terrain == null:
		terrain = get_node_or_null(terrain_path) as Node3D
	if terrain == null or not terrain.has_method("mesh_height_at"):
		push_error("HanleRoad needs a terrain node implementing mesh_height_at(x, z)")
		return

	var curve := Curve3D.new()
	var n_pts := points.size()
	for i in range(n_pts):
		var p := points[i]
		var pt := p if use_spline_elevation else Vector3(p.x, 0.0, p.z)
		curve.add_point(pt)
	# Apply smooth Catmull-Rom tangents so vertical climbs & switchbacks are C1-continuous!
	if use_spline_elevation and n_pts >= 3:
		for i in range(n_pts):
			var p_prev := points[maxi(i - 1, 0)]
			var p_next := points[mini(i + 1, n_pts - 1)]
			var tan_vec := (p_next - p_prev) * 0.18
			# Limit tangent handle length so tight switchbacks never overshoot!
			var max_len := 26.0
			if i > 0:
				max_len = minf(max_len, points[i].distance_to(points[i - 1]) * 0.34)
			if i < n_pts - 1:
				max_len = minf(max_len, points[i].distance_to(points[i + 1]) * 0.34)
			if tan_vec.length() > max_len:
				tan_vec = tan_vec.normalized() * max_len
			if i > 0:
				curve.set_point_in(i, -tan_vec)
			if i < n_pts - 1:
				curve.set_point_out(i, tan_vec)

	var length := curve.get_baked_length()
	var steps := maxi(64, int(length / 2.2))

	var road_st := SurfaceTool.new()
	road_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_faces := PackedVector3Array()

	var prev_pts: Array[Vector3] = []
	var prev_col := Color(0.0, 0.0, 0.0, 1.0)
	var prev_dist: float = 0.0
	var have_prev := false
	centerline = PackedVector2Array()
	centerline_y = PackedFloat32Array()
	centerline_t = PackedFloat32Array()
	cross_sections = []
	cross_tangents = PackedVector2Array()
	seg_clipped = PackedByteArray()
	track_half = width * 0.5 + 0.45

	for i in steps + 1:
		var t := float(i) / float(steps)
		var dist_m := t * length
		var center := curve.sample_baked(dist_m)
		var ahead := curve.sample_baked(minf(dist_m + 1.2, length))
		var behind := curve.sample_baked(maxf(dist_m - 1.2, 0.0))
		var tangent := (ahead - behind)
		tangent.y = 0.0
		if tangent.length_squared() < 0.0001:
			tangent = Vector3(1.0, 0.0, 0.0)
		tangent = tangent.normalized()
		var right := tangent.cross(Vector3.UP).normalized()

		var flare := 1.0
		if junction_flare_start_m > 0.5 and dist_m < junction_flare_start_m:
			var ft := 1.0 - clampf(dist_m / junction_flare_start_m, 0.0, 1.0)
			flare = 1.0 + 0.42 * ft * ft
		var half_w := width * 0.5 * flare * (0.97 + 0.03 * sin(t * 21.0))
		var base_fade := half_w + shoulder * (1.18 + 0.12 * sin(t * 11.0 + 1.3))

		var p_lf := Vector3(center.x, 0.0, center.z) - right * base_fade
		var p_lb := Vector3(center.x, 0.0, center.z) - right * half_w
		var p_rb := Vector3(center.x, 0.0, center.z) + right * half_w
		var p_rf := Vector3(center.x, 0.0, center.z) + right * base_fade

		var y_c: float
		var y_lb: float
		var y_rb: float
		var y_lf: float
		var y_rf: float

		if use_spline_elevation:
			# Silky-smooth analytical spline elevation! Level drivable crown, and outer gravel embankments
			# that ALWAYS plunge -14 cm INTO the real terrain mesh (ZERO floating edges, smooth off-road climb!).
			var j_bias := 0.0
			if junction_flare_start_m > 0.5 and dist_m < junction_flare_start_m:
				j_bias = junction_y_bias * (1.0 - clampf(dist_m / junction_flare_start_m, 0.0, 1.0))
			y_c = center.y + 0.055 + j_bias
			y_lb = center.y + 0.040 + j_bias
			y_rb = center.y + 0.040 + j_bias
			var t_lf: float = float(terrain.mesh_height_at(p_lf.x, p_lf.z))
			var t_rf: float = float(terrain.mesh_height_at(p_rf.x, p_rf.z))
			# On downhill mountain embankments, widen the graded gravel bank so the bike can climb back on easily!
			var extra_l := clampf((center.y - t_lf - 0.18) * 1.15, 0.0, 3.0)
			if extra_l > 0.08:
				p_lf = Vector3(center.x, 0.0, center.z) - right * (base_fade + extra_l)
				t_lf = float(terrain.mesh_height_at(p_lf.x, p_lf.z))
			var extra_r := clampf((center.y - t_rf - 0.18) * 1.15, 0.0, 3.0)
			if extra_r > 0.08:
				p_rf = Vector3(center.x, 0.0, center.z) + right * (base_fade + extra_r)
				t_rf = float(terrain.mesh_height_at(p_rf.x, p_rf.z))
			# Anchor firmly -14 cm BELOW the terrain surface (never floating in mid-air; capped only at deep gorge drops).
			y_lf = clampf(t_lf - 0.14, center.y - 4.5, center.y + 0.45)
			y_rf = clampf(t_rf - 0.14, center.y - 4.5, center.y + 0.45)
		else:
			var yc: float = float(terrain.mesh_height_at(center.x, center.z))
			y_lf = float(terrain.mesh_height_at(p_lf.x, p_lf.z)) + 0.08
			y_lb = maxf(float(terrain.mesh_height_at(p_lb.x, p_lb.z)), yc - 0.14) + 0.12
			y_rb = maxf(float(terrain.mesh_height_at(p_rb.x, p_rb.z)), yc - 0.14) + 0.12
			y_rf = float(terrain.mesh_height_at(p_rf.x, p_rf.z)) + 0.08
			y_c = maxf(yc + 0.14, (y_lb + y_rb) * 0.5 + 0.02)

		var row: Array[Vector3] = [
			Vector3(p_lf.x, y_lf, p_lf.z),
			Vector3(p_lb.x, y_lb, p_lb.z),
			Vector3(center.x, y_c, center.z),
			Vector3(p_rb.x, y_rb, p_rb.z),
			Vector3(p_rf.x, y_rf, p_rf.z),
		]
		var u_vals: Array[float] = [-1.0, -0.58, 0.0, 0.58, 1.0]
		var surf_col := _surface_color_at_t(t)
		if junction_flare_start_m > 0.5 and dist_m < 6.0:
			surf_col.a = smoothstep(0.0, 5.5, dist_m)
		centerline.append(Vector2(center.x, center.z))
		centerline_y.append(y_c)
		centerline_t.append(t)
		cross_sections.append(row)
		cross_tangents.append(Vector2(tangent.x, tangent.z).normalized())

		if have_prev:
			var seg_mid := (prev_pts[2] + row[2]) * 0.5
			var clipped_by_start := visual_start_clip_m > 0.5 and prev_dist < visual_start_clip_m
			var clipped_by_junc := false
			for jc: Vector3 in junction_cutouts:
				if Vector2(seg_mid.x, seg_mid.z).distance_to(Vector2(jc.x, jc.y)) < jc.z:
					clipped_by_junc = true
					break
			var is_clipped := clipped_by_start or clipped_by_junc
			seg_clipped.append(1 if is_clipped else 0)
			if not is_clipped:
				for s_idx: int in range(4):
					_add_uv_quad(
						road_st,
						prev_pts[s_idx], prev_pts[s_idx + 1],
						row[s_idx], row[s_idx + 1],
						u_vals[s_idx], u_vals[s_idx + 1],
						prev_dist, dist_m,
						prev_col, surf_col
					)
			if build_collider and not is_clipped:
				# Build smooth trimesh collider across the drivable bed + gentle shoulder lip!
				for s_idx: int in range(4):
					var a := prev_pts[s_idx]
					var b := prev_pts[s_idx + 1]
					var c := row[s_idx]
					var d := row[s_idx + 1]
					var n := (b - a).cross(c - a)
					if n.y >= 0.0:
						col_faces.append(a)
						col_faces.append(b)
						col_faces.append(d)
						col_faces.append(a)
						col_faces.append(d)
						col_faces.append(c)
					else:
						col_faces.append(a)
						col_faces.append(d)
						col_faces.append(b)
						col_faces.append(a)
						col_faces.append(c)
						col_faces.append(d)

		prev_pts = row
		prev_col = surf_col
		prev_dist = dist_m
		have_prev = true

	_build_segment_grid()
	_commit_ghibli_road(road_st)
	if build_collider and col_faces.size() >= 3:
		_commit_road_collider(col_faces)
	if scatter_stones_enabled:
		_scatter_stones(curve, length)
	if place_milestones_enabled:
		_place_milestones(curve, length)


func _zone_color_values(z: Dictionary) -> Color:
	var stype: String = String(z.get("surface", surface_style))
	var rough: float = float(z.get("roughness", 0.1))
	match stype:
		"tarmac":
			return Color(1.0, clampf(rough, 0.0, 0.15), 0.0, 1.0)
		"broken_tarmac":
			return Color(0.85, clampf(rough + 0.28, 0.45, 0.95), 0.0, 1.0)
		"gravel":
			return Color(0.0, clampf(rough * 0.5, 0.0, 0.25), 0.0, 1.0)
		"bad_patch":
			return Color(0.0, clampf(rough + 0.25, 0.65, 1.0), 0.0, 1.0)
		"water_crossing":
			return Color(0.0, 0.35, 1.0, 1.0)
	return Color(1.0 if surface_style == "tarmac" else 0.0, 0.0, 0.0, 1.0)


func _surface_color_at_t(t: float) -> Color:
	if surface_zones.is_empty():
		return Color(1.0 if surface_style == "tarmac" else 0.0, 0.0, 0.0, 1.0)
	var blend_half := 0.012
	for idx: int in range(surface_zones.size()):
		var z: Dictionary = surface_zones[idx] as Dictionary
		var t0: float = float(z.get("t0", 0.0))
		var t1: float = float(z.get("t1", 1.0))
		if t >= t0 and t <= t1 + 0.0001:
			var c_cur := _zone_color_values(z)
			# Smooth organic feather into neighboring surface zones (no abrupt straight line between tarmac & gravel!).
			if idx > 0 and (t - t0) < blend_half:
				var c_prev := _zone_color_values(surface_zones[idx - 1] as Dictionary)
				var w := smoothstep(0.0, blend_half, t - t0) * 0.5 + 0.5
				return c_prev.lerp(c_cur, w)
			if idx < surface_zones.size() - 1 and (t1 - t) < blend_half:
				var c_next := _zone_color_values(surface_zones[idx + 1] as Dictionary)
				var w := smoothstep(0.0, blend_half, t1 - t) * 0.5 + 0.5
				return c_next.lerp(c_cur, w)
			return c_cur
	return Color(1.0 if surface_style == "tarmac" else 0.0, 0.0, 0.0, 1.0)


func _zone_at_t(t: float) -> Dictionary:
	if surface_zones.is_empty():
		return {"surface": surface_style, "roughness": 0.06 if surface_style == "tarmac" else 0.26}
	for item in surface_zones:
		var z: Dictionary = item as Dictionary
		if t >= float(z.get("t0", 0.0)) and t <= float(z.get("t1", 1.0)) + 0.0001:
			return z
	return {"surface": surface_style, "roughness": 0.06 if surface_style == "tarmac" else 0.26}


func _add_uv_quad(
	st: SurfaceTool,
	a: Vector3, b: Vector3, c: Vector3, d: Vector3,
	u0: float, u1: float, v0: float, v1: float,
	c_prev: Color, c_cur: Color
) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < 0.0:
		n = -n
	var verts: Array[Vector3] = [a, b, d, a, d, c]
	var uvs: Array[Vector2] = [
		Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1),
		Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1),
	]
	var cols: Array[Color] = [c_prev, c_prev, c_cur, c_prev, c_cur, c_cur]
	for idx: int in range(6):
		st.set_color(cols[idx])
		st.set_uv(uvs[idx])
		st.set_normal(n)
		st.add_vertex(verts[idx])


func _commit_ghibli_road(st: SurfaceTool) -> void:
	var mesh := st.commit()
	var sh := load("res://Scripts/Shaders/ghibli_road.gdshader")
	if sh is Shader:
		_road_shader_mat = ShaderMaterial.new()
		_road_shader_mat.shader = sh as Shader
		_road_shader_mat.set_shader_parameter("snow_cover", 0.0)
		_road_shader_mat.set_shader_parameter("is_tarmac", surface_style == "tarmac" and surface_zones.is_empty())
		_road_shader_mat.set_shader_parameter("fade_dash_start", junction_flare_start_m)
		mesh.surface_set_material(0, _road_shader_mat)
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.76, 0.65, 0.48)
		mat.roughness = 0.98
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, mat)
	var mi := MeshInstance3D.new()
	mi.name = "GhibliRoadMesh"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _commit_road_collider(faces: PackedVector3Array) -> void:
	var body := StaticBody3D.new()
	body.name = "SmoothRoadCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(faces)
	var col := CollisionShape3D.new()
	col.shape = shape
	body.add_child(col)
	add_child(body)


func set_snow_cover(amount: float) -> void:
	var a := clampf(amount, 0.0, 1.0)
	if _road_shader_mat != null:
		_road_shader_mat.set_shader_parameter("snow_cover", a)


func sample_stone_bump(x: float, z: float) -> float:
	if _stone_cells.is_empty():
		return 0.0
	var cx: int = int(floor(x * 0.25))
	var cz: int = int(floor(z * 0.25))
	var best: float = 0.0
	for ox: int in range(-1, 2):
		for oz: int in range(-1, 2):
			var key := Vector2i(cx + ox, cz + oz)
			if not _stone_cells.has(key):
				continue
			var list: Array = _stone_cells[key]
			for item in list:
				var st: Vector4 = item as Vector4
				var dx: float = x - st.x
				var dz: float = z - st.y
				var r: float = st.z
				var d2: float = dx * dx + dz * dz
				if d2 < r * r:
					var t: float = sqrt(d2) / maxf(r, 0.05)
					var h: float = st.w * (0.5 + 0.5 * cos(PI * t))
					if h > best:
						best = h
	return best


func _scatter_stones(curve: Curve3D, length: float) -> void:
	_stone_cells.clear()
	var rock := LowPoly.rounded_boulder_mesh(0).duplicate() as ArrayMesh
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.68, 0.56, 0.44)
	mat.roughness = 0.98
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
	rock.surface_set_material(0, mat)

	var count := int(length / 1.45)
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4401
	var palette: Array[Color] = [
		Color(0.62, 0.49, 0.34),
		Color(0.74, 0.59, 0.40),
		Color(0.50, 0.41, 0.32),
		Color(0.80, 0.68, 0.49),
	]
	for i in count:
		var d := rng.randf() * length
		var t_norm := clampf(d / maxf(length, 1.0), 0.0, 1.0)
		var zone := _zone_at_t(t_norm)
		var stype: String = String(zone.get("surface", surface_style))
		var is_smooth_tarmac := (stype == "tarmac")
		var is_bad := (stype == "bad_patch" or stype == "broken_tarmac")
		# Smooth BRO tarmac has zero stones in the driving lane (only sparse outer shoulder gravel)!
		if is_smooth_tarmac and i % 3 != 0:
			continue

		var p := curve.sample_baked(d)
		# Keep junctions & start-clips crisp and free of stray roadside pebbles!
		if visual_start_clip_m > 0.5 and d < visual_start_clip_m + 3.0:
			continue
		var in_junc := false
		for jc: Vector3 in junction_cutouts:
			if Vector2(p.x, p.z).distance_to(Vector2(jc.x, jc.y)) < jc.z + 5.0:
				in_junc = true
				break
		if in_junc:
			continue
		var ahead := curve.sample_baked(minf(d + 1.0, length))
		var back := curve.sample_baked(maxf(d - 1.0, 0.0))
		var tang := ahead - back
		tang.y = 0.0
		var right := tang.normalized().cross(Vector3.UP).normalized()
		var lateral := rng.randf_range(2.25, 3.35)
		if is_bad and i % 3 == 0:
			lateral = rng.randf_range(-1.6, 1.6)
		elif (not is_smooth_tarmac) and i % 6 == 0:
			lateral = rng.randf_range(-0.45, 0.45)
		else:
			lateral *= 1.0 if rng.randf() > 0.5 else -1.0

		var pos := Vector3(p.x, 0.0, p.z) + right * lateral
		var s := rng.randf_range(0.06, 0.14)
		if is_bad and i % 5 == 0:
			s = rng.randf_range(0.14, 0.24)
		var h_ratio := rng.randf_range(0.40, 0.72)
		pos.y = (p.y if (use_spline_elevation and absf(lateral) < width * 0.52) else float(terrain.mesh_height_at(pos.x, pos.z))) + s * 0.18
		var stone_basis := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * h_ratio, s))
		transforms.append(Transform3D(stone_basis, pos))
		colors.append(palette[i % palette.size()])
		if s >= 0.085 and not is_smooth_tarmac:
			var cell := Vector2i(int(floor(pos.x * 0.25)), int(floor(pos.z * 0.25)))
			if not _stone_cells.has(cell):
				_stone_cells[cell] = []
			var bump_h := clampf(s * h_ratio * 0.78, 0.035, 0.16)
			(_stone_cells[cell] as Array).append(Vector4(pos.x, pos.z, maxf(s * 1.45, 0.26), bump_h))

	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = rock
	mm.instance_count = transforms.size()
	for idx: int in range(transforms.size()):
		mm.set_instance_transform(idx, transforms[idx])
		mm.set_instance_color(idx, colors[idx])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "TrackStones"
	mmi.multimesh = mm
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _place_milestones(curve: Curve3D, length: float) -> void:
	var dist := 95.0
	var idx := 1
	while dist < length - 85.0:
		var p := curve.sample_baked(dist)
		var ahead := curve.sample_baked(minf(dist + 1.5, length))
		var back := curve.sample_baked(maxf(dist - 1.5, 0.0))
		var tangent := (ahead - back)
		tangent.y = 0.0
		tangent = tangent.normalized()
		var right := tangent.cross(Vector3.UP).normalized()
		var pos := Vector3(p.x, 0.0, p.z) + right * 3.85
		pos.y = float(terrain.mesh_height_at(pos.x, pos.z))
		var yaw := atan2(-tangent.x, -tangent.z)
		LowPoly.km_milestone(self, pos, yaw, "%d KM" % idx, "Milestone_%d" % idx)
		dist += 180.0
		idx += 1


func _build_segment_grid() -> void:
	_seg_grid.clear()
	if centerline.size() < 2:
		return
	_aabb_min = centerline[0]
	_aabb_max = centerline[0]
	for i in range(centerline.size() - 1):
		var a := centerline[i]
		var b := centerline[i + 1]
		_aabb_min.x = minf(_aabb_min.x, minf(a.x, b.x))
		_aabb_min.y = minf(_aabb_min.y, minf(a.y, b.y))
		_aabb_max.x = maxf(_aabb_max.x, maxf(a.x, b.x))
		_aabb_max.y = maxf(_aabb_max.y, maxf(a.y, b.y))
		var gx0 := int(floor(minf(a.x, b.x) / _SEG_CELL))
		var gx1 := int(floor(maxf(a.x, b.x) / _SEG_CELL))
		var gz0 := int(floor(minf(a.y, b.y) / _SEG_CELL))
		var gz1 := int(floor(maxf(a.y, b.y) / _SEG_CELL))
		for gx in range(gx0, gx1 + 1):
			for gz in range(gz0, gz1 + 1):
				var key := Vector2i(gx, gz)
				if not _seg_grid.has(key):
					_seg_grid[key] = PackedInt32Array()
				var bucket: PackedInt32Array = _seg_grid[key]
				bucket.append(i)
				_seg_grid[key] = bucket


func _nearest_segment_info(x: float, z: float) -> Vector3:
	# Returns Vector3(distance_m, road_y, progress_t)
	if centerline.size() < 2:
		return Vector3(1.0e9, 0.0, 0.0)
	var p := Vector2(x, z)
	var gx := int(floor(x / _SEG_CELL))
	var gz := int(floor(z / _SEG_CELL))
	var best_d := 1.0e9
	var best_y := 0.0
	var best_t := 0.0
	var checked_any := false
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var key := Vector2i(gx + dx, gz + dz)
			if not _seg_grid.has(key):
				continue
			var bucket: PackedInt32Array = _seg_grid[key]
			for idx in bucket:
				checked_any = true
				var a := centerline[idx]
				var b := centerline[idx + 1]
				var ab := b - a
				var len_sq := ab.length_squared()
				var frac := 0.0
				if len_sq > 0.0001:
					frac = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
				var d := p.distance_to(a + ab * frac)
				if d < best_d:
					best_d = d
					best_y = lerpf(centerline_y[idx], centerline_y[idx + 1], frac)
					best_t = lerpf(centerline_t[idx], centerline_t[idx + 1], frac)
	if checked_any:
		return Vector3(best_d, best_y, best_t)
	var clamped := Vector2(clampf(x, _aabb_min.x, _aabb_max.x), clampf(z, _aabb_min.y, _aabb_max.y))
	var approx := p.distance_to(clamped)
	if approx > 64.0:
		return Vector3(approx, 0.0, 0.0)
	for i in range(centerline.size() - 1):
		var a := centerline[i]
		var b := centerline[i + 1]
		var ab := b - a
		var len_sq := ab.length_squared()
		var frac := 0.0
		if len_sq > 0.0001:
			frac = clampf((p - a).dot(ab) / len_sq, 0.0, 1.0)
		var d := p.distance_to(a + ab * frac)
		if d < best_d:
			best_d = d
			best_y = lerpf(centerline_y[i], centerline_y[i + 1], frac)
			best_t = lerpf(centerline_t[i], centerline_t[i + 1], frac)
	return Vector3(best_d, best_y, best_t)


func distance_to_center(x: float, z: float) -> float:
	return _nearest_segment_info(x, z).x


func distance_to_track(x: float, z: float) -> float:
	return _nearest_segment_info(x, z).x


func on_track(x: float, z: float) -> bool:
	return _nearest_segment_info(x, z).x <= track_half


## Returns rich surface query for physics & suspension:
## { "on_road": bool, "surface": String, "roughness": float, "road_y": float, "dist": float }
func sample_road_surface(x: float, z: float) -> Dictionary:
	var info := _nearest_segment_info(x, z)
	if info.x > track_half:
		return {"on_road": false, "surface": "offroad", "roughness": 0.45, "road_y": info.y, "dist": info.x}
	var zone := _zone_at_t(info.z)
	return {
		"on_road": true,
		"surface": String(zone.get("surface", surface_style)),
		"roughness": float(zone.get("roughness", 0.06 if surface_style == "tarmac" else 0.26)),
		"road_y": info.y,
		"dist": info.x,
	}


## Returns the exact unclipped cross-section rows [p_lf, p_lb, p_c, p_rb, p_rf] bounding a junction cutout!
func get_cutout_mouths(center_xz: Vector2) -> Dictionary:
	if cross_sections.size() < 4 or seg_clipped.is_empty():
		return {}
	var best_idx := 0
	var best_d := 1.0e9
	for i: int in range(centerline.size()):
		var d := centerline[i].distance_to(center_xz)
		if d < best_d:
			best_d = d
			best_idx = i
	var k0 := clampi(best_idx, 0, seg_clipped.size() - 1)
	if seg_clipped[k0] == 0:
		# Search immediate neighbors in case best_idx landed on a boundary
		var found := false
		for off: int in range(1, 6):
			if k0 - off >= 0 and seg_clipped[k0 - off] == 1:
				k0 = k0 - off
				found = true
				break
			if k0 + off < seg_clipped.size() and seg_clipped[k0 + off] == 1:
				k0 = k0 + off
				found = true
				break
		if not found:
			return {}
	var first_clip := k0
	while first_clip > 0 and seg_clipped[first_clip - 1] == 1:
		first_clip -= 1
	var last_clip := k0
	while last_clip + 1 < seg_clipped.size() and seg_clipped[last_clip + 1] == 1:
		last_clip += 1
	var in_idx := clampi(first_clip, 0, cross_sections.size() - 1)
	var out_idx := clampi(last_clip + 1, 0, cross_sections.size() - 1)
	return {
		"anchor_idx": best_idx,
		"origin2": centerline[best_idx],
		"y0": centerline_y[best_idx],
		"in_row": cross_sections[in_idx],
		"in_dir": cross_tangents[in_idx],
		"out_row": cross_sections[out_idx],
		"out_dir": cross_tangents[out_idx],
	}


## Returns the exact first visually rendered cross-section row [p_lf, p_lb, p_c, p_rb, p_rf] of a clipped spur road!
func get_start_mouth() -> Dictionary:
	if cross_sections.size() < 4 or seg_clipped.is_empty():
		return {}
	var k := 0
	while k < seg_clipped.size() and seg_clipped[k] == 1:
		k += 1
	k = clampi(k, 0, cross_sections.size() - 1)
	return {
		"idx": k,
		"row": cross_sections[k],
		"dir": cross_tangents[k],
	}
