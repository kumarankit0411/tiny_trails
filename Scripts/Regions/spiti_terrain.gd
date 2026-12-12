class_name SpitiTerrain
extends Node3D

## Grand-scale Spiti Valley canyon & high-pass terrain (1.4 km × 2.2 km).
## Real-life Kaza → Key Monastery → Chicham Bridge → Kibber Snow Pass route:
## - Kaza Town terrace in the South (z = +580..+920)
## - Strictly monotonic downhill turquoise Spiti River in deep gorge on the LEFT (West)
## - Carved narrow hillside shelf road climbing north with zero road Z-flickering
## - Key Monastery crowning a dramatic conical crag on the RIGHT (East)
## - Deep 56 m sheer Chicham Gorge with flush 86 m bridge approaches (z = -560)
## - Snowy Kibber High Pass north of Chicham Bridge (z < -610)

const WORLD_W: float = 1400.0
const WORLD_D: float = 2200.0
const RES_X: int = 176
const RES_Z: int = 276
const COL_STEP: float = 4.0

const BRIDGE_X: float = 34.0
const BRIDGE_Z_CENTER: float = -560.0
const BRIDGE_Z_SOUTH: float = -517.0
const BRIDGE_Z_NORTH: float = -603.0
const BRIDGE_DECK_Y: float = 48.0
const BRIDGE_HALF_W: float = 3.55

const KEY_MONASTERY_XZ := Vector2(128.0, -165.0)
const FORD_STREAM_Z: float = 265.0

@export var terrain_seed: int = 7319

var _noise: FastNoiseLite
var _detail: FastNoiseLite
var _ridge: FastNoiseLite
var _cell_x: float = 1.0
var _cell_z: float = 1.0
var _mesh_instance: MeshInstance3D
var _heights: PackedFloat32Array = PackedFloat32Array()
var _smooth_normals: PackedVector3Array = PackedVector3Array()


func _ready() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = terrain_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.0022
	_noise.fractal_octaves = 5
	_noise.fractal_gain = 0.50

	_detail = FastNoiseLite.new()
	_detail.seed = terrain_seed + 23
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_detail.frequency = 0.011
	_detail.fractal_octaves = 3

	_ridge = FastNoiseLite.new()
	_ridge.seed = terrain_seed + 89
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ridge.frequency = 0.0038
	_ridge.fractal_octaves = 3

	_cell_x = WORLD_W / float(RES_X - 1)
	_cell_z = WORLD_D / float(RES_Z - 1)
	_build()


# ---------------------------------------------------------------------------
# Strictly downhill river, carved shelf road & spatial queries
# ---------------------------------------------------------------------------

## Wide braided turquoise Spiti River running strictly downhill in the deep gorge on the LEFT (West).
func river_center(z: float) -> float:
	return -118.0 + sin(z * 0.0032) * 38.0 + cos(z * 0.0074) * 14.0


## Monotonic downhill water elevation from North (-1100 -> +10 m) to South (+1100 -> -24 m).
## Never climbs uphill anywhere on the map!
func river_surface_y(z: float) -> float:
	return -7.0 - z * 0.0155


## Main Kaza -> Key -> Chicham -> Kibber mountain road centerline X as a function of Z.
func main_road_x(z: float) -> float:
	if z >= 580.0:
		# Kaza town avenue sweeping gently east toward the fuel station at z = 635.
		var t := clampf((z - 580.0) / 300.0, 0.0, 1.0)
		return lerpf(32.0, 18.0, t)
	if z >= -517.0:
		# Winding mountain shelf hugging the right slope above the deep left river gorge.
		var t := clampf((580.0 - z) / 1097.0, 0.0, 1.0)
		var base_x := lerpf(32.0, BRIDGE_X, t)
		var curve := sin(t * PI) * (sin(z * 0.0058) * 22.0 + 14.0)
		return base_x + curve
	if z >= -603.0:
		return BRIDGE_X
	# Snowy Kibber pass sweeping gently west-north after Chicham Bridge.
	var tn := clampf((-603.0 - z) / 360.0, 0.0, 1.0)
	return BRIDGE_X - pow(tn, 1.35) * 95.0


