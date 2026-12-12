class_name HanleTerrain
extends Node3D

## Zone 0 Geo-to-3D Open-Plateau Terrain for Eastern Ladakh (Changthang):
## Matches real Wikimedia Commons photography & GPS coordinates:
##   - Vast flat Hanle Basin (Nilamkhul Plain) framed by towering distant ranges
##   - Isolated foothill crags for Mt. Saraswati IAO Silver Dome (W) & Hanle Monastery (NE)
##   - Wide-open windswept Changthang & Nurbu La Top (17,328 ft) high plain (zero narrow trenches!)
##   - Deep glacial gorge ONLY at Chisumle Steel Arch Bridge (4,550 m)
##   - Broad sweeping Umling La Summit (19,024 ft / 5,798 m) open plateau plaza
##   - Demchok Frontier Valley (4,200 m) beside the Indus stream
##
## Coordinate convention: Godot +X = East, -Z = North, +Y = Up.
## Live altitude mapping: altitude_m = 4290.0 + world_y * 7.8

const WORLD_W: float = 4400.0
const WORLD_D: float = 2400.0
const RES_X: int = 551
const RES_Z: int = 301
const COL_STEP: float = 8.0

# GPS-projected landmark positions (matching Data/hanle_umling_la_gps.json)
const POS_MACE := Vector2(-1560.0, -518.0)      # Flat lower campus pad cleanly 58 m clear of IAOSpurRoad!
const POS_IAO := Vector2(-1680.0, -490.0)       # Distant dramatic Mt. Saraswati silver dome across open plain!
const POS_HANLE := Vector2(-1250.0, -610.0)     # Hanle Village & Tea House (4,290 m)
const POS_GOMPA := Vector2(-1045.0, -755.0)     # Hanle Monastery crag across open green marsh!
const POS_FORD := Vector2(-960.0, 15.0)         # Explicit unpaved Changthang glacial water crossing
const POS_NURBU_LA := Vector2(-680.0, 665.0)    # Vast open Nurbu La Top high plain (17,328 ft / 5,282 m)
const POS_CHISUMLE := Vector2(45.0, 395.0)      # Chisumle Steel Arch Bridge & BRO Cafe (4,550 m)
const POS_UMLING_LA := Vector2(685.0, 20.0)     # Wide open Umling La Summit plateau (19,024 ft / 5,798 m)
const POS_DEMCHOK := Vector2(1680.0, -65.0)     # Demchok Border Valley (4,200 m)

# Keep legacy alias so any older references remain safe
const POS_NORBU_LA := POS_NURBU_LA

# Chisumle Steel Arch Bridge spans 72 m ENE across the Chisumle glacial gorge!
const BRIDGE_DECK_Y: float = 33.5
const BRIDGE_HALF_LEN: float = 36.0
const BRIDGE_HALF_W: float = 3.6
const BRIDGE_DIR := Vector2(0.935, -0.355)

@export var world_size: float = 4400.0
@export var resolution: int = 551
@export var terrain_seed: int = 4207

var _noise: FastNoiseLite
var _detail: FastNoiseLite
var _ridge: FastNoiseLite
var _cell_x: float = 1.0
var _cell_z: float = 1.0
var _mesh_instance: MeshInstance3D
var _heights: PackedFloat32Array = PackedFloat32Array()
var _smooth_normals: PackedVector3Array = PackedVector3Array()

const ROAD_CELL: float = 48.0
var _road_grid: Dictionary = {}


func _ready() -> void:
	_noise = FastNoiseLite.new()
	_noise.seed = terrain_seed
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_noise.frequency = 0.0012
	_noise.fractal_octaves = 4
	_noise.fractal_gain = 0.48

	_detail = FastNoiseLite.new()
	_detail.seed = terrain_seed + 19
	_detail.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_detail.frequency = 0.0085
	_detail.fractal_octaves = 3

	_ridge = FastNoiseLite.new()
	_ridge.seed = terrain_seed + 71
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_ridge.frequency = 0.0024
	_ridge.fractal_octaves = 3

	_cell_x = WORLD_W / float(RES_X - 1)
	_cell_z = WORLD_D / float(RES_Z - 1)
	_build_road_spatial_hash()
	_build()


# ---------------------------------------------------------------------------
# Continuous GPS-verified road polylines (zero abrupt starts, clean Y-junctions!)
# ---------------------------------------------------------------------------

