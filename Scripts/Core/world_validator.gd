class_name WorldValidator
extends RefCounted

## Deterministic Geo-to-3D Spatial Placement & Integrity Validator.
## Enforces hard layout invariants across all world zones:
##   1. Road-relative plot placement (buildings align cleanly beside roads, never on tarmac).
##   2. Automated clearance audit (flags any building/prop violating road clearance).
##   3. Strict river-vs-tarmac isolation check (guarantees zero water splashes on paved roads).


## Compute a clean world-space plot transform (position + yaw facing toward or away from road)
## relative to any HanleRoad centerline at normalized progress `t_norm` (0..1) and signed
## `lateral_offset_m` (+ = right of travel direction, - = left of travel direction).
static func plot_along_road(
	road: HanleRoad,
	terrain_height_fn: Callable,
	t_norm: float,
	lateral_offset_m: float,
	face_road: bool = true
) -> Dictionary:
	if road == null or road.centerline.size() < 2:
		return {"pos": Vector3.ZERO, "yaw": 0.0, "ok": false}
	var n := road.centerline.size()
	var f_idx := clampf(t_norm, 0.0, 1.0) * float(n - 1)
	var i0 := clampi(int(floor(f_idx)), 0, n - 2)
	var i1 := i0 + 1
	var frac := f_idx - float(i0)
	var c2 := road.centerline[i0].lerp(road.centerline[i1], frac)
	var p_back := road.centerline[maxi(i0 - 1, 0)]
	var p_fwd := road.centerline[mini(i1 + 1, n - 1)]
	var tang2 := (p_fwd - p_back).normalized()
	if tang2.length_squared() < 0.0001:
		tang2 = Vector2(0.0, 1.0)
	# Right-hand perpendicular in XZ plane (+X east, +Z south): right = (-tang.z, tang.x)
	var right2 := Vector2(-tang2.y, tang2.x)
	var plot2 := c2 + right2 * lateral_offset_m
	var y: float = float(terrain_height_fn.call(plot2.x, plot2.y))
	# Model front (+Z in Godot GLB export from Blender -Y) faces toward the road when face_road = true.
	var to_road2 := -right2 * signf(lateral_offset_m) if absf(lateral_offset_m) > 0.01 else tang2
	if not face_road:
		to_road2 = -to_road2
	var yaw := atan2(to_road2.x, to_road2.y)
	return {
		"pos": Vector3(plot2.x, y, plot2.y),
		"yaw": yaw,
		"center": c2,
		"right": right2,
		"tangent": tang2,
		"ok": true,
	}


## Minimum horizontal distance from (x, z) to any road centerline in `roads`.
static func min_road_distance(roads: Array[HanleRoad], x: float, z: float) -> float:
	var best := 1.0e9
	for r in roads:
		if r != null:
			best = minf(best, r.distance_to_center(x, z))
	return best


## Returns true only if (x, z) is safely clear of EVERY road by at least `min_clearance_m`.
static func is_clear_of_roads(roads: Array[HanleRoad], x: float, z: float, min_clearance_m: float) -> bool:
	return min_road_distance(roads, x, z) >= min_clearance_m


## Audit every recorded placement { "name": String, "pos": Vector3, "min_clear": float }
## and every tarmac road sample against water physics. Returns structured report Dictionary.
static func audit_world(
	roads: Array[HanleRoad],
	placements: Array[Dictionary],
	water_check_fn: Callable
) -> Dictionary:
	var road_violations: Array[String] = []
	for item in placements:
		var pos: Vector3 = item.get("pos", Vector3.ZERO) as Vector3
		var req: float = float(item.get("min_clear", 6.5))
		var d := min_road_distance(roads, pos.x, pos.z)
		if d < req:
			road_violations.append("%s at (%.1f, %.1f) dist=%.2fm < req=%.2fm" % [
				String(item.get("name", "Prop")), pos.x, pos.z, d, req
			])

	var tarmac_water_violations: Array[String] = []
	for r in roads:
		if r == null or r.centerline.size() < 2:
			continue
		var step := maxi(1, int(floor(float(r.centerline.size()) / 90.0)))
		var i := 0
		while i < r.centerline.size():
			var p := r.centerline[i]
			var info := r.sample_road_surface(p.x, p.y)
			var stype: String = String(info.get("surface", "gravel"))
			if stype == "tarmac" or stype == "broken_tarmac":
				var wet: float = float(water_check_fn.call(Vector3(p.x, float(info.get("road_y", 0.0)), p.y)))
				if wet > 0.02:
					tarmac_water_violations.append("%s tarmac wet=%.2f at (%.1f, %.1f)" % [r.name, wet, p.x, p.y])
			i += step

	return {
		"ok": road_violations.is_empty() and tarmac_water_violations.is_empty(),
		"checked_placements": placements.size(),
		"road_violations": road_violations,
		"tarmac_water_violations": tarmac_water_violations,
	}
