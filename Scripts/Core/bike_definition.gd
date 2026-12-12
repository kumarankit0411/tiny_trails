class_name BikeDefinition
extends Resource

## Data-driven specification for a rideable low-poly adventure motorcycle.
## Separates physical tuning, rig bone mappings, luggage sockets, and dashboard
## metadata from BikeController so new bikes plug in with zero controller rewrites.

@export var id: String = "kestrel_230"
@export var display_name: String = "Kestrel 230"
@export var subtitle: String = "Lightweight Dual-Sport"
@export var displacement_cc: int = 233
@export var kerb_weight_kg: float = 139.0
@export var luggage_weight_kg: float = 14.0

# Visual & rig asset bindings
@export var model_path: String = "res://Assets/Models/Bike/kestrel230.glb"
@export var rider_model_path: String = "res://Assets/Models/Rider/rider_cozy.glb"
@export var model_yaw_offset: float = PI
@export var model_scale: float = 1.0
@export var model_y_offset: float = 0.0
@export var hidden_meshes: PackedStringArray = PackedStringArray(["Rider_GEO"])
@export var procedural_style: String = "dual_sport"
@export var primary_color: Color = Color(0.16, 0.36, 0.66)
@export var accent_color: Color = Color(0.90, 0.36, 0.20)
@export var rider_seat_offset: Vector3 = Vector3.ZERO
@export var rider_scale: float = 1.0
## Bike-local (+X left, +Y up, +Z forward) ergonomic IK targets for Mixamo rider hands & boots.
@export var rider_grip_target: Vector3 = Vector3(0.34, 1.14, 0.31)
@export var rider_peg_target: Vector3 = Vector3(0.22, 0.34, -0.10)

# Optional interactive mesh hooks (Passes 7 & 9)
@export var dash_mesh_name: String = "DashScreen"
@export var dash_style: String = "rectangular"
@export var luggage_mesh_names: PackedStringArray = PackedStringArray(["Pannier", "PannierStrap", "DryBag", "DryBagStrap"])

# Standard 5-bone armature contract
@export var bone_steer: String = "handle_main"
@export var bone_fork: String = "shock_f"
@export var bone_swing: String = "shock_r"
@export var bone_wheel_f: String = "wheel_f"
@export var bone_wheel_r: String = "wheel_r"
@export var wheel_spin_sign: float = 1.0

# Handling, geometry & suspension tuning
@export var max_speed: float = 18.0
@export var reverse_speed: float = 3.0
@export var acceleration: float = 3.8
@export var brake_force: float = 10.0
@export var drag: float = 2.0
@export var steering_rate: float = 1.35
@export var max_lean_deg: float = 18.0
@export var wheelbase: float = 1.37
@export var track_width: float = 0.62
@export var wheel_radius: float = 0.36
@export var fork_travel_max: float = 0.100
@export var swing_travel_max: float = 0.070
@export var fuel_capacity_l: float = 7.5
@export var fuel_per_meter: float = 0.00018
