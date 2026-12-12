class_name HanleRegion
extends WorldRegion

## 4.8 km GPS-verified Eastern Ladakh / Changthang expedition region:
## 1. Hanle Village & Tea House (4,290 m) + Hanle Monastery + MACE 21m & Mt. Saraswati IAO Observatory
## 2. Changthang Cold Desert & Glacial River Ford (4,410 m)
## 3. Norbu La Top (17,328 ft / 5,282 m)
## 4. Chisumle Steel Arch Bridge & BRO High-Altitude Cafe (4,550 m)
## 5. Umling La Summit (19,024 ft / 5,798 m — World's Highest Motorable Pass)
## 6. Demchok Border Valley (4,200 m)

const HORSE_SCRIPT := preload("res://Scripts/horse.gd")

var _hanle_terrain: HanleTerrain
var _roads: Array[HanleRoad] = []
var _junctions: Array[RoadJunction] = []
var _foliage_mats: Array[ShaderMaterial] = []
var _reserved_spots: Array[Vector3] = [] # Vector3(x, z, clearance_radius)
var _audited_placements: Array[Dictionary] = []
var last_audit_report: Dictionary = {}


func build_region(loc_def: LocationDefinition) -> void:
	super.build_region(loc_def)
	name = "HanleRegion"
	_roads.clear()
	_junctions.clear()
	_foliage_mats.clear()
	_reserved_spots.clear()
	_audited_placements.clear()
	_refuel_spots.clear()
	_camp_spots.clear()
	_landmarks.clear()

	_setup_environment()
	_build_terrain()
	_build_roads()
	_build_rivers()
	_build_chisumle_bridge()
	_build_hanle_village_and_tea_house()
	_build_mace_and_observatory()
	_build_hanle_monastery()
	_build_changthang_camp_and_horses()
	_build_norbu_la_pass()
	_build_chisumle_bro_cafe()
	_build_umling_la_summit()
	_build_demchok_valley()
	_scatter_oasis_flora()
	_scatter_changthang_rocks()
	_build_sky_clouds()
	_build_distant_mountains()
	_build_wildlife()
	_register_points_of_interest()
	_run_spatial_audit()


func _run_spatial_audit() -> void:
	last_audit_report = WorldValidator.audit_world(_roads, _audited_placements, func(p: Vector3) -> float:
		var s := sample_surface(p)
		return s.water_depth if s.is_water() else 0.0
	)
	if not bool(last_audit_report.get("ok", false)):
		push_warning("HanleRegion WorldValidator violations: %s" % [str(last_audit_report)])


func get_elevation_m(world_y: float) -> int:
	# Exact calibration: y=0 -> 4,290 m (Hanle), y=127 -> 5,281 m (Norbu La), y=193.3 -> 5,798 m (Umling La)!
	return 4290 + int(round(world_y * 7.8))


func get_terrain_height(x: float, z: float) -> float:
	if _hanle_terrain != null and _hanle_terrain.is_on_bridge_deck(x, z):
		return HanleTerrain.BRIDGE_DECK_Y
	for r in _roads:
		if r != null and r.use_spline_elevation:
			var info := r.sample_road_surface(x, z)
			if bool(info.get("on_road", false)):
				return float(info.get("road_y", 0.0))
	return super.get_terrain_height(x, z)


func sample_surface(world_pos: Vector3) -> SurfaceSample:
	if _hanle_terrain != null and _hanle_terrain.is_on_bridge_deck(world_pos.x, world_pos.z):
		var br := SurfaceSample.road()
		br.bumpiness = 0.03
		return br
	var best_road_info: Dictionary = {}
	var best_d := 1.0e9
	for r in _roads:
		if r != null:
			var info := r.sample_road_surface(world_pos.x, world_pos.z)
			if bool(info.get("on_road", false)):
				var d := float(info.get("dist", 999.0))
				if d < best_d:
					best_d = d
					best_road_info = info
	var on_any_track := not best_road_info.is_empty()
	if on_any_track:
		var stype: String = String(best_road_info.get("surface", "gravel"))
		var rough: float = float(best_road_info.get("roughness", 0.25))
		# Hard Zone 0 Law: Paved tarmac & broken_tarmac NEVER trigger river splashes!
		if stype == "tarmac":
			var s := SurfaceSample.road()
			s.bumpiness = rough
			return s
		if stype == "broken_tarmac":
			var s := SurfaceSample.road()
			s.grip = 0.88
			s.bumpiness = rough
			return s
		# Explicit unpaved water crossing (Changthang Glacial Ford ONLY!)
		if stype == "water_crossing":
			var ford := _hanle_terrain.ford_amount(world_pos.x, world_pos.z) if _hanle_terrain != null else 0.45
			if ford > 0.05:
				return SurfaceSample.water(ford)
		if _hanle_terrain != null:
			var snow := _hanle_terrain.snow_amount(world_pos.x, world_pos.z, snow_cover)
			if snow > 0.25:
				return SurfaceSample.packed_snow(snow)
		if stype == "bad_patch":
			var s := SurfaceSample.gravel()
			s.bumpiness = rough
			return s
		var sg := SurfaceSample.gravel()
		sg.grip = 0.86
		sg.bumpiness = rough
		return sg
	if _hanle_terrain != null:
		return _hanle_terrain.sample_surface(world_pos.x, world_pos.z, false, snow_cover)
	return SurfaceSample.dirt()


func get_bump_height(x: float, z: float) -> float:
	var best: float = 0.0
	for r in _roads:
		if r != null and r.has_method("sample_stone_bump"):
			var h: float = float(r.sample_stone_bump(x, z))
			if h > best:
				best = h
	return best


func set_snow_cover(amount: float) -> void:
	snow_cover = clampf(amount, 0.0, 1.0)
	if terrain != null and terrain.has_method("set_snow_cover"):
		terrain.set_snow_cover(snow_cover)
	for r in _roads:
		if r != null:
			r.set_snow_cover(snow_cover)
	for j in _junctions:
		if j != null:
			j.set_snow_cover(snow_cover)
	for sm in _foliage_mats:
		if sm != null:
			sm.set_shader_parameter("snow_cover", snow_cover)


func get_river_proximity(world_pos: Vector3) -> float:
	if _hanle_terrain == null:
		return 0.0
	var d_best := 999.0
	if world_pos.z < 260.0:
		d_best = minf(d_best, absf(world_pos.x - _hanle_terrain.river_center(world_pos.z)))
	if world_pos.z > -200.0 and world_pos.x > -140.0 and world_pos.x < 300.0:
		d_best = minf(d_best, absf(world_pos.x - _hanle_terrain.chisumle_river_x(world_pos.z)))
	if world_pos.x > 1500.0:
		d_best = minf(d_best, absf(world_pos.x - _hanle_terrain.demchok_river_x(world_pos.z)))
	return smoothstep(46.0, 10.0, d_best)


# ---------------------------------------------------------------------------
# Environment & Sky
# ---------------------------------------------------------------------------

func _setup_environment() -> void:
	world_env = WorldEnvironment.new()
	world_env.name = "WorldEnvironment"
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY

	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.14, 0.46, 0.88)
	sky_mat.sky_horizon_color = Color(0.86, 0.93, 0.92)
	sky.sky_material = sky_mat
	env.sky = sky

	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_color = Color(0.66, 0.76, 0.90)
	env.ambient_light_sky_contribution = 0.70
	env.ambient_light_energy = 0.76

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_white = 6.0
	env.tonemap_exposure = 1.03

	env.ssao_enabled = true
	env.ssao_radius = 1.1
	env.ssao_intensity = 0.62
	env.ssao_power = 1.10
	env.ssao_light_affect = 0.10

	env.glow_enabled = true
	env.glow_intensity = 0.18
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.15

	env.adjustment_enabled = true
	env.adjustment_brightness = 1.02
	env.adjustment_contrast = 1.06
	env.adjustment_saturation = 1.12

	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.89, 0.96)
	env.fog_light_energy = 0.92
	env.fog_density = 0.00014
	env.fog_sky_affect = 0.0
	env.fog_aerial_perspective = 0.30
	env.fog_height = -12.0
	env.fog_height_density = 0.003

	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.name = "Sun"
	sun_light.rotation_degrees = Vector3(-30.0, -48.0, 0.0)
	sun_light.light_color = Color(1.0, 0.95, 0.82)
	sun_light.light_energy = 1.42
	sun_light.shadow_enabled = true
	sun_light.shadow_blur = 1.7
	sun_light.shadow_opacity = 0.52
	sun_light.directional_shadow_max_distance = 320.0
	add_child(sun_light)

	fill_light = DirectionalLight3D.new()
	fill_light.name = "SkyFill"
	fill_light.rotation_degrees = Vector3(-24.0, 132.0, 0.0)
	fill_light.light_color = Color(0.54, 0.74, 0.98)
	fill_light.light_energy = 0.46
	fill_light.shadow_enabled = false
	add_child(fill_light)


# ---------------------------------------------------------------------------
# Terrain, 4.8 km Road Network & 3 Strictly Downhill Glacial Rivers
# ---------------------------------------------------------------------------

func _build_terrain() -> void:
	_hanle_terrain = HanleTerrain.new()
	_hanle_terrain.name = "Terrain"
	add_child(_hanle_terrain)
	terrain = _hanle_terrain


