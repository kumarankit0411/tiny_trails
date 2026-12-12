class_name SpitiRegion
extends WorldRegion

## Grand-scale Spiti Valley, Himachal Pradesh (3,650 m – 4,270 m).
## Real-world Kaza Town & Fuel Station -> narrow shelf road with deep river
## gorge on the LEFT -> Key Monastery perched high on the RIGHT -> high-detail
## rideable 86 m Chicham Bridge -> snowy Kibber Pass + 12 km Himalayan backdrop.

const KEY_MONASTERY_SCENE := preload("res://Prefabs/KeyMonastery.tscn")
const CHICHAM_BRIDGE_SCENE := preload("res://Prefabs/ChichamBridge.tscn")

var _spiti_terrain: SpitiTerrain
var _roads: Array[HanleRoad] = []
var _keep_clear_xz: Array[Vector2] = []


func build_region(loc_def: LocationDefinition) -> void:
	super.build_region(loc_def)
	name = "SpitiRegion"
	_roads.clear()
	_keep_clear_xz.clear()
	_refuel_spots.clear()
	_camp_spots.clear()
	_landmarks.clear()

	_setup_environment()
	_build_terrain()
	_build_distant_mountains()
	_build_roads()
	_build_river()
	_build_meltwater_ford_stream()
	_build_kaza_town()
	_build_kaza_fuel_station()
	_build_key_monastery()
	_build_chicham_bridge()
	_build_cliff_bollards()
	_build_signs()
	_scatter_greenery()
	_scatter_rocks()
	_build_sky_clouds()
	_build_wildlife()
	_register_points_of_interest()


func get_terrain_height(x: float, z: float) -> float:
	if _spiti_terrain != null and _spiti_terrain.is_on_bridge_deck(x, z):
		return SpitiTerrain.BRIDGE_DECK_Y
	return super.get_terrain_height(x, z)


func sample_surface(world_pos: Vector3) -> SurfaceSample:
	if _spiti_terrain != null and _spiti_terrain.is_on_bridge_deck(world_pos.x, world_pos.z):
		return SurfaceSample.road()
	var on_any_track := false
	for r in _roads:
		if r != null and r.on_track(world_pos.x, world_pos.z):
			on_any_track = true
			break
	if _spiti_terrain != null:
		return _spiti_terrain.sample_surface(world_pos.x, world_pos.z, on_any_track, snow_cover)
	return SurfaceSample.road() if on_any_track else SurfaceSample.dirt()


func set_snow_cover(amount: float) -> void:
	snow_cover = clampf(amount, 0.0, 1.0)
	if terrain != null and terrain.has_method("set_snow_cover"):
		terrain.set_snow_cover(snow_cover)
	for r in _roads:
		if r != null:
			r.set_snow_cover(snow_cover)


func get_bump_height(x: float, z: float) -> float:
	var best: float = 0.0
	for r in _roads:
		if r != null and r.has_method("sample_stone_bump"):
			var h: float = float(r.sample_stone_bump(x, z))
			if h > best:
				best = h
	return best


func get_river_proximity(world_pos: Vector3) -> float:
	if _spiti_terrain != null:
		var cx := _spiti_terrain.river_center(world_pos.z)
		var main_prox := smoothstep(140.0, 22.0, absf(world_pos.x - cx))
		var ford_prox := smoothstep(42.0, 6.0, absf(world_pos.z - SpitiTerrain.FORD_STREAM_Z))
		return maxf(main_prox, ford_prox)
	return 0.0


func _register_points_of_interest() -> void:
	var pump_x := _spiti_terrain.main_road_x(635.0) + 12.0
	var pump_pos := Vector3(pump_x, get_terrain_height(pump_x, 635.0), 635.0)
	_refuel_spots.append({
		"id": "kaza_fuel_station",
		"name": "Kaza Fuel Station",
		"position": pump_pos,
		"radius": 13.5,
		"prompt": "E  ·  fill up at Kaza Petrol Pump (last fuel before pass)",
		"toast": "Tank topped up  ·  ready for Key & Chicham",
	})

	var key_pos := Vector3(SpitiTerrain.KEY_MONASTERY_XZ.x, get_terrain_height(SpitiTerrain.KEY_MONASTERY_XZ.x, SpitiTerrain.KEY_MONASTERY_XZ.y), SpitiTerrain.KEY_MONASTERY_XZ.y)
	var bridge_pos := Vector3(SpitiTerrain.BRIDGE_X, SpitiTerrain.BRIDGE_DECK_Y, SpitiTerrain.BRIDGE_Z_CENTER)
	var overlook_pos := Vector3(96.0, get_terrain_height(96.0, -110.0), -110.0)
	var kibber_camp := Vector3(12.0, get_terrain_height(12.0, -680.0), -680.0)

	_camp_spots.append({
		"id": "spiti_key_overlook",
		"name": "Key Monastery Overlook",
		"position": overlook_pos,
		"radius": 18.0,
		"view_target": key_pos,
	})
	_camp_spots.append({
		"id": "spiti_kibber_ridge",
		"name": "Chicham Snow Overlook",
		"position": kibber_camp,
		"radius": 18.0,
		"view_target": bridge_pos,
	})

	_landmarks.append({"id": "kaza_town", "name": "Kaza Town", "position": Vector3(20.0, get_terrain_height(20.0, 780.0), 780.0)})
	_landmarks.append({"id": "kaza_fuel", "name": "Kaza Petrol Pump", "position": pump_pos})
	_landmarks.append({"id": "key_monastery", "name": "Key Monastery", "position": key_pos})
	_landmarks.append({"id": "chicham_bridge", "name": "Chicham Bridge", "position": bridge_pos})