## Leg 1 & 2: Continuous Loma Approach -> Hanle Village (BRO Blacktop) -> Open Changthang Plain & Water Crossing
## -> Vast Open Nurbu La Top (17,328 ft) -> Sweeping descent to Chisumle Steel Arch Bridge!
static func get_gravel_route_points() -> PackedVector3Array:
	return PackedVector3Array([
		# Continuous incoming Loma -> Hanle highway extending 560 m BEHIND spawn (never starts abruptly!)
		Vector3(-1740.0, 2.5, -960.0),
		Vector3(-1540.0, 1.0, -820.0),
		Vector3(-1380.0, 0.2, -708.0),
		Vector3(-1305.0, 0.0, -652.0),       # Rider Spawn (clean incoming highway behind you!)
		Vector3(-1250.0, 0.0, -610.0),       # 1. Hanle Village Center & Tea House (4,290 m)
		Vector3(-1205.0, 0.2, -545.0),       # Clean tangential Y-junction for IAO Observatory spur
		Vector3(-1155.0, 2.0, -420.0),
		Vector3(-1095.0, 5.2, -265.0),
		Vector3(-1030.0, 10.2, -105.0),
		Vector3(-960.0, 13.72, 15.0),        # 2. Explicit Unpaved Changthang Glacial Water Crossing (4,410 m)
		# Broad, sweeping open-plain ascent across Changthang tablelands up to Nurbu La Top (NO cramped canyon!)
		Vector3(-915.0, 24.0, 155.0),
		Vector3(-875.0, 46.0, 305.0),
		Vector3(-835.0, 74.0, 445.0),
		Vector3(-775.0, 102.0, 565.0),
		Vector3(-680.0, 127.0, 665.0),       # 3. Nurbu La Top Vast Open High Plain (17,328 ft / 5,282 m)
		# Wide sweeping open descent ENE toward Chisumle Valley & Bridge
		Vector3(-545.0, 118.0, 655.0),
		Vector3(-410.0, 96.0, 600.0),
		Vector3(-275.0, 72.0, 535.0),
		Vector3(-140.0, 49.0, 465.0),
		Vector3(-45.0, 36.5, 428.0),
		Vector3(11.3, BRIDGE_DECK_Y, 407.8), # Flush West abutment of Chisumle Bridge!
	])


## Leg 3 & 4 (BRO High-Altitude Blacktop Tarmac): Chisumle East Approach -> Sweeping Open Umling La Climb -> Demchok
static func get_tarmac_route_points() -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(78.7, BRIDGE_DECK_Y, 382.2), # Flush East abutment of Chisumle Bridge!
		Vector3(155.0, 38.0, 352.0),         # Chisumle BRO Cafe & Oxygen Parlor
		Vector3(265.0, 56.0, 310.0),
		# Wide, sweeping, non-overlapping BRO blacktop switchbacks across the open Umling La flank!
		Vector3(410.0, 82.0, 300.0),
		Vector3(335.0, 108.0, 195.0),
		Vector3(505.0, 136.0, 190.0),
		Vector3(465.0, 164.0, 88.0),
		Vector3(605.0, 186.0, 52.0),
		Vector3(685.0, 193.3, 20.0),         # 5. Umling La Summit Wide Open Plateau (19,024 ft / 5,798 m)
		Vector3(775.0, 190.0, 6.0),
		# Broad sweeping eastern blacktop descent into Demchok Border Valley
		Vector3(915.0, 162.0, -38.0),
		Vector3(885.0, 130.0, -155.0),
		Vector3(1075.0, 98.0, -125.0),
		Vector3(1125.0, 66.0, -220.0),
		Vector3(1310.0, 38.0, -145.0),
		Vector3(1485.0, 8.0, -92.0),
		Vector3(1615.0, -9.5, -72.0),
		Vector3(1680.0, -11.5, -65.0),       # 6. Demchok Border Valley (4,200 m)
		Vector3(1712.0, -11.5, -62.0),
	])


## Western Scenic Paved Spur: Clean Y-fork from Hanle BRO Blacktop -> Open Basin -> IIA Gate -> Mt. Saraswati Silver Dome!
static func get_iao_spur_points() -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-1205.0, 0.1, -545.0),       # Anchored cleanly inside RoadJunction Y-fork!
		Vector3(-1232.0, 0.0, -520.0),       # Clean ~55-deg sweeping exit arm
		Vector3(-1305.0, -0.2, -498.0),      # Smooth sweep across flat Hanle basin
		Vector3(-1455.0, 0.2, -485.0),       # IIA Observatory Entry Gate & Lower Parking
		Vector3(-1565.0, 3.5, -460.0),       # MACE 21m Telescope view & Mt. Saraswati foothill start
		Vector3(-1645.0, 16.5, -430.0),      # Winding mountain road up Mt. Saraswati
		Vector3(-1705.0, 26.5, -460.0),
		Vector3(-1660.0, 32.0, -478.0),      # Mt. Saraswati IAO Silver Dome front plaza (clear of dome!)
	])