func _load_road_surface_profiles() -> Dictionary:
	var path := "res://Data/hanle_umling_la_gps.json"
	if not FileAccess.file_exists(path):
		return {}
	var txt := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(txt)
	if parsed is Dictionary:
		var root_d: Dictionary = parsed as Dictionary
		if root_d.has("road_surface_profiles") and root_d["road_surface_profiles"] is Dictionary:
			return root_d["road_surface_profiles"] as Dictionary
	return {}


func _build_roads() -> void:
	var profiles := _load_road_surface_profiles()

	# 1. Main Route Leg 1 & 2 (visual mesh cleanly clipped at BOTH Hanle junctions so RoadJunction owns them seam-free!)
	var gravel := HanleRoad.new()
	gravel.name = "MainGravelRoad"
	gravel.width = 5.2
	gravel.shoulder = 2.4
	gravel.surface_style = "gravel"
	gravel.use_spline_elevation = true
	gravel.build_collider = true
	gravel.junction_cutouts = [
		Vector3(-1250.0, -610.0, 13.5), # Hanle Monastery T-junction cutout
		Vector3(-1205.0, -545.0, 13.5), # IAO Observatory Y-junction cutout
	]
	if profiles.has("main_gravel_route"):
		gravel.surface_zones = profiles["main_gravel_route"] as Array
	gravel.terrain = terrain
	add_child(gravel)
	gravel.build(_hanle_terrain.get_baked_gravel_route())
	_roads.append(gravel)
	road = gravel

	# 2. Main BRO Tarmac Route: Chisumle Bridge -> Umling La Summit (19,024 ft) -> Demchok Border Valley
	var tarmac := HanleRoad.new()
	tarmac.name = "MainBROTarmacRoad"
	tarmac.width = 5.4
	tarmac.shoulder = 2.4
	tarmac.surface_style = "tarmac"
	tarmac.use_spline_elevation = true
	tarmac.build_collider = true
	tarmac.scatter_stones_enabled = true
	if profiles.has("main_tarmac_route"):
		tarmac.surface_zones = profiles["main_tarmac_route"] as Array
	tarmac.terrain = terrain
	add_child(tarmac)
	tarmac.build(_hanle_terrain.get_baked_tarmac_route())
	_roads.append(tarmac)

	# 3. Western Paved Observatory Spur (visual mesh starts cleanly at 14.8 m outside RoadJunction — ZERO overlap!)
	var iao_spur := HanleRoad.new()
	iao_spur.name = "IAOSpurRoad"
	iao_spur.width = 4.6
	iao_spur.shoulder = 2.2
	iao_spur.surface_style = "tarmac"
	iao_spur.use_spline_elevation = true
	iao_spur.build_collider = true
	iao_spur.visual_start_clip_m = 14.8
	iao_spur.scatter_stones_enabled = false
	iao_spur.place_milestones_enabled = false
	if profiles.has("iao_spur"):
		iao_spur.surface_zones = profiles["iao_spur"] as Array
	iao_spur.terrain = terrain
	add_child(iao_spur)
	iao_spur.build(_hanle_terrain.get_baked_iao_spur())
	_roads.append(iao_spur)

	# 4. Northeastern Monastery Spur (visual mesh starts cleanly at 14.8 m outside RoadJunction — ZERO overlap!)
	var gompa_spur := HanleRoad.new()
	gompa_spur.name = "GompaSpurRoad"
	gompa_spur.width = 4.2
	gompa_spur.shoulder = 2.0
	gompa_spur.surface_style = "gravel"
	gompa_spur.use_spline_elevation = true
	gompa_spur.build_collider = true
	gompa_spur.visual_start_clip_m = 14.8
	gompa_spur.place_milestones_enabled = false
	if profiles.has("gompa_spur"):
		gompa_spur.surface_zones = profiles["gompa_spur"] as Array
	gompa_spur.terrain = terrain
	add_child(gompa_spur)
	gompa_spur.build(_hanle_terrain.get_baked_gompa_spur())
	_roads.append(gompa_spur)

	# 5. Civil-engineered Unified Filleted Road Junctions (zero crossing stripes, kerbs, island & BRO signs!)
	var iao_junc := RoadJunction.new()
	iao_junc.name = "IAOObservatoryJunction"
	add_child(iao_junc)
	iao_junc.build(
		gravel, iao_spur, terrain, true, true, false,
		"IAO SKY OBSERVATORY 0.5 KM ->\nMACE 21m TELESCOPE ->\n^ NURBU LA / UMLING LA",
		Color(0.14, 0.36, 0.66)
	)
	_junctions.append(iao_junc)
	_reserve(-1205.0, -545.0, 22.0)

	var gompa_junc := RoadJunction.new()
	gompa_junc.name = "HanleMonasteryJunction"
	add_child(gompa_junc)
	gompa_junc.build(
		gravel, gompa_spur, terrain, false, false, true,
		"<- HANLE MONASTERY\n17th C. DRUKPA GOMPA\n4,442 m",
		Color(0.95, 0.78, 0.16)
	)
	_junctions.append(gompa_junc)
	_reserve(-1250.0, -610.0, 22.0)

	# Spawn cleanly at gpts[3] (-1305, -652) facing Hanle Village, with 560 m of continuous Loma highway BEHIND!
	var gpts := _hanle_terrain.get_baked_gravel_route()
	var sp0 := gpts[3]
	var sp1 := gpts[4]
	_spawn_position = Vector3(sp0.x, sp0.y + 0.38, sp0.z)
	var dir := Vector3(sp1.x - sp0.x, 0.0, sp1.z - sp0.z).normalized()
	_spawn_yaw = atan2(-dir.x, -dir.z)


func _build_rivers() -> void:
	var water_shader := load("res://Scripts/Shaders/river_water.gdshader")
	var mat: Material
	if water_shader is Shader:
		water_material = ShaderMaterial.new()
		water_material.shader = water_shader as Shader
		water_material.set_shader_parameter("shallow_color", Color(0.24, 0.72, 0.78))
		water_material.set_shader_parameter("deep_color", Color(0.10, 0.42, 0.64))
		water_material.set_shader_parameter("foam_color", Color(0.92, 0.97, 0.99))
		water_material.set_shader_parameter("flow_speed", 0.58)
		mat = water_material
	else:
		var std := StandardMaterial3D.new()
		std.albedo_color = Color(0.20, 0.64, 0.74, 0.90)
		std.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat = std

	# 1. Hanle River (strictly downhill through eastern Hanle marsh & unpaved Changthang Ford — ZERO tarmac contact!)
	_build_river_ribbon("HanleRiver", -1140.0, 200.0, 9.5, func(z: float) -> Vector2:
		var ford_swell := 0.24 * exp(-pow((z - 15.0) / 18.0, 2.0))
		return Vector2(_hanle_terrain.river_center(z), _hanle_terrain.hanle_river_y(z) - 0.14 + ford_swell)
	, mat)

	# Stone-parapet Hanle Marsh Bridge aligned 0.0 deg exactly to GompaSpurRoad's baked river crossing!
	var gompa_road: HanleRoad = _roads[3] if _roads.size() > 3 else null
	var mb_pos := Vector3(_hanle_terrain.river_center(-662.0), 0.64, -662.0)
	var mb_yaw := 0.56
	if gompa_road != null and gompa_road.centerline.size() > 6:
		var best_bi := 0
		var best_bd := 1.0e9
		for bi: int in range(gompa_road.centerline.size()):
			var cp := gompa_road.centerline[bi]
			var d_riv := absf(cp.x - _hanle_terrain.river_center(cp.y))
			if d_riv < best_bd:
				best_bd = d_riv
				best_bi = bi
		var c0 := gompa_road.centerline[best_bi]
		var c_prev := gompa_road.centerline[maxi(best_bi - 3, 0)]
		var c_next := gompa_road.centerline[mini(best_bi + 3, gompa_road.centerline.size() - 1)]
		var tang := (c_next - c_prev).normalized()
		mb_pos = Vector3(c0.x, gompa_road.centerline_y[best_bi] - 0.02, c0.y)
		# Local +X runs along bridge length (parapets at +/- Z), so align +X with tang!
		mb_yaw = atan2(-tang.y, tang.x)
	var mb_root := Node3D.new()
	mb_root.name = "HanleMarshBridge"
	mb_root.position = mb_pos
	mb_root.rotation.y = mb_yaw
	add_child(mb_root)
	var st_col := Color(0.68, 0.62, 0.54)
	var lime_col := Color(0.95, 0.94, 0.90)
	LowPoly.box(mb_root, Vector3(26.0, 0.50, 5.8), Vector3(0.0, -0.28, 0.0), st_col.darkened(0.14), Vector3.ZERO, "MarshDeck")
	LowPoly.box(mb_root, Vector3(26.0, 0.92, 0.52), Vector3(0.0, 0.42, -2.85), st_col, Vector3.ZERO, "MarshParapetN")
	LowPoly.box(mb_root, Vector3(26.0, 0.92, 0.52), Vector3(0.0, 0.42, 2.85), st_col, Vector3.ZERO, "MarshParapetS")
	LowPoly.box(mb_root, Vector3(26.2, 0.16, 0.60), Vector3(0.0, 0.92, -2.85), lime_col, Vector3.ZERO, "CapN")
	LowPoly.box(mb_root, Vector3(26.2, 0.16, 0.60), Vector3(0.0, 0.92, 2.85), lime_col, Vector3.ZERO, "CapS")
	LowPoly.box(mb_root, Vector3(2.8, 4.2, 6.2), Vector3(-12.2, -2.1, 0.0), st_col.darkened(0.18), Vector3.ZERO, "AbutW")
	LowPoly.box(mb_root, Vector3(2.8, 4.2, 6.2), Vector3(12.2, -2.1, 0.0), st_col.darkened(0.18), Vector3.ZERO, "AbutE")

	# 2. Chisumle Glacial River (strictly downhill: z = -160 -> z = +1080, rushing beneath Chisumle Bridge!)
	_build_river_ribbon("ChisumleRiver", -160.0, 1080.0, 12.5, func(z: float) -> Vector2:
		return Vector2(_hanle_terrain.chisumle_river_x(z), _hanle_terrain.chisumle_river_y(z) - 0.30)
	, mat)

	# 3. Demchok / Indus Frontier River (strictly downhill: z = +880 -> z = -980)
	_build_river_ribbon("DemchokIndusRiver", -980.0, 880.0, 14.0, func(z: float) -> Vector2:
		return Vector2(_hanle_terrain.demchok_river_x(z), _hanle_terrain.demchok_river_y(z) - 0.25)
	, mat)