# ---------------------------------------------------------------------------
# Environment — Crisp transparent high-altitude Spiti sky & distant aerial haze
# ---------------------------------------------------------------------------

func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.10, 0.34, 0.74)
	sky_mat.sky_horizon_color = Color(0.90, 0.87, 0.80)
	sky_mat.sky_curve = 0.14
	sky_mat.ground_bottom_color = Color(0.45, 0.42, 0.38)
	sky_mat.ground_horizon_color = Color(0.84, 0.80, 0.74)
	sky_mat.ground_curve = 0.09
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.75, 0.80, 0.88)
	env.ambient_light_sky_contribution = 0.70
	env.ambient_light_energy = 0.78

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.03

	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 0.65
	env.ssao_power = 1.10
	env.ssao_light_affect = 0.10

	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.01
	env.adjustment_contrast = 1.02
	env.adjustment_saturation = 1.06

	# Light crisp aerial haze so 1 km – 6 km Himalayan peaks read as grand layered blue silhouettes!
	env.fog_enabled = true
	env.fog_light_color = Color(0.82, 0.86, 0.92)
	env.fog_light_energy = 0.86
	env.fog_density = 0.00024
	env.fog_sky_affect = 0.25
	env.fog_aerial_perspective = 0.85
	env.fog_height = -14.0
	env.fog_height_density = 0.004

	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "Sun"
	sun_light.rotation_degrees = Vector3(-31.0, -46.0, 0.0)
	sun_light.light_color = Color(1.0, 0.94, 0.82)
	sun_light.light_energy = 1.34
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 2.4
	sun_light.shadow_opacity = 0.36
	sun_light.directional_shadow_max_distance = 320.0
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFill"
	fill_light.rotation_degrees = Vector3(-22.0, 134.0, 0.0)
	fill_light.light_color = Color(0.68, 0.80, 0.95)
	fill_light.light_energy = 0.44
	fill_light.shadow_enabled = false
	add_child(fill_light)


# ---------------------------------------------------------------------------
# Terrain & Colossal 12 km Distant Himalayan Panorama
# ---------------------------------------------------------------------------

func _build_terrain() -> void:
	_spiti_terrain = SpitiTerrain.new()
	_spiti_terrain.name = "SpitiTerrain"
	terrain = _spiti_terrain
	add_child(_spiti_terrain)


func _build_distant_mountains() -> void:
	var backdrop := DistantHimalayas.new()
	backdrop.name = "SpitiHimalayanRanges"
	add_child(backdrop)
	backdrop.build(1250.0, 7400.0, -25.0, 1.15, Color(0.56, 0.50, 0.49), Color(0.95, 0.97, 1.0), 7319)


# ---------------------------------------------------------------------------
# Kaza -> Key -> Chicham -> Kibber Roads (zero flicker on carved roadbed!)
# ---------------------------------------------------------------------------

