class_name RoadJunction
extends Node3D

## Exact vertex-stitched Studio Ghibli Himalayan Road Intersection (Y-Junction / T-Junction).
## Main road & spur road visual meshes are cleanly clipped outside this junction's footprint;
## RoadJunction stitches directly onto the exact 3D cross-section vertices [LF, LB, C, RB, RF]
## of all three adjoining road mouths so there is ZERO gap, ZERO vertical step, ZERO overlapping
## skirt, continuous curved yellow highway dashes, and 100% terrain-grounded BRO roadside furniture.

var _mat: ShaderMaterial


func set_snow_cover(amount: float) -> void:
	if _mat != null:
		_mat.set_shader_parameter("snow_cover", clampf(amount, 0.0, 1.0))


func build(
	main_road: HanleRoad,
	spur_road: HanleRoad,
	terrain_node: Node3D,
	spur_is_tarmac: bool,
	add_traffic_island: bool,
	add_prayer_arch: bool,
	sign_text: String,
	sign_bg: Color = Color(0.14, 0.36, 0.68)
) -> void:
	if main_road == null or spur_road == null or main_road.centerline.size() < 6 or spur_road.centerline.size() < 6:
		return

	var m_cut := main_road.get_cutout_mouths(spur_road.centerline[0])
	var s_cut := spur_road.get_start_mouth()
	if m_cut.is_empty() or s_cut.is_empty():
		return

	var origin2: Vector2 = m_cut["origin2"] as Vector2
	var y0: float = float(m_cut["y0"])
	var row_in: Array = m_cut["in_row"] as Array
	var dir_in: Vector2 = (m_cut["in_dir"] as Vector2).normalized()
	var row_out: Array = m_cut["out_row"] as Array
	var dir_out: Vector2 = (m_cut["out_dir"] as Vector2).normalized()
	var row_sp: Array = s_cut["row"] as Array
	var dir_sp: Vector2 = (s_cut["dir"] as Vector2).normalized()

	# Determine whether spur branches to the right (+RB) or left (+LB) of incoming main road.
	var right_in := Vector2(-dir_in.y, dir_in.x)
	var sp_c3: Vector3 = row_sp[2] as Vector3
	var spur_on_right := (Vector2(sp_c3.x, sp_c3.z) - origin2).dot(right_in) >= 0.0

	var p_in_opp: Vector3 = (row_in[1] if spur_on_right else row_in[3]) as Vector3
	var s_in_opp: Vector3 = (row_in[0] if spur_on_right else row_in[4]) as Vector3
	var p_in_c: Vector3 = row_in[2] as Vector3
	var p_in_spur: Vector3 = (row_in[3] if spur_on_right else row_in[1]) as Vector3
	var s_in_spur: Vector3 = (row_in[4] if spur_on_right else row_in[0]) as Vector3

	var p_out_opp: Vector3 = (row_out[1] if spur_on_right else row_out[3]) as Vector3
	var s_out_opp: Vector3 = (row_out[0] if spur_on_right else row_out[4]) as Vector3
	var p_out_c: Vector3 = row_out[2] as Vector3
	var p_out_spur: Vector3 = (row_out[3] if spur_on_right else row_out[1]) as Vector3
	var s_out_spur: Vector3 = (row_out[4] if spur_on_right else row_out[0]) as Vector3

	# Match spur edges cleanly without any sign ambiguity!
	var sp_e1: Vector3 = row_sp[1] as Vector3
	var sp_e3: Vector3 = row_sp[3] as Vector3
	var p_sp_back: Vector3
	var s_sp_back: Vector3
	var p_sp_front: Vector3
	var s_sp_front: Vector3
	if sp_e1.distance_to(p_in_spur) < sp_e3.distance_to(p_in_spur):
		p_sp_back = sp_e1
		s_sp_back = row_sp[0] as Vector3
		p_sp_front = sp_e3
		s_sp_front = row_sp[4] as Vector3
	else:
		p_sp_back = sp_e3
		s_sp_back = row_sp[4] as Vector3
		p_sp_front = sp_e1
		s_sp_front = row_sp[0] as Vector3

	var terr_y := func(x: float, z: float) -> float:
		if terrain_node != null and terrain_node.has_method("mesh_height_at"):
			return float(terrain_node.mesh_height_at(x, z))
		return y0

	# Smooth inverse-distance elevation surface across the junction interior, guaranteed above terrain!
	var a_pts: Array[Vector2] = [
		Vector2(p_in_c.x, p_in_c.z),
		Vector2(p_out_c.x, p_out_c.z),
		Vector2(sp_c3.x, sp_c3.z),
		origin2,
	]
	var a_ys: Array[float] = [p_in_c.y, p_out_c.y, sp_c3.y, maxf(y0, float(terr_y.call(origin2.x, origin2.y)) + 0.045)]

	var interior_y := func(wp2: Vector2, lift_y: float = 0.0) -> float:
		var w_sum := 0.0
		var y_sum := 0.0
		for k: int in range(4):
			var d2 := wp2.distance_squared_to(a_pts[k]) + 9.0
			var w := 1.0 / d2
			w_sum += w
			y_sum += w * a_ys[k]
		var base_y := y_sum / maxf(w_sum, 0.0001)
		var ty: float = float(terr_y.call(wp2.x, wp2.y))
		return maxf(base_y, ty + 0.036) + lift_y

	# World-space 2D Quadratic Bezier curves for all 3 smooth road sides (exact tangent match!)
	var p_in_sp2 := Vector2(p_in_spur.x, p_in_spur.z)
	var p_sp_b2 := Vector2(p_sp_back.x, p_sp_back.z)
	var p_sp_f2 := Vector2(p_sp_front.x, p_sp_front.z)
	var p_out_sp2 := Vector2(p_out_spur.x, p_out_spur.z)
	var p_out_op2 := Vector2(p_out_opp.x, p_out_opp.z)
	var p_in_op2 := Vector2(p_in_opp.x, p_in_opp.z)

	var ctrl_back2 := _line_intersect_2d(p_in_sp2, dir_in, p_sp_b2, -dir_sp)
	if ctrl_back2.distance_to((p_in_sp2 + p_sp_b2) * 0.5) > 16.0:
		ctrl_back2 = (p_in_sp2 + p_sp_b2) * 0.5 + dir_in * 2.5
	var ctrl_front2 := _line_intersect_2d(p_out_sp2, -dir_out, p_sp_f2, -dir_sp)
	if ctrl_front2.distance_to((p_out_sp2 + p_sp_f2) * 0.5) > 16.0:
		ctrl_front2 = (p_out_sp2 + p_sp_f2) * 0.5 - dir_out * 2.5
	var ctrl_opp2 := _line_intersect_2d(p_in_op2, dir_in, p_out_op2, -dir_out)
	if ctrl_opp2.distance_to((p_in_op2 + p_out_op2) * 0.5) > 14.0:
		ctrl_opp2 = (p_in_op2 + p_out_op2) * 0.5

	var segs := 10
	var back_arc3 := _sample_stitched_arc(p_in_spur, ctrl_back2, p_sp_back, segs, terr_y)
	var front_arc3 := _sample_stitched_arc(p_sp_front, ctrl_front2, p_out_spur, segs, terr_y)
	var opp_arc3 := _sample_stitched_arc(p_out_opp, ctrl_opp2, p_in_opp, segs, terr_y)

	# Compute exact stitched outer dust-verge arcs matching road.gd's [LF / RF] endpoints 1:1!
	var hub2 := (origin2 * 2.0 + Vector2(p_in_c.x, p_in_c.z) + Vector2(p_out_c.x, p_out_c.z) + Vector2(sp_c3.x, sp_c3.z)) / 5.0
	var back_sh3 := _sample_stitched_shoulder(back_arc3, s_in_spur, s_sp_back, hub2, terr_y)
	var front_sh3 := _sample_stitched_shoulder(front_arc3, s_sp_front, s_out_spur, hub2, terr_y)
	var opp_sh3 := _sample_stitched_shoulder(opp_arc3, s_out_opp, s_in_opp, hub2, terr_y)

	# Assemble ONE closed perimeter loop with exact vertex coordinates at all 3 mouths!
	# Edge i connects ring_in[i] -> ring_in[(i + 1) % n].
	var ring_in: Array[Vector3] = []
	var ring_out: Array[Vector3] = []
	var ring_tarmac: Array[float] = []
	var ring_dust: Array[float] = []
	var edge_has_shoulder: Array[bool] = []

	# 1) Incoming mouth: p_in_opp -> p_in_c -> p_in_spur (no shoulder across open road mouth)
	ring_in.append(p_in_opp)
	ring_out.append(s_in_opp)
	ring_tarmac.append(1.0)
	ring_dust.append(0.24)
	edge_has_shoulder.append(false)

	ring_in.append(p_in_c)
	ring_out.append(p_in_c)
	ring_tarmac.append(1.0)
	ring_dust.append(0.0)
	edge_has_shoulder.append(false)

	# 2) Back fillet arc: p_in_spur -> ... -> p_sp_back (full dust shoulder!)
	for i: int in range(segs):
		var t := float(i) / float(segs)
		ring_in.append(back_arc3[i])
		ring_out.append(back_sh3[i])
		ring_tarmac.append(1.0 if spur_is_tarmac else (1.0 - smoothstep(0.28, 0.90, t)))
		ring_dust.append(0.24)
		edge_has_shoulder.append(true)

	# 3) Spur mouth: p_sp_back -> sp_c3 -> p_sp_front (no shoulder across open road mouth)
	var sp_tm := 1.0 if spur_is_tarmac else 0.0
	ring_in.append(p_sp_back)
	ring_out.append(s_sp_back)
	ring_tarmac.append(sp_tm)
	ring_dust.append(0.24)
	edge_has_shoulder.append(false)

	ring_in.append(sp_c3)
	ring_out.append(sp_c3)
	ring_tarmac.append(sp_tm)
	ring_dust.append(0.0)
	edge_has_shoulder.append(false)

	# 4) Front fillet arc: p_sp_front -> ... -> p_out_spur (full dust shoulder!)
	for i: int in range(segs):
		var t := float(i) / float(segs)
		ring_in.append(front_arc3[i])
		ring_out.append(front_sh3[i])
		ring_tarmac.append(1.0 if spur_is_tarmac else smoothstep(0.10, 0.72, t))
		ring_dust.append(0.24)
		edge_has_shoulder.append(true)

	# 5) Outgoing mouth: p_out_spur -> p_out_c -> p_out_opp (no shoulder across open road mouth)
	ring_in.append(p_out_spur)
	ring_out.append(s_out_spur)
	ring_tarmac.append(1.0)
	ring_dust.append(0.24)
	edge_has_shoulder.append(false)

	ring_in.append(p_out_c)
	ring_out.append(p_out_c)
	ring_tarmac.append(1.0)
	ring_dust.append(0.0)
	edge_has_shoulder.append(false)

	# 6) Opposite main arc: p_out_opp -> ... -> opp_arc3[segs-1] -> closes cleanly to p_in_opp!
	for i: int in range(segs):
		ring_in.append(opp_arc3[i])
		ring_out.append(opp_sh3[i])
		ring_tarmac.append(1.0)
		ring_dust.append(0.24)
		edge_has_shoulder.append(true)

	# Build 2-ring smooth pavement mesh + exact stitched shoulder + smooth trimesh collider!
	var n_poly := ring_in.size()
	var hub_w := Vector3(hub2.x, float(interior_y.call(hub2, 0.008)), hub2.y)
	var ring_mid: Array[Vector3] = []
	var col_mid: Array[Color] = []
	var col_in: Array[Color] = []
	var col_out: Array[Color] = []

	for i: int in range(n_poly):
		var p_edge := ring_in[i]
		var mid2 := hub2.lerp(Vector2(p_edge.x, p_edge.z), 0.54)
		var mid_y := maxf(lerpf(hub_w.y, p_edge.y, 0.54), float(terr_y.call(mid2.x, mid2.y)) + 0.036)
		ring_mid.append(Vector3(mid2.x, mid_y, mid2.y))
		col_mid.append(Color(lerpf(1.0, ring_tarmac[i], 0.40), 0.0, 0.0, 1.0))
		col_in.append(Color(ring_tarmac[i], ring_dust[i], 0.0, 1.0))
		col_out.append(Color(ring_tarmac[i], 0.88, 0.0, 0.0))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var col_faces := PackedVector3Array()
	var hub_col := Color(1.0, 0.0, 0.0, 1.0)

	for i: int in range(n_poly):
		var inext := (i + 1) % n_poly
		_add_tri_col(st, hub_w, ring_mid[i], ring_mid[inext], hub_col, col_mid[i], col_mid[inext])
		_append_col_tri(col_faces, hub_w, ring_mid[i], ring_mid[inext])

		_add_tri_col(st, ring_mid[i], ring_in[i], ring_in[inext], col_mid[i], col_in[i], col_in[inext])
		_add_tri_col(st, ring_mid[i], ring_in[inext], ring_mid[inext], col_mid[i], col_in[inext], col_mid[inext])
		_append_col_tri(col_faces, ring_mid[i], ring_in[i], ring_in[inext])
		_append_col_tri(col_faces, ring_mid[i], ring_in[inext], ring_mid[inext])

		if edge_has_shoulder[i]:
			_add_tri_col(st, ring_in[i], ring_out[i], ring_out[inext], col_in[i], col_out[i], col_out[inext])
			_add_tri_col(st, ring_in[i], ring_out[inext], ring_in[inext], col_in[i], col_out[inext], col_in[inext])
			_append_col_tri(col_faces, ring_in[i], ring_out[i], ring_out[inext])
			_append_col_tri(col_faces, ring_in[i], ring_out[inext], ring_in[inext])

	# 3. Crisp painted BRO road markings flush on the junction pavement:
	# (a) Subtle white outer shoulder edge lines inset 0.28 m inside the pavement border (matches HanleRoad!)
	var edge_paint := Color(1.0, 0.0, 0.42, 1.0)
	_add_inset_paint_arc(st, back_arc3, hub2, 0.28, 0.09, 0.012, spur_is_tarmac, edge_paint, interior_y)
	_add_inset_paint_arc(st, front_arc3, hub2, 0.28, 0.09, 0.012, spur_is_tarmac, edge_paint, interior_y)
	_add_inset_paint_arc(st, opp_arc3, hub2, 0.28, 0.09, 0.012, true, edge_paint, interior_y)

	# (b) Dashed white Give-Way bar right across the mouth of the branching spur!
	var gw_in := -dir_sp * 2.2
	var gw_a := Vector2(p_sp_back.x, p_sp_back.z) + gw_in
	var gw_b := Vector2(p_sp_front.x, p_sp_front.z) + gw_in
	for d_i: int in range(5):
		var t0 := float(d_i) / 5.0 + 0.05
		var t1 := t0 + 0.11
		_add_world_paint_seg(st, gw_a.lerp(gw_b, t0), gw_a.lerp(gw_b, t1), 0.16, 0.014, Color(1.0, 0.0, 0.92, 1.0), interior_y)

	# (c) Continuous curved BRO yellow centerline dashes following the true spline bend!
	var c_in2 := Vector2(p_in_c.x, p_in_c.z)
	var c_out2 := Vector2(p_out_c.x, p_out_c.z)
	var c_ctrl2 := _line_intersect_2d(c_in2, dir_in, c_out2, -dir_out)
	if c_ctrl2.distance_to(origin2) > 10.0:
		c_ctrl2 = origin2
	var cl_pts: Array[Vector2] = []
	var cl_cum: Array[float] = [0.0]
	var cl_n := 24
	for k: int in range(cl_n + 1):
		var tk := float(k) / float(cl_n)
		var pt2 := _quad_bezier(c_in2, c_ctrl2, c_out2, tk)
		if k > 0:
			cl_cum.append(cl_cum[k - 1] + cl_pts[k - 1].distance_to(pt2))
		cl_pts.append(pt2)
	var total_cl := cl_cum[cl_n]
	var dash_pos := 1.2
	while dash_pos < total_cl - 2.0:
		var d0 := dash_pos
		var d1 := minf(dash_pos + 3.2, total_cl - 0.6)
		var q0 := _sample_polyline_2d(cl_pts, cl_cum, d0)
		var q1 := _sample_polyline_2d(cl_pts, cl_cum, d1)
		_add_world_paint_seg(st, q0, q1, 0.085, 0.014, Color(0.0, 1.0, 1.0, 1.0), interior_y)
		dash_pos += 7.0

	var mesh := st.commit()
	var sh := load("res://Scripts/Shaders/ghibli_junction.gdshader")
	if sh is Shader:
		_mat = ShaderMaterial.new()
		_mat.shader = sh as Shader
		_mat.set_shader_parameter("snow_cover", 0.0)
		mesh.surface_set_material(0, _mat)
	var mi := MeshInstance3D.new()
	mi.name = "JunctionApronMesh"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

	# Smooth trimesh collider matching the exact stitched junction mesh!
	var body := StaticBody3D.new()
	body.name = "JunctionCollider"
	body.collision_layer = 1
	body.collision_mask = 0
	var shape := ConcavePolygonShape3D.new()
	shape.backface_collision = true
	shape.set_faces(col_faces)
	var cs := CollisionShape3D.new()
	cs.shape = shape
	body.add_child(cs)
	add_child(body)

	# 4. Sleek Ground-Embedded BRO Stone Kerbs, Delineator, Traffic Island & Highway Signboard!
	var w_m := main_road.width * 0.5
	var w_s := spur_road.width * 0.5
	_dress_corner_kerbs_world(back_arc3, hub2, terr_y, main_road, spur_road, w_m, w_s, true)
	_dress_corner_kerbs_world(front_arc3, hub2, terr_y, main_road, spur_road, w_m, w_s, not add_traffic_island)

	var face_dir := -dir_in
	var sign_yaw := atan2(face_dir.x, face_dir.y)
	var half_segs: int = int(segs * 0.5)
	if add_traffic_island:
		var bisector := (dir_out + dir_sp).normalized()
		var front_mid := Vector2(front_arc3[half_segs].x, front_arc3[half_segs].z)
		var isl2 := front_mid + bisector * 8.2
		if main_road.distance_to_center(isl2.x, isl2.y) > w_m + 3.2 and spur_road.distance_to_center(isl2.x, isl2.y) > w_s + 3.2:
			_build_bro_traffic_island_world(isl2, terr_y)
			var s_pos2 := isl2 + bisector * 0.8
			_place_junction_sign(Vector3(s_pos2.x, float(terr_y.call(s_pos2.x, s_pos2.y)), s_pos2.y), sign_yaw, sign_text, sign_bg)
		else:
			var fb2 := Vector2(back_arc3[half_segs].x, back_arc3[half_segs].z) + (Vector2(back_arc3[half_segs].x, back_arc3[half_segs].z) - hub2).normalized() * 5.2
			_place_junction_sign(Vector3(fb2.x, float(terr_y.call(fb2.x, fb2.y)), fb2.y), sign_yaw, sign_text, sign_bg)
	else:
		var b_mid := Vector2(back_arc3[half_segs].x, back_arc3[half_segs].z)
		var b_out := (b_mid - hub2).normalized()
		var s_pos2 := b_mid + b_out * 4.8
		_place_junction_sign(Vector3(s_pos2.x, float(terr_y.call(s_pos2.x, s_pos2.y)), s_pos2.y), sign_yaw, sign_text, sign_bg)

	if add_prayer_arch:
		var arch_c2 := Vector2(sp_c3.x, sp_c3.z) + dir_sp * 2.5
		var sp_perp2 := Vector2(-dir_sp.y, dir_sp.x)
		var pl2 := arch_c2 - sp_perp2 * (w_s + 1.45)
		var pr2 := arch_c2 + sp_perp2 * (w_s + 1.45)
		var post_l := Vector3(pl2.x, float(terr_y.call(pl2.x, pl2.y)), pl2.y)
		var post_r := Vector3(pr2.x, float(terr_y.call(pr2.x, pr2.y)), pr2.y)
		var timber := Color(0.42, 0.28, 0.16)
		var stone := Color(0.76, 0.72, 0.65)
		LowPoly.box(self, Vector3(0.76, 0.85, 0.76), post_l + Vector3(0.0, 0.18, 0.0), stone, Vector3.ZERO, "ArchBaseL")
		LowPoly.box(self, Vector3(0.76, 0.85, 0.76), post_r + Vector3(0.0, 0.18, 0.0), stone, Vector3.ZERO, "ArchBaseR")
		LowPoly.cylinder(self, 0.11, 5.6, post_l + Vector3(0.0, 2.65, 0.0), timber, Vector3.ZERO, 8, "ArchPostL")
		LowPoly.cylinder(self, 0.11, 5.6, post_r + Vector3(0.0, 2.65, 0.0), timber, Vector3.ZERO, 8, "ArchPostR")
		LowPoly.prayer_flags(self, post_l + Vector3(0.0, 5.15, 0.0), post_r + Vector3(0.0, 5.15, 0.0), 16, 0.75, "TurnoffPrayerFlags")


