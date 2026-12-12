class_name BikeRegistry
extends RefCounted

## Central catalog of available low-poly adventure bikes.


static func get_all() -> Array[BikeDefinition]:
	return [
		kestrel_230(),
		sherpa_450(),
	]


static func get_by_id(bike_id: String) -> BikeDefinition:
	for b in get_all():
		if b.id == bike_id:
			return b
	return kestrel_230()


## Nimble dual-sport homage to the KLX 230.
static func kestrel_230() -> BikeDefinition:
	var b := BikeDefinition.new()
	b.id = "kestrel_230"
	b.display_name = "Kestrel 230"
	b.subtitle = "233 cc  ·  Agile Dual-Sport"
	b.displacement_cc = 233
	b.kerb_weight_kg = 139.0
	b.luggage_weight_kg = 12.0
	b.model_path = "res://Assets/Models/Bike/kestrel230.glb"
	b.rider_model_path = "res://Assets/Models/Rider/rider_cozy.glb"
	b.model_yaw_offset = PI
	b.model_y_offset = 0.07
	b.rider_seat_offset = Vector3(0.0, 0.11, -0.20)
	b.rider_scale = 1.05
	b.rider_grip_target = Vector3(0.355, 1.135, 0.295)
	b.rider_peg_target = Vector3(0.21, 0.36, -0.11)
	b.hidden_meshes = PackedStringArray(["Rider_GEO"])
	b.procedural_style = "dual_sport"
	b.primary_color = Color(0.16, 0.36, 0.66)
	b.accent_color = Color(0.90, 0.36, 0.20)
	b.dash_mesh_name = "DashScreen"
	b.dash_style = "rectangular"
	b.max_speed = 18.0
	b.acceleration = 3.9
	b.brake_force = 10.2
	b.drag = 2.0
	b.steering_rate = 1.40
	b.max_lean_deg = 19.0
	b.wheelbase = 1.37
	b.track_width = 0.62
	b.wheel_radius = 0.36
	b.fork_travel_max = 0.105
	b.swing_travel_max = 0.072
	b.fuel_capacity_l = 7.5
	b.fuel_per_meter = 0.00018
	return b


## Planted mountain tourer homage to the Himalayan 450.
static func sherpa_450() -> BikeDefinition:
	var b := BikeDefinition.new()
	b.id = "sherpa_450"
	b.display_name = "Sherpa 450"
	b.subtitle = "452 cc  ·  High-Pass Tourer"
	b.displacement_cc = 452
	b.kerb_weight_kg = 196.0
	b.luggage_weight_kg = 18.0
	b.model_path = "res://Assets/Models/Bike/himmy450_rigged.glb"
	b.rider_model_path = "res://Assets/Models/Rider/rider_cozy.glb"
	b.model_yaw_offset = PI
	b.model_scale = 2.24
	b.model_y_offset = 0.08
	b.wheel_spin_sign = -1.0
	b.rider_seat_offset = Vector3(0.0, 0.08, -0.235)
	b.rider_scale = 1.12
	b.rider_grip_target = Vector3(0.355, 1.232, 0.296)
	b.rider_peg_target = Vector3(0.25, 0.44, -0.09)
	b.hidden_meshes = PackedStringArray(["Rider_GEO"])
	b.procedural_style = "tourer"
	b.primary_color = Color(0.78, 0.62, 0.34) # warm Kamet/Hanle sand-gold
	b.accent_color = Color(0.16, 0.18, 0.20)
	b.dash_mesh_name = "DashScreen"
	b.dash_style = "round"
	b.max_speed = 21.5
	b.acceleration = 4.6
	b.brake_force = 10.8
	b.drag = 1.75
	b.steering_rate = 1.22
	b.max_lean_deg = 16.5
	b.wheelbase = 1.51
	b.track_width = 0.68
	b.wheel_radius = 0.37
	b.fork_travel_max = 0.095
	b.swing_travel_max = 0.068
	b.fuel_capacity_l = 17.0
	b.fuel_per_meter = 0.00011
	return b