func _build_roads() -> void:
	# 1. Main Kaza Town -> Kaza Fuel Station -> Narrow Gorge Shelf Road -> South Chicham Bridgehead.
	var south_pts := PackedVector3Array()
	var z := 880.0
	while z >= SpitiTerrain.BRIDGE_Z_SOUTH:
		south_pts.append(Vector3(_spiti_terrain.main_road_x(z), 0.0, z))
		z -= 38.0
	south_pts.append(Vector3(SpitiTerrain.BRIDGE_X, 0.0, SpitiTerrain.BRIDGE_Z_SOUTH))

	var south_road := HanleRoad.new()
	south_road.name = "SpitiRoadKazaToChicham"
	south_road.width = 4.6
	south_road.shoulder = 1.3
	south_road.terrain = _spiti_terrain
	add_child(south_road)
	south_road.build(south_pts)
	road = south_road
	_roads.append(south_road)

	# 2. North Chicham Bridgehead -> Snowy Kibber High Pass.
	var north_pts := PackedVector3Array()
	var zn := SpitiTerrain.BRIDGE_Z_NORTH
	while zn >= -910.0:
		north_pts.append(Vector3(_spiti_terrain.main_road_x(zn), 0.0, zn))
		zn -= 36.0
	var north_road := HanleRoad.new()
	north_road.name = "SpitiRoadKibberPass"
	north_road.width = 4.6
	north_road.shoulder = 1.3
	north_road.terrain = _spiti_terrain
	add_child(north_road)
	north_road.build(north_pts)
	_roads.append(north_road)

	# 3. Short scenic side spur climbing right onto Key Monastery Overlook terrace!
	var spur_pts := PackedVector3Array([
		Vector3(_spiti_terrain.main_road_x(-65.0), 0.0, -65.0),
		Vector3(_spiti_terrain.main_road_x(-85.0) + 22.0, 0.0, -88.0),
		Vector3(96.0, 0.0, -110.0),
	])
	var spur_road := HanleRoad.new()
	spur_road.name = "KeyOverlookSpur"
	spur_road.width = 4.0
	spur_road.shoulder = 1.1
	spur_road.terrain = _spiti_terrain
	add_child(spur_road)
	spur_road.build(spur_pts)
	_roads.append(spur_road)

	# Spawn right inside Kaza Town facing North down the prayer-flagged avenue toward Kaza Fuel Station!
	var spawn_z := 805.0
	var spawn_x := _spiti_terrain.main_road_x(spawn_z)
	_spawn_position = Vector3(spawn_x, get_terrain_height(spawn_x, spawn_z) + 0.16, spawn_z)
	_spawn_yaw = -0.05


# ---------------------------------------------------------------------------
# Strictly Downhill Turquoise Spiti River + Shallow Glacial Road Ford Stream
# ---------------------------------------------------------------------------

func _build_river() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var z := -SpitiTerrain.WORLD_D * 0.495
	var z_end := SpitiTerrain.WORLD_D * 0.495
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_v := 0.0
	var have := false

	while z <= z_end:
		var cx := _spiti_terrain.river_center(z)
		# Strictly monotonic downhill elevation — NEVER climbs mountains!
		var y := _spiti_terrain.river_surface_y(z)
		var half_w := 26.0 + sin(z * 0.011) * 5.0
		var l := Vector3(cx - half_w, y, z)
		var r := Vector3(cx + half_w, y, z)
		var v := z * 0.04
		if have:
			_add_water_tri(st, prev_l, prev_r, l, Vector2(0.0, prev_v), Vector2(1.0, prev_v), Vector2(0.0, v))
			_add_water_tri(st, prev_r, r, l, Vector2(1.0, prev_v), Vector2(1.0, v), Vector2(0.0, v))
		prev_l = l
		prev_r = r
		prev_v = v
		have = true
		z += 16.0

	var mesh := st.commit()
	var water_shader := load("res://Scripts/Shaders/river_water.gdshader")
	if water_shader is Shader:
		var sm := ShaderMaterial.new()
		sm.shader = water_shader as Shader
		sm.set_shader_parameter("shallow_color", Color(0.28, 0.78, 0.80))
		sm.set_shader_parameter("deep_color", Color(0.10, 0.44, 0.64))
		sm.set_shader_parameter("flow_speed", 1.15)
		water_material = sm
		mesh.surface_set_material(0, sm)
	else:
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.22, 0.66, 0.74, 0.84)
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mesh.surface_set_material(0, mat)

	var mi := MeshInstance3D.new()
	mi.name = "SpitiRiverWater"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## Shallow glacial snowmelt stream cascading downhill from the right cliff,
## across the Kaza->Key shelf road at z = +265, down into the Spiti River below!
func _build_meltwater_ford_stream() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var fz := SpitiTerrain.FORD_STREAM_Z
	var rx := _spiti_terrain.river_center(fz)
	var x_start := _spiti_terrain.main_road_x(fz) + 46.0
	var x_end := rx - 8.0
	var steps := 24
	var prev_a := Vector3.ZERO
	var prev_b := Vector3.ZERO
	var prev_v := 0.0
	var last_y := 9999.0

	for i in steps + 1:
		var t := float(i) / float(steps)
		var x := lerpf(x_start, x_end, t)
		# Guarantee strictly downhill stream surface from east cliff to west river!
		var raw_y := _spiti_terrain.mesh_height_at(x, fz) + 0.16
		var y := minf(raw_y, last_y)
		last_y = y
		var half_w := 6.8 if absf(x - _spiti_terrain.main_road_x(fz)) < 14.0 else 4.8
		var a := Vector3(x, y, fz - half_w)
		var b := Vector3(x, y, fz + half_w)
		var v := t * 8.0
		if i > 0:
			_add_water_tri(st, prev_a, prev_b, a, Vector2(0.0, prev_v), Vector2(1.0, prev_v), Vector2(0.0, v))
			_add_water_tri(st, prev_b, b, a, Vector2(1.0, prev_v), Vector2(1.0, v), Vector2(0.0, v))
		prev_a = a
		prev_b = b
		prev_v = v

	var mesh := st.commit()
	if water_material != null:
		mesh.surface_set_material(0, water_material)
	var mi := MeshInstance3D.new()
	mi.name = "GlacialFordStream"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _add_water_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uva: Vector2, uvb: Vector2, uvc: Vector2) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(uva)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.set_uv(uvb)
	st.add_vertex(b)
	st.set_normal(Vector3.UP)
	st.set_uv(uvc)
	st.add_vertex(c)