func _build_river_ribbon(node_name: String, z_min: float, z_max: float, half_w: float, sampler: Callable, mat: Material) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var step := 10.0
	var z := z_min
	var prev_l := Vector3.ZERO
	var prev_r := Vector3.ZERO
	var prev_v := 0.0
	var have := false
	while z <= z_max + 0.1:
		var sample_v: Vector2 = sampler.call(z)
		var cx: float = sample_v.x
		var y: float = sample_v.y
		var l := Vector3(cx - half_w, y, z)
		var r := Vector3(cx + half_w, y, z)
		var v := z * 0.045
		if have:
			_add_water_tri(st, prev_l, prev_r, l, Vector2(0.0, prev_v), Vector2(1.0, prev_v), Vector2(0.0, v))
			_add_water_tri(st, prev_r, r, l, Vector2(1.0, prev_v), Vector2(1.0, v), Vector2(0.0, v))
		prev_l = l
		prev_r = r
		prev_v = v
		have = true
		z += step
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func _add_water_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, ua: Vector2, ub: Vector2, uc: Vector2) -> void:
	st.set_normal(Vector3.UP)
	st.set_uv(ua)
	st.add_vertex(a)
	st.set_normal(Vector3.UP)
	st.set_uv(ub)
	st.add_vertex(b)
	st.set_normal(Vector3.UP)
	st.set_uv(uc)
	st.add_vertex(c)


# ---------------------------------------------------------------------------
# 4. Chisumle High-Altitude Steel Arch Bridge (72 m drivable span!)
# ---------------------------------------------------------------------------

func _build_chisumle_bridge() -> void:
	var root := Node3D.new()
	root.name = "ChisumleSteelBridge"
	root.position = Vector3(HanleTerrain.POS_CHISUMLE.x, HanleTerrain.BRIDGE_DECK_Y, HanleTerrain.POS_CHISUMLE.y)
	# Align bridge local +Z along BRIDGE_DIR (ENE)!
	root.rotation.y = atan2(HanleTerrain.BRIDGE_DIR.x, HanleTerrain.BRIDGE_DIR.y)
	add_child(root)
	_reserve(HanleTerrain.POS_CHISUMLE.x, HanleTerrain.POS_CHISUMLE.y, 44.0)

	var span := HanleTerrain.BRIDGE_HALF_LEN * 2.0 # 72 m
	var deck_w := HanleTerrain.BRIDGE_HALF_W * 2.0 # 7.2 m
	var red_steel := Color(0.74, 0.22, 0.18)
	var dark_steel := Color(0.24, 0.27, 0.32)
	var deck_col := Color(0.26, 0.28, 0.32)
	var conc := Color(0.68, 0.65, 0.58)
	var stripe_y := Color(0.95, 0.78, 0.22)

	# Solid drivable roadway deck + smooth approach ramps + guardrails
	LowPoly.box(root, Vector3(deck_w, 0.55, span + 6.0), Vector3(0.0, -0.25, 0.0), deck_col, Vector3.ZERO, "BridgeDeck")
	LowPoly.static_box(root, Vector3(deck_w, 0.65, span + 8.0), Vector3(0.0, -0.28, 0.0), "DeckCol")
	# Center BRO yellow road stripe across the bridge
	LowPoly.box(root, Vector3(0.18, 0.03, span + 2.0), Vector3(0.0, 0.04, 0.0), stripe_y, Vector3.ZERO, "DeckStripe")

	# Concrete bridge abutments plunging deep into both gorge banks
	for end_s: float in [-1.0, 1.0]:
		LowPoly.box(root, Vector3(deck_w + 2.4, 24.0, 7.5), Vector3(0.0, -12.0, end_s * (span * 0.5 + 1.5)), conc, Vector3.ZERO, "Abutment")

	# Twin bold parabolic red steel arches + vertical steel hangers + overhead cross-bracing!
	var segs := 14
	var arch_h := 12.8
	for side: float in [-1.0, 1.0]:
		var sx := side * (deck_w * 0.5 + 0.25)
		# Guardrail + collision wall so bike never falls off bridge!
		LowPoly.box(root, Vector3(0.22, 1.05, span + 2.0), Vector3(sx, 0.55, 0.0), dark_steel, Vector3.ZERO, "GuardRail")
		LowPoly.static_box(root, Vector3(0.45, 1.4, span + 2.0), Vector3(sx, 0.75, 0.0), "GuardCol")
		for i: int in range(segs):
			var t0 := -1.0 + 2.0 * float(i) / float(segs)
			var t1 := -1.0 + 2.0 * float(i + 1) / float(segs)
			var z0 := t0 * (span * 0.5)
			var z1 := t1 * (span * 0.5)
			var y0 := (1.0 - t0 * t0) * arch_h
			var y1 := (1.0 - t1 * t1) * arch_h
			var a := Vector3(sx, y0, z0)
			var b := Vector3(sx, y1, z1)
			var seg_len := a.distance_to(b)
			var mid := (a + b) * 0.5
			var pitch := -atan2(y1 - y0, z1 - z0)
			LowPoly.box(root, Vector3(0.58, 0.68, seg_len + 0.25), mid, red_steel, Vector3(pitch, 0.0, 0.0), "ArchRib")
			if i > 0:
				var hz := z0
				var hy := y0
				LowPoly.cylinder(root, 0.11, hy, Vector3(sx, hy * 0.5, hz), dark_steel, Vector3.ZERO, 6, "Hanger")
				if side < 0.0 and hy > 5.2:
					# Overhead portal cross-beam tying the twin red arches together!
					LowPoly.box(root, Vector3(deck_w + 0.6, 0.36, 0.36), Vector3(0.0, hy, hz), red_steel.darkened(0.08), Vector3.ZERO, "CrossBeam")

	# Festive Tibetan prayer flags draped from the twin bridge arches!
	LowPoly.prayer_flags(root, Vector3(-deck_w * 0.5, 5.5, -span * 0.32), Vector3(deck_w * 0.5, 5.5, -span * 0.32), 14, 0.65, "BridgeFlagsW")
	LowPoly.prayer_flags(root, Vector3(-deck_w * 0.5, 5.5, span * 0.32), Vector3(deck_w * 0.5, 5.5, span * 0.32), 14, 0.65, "BridgeFlagsE")


# ---------------------------------------------------------------------------
# 1. Hanle Base Village, Tea House, MACE 21m Telescope, IAO & Hanle Monastery
# ---------------------------------------------------------------------------