## Northeastern Scenic Spur: Clean T-junction from Hanle Village -> Hanle Marsh Bridge -> Hanle Monastery Crag!
static func get_gompa_spur_points() -> PackedVector3Array:
	return PackedVector3Array([
		Vector3(-1250.0, 0.0, -610.0),       # Anchored cleanly inside RoadJunction T-apron!
		Vector3(-1226.0, 0.0, -624.0),       # Clean ~72-deg exit well north of Hanle Tea House!
		Vector3(-1192.0, 0.1, -644.0),       # Straight approach onto Hanle Marsh Bridge
		Vector3(-1155.0, 0.65, -662.0),      # Stone bridge cleanly spanning Hanle River!
		Vector3(-1095.0, 11.5, -716.0),
		Vector3(-1062.0, 22.0, -742.0),      # Hanle Monastery front courtyard (clear of gompa!)
	])


var _gravel_pts_baked: PackedVector3Array = PackedVector3Array()
var _tarmac_pts_baked: PackedVector3Array = PackedVector3Array()
var _iao_pts_baked: PackedVector3Array = PackedVector3Array()
var _gompa_pts_baked: PackedVector3Array = PackedVector3Array()


func get_baked_gravel_route() -> PackedVector3Array:
	return _gravel_pts_baked if not _gravel_pts_baked.is_empty() else get_gravel_route_points()


func get_baked_tarmac_route() -> PackedVector3Array:
	return _tarmac_pts_baked if not _tarmac_pts_baked.is_empty() else get_tarmac_route_points()


func get_baked_iao_spur() -> PackedVector3Array:
	return _iao_pts_baked if not _iao_pts_baked.is_empty() else get_iao_spur_points()


func get_baked_gompa_spur() -> PackedVector3Array:
	return _gompa_pts_baked if not _gompa_pts_baked.is_empty() else get_gompa_spur_points()


func _bake_route_on_macro_terrain(raw_pts: PackedVector3Array, pin_first: bool = false, pin_last: bool = false, ford_idx: int = -1) -> PackedVector3Array:
	# Sample every road waypoint directly onto the true open-plateau macro terrain so roads
	# NEVER carve deep canyon trenches through open plains!
	var pts := PackedVector3Array()
	pts.resize(raw_pts.size())
	for i in range(raw_pts.size()):
		var p := raw_pts[i]
		var y := p.y
		if (pin_first and i == 0) or (pin_last and i == raw_pts.size() - 1) or (i == ford_idx):
			y = p.y
		else:
			y = macro_height_at(p.x, p.z)
		pts[i] = Vector3(p.x, y, p.z)
	# One gentle vertical smoothing pass (preserving pinned endpoints & ford) for buttery grade transitions!
	var smooth := pts.duplicate()
	for i in range(1, pts.size() - 1):
		if i == ford_idx:
			continue
		smooth[i].y = pts[i - 1].y * 0.20 + pts[i].y * 0.60 + pts[i + 1].y * 0.20
	return smooth


func _build_road_spatial_hash() -> void:
	_road_grid.clear()
	_gravel_pts_baked = _bake_route_on_macro_terrain(get_gravel_route_points(), false, true, 9)
	_tarmac_pts_baked = _bake_route_on_macro_terrain(get_tarmac_route_points(), true, false, -1)
	_iao_pts_baked = _bake_route_on_macro_terrain(get_iao_spur_points(), false, true, -1)
	_iao_pts_baked[0].y = _gravel_pts_baked[5].y
	_iao_pts_baked[1].y = _gravel_pts_baked[5].y
	_gompa_pts_baked = _bake_route_on_macro_terrain(get_gompa_spur_points(), false, true, -1)
	_gompa_pts_baked[0].y = _gravel_pts_baked[4].y
	_gompa_pts_baked[1].y = _gravel_pts_baked[4].y
	_gompa_pts_baked[3].y = 0.65 # Keep Hanle River marsh bridge deck cleanly above water (-2.8 m)!
	var all_routes: Array[PackedVector3Array] = [
		_gravel_pts_baked,
		_tarmac_pts_baked,
		_iao_pts_baked,
		_gompa_pts_baked,
	]
	for pts in all_routes:
		var curve := Curve3D.new()
		var n_pts := pts.size()
		for p in pts:
			curve.add_point(p)
		if n_pts >= 3:
			for i in range(n_pts):
				var p_prev := pts[maxi(i - 1, 0)]
				var p_next := pts[mini(i + 1, n_pts - 1)]
				var tan_vec := (p_next - p_prev) * 0.18
				var max_len := 26.0
				if i > 0:
					max_len = minf(max_len, pts[i].distance_to(pts[i - 1]) * 0.34)
				if i < n_pts - 1:
					max_len = minf(max_len, pts[i].distance_to(pts[i + 1]) * 0.34)
				if tan_vec.length() > max_len:
					tan_vec = tan_vec.normalized() * max_len
				if i > 0:
					curve.set_point_in(i, -tan_vec)
				if i < n_pts - 1:
					curve.set_point_out(i, tan_vec)
		var total_len := curve.get_baked_length()
		var steps := maxi(48, int(total_len / 3.0))
		for i in steps + 1:
			var sample := curve.sample_baked(total_len * float(i) / float(steps))
			var cx := int(floor(sample.x / ROAD_CELL))
			var cz := int(floor(sample.z / ROAD_CELL))
			var key := Vector2i(cx, cz)
			if not _road_grid.has(key):
				_road_grid[key] = []
			(_road_grid[key] as Array).append(sample)