# ---------------------------------------------------------------------------
# Kaza Town — Whitewashed Spiti Houses, Cozy Cafes, Trees & Town Stupa
# ---------------------------------------------------------------------------

func _build_kaza_town() -> void:
	var wall_colors: Array[Color] = [
		Color(0.96, 0.94, 0.89),
		Color(0.92, 0.89, 0.82),
		Color(0.97, 0.95, 0.91),
		Color(0.90, 0.85, 0.76),
	]
	# Cozy Kaza main street & old town quarter (z = 695..865, well clear of the road!).
	var houses: Array[Dictionary] = [
		{"x": 4.0, "z": 835.0, "rot": 1.52, "s": 1.05},
		{"x": 40.0, "z": 842.0, "rot": -1.55, "s": 1.00},
		{"x": -12.0, "z": 808.0, "rot": 1.40, "s": 0.96},
		{"x": 44.0, "z": 802.0, "rot": -1.48, "s": 1.08},
		{"x": 62.0, "z": 820.0, "rot": -1.30, "s": 0.98},
		{"x": -16.0, "z": 772.0, "rot": 1.55, "s": 1.02},
		{"x": 58.0, "z": 768.0, "rot": -1.40, "s": 1.04},
		{"x": 78.0, "z": 788.0, "rot": -0.30, "s": 0.95},
		{"x": 2.0, "z": 736.0, "rot": 1.50, "s": 1.02},
		{"x": 48.0, "z": 732.0, "rot": -1.55, "s": 0.98},
		{"x": 70.0, "z": 734.0, "rot": -0.25, "s": 1.12},
		{"x": -14.0, "z": 706.0, "rot": 1.45, "s": 0.94},
		{"x": 54.0, "z": 698.0, "rot": -1.50, "s": 1.00},
		{"x": 86.0, "z": 756.0, "rot": -0.50, "s": 1.05},
	]
	for i in houses.size():
		var h: Dictionary = houses[i]
		var hx: float = float(h["x"])
		var hz: float = float(h["z"])
		var p := Vector3(hx, _spiti_terrain.mesh_height_at(hx, hz), hz)
		LowPoly.house(self, p, float(h["rot"]), float(h["s"]), wall_colors[i % wall_colors.size()], "KazaHouse_%d" % i)
		_keep_clear_xz.append(Vector2(hx, hz))

	# Two cozy Kaza mountain cafes right along the main street!
	_build_kaza_cafe(Vector3(38.0, 0.0, 774.0), -1.55, "SOL CAFE  ·  KAZA\nCOFFEE  ·  THUKPA", Color(0.84, 0.38, 0.18), "SolCafeKaza")
	_build_kaza_cafe(Vector3(6.0, 0.0, 760.0), 1.55, "HIMALAYAN CAFE\nMOMOS  ·  BUTTER TEA", Color(0.22, 0.48, 0.56), "HimalayanCafeKaza")

	# Kaza town square chorten stupa, mani wall, tarchen masts & street prayer flags!
	var stupa_pos := Vector3(12.0, _spiti_terrain.mesh_height_at(12.0, 718.0), 718.0)
	LowPoly.stupa(self, stupa_pos, 1.15, "KazaTownStupa")
	LowPoly.mani_wall(self, Vector3(42.0, _spiti_terrain.mesh_height_at(42.0, 714.0), 714.0), 0.12, 6.2, "KazaManiWall")
	LowPoly.tarchen_mast(self, Vector3(10.0, _spiti_terrain.mesh_height_at(10.0, 788.0), 788.0), 7.2, "KazaTarchenA")
	LowPoly.tarchen_mast(self, Vector3(40.0, _spiti_terrain.mesh_height_at(40.0, 752.0), 752.0), 7.0, "KazaTarchenB")

	# Overhead colorful prayer flags draped high across Kaza main avenue!
	var road_y_f := _spiti_terrain.mesh_height_at(24.0, 775.0)
	LowPoly.prayer_flags(self, Vector3(8.0, road_y_f + 6.8, 782.0), Vector3(40.0, road_y_f + 6.8, 776.0), 16, 0.95, "KazaStreetFlags1")
	LowPoly.prayer_flags(self, Vector3(10.0, road_y_f + 6.6, 738.0), Vector3(42.0, road_y_f + 6.6, 734.0), 16, 0.95, "KazaStreetFlags2")

	# Cozy Kaza town willow & poplar groves.
	var kaza_trees: Array[Vector2] = [
		Vector2(8.0, 822.0), Vector2(36.0, 824.0), Vector2(46.0, 786.0),
		Vector2(-2.0, 782.0), Vector2(48.0, 750.0), Vector2(-6.0, 742.0),
		Vector2(64.0, 796.0), Vector2(62.0, 752.0), Vector2(8.0, 696.0),
		Vector2(44.0, 684.0), Vector2(-24.0, 760.0), Vector2(-22.0, 815.0),
	]
	for i in kaza_trees.size():
		var tp := kaza_trees[i]
		var ty := _spiti_terrain.mesh_height_at(tp.x, tp.y)
		var col := Color(0.38, 0.56, 0.28) if i % 2 == 0 else Color(0.54, 0.62, 0.30)
		LowPoly.tree(self, Vector3(tp.x, ty, tp.y), 0.95 + float(i % 3) * 0.16, col, i % 2, "KazaTree_%d" % i)


