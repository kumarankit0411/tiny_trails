class_name DistantHimalayas
extends Node3D

## Colossal 12 km layered Himalayan mountain panorama ring surrounding any
## playable WorldRegion. Renders bold Studio Ghibli-style sculpted alpine ridges
## with 3-tone painted cerulean & cobalt cel-shading and luminous snow peaks.

var _shader_mat: ShaderMaterial


func build(
	inner_radius: float = 1350.0,
	outer_radius: float = 7200.0,
	base_y: float = -45.0,
	peak_scale: float = 1.0,
	rock_color: Color = Color(0.84, 0.72, 0.56),
	snow_color: Color = Color(0.98, 0.98, 0.96),
	ridge_seed: int = 5107
) -> void:
	for child in get_children():
		child.queue_free()

	var n_main := FastNoiseLite.new()
	n_main.seed = ridge_seed
	n_main.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n_main.frequency = 0.00038
	n_main.fractal_octaves = 4
	n_main.fractal_gain = 0.50

	var n_ridge := FastNoiseLite.new()
	n_ridge.seed = ridge_seed + 41
	n_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n_ridge.frequency = 0.00082
	n_ridge.fractal_octaves = 3
	n_ridge.fractal_gain = 0.48

	var n_spire := FastNoiseLite.new()
	n_spire.seed = ridge_seed + 109
	n_spire.noise_type = FastNoiseLite.TYPE_SIMPLEX
	n_spire.frequency = 0.00145
	n_spire.fractal_octaves = 2

	var segs_ang := 180
	var segs_rad := 18

	var verts: Array[Vector3] = []
	var uvs: Array[Vector2] = []
	verts.resize((segs_rad + 1) * (segs_ang + 1))
	uvs.resize((segs_rad + 1) * (segs_ang + 1))

	for ir in segs_rad + 1:
		var t_rad := float(ir) / float(segs_rad)
		# Non-linear spacing gives crisp inner foothills and sweeping distant 6,000 m walls.
		var rad := lerpf(inner_radius, outer_radius, pow(t_rad, 1.32))
		var near_belt := sin(clampf(t_rad * 2.1, 0.0, 1.0) * PI)
		var mid_belt := sin(clampf((t_rad - 0.16) * 1.45, 0.0, 1.0) * PI)
		var far_belt := smoothstep(0.32, 0.78, t_rad) * smoothstep(1.0, 0.84, t_rad)

		for ia in segs_ang + 1:
			var ang := TAU * float(ia % segs_ang) / float(segs_ang)
			var x := cos(ang) * rad
			var z := sin(ang) * rad

			var broad := n_main.get_noise_2d(x, z) * 0.5 + 0.5
			var sharp := 1.0 - absf(n_ridge.get_noise_2d(x * 1.05, z * 1.05))
			sharp = pow(clampf(sharp, 0.0, 1.0), 1.38)
			var spire := 1.0 - absf(n_spire.get_noise_2d(x * 0.85, z * 0.85))
			spire = pow(clampf(spire, 0.0, 1.0), 1.55)

			# Iconic Ghibli sweeping alpine mountain pyramids arranged in 3 distinct ranges!
			var h := base_y
			if ir == 0:
				h = base_y - 45.0
			elif ir == segs_rad:
				h = base_y - 75.0
			else:
				var hero_wave := 0.80 + 0.20 * sin(ang * 5.0 + 0.8) + 0.12 * cos(ang * 8.0 - 1.2)
				var h_near := (140.0 + broad * 210.0 + sharp * 165.0) * near_belt * 0.54
				var h_mid := (230.0 + broad * 410.0 + sharp * 380.0 + spire * 120.0) * mid_belt * 0.72
				var h_far := (340.0 + broad * 540.0 + sharp * 520.0 + spire * 175.0) * far_belt
				h = base_y + maxf(maxf(h_near, h_mid), h_far) * peak_scale * hero_wave

			var idx := ir * (segs_ang + 1) + ia
			verts[idx] = Vector3(x, h, z)

			# Encode UV.x = radial atmospheric depth (0 near -> 1 far), UV.y = crisp upper-summit snow mask.
			# Keep lower/mid 72% of peaks exposed so the 3-tone painted cerulean & cobalt rock faces shine!
			var snow_line := (680.0 + n_ridge.get_noise_2d(x * 0.65, z * 0.65) * 130.0) * peak_scale
			var snow_w := clampf(smoothstep(snow_line - 60.0, snow_line + 145.0, h) + spire * 0.24 * smoothstep(snow_line - 150.0, snow_line + 30.0, h), 0.0, 1.0)
			uvs[idx] = Vector2(t_rad, snow_w)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ir in segs_rad:
		for ia in segs_ang:
			var i00 := ir * (segs_ang + 1) + ia
			var i10 := (ir + 1) * (segs_ang + 1) + ia
			var i01 := ir * (segs_ang + 1) + (ia + 1)
			var i11 := (ir + 1) * (segs_ang + 1) + (ia + 1)
			_add_tri(st, verts[i00], verts[i10], verts[i01], uvs[i00], uvs[i10], uvs[i01])
			_add_tri(st, verts[i10], verts[i11], verts[i01], uvs[i10], uvs[i11], uvs[i01])

	st.generate_normals()
	var mesh := st.commit()

	var shader_res := load("res://Scripts/Shaders/distant_himalayas.gdshader")
	if shader_res is Shader:
		_shader_mat = ShaderMaterial.new()
		_shader_mat.shader = shader_res as Shader
		_shader_mat.set_shader_parameter("near_lit_color", rock_color)
		_shader_mat.set_shader_parameter("snow_lit_color", snow_color)
		_shader_mat.set_shader_parameter("valley_mist_height", base_y + 90.0 * peak_scale)
		mesh.surface_set_material(0, _shader_mat)
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = rock_color
		mat.roughness = 0.98
		mesh.surface_set_material(0, mat)

	var mi := MeshInstance3D.new()
	mi.name = "DistantHimalayasMesh"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func set_atmosphere_palette(
	near_lit: Color, near_shadow: Color,
	far_lit: Color, far_mid: Color, far_shadow: Color,
	snow_lit: Color, snow_shadow: Color,
	valley_mist: Color, sun_dir: Vector3
) -> void:
	if _shader_mat == null:
		return
	_shader_mat.set_shader_parameter("near_lit_color", near_lit)
	_shader_mat.set_shader_parameter("near_shadow_color", near_shadow)
	_shader_mat.set_shader_parameter("far_lit_color", far_lit)
	_shader_mat.set_shader_parameter("far_mid_color", far_mid)
	_shader_mat.set_shader_parameter("far_shadow_color", far_shadow)
	_shader_mat.set_shader_parameter("snow_lit_color", snow_lit)
	_shader_mat.set_shader_parameter("snow_shadow_color", snow_shadow)
	_shader_mat.set_shader_parameter("valley_mist_color", valley_mist)
	_shader_mat.set_shader_parameter("sun_direction", sun_dir)


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_uv(uc)
	st.add_vertex(c)