func _query_nearest_road(x: float, z: float) -> Vector2:
	var cx := int(floor(x / ROAD_CELL))
	var cz := int(floor(z / ROAD_CELL))
	var best_d2 := 9999.0 * 9999.0
	var best_y := 0.0
	for ox: int in range(-1, 2):
		for oz: int in range(-1, 2):
			var key := Vector2i(cx + ox, cz + oz)
			if not _road_grid.has(key):
				continue
			var list: Array = _road_grid[key]
			for item in list:
				var sp: Vector3 = item as Vector3
				var dx := x - sp.x
				var dz := z - sp.z
				var d2 := dx * dx + dz * dz
				if d2 < best_d2:
					best_d2 = d2
					best_y = sp.y
	return Vector2(sqrt(best_d2), best_y)


# ---------------------------------------------------------------------------
# Strictly Separated Monotonic Downhill Glacial Rivers (ZERO tarmac contact!)
# ---------------------------------------------------------------------------

## 1. Hanle River: flows strictly downhill from Changthang Ford (+13.9 m) -> NW through the wide green
## marsh EAST of Hanle Village (x = -1140 at z = -610, 110 m clear of Hanle tarmac & 100% clear of IAO spur!).
func river_center(z: float) -> float:
	if z >= 15.0:
		# South of Ford: curves cleanly EAST away from the Nurbu La open plain track.
		return -960.0 + (z - 15.0) * 0.92 + sin(z * 0.011) * 10.0
	# North of Ford: sweeps EAST of the Changthang road & Hanle Village through the Hanle marsh!
	var u := clampf((15.0 - z) / 625.0, 0.0, 1.8)
	var base_x := -960.0 - 175.0 * minf(u, 1.0) - maxf(0.0, u - 1.0) * 165.0
	return base_x + sin((z - 15.0) * 0.009) * 16.0


func hanle_river_y(z: float) -> float:
	# Strictly decreases going north (-Z): +18.2 m south -> +13.92 m at Ford (z=15) -> -2.7 m in Hanle marsh -> -15 m NW.
	return 13.92 + (z - 15.0) * 0.0266


## 2. Chisumle Glacial River: flows strictly downhill North -> South directly under Chisumle Steel Arch Bridge!
func chisumle_river_x(z: float) -> float:
	return 45.0 + (395.0 - z) * 0.16 + sin(z * 0.0075) * 18.0


func chisumle_river_y(z: float) -> float:
	return 15.0 + (395.0 - z) * 0.025


## 3. Demchok / Indus Frontier River: flows strictly downhill SE -> NW east of Demchok Village!
func demchok_river_x(z: float) -> float:
	return 1752.0 + (z + 65.0) * 0.28 + sin(z * 0.006) * 20.0


func demchok_river_y(z: float) -> float:
	return -13.0 + (z + 65.0) * 0.0185


func is_on_bridge_deck(x: float, z: float) -> bool:
	var rel := Vector2(x, z) - POS_CHISUMLE
	var along := rel.dot(BRIDGE_DIR)
	var perp := Vector2(-BRIDGE_DIR.y, BRIDGE_DIR.x)
	var across := absf(rel.dot(perp))
	return absf(along) <= (BRIDGE_HALF_LEN + 2.0) and across <= BRIDGE_HALF_W


# ---------------------------------------------------------------------------
# Vast Open Changthang / Nurbu La / Umling La High-Plateau Elevation Field
# ---------------------------------------------------------------------------