func _build_hanle_village_and_tea_house() -> void:
	var vc := HanleTerrain.POS_HANLE
	_reserve(vc.x, vc.y, 46.0)

	# Festive prayer-flag gateway welcoming the rider into Hanle Village!
	var gw_pos := Vector3(vc.x - 24.0, 0.0, vc.y - 20.0)
	var gw_l := Vector3(gw_pos.x - 5.2, get_terrain_height(gw_pos.x - 5.2, gw_pos.z + 4.0), gw_pos.z + 4.0)
	var gw_r := Vector3(gw_pos.x + 5.2, get_terrain_height(gw_pos.x + 5.2, gw_pos.z - 4.0), gw_pos.z - 4.0)
	LowPoly.cylinder(self, 0.11, 5.6, gw_l + Vector3(0.0, 2.7, 0.0), Color(0.46, 0.34, 0.22), Vector3.ZERO, 8, "GatePostL")
	LowPoly.cylinder(self, 0.11, 5.6, gw_r + Vector3(0.0, 2.7, 0.0), Color(0.46, 0.34, 0.22), Vector3.ZERO, 8, "GatePostR")
	LowPoly.prayer_flags(self, gw_l + Vector3(0.0, 5.2, 0.0), gw_r + Vector3(0.0, 5.2, 0.0), 18, 0.85, "HanleGatewayFlags")

	# Cozy Ladakhi storybook homes angled inward so their Rabsal bay windows & porticos welcome riders!
	var houses: Array[Array] = [
		[vc.x + 22.0, vc.y - 14.0, -2.25, 1.08, Color(0.95, 0.93, 0.87)],
		[vc.x + 36.0, vc.y - 24.0, -2.65, 0.98, Color(0.92, 0.87, 0.78)],
		[vc.x + 32.0, vc.y + 8.0, -1.85, 1.04, Color(0.94, 0.91, 0.85)],
		[vc.x + 18.0, vc.y + 24.0, -2.35, 0.94, Color(0.90, 0.85, 0.76)],
		[vc.x - 24.0, vc.y + 18.0, 2.55, 0.96, Color(0.94, 0.91, 0.84)],
		[vc.x + 48.0, vc.y - 6.0, -2.05, 1.10, Color(0.93, 0.89, 0.81)],
	]
	for h_spec: Array in houses:
		_place_ladakhi_house(float(h_spec[0]), float(h_spec[1]), float(h_spec[2]), float(h_spec[3]), h_spec[4] as Color)

	# Hanle Tea House & Last Base Fuel Stop cleanly set back off the village square (>11 m road clearance!)
	var tx := vc.x + 21.0
	var tz := vc.y + 8.0
	_build_tea_house(tx, tz, -2.18, "HanleTeaHouse")

	# Village White Chorten (Stupa), Golden Prayer Wheel Shrine & authentic dry-stone Mani Walls!
	_place_chorten(vc.x + 12.0, vc.y - 24.0, 1.15, "HanleVillageStupa")
	GhibliProps.spawn_landmark(self, "prayer_wheel_shrine", Vector3(vc.x - 10.0, get_terrain_height(vc.x - 10.0, vc.y - 24.0), vc.y - 24.0), 0.35, Vector3.ONE, "HanlePrayerWheelShrine")
	GhibliProps.spawn(self, "ghibli_mani_wall", Vector3(vc.x + 2.0, get_terrain_height(vc.x + 2.0, vc.y - 30.0), vc.y - 30.0), 0.12, Vector3.ONE * 1.15, "HanleManiWallA")
	GhibliProps.spawn(self, "ghibli_mani_wall", Vector3(vc.x + 22.0, get_terrain_height(vc.x + 22.0, vc.y - 28.0), vc.y - 28.0), -0.18, Vector3.ONE * 1.1, "HanleManiWallB")

	# Lived-in hand-laid river-stone courtyard walls & cozy pillowy Ghibli shrubs framing Hanle Village!
	var stone_walls: Array[Array] = [
		[vc.x + 26.0, vc.y - 6.0, 0.65],
		[vc.x + 22.0, vc.y + 15.0, -0.45],
		[vc.x - 18.0, vc.y + 11.0, 0.35],
		[vc.x + 6.0, vc.y - 16.0, -0.55],
	]
	for w_idx: int in range(stone_walls.size()):
		var ws: Array = stone_walls[w_idx]
		var wx := float(ws[0])
		var wz := float(ws[1])
		if _distance_to_any_road(wx, wz) > 6.5:
			GhibliProps.spawn_landmark(self, "village_stone_wall", Vector3(wx, get_terrain_height(wx, wz), wz), float(ws[2]), Vector3.ONE, "HanleStoneWall_%d" % w_idx)

	var bushes: Array[Array] = [
		[vc.x - 16.0, vc.y - 26.0, 1.15],
		[vc.x + 8.0, vc.y - 19.0, 1.25],
		[vc.x + 19.0, vc.y - 6.0, 1.05],
		[vc.x + 16.0, vc.y + 14.0, 1.20],
		[vc.x - 18.0, vc.y + 15.0, 1.10],
		[vc.x - 28.0, vc.y + 24.0, 1.30],
		[vc.x + 28.0, vc.y + 18.0, 1.15],
		[vc.x - 32.0, vc.y - 24.0, 1.20],
	]
	for b_idx: int in range(bushes.size()):
		var bs: Array = bushes[b_idx]
		var bx := float(bs[0])
		var bz := float(bs[1])
		if _distance_to_any_road(bx, bz) > 6.2:
			GhibliProps.spawn_landmark(self, "village_bush", Vector3(bx, get_terrain_height(bx, bz), bz), float(b_idx) * 1.1, Vector3.ONE * float(bs[2]), "HanleBush_%d" % b_idx)

	# Rustic wooden Ghibli fences bordering Hanle's golden barley terraces (Image 1 charm!)
	var fence_runs: Array[Array] = [
		[vc.x - 18.0, vc.y - 29.0, 0.32],
		[vc.x - 14.5, vc.y - 30.2, 0.28],
		[vc.x - 22.0, vc.y + 8.0, -0.35],
		[vc.x - 25.5, vc.y + 9.4, -0.32],
		[vc.x + 25.0, vc.y + 14.0, 0.42],
		[vc.x + 28.4, vc.y + 15.6, 0.38],
	]
	for f_idx: int in range(fence_runs.size()):
		var fs: Array = fence_runs[f_idx]
		var fx := float(fs[0])
		var fz := float(fs[1])
		GhibliProps.spawn(self, "ghibli_fence", Vector3(fx, get_terrain_height(fx, fz), fz), float(fs[2]), Vector3.ONE * 1.12, "HanleFence_%d" % f_idx)

	# (Directional junction boards are now built cleanly directly by RoadJunction at both forks!)


func _place_ladakhi_house(x: float, z: float, rot: float, s: float, _wall_col: Color) -> void:
	# Hard Zone 0 invariant: NEVER place a house overlapping any road!
	if not WorldValidator.is_clear_of_roads(_roads, x, z, 9.2):
		return
	_reserve(x, z, 9.0 * s)
	var pos := Vector3(x, get_terrain_height(x, z), z)
	var house := GhibliProps.spawn_landmark(self, "ladakhi_house", pos, rot, Vector3.ONE * s, "LadakhiHouse")
	if house != null:
		LowPoly.static_box(house, Vector3(7.4, 4.4, 6.4), Vector3(0.0, 2.2, 0.55), "HouseCol")
		LowPoly.static_box(house, Vector3(2.8, 2.8, 1.6), Vector3(-1.85, 1.4, 3.65), "HousePorticoCol")
		_audited_placements.append({"name": "LadakhiHouse", "pos": pos, "min_clear": 8.5})


func _build_tea_house(x: float, z: float, rot: float, node_name: String) -> void:
	_reserve(x, z, 11.0)
	var pos := Vector3(x, get_terrain_height(x, z), z)
	var tea := GhibliProps.spawn_landmark(self, "hanle_tea_house", pos, rot, Vector3.ONE, node_name)
	if tea != null:
		var lantern := OmniLight3D.new()
		lantern.position = Vector3(0.0, 2.55, 3.6)
		lantern.light_color = Color(1.0, 0.78, 0.42)
		lantern.light_energy = 1.8
		lantern.omni_range = 11.5
		tea.add_child(lantern)
		LowPoly.static_box(tea, Vector3(9.4, 4.4, 9.2), Vector3(0.0, 2.2, 0.85), "TeaCol")
		LowPoly.static_box(tea, Vector3(3.8, 1.8, 0.9), Vector3(0.0, 0.9, 5.25), "TeaStepCol")
		_audited_placements.append({"name": node_name, "pos": pos, "min_clear": 9.5})


func _build_mace_and_observatory() -> void:
	# 1. MACE 21m Hexagonal Gamma-Ray Telescope (Asia's highest Cherenkov telescope!)
	var mp := HanleTerrain.POS_MACE
	_reserve(mp.x, mp.y, 26.0)
	var mace := GhibliProps.spawn_landmark(self, "mace_telescope", Vector3(mp.x, get_terrain_height(mp.x, mp.y), mp.y), 0.62, Vector3.ONE, "MACETelescope")
	if mace != null:
		LowPoly.static_box(mace, Vector3(20.0, 5.0, 20.0), Vector3(0.0, 2.5, 0.0), "MaceCol")
		_audited_placements.append({"name": "MACETelescope", "pos": mace.position, "min_clear": 18.0})

	# 2. Indian Astronomical Observatory (Mt. Saraswati, 4,500 m)
	var op := HanleTerrain.POS_IAO
	_reserve(op.x, op.y, 26.0)
	var obs := GhibliProps.spawn_landmark(self, "iao_observatory", Vector3(op.x, get_terrain_height(op.x, op.y), op.y), 0.45, Vector3.ONE, "Observatory")
	if obs != null:
		LowPoly.static_box(obs, Vector3(22.0, 9.0, 18.0), Vector3(0.0, 4.5, 0.0), "ObsCol")
		_audited_placements.append({"name": "Observatory", "pos": obs.position, "min_clear": 16.0})


func _build_hanle_monastery() -> void:
	var gp := HanleTerrain.POS_GOMPA
	_reserve(gp.x, gp.y, 24.0)
	var gompa := GhibliProps.spawn_landmark(self, "hanle_monastery", Vector3(gp.x, get_terrain_height(gp.x, gp.y), gp.y), -0.58, Vector3.ONE, "HanleMonastery")
	if gompa != null:
		LowPoly.prayer_flags(gompa, Vector3(-9.5, 8.6, 7.2), Vector3(9.5, 8.6, 7.2), 22, 1.1, "GompaFlags")
		LowPoly.static_box(gompa, Vector3(20.0, 10.0, 14.0), Vector3(0.0, 5.0, 0.0), "GompaCol")
		_audited_placements.append({"name": "HanleMonastery", "pos": gompa.position, "min_clear": 16.0})


# ---------------------------------------------------------------------------
# 2. Changthang Nomad Camp, 3. Norbu La Top, 4. Chisumle BRO Cafe,
# 5. Umling La Summit (19,024 ft) & 6. Demchok Border Valley
# ---------------------------------------------------------------------------