## Target smooth elevation along the Kaza -> Chicham -> Kibber shelf road.
func main_road_y(z: float) -> float:
	if z >= 600.0:
		# Gentle flat Kaza town terrace (slightly above the Spiti river flats).
		return -10.5 + (600.0 - z) * 0.006
	if z >= -517.0:
		# Steady scenic Himalayan climb from Kaza (-10.5 m) to Chicham Bridge (+48.0 m).
		var t := clampf((600.0 - z) / 1117.0, 0.0, 1.0)
		var ease_t := t * t * (3.0 - 2.0 * t)
		var h := lerpf(-10.5, BRIDGE_DECK_Y, ease_t)
		# Gentle shallow dip at the glacial meltwater crossing (z = +265) so stream flows cleanly over the road!
		var dip := -1.15 * exp(-pow((z - FORD_STREAM_Z) / 18.0, 2.0))
		return h + dip
	if z >= -603.0:
		return BRIDGE_DECK_Y
	# Steady climb beyond Chicham Bridge onto the snowy Kibber high pass.
	var tn := clampf((-603.0 - z) / 360.0, 0.0, 1.0)
	return BRIDGE_DECK_Y + smoothstep(0.0, 1.0, tn) * 24.0


func is_on_bridge_deck(x: float, z: float) -> bool:
	return absf(x - BRIDGE_X) <= BRIDGE_HALF_W and z >= (BRIDGE_Z_NORTH - 1.5) and z <= (BRIDGE_Z_SOUTH + 1.5)


func height_at(x: float, z: float) -> float:
	var rx := river_center(z)
	var r_y := river_surface_y(z)
	var river_d := absf(x - rx)

	# 1. Macro Himalayan valley cross-section:
	# Deep dramatic river gorge close on the left (-X), towering mountain walls on BOTH far sides!
	var west_wall_d := maxf(0.0, (rx - 44.0) - x)
	var east_wall_d := maxf(0.0, x - (main_road_x(z) + 52.0))
	var west_rise := pow(west_wall_d / 270.0, 1.38) * 195.0
	var east_rise := pow(east_wall_d / 250.0, 1.32) * 205.0

	# Natural stratified mountain roughness.
	var broad := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	var ridge := 1.0 - absf(_ridge.get_noise_2d(x * 1.1, z * 1.1))
	ridge = pow(clampf(ridge, 0.0, 1.0), 1.45)
	var detail := _detail.get_noise_2d(x * 0.6, z * 0.6) * 2.2

	var wall_factor := smoothstep(38.0, 210.0, maxf(west_wall_d, east_wall_d))
	var crags := wall_factor * (broad * 52.0 + ridge * 68.0)

	# Steep gorge wall dropping quickly just left of the road straight down to the turquoise Spiti River!
	var road_x := main_road_x(z)
	var road_y := main_road_y(z)
	var t_shelf := clampf((x - (rx + 28.0)) / maxf((road_x - 10.0 - (rx + 28.0)), 32.0), 0.0, 1.0)
	var steep_gorge := pow(t_shelf, 2.15)
	var base_h := lerpf(r_y - 2.4, road_y, steep_gorge)

	# Keep the deep river channel carved strictly below river_surface_y(z) ALL the way north to south!
	var river_bed_w := smoothstep(46.0, 18.0, river_d)
	var bed_h := r_y - 2.6 - 1.2 * exp(-pow(river_d / 22.0, 2.0))
	var h := lerpf(base_h + west_rise + east_rise + crags + detail, bed_h, river_bed_w)

	# 2. Broad, cozy flat Kaza town terrace in the south (z = +590..+920, x = -45..+145).
	var kaza_mask := smoothstep(540.0, 620.0, z) * smoothstep(970.0, 880.0, z) * smoothstep(-85.0, -25.0, x) * smoothstep(185.0, 115.0, x)
	var kaza_y := -10.5 + _noise.get_noise_2d(x * 0.5, z * 0.5) * 1.1
	h = lerpf(h, kaza_y, kaza_mask * 0.94)

	# 3. Iconic conical rocky crag for Key Monastery perched dramatically on the RIGHT (East: 128, -165)!
	var key_d := Vector2(x - KEY_MONASTERY_XZ.x, z - KEY_MONASTERY_XZ.y).length()
	var key_skirt := maxf(0.0, key_d - 16.0)
	var key_peak_y := 86.0
	var key_cone := exp(-pow(key_skirt / 54.0, 1.75))
	h = maxf(h, lerpf(h, key_peak_y, key_cone))
	var key_pad := smoothstep(24.0, 12.0, key_d)
	h = lerpf(h, key_peak_y, key_pad)

	# 4. Carve the dramatic 56 m sheer Chicham Gorge slicing east-west under Chicham Bridge (z = -560)!
	var gorge_x_mask := smoothstep(-160.0, -40.0, x) * smoothstep(260.0, 130.0, x)
	var gorge_z_dist := absf(z - BRIDGE_Z_CENTER)
	var gorge_cut := exp(-pow(gorge_z_dist / 29.0, 2.5)) * gorge_x_mask
	var gorge_floor := river_surface_y(z) - 2.0 + _detail.get_noise_2d(x * 0.5, z * 0.5) * 1.6
	h = lerpf(h, gorge_floor, gorge_cut)

	# 5. Carve the smooth flat shelf roadbed right into the terrain along the main route
	# (excludes the open gorge gap under Chicham Bridge!) so roads NEVER Z-fight or flicker!
	if z >= -940.0 and z <= 900.0:
		var not_in_gorge := 1.0 - smoothstep(46.0, 34.0, absf(z - BRIDGE_Z_CENTER))
		var rd := absf(x - road_x)
		var road_flat := smoothstep(14.0, 5.2, rd) * not_in_gorge
		h = lerpf(h, road_y, road_flat)

	# 6. Dead-flush South & North Chicham Bridge abutment aprons at exact BRIDGE_DECK_Y (48.0 m).
	var south_pad := smoothstep(1.35, 0.45, Vector2((x - BRIDGE_X) / 16.0, (z - (BRIDGE_Z_SOUTH + 7.0)) / 12.0).length())
	var north_pad := smoothstep(1.35, 0.45, Vector2((x - BRIDGE_X) / 16.0, (z - (BRIDGE_Z_NORTH - 7.0)) / 12.0).length())
	h = lerpf(h, BRIDGE_DECK_Y, clampf(maxf(south_pad, north_pad), 0.0, 1.0))

	# 7. Flat scenic Key Monastery Overlook camp terrace right off the road at (96, -110).
	var overlook_d := Vector2(x - 96.0, z + 110.0).length()
	var overlook_blend := smoothstep(26.0, 12.0, overlook_d)
	h = lerpf(h, main_road_y(-110.0) + 2.8, overlook_blend)

	return h