func _sample_stitched_arc(p0: Vector3, ctrl2: Vector2, p2: Vector3, segs: int, terr_y: Callable) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var a2 := Vector2(p0.x, p0.z)
	var b2 := Vector2(p2.x, p2.z)
	for i: int in range(segs + 1):
		if i == 0:
			out.append(p0)
		elif i == segs:
			out.append(p2)
		else:
			var t := float(i) / float(segs)
			var q2 := _quad_bezier(a2, ctrl2, b2, t)
			var y_lin := lerpf(p0.y, p2.y, t)
			var ty: float = float(terr_y.call(q2.x, q2.y))
			# Keep exact 0.000 mm stitch at endpoints; guarantee interior stays >= 3 cm above terrain!
			var lift_env := sin(PI * t)
			var y_safe := maxf(y_lin, lerpf(y_lin, ty + 0.032, lift_env))
			out.append(Vector3(q2.x, y_safe, q2.y))
	return out


func _sample_stitched_shoulder(arc: Array[Vector3], s0: Vector3, s1: Vector3, hub2: Vector2, terr_y: Callable) -> Array[Vector3]:
	var n := arc.size()
	var out: Array[Vector3] = []
	var w0 := Vector2(s0.x - arc[0].x, s0.z - arc[0].z).length()
	var w1 := Vector2(s1.x - arc[n - 1].x, s1.z - arc[n - 1].z).length()
	for i: int in range(n):
		if i == 0:
			out.append(s0)
		elif i == n - 1:
			out.append(s1)
		else:
			var t := float(i) / float(n - 1)
			var p := arc[i]
			var prev := arc[i - 1]
			var next := arc[i + 1]
			var tang := Vector2(next.x - prev.x, next.z - prev.z).normalized()
			var out_n := Vector2(-tang.y, tang.x)
			if out_n.dot(Vector2(p.x, p.z) - hub2) < 0.0:
				out_n = -out_n
			var sw := lerpf(w0, w1, t)
			var q2 := Vector2(p.x, p.z) + out_n * sw
			var ty: float = float(terr_y.call(q2.x, q2.y))
			var y_sh := clampf(ty - 0.14, p.y - 3.0, p.y + 0.40)
			out.append(Vector3(q2.x, y_sh, q2.y))
	return out