func _build_changthang_camp_and_horses() -> void:
	# Nomadic Changpa black yak-hair Rebo tent camp on the dry sunny EAST terrace overlooking Changthang Ford!
	var cp := HanleTerrain.POS_FORD + Vector2(56.0, -34.0)
	_reserve(cp.x, cp.y, 20.0)
	for t_i: int in range(3):
		var tx := cp.x + float(t_i - 1) * 9.5
		var tz := cp.y + float(t_i % 2) * 5.0
		var col := Color(0.18, 0.16, 0.15) if t_i != 1 else Color(0.76, 0.38, 0.18)
		var tent := LowPoly.tent(self, Vector3(tx, 0.0, tz), 0.4 * float(t_i), col)
		LowPoly.settle_on_terrain(tent, terrain, 0.0)
	var fp := Vector3(cp.x, get_terrain_height(cp.x, cp.y + 7.5), cp.y + 7.5)
	LowPoly.campfire(self, fp, "ChangpaCampfire")

	# Wild Himalayan Kiangs / Horses grazing near Hanle & Changthang flats!
	var horse_spots: Array[Vector2] = [
		HanleTerrain.POS_HANLE + Vector2(-42.0, -35.0),
		HanleTerrain.POS_HANLE + Vector2(-34.0, -44.0),
		HanleTerrain.POS_FORD + Vector2(36.0, -32.0),
		HanleTerrain.POS_FORD + Vector2(48.0, -24.0),
	]
	for i: int in range(horse_spots.size()):
		var hp := horse_spots[i]
		var horse: Node3D = HORSE_SCRIPT.new()
		horse.name = "ChangthangHorse_%d" % i
		horse.position = Vector3(hp.x, get_terrain_height(hp.x, hp.y), hp.y)
		horse.rotation.y = float(i) * 1.4
		add_child(horse)


func _build_norbu_la_pass() -> void:
	var np := HanleTerrain.POS_NORBU_LA
	_reserve(np.x, np.y, 24.0)
	# Iconic vast open Nurbu La Top (17,328 ft / 5,282 m) prayer-flag arch, chorten, stone cairns & BRO sign!
	_place_chorten(np.x - 12.5, np.y + 8.5, 1.05, "NurbuLaChorten")
	_place_bro_board(np.x + 11.5, np.y + 6.0, -0.65, "NURBU LA TOP\n17,328 FT (5,282 m)\nCHISUMLE 0.9 KM ->", Color(0.95, 0.78, 0.16))
	GhibliProps.spawn(self, "ghibli_cairn", Vector3(np.x - 7.5, get_terrain_height(np.x - 7.5, np.y + 2.5), np.y + 2.5), 0.4, Vector3.ONE * 1.35, "NorbuCairnL")
	GhibliProps.spawn(self, "ghibli_cairn", Vector3(np.x + 7.2, get_terrain_height(np.x + 7.2, np.y - 2.0), np.y - 2.0), 1.8, Vector3.ONE * 1.15, "NorbuCairnR")
	GhibliProps.spawn(self, "ghibli_boulder_b", Vector3(np.x - 15.0, get_terrain_height(np.x - 15.0, np.y - 6.0), np.y - 6.0), 0.7, Vector3.ONE * 2.4, "NorbuCragL")
	GhibliProps.spawn(self, "ghibli_boulder_a", Vector3(np.x + 14.5, get_terrain_height(np.x + 14.5, np.y + 10.0), np.y + 10.0), 2.1, Vector3.ONE * 2.1, "NorbuCragR")
	var p_l := Vector3(np.x - 9.5, get_terrain_height(np.x - 9.5, np.y + 8.5), np.y + 8.5)
	var p_r := Vector3(np.x + 9.5, get_terrain_height(np.x + 9.5, np.y - 8.5), np.y - 8.5)
	LowPoly.cylinder(self, 0.12, 6.2, p_l + Vector3(0.0, 3.0, 0.0), Color(0.45, 0.34, 0.22), Vector3.ZERO, 8, "NorbuFlagPostL")
	LowPoly.cylinder(self, 0.12, 6.2, p_r + Vector3(0.0, 3.0, 0.0), Color(0.45, 0.34, 0.22), Vector3.ZERO, 8, "NorbuFlagPostR")
	LowPoly.prayer_flags(self, p_l + Vector3(0.0, 5.8, 0.0), p_r + Vector3(0.0, 5.8, 0.0), 22, 1.0, "NorbuLaPrayerFlags")
	_add_summit_spindrift(Vector3(np.x, get_terrain_height(np.x, np.y) + 6.0, np.y), 48.0, 90, "NorbuLaSpindrift")


func _build_chisumle_bro_cafe() -> void:
	# Cozy BRO High-Altitude Cafe & Oxygen Parlor right across Chisumle Bridge on the tarmac start!
	var bx := 136.0
	var bz := 372.0
	_reserve(bx, bz, 15.0)
	var bro_yellow := Color(0.94, 0.76, 0.18)
	var cafe := GhibliProps.spawn_landmark(self, "bro_bunker", Vector3(bx, get_terrain_height(bx, bz), bz), -0.35, Vector3.ONE, "ChisumleBROCafe")
	if cafe != null:
		LowPoly.static_box(cafe, Vector3(8.6, 3.8, 5.4), Vector3(0.0, 1.9, 0.0), "BROCafeCol")
		_audited_placements.append({"name": "ChisumleBROCafe", "pos": cafe.position, "min_clear": 11.0})
	_place_bro_board(bx - 12.0, bz + 8.5, -0.35, "CHISUMLE 4,550 m\nBRO CAFE & OXYGEN\nUMLING LA 0.9 KM ->", bro_yellow)


func _build_umling_la_summit() -> void:
	# THE CROWN JEWEL: Umling La Summit (19,024 ft / 5,798 m — World's Highest Motorable Pass!)
	var up := HanleTerrain.POS_UMLING_LA
	_reserve(up.x, up.y, 28.0)
	var uy := get_terrain_height(up.x, up.y)

	# 1. Iconic Bright Yellow-and-Black BRO "UMLING LA 19,024 FT" Monument Board!
	_place_bro_board(up.x - 2.0, up.y - 12.0, 0.15, "UMLING LA PASS\n19,024 FT (5,798 m)\nHIGHEST MOTORABLE PASS", Color(0.98, 0.80, 0.12), 1.45)

	# 2. Towering White Summit Chorten (Stupa), Mani Wall & Biker Stone Cairns
	_place_chorten(up.x + 12.5, up.y - 10.0, 1.35, "UmlingLaSummitStupa")
	GhibliProps.spawn(self, "ghibli_cairn", Vector3(up.x - 8.5, get_terrain_height(up.x - 8.5, up.y - 7.0), up.y - 7.0), 0.6, Vector3.ONE * 1.45, "UmlingCairnA")
	GhibliProps.spawn(self, "ghibli_cairn", Vector3(up.x + 6.5, get_terrain_height(up.x + 6.5, up.y - 14.5), up.y - 14.5), 2.2, Vector3.ONE * 1.25, "UmlingCairnB")
	GhibliProps.spawn(self, "ghibli_boulder_b", Vector3(up.x - 16.0, get_terrain_height(up.x - 16.0, up.y - 14.0), up.y - 14.0), 0.3, Vector3.ONE * 2.6, "UmlingCragL")
	GhibliProps.spawn(self, "ghibli_boulder_a", Vector3(up.x + 21.0, get_terrain_height(up.x + 21.0, up.y - 8.0), up.y - 8.0), 1.4, Vector3.ONE * 2.4, "UmlingCragR")

	# 3. BRO Stone Summit Coffee & Oxygen Bunker
	var bunker := GhibliProps.spawn_landmark(self, "bro_bunker", Vector3(up.x + 15.0, get_terrain_height(up.x + 15.0, up.y + 9.0), up.y + 9.0), -0.8, Vector3.ONE * 0.92, "UmlingLaCoffeeBunker")
	if bunker != null:
		LowPoly.static_box(bunker, Vector3(8.2, 3.6, 5.2), Vector3(0.0, 1.8, 0.0), "BunkerCol")

	# 4. Grand Radiating Canopy of Tibetan Prayer Flags crowning the 19,024 ft ridge!
	var center_pole := Vector3(up.x + 4.0, uy, up.y - 12.0)
	LowPoly.cylinder(self, 0.15, 8.2, center_pole + Vector3(0.0, 4.0, 0.0), Color(0.42, 0.32, 0.22), Vector3.ZERO, 8, "SummitFlagMast")
	for f_i: int in range(5):
		var fa := TAU * float(f_i) / 5.0 + 0.3
		var ax := center_pole.x + cos(fa) * 14.0
		var az := center_pole.z + sin(fa) * 14.0
		var anchor := Vector3(ax, get_terrain_height(ax, az) + 1.8, az)
		LowPoly.prayer_flags(self, center_pole + Vector3(0.0, 7.8, 0.0), anchor, 16, 0.85, "SummitFlags_%d" % f_i)
	_add_summit_spindrift(Vector3(up.x, uy + 8.0, up.y), 68.0, 180, "UmlingLaSpindrift")


func _add_summit_spindrift(center: Vector3, box_radius: float, count: int, node_name: String) -> void:
	# High-altitude Himalayan wind-blown snow flurries swirling over Norbu La & Umling La!
	var gpu := GPUParticles3D.new()
	gpu.name = node_name
	gpu.position = center
	gpu.amount = count
	gpu.lifetime = 5.5
	gpu.preprocess = 3.0
	gpu.visibility_aabb = AABB(Vector3(-box_radius, -14.0, -box_radius), Vector3(box_radius * 2.0, 28.0, box_radius * 2.0))
	var proc := ParticleProcessMaterial.new()
	proc.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	proc.emission_box_extents = Vector3(box_radius, 10.0, box_radius)
	proc.direction = Vector3(1.0, -0.22, 0.35).normalized()
	proc.spread = 18.0
	proc.initial_velocity_min = 4.5
	proc.initial_velocity_max = 9.5
	proc.gravity = Vector3(0.0, -0.65, 0.0)
	proc.scale_min = 0.08
	proc.scale_max = 0.20
	gpu.process_material = proc
	var flake := QuadMesh.new()
	flake.size = Vector2(0.32, 0.32)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.97, 0.99, 1.0, 0.72)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	flake.material = fmat
	gpu.draw_pass_1 = flake
	add_child(gpu)