## Pure macro open-plateau elevation field (BEFORE minor road bedding).
## Roads sample directly from this so they ride ON TOP of vast open Changthang & Nurbu La plains!
func macro_height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var broad := _noise.get_noise_2d(x, z) * 0.5 + 0.5
	var detail := _detail.get_noise_2d(x * 0.50, z * 0.50) * 1.4
	var ridge := 1.0 - absf(_ridge.get_noise_2d(x * 0.85, z * 0.85))
	ridge = pow(clampf(ridge, 0.0, 1.0), 1.4)

	# 1. Vast, gently undulating Changthang desert plain floor (open horizons, NOT narrow canyons!)
	var base_h := 1.5 + broad * 7.5 + detail

	# Nurbu La Top (17,328 ft): HUGE 820 m-wide open gently-sloping high-altitude plateau plain!
	var d_nurbu := p.distance_to(POS_NURBU_LA)
	var nurbu_plateau := 127.0 * exp(-pow(d_nurbu / 820.0, 2.1)) * (0.95 + 0.07 * broad)

	# Umling La Summit (19,024 ft): Massive 780 m-wide sweeping crown plateau overlooking golden horizons!
	var d_umling := p.distance_to(POS_UMLING_LA)
	var umling_plateau := 194.0 * exp(-pow(d_umling / 780.0, 2.05)) * (0.95 + 0.07 * broad)

	# Isolated Mt. Saraswati hill rising cleanly out of the flat Hanle basin (y = +32 m)
	var d_iao := p.distance_to(POS_IAO)
	var iao_hill := 33.0 * exp(-pow(maxf(0.0, d_iao - 28.0) / 108.0, 2.0))

	# Isolated Hanle Monastery rocky spur jutting into the green marsh (matching real photo!)
	var d_gompa := p.distance_to(POS_GOMPA)
	var gompa_hill := 23.0 * exp(-pow(maxf(0.0, d_gompa - 22.0) / 72.0, 2.0))

	# Towering Himalayan mountain amphitheater ringing the FAR perimeter on ALL sides!
	var edge_x := smoothstep(1740.0, 2190.0, absf(x))
	var edge_z := smoothstep(840.0, 1190.0, absf(z))
	var rim := maxf(edge_x, edge_z) * (135.0 + broad * 145.0 + ridge * 115.0)

	# Dramatic stratified sandstone wall framing the eastern bank of Demchok Frontier Valley
	var demchok_cliff := smoothstep(1785.0, 2000.0, x) * smoothstep(520.0, 80.0, absf(z + 65.0)) * (105.0 + ridge * 65.0)

	# Smooth open valley floor between Hanle, Nurbu La & Umling La!
	var plateau_h := maxf(nurbu_plateau, umling_plateau)
	var h := base_h + plateau_h + iao_hill + gompa_hill + rim + demchok_cliff

	# Vast flat Hanle Basin (Nilamkhul Plain — 560 m wide dead-flat valley floor!)
	var hanle_basin := exp(-pow(p.distance_to(POS_HANLE + Vector2(-110.0, 20.0)) / 520.0, 2.6))
	h = lerpf(h, -0.4 + detail * 0.25 + iao_hill + gompa_hill, hanle_basin * 0.94)

	# Flat Demchok Border Valley floor
	var dem_basin := exp(-pow(p.distance_to(POS_DEMCHOK) / 230.0, 2.4))
	h = lerpf(h, -11.5 + detail * 0.25, dem_basin * 0.90)

	# 2. Carve the 3 strictly downhill glacial river channels cleanly!
	if z < 260.0:
		var hr_d := absf(x - river_center(z))
		var hr_mask := smoothstep(38.0, 12.0, hr_d) * smoothstep(260.0, 100.0, z)
		if hr_mask > 0.001:
			var hr_bed := hanle_river_y(z) - 1.5 * exp(-pow(hr_d / 12.0, 2.4))
			h = lerpf(h, hr_bed, hr_mask)

	if z > -240.0 and x > -180.0 and x < 340.0:
		var cr_d := absf(x - chisumle_river_x(z))
		var cr_mask := smoothstep(72.0, 18.0, cr_d) * smoothstep(-240.0, 20.0, z)
		if cr_mask > 0.001:
			var cr_bed := chisumle_river_y(z) - 2.6 * exp(-pow(cr_d / 16.0, 2.2))
			h = lerpf(h, cr_bed, cr_mask)

	if x > 1480.0:
		var dr_d := absf(x - demchok_river_x(z))
		var dr_mask := smoothstep(55.0, 14.0, dr_d)
		if dr_mask > 0.001:
			var dr_bed := demchok_river_y(z) - 2.4 * exp(-pow(dr_d / 16.0, 2.4))
			h = lerpf(h, dr_bed, dr_mask)

	# Wide flat summit/plaza pads so landmarks & Umling La trophy turnaround sit cleanly!
	var pads: Array[Array] = [
		[POS_IAO, 32.0, 22.0, 48.0],
		[POS_MACE, 3.0, 22.0, 48.0],
		[POS_GOMPA, 22.0, 20.0, 46.0],
		[POS_NURBU_LA, 127.0, 52.0, 115.0],
		[POS_UMLING_LA, 193.3, 48.0, 105.0],
	]
	for pad: Array in pads:
		var c2: Vector2 = pad[0] as Vector2
		var py: float = float(pad[1])
		var r_in: float = float(pad[2])
		var r_out: float = float(pad[3])
		var dp := p.distance_to(c2)
		if dp < r_out:
			var pw := 1.0 - smoothstep(r_in, r_out, dp)
			h = lerpf(h, py, pw)

	return h