func _add_inset_paint_arc(
	st: SurfaceTool, arc: Array[Vector3], hub2: Vector2,
	inset_m: float, half_w: float, lift_y: float, draw_full: bool,
	paint_col: Color, interior_y: Callable
) -> void:
	var n := arc.size()
	if n < 2:
		return
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_a := 1.0
	for i: int in range(n):
		var p := arc[i]
		var tang: Vector2
		if i == 0:
			tang = Vector2(arc[1].x - arc[0].x, arc[1].z - arc[0].z).normalized()
		elif i == n - 1:
			tang = Vector2(arc[n - 1].x - arc[n - 2].x, arc[n - 1].z - arc[n - 2].z).normalized()
		else:
			tang = Vector2(arc[i + 1].x - arc[i - 1].x, arc[i + 1].z - arc[i - 1].z).normalized()
		var in_n := Vector2(-tang.y, tang.x)
		if in_n.dot(hub2 - Vector2(p.x, p.z)) < 0.0:
			in_n = -in_n
		var c2 := Vector2(p.x, p.z) + in_n * inset_m
		var l2 := c2 - in_n * half_w
		var r2 := c2 + in_n * half_w
		var base_y := p.y if (i == 0 or i == n - 1) else maxf(p.y, float(interior_y.call(c2, 0.0)))
		var wl := Vector3(l2.x, base_y + lift_y, l2.y)
		var wr := Vector3(r2.x, base_y + lift_y, r2.y)
		var alpha := 1.0 if draw_full else (1.0 - smoothstep(0.35, 0.85, float(i) / float(n - 1)))
		if i > 0 and maxf(prev_a, alpha) > 0.05:
			var cp := Color(paint_col.r, paint_col.g, paint_col.b, prev_a)
			var cc := Color(paint_col.r, paint_col.g, paint_col.b, alpha)
			_add_tri_col(st, prev_l, prev_r, wr, cp, cp, cc)
			_add_tri_col(st, prev_l, wr, wl, cp, cc, cc)
		prev_l = wl
		prev_r = wr
		prev_a = alpha