func _build_demchok_valley() -> void:
	var dp := HanleTerrain.POS_DEMCHOK
	_reserve(dp.x, dp.y, 44.0)

	# Festive Tibetan-Ladakhi Demchok Frontier Welcome Archway centered cleanly over the BRO tarmac
	var gx := dp.x - 32.0
	var gz := dp.y - 6.2
	var gy := get_terrain_height(gx, gz)
	GhibliProps.spawn_landmark(self, "demchok_gate", Vector3(gx, gy, gz), 0.0, Vector3.ONE, "DemchokWelcomeGate")

	# Serene Demchok Ladakhi border village homes angled inward toward the frontier lane!
	var homes: Array[Array] = [
		[dp.x + 12.0, dp.y - 18.0, 0.12, 1.04, Color(0.95, 0.92, 0.86)],
		[dp.x + 26.0, dp.y - 10.0, -0.42, 0.96, Color(0.92, 0.87, 0.78)],
		[dp.x + 22.0, dp.y + 14.0, 2.85, 1.04, Color(0.94, 0.90, 0.84)],
		[dp.x + 8.0, dp.y + 22.0, -2.95, 0.94, Color(0.91, 0.86, 0.78)],
	]
	for h_spec: Array in homes:
		_place_ladakhi_house(float(h_spec[0]), float(h_spec[1]), float(h_spec[2]), float(h_spec[3]), h_spec[4] as Color)
	GhibliProps.spawn_landmark(self, "prayer_wheel_shrine", Vector3(dp.x - 12.0, get_terrain_height(dp.x - 12.0, dp.y - 18.0), dp.y - 18.0), 0.25, Vector3.ONE, "DemchokPrayerWheel")
	GhibliProps.spawn_landmark(self, "village_stone_wall", Vector3(dp.x + 4.0, get_terrain_height(dp.x + 4.0, dp.y - 12.0), dp.y - 12.0), 0.18, Vector3.ONE, "DemchokStoneWallA")
	GhibliProps.spawn_landmark(self, "village_stone_wall", Vector3(dp.x + 15.0, get_terrain_height(dp.x + 15.0, dp.y + 12.0), dp.y + 12.0), -0.15, Vector3.ONE, "DemchokStoneWallB")
	for d_b: Array in [[dp.x - 6.0, dp.y - 14.0], [dp.x + 20.0, dp.y - 16.0], [dp.x + 16.0, dp.y + 20.0], [dp.x - 8.0, dp.y + 18.0]]:
		GhibliProps.spawn_landmark(self, "village_bush", Vector3(float(d_b[0]), get_terrain_height(float(d_b[0]), float(d_b[1])), float(d_b[1])), 0.7, Vector3.ONE * 1.2, "DemchokBush")

	# Cozy Riverside Hot-Spring Camp Meadow on the southern terrace of Demchok!
	var camp_c := Vector2(dp.x + 8.0, dp.y + 42.0)
	_reserve(camp_c.x, camp_c.y, 18.0)
	var t1 := LowPoly.tent(self, Vector3(camp_c.x - 5.0, 0.0, camp_c.y), 0.3, Color(0.22, 0.50, 0.48))
	LowPoly.settle_on_terrain(t1, terrain, 0.0)
	var t2 := LowPoly.tent(self, Vector3(camp_c.x + 5.5, 0.0, camp_c.y + 3.0), -0.45, Color(0.84, 0.42, 0.20))
	LowPoly.settle_on_terrain(t2, terrain, 0.0)
	LowPoly.campfire(self, Vector3(camp_c.x, get_terrain_height(camp_c.x, camp_c.y + 5.5), camp_c.y + 5.5), "DemchokCampfire")
	GhibliProps.spawn(self, "ghibli_mani_wall", Vector3(dp.x - 20.0, get_terrain_height(dp.x - 20.0, dp.y - 16.0), dp.y - 16.0), 0.12, Vector3.ONE * 1.15, "DemchokManiWall")
	GhibliProps.spawn(self, "ghibli_fence", Vector3(dp.x + 2.0, get_terrain_height(dp.x + 2.0, dp.y + 30.0), dp.y + 30.0), 0.18, Vector3.ONE * 1.15, "DemchokFenceA")
	GhibliProps.spawn(self, "ghibli_fence", Vector3(dp.x + 6.0, get_terrain_height(dp.x + 6.0, dp.y + 30.8), dp.y + 30.8), 0.15, Vector3.ONE * 1.15, "DemchokFenceB")
	GhibliProps.spawn(self, "ghibli_boulder_a", Vector3(dp.x + 34.0, get_terrain_height(dp.x + 34.0, dp.y + 32.0), dp.y + 32.0), 0.8, Vector3.ONE * 2.2, "DemchokRiverBoulderA")
	GhibliProps.spawn(self, "ghibli_boulder_b", Vector3(dp.x - 14.0, get_terrain_height(dp.x - 14.0, dp.y + 36.0), dp.y + 36.0), 1.9, Vector3.ONE * 2.0, "DemchokRiverBoulderB")
	_place_bro_board(dp.x - 16.0, dp.y + 10.0, 0.25, "DEMCHOK VALLEY\n4,200 m  ·  LAC FRONTIER\nRIVERSIDE CAMP", Color(0.95, 0.78, 0.16))


func _place_chorten(x: float, z: float, s: float, node_name: String) -> void:
	_reserve(x, z, 5.5 * s)
	var pos := Vector3(x, get_terrain_height(x, z), z)
	var stupa := GhibliProps.spawn(self, "ghibli_chorten", pos, 0.0, Vector3.ONE * s, node_name)
	if stupa != null:
		LowPoly.static_box(stupa, Vector3(3.6, 5.8, 3.6), Vector3(0.0, 2.9, 0.0), "ChortenCol")


func _place_bro_board(x: float, z: float, yaw: float, label_text: String, bg_col: Color, s: float = 1.0) -> void:
	var root := Node3D.new()
	root.name = "BROSign"
	root.position = Vector3(x, get_terrain_height(x, z), z)
	root.rotation.y = yaw
	root.scale = Vector3.ONE * s
	add_child(root)
	var post_col := Color(0.24, 0.26, 0.30)
	LowPoly.cylinder(root, 0.09, 2.8, Vector3(-1.35, 1.35, 0.0), post_col, Vector3.ZERO, 8, "PostL")
	LowPoly.cylinder(root, 0.09, 2.8, Vector3(1.35, 1.35, 0.0), post_col, Vector3.ZERO, 8, "PostR")
	LowPoly.box(root, Vector3(3.4, 1.9, 0.16), Vector3(0.0, 2.45, 0.0), bg_col, Vector3.ZERO, "Board")
	LowPoly.box(root, Vector3(3.55, 0.16, 0.20), Vector3(0.0, 3.42, 0.0), post_col, Vector3.ZERO, "TopTrim")
	var lbl := Label3D.new()
	lbl.text = label_text
	lbl.font_size = 42
	lbl.pixel_size = 0.0082
	lbl.modulate = Color(0.10, 0.10, 0.12)
	lbl.outline_size = 4
	lbl.outline_modulate = Color(1.0, 0.96, 0.84)
	lbl.position = Vector3(0.0, 2.45, 0.10)
	root.add_child(lbl)
	var lbl_back := lbl.duplicate() as Label3D
	lbl_back.position = Vector3(0.0, 2.45, -0.10)
	lbl_back.rotation.y = PI
	root.add_child(lbl_back)


# ---------------------------------------------------------------------------
# Authentic Oasis-Only Flora (Hanle & Demchok Oases + Sparse Changthang Scrub)
# ---------------------------------------------------------------------------