func height_at(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var h := macro_height_at(x, z)

	# 3. Flush valley road bedding (ZERO 70 cm moat on flat plains! Gentle cut ONLY on steep mountain flanks!)
	var rq := _query_nearest_road(x, z)
	var road_d := rq.x
	var road_y := rq.y
	if road_d < 26.0:
		var rel_b := p - POS_CHISUMLE
		var in_gorge_span := absf(rel_b.dot(BRIDGE_DIR)) < (BRIDGE_HALF_LEN - 4.0) and absf(rel_b.dot(Vector2(-BRIDGE_DIR.y, BRIDGE_DIR.x))) < 26.0
		var in_marsh_bridge := absf(x - river_center(z)) < 14.0 and absf(z + 662.0) < 20.0
		if not in_gorge_span and not in_marsh_bridge:
			# Flat valleys: crisp -0.15 m sub-bed inside 6.0 m so 8 m terrain triangles NEVER poke through tarmac,
			# while grass right outside the verge stays flush with zero moat!
			# Steep mountain switchbacks (Umling La, Mt. Saraswati): wider bench (10.6 m) & deeper clearance (-0.72 m)
			# so uphill 8 m grid triangles NEVER clip across the blacktop!
			var slope_mag := clampf(absf(h - road_y) / 2.2, 0.0, 1.0)
			var bench_w := lerpf(5.0, 11.4, slope_mag)
			var outer_w := lerpf(11.5, 30.0, slope_mag)
			var shelf_w := 1.0 - smoothstep(bench_w, outer_w, road_d)
			shelf_w = shelf_w * shelf_w * (3.0 - 2.0 * shelf_w)
			var bed_depth := lerpf(-0.12, -0.92, slope_mag)
			var sub_bed := bed_depth * (1.0 - smoothstep(lerpf(3.8, bench_w, slope_mag), lerpf(7.5, outer_w * 0.85, slope_mag), road_d))
			h = lerpf(h, road_y + sub_bed, shelf_w)

	return h


func mesh_height_at(x: float, z: float) -> float:
	if not _heights.is_empty():
		return _cached_height(x, z)
	return height_at(x, z)


func normal_at(x: float, z: float) -> Vector3:
	var e := 3.5
	var h_l := height_at(x - e, z)
	var h_r := height_at(x + e, z)
	var h_d := height_at(x, z - e)
	var h_u := height_at(x, z + e)
	return Vector3(h_l - h_r, 2.0 * e, h_d - h_u).normalized()


func is_water(x: float, z: float) -> bool:
	return ford_amount(x, z) > 0.30


## 0 on dry ground, 1 inside any glacial river channel (ignores bike on Chisumle Bridge!).
func ford_amount(x: float, z: float) -> float:
	if is_on_bridge_deck(x, z):
		return 0.0
	var best := 0.0
	if z < 220.0:
		var d_hr := absf(x - river_center(z))
		if d_hr < 11.0:
			best = maxf(best, smoothstep(11.0, 3.8, d_hr))
	if z > -180.0 and x > -140.0 and x < 280.0:
		var d_cr := absf(x - chisumle_river_x(z))
		if d_cr < 13.0:
			best = maxf(best, smoothstep(13.0, 4.5, d_cr))
	if x > 1520.0:
		var d_dr := absf(x - demchok_river_x(z))
		if d_dr < 14.0:
			best = maxf(best, smoothstep(14.0, 4.5, d_dr))
	return best


func snow_amount(x: float, z: float, snow_cover: float = 0.0) -> float:
	var h := mesh_height_at(x, z)
	# Real Umling La summer is mostly barren golden-ochre/shale with light snow patches on high flanks!
	var natural := smoothstep(172.0, 215.0, h)
	var drift := clampf(_detail.get_noise_2d(x * 0.45, z * 0.45) * 0.16, -0.08, 0.08)
	return clampf(maxf(natural * 0.45, snow_cover + drift * snow_cover), 0.0, 1.0)


func sample_surface(x: float, z: float, on_track: bool = false, snow_cover: float = 0.0) -> SurfaceSample:
	if is_on_bridge_deck(x, z):
		return SurfaceSample.road()
	var ford := ford_amount(x, z)
	if ford > 0.06:
		return SurfaceSample.water(ford)
	var snow := snow_amount(x, z, snow_cover)
	if snow > 0.18:
		if on_track or snow < 0.55:
			return SurfaceSample.packed_snow(snow)
		return SurfaceSample.deep_snow(snow)
	if on_track:
		return SurfaceSample.road()
	if mesh_height_at(x, z) > 45.0:
		return SurfaceSample.gravel()
	return SurfaceSample.dirt()


# ---------------------------------------------------------------------------
# 1:1 Matched Indexed Mesh & Physics HeightMap Generation
# ---------------------------------------------------------------------------

func _build() -> void:
	var n_verts := RES_X * RES_Z
	_heights.resize(n_verts)
	_smooth_normals.resize(n_verts)
	var verts := PackedVector3Array()
	verts.resize(n_verts)
	var cols := PackedColorArray()
	cols.resize(n_verts)

	var half_w := WORLD_W * 0.5
	var half_d := WORLD_D * 0.5

	for iz in RES_Z:
		var nz := -half_d + float(iz) * _cell_z
		var row_off := iz * RES_X
		for ix in RES_X:
			var nx := -half_w + float(ix) * _cell_x
			var idx := row_off + ix
			var y := height_at(nx, nz)
			_heights[idx] = y
			verts[idx] = Vector3(nx, y, nz)

	var two_cx := 2.0 * _cell_x
	var two_cz := 2.0 * _cell_z
	for iz in RES_Z:
		var iz_m := maxi(iz - 1, 0)
		var iz_p := mini(iz + 1, RES_Z - 1)
		var row_off := iz * RES_X
		for ix in RES_X:
			var ix_m := maxi(ix - 1, 0)
			var ix_p := mini(ix + 1, RES_X - 1)
			var idx := row_off + ix
			var h_l := _heights[row_off + ix_m]
			var h_r := _heights[row_off + ix_p]
			var h_d := _heights[iz_m * RES_X + ix]
			var h_u := _heights[iz_p * RES_X + ix]
			var n := Vector3((h_l - h_r) / two_cx, 1.0, (h_d - h_u) / two_cz).normalized()
			_smooth_normals[idx] = n
			cols[idx] = _color_for(verts[idx], n)

	var n_quads := (RES_X - 1) * (RES_Z - 1)
	var indices := PackedInt32Array()
	indices.resize(n_quads * 6)
	var k := 0
	for iz in RES_Z - 1:
		var r0 := iz * RES_X
		var r1 := r0 + RES_X
		for ix in RES_X - 1:
			var i00 := r0 + ix
			var i10 := i00 + 1
			var i01 := r1 + ix
			var i11 := i01 + 1
			indices[k] = i00
			indices[k + 1] = i10
			indices[k + 2] = i01
			indices[k + 3] = i10
			indices[k + 4] = i11
			indices[k + 5] = i01
			k += 6

	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = verts
	arrays[Mesh.ARRAY_NORMAL] = _smooth_normals
	arrays[Mesh.ARRAY_COLOR] = cols
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)

	var mat: Material
	var shader_res := load("res://Scripts/Shaders/terrain_stylized.gdshader")
	if shader_res is Shader:
		var sm := ShaderMaterial.new()
		sm.shader = shader_res as Shader
		sm.set_shader_parameter("grain_strength", 0.16)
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
	_mesh_instance.name = "HanleTerrainMesh"
	_mesh_instance.mesh = mesh
	_mesh_instance.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	add_child(_mesh_instance)

	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	body.collision_layer = 1
	body.collision_mask = 3
	var shape_node := CollisionShape3D.new()
	var height_shape := HeightMapShape3D.new()
	height_shape.map_width = RES_X
	height_shape.map_depth = RES_Z
	height_shape.map_data = _heights
	shape_node.shape = height_shape
	shape_node.scale = Vector3(COL_STEP, 1.0, COL_STEP)
	body.add_child(shape_node)
	add_child(body)


