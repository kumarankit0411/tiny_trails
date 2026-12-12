class_name SkyClouds
extends Node3D

## Spawns and drifts billowing Studio Ghibli-style multi-puff cumulus clouds high
## over a region, shaded with warm cream sunlit tops and cool powder-blue bellies.

var bounds_half: float = 540.0
var wind_velocity: Vector3 = Vector3(1.8, 0.0, 0.65)
var _clouds: Array[Node3D] = []
var _cloud_shader_mat: ShaderMaterial
var _cloud_fallback_mat: StandardMaterial3D


func build(count: int = 24, min_y: float = 112.0, max_y: float = 178.0, seed_val: int = 3107) -> void:
	for child in get_children():
		child.queue_free()
	_clouds.clear()

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val
	var puff_mesh := LowPoly.rounded_boulder_mesh(2)

	var mat: Material
	var sh := load("res://Scripts/Shaders/ghibli_cloud.gdshader")
	if sh is Shader:
		_cloud_shader_mat = ShaderMaterial.new()
		_cloud_shader_mat.shader = sh as Shader
		mat = _cloud_shader_mat
	else:
		_cloud_fallback_mat = StandardMaterial3D.new()
		_cloud_fallback_mat.albedo_color = Color(0.99, 0.98, 0.95)
		_cloud_fallback_mat.roughness = 0.96
		_cloud_fallback_mat.metallic = 0.0
		_cloud_fallback_mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED
		mat = _cloud_fallback_mat

	for i in count:
		var cluster := Node3D.new()
		cluster.name = "Cloud_%d" % i
		cluster.position = Vector3(
			rng.randf_range(-bounds_half, bounds_half),
			rng.randf_range(min_y, max_y),
			rng.randf_range(-bounds_half, bounds_half)
		)
		cluster.rotation.y = rng.randf() * TAU

		# Build iconic Ghibli cauliflower cumulus silhouettes:
		# broad flat-ish base puffs + 1-2 towering domed center crowns!
		var puffs := rng.randi_range(5, 8)
		var base_scale := rng.randf_range(12.5, 24.0)
		for p in puffs:
			var mi := MeshInstance3D.new()
			mi.mesh = puff_mesh
			mi.material_override = mat
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var spread := float(p) / float(puffs)
			var angle := spread * TAU + rng.randf_range(-0.35, 0.35)
			var is_crown := (p == 0 or p == 1)
			var dist := rng.randf_range(0.0, base_scale * 0.28) if is_crown else base_scale * rng.randf_range(0.58, 1.15)
			var s := base_scale * (rng.randf_range(0.88, 1.15) if is_crown else rng.randf_range(0.50, 0.80))
			var py := rng.randf_range(2.8, 7.5) if is_crown else rng.randf_range(-1.6, 2.2)
			mi.position = Vector3(cos(angle) * dist, py, sin(angle) * dist * 0.72)
			var sy := s * (rng.randf_range(0.68, 0.96) if is_crown else rng.randf_range(0.40, 0.62))
			mi.scale = Vector3(s * rng.randf_range(1.05, 1.42), sy, s * rng.randf_range(0.86, 1.18))
			cluster.add_child(mi)

		add_child(cluster)
		_clouds.append(cluster)


func set_tint(color: Color) -> void:
	if _cloud_shader_mat != null:
		_cloud_shader_mat.set_shader_parameter("lit_color", color)
	elif _cloud_fallback_mat != null:
		_cloud_fallback_mat.albedo_color = color


func set_palette(lit: Color, mid: Color, shadow: Color, rim: Color, sun_dir: Vector3) -> void:
	if _cloud_shader_mat != null:
		_cloud_shader_mat.set_shader_parameter("lit_color", lit)
		_cloud_shader_mat.set_shader_parameter("mid_color", mid)
		_cloud_shader_mat.set_shader_parameter("shadow_color", shadow)
		_cloud_shader_mat.set_shader_parameter("rim_color", rim)
		_cloud_shader_mat.set_shader_parameter("sun_direction", sun_dir)
	elif _cloud_fallback_mat != null:
		_cloud_fallback_mat.albedo_color = lit


func _process(delta: float) -> void:
	for c in _clouds:
		c.position += wind_velocity * delta
		if c.position.x > bounds_half:
			c.position.x -= bounds_half * 2.0
		elif c.position.x < -bounds_half:
			c.position.x += bounds_half * 2.0
		if c.position.z > bounds_half:
			c.position.z -= bounds_half * 2.0
		elif c.position.z < -bounds_half:
			c.position.z += bounds_half * 2.0