func mesh_height_at(x: float, z: float) -> float:
	var half_w := WORLD_W * 0.5
	var half_d := WORLD_D * 0.5
	var fx := (x + half_w) / _cell_x
	var fz := (z + half_d) / _cell_z
	var ix := clampi(floori(fx), 0, RES_X - 2)
	var iz := clampi(floori(fz), 0, RES_Z - 2)
	var tx := clampf(fx - float(ix), 0.0, 1.0)
	var tz := clampf(fz - float(iz), 0.0, 1.0)
	if _heights.size() == RES_X * RES_Z:
		var h00: float = _heights[iz * RES_X + ix]
		var h10: float = _heights[iz * RES_X + ix + 1]
		var h01: float = _heights[(iz + 1) * RES_X + ix]
		var h11: float = _heights[(iz + 1) * RES_X + ix + 1]
		if tx + tz <= 1.0:
			return h00 + (h10 - h00) * tx + (h01 - h00) * tz
		return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)
	return height_at(x, z)


func normal_at(x: float, z: float) -> Vector3:
	var e := 2.2
	var h_l := height_at(x - e, z)
	var h_r := height_at(x + e, z)
	var h_d := height_at(x, z - e)
	var h_u := height_at(x, z + e)
	return Vector3(h_l - h_r, 2.0 * e, h_d - h_u).normalized()


func is_water(x: float, z: float) -> bool:
	return ford_amount(x, z) > 0.35


## Returns water depth (0..1) for BOTH the wide turquoise Spiti River in the gorge
## AND the splashy glacial meltwater stream crossing the road at z = +265!
func ford_amount(x: float, z: float) -> float:
	var main_d := absf(x - river_center(z))
	var main_ford := smoothstep(26.0, 9.0, main_d) if main_d < 26.0 else 0.0
	var stream_d := absf(z - FORD_STREAM_Z)
	var stream_x_ok := x > (river_center(FORD_STREAM_Z) - 10.0) and x < (main_road_x(FORD_STREAM_Z) + 42.0)
	var stream_ford := (smoothstep(9.0, 2.6, stream_d) * 0.72) if (stream_x_ok and stream_d < 9.0) else 0.0
	return maxf(main_ford, stream_ford)


## Natural alpine snow blankets the Kibber High Pass north of Chicham Bridge (z < -612)
## and surrounding high mountain walls, combining smoothly with Snow Mode (`N`).
func snow_amount(x: float, z: float, snow_cover: float = 0.0) -> float:
	var h := mesh_height_at(x, z)
	var high_peaks := smoothstep(92.0, 125.0, h)
	var kibber_snow := smoothstep(-612.0, -660.0, z) * smoothstep(44.0, 54.0, h) * 0.88
	var natural := maxf(high_peaks, kibber_snow)
	var drift := clampf(_detail.get_noise_2d(x * 0.6, z * 0.6) * 0.16, -0.08, 0.08)
	return clampf(maxf(natural, snow_cover + drift * snow_cover), 0.0, 1.0)