func _build_kaza_cafe(pos: Vector3, rot_y: float, sign_text: String, awning_col: Color, node_name: String) -> void:
	pos.y = _spiti_terrain.mesh_height_at(pos.x, pos.z)
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	_keep_clear_xz.append(Vector2(pos.x, pos.z))

	var cream := Color(0.96, 0.92, 0.84)
	var maroon := Color(0.50, 0.15, 0.12)
	var timber := Color(0.30, 0.20, 0.12)

	LowPoly.box(root, Vector3(6.8, 0.8, 5.0), Vector3(0.0, -0.1, 0.0), Color(0.54, 0.50, 0.46), Vector3.ZERO, "Plinth")
	LowPoly.box(root, Vector3(6.4, 3.2, 4.6), Vector3(0.0, 1.6, 0.0), cream, Vector3.ZERO, "Walls")
	LowPoly.box(root, Vector3(6.7, 0.36, 4.9), Vector3(0.0, 3.12, 0.0), maroon, Vector3.ZERO, "Frieze")
	LowPoly.box(root, Vector3(7.1, 0.22, 5.3), Vector3(0.0, 3.40, 0.0), Color(0.76, 0.71, 0.62), Vector3.ZERO, "Roof")
	LowPoly.static_box(root, Vector3(6.4, 3.2, 4.6), Vector3(0.0, 1.6, 0.0), "CafeCollider")

	# Awning, warm wooden cafe deck, benches & umbrella table.
	LowPoly.box(root, Vector3(6.0, 0.10, 2.6), Vector3(0.0, 2.75, 3.4), awning_col, Vector3(0.18, 0.0, 0.0), "Awning")
	for px: float in [-2.7, 2.7]:
		LowPoly.cylinder(root, 0.07, 2.65, Vector3(px, 1.3, 4.5), timber, Vector3.ZERO, 8, "AwningPost")
	LowPoly.box(root, Vector3(1.2, 2.05, 0.14), Vector3(0.0, 1.02, 2.32), Color(0.24, 0.15, 0.09), Vector3.ZERO, "Door")
	LowPoly.box(root, Vector3(3.0, 0.78, 0.12), Vector3(0.0, 3.68, 2.35), Color(0.16, 0.24, 0.34), Vector3.ZERO, "SignBoard")
	LowPoly.label(root, sign_text, Vector3(0.0, 3.70, 2.44), 20, Color(0.99, 0.94, 0.80), Vector3.ZERO, "SignText")
	LowPoly.box(root, Vector3(2.2, 0.10, 0.56), Vector3(-1.5, 0.48, 3.45), timber, Vector3.ZERO, "BenchL")
	LowPoly.box(root, Vector3(2.2, 0.10, 0.56), Vector3(1.5, 0.48, 3.45), timber, Vector3.ZERO, "BenchR")

	var lamp := OmniLight3D.new()
	lamp.name = "CafeLantern"
	lamp.light_color = Color(1.0, 0.78, 0.42)
	lamp.light_energy = 2.0
	lamp.omni_range = 10.0
	lamp.position = Vector3(0.0, 2.4, 3.2)
	root.add_child(lamp)