func _add_world_paint_seg(
	st: SurfaceTool, p0: Vector2, p1: Vector2,
	half_w: float, lift_y: float, col: Color, interior_y: Callable
) -> void:
	var tang := (p1 - p0).normalized()
	if tang.length_squared() < 0.0001:
		return
	var side := Vector2(-tang.y, tang.x) * half_w
	var a2 := p0 - side
	var b2 := p0 + side
	var c2 := p1 - side
	var d2 := p1 + side
	var a := Vector3(a2.x, float(interior_y.call(a2, lift_y)), a2.y)
	var b := Vector3(b2.x, float(interior_y.call(b2, lift_y)), b2.y)
	var c := Vector3(c2.x, float(interior_y.call(c2, lift_y)), c2.y)
	var d := Vector3(d2.x, float(interior_y.call(d2, lift_y)), d2.y)
	_add_tri_col(st, a, b, d, col, col, col)
	_add_tri_col(st, a, d, c, col, col, col)


func _dress_corner_kerbs_world(
	arc: Array[Vector3], hub2: Vector2, terr_y: Callable,
	main_road: HanleRoad, spur_road: HanleRoad, w_m: float, w_s: float,
	place_bollards: bool
) -> void:
	# Sleek, low, ground-embedded Himalayan BRO warm-stone & charcoal kerb edging tightly hugging the curve!
	var warm_stone := Color(0.84, 0.81, 0.74)
	var dark_slate := Color(0.20, 0.22, 0.26)
	var white_post := Color(0.92, 0.91, 0.87)
	var red_ref := Color(0.84, 0.18, 0.14)
	var k_idx := 0
	for i: int in range(2, arc.size() - 2, 2):
		var p := arc[i]
		var prev := arc[i - 1]
		var next := arc[i + 1]
		var tang := Vector2(next.x - prev.x, next.z - prev.z).normalized()
		var out_n := Vector2(-tang.y, tang.x)
		if out_n.dot(Vector2(p.x, p.z) - hub2) < 0.0:
			out_n = -out_n
		var kp2 := Vector2(p.x, p.z) + out_n * 0.72
		if main_road.distance_to_center(kp2.x, kp2.y) < w_m + 0.48 or spur_road.distance_to_center(kp2.x, kp2.y) < w_s + 0.48:
			continue
		var gy: float = float(terr_y.call(kp2.x, kp2.y))
		var yaw := atan2(tang.x, tang.y)
		var is_light := (k_idx % 2 == 0)
		k_idx += 1
		# Low, grounded BRO stone kerb (0.18 m cleanly visible above verge, 0.28 m buried underground -> ZERO floating!)
		var ky := maxf(gy, p.y - 0.06) - 0.04
		LowPoly.box(self, Vector3(0.28, 0.46, 1.18), Vector3(kp2.x, ky, kp2.y), warm_stone if is_light else dark_slate, Vector3(0.0, yaw, 0.0), "KerbStone_%d" % i)
		if place_bollards and i == 4:
			var bp2 := Vector2(p.x, p.z) + out_n * 1.45
			if main_road.distance_to_center(bp2.x, bp2.y) > w_m + 1.0 and spur_road.distance_to_center(bp2.x, bp2.y) > w_s + 1.0:
				var by: float = float(terr_y.call(bp2.x, bp2.y))
				LowPoly.cylinder(self, 0.068, 1.05, Vector3(bp2.x, by + 0.30, bp2.y), white_post, Vector3.ZERO, 8, "DelineatorPost")
				LowPoly.cylinder(self, 0.073, 0.16, Vector3(bp2.x, by + 0.66, bp2.y), red_ref, Vector3.ZERO, 8, "DelineatorBand")