func sample_surface(x: float, z: float, on_track: bool = false, snow_cover: float = 0.0) -> SurfaceSample:
	if is_on_bridge_deck(x, z):
		return SurfaceSample.road()
	var ford := ford_amount(x, z)
	if ford > 0.05:
		return SurfaceSample.water(ford)
	var snow := snow_amount(x, z, snow_cover)
	if snow > 0.15:
		if on_track or snow < 0.55:
			return SurfaceSample.packed_snow(snow)
		return SurfaceSample.deep_snow(snow)
	if on_track:
		return SurfaceSample.road()
	var river_d := absf(x - river_center(z))
	if river_d < 36.0 or mesh_height_at(x, z) > 15.0:
		return SurfaceSample.gravel()
	return SurfaceSample.dirt()


func set_snow_cover(amount: float) -> void:
	if _mesh_instance == null or _mesh_instance.mesh == null:
		return
	var mat := _mesh_instance.mesh.surface_get_material(0)
	if mat is ShaderMaterial:
		(mat as ShaderMaterial).set_shader_parameter("snow_cover", clampf(amount, 0.0, 1.0))


# ---------------------------------------------------------------------------
# Mesh & scaled HeightMapShape3D collider generation
# ---------------------------------------------------------------------------

func _build() -> void:
	_smooth_normals.resize(RES_X * RES_Z)
	_heights.resize(RES_X * RES_Z)
	var half_w := WORLD_W * 0.5
	var half_d := WORLD_D * 0.5
	for iz in RES_Z:
		var nz := -half_d + float(iz) * _cell_z
		for ix in RES_X:
			var nx := -half_w + float(ix) * _cell_x
			_heights[iz * RES_X + ix] = height_at(nx, nz)
			_smooth_normals[iz * RES_X + ix] = normal_at(nx, nz)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for iz in RES_Z - 1:
		var z0 := -half_d + float(iz) * _cell_z
		var z1 := z0 + _cell_z
		for ix in RES_X - 1:
			var x0 := -half_w + float(ix) * _cell_x
			var x1 := x0 + _cell_x

			var p00 := Vector3(x0, _heights[iz * RES_X + ix], z0)
			var p10 := Vector3(x1, _heights[iz * RES_X + ix + 1], z0)
			var p01 := Vector3(x0, _heights[(iz + 1) * RES_X + ix], z1)
			var p11 := Vector3(x1, _heights[(iz + 1) * RES_X + ix + 1], z1)

			var n00 := _smooth_normals[iz * RES_X + ix]
			var n10 := _smooth_normals[iz * RES_X + ix + 1]
			var n01 := _smooth_normals[(iz + 1) * RES_X + ix]
			var n11 := _smooth_normals[(iz + 1) * RES_X + ix + 1]

			_add_tri(st, p00, p01, p10, n00, n01, n10)
			_add_tri(st, p10, p01, p11, n10, n01, n11)

	var mesh := st.commit()
	var mat: Material
	var shader_res := load("res://Scripts/Shaders/terrain_stylized.gdshader")
	if shader_res is Shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader_res as Shader
		sm.set_shader_parameter("grain_strength", 0.044)
		sm.set_shader_parameter("snow_cover", 0.0)
		mat = sm
	else:
		var std := StandardMaterial3D.new()
		std.vertex_color_use_as_albedo = true
		std.roughness = 0.96
		std.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat = std
	mesh.surface_set_material(0, mat)

	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.name = "SpitiTerrainMesh"
	_mesh_instance.mesh = mesh
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mesh_instance)

	# Fast 4 m-step HeightMapShape3D covering the full 1.4 km × 2.2 km canyon cleanly!
	var body := StaticBody3D.new()
	body.name = "SpitiTerrainBody"
	body.collision_layer = 1
	body.collision_mask = 3
	var shape_node := CollisionShape3D.new()
	shape_node.scale = Vector3(COL_STEP, 1.0, COL_STEP)
	var height_shape := HeightMapShape3D.new()
	var w_pts := int(WORLD_W / COL_STEP) + 1
	var d_pts := int(WORLD_D / COL_STEP) + 1
	var samples := PackedFloat32Array()
	samples.resize(w_pts * d_pts)
	for iz in d_pts:
		var z := -half_d + float(iz) * COL_STEP
		for ix in w_pts:
			var x := -half_w + float(ix) * COL_STEP
			samples[iz * w_pts + ix] = mesh_height_at(x, z)
	height_shape.map_width = w_pts
	height_shape.map_depth = d_pts
	height_shape.map_data = samples
	shape_node.shape = height_shape
	body.add_child(shape_node)
	add_child(body)