func _cached_height(x: float, z: float) -> float:
	var half_w := WORLD_W * 0.5
	var half_d := WORLD_D * 0.5
	var fx := (x + half_w) / _cell_x
	var fz := (z + half_d) / _cell_z
	var ix := clampi(floori(fx), 0, RES_X - 2)
	var iz := clampi(floori(fz), 0, RES_Z - 2)
	var tx := clampf(fx - float(ix), 0.0, 1.0)
	var tz := clampf(fz - float(iz), 0.0, 1.0)
	var i00 := iz * RES_X + ix
	var h00: float = _heights[i00]
	var h10: float = _heights[i00 + 1]
	var h01: float = _heights[i00 + RES_X]
	var h11: float = _heights[i00 + RES_X + 1]
	if tx + tz <= 1.0:
		return h00 + (h10 - h00) * tx + (h01 - h00) * tz
	return h11 + (h01 - h11) * (1.0 - tx) + (h10 - h11) * (1.0 - tz)


func set_snow_cover(amount: float) -> void:
	if _mesh_instance == null or _mesh_instance.mesh == null:
		return
	var mat := _mesh_instance.mesh.surface_get_material(0)
	if mat is ShaderMaterial:
		(mat as ShaderMaterial).set_shader_parameter("snow_cover", clampf(amount, 0.0, 1.0))