func _scatter_oasis_flora() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7731

	# Sheltered Blender-sculpted Ghibli poplars & willows strictly inside Hanle & Demchok village oases!
	var tree_spots: Array[Vector2] = [
		HanleTerrain.POS_HANLE + Vector2(-18.0, -28.0),
		HanleTerrain.POS_HANLE + Vector2(28.0, -32.0),
		HanleTerrain.POS_HANLE + Vector2(46.0, 10.0),
		HanleTerrain.POS_HANLE + Vector2(22.0, 36.0),
		HanleTerrain.POS_HANLE + Vector2(-34.0, 12.0),
		HanleTerrain.POS_HANLE + Vector2(-12.0, 34.0),
		HanleTerrain.POS_HANLE + Vector2(36.0, -14.0),
		HanleTerrain.POS_HANLE + Vector2(-38.0, -18.0),
		HanleTerrain.POS_DEMCHOK + Vector2(-8.0, -24.0),
		HanleTerrain.POS_DEMCHOK + Vector2(30.0, -20.0),
		HanleTerrain.POS_DEMCHOK + Vector2(26.0, 28.0),
		HanleTerrain.POS_DEMCHOK + Vector2(-6.0, 32.0),
		HanleTerrain.POS_DEMCHOK + Vector2(38.0, 6.0),
		HanleTerrain.POS_DEMCHOK + Vector2(-22.0, 22.0),
	]
	for i: int in range(tree_spots.size()):
		var tp := tree_spots[i]
		if _is_open_ground(tp.x, tp.y, 5.5):
			var y := get_terrain_height(tp.x, tp.y)
			var prop_id := "ghibli_poplar" if i % 2 == 0 else "ghibli_willow"
			var sc := rng.randf_range(0.95, 1.38)
			GhibliProps.spawn(self, prop_id, Vector3(tp.x, y, tp.y), rng.randf() * TAU, Vector3.ONE * sc, "OasisTree_%d" % i)

	# Sculpted hero Ghibli boulder clusters anchoring key landmarks & Chisumle Bridge abutments!
	var hero_boulders: Array[Array] = [
		[HanleTerrain.POS_HANLE.x - 28.0, HanleTerrain.POS_HANLE.y - 34.0, "ghibli_boulder_a", 1.8],
		[HanleTerrain.POS_HANLE.x + 32.0, HanleTerrain.POS_HANLE.y + 24.0, "ghibli_boulder_b", 1.6],
		[HanleTerrain.POS_GOMPA.x - 16.0, HanleTerrain.POS_GOMPA.y + 18.0, "ghibli_boulder_b", 2.3],
		[HanleTerrain.POS_GOMPA.x + 20.0, HanleTerrain.POS_GOMPA.y + 12.0, "ghibli_boulder_a", 2.0],
		[HanleTerrain.POS_CHISUMLE.x - 42.0, HanleTerrain.POS_CHISUMLE.y + 32.0, "ghibli_boulder_b", 2.4],
		[HanleTerrain.POS_CHISUMLE.x - 34.0, HanleTerrain.POS_CHISUMLE.y - 12.0, "ghibli_boulder_a", 2.2],
		[HanleTerrain.POS_CHISUMLE.x + 38.0, HanleTerrain.POS_CHISUMLE.y + 4.0, "ghibli_boulder_b", 2.6],
		[HanleTerrain.POS_CHISUMLE.x + 42.0, HanleTerrain.POS_CHISUMLE.y - 24.0, "ghibli_boulder_a", 2.5],
		[HanleTerrain.POS_FORD.x - 26.0, HanleTerrain.POS_FORD.y + 18.0, "ghibli_boulder_a", 2.1],
		[HanleTerrain.POS_FORD.x + 28.0, HanleTerrain.POS_FORD.y - 22.0, "ghibli_boulder_b", 2.2],
	]
	for b_idx: int in range(hero_boulders.size()):
		var hb: Array = hero_boulders[b_idx]
		var bx := float(hb[0])
		var bz := float(hb[1])
		GhibliProps.spawn(self, String(hb[2]), Vector3(bx, get_terrain_height(bx, bz), bz), rng.randf() * TAU, Vector3.ONE * float(hb[3]), "HeroBoulder_%d" % b_idx)

	# 1. Compact terraced golden barley patches STRICTLY nestled beside Hanle & Demchok village rivers!
	var barley_mesh := LowPoly.ghibli_barley_clump_mesh()
	var barley_mat := _make_foliage_material(1.85, 0.26, Color(0.62, 0.44, 0.15), Color(1.06, 0.92, 0.42), Color(1.14, 1.08, 0.72), Color(0.44, 0.46, 0.56), false)
	var b_pal: Array[Color] = [Color(0.92, 0.74, 0.24), Color(0.86, 0.67, 0.20), Color(0.95, 0.80, 0.32)]
	var b_plots: Array[Array] = [
		[HanleTerrain.POS_HANLE.x - 40.0, HanleTerrain.POS_HANLE.y - 4.0, 16.0, 18.0, 0.15, 720],
		[HanleTerrain.POS_HANLE.x + 48.0, HanleTerrain.POS_HANLE.y + 18.0, 15.0, 14.0, -0.20, 620],
		[HanleTerrain.POS_DEMCHOK.x + 2.0, HanleTerrain.POS_DEMCHOK.y - 34.0, 14.0, 14.0, 0.12, 540],
	]
	var bt: Array[Transform3D] = []
	var bc: Array[Color] = []
	for pl: Array in b_plots:
		var cx: float = float(pl[0])
		var cz: float = float(pl[1])
		var hw: float = float(pl[2])
		var hd: float = float(pl[3])
		var yaw: float = float(pl[4])
		var n: int = int(pl[5])
		var placed := 0
		var tries := 0
		while placed < n and tries < n * 4:
			tries += 1
			var lx := rng.randf_range(-hw, hw)
			var lz := rng.randf_range(-hd, hd)
			if pow(absf(lx / hw), 2.8) + pow(absf(lz / hd), 2.8) > rng.randf_range(0.76, 1.02):
				continue
			var x := cx + lx * cos(yaw) - lz * sin(yaw)
			var z := cz + lx * sin(yaw) + lz * cos(yaw)
			if not _is_open_ground(x, z, 4.5):
				continue
			var y := get_terrain_height(x, z)
			var s := rng.randf_range(0.86, 1.28)
			bt.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, y - 0.04, z)))
			bc.append(b_pal[rng.randi() % b_pal.size()])
			placed += 1
	_commit_foliage_multimesh(barley_mesh, barley_mat, bt, bc, "OasisGoldenBarley")

	# 2. Lush emerald swaying meadow grass tucked into Hanle & Demchok river oases!
	var grass_mesh := LowPoly.ghibli_grass_clump_mesh()
	var grass_mat := _make_foliage_material(2.15, 0.22, Color(0.24, 0.44, 0.36), Color(0.94, 1.02, 0.56), Color(1.12, 1.12, 0.76), Color(0.22, 0.48, 0.68), false)
	var g_pal: Array[Color] = [Color(0.38, 0.62, 0.24), Color(0.46, 0.68, 0.25), Color(0.32, 0.56, 0.24)]
	var gt: Array[Transform3D] = []
	var gc: Array[Color] = []
	var oases: Array[Array] = [
		[HanleTerrain.POS_HANLE + Vector2(-18.0, 0.0), 82.0, 2600],
		[HanleTerrain.POS_DEMCHOK + Vector2(12.0, 12.0), 74.0, 2100],
	]
	for oz: Array in oases:
		var c2: Vector2 = oz[0] as Vector2
		var rad: float = float(oz[1])
		var n: int = int(oz[2])
		var placed := 0
		var tries := 0
		while placed < n and tries < n * 4:
			tries += 1
			var ang := rng.randf() * TAU
			var r := sqrt(rng.randf()) * rad
			var x := c2.x + cos(ang) * r
			var z := c2.y + sin(ang) * r
			if not _is_open_ground(x, z, 3.6):
				continue
			var y := get_terrain_height(x, z)
			var s := rng.randf_range(0.76, 1.32)
			gt.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, y - 0.04, z)))
			gc.append(g_pal[rng.randi() % g_pal.size()])
			placed += 1
	_commit_foliage_multimesh(grass_mesh, grass_mat, gt, gc, "OasisMeadowGrass")

	# 3. Sparse authentic dry golden-olive Changthang steppe scrub across the wide desert!
	var scrub_mat := _make_foliage_material(1.7, 0.13, Color(0.56, 0.48, 0.28), Color(1.12, 1.02, 0.68), Color(1.08, 1.02, 0.74), Color(0.44, 0.52, 0.66), false)
	var s_pal: Array[Color] = [Color(0.74, 0.66, 0.34), Color(0.62, 0.62, 0.32), Color(0.80, 0.68, 0.38)]
	var st_arr: Array[Transform3D] = []
	var sc_arr: Array[Color] = []
	var tries_s := 0
	while st_arr.size() < 2400 and tries_s < 9000:
		tries_s += 1
		var x := rng.randf_range(-1650.0, 1750.0)
		var z := rng.randf_range(-800.0, 780.0)
		var y := get_terrain_height(x, z)
		if y > 55.0 or not _is_open_ground(x, z, 5.2):
			continue
		var s := rng.randf_range(0.52, 0.96)
		st_arr.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s * 0.72, s)), Vector3(x, y - 0.03, z)))
		sc_arr.append(s_pal[rng.randi() % s_pal.size()])
	_commit_foliage_multimesh(grass_mesh, scrub_mat, st_arr, sc_arr, "ChangthangDesertScrub")

	# 4. Delicate alpine wildflowers tucked in the Hanle & Demchok oases
	var fl_mesh := LowPoly.ghibli_wildflower_clump_mesh()
	var fl_mat := _make_foliage_material(2.2, 0.18, Color(0.88, 0.88, 0.88), Color(1.10, 1.08, 1.04), Color(1.06, 1.06, 1.02), Color(0.46, 0.56, 0.74), true)
	var fl_pal: Array[Color] = [Color(1.0, 0.98, 0.92), Color(1.0, 0.86, 0.24), Color(0.94, 0.36, 0.34), Color(0.76, 0.56, 0.96)]
	var ft: Array[Transform3D] = []
	var fc: Array[Color] = []
	for fz: Array in [[HanleTerrain.POS_HANLE, 55.0, 260], [HanleTerrain.POS_DEMCHOK, 48.0, 200]]:
		var c2: Vector2 = fz[0] as Vector2
		var rad: float = float(fz[1])
		var n: int = int(fz[2])
		var placed := 0
		var tries := 0
		while placed < n and tries < n * 4:
			tries += 1
			var ang := rng.randf() * TAU
			var r := sqrt(rng.randf()) * rad
			var x := c2.x + cos(ang) * r
			var z := c2.y + sin(ang) * r
			if not _is_open_ground(x, z, 3.8):
				continue
			var y := get_terrain_height(x, z)
			var s := rng.randf_range(0.85, 1.35)
			ft.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s, s, s)), Vector3(x, y - 0.02, z)))
			fc.append(fl_pal[rng.randi() % fl_pal.size()])
			placed += 1
	_commit_foliage_multimesh(fl_mesh, fl_mat, ft, fc, "OasisWildflowers")