func _add_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3) -> void:
	var face_n := (b - a).cross(c - a).normalized()
	if face_n.y < 0.0:
		face_n = -face_n
	_add_vert(st, a, na, face_n, _color_for(a, face_n))
	_add_vert(st, b, nb, face_n, _color_for(b, face_n))
	_add_vert(st, c, nc, face_n, _color_for(c, face_n))


func _add_vert(st: SurfaceTool, p: Vector3, smooth_n: Vector3, face_n: Vector3, col: Color) -> void:
	var n: Vector3 = smooth_n.lerp(face_n, 0.10).normalized()
	st.set_color(col)
	st.set_normal(n)
	st.add_vertex(p)


func _color_for(p: Vector3, n: Vector3) -> Color:
	var river_d := absf(p.x - river_center(p.z))
	var noise := clampf(_detail.get_noise_2d(p.x * 1.1, p.z * 1.1) * 0.5 + 0.5, 0.0, 1.0)
	var patch := clampf(_detail.get_noise_2d(p.x * 0.35 + 17.0, p.z * 0.35) * 0.5 + 0.5, 0.0, 1.0)
	var band := clampf(_ridge.get_noise_2d(p.x * 0.55 + 33.0, p.z * 0.55) * 0.5 + 0.5, 0.0, 1.0)

	# 1. Crisp alpine snow on the Kibber northern plateau & towering upper ridges.
	var snow_line := 96.0 + _detail.get_noise_2d(p.x * 0.7, p.z * 0.7) * 14.0
	var kibber_snow := smoothstep(-608.0, -650.0, p.z) * smoothstep(42.0, 52.0, p.y) * smoothstep(0.45, 0.72, n.y)
	var peak_snow := smoothstep(snow_line, snow_line + 24.0, p.y) * smoothstep(0.38, 0.65, n.y)
	var snow_w := clampf(maxf(kibber_snow * 0.94, peak_snow), 0.0, 1.0)

	# 2. Spiti pale buff-limestone, warm ochre & multi-hued desert canyon geology.
	var lime_sun := Color(0.86, 0.79, 0.66)
	var lime_mid := Color(0.75, 0.66, 0.52)
	var rust_ochre := Color(0.73, 0.51, 0.35)
	var ground := lime_sun.lerp(lime_mid, noise * 0.65).lerp(rust_ochre, patch * 0.30)

	# 3. Dramatic striated grey-slate, dusty purple & rust gorge cliffs!
	var steep := smoothstep(0.86, 0.36, n.y)
	var high := smoothstep(22.0, 95.0, p.y)
	var canyon_slate := Color(0.46, 0.44, 0.47)
	var purple_shale := Color(0.52, 0.44, 0.49)
	ground = ground.lerp(rust_ochre, clampf(high * 0.35 * (0.55 + band * 0.45), 0.0, 0.55))
	ground = ground.lerp(canyon_slate, clampf(steep * 0.70, 0.0, 0.74))
	if n.y < 0.55:
		ground = ground.lerp(purple_shale, smoothstep(0.55, 0.24, n.y) * 0.55)

	# 4. Vibrant Spiti emerald-olive barley/pea terraces around Kaza Town & Key foothills!
	var kaza_green := smoothstep(135.0, 35.0, Vector2(p.x - 16.0, p.z - 780.0).length())
	var key_green := smoothstep(80.0, 22.0, Vector2(p.x - 95.0, p.z + 110.0).length())
	var oasis := maxf(kaza_green, key_green)
	if oasis > 0.01 and n.y > 0.78:
		var barley := Color(0.44, 0.62, 0.28).lerp(Color(0.58, 0.68, 0.34), patch)
		ground = ground.lerp(barley, oasis * 0.64)

	# 5. Deep glacial Spiti River flats: cool pale river-shingle silt & willow banks.
	if river_d < 56.0:
		var willow_bank := smoothstep(56.0, 28.0, river_d) * smoothstep(18.0, 28.0, river_d)
		ground = ground.lerp(Color(0.48, 0.60, 0.35), willow_bank * 0.52)
	if river_d < 32.0:
		var shingle := smoothstep(32.0, 10.0, river_d)
		ground = ground.lerp(Color(0.68, 0.71, 0.72), shingle * 0.78)

	if snow_w > 0.01:
		var crisp_snow := Color(0.95, 0.97, 1.0).lerp(Color(0.84, 0.89, 0.96), patch * 0.42)
		ground = ground.lerp(crisp_snow, snow_w)

	return ground.lightened((noise - 0.5) * 0.03)