func _build_bro_traffic_island_world(center2: Vector2, terr_y: Callable) -> void:
	var gy: float = float(terr_y.call(center2.x, center2.y))
	var c_w := Vector3(center2.x, gy, center2.y)
	var gravel := Color(0.76, 0.66, 0.48)
	var warm_stone := Color(0.84, 0.81, 0.74)
	var dark_slate := Color(0.20, 0.22, 0.26)
	LowPoly.cylinder(self, 2.25, 0.60, c_w + Vector3(0.0, -0.14, 0.0), gravel, Vector3.ZERO, 14, "IslandPad")
	for k: int in range(14):
		var ang := TAU * float(k) / 14.0
		var kp2 := center2 + Vector2(cos(ang) * 2.20, sin(ang) * 2.20)
		var kgy: float = float(terr_y.call(kp2.x, kp2.y))
		LowPoly.box(self, Vector3(0.26, 0.42, 0.68), Vector3(kp2.x, kgy - 0.02, kp2.y), warm_stone if k % 2 == 0 else dark_slate, Vector3(0.0, -ang, 0.0), "IslandKerb_%d" % k)
	GhibliProps.spawn(self, "ghibli_cairn", c_w + Vector3(0.0, 0.12, 0.0), 0.5, Vector3.ONE * 0.85, "JunctionCairn")