# ---------------------------------------------------------------------------
# World's Highest Fuel Station — Kaza Petrol Pump (Last fuel before pass!)
# ---------------------------------------------------------------------------

func _build_kaza_fuel_station() -> void:
	var px := _spiti_terrain.main_road_x(635.0) + 12.0
	var pz := 635.0
	var py := _spiti_terrain.mesh_height_at(px, pz)
	var root := Node3D.new()
	root.name = "KazaFuelStation"
	root.position = Vector3(px, py, pz)
	root.rotation.y = -PI * 0.5
	add_child(root)
	_keep_clear_xz.append(Vector2(px, pz))

	var ioc_orange := Color(0.94, 0.44, 0.14)
	var ioc_blue := Color(0.14, 0.28, 0.58)
	var white := Color(0.95, 0.94, 0.91)
	var concrete := Color(0.68, 0.67, 0.64)
	var dark := Color(0.22, 0.24, 0.26)

	# Concrete forecourt pad flush with roadside approach.
	LowPoly.box(root, Vector3(11.0, 0.30, 8.6), Vector3(0.0, 0.02, 0.0), concrete, Vector3.ZERO, "Forecourt")
	# Iconic orange-and-blue Indian Oil high-altitude petrol station canopy!
	for cx: float in [-3.8, 3.8]:
		LowPoly.box(root, Vector3(0.52, 4.4, 0.52), Vector3(cx, 2.2, 0.0), white, Vector3.ZERO, "CanopyPillar")
		LowPoly.box(root, Vector3(0.62, 0.95, 0.62), Vector3(cx, 0.55, 0.0), ioc_orange, Vector3.ZERO, "PillarBase")
	LowPoly.box(root, Vector3(10.6, 0.62, 6.2), Vector3(0.0, 4.65, 0.0), white, Vector3.ZERO, "CanopyRoof")
	LowPoly.box(root, Vector3(10.8, 0.42, 6.4), Vector3(0.0, 4.95, 0.0), ioc_orange, Vector3.ZERO, "CanopyOrangeBand")
	LowPoly.box(root, Vector3(10.8, 0.22, 6.4), Vector3(0.0, 4.55, 0.0), ioc_blue, Vector3.ZERO, "CanopyBlueStripe")
	LowPoly.label(root, "KAZA FUEL STATION  ·  3,740 m\nWORLD'S HIGHEST PETROL PUMP", Vector3(0.0, 4.92, 3.26), 28, Color(0.99, 0.97, 0.90), Vector3.ZERO, "CanopyTitle")

	# Raised pump island + twin stylized petrol dispenser machines!
	LowPoly.box(root, Vector3(5.6, 0.24, 1.4), Vector3(0.0, 0.22, 0.0), concrete.darkened(0.08), Vector3.ZERO, "PumpIsland")
	for dx: float in [-1.5, 1.5]:
		LowPoly.box(root, Vector3(0.72, 1.55, 0.52), Vector3(dx, 1.05, 0.0), ioc_orange, Vector3.ZERO, "DispenserBody")
		LowPoly.box(root, Vector3(0.64, 0.55, 0.55), Vector3(dx, 1.38, 0.0), dark, Vector3.ZERO, "DispenserScreen")
		LowPoly.box(root, Vector3(0.78, 0.16, 0.58), Vector3(dx, 1.88, 0.0), ioc_blue, Vector3.ZERO, "DispenserTop")
	LowPoly.static_box(root, Vector3(5.6, 1.9, 1.4), Vector3(0.0, 0.95, 0.0), "PumpIslandCollider")

	# Attendant office booth behind the pumps.
	LowPoly.box(root, Vector3(4.2, 2.8, 2.8), Vector3(0.0, 1.5, -4.4), white, Vector3.ZERO, "OfficeBooth")
	LowPoly.box(root, Vector3(4.5, 0.34, 3.1), Vector3(0.0, 2.95, -4.4), ioc_blue, Vector3.ZERO, "OfficeRoof")
	LowPoly.static_box(root, Vector3(4.2, 2.8, 2.8), Vector3(0.0, 1.5, -4.4), "OfficeCollider")

	# Warm overhead forecourt light for dusk/night refueling!
	var light := OmniLight3D.new()
	light.name = "FuelStationLight"
	light.light_color = Color(1.0, 0.92, 0.76)
	light.light_energy = 2.8
	light.omni_range = 15.0
	light.position = Vector3(0.0, 4.1, 0.6)
	root.add_child(light)


# ---------------------------------------------------------------------------
# Hero Prefabs — Key Monastery (RIGHT) & High-Detail Chicham Bridge
# ---------------------------------------------------------------------------