func _color_for(p: Vector3, n: Vector3) -> Color:
	var p2 := Vector2(p.x, p.z)
	var noise := clampf(_detail.get_noise_2d(p.x * 1.1, p.z * 1.1) * 0.5 + 0.5, 0.0, 1.0)
	var patch := clampf(_detail.get_noise_2d(p.x * 0.35 + 12.0, p.z * 0.35) * 0.5 + 0.5, 0.0, 1.0)
	var band := clampf(_ridge.get_noise_2d(p.x * 0.5 + 40.0, p.z * 0.5) * 0.5 + 0.5, 0.0, 1.0)
	var tint: float = (noise - 0.5) * 0.08

	# 1. Authentic Changthang sunlit golden-ochre & warm desert-tan plateau palette (matching real photos!).
	var sand_sun := Color(0.89, 0.76, 0.54)
	var sand_mid := Color(0.79, 0.64, 0.44)
	var sand_warm := Color(0.72, 0.54, 0.38)
	var ground := sand_sun.lerp(sand_mid, noise * 0.65).lerp(sand_warm, patch * 0.36)

	# 2. Layered Ladakhi mineral geology: rose-ochre foothills, slate crags & distant snowy peaks!
	var high := smoothstep(45.0, 175.0, p.y)
	var steep := smoothstep(0.88, 0.38, n.y)
	var rose_ochre := Color(0.74, 0.52, 0.42)
	var slate_shale := Color(0.52, 0.50, 0.56)
	var dark_crag := Color(0.42, 0.44, 0.50)
	ground = ground.lerp(rose_ochre, clampf(maxf(high * 0.30, steep * 0.40) * (0.5 + band * 0.5), 0.0, 0.58))
	ground = ground.lerp(slate_shale, smoothstep(125.0, 210.0, p.y) * (0.35 + 0.30 * (1.0 - band)))
	if n.y < 0.56:
		ground = ground.lerp(dark_crag, smoothstep(0.56, 0.28, n.y) * 0.52)

	# 3. High-altitude perimeter snowcaps (matching real photos: Umling La summit stays authentic golden-shale with light snow patches!)
	var snow_line := 208.0 + _detail.get_noise_2d(p.x * 0.4, p.z * 0.4) * 20.0
	if p.y > snow_line and n.y > 0.36:
		var snow_w := smoothstep(snow_line, snow_line + 42.0, p.y) * smoothstep(0.36, 0.65, n.y)
		var crisp_snow := Color(0.95, 0.97, 1.0).lerp(Color(0.82, 0.88, 0.96), patch * 0.38)
		ground = ground.lerp(crisp_snow, clampf(snow_w * 0.88, 0.0, 0.92))

	# 4. Authentic Hanle Valley Marshland Oasis (stretching east toward Hanle River & Monastery, matching Photo #2!)
	var d_hanle_marsh := p2.distance_to(POS_HANLE + Vector2(65.0, -35.0))
	var d_hanle_vill := p2.distance_to(POS_HANLE)
	var d_demchok := p2.distance_to(POS_DEMCHOK + Vector2(18.0, 10.0))
	var oasis_mask := maxf(
		maxf(smoothstep(220.0, 45.0, d_hanle_marsh), smoothstep(120.0, 32.0, d_hanle_vill)),
		smoothstep(130.0, 32.0, d_demchok)
	)
	# Keep rocky Mt. Saraswati & Monastery crags authentically dry ochre/slate!
	var dry_crag := smoothstep(4.5, 11.0, p.y)
	oasis_mask *= (1.0 - dry_crag)
	if oasis_mask > 0.01:
		var marsh_green := Color(0.42, 0.58, 0.24).lerp(Color(0.60, 0.68, 0.28), noise)
		ground = ground.lerp(marsh_green, oasis_mask * (0.64 + patch * 0.22))

	# Wet pebble-silt bars strictly along the 3 river channels.
	var river_d := 999.0
	if p.z < 260.0:
		river_d = minf(river_d, absf(p.x - river_center(p.z)))
	if p.z > -200.0 and p.x > -140.0 and p.x < 300.0:
		river_d = minf(river_d, absf(p.x - chisumle_river_x(p.z)))
	if p.x > 1500.0:
		river_d = minf(river_d, absf(p.x - demchok_river_x(p.z)))
	if river_d < 16.0:
		var wet_w := smoothstep(16.0, 4.5, river_d)
		ground = ground.lerp(Color(0.66, 0.64, 0.56), wet_w * 0.72)

	return ground.lightened(tint * 0.35)