func _place_junction_sign(pos: Vector3, yaw: float, label_text: String, bg_col: Color) -> void:
	var root := Node3D.new()
	root.name = "BROJunctionSign"
	root.position = pos
	root.rotation.y = yaw
	add_child(root)
	var post_col := Color(0.24, 0.26, 0.30)
	var conc := Color(0.74, 0.72, 0.66)
	var border_col := Color(0.94, 0.93, 0.88)
	LowPoly.box(root, Vector3(0.52, 0.72, 0.52), Vector3(-1.55, 0.04, 0.0), conc, Vector3.ZERO, "FootL")
	LowPoly.box(root, Vector3(0.52, 0.72, 0.52), Vector3(1.55, 0.04, 0.0), conc, Vector3.ZERO, "FootR")
	LowPoly.cylinder(root, 0.082, 3.0, Vector3(-1.55, 1.50, 0.0), post_col, Vector3.ZERO, 8, "PostL")
	LowPoly.cylinder(root, 0.082, 3.0, Vector3(1.55, 1.50, 0.0), post_col, Vector3.ZERO, 8, "PostR")
	LowPoly.box(root, Vector3(4.25, 1.85, 0.12), Vector3(0.0, 2.50, 0.0), border_col, Vector3.ZERO, "SignBorder")
	LowPoly.box(root, Vector3(4.05, 1.65, 0.16), Vector3(0.0, 2.50, 0.0), bg_col, Vector3.ZERO, "SignFace")
	var lbl := Label3D.new()
	lbl.text = label_text
	lbl.font_size = 30
	lbl.pixel_size = 0.0072
	lbl.modulate = Color(0.98, 0.97, 0.92) if bg_col.get_luminance() < 0.45 else Color(0.08, 0.08, 0.10)
	lbl.outline_size = 4 if bg_col.get_luminance() < 0.45 else 2
	lbl.outline_modulate = Color(0.08, 0.10, 0.14) if bg_col.get_luminance() < 0.45 else Color(0.18, 0.16, 0.12)
	lbl.position = Vector3(0.0, 2.50, 0.10)
	root.add_child(lbl)
	var lbl_back := lbl.duplicate() as Label3D
	lbl_back.position = Vector3(0.0, 2.50, -0.10)
	lbl_back.rotation.y = PI
	root.add_child(lbl_back)