func _build_key_monastery() -> void:
	var kx := SpitiTerrain.KEY_MONASTERY_XZ.x
	var kz := SpitiTerrain.KEY_MONASTERY_XZ.y
	var ky := _spiti_terrain.mesh_height_at(kx, kz)
	var gompa := KEY_MONASTERY_SCENE.instantiate() as Node3D
	gompa.name = "KeyMonastery"
	# Monumental 1.65x fortress scale perched dramatically on the RIGHT crag facing the Kaza approach!
	gompa.scale = Vector3.ONE * 1.65
	gompa.position = Vector3(kx, ky + 3.2, kz)
	gompa.rotation.y = -0.68
	add_child(gompa)
	_keep_clear_xz.append(Vector2(kx, kz))


func _build_chicham_bridge() -> void:
	var bridge := CHICHAM_BRIDGE_SCENE.instantiate() as Node3D
	bridge.name = "ChichamBridge"
	bridge.position = Vector3(SpitiTerrain.BRIDGE_X, SpitiTerrain.BRIDGE_DECK_Y, SpitiTerrain.BRIDGE_Z_CENTER)
	add_child(bridge)
	_keep_clear_xz.append(Vector2(SpitiTerrain.BRIDGE_X, SpitiTerrain.BRIDGE_Z_SOUTH))
	_keep_clear_xz.append(Vector2(SpitiTerrain.BRIDGE_X, SpitiTerrain.BRIDGE_Z_NORTH))


# ---------------------------------------------------------------------------
# Himalayan Cliff-Edge Parapet Bollards along the Deep Left River Gorge
# ---------------------------------------------------------------------------

func _build_cliff_bollards() -> void:
	# Iconic Indian BRO yellow-and-white roadside safety stones lining the left gorge drop!
	var bollard_mesh := BoxMesh.new()
	bollard_mesh.size = Vector3(0.36, 0.68, 0.36)
	var bmat := LowPoly.cozy_toon_material(Color(0.95, 0.86, 0.44), null, 0.010, 0.12, 0.10)
	bollard_mesh.surface_set_material(0, bmat)

	var xforms: Array[Transform3D] = []
	var z := 520.0
	while z >= -495.0:
		if absf(z - SpitiTerrain.FORD_STREAM_Z) > 12.0:
			var rx := _spiti_terrain.main_road_x(z) - 3.6
			var ry := _spiti_terrain.mesh_height_at(rx, z)
			xforms.append(Transform3D(Basis.IDENTITY, Vector3(rx, ry + 0.30, z)))
		z -= 16.0

	if not xforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = bollard_mesh
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "GorgeBollards"
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


# ---------------------------------------------------------------------------
# Himalayan BRO Road Signposts
# ---------------------------------------------------------------------------

func _build_signs() -> void:
	_road_sign(Vector3(_spiti_terrain.main_road_x(760.0) + 4.4, 0.0, 760.0), -0.10, "KAZA  ·  3,650 m\nFUEL STATION AHEAD ↑\nKEY  14 km  ·  CHICHAM  20 km", "SignKaza")
	_road_sign(Vector3(_spiti_terrain.main_road_x(555.0) + 4.4, 0.0, 555.0), -0.10, "NARROW GORGE ROAD\nSPITI RIVER BELOW ←\nKEY MONASTERY AHEAD →", "SignGorge")
	_road_sign(Vector3(_spiti_terrain.main_road_x(-70.0) + 4.6, 0.0, -70.0), -0.15, "KEY MONASTERY OVERLOOK →\nCHICHAM BRIDGE  ↑", "SignKeyTurn")
	_road_sign(Vector3(SpitiTerrain.BRIDGE_X + 5.2, 0.0, SpitiTerrain.BRIDGE_Z_SOUTH + 24.0), -0.05, "CHICHAM BRIDGE AHEAD\nASIA'S HIGHEST  ·  4,145 m", "SignBridge")
	_road_sign(Vector3(SpitiTerrain.BRIDGE_X - 5.2, 0.0, SpitiTerrain.BRIDGE_Z_NORTH - 24.0), 0.12, "KIBBER SNOW PASS  ↑\n4,270 m  ·  DRIVE SLOW", "SignKibber")


func _road_sign(pos: Vector3, rot_y: float, text: String, node_name: String) -> void:
	pos.y = _spiti_terrain.mesh_height_at(pos.x, pos.z)
	var root := Node3D.new()
	root.name = node_name
	root.position = pos
	root.rotation.y = rot_y
	add_child(root)
	LowPoly.cylinder(root, 0.055, 2.7, Vector3(0.0, 1.35, 0.0), Color(0.28, 0.30, 0.32), Vector3.ZERO, 8, "Post")
	LowPoly.box(root, Vector3(2.95, 1.25, 0.10), Vector3(0.0, 2.28, 0.0), Color(0.95, 0.76, 0.20), Vector3.ZERO, "Board")
	LowPoly.box(root, Vector3(2.76, 1.08, 0.12), Vector3(0.0, 2.28, 0.0), Color(0.14, 0.16, 0.18), Vector3.ZERO, "Inner")
	LowPoly.label(root, text, Vector3(0.0, 2.30, 0.08), 21, Color(0.98, 0.95, 0.82), Vector3.ZERO, "Text")