func _make_foliage_material(
	wind_speed: float, wind_strength: float,
	root_tint: Color, tip_tint: Color, crest_glow: Color, shadow_tint: Color,
	is_flower: bool = false
) -> Material:
	var sh := load("res://Scripts/Shaders/grass_sway.gdshader")
	if sh is Shader:
		var sm := ShaderMaterial.new()
		sm.shader = sh as Shader
		sm.set_shader_parameter("wind_speed", wind_speed)
		sm.set_shader_parameter("wind_strength", wind_strength)
		sm.set_shader_parameter("root_tint", root_tint)
		sm.set_shader_parameter("tip_tint", tip_tint)
		sm.set_shader_parameter("crest_glow", crest_glow)
		sm.set_shader_parameter("shadow_tint", shadow_tint)
		sm.set_shader_parameter("is_flower_clump", is_flower)
		sm.set_shader_parameter("snow_cover", snow_cover)
		_foliage_mats.append(sm)
		return sm
	var std := StandardMaterial3D.new()
	std.vertex_color_use_as_albedo = true
	std.cull_mode = BaseMaterial3D.CULL_DISABLED
	return std


func _commit_foliage_multimesh(mesh: ArrayMesh, mat: Material, transforms: Array[Transform3D], colors: Array[Color], node_name: String) -> void:
	if transforms.is_empty():
		return
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _scatter_changthang_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var palette: Array[Color] = [
		Color(0.76, 0.56, 0.36),
		Color(0.64, 0.46, 0.32),
		Color(0.50, 0.48, 0.54),
		Color(0.82, 0.68, 0.46),
	]
	var mesh: ArrayMesh = LowPoly.faceted_rock_mesh(0)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = Color(0.76, 0.62, 0.46)
	mat.roughness = 0.96
	mat.specular_mode = BaseMaterial3D.SPECULAR_DISABLED

	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = mesh
	var transforms: Array[Transform3D] = []
	var colors: Array[Color] = []
	var tries := 0
	while transforms.size() < 420 and tries < 2400:
		tries += 1
		var x := rng.randf_range(-1750.0, 1850.0)
		var z := rng.randf_range(-850.0, 820.0)
		if not _is_open_ground(x, z, 7.5):
			continue
		var y := get_terrain_height(x, z)
		var s := rng.randf_range(0.85, 3.4)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3(s * rng.randf_range(0.9, 1.5), s * rng.randf_range(0.45, 0.85), s * rng.randf_range(0.9, 1.4)))
		transforms.append(Transform3D(b, Vector3(x, y + s * 0.16, z)))
		colors.append(palette[rng.randi() % palette.size()])
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = "ChangthangBoulders"
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)


func _build_sky_clouds() -> void:
	sky_clouds = SkyClouds.new()
	sky_clouds.name = "SkyClouds"
	sky_clouds.bounds_half = 2400.0
	add_child(sky_clouds)
	# Float high above even Umling La Summit (y = 193.3 m)!
	sky_clouds.build(34, 275.0, 385.0, 3107)


func _build_distant_mountains() -> void:
	var backdrop := DistantHimalayas.new()
	backdrop.name = "ChangthangDistantRanges"
	add_child(backdrop)
	backdrop.build(2450.0, 9600.0, -15.0, 1.45, Color(0.80, 0.74, 0.62), Color(0.99, 0.98, 0.95), 4207)
	distant_mountains = backdrop


func _build_wildlife() -> void:
	var birds := SoaringBirds.new()
	birds.name = "SoaringBirds"
	add_child(birds)
	birds.add_bird(Vector3(HanleTerrain.POS_HANLE.x, 22.0, HanleTerrain.POS_HANLE.y), 95.0, 56.0, 0.14, 0.4)
	birds.add_bird(Vector3(HanleTerrain.POS_NORBU_LA.x, 145.0, HanleTerrain.POS_NORBU_LA.y), 110.0, 64.0, -0.11, 2.2)
	birds.add_bird(Vector3(HanleTerrain.POS_UMLING_LA.x, 215.0, HanleTerrain.POS_UMLING_LA.y), 125.0, 68.0, 0.12, 4.1)
	birds.add_bird(Vector3(HanleTerrain.POS_DEMCHOK.x, 15.0, HanleTerrain.POS_DEMCHOK.y), 90.0, 52.0, -0.14, 5.5)


func _register_points_of_interest() -> void:
	var tea_pos := Vector3(HanleTerrain.POS_HANLE.x + 14.0, get_terrain_height(HanleTerrain.POS_HANLE.x + 14.0, HanleTerrain.POS_HANLE.y + 5.0), HanleTerrain.POS_HANLE.y + 5.0)
	_refuel_spots.append({
		"id": "hanle_tea_house",
		"name": "Hanle Tea House",
		"position": tea_pos,
		"radius": 13.5,
		"prompt": "E  ·  refuel & chai at Hanle Tea House",
		"toast": "Tank filled  ·  warm chai for the high passes!",
	})

	var bro_pos := Vector3(136.0, get_terrain_height(136.0, 372.0), 372.0)
	_refuel_spots.append({
		"id": "chisumle_bro_cafe",
		"name": "Chisumle BRO Cafe",
		"position": bro_pos,
		"radius": 13.5,
		"prompt": "E  ·  refuel & oxygen check at BRO Cafe",
		"toast": "Tank topped up  ·  ready for Umling La (19,024 ft)!",
	})

	var umling_pos := Vector3(HanleTerrain.POS_UMLING_LA.x, get_terrain_height(HanleTerrain.POS_UMLING_LA.x, HanleTerrain.POS_UMLING_LA.y), HanleTerrain.POS_UMLING_LA.y)
	var demchok_camp := Vector3(HanleTerrain.POS_DEMCHOK.x + 8.0, get_terrain_height(HanleTerrain.POS_DEMCHOK.x + 8.0, HanleTerrain.POS_DEMCHOK.y + 42.0), HanleTerrain.POS_DEMCHOK.y + 42.0)
	var ford_camp := Vector3(HanleTerrain.POS_FORD.x + 56.0, get_terrain_height(HanleTerrain.POS_FORD.x + 56.0, HanleTerrain.POS_FORD.y - 34.0), HanleTerrain.POS_FORD.y - 34.0)

	_camp_spots.append({"id": "changpa_camp", "name": "Changthang Nomad Camp", "position": ford_camp, "radius": 18.0, "view_target": umling_pos})
	_camp_spots.append({"id": "demchok_camp", "name": "Demchok Riverside Camp", "position": demchok_camp, "radius": 20.0, "view_target": umling_pos})

	_landmarks.append({"id": "hanle_village", "name": "Hanle Village (4,290 m)", "position": tea_pos})
	_landmarks.append({"id": "mace_telescope", "name": "MACE 21m Telescope", "position": Vector3(HanleTerrain.POS_MACE.x, get_terrain_height(HanleTerrain.POS_MACE.x, HanleTerrain.POS_MACE.y), HanleTerrain.POS_MACE.y)})
	_landmarks.append({"id": "iao_observatory", "name": "IAO Observatory (4,500 m)", "position": Vector3(HanleTerrain.POS_IAO.x, get_terrain_height(HanleTerrain.POS_IAO.x, HanleTerrain.POS_IAO.y), HanleTerrain.POS_IAO.y)})
	_landmarks.append({"id": "hanle_gompa", "name": "Hanle Monastery", "position": Vector3(HanleTerrain.POS_GOMPA.x, get_terrain_height(HanleTerrain.POS_GOMPA.x, HanleTerrain.POS_GOMPA.y), HanleTerrain.POS_GOMPA.y)})
	_landmarks.append({"id": "nurbu_la", "name": "Nurbu La Top (17,328 ft)", "position": Vector3(HanleTerrain.POS_NURBU_LA.x, get_terrain_height(HanleTerrain.POS_NURBU_LA.x, HanleTerrain.POS_NURBU_LA.y), HanleTerrain.POS_NURBU_LA.y)})
	_landmarks.append({"id": "chisumle_bridge", "name": "Chisumle Bridge (4,550 m)", "position": Vector3(HanleTerrain.POS_CHISUMLE.x, HanleTerrain.BRIDGE_DECK_Y, HanleTerrain.POS_CHISUMLE.y)})
	_landmarks.append({"id": "umling_la", "name": "Umling La (19,024 ft)", "position": umling_pos})
	_landmarks.append({"id": "demchok_valley", "name": "Demchok Valley (4,200 m)", "position": demchok_camp})


func _reserve(x: float, z: float, radius: float) -> void:
	_reserved_spots.append(Vector3(x, z, radius))


func _distance_to_any_road(x: float, z: float) -> float:
	var best := 1.0e9
	for r in _roads:
		if r != null:
			best = minf(best, r.distance_to_track(x, z))
	return best


func _is_open_ground(x: float, z: float, road_clearance: float) -> bool:
	if _hanle_terrain != null and _hanle_terrain.ford_amount(x, z) > 0.04:
		return false
	for r in _roads:
		if r != null and r.distance_to_track(x, z) < road_clearance:
			return false
	var p := Vector2(x, z)
	for sp in _reserved_spots:
		if p.distance_to(Vector2(sp.x, sp.y)) < sp.z:
			return false
	return true