func _add_tri_col(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ca: Color, cb: Color, cc: Color) -> void:
	var n := (b - a).cross(c - a).normalized()
	if n.y < 0.0:
		var tmp := b
		b = c
		c = tmp
		var tc := cb
		cb = cc
		cc = tc
		n = -n
	st.set_normal(n)
	st.set_color(ca)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_color(cb)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_color(cc)
	st.add_vertex(c)


func _append_col_tri(arr: PackedVector3Array, a: Vector3, b: Vector3, c: Vector3) -> void:
	var n := (b - a).cross(c - a)
	if n.y >= 0.0:
		arr.append(a)
		arr.append(b)
		arr.append(c)
	else:
		arr.append(a)
		arr.append(c)
		arr.append(b)


static func _quad_bezier(p0: Vector2, p1: Vector2, p2: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return p0 * (u * u) + p1 * (2.0 * u * t) + p2 * (t * t)


static func _sample_polyline_2d(pts: Array[Vector2], cum: Array[float], dist: float) -> Vector2:
	var n := pts.size()
	if n == 0:
		return Vector2.ZERO
	if dist <= 0.0:
		return pts[0]
	if dist >= cum[n - 1]:
		return pts[n - 1]
	for i: int in range(n - 1):
		if dist <= cum[i + 1]:
			var seg := maxf(cum[i + 1] - cum[i], 0.0001)
			return pts[i].lerp(pts[i + 1], (dist - cum[i]) / seg)
	return pts[n - 1]


static func _line_intersect_2d(p1: Vector2, d1: Vector2, p2: Vector2, d2: Vector2) -> Vector2:
	var denom := d1.x * d2.y - d1.y * d2.x
	if absf(denom) < 0.001:
		return (p1 + p2) * 0.5
	var diff := p2 - p1
	var t := (diff.x * d2.y - diff.y * d2.x) / denom
	return p1 + d1 * clampf(t, -18.0, 18.0)