# ---------------------------------------------------------------------------
# Greenery & Rounded Cozy Spiti Boulders
# ---------------------------------------------------------------------------

func _scatter_greenery() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8842
	var tuft := LowPoly.grass_blade_mesh()
	var grass_sh := load("res://Scripts/Shaders/grass_sway.gdshader")
	if grass_sh is Shader:
		var gm := ShaderMaterial.new()
		gm.shader = grass_sh as Shader
		gm.set_shader_parameter("wind_speed", 2.4)
		gm.set_shader_parameter("wind_strength", 0.08)
		tuft.surface_set_material(0, gm)

	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var palette: Array[Color] = [
		Color(0.46, 0.60, 0.28),
		Color(0.62, 0.66, 0.34),
		Color(0.38, 0.54, 0.28),
		Color(0.70, 0.66, 0.40),
	]
	# Lush tufts in Kaza meadows & around Key foothills.
	for i in 520:
		var in_kaza := i < 340
		var x := rng.randf_range(-45.0, 115.0) if in_kaza else rng.randf_range(40.0, 145.0)
		var z := rng.randf_range(640.0, 875.0) if in_kaza else rng.randf_range(-175.0, -45.0)
		if _is_near_road_or_water(x, z, 4.5):
			continue
		var y := _spiti_terrain.mesh_height_at(x, z)
		var s := rng.randf_range(0.55, 1.20)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.75, 1.2), s))
		transforms.append(Transform3D(b, Vector3(x, y - 0.03, z)))
		colors.append(palette[i % palette.size()])

	if not transforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_colors = true
		mm.mesh = tuft
		mm.instance_count = transforms.size()
		for i in transforms.size():
			mm.set_instance_transform(i, transforms[i])
			mm.set_instance_color(i, colors[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "SpitiGrass"
		mmi.multimesh = mm
		mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mmi)


func _scatter_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 6613
	var rock_mesh := LowPoly.rounded_boulder_mesh(1).duplicate() as ArrayMesh
	var rmat := LowPoly.cozy_toon_material(Color(0.62, 0.58, 0.54), null, 0.012, 0.10, 0.14)
	rock_mesh.surface_set_material(0, rmat)

	var xforms: Array[Transform3D] = []
	for i in 360:
		var x := rng.randf_range(-340.0, 340.0)
		var z := rng.randf_range(-920.0, 880.0)
		if _is_near_road_or_water(x, z, 7.0):
			continue
		if _spiti_terrain.is_on_bridge_deck(x, z):
			continue
		var y := _spiti_terrain.mesh_height_at(x, z)
		var s := rng.randf_range(0.7, 3.6)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * rng.randf_range(0.55, 0.95), s * rng.randf_range(0.8, 1.25)))
		xforms.append(Transform3D(b, Vector3(x, y + s * 0.18, z)))

	if not xforms.is_empty():
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = rock_mesh
		mm.instance_count = xforms.size()
		for i in xforms.size():
			mm.set_instance_transform(i, xforms[i])
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "SpitiBoulders"
		mmi.multimesh = mm
		add_child(mmi)


func _is_near_road_or_water(x: float, z: float, margin: float) -> bool:
	if _spiti_terrain.ford_amount(x, z) > 0.02:
		return true
	if absf(x - _spiti_terrain.main_road_x(z)) < margin:
		return true
	for r in _roads:
		if r != null and r.distance_to_center(x, z) < margin:
			return true
	var p := Vector2(x, z)
	for c in _keep_clear_xz:
		if p.distance_to(c) < 16.0:
			return true
	return false


func _build_sky_clouds() -> void:
	sky_clouds = SkyClouds.new()
	sky_clouds.name = "SpitiSkyClouds"
	add_child(sky_clouds)


func _build_wildlife() -> void:
	var birds := SoaringBirds.new()
	birds.name = "SpitiGriffons"
	add_child(birds)
	birds.add_bird(Vector3(-40.0, 0.0, 120.0), 85.0, 115.0, 0.10, 0.0)
	birds.add_bird(Vector3(110.0, 0.0, -140.0), 75.0, 145.0, -0.09, 2.2)
	birds.add_bird(Vector3(20.0, 0.0, -540.0), 90.0, 130.0, 0.11, 4.1)
	birds.add_bird(Vector3(-90.0, 0.0, -280.0), 105.0, 150.0, 0.08, 1.4)
