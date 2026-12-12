class_name SurfaceSample
extends RefCounted

## Unified terrain surface query result shared across all regions and bikes.
## Drives grip, rolling drag, speed cap, steering responsiveness, gentle snow
## slip, suspension chatter, and debris/audio feedback.

enum Type {
	ROAD,
	DIRT,
	GRAVEL,
	WATER,
	PACKED_SNOW,
	DEEP_SNOW,
}

var type: int = Type.DIRT
var grip: float = 1.0
var drag: float = 1.0
var speed_cap_mul: float = 1.0
var steer_gain_mul: float = 1.0
var lateral_slip: float = 0.0
var water_depth: float = 0.0
var snow_depth: float = 0.0
var bumpiness: float = 0.2


func is_water() -> bool:
	return type == Type.WATER and water_depth > 0.08


func is_snow() -> bool:
	return type == Type.PACKED_SNOW or type == Type.DEEP_SNOW


func is_track() -> bool:
	return type == Type.ROAD


func surface_name() -> String:
	match type:
		Type.ROAD:
			return "Track"
		Type.DIRT:
			return "Dirt"
		Type.GRAVEL:
			return "Gravel"
		Type.WATER:
			return "Ford"
		Type.PACKED_SNOW:
			return "Packed Snow"
		Type.DEEP_SNOW:
			return "Deep Snow"
	return "Ground"


static func road() -> SurfaceSample:
	var s := SurfaceSample.new()
	s.type = Type.ROAD
	s.grip = 1.0
	s.drag = 1.0
	s.speed_cap_mul = 1.0
	s.steer_gain_mul = 1.0
	s.lateral_slip = 0.0
	s.bumpiness = 0.16
	return s


static func dirt() -> SurfaceSample:
	var s := SurfaceSample.new()
	s.type = Type.DIRT
	s.grip = 0.66
	s.drag = 1.85
	s.speed_cap_mul = 0.72
	s.steer_gain_mul = 0.90
	s.lateral_slip = 0.08
	s.bumpiness = 0.45
	return s


static func gravel() -> SurfaceSample:
	var s := SurfaceSample.new()
	s.type = Type.GRAVEL
	s.grip = 0.78
	s.drag = 1.35
	s.speed_cap_mul = 0.85
	s.steer_gain_mul = 0.92
	s.lateral_slip = 0.12
	s.bumpiness = 0.55
	return s


static func water(depth: float) -> SurfaceSample:
	var d := clampf(depth, 0.0, 1.0)
	var s := SurfaceSample.new()
	s.type = Type.WATER
	s.water_depth = d
	# Brisk, exhilarating shallow Himalayan crossings: gentle resistance without glue-like stall.
	s.grip = lerpf(0.94, 0.74, d)
	s.drag = lerpf(1.12, 1.78, d)
	s.speed_cap_mul = lerpf(0.96, 0.78, d)
	s.steer_gain_mul = lerpf(0.95, 0.80, d)
	s.lateral_slip = 0.04
	s.bumpiness = lerpf(0.32, 0.65, d)
	return s


static func packed_snow(depth: float = 0.35) -> SurfaceSample:
	var d := clampf(depth, 0.0, 1.0)
	var s := SurfaceSample.new()
	s.type = Type.PACKED_SNOW
	s.snow_depth = d
	s.grip = lerpf(0.72, 0.48, d)
	s.drag = lerpf(1.25, 2.0, d)
	s.speed_cap_mul = lerpf(0.82, 0.64, d)
	s.steer_gain_mul = lerpf(0.84, 0.68, d)
	s.lateral_slip = lerpf(0.28, 0.48, d)
	s.bumpiness = 0.22
	return s


static func deep_snow(depth: float = 0.75) -> SurfaceSample:
	var d := clampf(depth, 0.0, 1.0)
	var s := SurfaceSample.new()
	s.type = Type.DEEP_SNOW
	s.snow_depth = d
	s.grip = lerpf(0.45, 0.26, d)
	s.drag = lerpf(2.4, 4.8, d)
	s.speed_cap_mul = lerpf(0.56, 0.34, d)
	s.steer_gain_mul = lerpf(0.70, 0.52, d)
	s.lateral_slip = lerpf(0.35, 0.55, d)
	s.bumpiness = 0.38
	return s
