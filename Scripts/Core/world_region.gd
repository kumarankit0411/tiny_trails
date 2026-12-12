class_name WorldRegion
extends Node3D

## Base contract for any playable location region (Hanle, Spiti Valley, etc.).
## Concrete regions build their own terrain, roads, landmarks, and atmosphere,
## and expose standardized queries for GameSession, BikeController, and HUD.

var definition: LocationDefinition
var terrain: Node3D
var road: Node3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var fill_light: DirectionalLight3D
var sky_clouds: SkyClouds
var distant_mountains: DistantHimalayas
var water_material: ShaderMaterial
var snow_cover: float = 0.0

var _spawn_position: Vector3 = Vector3.ZERO
var _spawn_yaw: float = 0.0
var _refuel_spots: Array[Dictionary] = []
var _camp_spots: Array[Dictionary] = []
var _landmarks: Array[Dictionary] = []


## Builds the region geometry, environment, terrain, roads, and landmarks.
## Subclasses override this and populate spawn, refuel, camp, and landmark data.
func build_region(loc_def: LocationDefinition) -> void:
	definition = loc_def


func get_spawn_position() -> Vector3:
	return _spawn_position


func get_spawn_yaw() -> float:
	return _spawn_yaw


## Each entry: { "id", "name", "position": Vector3, "radius": float, "prompt": String, "toast": String }
func get_refuel_spots() -> Array[Dictionary]:
	return _refuel_spots


## Each entry: { "id", "name", "position": Vector3, "radius": float, "view_target": Vector3 }
func get_camp_spots() -> Array[Dictionary]:
	return _camp_spots


## Each entry: { "id", "name", "position": Vector3 }
func get_landmarks() -> Array[Dictionary]:
	return _landmarks


func get_terrain_height(x: float, z: float) -> float:
	if terrain != null and terrain.has_method("mesh_height_at"):
		return float(terrain.mesh_height_at(x, z))
	if terrain != null and terrain.has_method("height_at"):
		return float(terrain.height_at(x, z))
	return 0.0


func get_bump_height(x: float, z: float) -> float:
	if road != null and road.has_method("sample_stone_bump"):
		return float(road.sample_stone_bump(x, z))
	return 0.0


## Returns unified surface properties at a world position.
## Subclasses can override this for bridges, custom snow passes, or paved hubs.
func sample_surface(world_pos: Vector3) -> SurfaceSample:
	var on_track := road == null or not road.has_method("on_track") or bool(road.on_track(world_pos.x, world_pos.z))
	if terrain != null and terrain.has_method("sample_surface"):
		return terrain.sample_surface(world_pos.x, world_pos.z, on_track, snow_cover)
	var ford := 0.0
	if terrain != null and terrain.has_method("ford_amount"):
		ford = float(terrain.ford_amount(world_pos.x, world_pos.z))
	if ford > 0.05:
		return SurfaceSample.water(ford)
	if snow_cover > 0.15:
		return SurfaceSample.packed_snow(snow_cover) if on_track else SurfaceSample.deep_snow(snow_cover)
	return SurfaceSample.road() if on_track else SurfaceSample.dirt()


func get_elevation_m(world_y: float) -> int:
	var base_alt := definition.altitude_m if definition != null else 0
	return base_alt + int(round(world_y))


func set_snow_cover(amount: float) -> void:
	snow_cover = clampf(amount, 0.0, 1.0)
	if terrain != null and terrain.has_method("set_snow_cover"):
		terrain.set_snow_cover(snow_cover)
	if road != null and road.has_method("set_snow_cover"):
		road.set_snow_cover(snow_cover)


func set_water_wake(world_pos: Vector3, strength: float) -> void:
	if water_material == null:
		return
	water_material.set_shader_parameter("wake_pos", world_pos)
	water_material.set_shader_parameter("wake_strength", clampf(strength, 0.0, 1.0))


func get_river_proximity(_world_pos: Vector3) -> float:
	return 0.0


func find_nearby_refuel_spot(world_pos: Vector3) -> Dictionary:
	for spot in _refuel_spots:
		var sp: Vector3 = spot["position"]
		var r: float = float(spot["radius"])
		var dx := world_pos.x - sp.x
		var dz := world_pos.z - sp.z
		if dx * dx + dz * dz <= r * r:
			return spot
	return {}
